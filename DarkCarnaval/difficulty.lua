-- Difficulty reader: lobby JSON API first, direct AscensionLevelBadge number second.
return function(env)
	local __require = env.require

local DIFFICULTY = {"Clown", "Joker", "Jester", "Harlequin", "Puppet King", "Insanity"}
local DIFFICULTY_RU = {"Клоун", "Джокер", "Шут", "Арлекин", "Король марионеток", "Безумие"}

local D = {
	difficulty = nil,
	_diff_from_hud = nil,
	_diff_next = 0,
	_fresh_at = nil,
	_fresh_val = nil,
}

local DIFF_CYR_LO = {
	["А"]="а",["Б"]="б",["В"]="в",["Г"]="г",["Д"]="д",["Е"]="е",["Ё"]="ё",["Ж"]="ж",["З"]="з",["И"]="и",["Й"]="й",
	["К"]="к",["Л"]="л",["М"]="м",["Н"]="н",["О"]="о",["П"]="п",["Р"]="р",["С"]="с",["Т"]="т",["У"]="у",["Ф"]="ф",
	["Х"]="х",["Ц"]="ц",["Ч"]="ч",["Ш"]="ш",["Щ"]="щ",["Ъ"]="ъ",["Ы"]="ы",["Ь"]="ь",["Э"]="э",["Ю"]="ю",["Я"]="я",
}
local function diff_lower(s)
	if type(s) ~= "string" or s == "" then return "" end
	return s:lower():gsub("[\xD0\xD1][\x80-\xBF]", function(c) return DIFF_CYR_LO[c] or c end)
end

local function diff_from_text(t)
	if type(t) ~= "string" or t == "" or #t > 48 then return nil end
	local lt = diff_lower(t)
	-- Event titles like "БАЛАГАН БЕЗУМИЯ" contain "безумие" but are NOT a difficulty.
	if lt:find("балаган", 1, true) or lt:find("carnival", 1, true) then return nil end
	if lt:find("клоун", 1, true) or lt == "clown" or lt:find("clown", 1, true) then return 1 end
	if lt:find("джокер", 1, true) or lt == "joker" or lt:find("joker", 1, true) then return 2 end
	if lt:find("шут", 1, true) or lt == "jester" or lt:find("jester", 1, true) then return 3 end
	if lt:find("арлекин", 1, true) or lt:find("harlequin", 1, true) then return 4 end
	if lt:find("король кукол", 1, true) or lt:find("король марионет", 1, true) or lt:find("puppet king", 1, true) then return 5 end
	if lt:find("безум", 1, true) or lt:find("insanity", 1, true) or lt:find("madness", 1, true) then return 6 end
	return nil
end

-- Direct badge read: DotaHud -> ... -> AscensionLevelBadge -> LabelSmall.AscensionLabel.
-- The label itself has no id, but the badge id is stable; only its tiny subtree is walked.
local badge_panel, badge_label, badge_next = nil, nil, 0
local function find_badge_label(badge)
	local value_label, value_v, numeric, numeric_v, textual, textual_v
	local function walk(p, depth)
		if not p or depth > 3 then return end
		local ok_v, valid = pcall(function() return p:IsValid() end)
		if not (ok_v and valid) then return end
		local ok_t, ptype = pcall(function() return p:GetPanelType() end)
		if ok_t and ptype == "Label" then
			local ok_x, txt = pcall(function() return p:GetText() end)
			if ok_x and type(txt) == "string" then
				-- The badge level number lives in AscensionValue (e.g. "3", "10").
				local ok_c, cls = pcall(function() return p:GetClassList() end)
				local is_value = false
				if ok_c and type(cls) == "table" then
					for _, c in ipairs(cls) do
						if c == "AscensionValue" then is_value = true; break end
					end
				end
				if is_value and not value_label then
					local n = tonumber(txt:match("^%s*(%d+)%s*$") or txt:match("(%d+)"))
					if n and n >= 1 and n <= 99 then value_label, value_v = p, n end
				end
				local digits = txt:match("^%s*(%d+)%s*$")
				local n = digits and tonumber(digits)
				if n and n >= 1 and n <= 99 and not numeric then
					numeric, numeric_v = p, n
				end
				local d = diff_from_text(txt)
				if d and not textual then textual, textual_v = p, d end
			end
		end
		local ok_n, n = pcall(function() return p:GetChildCount() end)
		if not ok_n then return end
		for i = 0, (n or 0) - 1 do
			local ok_c, ch = pcall(function() return p:GetChild(i) end)
			if ok_c and ch then walk(ch, depth + 1) end
		end
	end
	walk(badge, 0)
	if value_label then return value_label, value_v, true end
	if numeric then return numeric, numeric_v, true end
	if textual then return textual, textual_v, false end
	return nil
end

local function panel_has_class(p, class_name)
	local ok, cls = pcall(function() return p:GetClassList() end)
	if not ok or type(cls) ~= "table" then return false end
	for _, c in ipairs(cls) do
		if c == class_name then return true end
	end
	return false
end

-- Host-scoped fallback: only inside DarkCarnivalHeroSelect / DarkCarnivalGameHUD, never the
-- whole HUD. Used only when FindChildTraverse cannot see the custom badge panel.
local function find_badge_under(host, depth)
	if not host or depth > 6 then return nil end
	local ok_id, id = pcall(function() return host:GetID() end)
	if id == "AscensionLevelBadge" or panel_has_class(host, "AscensionLevelBadge") then return host end
	local ok_n, n = pcall(function() return host:GetChildCount() end)
	if not ok_n then return nil end
	for i = 0, (n or 0) - 1 do
		local ok_ch, ch = pcall(function() return host:GetChild(i) end)
		if ok_ch and ch then
			local found = find_badge_under(ch, depth + 1)
			if found then return found end
		end
	end
	return nil
end

local function badge_attr_level(badge)
	for _, key in ipairs({"level", "Level", "ascension_level", "AscensionLevel", "difficulty", "Difficulty"}) do
		local ok, v = pcall(function() return badge:GetAttribute(key, nil) end)
		local n = ok and tonumber(v)
		if n and n >= 1 and n <= 99 then return n end
	end
	return nil
end

-- Full path: DotaHud/CustomUIRoot -> DarkCarnivalGameHUD (in game) or
-- DarkCarnivalHeroSelect (hero pick) -> AscensionLevelBadge -> level label.
-- FindChildTraverse is a native (C++) lookup; we do NOT iterate the HUD tree in Lua.
local function find_badge_path()
	local roots = {}
	local ok_r, root = pcall(Panorama.GetPanelByName, "DotaHud", false)
	if ok_r and root then roots[#roots + 1] = root end
	local ok_c, custom = pcall(Panorama.GetPanelByName, "CustomUIRoot", false)
	if ok_c and custom and custom ~= root then roots[#roots + 1] = custom end
	local hosts = {"DarkCarnivalGameHUD", "DarkCarnivalHeroSelect"}
	for _, r in ipairs(roots) do
		for _, host_id in ipairs(hosts) do
			local ok_h, host = pcall(function() return r:FindChildTraverse(host_id) end)
			if ok_h and host and host:IsValid() and host:IsVisible() then
				local ok_b, badge = pcall(function() return host:FindChildTraverse("AscensionLevelBadge") end)
				if not (ok_b and badge and badge:IsValid()) then
					badge = find_badge_under(host, 0)
				end
				if badge and badge:IsValid() and badge:IsVisible() then
					-- In game the badge sits under AscensionLevelContainer; at hero pick it is
					-- under HeroSelectHeader/TimerContainer. Accept either, but require the host.
					local p = badge
					local on_path = (host_id == "DarkCarnivalHeroSelect")
					if not on_path then
						for _ = 1, 3 do
							local ok_p, parent = pcall(function() return p:GetParent() end)
							if not (ok_p and parent) then break end
							p = parent
							if panel_has_class(p, "AscensionLevelContainer") then on_path = true; break end
						end
					end
					if on_path then
						local attr_level = badge_attr_level(badge)
						if attr_level then return badge, nil, attr_level end
						local label, d = find_badge_label(badge)
						if d then return badge, label, d end
					end
				end
			end
		end
	end
	return nil
end

local function read_badge_difficulty()
	if not (Panorama and Panorama.GetPanelByName) then return nil end
	local t = os.clock()
	if badge_label and badge_label:IsValid() and badge_label:IsVisible() then
		local ok, txt = pcall(function() return badge_label:GetText() end)
		if ok then
			local digits = type(txt) == "string" and txt:match("^%s*(%d+)%s*$")
			local n = digits and tonumber(digits)
			if n and n >= 1 and n <= 99 then return n end
		end
	end
	if badge_panel and badge_panel:IsValid() and badge_panel:IsVisible() then
		local label, d = find_badge_label(badge_panel)
		badge_label = label
		if d then return d end
	end
	if t < badge_next and not (badge_panel and badge_panel:IsValid()) then return nil end
	local badge, label, d = find_badge_path()
	if d then
		badge_panel, badge_label = badge, label
		badge_next = 0
		return d
	end
	badge_panel, badge_label = nil, nil
	badge_next = t + 0.5
	return nil
end

local function read_hud_difficulty()
	-- Direct badge path only: DarkCarnivalGameHUD / DarkCarnivalHeroSelect -> AscensionLevelBadge.
	-- No CustomUIRoot/DotaHud tree walk here (that was the expensive fallback and matched event
	-- titles like "БАЛАГАН БЕЗУМИЯ").
	return read_badge_difficulty()
end

local function hero_pick_visible()
	if not (Panorama and Panorama.GetPanelByName) then return false end
	local ok_p, picker = pcall(Panorama.GetPanelByName, "HeroPicker", false)
	local root
	local ok, r = pcall(Panorama.GetPanelByName, "DotaHud", false)
	if ok and r then root = r end
	if not (ok_p and picker) and root then
		local ok_f, found = pcall(function() return root:FindChildTraverse("HeroPicker") end)
		picker = ok_f and found or nil
	end
	if not (picker and picker:IsValid() and picker:IsVisible()) then return false end
	-- Lobby is still gathering players: the grid exists but picks are not open yet.
	local select
	if root then
		local ok_s, found = pcall(function() return root:FindChildTraverse("DarkCarnivalHeroSelect") end)
		select = ok_s and found or nil
	end
	if not select then
		local ok_s, found = pcall(Panorama.GetPanelByName, "DarkCarnivalHeroSelect", false)
		select = ok_s and found or nil
	end
	if select and select:IsValid() then
		-- The hero-select background (and the difficulty badge) is only ready after it loads.
		local ok_bg, bg = pcall(function() return select:HasClass("BackgroundLoaded") end)
		if ok_bg and bg ~= true then return false end
	end
	return true
end

-- Do not scan for a difficulty badge while the lobby is still loading. The badge exists only
-- after the hero-pick grid is available (or once the actual game is running).
local function diff_ui_ready()
	if hero_pick_visible() then return true end
	local ok, root = pcall(Panorama.GetPanelByName, "DotaHud", false)
	if not (ok and root) then return false end
	local ok_h, hud = pcall(function() return root:FindChildTraverse("DarkCarnivalGameHUD") end)
	if not (ok_h and hud and hud:IsValid() and hud:IsVisible()) then return false end
	local ok_c, started = pcall(function() return hud:HasClass("GameStarted") end)
	return ok_c and started == true
end

-- Reads current match difficulty (1=Clown .. 6=Insanity, >6 = endless "Insanity" levels).
-- Lobby JSON is tried first; the direct AscensionLevelBadge number is the second source.
function D.read(force_hud)
	if D.difficulty and D._diff_from_hud and not force_hud then return D.difficulty end
	if not diff_ui_ready() then return D.difficulty end
	-- Both sources cost something, so keep the 1 Hz throttle. Try the lobby object first:
	-- it is up to date and avoids the badge lookup. The badge is the fallback.
	local t = os.clock()
	if not force_hud and t < (D._diff_next or 0) then return D.difficulty end
	D._diff_next = t + 1.0
	local ok, raw = pcall(GameRules.GetLobbyObjectJson)
	local level = ok and type(raw) == "string" and tonumber(raw:match('"custom_difficulty"%s*:%s*(%d+)'))
	if level then
		D.difficulty = tostring(level == 0 and 1 or level)
		D._diff_from_hud = false
		return D.difficulty
	end
	local hud_d = read_hud_difficulty()
	if hud_d then
		D.difficulty = tostring(hud_d)
		D._diff_from_hud = true
		return D.difficulty
	end
	return D.difficulty
end

-- Fresh difficulty for the hero-select screen. Only runs when the pick grid is actually visible:
-- while the lobby is still loading players the badge does not exist yet, and scanning then is
-- wasted work. The lobby JSON is tried first; otherwise the direct AscensionLevelBadge read is used.
function D.read_fresh()
	if not hero_pick_visible() then return D._fresh_val or D.difficulty end
	local t = os.clock()
	if D._fresh_at and t - D._fresh_at < 1.0 then return D._fresh_val end
	D._fresh_at = t
	local val
	local ok, raw = pcall(GameRules.GetLobbyObjectJson)
	local level = ok and type(raw) == "string" and tonumber(raw:match('"custom_difficulty"%s*:%s*(%d+)'))
	if level then
		val = tostring(level == 0 and 1 or level)
		D.difficulty = val
		D._diff_from_hud = false
	else
		val = D.read(true)
	end
	D._fresh_val = val
	return val
end

---@param key string? difficulty key from the data, "all" or a number as text
---@param ru boolean?
function D.name(key, ru)
	if not key or key == "all" then return ru and "Все" or "All" end
	local n = tonumber(key) or 0
	local names = ru and DIFFICULTY_RU or DIFFICULTY
	return (names[math.min(n, 6)] or "?") .. (n > 6 and (" +" .. (n - 6)) or "")
end

function D.reset()
	D.difficulty = nil
	D._diff_from_hud = nil
	D._diff_next = 0
	D._fresh_at, D._fresh_val = nil, nil
end

return D
end
