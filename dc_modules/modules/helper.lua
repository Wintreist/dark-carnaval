-- Extracted from dark_carnival.lua: module helper
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version
local helper = {}
local PAGES = __require("assets.dc_menu")

--#region Text
local TEXT = {
	en = {
		visuals = "Visuals", roshan = "R'shan Danger Zone", objectives = "Objective Labels",
		roshan_tip = "R'shan's grab kills anything within 400.\nThe ring is drawn at 600 so there is time to turn away.",
		roshan_label = "R'shan %.0f",
		shrine = "Shrine", chest = "Chest", vip = "Pogo", crystal = "Crystal", cage = "Cage", outpost = "Outpost",
		button = "Button", egg = "Egg", tombstone = "Tombstone", lantern = "Lantern",
	},
	ru = {
		visuals = "Визуал", roshan = "Зона Р'шана", objectives = "Метки целей",
		roshan_tip = "Захват Р'шана убивает в радиусе 400.\nКруг рисуется на 600, чтобы успеть отвернуть.",
		roshan_label = "Р'шан %.0f",
		shrine = "Святыня", chest = "Сундук", vip = "Пого", crystal = "Кристалл", cage = "Клетка", outpost = "Аванпост",
		button = "Кнопка", egg = "Яйцо", tombstone = "Надгробие", lantern = "Фонарь",
	},
}

local language_setting = Menu.Find("SettingsHidden", "", "", "", "Main", "Language")
local language_name = language_setting and language_setting:List()[language_setting:Get() + 1]
local language_code = language_name and language_name:match("%a+")
local S = TEXT[language_code] or TEXT.en
--#endregion

--#region Menu
---@param name string
---@param title string
---@return CMenuGroup
local function group(name, title)
	local g = PAGES.group(PAGES.helpers, name)
	g:ForceLocalization(title)
	return g
end

local ui = {}

local visuals_group = group("Visuals", language_code == "ru" and "Метки (ESP)" or "ESP")
ui.roshan = visuals_group:Find("R'shan Danger Zone") or visuals_group:Switch("R'shan Danger Zone", true, "\u{f714}")
ui.roshan:ForceLocalization(S.roshan)
ui.roshan:ToolTip(S.roshan_tip)
ui.objectives = visuals_group:Find("Objective Labels") or visuals_group:Switch("Objective Labels", true, "\u{f024}")
ui.objectives:ForceLocalization(S.objectives)

ui.font = Render.LoadFont("Inter", Enum.FontCreate.FONTFLAG_ANTIALIAS, 600)
--#endregion

local maps = {camp = true, funhouse = true, funhouse2 = true, funhouse3 = true, mystery_box_arena = true}
local _hlp_in_t, _hlp_in_v = 0, false
local _hlp_widths = {}
local CIRCLE_STEPS = 24
local CIRCLE_COS, CIRCLE_SIN = {}, {}
for i = 0, CIRCLE_STEPS do
	local a = i / CIRCLE_STEPS * math.pi * 2
	CIRCLE_COS[i] = math.cos(a)
	CIRCLE_SIN[i] = math.sin(a)
end

local function in_mode()
	local tc = os.clock()
	if tc < _hlp_in_t then return _hlp_in_v end
	local v = Engine.IsInGame() and maps[Engine.GetLevelNameShort()] == true
	_hlp_in_v = v
	_hlp_in_t = tc + 0.25
	return v
end

---@param center Vector
---@param radius number
---@param color Color
---@param thickness number
local function ground_circle(center, radius, color, thickness)
	local run = {}
	local cx, cy, cz = center.x, center.y, center.z
	for i = 0, CIRCLE_STEPS do
		local point = Vector(cx + CIRCLE_COS[i] * radius, cy + CIRCLE_SIN[i] * radius, cz)
		local screen, visible = Render.WorldToScreen(point)
		if visible and screen then
			run[#run + 1] = screen
		else
			if #run > 1 then Render.PolyLine(run, color, thickness) end
			run = {}
		end
	end
	if #run > 1 then Render.PolyLine(run, color, thickness) end
end

---@param text string
---@param world Vector
---@param color Color
---@param size number
---@param shadow Color?
local function label_at(text, world, color, size, shadow)
	local screen, visible = Render.WorldToScreen(world)
	if not visible or not screen then return end
	local wkey = size .. ":" .. text
	local width = _hlp_widths[wkey]
	if not width then
		width = Render.TextSize(ui.font, size, text).x
		if size ~= 18 then _hlp_widths[wkey] = width end
	end
	local at_x, at_y = screen.x - width * 0.5, screen.y
	Render.Text(ui.font, size, text, Vec2(at_x + 1, at_y + 1), shadow or Menu.Style("shadow"))
	Render.Text(ui.font, size, text, Vec2(at_x, at_y), color)
end

--#region World markers
local roshan_name = "npc_dota_cosmic_roshan"
local danger = Color(255, 92, 92, 230)
local objective_units = {
	npc_dota_dark_carnival_shrine = "shrine",
	npc_dota_dark_carnival_elite_chest = "chest",
	npc_dota_dark_carnival_escort_vip = "vip",
	npc_dota_dark_carnival_defend_vip = "vip",
	npc_dota_dark_carnival_retrieval_object = "crystal",
	npc_dota_dark_carnival_rescue_prison = "cage",
	npc_dota_dark_carnival_channel_outpost = "outpost",
	npc_dota_dark_carnival_press_button = "button",
	npc_dota_dark_carnival_broodmother_egg = "egg",
	npc_dota_dark_carnival_undying_clown_tombstone = "tombstone",
	npc_dota_dark_carnival_gaoler_lamp = "lantern",
}

local markers = {roshan = nil, objectives = {}, next_scan = 0}

-- the scan is cached for half a second, and R'shan is removed the moment a stage ends
local function alive(npc)
	return npc ~= nil and Entity.IsEntity(npc) and Entity.IsAlive(npc)
end

local function scan_markers(now)
	if now < markers.next_scan then return end
	markers.next_scan = now + 0.5
	markers.roshan = nil
	markers.objectives = {}
	for _, npc in ipairs(__require("assets.dc_fight").world()) do
		if Entity.IsAlive(npc) and not Entity.IsDormant(npc) then
			local name = NPC.GetUnitName(npc)
			if name == roshan_name then
				markers.roshan = npc
			elseif objective_units[name] then
				local hide_obj = false
				if name == "npc_dota_dark_carnival_elite_chest" or name == "npc_dota_dark_carnival_channel_outpost" then
					if NPC.HasModifier(npc, "modifier_dark_carnival_teleport_then_delete")
						or NPC.HasModifier(npc, "modifier_dark_carnival_channel_outpost_complete") then
						hide_obj = true
					else
						for _, m in ipairs(NPC.GetModifiers(npc) or {}) do
							local mn = (Modifier.GetName(m) or ""):lower()
							if mn:find("opened", 1, true) or mn:find("looted", 1, true) or mn:find("empty", 1, true)
								or mn:find("claimed", 1, true) or mn:find("complete", 1, true) or mn:find("captured", 1, true)
								or mn:find("already_open", 1, true) or mn:find("reward_given", 1, true) then
								hide_obj = true
								break
							end
						end
					end
				end
				if not hide_obj then
					markers.objectives[#markers.objectives + 1] = {npc = npc, key = objective_units[name]}
				end
			end
		end
	end
end

local function draw_markers()
	local roshan = markers.roshan
	local show_r = ui.roshan:Get() and alive(roshan)
	local show_o = ui.objectives:Get() and #markers.objectives > 0
	if not show_r and not show_o then return end
	local tc = os.clock()
	if not markers.style_t or tc >= markers.style_t then
		markers.style_t = tc + 0.5
		markers.shadow = Menu.Style("shadow")
		markers.accent = Menu.Style("primary")
	end
	local shadow = markers.shadow
	if show_r then
		local pos = Entity.GetAbsOrigin(roshan)
		ground_circle(pos, 600, danger, 2)
		ground_circle(pos, 400, danger, 1)
		local hero = Heroes.GetLocal()
		local distance = hero and Entity.GetAbsOrigin(hero):Distance2D(pos) or 0
		label_at(string.format(S.roshan_label, distance), Vector(pos.x, pos.y, pos.z + 260), danger, 18, shadow)
	end
	if show_o then
		local accent = markers.accent
		for i = 1, #markers.objectives do
			local row = markers.objectives[i]
			if alive(row.npc) then
				local pos = Entity.GetAbsOrigin(row.npc)
				label_at(S[row.key], Vector(pos.x, pos.y, pos.z + 140), accent, 16, shadow)
			end
		end
	end
end
--#endregion

function helper.OnUpdate()
	if not in_mode() then
		markers.roshan, markers.objectives = nil, {}
		return
	end
	local now = GlobalVars.GetCurTime()
	if ui.roshan:Get() or ui.objectives:Get() then
		scan_markers(now)
	end
end

function helper.OnEntityDestroy(entity)
	if markers.roshan == entity then
		markers.roshan = nil
	end
	for i = #markers.objectives, 1, -1 do
		if markers.objectives[i].npc == entity then
			table.remove(markers.objectives, i)
		end
	end
end

function helper.OnDraw()
	if not in_mode() then
		return
	end
	draw_markers()
end

function helper.OnGameEnd()
	markers.roshan, markers.objectives = nil, {}
end

return helper
end
