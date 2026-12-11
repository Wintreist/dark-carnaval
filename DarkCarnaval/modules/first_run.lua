-- Extracted from dark_carnival.lua: module first_run
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version
local M = {}
local PAGES = __require("assets.menu")

-- Hide legacy Umbrella CFG test widgets on hot-reload
for _, wn in ipairs({"Auto Apply CFG", "Apply Umbrella CFG", "Test Auto Queue", "CFG Status"}) do
	local ow = PAGES.find(PAGES.autoplay, "Umbrella CFG", wn)
	if ow and ow.Visible then pcall(ow.Visible, ow, false) end
end

-- Silent startup Umbrella preset (Auto Queue intentionally excluded!)
local GLOBAL_SETTINGS = {
	{label = "Match Accept",         val = true, path = {"Miscellaneous", "Other", "Match Accept", "Main", "Auto Accept", "Enable"}},
	{label = "Match Accept Delay=0", val = 0,    path = {"Miscellaneous", "Other", "Match Accept", "Main", "Auto Accept", "Delay"}},
}

local UMB_BOOLS = {
	{"General", "Enable Dark Carnival", true},
	{"Dodger", "Enable Dodger", true},
	{"Dodger", "Dodge Toward Boss", true},
	{"Minigames Helpers", "Cannonball Auto Fire", true},
	{"Minigames Helpers", "Collect Unicycle Race Rewards", true},
	{"Minigames Helpers", "Mystery Boxes Auto Open", true},
	{"Minigames Helpers", "Rolling Globe Helper", true},
	{"Minigames Helpers", "Unicycle Race Helper", true},
	{"Path Tokens", "Enabled", true},
}

local UMB_SLIDERS = {
	{"Dodger", "Dodge Above % HP", 0},
}

local UMB_MULTIS = {
	{"Dodger", "Dodge Options"},
	{"Boss Attacks", "Axe Automaton"},
	{"Boss Attacks", "Lich Automaton"},
	{"Boss Attacks", "Lifestealer Automaton"},
	{"Boss Attacks", "Morphling Automaton"},
	{"Boss Attacks", "Pugna Automaton"},
	{"Boss Attacks", "Puppet King (Cogliacci)"},
	{"Boss Attacks", "Sven Automaton"},
	{"Boss Attacks", "Tidehunter Automaton"},
	{"Creep Attacks", "Clowns & Siege"},
	{"Creep Attacks", "Frogs"},
	{"Creep Attacks", "Other Creeps"},
}

local function find_path(p)
	if not (Menu and Menu.Find and type(p) == "table") then return nil end
	local ok, w = pcall(Menu.Find, p[1], p[2], p[3], p[4], p[5], p[6])
	return ok and w or nil
end

local function find_umb(group, widget)
	if not (Menu and Menu.Find) then return nil end
	local ok, w = pcall(Menu.Find, "Miscellaneous", "Other", "Dark Carnival", "Main", group, widget)
	if ok and w then return w end
	local ok2, w2 = pcall(Menu.Find, "Miscellaneous", "Other", "Dark Carnival", "", group, widget)
	if ok2 and w2 then return w2 end
	return nil
end

local function enable_all_multi(w)
	if not (w and w.List) then return false end
	local ok_l, items = pcall(w.List, w)
	if not (ok_l and type(items) == "table" and #items > 0) then return false end
	local changed = false
	for _, name in ipairs(items) do
		local ok_g, on = pcall(w.Get, w, name)
		if ok_g and on == false then
			changed = true
			if w.Set then pcall(w.Set, w, name, true) end
		end
	end
	if changed and w.Update then
		local still_off = false
		for _, name in ipairs(items) do
			local ok_g, on = pcall(w.Get, w, name)
			if ok_g and on == false then still_off = true; break end
		end
		if still_off then pcall(w.Update, w, items, items) end
	end
	return true
end

local done = false
local tries, next_t = 0, 0

local function apply_once()
	if done then return end
	local main_w = find_umb("General", "Enable Dark Carnival")
	if not main_w then return end
	local touched = 0
	for _, entry in ipairs(GLOBAL_SETTINGS) do
		local w = find_path(entry.path)
		if w and w.Get and w.Set then
			local ok_g, cur = pcall(w.Get, w)
			if ok_g and cur ~= entry.val then
				pcall(w.Set, w, entry.val)
				touched = touched + 1
			end
		end
	end
	for _, row in ipairs(UMB_BOOLS) do
		local w = find_umb(row[1], row[2])
		if w and w.Get and w.Set then
			local ok_g, cur = pcall(w.Get, w)
			if ok_g and cur ~= row[3] then
				pcall(w.Set, w, row[3])
				touched = touched + 1
			end
		end
	end
	for _, row in ipairs(UMB_SLIDERS) do
		local w = find_umb(row[1], row[2])
		if w and w.Get and w.Set then
			local ok_g, cur = pcall(w.Get, w)
			if ok_g and cur ~= row[3] then
				pcall(w.Set, w, row[3])
				touched = touched + 1
			end
		end
	end
	for _, row in ipairs(UMB_MULTIS) do
		local w = find_umb(row[1], row[2])
		if w then enable_all_multi(w) end
	end
	done = true
	if Log and Log.Write then
		Log.Write(string.format("[DarkCarnival] Startup Umbrella defaults applied (%d updated).", touched))
	end
end

apply_once()

local function tick()
	if done or tries >= 15 then return end
	local t = os.clock()
	if t < next_t then return end
	next_t = t + 1.0
	tries = tries + 1
	apply_once()
end

function M.OnFrame() tick() end
function M.OnUpdateEx() tick() end
return M
end
