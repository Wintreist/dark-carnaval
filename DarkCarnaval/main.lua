
local DC_VERSION = "2.6.7"

-- The cheat's package.path starts with an empty entry (";..."), which makes every
-- require miss emit a "[Lua security] file access denied path=''" line. Drop empty entries.
pcall(function()
	if package and type(package.path) == "string" then
		package.path = package.path:gsub("^;+", ""):gsub(";+$", ""):gsub(";;+", ";")
	end
end)

local __loaders, __loaded = {}, {}
local function __require(name)
	local m = __loaded[name]
	if m == nil then
		local loader = __loaders[name]
		if not loader then return require(name) end
		m = loader()
		__loaded[name] = m
	end
	return m
end

-- Any hero-side modifier that means "the mode is channeling" — Dota's native IsChannellingAbility
-- misses Dark Carnival's pseudo-channels (outpost capture / chest / box), which is exactly the case
-- where re-issuing orders breaks the capture. Loose substring match on purpose.
-- NOTE: a true global on purpose — embedded modules and the main chunk are separate scopes
-- in this file, and module locals are not visible across module boundaries.
local __pchan = {sig = nil, since = 0, cf = nil, ch = nil, cv = false}
-- Hero-specific permission to act while a channel-like ability is active (Crystal Maiden
-- with Aghanim's Scepter during Freezing Field). main only checks; the hero module sets it.
local __channel_override = {hero = nil, until_t = 0}

function __reset_pchan()
	__pchan.sig, __pchan.since = nil, 0
	__pchan.cf, __pchan.ch, __pchan.cv = nil, nil, false
end

function __hero_channel_like(hero)
	if not hero then return false end
	if hero == __channel_override.hero and os.clock() < __channel_override.until_t then return false end
	local f = GlobalVars.GetFrameCount()
	if __pchan.cf == f and __pchan.ch == hero then return __pchan.cv end
	-- Native channels are always trustworthy.
	if NPC.IsChannellingAbility(hero) then
		__pchan.sig, __pchan.since = nil, 0
		__pchan.cf, __pchan.ch, __pchan.cv = f, hero, true
		return true
	end
	-- Strict pseudo-channel match for Dark Carnival channels (outpost / chest / box) —
	-- explicitly EXCLUDE post-capture buffs/cooldowns/auras (which used to freeze hero AFK for 5-10s after capture!).
	local PSEUDO_CAP = 6.5
	local names = {}
	for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
		local dur = Modifier.GetDuration(m) or 0
		-- Real channel modifiers have short bounded duration (0..10.5s), never permanent (-1) or long 15..60s buffs!
		-- Check duration FIRST to skip ~95% of permanent buffs/souvenirs/affixes without allocating strings.
		if dur >= 0 and dur <= 10.5 then
			local mn = (Modifier.GetName(m) or ""):lower()
			local is_post_or_buff = mn:find("complete", 1, true) or mn:find("captured", 1, true)
				or mn:find("buff", 1, true) or mn:find("bonus", 1, true) or mn:find("cooldown", 1, true)
				or mn:find("reward", 1, true) or mn:find("aura", 1, true) or mn:find("done", 1, true)
				or mn:find("finished", 1, true) or mn:find("speed", 1, true) or mn:find("damage", 1, true)
				or mn:find("armor", 1, true) or mn:find("regen", 1, true) or mn:find("heal", 1, true)
				or mn:find("affix", 1, true) or mn:find("watcher", 1, true) or mn:find("souvenir", 1, true)
			if not is_post_or_buff then
				if mn:find("channel_outpost", 1, true) or mn:find("channeling", 1, true)
					or mn:find("channelling", 1, true) or mn:find("capturing", 1, true)
					or mn:find("open_chest", 1, true) or mn:find("channel_chest", 1, true)
					or mn:find("teleport_then_delete", 1, true) then
					names[#names + 1] = mn
				end
			end
		end
	end
	local res
	if #names == 0 then
		__pchan.sig, __pchan.since = nil, 0
		res = false
	else
		table.sort(names)
		local sig = table.concat(names, "|")
		local t = os.clock()
		if __pchan.sig ~= sig then
			__pchan.sig, __pchan.since = sig, t
			res = true
		else
			res = (t - (__pchan.since or t)) <= PSEUDO_CAP
		end
	end
	__pchan.cf, __pchan.ch, __pchan.cv = f, hero, res
	return res
end

-- Shared environment for external DarkCarnaval/* factories.
local ENV = {
	require = __require,
	version = DC_VERSION,
	reset_pchan = __reset_pchan,
	hero_channel_like = __hero_channel_like,
	channel_override = function(hero, seconds)
		__channel_override.hero = hero
		__channel_override.until_t = os.clock() + math.max(0.5, tonumber(seconds) or 1)
	end,
}


__loaders["assets.menu"] = function() return require("DarkCarnaval.menu")(ENV) end

__loaders["assets.shared"] = function() return require("DarkCarnaval.shared")(ENV) end

__loaders["assets.net"] = function() return require("DarkCarnaval.net")(ENV) end

__loaders["assets.item_ids"] = function() return require("DarkCarnaval.item_ids")(ENV) end

__loaders["assets.hero_plan"] = function() return require("DarkCarnaval.hero_plan")(ENV) end

__loaders["assets.team"] = function() return require("DarkCarnaval.team")(ENV) end

__loaders["assets.fight"] = function() return require("DarkCarnaval.fight")(ENV) end

__loaders["assets.hero_brains"] = function() return require("DarkCarnaval.hero_brains")(ENV) end

__loaders["assets.reactive"] = function() return require("DarkCarnaval.reactive")(ENV) end


__loaders["assets.dev"] = function() return require("DarkCarnaval.dev")(ENV) end

__loaders["assets.difficulty"] = function() return require("DarkCarnaval.difficulty")(ENV) end

__loaders["assets.stats_data"] = function() return require("DarkCarnaval.stats_data")(ENV) end

__loaders["assets.ach"] = function() return require("DarkCarnaval.achievements.data")(ENV) end

__loaders["assets.event"] = function() return require("DarkCarnaval.event")(ENV) end

__loaders["assets.hero_base"] = function() return require("DarkCarnaval.modules.heroes.base")(ENV) end

__loaders["assets.tank_base"] = function() return require("DarkCarnaval.modules.heroes.tank_base")(ENV) end

local __modules = {}

__modules[#__modules + 1] = {"selfplay", require("DarkCarnaval.modules.selfplay.main")(ENV)}

-- Registers the per-hero combat brains on assets.fight; must load after selfplay has
-- instantiated assets.fight and before the first OnUpdate.
__require("assets.hero_brains")
__require("assets.reactive")

__modules[#__modules + 1] = {"event", __require("assets.event")}

__modules[#__modules + 1] = {"autoplay", require("DarkCarnaval.modules.autoplay")(ENV)}

for _, entry in ipairs(require("DarkCarnaval.modules.heroes.main")(ENV)) do
	__modules[#__modules + 1] = {entry.name, entry.module}
end

__modules[#__modules + 1] = {"build", require("DarkCarnaval.modules.build")(ENV)}

__modules[#__modules + 1] = {"build_stats", require("DarkCarnaval.modules.build_stats")(ENV)}

__modules[#__modules + 1] = {"update", require("DarkCarnaval.update")(ENV)}

__modules[#__modules + 1] = {"achievements", require("DarkCarnaval.achievements.main")(ENV)}

__modules[#__modules + 1] = {"tg_party", require("DarkCarnaval.modules.tg_party")(ENV)}

__modules[#__modules + 1] = {"first_run", require("DarkCarnaval.modules.first_run")(ENV)}

-- One handler per callback name, calling each module's in turn.
local suite = {}
local __names = {}
for _, m in ipairs(__modules) do
	for key, value in pairs(m[2]) do
		if type(value) == "function" and key:sub(1, 2) == "On" then __names[key] = true end
	end
end
local __err_at = {}
for name in pairs(__names) do
	local fns, keys = {}, {}
	for i = 1, #__modules do
		local m = __modules[i]
		local fn = m[2][name]
		if type(fn) == "function" then
			local k = #fns + 1
			fns[k] = fn
			keys[k] = m[1] .. "." .. name
		end
	end
	local n = #fns
	suite[name] = function(...)
		local result
		for i = 1, n do
			local ok, r = pcall(fns[i], ...)
			if not ok then
				local key = keys[i]
				local t = os.clock()
				if t >= (__err_at[key] or 0) then
					__err_at[key] = t + 5
					Log.Write("[DarkCarnival] Error in " .. key .. ": " .. tostring(r))
				end
			elseif r == false and name ~= "OnGCMessage" then
				result = false
			end
		end
		-- GC messages are processed by the game itself; always report them as handled so a
		-- falsey return can never suppress the reply (this broke matchmaking responses).
		if name == "OnGCMessage" then return true end
		return result
	end
end

-- Developer-mode load marker (shared gate; no per-file Menu.Find duplication).
do
	local ok_dev, DEV = pcall(__require, "assets.dev")
	if ok_dev and DEV and DEV.on() and Log and Log.Write then
		Log.Write("[DarkCarnaval] suite loaded, version " .. tostring(DC_VERSION))
	end
end

return suite