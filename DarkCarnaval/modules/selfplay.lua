-- Extracted from dark_carnival.lua: module selfplay
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version
-- Act 2 self-play: plays the run on its own. Fights with the shared fight module (dc_fight), levels
-- spells, works the airlock list (event NPCs, door prize, shop, chest, plates) and heads backstage
-- when told to. NPC choices come from the Build Helper (dc_build publishes its pick).
local selfplay = {}

local fight = __require("assets.fight")
local net = __require("assets.net")
local HERO_PLAN = __require("assets.hero_plan")
local STATS = __require("assets.stats")
local PAGES = __require("assets.menu")
local shared = __require("assets.shared")
local ACH = __require("assets.ach")

local GS = (Enum and Enum.GameState) or {}
local STATE_POST_GAME = GS.DOTA_GAMERULES_STATE_POST_GAME or 6
local STATE_DISCONNECT = GS.DOTA_GAMERULES_STATE_DISCONNECT or 7

--#region Text
local TEXT = {
	en = {
		group = "General", tasks = "Behavior",
		leave_grp = "Disconnect & Leavers", compat_grp = "Control & Misc",
		enable = "Enable", enable_tip = "Runs the full match automatically.\nPause anytime with the key below or while holding Combo.",
		key = "Pause Key", key_tip = "Toggle pause during a match.",
		lock_camera = "Lock Camera", lock_camera_tip = "Follows your hero. Hold middle mouse to look around.",
		auto_dc_end = "Fast Leave After Match", auto_dc_end_tip = "Disconnects on the post-game screen so Auto-Search queues faster.",
		auto_dc_delay = "Leave Delay", auto_dc_delay_tip = "Seconds to wait after victory or defeat before disconnecting.",
		fight = "Cast Spells", fight_tip = "Uses abilities in combat and aims AoE at groups.",
		pets = "Control Units", pets_tip = "Also commands summons, dominated creeps, clones and illusions:\nthey attack your current target and follow you on the arena.",
		level = "Auto-Level", level_tip = "Levels ultimate first, then priority spells for your hero.",
		objectives = "Quests & Shop", objectives_tip = "Talks to NPCs, opens chests, buys items, steps on ready plates.",
		optional = "Bonus Tasks", optional_tip = "Cages, outposts, buttons, capture rings, crystals and VIP escort.",
		party_roles = "Party Roles", party_roles_tip = "Splits objectives across teammates: 1 per button, 2 capture / 2 guard on rings.\nCapturers fall back to fight or kite if swarmed or low HP.",
		sideshows = "Minigames", sideshows_tip = "Walks into bonus stages and steps on start buttons.\nSelf-Play does not play: Globe, Tightrope, Cannonball, Unicycle and Mystery Boxes are all played by Umbrella's built-in auto-play; the bot only walks in and waits out the round. Brawl is fought automatically.",
	spotlight = "Boss Spotlight", spotlight_tip = "Moves into Puppet King's safe ring when it spawns far away.",
		boss_coins = "Boss Coins", boss_coins_tip = "Collects coins dropped during boss phases and after the kill.",
		items = "Use Items", items_tip = "Activates combat and heal items. Keeps BKB and Manta for Dodger.",
		keep_min = "Keep Window Minimized",
		keep_min_tip = "While Self-Play is enabled, stops Dota from restoring/focusing its window on match found, ready check, hero pick and unpause.",
		status = "Status Pill", status_tip = "Shows current bot action at the top of the screen.",
		dodge_yield = "Dodger Delay",
		dodge_yield_tip = "Pause duration after Umbrella Dodger moves your hero.",
		yield_manual = "Manual Override",
		yield_manual_tip = "Briefly pauses bot movement when you right-click.",
		safe_leave = "Auto Safe Leave",
		safe_leave_tip = "Leaves cleanly when the match becomes safe to leave.\nNever clicks Abandon; reconnects automatically if the button doesn't show.",
		auto_reconnect = "Auto Reconnect",
		auto_reconnect_tip = "Reconnects automatically after an unexpected disconnect.",
		session_lbl = "Status: ",
		sess = {
			idle = "Idle", in_match = "In match", in_safe = "Safe to leave",
			leaving = "Leaving...", waiting_play = "Loading menu",
			waiting_safe = "Waiting safe leave (%ds)", reconnecting = "Reconnecting...",
			reconnect_try = "Reconnect #%d", dc_off = "Disconnected",
		},
		auto_leave = "On Ally Leave",
		auto_leave_tip = "Disconnects if teammates abandon so the bot doesn't sit idle.\nPress Pause Key during countdown to cancel.",
		auto_leave_modes = {"Off", "When alone (3 left)", "2+ allies left", "Any ally left"},
		leave_dc_wait = "DC Timeout",
		leave_dc_wait_tip = "Wait time before treating a disconnected ally as a leaver.",
		leave_abandon = "Confirm in Menu",
		leave_abandon_tip = "Clicks Safe Leave in the main menu after disconnecting (never Abandon).",
		umb_off_warn = " · Dodger off",
		debug = "Console Log", debug_tip = "Prints bot actions to the Umbrella console.",
		state = {
			off = "paused", idle = "waiting", barrier = "waiting at barrier", fight = "fighting", approach = "closing in", hunt = "roaming", talk = "NPC: %s",
			shop = "shopping", plate = "ready", plate_go = "to plate", backstage = "to backstage", explore = "advancing",
			leaving = "leaving in %ds",
			chest = "opening chest", dead = "dead", pickup = "looting", paused = "paused (combo)", optional = "task: %s", sideshow = "minigame: %s", retreat = "retreating", hold = "holding", reposition = "positioning", spotlight = "to spotlight", spotlight_in = "in spotlight", dodge = "dodging", dodge_ext = "dodging", dodge_manual = "manual", to_exit = "to exit", pull = "pulling", cornered = "fighting out", kite = "kiting", breakout = "breaking out", evade = "evading",
		},
	},
	ru = {
		group = "Основное", tasks = "Поведение",
		leave_grp = "Выход и ливеры", compat_grp = "Управление",
		enable = "Включить", enable_tip = "Полностью играет матч за вас.\nПауза по кнопке ниже или пока зажато комбо.",
		key = "Пауза", key_tip = "Временно поставить бота на паузу или продолжить.",
		lock_camera = "Камера на герое", lock_camera_tip = "Держит героя в центре экрана. Зажмите СКМ, чтобы осмотреться.",
		auto_dc_end = "Быстрый выход в конце", auto_dc_end_tip = "Сразу делает disconnect после матча, чтобы быстрее искать новый.",
		auto_dc_delay = "Задержка выхода", auto_dc_delay_tip = "Пауза на экране итогов перед выходом.",
		fight = "Скиллы в бою", fight_tip = "Использует способности и кидает AoE в скопления врагов.",
		pets = "Управление юнитами", pets_tip = "Управляет призывами, доминированными крипами, клонами и иллюзиями:\nатакуют вашу цель и идут за вами на арене.",
		level = "Прокачка скиллов", level_tip = "Автоматически качает ульту и приоритетные навыки героя.",
		objectives = "Квесты и лавка", objectives_tip = "NPC, сундуки, автозакуп в лавке, плиты готовности и выход за кулисы.",
		optional = "Доп. задания", optional_tip = "Клетка, аванпосты, кнопки, захват точек, кристаллы и VIP.",
		party_roles = "Роли в пати", party_roles_tip = "Распределяет команду по целям: по 1 на кнопку, 2 захват / 2 охрана на точках.\nПри низком HP или толпе захватывающий отходит и отбивается.",
		sideshows = "Мини-игры", sideshows_tip = "Заходит на мини-игры и встаёт на стартовые кнопки.\nСам не играет: шары, канат, пушка, велик и шкатулки — встроенная автоигра Umbrella, бот только подходит и ждёт конца. Арену держит сам.",
	spotlight = "Прожектор босса", spotlight_tip = "Заводит героя в безопасный круг Короля кукол, если он далеко.",
		boss_coins = "Монеты с босса", boss_coins_tip = "Собирает монеты на фазах босса и сразу после его убийства.",
		items = "Предметы", items_tip = "Нажимает боевые и хил-предметы. BKB и Manta оставляет доджеру.",
		keep_min = "Не разворачивать окно",
		keep_min_tip = "Пока Self-Play включён, Dota не выводит окно на передний план при поиске матча, ready-check, пике героя и снятии с паузы.",
		status = "Статус на экране", status_tip = "Компактная строка с текущим действием бота сверху экрана.",
		dodge_yield = "Задержка под доджер",
		dodge_yield_tip = "На сколько мс бот уступает управление после уклонения доджера.",
		yield_manual = "Ручной перехват",
		yield_manual_tip = "Короткая пауза бота при ваших кликах мышью.",
		safe_leave = "Авто Safe Leave",
		safe_leave_tip = "Сам выходит, когда игру можно покинуть без штрафа.\nНикогда не жмёт Abandon — если кнопки нет, вернётся в матч.",
		auto_reconnect = "Авто-реконнект",
		auto_reconnect_tip = "Возвращает в игру после случайного разрыва связи.",
		session_lbl = "Статус: ",
		sess = {
			idle = "Ожидание", in_match = "В матче", in_safe = "Можно выйти",
			leaving = "Выход...", waiting_play = "Загрузка меню",
			waiting_safe = "Ждём выход (%dс)", reconnecting = "Переподключение...",
			reconnect_try = "Реконнект #%d", dc_off = "Отключён",
		},
		auto_leave = "Если тима ливнула",
		auto_leave_tip = "Выходит из матча при ливе союзников.\nОтмена — клавиша паузы во время отсчёта.",
		auto_leave_modes = {"Выкл", "Остался один (3)", "Вышли 2+", "Вышел любой"},
		leave_dc_wait = "Ждать дисконнект",
		leave_dc_wait_tip = "Через сколько секунд считать вылетевшего игрока ливером.",
		leave_abandon = "Подтверждать в меню",
		leave_abandon_tip = "После disconnect жмёт безопасный выход в меню (без Abandon).",
		umb_off_warn = " · Dodger выкл",
		debug = "Лог в консоль", debug_tip = "Выводит подробные действия бота в консоль Umbrella.",
		state = {
			off = "пауза", idle = "ждёт", barrier = "ждёт у барьера", fight = "бой", approach = "сближается", hunt = "ищет мобов", talk = "NPC: %s",
			shop = "в лавке", plate = "готов", plate_go = "к плите", backstage = "за кулисы", explore = "проходит вперёд",
			leaving = "выход через %dс",
			chest = "сундук", dead = "мёртв", pickup = "лутает", paused = "пауза (комбо)", optional = "задание: %s", sideshow = "мини-игра: %s", retreat = "отходит", hold = "держит точку", reposition = "позиция", spotlight = "в прожектор", spotlight_in = "в прожекторе", dodge = "уклонение", dodge_ext = "уклонение", dodge_manual = "вручную", to_exit = "к выходу", pull = "кайт пачки", cornered = "отбивается", kite = "кайтит", breakout = "выходит из толпы", evade = "отбегает",
		},
	},
}

local language_setting = Menu.Find("SettingsHidden", "", "", "", "Main", "Language")
local language_name = language_setting and language_setting:List()[language_setting:Get() + 1]
local language_code = language_name and language_name:match("%a+")
local S = TEXT[language_code] or TEXT.en
--#endregion

--#region Menu
local main = PAGES.group(PAGES.autoplay, "Self-Play")
main:ForceLocalization(S.group)
local tasks = PAGES.group(PAGES.autoplay, "What It Does")
tasks:ForceLocalization(S.tasks)

local ui = {}
local function switch(group, id, default, icon, title, tip)
	local w = group:Find(id) or group:Switch(id, default, icon)
	w:ForceLocalization(title)
	w:ToolTip(tip)
	return w
end
do
	ui.enable = switch(main, "Enable", true, "\u{f544}", S.enable, S.enable_tip)
	ui.key = main:Find("Pause Key") or main:Bind("Pause Key", Enum.ButtonCode.KEY_F7, "\u{f04c}")
	ui.key:ForceLocalization(S.key)
	ui.key:ToolTip(S.key_tip)
	ui.lock_camera = switch(main, "Lock Camera on Hero", true, "\u{f030}", S.lock_camera, S.lock_camera_tip)
	ui.status = switch(main, "Show Status", true, "\u{f108}", S.status, S.status_tip)

	ui.fight = switch(tasks, "Fight", true, "\u{f71d}", S.fight, S.fight_tip)
	ui.pets = switch(tasks, "Control Units", true, "\u{f0c0}", S.pets, S.pets_tip)
	ui.items = switch(tasks, "Use Items", true, "\u{f290}", S.items, S.items_tip)
	ui.keep_min = switch(tasks, "Keep Window Minimized", true, "\u{f2d0}", S.keep_min, S.keep_min_tip)
	ui.level = switch(tasks, "Level Spells", true, "\u{f062}", S.level, S.level_tip)
	ui.objectives = switch(tasks, "Objectives", true, "\u{f0ae}", S.objectives, S.objectives_tip)
	ui.optional = switch(tasks, "Optional Objectives", true, "\u{f005}", S.optional, S.optional_tip)
	ui.party_roles = switch(tasks, "Party Roles", true, "\u{f0c0}", S.party_roles, S.party_roles_tip)
	ui.sideshows = switch(tasks, "Sideshows", true, "\u{f630}", S.sideshows, S.sideshows_tip)
	ui.spotlight = switch(tasks, "Boss Spotlight", true, "\u{f185}", S.spotlight, S.spotlight_tip)
	ui.boss_coins = switch(tasks, "Loot Boss Coins", true, "\u{f51e}", S.boss_coins, S.boss_coins_tip)

	local leave_g = PAGES.group(PAGES.autoplay, "Auto-Leave")
	leave_g:ForceLocalization(S.leave_grp)	ui.auto_dc_end = switch(leave_g, "Auto Disconnect End", true, "\u{f011}", S.auto_dc_end, S.auto_dc_end_tip)
	ui.auto_dc_delay = leave_g:Find("End Disconnect Delay") or leave_g:Slider("End Disconnect Delay", 1, 20, 3, "%ds")
	ui.auto_dc_delay:Icon("\u{f252}")
	ui.auto_dc_delay:ForceLocalization(S.auto_dc_delay)
	ui.auto_dc_delay:ToolTip(S.auto_dc_delay_tip)
	ui.safe_leave = switch(leave_g, "Safe Leave", true, "\u{f2f5}", S.safe_leave, S.safe_leave_tip)
	ui.auto_reconnect = switch(leave_g, "Auto Reconnect", true, "\u{f021}", S.auto_reconnect, S.auto_reconnect_tip)
	ui.auto_leave = leave_g:Find("Auto Leave") or leave_g:Combo("Auto Leave", S.auto_leave_modes, 1)
	ui.auto_leave:Icon("\u{f2f5}")
	ui.auto_leave:ForceLocalization(S.auto_leave)
	ui.auto_leave:ToolTip(S.auto_leave_tip)
	ui.leave_dc_wait = leave_g:Find("Disconnect Wait") or leave_g:Slider("Disconnect Wait", 60, 600, 240, "%ds")
	ui.leave_dc_wait:Icon("\u{f017}")
	ui.leave_dc_wait:ForceLocalization(S.leave_dc_wait)
	ui.leave_dc_wait:ToolTip(S.leave_dc_wait_tip)
	ui.leave_abandon = switch(leave_g, "Leave Lobby", true, "\u{f08b}", S.leave_abandon, S.leave_abandon_tip)
	ui.leave_status = leave_g:Find("Session Status") or leave_g:Label(S.session_lbl .. S.sess.idle)
	pcall(function() ui.leave_status:ForceLocalization(S.session_lbl .. S.sess.idle) end)

	local compat_g = PAGES.group(PAGES.autoplay, "Compatibility")
	compat_g:ForceLocalization(S.compat_grp)
	ui.yield_manual = switch(compat_g, "Yield to Manual Clicks", true, "\u{f245}", S.yield_manual, S.yield_manual_tip)
	ui.dodge_yield = compat_g:Find("Dodge Yield") or compat_g:Slider("Dodge Yield", 200, 1500, 550, "%dms")
	ui.dodge_yield:Icon("\u{f252}")
	ui.dodge_yield:ForceLocalization(S.dodge_yield)
	ui.dodge_yield:ToolTip(S.dodge_yield_tip)
	local old_dbg = compat_g:Find("Debug Log")
	if old_dbg and old_dbg.Visible then pcall(old_dbg.Visible, old_dbg, false) end
	ui.debug = {Get = function() return false end}
end

-- Other modules (Sniper) hang their settings inside the "Fight" switch's gear.
shared.selfplay_ui = ui

local font = Render.LoadFont("Inter", Enum.FontCreate.FONTFLAG_ANTIALIAS, 600)
--#endregion

--#region State
local TAG = "dc_selfplay"
local ORDER = Enum.UnitOrder
local ISSUER = Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY
local NPC_PREFIX = "npc_dota_dark_carnival_funhouse_event_npc_"
local SHOPKEEPER = NPC_PREFIX .. "funhouse_shopkeeper"
local PLATE = "modifier_dark_carnival_pressure_plate_standing"

local run = {
	on = false,
	task = "off", detail = nil,
	next_think = 0, next_order = 0, last_move = nil,
	-- server events
	arrow = nil, hints = {}, dialog = nil,
	-- airlock bookkeeping, reset when a stage starts
	talked = {}, visits = {}, train_blocked = {}, plate_try = 0, plate_spot = nil, plate_since = 0, airlock = nil,
	old_npcs = {}, old_airlocks = {}, old_npc_pts = {}, old_al_pts = {}, old_plate_pts = {},
	bad_airlocks = {}, entry_airlocks = {}, bad_airlock_npcs = {}, cur_airlock_seen = {npcs = {}, als = {}},
	-- read from the hud
	objectives = {}, in_airlock = false, encounter = "", boss_room = false,
}

local function now()
	return GameRules.GetGameTime()
end

local function in_mode()
	local tc = os.clock()
	if run._in_mode_t and tc < run._in_mode_t then return run._in_mode_v end
	local v = Engine.IsInGame() and Engine.GetLevelNameShort() == "camp"
	run._in_mode_v = v
	run._in_mode_t = tc + 0.25
	return v
end

local function push_shared_log(line)
	local buf = shared.recent_logs
	if not buf then buf = {}; shared.recent_logs = buf end
	local t_now = os.clock()
	buf[#buf + 1] = {t = t_now, s = line}
	-- Keep full last 60 seconds of activity (up to 180 lines) for F8 bug reports
	while #buf > 180 or (#buf > 0 and (t_now - (buf[1].t or 0)) > 62) do
		table.remove(buf, 1)
	end
end
shared.push_log = push_shared_log

local function log(...)
	local gt = (GameRules and GameRules.GetGameTime) and GameRules.GetGameTime() or 0
	local parts = {string.format("%.1f", gt)}
	for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
	local msg = table.concat(parts, " ")
	push_shared_log("[SP] " .. msg)
	if not ui.debug:Get() then return end
	print("[SelfPlay] " .. msg)
end

local function set_task(task, detail)
	if task ~= run.task or detail ~= run.detail then
		local t_now = now()
		local is_combat_flip = (task == "fight" or task == "approach" or task == "evade" or task == "kite")
			and (run.task == "fight" or run.task == "approach" or run.task == "evade" or run.task == "kite")
		if not is_combat_flip or (t_now - (run.last_cflip_log or 0)) >= 0.85 then
			log("task", task, detail or "")
			if is_combat_flip then run.last_cflip_log = t_now end
		end
	end
	run.task, run.detail = task, detail
	shared.cur_task, shared.cur_detail = task, detail
	shared.cur_objectives = run.objectives
end

--#region External Dodger Coordination (Umbrella built-in dodger)
local ext = {
	own_tags = {dc_selfplay = true, dc_combo = true, dc_sniper = true, dc_dodger = true, dc_helper = true},
	yield_orders = {},
	move_orders = {},
	block_orders = {},
	cast_orders = {},
	ctrl_states = {},
	seen_logs = {},
	cb_hits = 0,
	own_added_seen = false,
	sent_pending = false,
	sent_confirmed = false,
	sent_at = 0,
	sent_kind = nil,
	block_cd = 0,
	reason = nil,
	target_pos = nil,
	target_started = 0,
	target_dist0 = 0,
	target_max_until = 0,
	prev_tpos_d = nil,
	stall_ticks = 0,
	last_trigger = -10,
	last_ext_cast = -10,
	last_manual_prep = -10,
	last_manual_order = nil,
	last_cmd = nil,
	prev_pos = nil,
	prev_t = -10,
	prev_dx = 0,
	prev_dy = 0,
	kin_streak = 0,
	kin_dir_x = 0,
	kin_dir_y = 0,
	kin_max_until = 0,
	umb_checked = false,
	umb_main = nil,
	umb_dodge = nil,
	umb_next_poll = 0,
	umb_warn_cached = false,
	umb_warn_logged = false,
	cb_dodger_next = 0,
	cb_dodger_state = nil, -- nil = CallbacksManager unavailable, true/false = "dodger" identifier present
	last_ds_all = 0,
	ds_mine_logged = false,
	ignore_until = 0,
	stuck_pos = nil,
	stuck_since = 0,
	-- Auto-leave & safe-to-leave session state (attached here to stay well below Lua's 200-local limit)
	leave_seen_allies = {},
	leave_dc_since = {},
	leave_start_t = nil,
	leave_countdown_at = nil,
	leave_next_poll = 0,
	leave_dc_cooldown = 0,
	leave_dash_until = 0,
	leave_dash_started = 0,
	leave_dash_next = 0,
	leave_dash_gc_sent = false,
	leave_dash_safe_gc = false,
	sess_safe = false,
	sess_safe_reason = nil,
	sess_want_leave = false,
	sess_was_dc = false,
	sess_next_tick = 0,
	sess_next_leave = 0,
	sess_next_press = 0,
	sess_next_reconn = 0,
	sess_reconn_tries = 0,
	sess_leave_since = nil,
	sess_idle_since = nil,
	sess_status = nil,
}

do
	local function add_orders(dst, names)
		for _, k in ipairs(names) do
			local v = ORDER[k]
			if v ~= nil then dst[v] = true end
		end
	end
	add_orders(ext.yield_orders, {
		"DOTA_UNIT_ORDER_MOVE_TO_POSITION", "DOTA_UNIT_ORDER_MOVE_TO_TARGET",
		"DOTA_UNIT_ORDER_MOVE_TO_DIRECTION", "DOTA_UNIT_ORDER_ATTACK_MOVE",
		"DOTA_UNIT_ORDER_HOLD_POSITION", "DOTA_UNIT_ORDER_STOP",
		"DOTA_UNIT_ORDER_CAST_POSITION", "DOTA_UNIT_ORDER_CAST_TARGET",
		"DOTA_UNIT_ORDER_CAST_NO_TARGET", "DOTA_UNIT_ORDER_CAST_TOGGLE",
	})
	add_orders(ext.move_orders, {
		"DOTA_UNIT_ORDER_MOVE_TO_POSITION", "DOTA_UNIT_ORDER_MOVE_TO_TARGET",
		"DOTA_UNIT_ORDER_MOVE_TO_DIRECTION", "DOTA_UNIT_ORDER_HOLD_POSITION",
		"DOTA_UNIT_ORDER_STOP",
	})
	-- Never include MOVE_TO_TARGET here: NPC/shop/chest right-clicks frequently lag slightly
	-- and must not trigger fake "dodging (Umbrella)" pauses.
	add_orders(ext.block_orders, {
		"DOTA_UNIT_ORDER_MOVE_TO_POSITION",
		"DOTA_UNIT_ORDER_ATTACK_MOVE", "DOTA_UNIT_ORDER_ATTACK_TARGET",
	})
	add_orders(ext.cast_orders, {
		"DOTA_UNIT_ORDER_CAST_POSITION", "DOTA_UNIT_ORDER_CAST_TARGET",
		"DOTA_UNIT_ORDER_CAST_NO_TARGET", "DOTA_UNIT_ORDER_CAST_TOGGLE",
	})
	local ms = Enum.ModifierState
	if ms then
		for _, k in ipairs({
			"MODIFIER_STATE_HEXED", "MODIFIER_STATE_ROOTED",
			"MODIFIER_STATE_COMMAND_RESTRICTED", "MODIFIER_STATE_FEARED",
			"MODIFIER_STATE_TAUNTED", "MODIFIER_STATE_OUT_OF_GAME",
			"MODIFIER_STATE_INVULNERABLE",
		}) do
			local v = ms[k]
			if v ~= nil then ext.ctrl_states[#ext.ctrl_states + 1] = v end
		end
	end
end

function ext.mode()
	return 0
end

function ext.enabled()
	return true
end

function ext.yield_s()
	local ms = tonumber(ui.dodge_yield:Get()) or 550
	if ms < 200 then ms = 200 elseif ms > 1500 then ms = 1500 end
	return ms / 1000
end

function ext.log_once(key, msg)
	if ext.seen_logs[key] then return end
	ext.seen_logs[key] = true
	if Log and Log.Write then Log.Write("[SelfPlay] " .. msg) else print("[SelfPlay] " .. msg) end
end

local function hero_restricted(hero)
	if NPC.IsStunned(hero) or __hero_channel_like(hero) then return true end
	for _, st in ipairs(ext.ctrl_states) do
		if NPC.HasState(hero, st) then return true end
	end
	return false
end

function ext.probe_umbrella()
	if ext.umb_checked then return end
	ext.umb_checked = true
	local function find_switch(paths)
		for _, p in ipairs(paths) do
			local ok, w = pcall(Menu.Find, p[1], p[2], p[3], p[4], p[5], p[6])
			if ok and w and w.Get then return w end
		end
		return nil
	end
	ext.umb_main = find_switch({
		{"Miscellaneous", "Other", "Dark Carnival", "Main", "General", "Enable Dark Carnival"},
		{"Miscellaneous", "Other", "Dark Carnival", "", "Main", "Enable Dark Carnival"},
		{"Miscellaneous", "Other", "Dark Carnival", "Main", "Main", "Enable Dark Carnival"},
		{"Miscellaneous", "Dark Carnival", "", "", "Main", "Enable Dark Carnival"},
		{"Miscellaneous", "Dark Carnival", "Main", "", "Main", "Enable Dark Carnival"},
		{"Miscellaneous", "Other", "Dark Carnival", "", "General", "Enable Dark Carnival"},
		{"Miscellaneous", "Other", "Abuse Mini Games", "Dark Carnival", "Main", "Enable Dark Carnival"},
	})
	ext.umb_dodge = find_switch({
		{"Miscellaneous", "Other", "Dark Carnival", "", "Dodger", "Enable Dodger"},
		{"Miscellaneous", "Other", "Dark Carnival", "", "Main", "Enable Dodger"},
		{"Miscellaneous", "Other", "Dark Carnival", "Main", "Dodger", "Enable Dodger"},
		{"Miscellaneous", "Dark Carnival", "", "", "Dodger", "Enable Dodger"},
		{"Miscellaneous", "Dark Carnival", "", "", "Main", "Enable Dodger"},
		{"Miscellaneous", "Dark Carnival", "Main", "", "Dodger", "Enable Dodger"},
		{"Miscellaneous", "Other", "Abuse Mini Games", "Dark Carnival", "Dodger", "Enable Dodger"},
	})
end

-- Umbrella's Dark Carnival dodger is a diff on top of the built-in "dodger" feature.
-- Poll CallbacksManager.callbacks_identifiers at most every 2.5s (67 callback slots).
function ext.running_dodger(t)
	if t < (ext.cb_dodger_next or 0) then return ext.cb_dodger_state end
	ext.cb_dodger_next = t + 2.5
	local cm = CallbacksManager
	if type(cm) ~= "table" or type(cm.callbacks_identifiers) ~= "table" then
		ext.cb_dodger_state = nil
		return nil
	end
	local ok, active = pcall(function()
		for _, slot in pairs(cm.callbacks_identifiers) do
			if type(slot) == "table" then
				if slot.dodger ~= nil or slot.dark_carnival_dodger ~= nil then
					return true
				end
				for k in pairs(slot) do
					if type(k) == "string" then
						local lk = k:lower()
						if lk:find("dodger", 1, true) and not lk:find("dc_dodger", 1, true) then
							return true
						end
					end
				end
			end
		end
		return false
	end)
	ext.cb_dodger_state = ok and active or nil
	return ext.cb_dodger_state
end

function ext.umb_warn(t)
	if not ext.enabled() then return false end
	if t < ext.umb_next_poll then return ext.umb_warn_cached end
	ext.umb_next_poll = t + 3
	ext.probe_umbrella()
	local cb_on = ext.running_dodger(t)
	local warn = false
	if ext.umb_main then
		local ok, v = pcall(ext.umb_main.Get, ext.umb_main)
		if ok and v == false then warn = true end
	end
	if ext.umb_dodge then
		local ok, v = pcall(ext.umb_dodge.Get, ext.umb_dodge)
		if ok and v == false then warn = true end
	elseif cb_on == false then
		-- Menu.Find didn't match path, but CallbacksManager confirms built-in dodger is not registered
		warn = true
	end
	if cb_on == true and not ext.umb_dodge and not warn then
		ext.log_once("umb_cb_ok", "Detected Umbrella built-in dodger via CallbacksManager (DODGER_SLEEPS sync enabled).")
	end
	ext.umb_warn_cached = warn
	if warn and not ext.umb_warn_logged then
		ext.umb_warn_logged = true
		ext.log_once("umb_off", "External dodger mode is active, but Umbrella's Dark Carnival / Dodger toggle is OFF (enable it in Miscellaneous -> Dark Carnival).")
	end
	return warn
end

function ext.trigger(src, t, order_code, target_pos, dur, is_manual, id_str, hero)
	local until_t = t + dur
	if until_t > (shared.dodge_until or 0) then shared.dodge_until = until_t end
	ext.reason = is_manual and "manual" or "ext"
	ext.last_trigger = t
	run.last_move = nil
	ext.sent_pending = false
	ext.kin_streak = 0
	if target_pos then
		local copy = Vector(target_pos.x, target_pos.y, target_pos.z or 0)
		local d0 = hero and (copy - Entity.GetAbsOrigin(hero)):Length2D() or 0
		if d0 < 20000 then
			ext.target_pos = copy
			ext.target_started = t
			ext.target_dist0 = d0
			ext.target_max_until = t + math.max(1.5, dur * 2.6)
			ext.prev_tpos_d = d0
			ext.stall_ticks = 0
		end
	elseif order_code == ORDER.DOTA_UNIT_ORDER_HOLD_POSITION or order_code == ORDER.DOTA_UNIT_ORDER_STOP or ext.cast_orders[order_code] then
		ext.target_pos = nil
		ext.prev_tpos_d = nil
		if ext.cast_orders[order_code] then ext.last_ext_cast = t end
	end
	if not is_manual then
		local key = src .. ":" .. tostring(id_str or "")
		ext.log_once(key, string.format("External dodger detected (channel=%s, id=%q, order=%s) - yielding for %.0fms",
			tostring(src), tostring(id_str or ""), tostring(order_code), dur * 1000))
	end
	log("ext_yield", src, is_manual and "manual" or (id_str ~= "" and id_str or "ext"), tostring(order_code), string.format("%.2fs", dur))
end

-- Never yield to external dodging backstage between waves or while shopping/in a dialog.
function ext.safe_no_dodge(t)
	if run.in_airlock or run.dialog ~= nil then return true end
	if t and t < (ext.ignore_until or 0) then return true end
	return false
end

function ext.clear_dodge()
	shared.dodge_until = 0
	ext.target_pos = nil
	ext.prev_tpos_d = nil
	ext.stall_ticks = 0
	ext.kin_streak = 0
	ext.kin_max_until = 0
	ext.sent_pending = false
	ext.stuck_pos = nil
	ext.stuck_since = 0
	if ext.reason ~= "manual" then ext.reason = nil end
end

function ext.on_order(src, data)
	if not ext.enabled() or not data or not in_mode() then return end
	local id = type(data.identifier) == "string" and data.identifier or ""
	if id == TAG and src == "added" then
		ext.own_added_seen = true
		ext.sent_confirmed = true
		ext.sent_pending = false
		return
	end
	if ext.own_tags[id] then return end
	local hero = Heroes.GetLocal()
	if not hero or not Entity.IsAlive(hero) then return end
	if data.npc and data.npc ~= hero then return end
	local lp = Players.GetLocal()
	if data.player and lp and data.player ~= lp then return end

	local ord = data.order
	local t = now()
	local is_manual = false
	if id == "" then
		local clicking = Input.IsKeyDown(Enum.ButtonCode.KEY_MOUSE1) or Input.IsKeyDown(Enum.ButtonCode.KEY_MOUSE2)
		if clicking or (src == "added" and t - ext.last_manual_prep < 0.09 and ord == ext.last_manual_order) then
			if src == "prep" then
				ext.last_manual_prep = t
				ext.last_manual_order = ord
			end
			if not (ui.enable:Get() and run.on and ui.yield_manual:Get()) then return end
			if not ext.yield_orders[ord] and ord ~= ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET then return end
			is_manual = true
		else
			-- No identifier and no mouse click: this is another userscript fighting for control
			-- (Jungle Bot / AutoStacker / Sniper / etc.). Yielding to it kept Self-Play stuck in
			-- "dodging" forever while that script spammed orders. Real dodgers (Umbrella's DC
			-- dodger) pass an identifier, so ignore unidentified non-manual orders.
			return
		end
	else
		if not ext.yield_orders[ord] then return end
	end

	-- Backstage between waves / inside shop dialog: ignore all non-manual external orders
	-- so auxiliary scripts or stale Umbrella Dodger orders can never freeze the bot AFK.
	if not is_manual and ext.safe_no_dodge(t) then return end

	local tpos
	if (ord == ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION or ord == ORDER.DOTA_UNIT_ORDER_ATTACK_MOVE) and data.position then
		if data.position.x ~= 0 or data.position.y ~= 0 then tpos = data.position end
	elseif ord == ORDER.DOTA_UNIT_ORDER_MOVE_TO_TARGET and data.target and Entity.IsEntity(data.target) then
		tpos = Entity.GetAbsOrigin(data.target)
	end

	if not is_manual and (id ~= "" or ext.move_orders[ord]) then
		ext.cb_hits = ext.cb_hits + 1
	end
	local dur = ext.yield_s()
	if is_manual then dur = math.max(0.55, dur) end
	ext.trigger(src, t, ord, tpos, dur, is_manual, id, hero)
end

local function ext_clear_line(from, ux, uy, z)
	local px, py = -uy, ux
	for _, step_d in ipairs({60, 120, 180}) do
		local x, y = from.x + ux * step_d, from.y + uy * step_d
		if not GridNav.IsTraversable(Vector(x, y, z)) or (shared.blocked_at and shared.blocked_at(x, y)) then
			return false
		end
		if step_d <= 120 then
			for _, side in ipairs({-32, 32}) do
				local sx, sy = x + px * side, y + py * side
				if not GridNav.IsTraversable(Vector(sx, sy, z)) or (shared.blocked_at and shared.blocked_at(sx, sy)) then
					return false
				end
			end
		end
	end
	return true
end

function ext.tick(hero, t)
	if not ext.enabled() then return end
	if not Entity.IsAlive(hero) then
		ext.prev_pos = nil
		ext.target_pos = nil
		ext.sent_pending = false
		ext.kin_streak = 0
		ext.stuck_pos = nil
		ext.stuck_since = 0
		return
	end
	local pos = Entity.GetAbsOrigin(hero)

	-- Backstage between waves or open shop/NPC dialog: immediately drop any non-manual dodger yield.
	if ext.safe_no_dodge(t) and ext.reason ~= "manual" then
		ext.clear_dodge()
		ext.prev_pos = pos
		ext.prev_t = t
		return
	end

	-- 0) Direct sync with Umbrella's built-in Dodger via DODGER_SLEEPS (DC dodger is a diff on top of it).
	-- Reacts on the exact frame Dodger fires (0ms latency) and pauses while Dodger destroys a mine.
	-- NEVER truncates Umbrella's ALL sleep: sawblades & similar lethal telegraphs get the real dodger's full control.
	-- Only triggers on rising edge during active danger (bonus room / dodge window / danger cone / enemies near).
	local ds = DODGER_SLEEPS
	if type(ds) == "table" and ext.running_dodger(t) ~= false then
		local destroying_mine = false
		if type(ds.is_destroying_mine) == "function" then
			local ok_m, dm = pcall(ds.is_destroying_mine, hero)
			destroying_mine = (ok_m and dm == true)
		end
		if destroying_mine then
			ext.trigger("dodger_mine", t, nil, nil, 0.28, false, "dodger_mine", hero)
		else
			local all_t = tonumber(ds.ALL) or 0
			local ok_gt, gt = pcall(GameRules.GetGameTime)
			gt = (ok_gt and type(gt) == "number") and gt or 0
			if all_t <= gt or all_t < (ext.last_ds_all or 0) - 5 then
				ext.last_ds_all = all_t
			elseif all_t > (ext.last_ds_all or 0) + 0.01 then
				local rem = all_t - gt
				ext.last_ds_all = all_t
				if rem > 0 and not hero_restricted(hero) then
					local in_bonus = run.encounter ~= "" and run.encounter:find("^bonus_") ~= nil
					local near_threat = in_bonus or (t < (shared.dodge_until or 0))
						or (shared.danger_at and (shared.danger_at(pos.x, pos.y) or 0) > 0)
						or #fight.enemies(hero, pos, 1600) > 0
					if near_threat then
						-- NEVER truncate Umbrella's own ALL sleep on sawblades/lethal waves: give the real dodger full control
						ext.trigger("dodger_sleep", t, nil, nil, math.min(rem + 0.05, 2.5), false, "dodger_sleep", hero)
					end
				end
			end
		end
	end

	-- 1) Detect when an external OnPrepareUnitOrders filter blocked our move/attack order.
	-- Use a generous 0.18s threshold (so normal latency doesn't false-trigger) and only during active danger
	-- (enemies nearby, Puppet King spotlight, or bonus minigame).
	if ext.sent_pending and ext.own_added_seen and not ext.sent_confirmed and t - ext.sent_at >= 0.18 then
		local age = t - ext.sent_at
		local sk = ext.sent_kind
		ext.sent_pending = false
		if age < 0.45 and t >= ext.block_cd and ext.block_orders[sk] and not hero_restricted(hero) then
			local in_bonus = run.encounter ~= "" and run.encounter:find("^bonus_") ~= nil
			local near_threat = in_bonus or (shared.danger_at and (shared.danger_at(pos.x, pos.y) or 0) > 0)
				or #fight.enemies(hero, pos, 1500) > 0
			if near_threat then
				ext.block_cd = t + 0.30
				ext.trigger("blocked", t, sk, nil, math.min(ext.yield_s(), 0.45), false, "order_blocked", hero)
			end
		end
	elseif ext.sent_pending and t - ext.sent_at >= 0.5 then
		ext.sent_pending = false
	end

	-- 2) Track active external dodge destination (extends smoothly during long dodges / Follow Spotlight)
	local dodging = t < (shared.dodge_until or 0)
	if dodging and ext.target_pos then
		local d = (ext.target_pos - pos):Length2D()
		if d > 60 and NPC.IsRunning(hero) and t < ext.target_max_until then
			if not ext.prev_tpos_d or d < ext.prev_tpos_d - 6 then
				ext.stall_ticks = 0
				local next_u = math.min(ext.target_max_until, t + 0.25)
				if next_u > (shared.dodge_until or 0) then shared.dodge_until = next_u end
			else
				ext.stall_ticks = ext.stall_ticks + 1
			end
			ext.prev_tpos_d = d
		elseif not NPC.IsRunning(hero) and t - ext.target_started >= 0.45 then
			-- Hero stopped running (arrived, blocked, or false dodge trigger): release yield quickly
			shared.dodge_until = math.min(shared.dodge_until or t, t + 0.10)
			ext.target_pos = nil
			ext.prev_tpos_d = nil
		end
	elseif not dodging then
		ext.target_pos = nil
		ext.prev_tpos_d = nil
		ext.reason = nil
		ext.kin_max_until = 0
	end

	-- 3) Kinematic fallback (catches native C++ dodgers that bypass Lua order callbacks)
	local is_phys_bonus = run.encounter ~= "" and run.encounter:find("^bonus_") ~= nil and run.encounter ~= "bonus_player_battle"
	local skip_kin = run.task == "sideshow" or is_phys_bonus or run.in_airlock
		or run.dialog ~= nil or hero_restricted(hero) or (t - ext.last_ext_cast < 0.5)
	if ext.prev_pos and not skip_kin then
		local dt = t - ext.prev_t
		if dt >= 0.06 and dt <= 0.30 then
			local dx, dy = pos.x - ext.prev_pos.x, pos.y - ext.prev_pos.y
			local step = math.sqrt(dx * dx + dy * dy)
			if step > 220 then
				-- blink / knockback / teleport
				ext.kin_streak = 0
			elseif dodging and ext.kin_max_until > t and not ext.target_pos and NPC.IsRunning(hero) and step >= 26 then
				local ux, uy = dx / step, dy / step
				if ux * ext.kin_dir_x + uy * ext.kin_dir_y > 0.65 then
					local next_u = math.min(ext.kin_max_until, t + 0.22)
					if next_u > (shared.dodge_until or 0) then shared.dodge_until = next_u end
				end
			elseif not dodging and ext.last_cmd and NPC.IsRunning(hero) and step >= 26 then
				local cmd = ext.last_cmd
				local age = t - cmd.t
				if age >= 0.14 and age <= 1.2 then
					local ux, uy = dx / step, dy / step
					local pstep = math.sqrt(ext.prev_dx * ext.prev_dx + ext.prev_dy * ext.prev_dy)
					local aligned = pstep < 10 or ((ux * ext.prev_dx + uy * ext.prev_dy) / pstep > 0.5)
					local suspect = nil
					if cmd.kind == ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET and cmd.target and Entity.IsEntity(cmd.target) and Entity.IsAlive(cmd.target) then
						local tp = Entity.GetAbsOrigin(cmd.target)
						local tx, ty = tp.x - ext.prev_pos.x, tp.y - ext.prev_pos.y
						local td = math.sqrt(tx * tx + ty * ty)
						local ar = (NPC.GetAttackRange(hero) or 150) + (NPC.GetHullRadius(hero) or 24) + (NPC.GetHullRadius(cmd.target) or 24)
						if td > 1 and td <= ar + 75 and (ux * tx + uy * ty) / td < 0.25 then
							suspect = "kin_atk"
						end
					elseif ext.cb_hits == 0 and step >= 34 and cmd.pos
						and (cmd.kind == ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION or cmd.kind == ORDER.DOTA_UNIT_ORDER_ATTACK_MOVE) then
						local tx, ty = cmd.pos.x - ext.prev_pos.x, cmd.pos.y - ext.prev_pos.y
						local td = math.sqrt(tx * tx + ty * ty)
						if td > 140 then
							local cux, cuy = tx / td, ty / td
							-- > 95 deg deviation while wide straight corridor ahead is clear
							if (ux * cux + uy * cuy) < -0.087 and ext_clear_line(ext.prev_pos, cux, cuy, pos.z) then
								suspect = "kin_move"
							end
						end
					end
					if suspect and aligned then
						ext.kin_streak = ext.kin_streak + 1
						if ext.kin_streak >= 2 then
							local dur = ext.yield_s()
							ext.kin_dir_x, ext.kin_dir_y = ux, uy
							ext.kin_max_until = t + math.max(0.85, dur * 1.6)
							ext.trigger(suspect, t, "kinematic", nil, dur, false, suspect, hero)
						end
					else
						ext.kin_streak = 0
					end
				else
					ext.kin_streak = 0
				end
			else
				ext.kin_streak = 0
			end
			ext.prev_dx, ext.prev_dy = dx, dy
		else
			ext.kin_streak = 0
			ext.prev_dx, ext.prev_dy = 0, 0
		end
	else
		ext.kin_streak = 0
	end
	ext.prev_pos = Vector(pos.x, pos.y, pos.z)
	ext.prev_t = t
end

function ext.reset()
	ext.sent_pending = false
	ext.sent_confirmed = false
	ext.sent_kind = nil
	ext.reason = nil
	ext.target_pos = nil
	ext.prev_tpos_d = nil
	ext.stall_ticks = 0
	ext.last_cmd = nil
	ext.prev_pos = nil
	ext.prev_t = -10
	ext.prev_dx, ext.prev_dy = 0, 0
	ext.kin_streak = 0
	ext.kin_max_until = 0
	ext.cb_hits = 0
	ext.own_added_seen = false
	ext.seen_logs = {}
	ext.umb_warn_logged = false
	ext.ignore_until = 0
	ext.stuck_pos = nil
	ext.stuck_since = 0
	ext.leave_seen_allies = {}
	ext.leave_dc_since = {}
	ext.leave_start_t = nil
	ext.leave_countdown_at = nil
	ext.leave_next_poll = 0
	ext.leave_dc_cooldown = 0
	shared.dodge_until = 0
end

-- Safe-to-leave chat event handler (DOTA_UM_ChatEvent = 466 & optional OnChatEvent callback).
-- Matches both numeric enum values and protobuf3 JSON enum names.
ext.SAFE_CHAT_EVENTS = {
	[21] = true, CHAT_MESSAGE_SAFE_TO_LEAVE = true,
	[40] = true, CHAT_MESSAGE_SAFE_TO_LEAVE_ABANDONER = true,
	[48] = true, CHAT_MESSAGE_SAFE_TO_LEAVE_ABANDONER_EARLY = true,
	[82] = true, CHAT_MESSAGE_CAN_QUIT_WITHOUT_ABANDON = true,
}
ext.UNSAFE_CHAT_EVENTS = {
	[83] = true, CHAT_MESSAGE_RANKED_GAME_STILL_SCORED_LEAVERS_GET_LOSS = true,
}

function ext.on_chat_event(kind)
	if kind == nil then return end
	if not in_mode() then return end
	if ext.SAFE_CHAT_EVENTS[kind] then
		if not ext.sess_safe then
			Log.Write("[SelfPlay session] Матч Safe to Leave (chat event " .. tostring(kind) .. ")")
		end
		ext.sess_safe = true
		ext.sess_safe_reason = "chat:" .. tostring(kind)
	elseif ext.UNSAFE_CHAT_EVENTS[kind] then
		-- Note: event 83 is ranked-only ("still scored"); log and ignore only outside scored PvE wait
		if ext.sess_safe then
			Log.Write("[SelfPlay session] Получено chat event 83 (still scored); снимаем флаг safe до проверки DOTAPlay")
		end
		ext.sess_safe = false
	end
end

function ext.set_session_status(text)
	if ext.sess_status == text then return end
	ext.sess_status = text
	if ui.leave_status then
		pcall(function() ui.leave_status:ForceLocalization(S.session_lbl .. text) end)
	end
end

function ext.activate_play_btn(play, id)
	if not (play and Engine and Engine.RunScript) then return false end
	local js = "(function(){var b=$('#" .. id .. "');if(b&&b.IsValid&&b.IsValid()&&b.visible!==false&&b.enabled!==false){$.DispatchEvent('Activated',b,'mouse');return;}var c=$.GetContextPanel();if(c&&c.FindChildTraverse){var p=c.FindChildTraverse('" .. id .. "');if(p&&p.IsValid&&p.IsValid()&&p.visible!==false&&p.enabled!==false){$.DispatchEvent('Activated',p,'mouse');}}})();"
	local ok = pcall(Engine.RunScript, js, play)
	return ok == true
end

function ext.confirm_safe_leave_popup(allow_abandon_btn)
	if not (Panorama and Engine and Engine.RunScript) then return end
	local ok_p, dash = pcall(Panorama.GetPanelByName, "DotaDashboard", false)
	if not (ok_p and dash) then return end
	local btn_list = allow_abandon_btn
		and '["LeaveButton","OKButton","ConfirmButton","SubmitButton","AbandonButton"]'
		or '["LeaveButton","OKButton","ConfirmButton","SubmitButton"]'
	local js = "(function(){var r=$.GetContextPanel();if(!r||!r.FindChildTraverse)return;var pm=r.FindChildTraverse('PopupManager');if(!pm)return;var ids=" .. btn_list .. ";for(var i=0;i<ids.length;i++){var b=pm.FindChildTraverse(ids[i]);if(b&&b.IsValid&&b.IsValid()&&b.visible&&b.enabled!==false&&b.actuallayoutwidth>2&&b.actuallayoutheight>2){$.DispatchEvent('Activated',b,'mouse');return;}}})();"
	pcall(Engine.RunScript, js, dash)
end

-- Auto-leave when match is Safe to Leave OR when teammates abandon/disconnect (prevents standing AFK all night).
-- Modes: 0=Off, 1=Alone (all left), 2=2+ left, 3=Any (1+) left.
function ext.check_auto_leave(hero, t)
	if not ui.enable:Get() or not run.on then
		ext.leave_countdown_at = nil
		return false
	end
	if in_mode() then ext.sess_was_dc = true end

	-- 1) Official Safe-to-Leave chat event (fast 5s countdown, can be cancelled with Pause key)
	local safe_on = ui.safe_leave and ui.safe_leave:Get()
	if safe_on and ext.sess_safe then
		if not ext.leave_countdown_at then
			ext.leave_countdown_at = t + 5
			ext.leave_dash_safe_gc = false
			Log.Write("[SelfPlay session] Safe to Leave — выход через 5с (нажмите паузу для отмены).")
		end
	else
		-- 2) Teammate abandon / prolonged disconnect check
		local mode = ui.auto_leave and ui.auto_leave:Get() or 0
		-- Remember the match start even when the mode is off, so switching the
		-- mode later does not restart the 45s guard.
		if not ext.leave_start_t then ext.leave_start_t = t end
		-- Poll even when the mode is off so we remember the teammates.
		if t >= (ext.leave_next_poll or 0) then
			ext.leave_next_poll = t + 1.5
			local lp = Players.GetLocal()
			local my_team = hero and Entity.GetTeamNum(hero) or (lp and Entity.GetTeamNum(lp))
			if my_team and Players and Players.GetAll and Player and Player.GetPlayerData then
				local ok_all, plist = pcall(Players.GetAll)
				if ok_all and type(plist) == "table" then
					local seen = ext.leave_seen_allies
					local dc_since = ext.leave_dc_since
					local dc_wait = ui.leave_dc_wait and ui.leave_dc_wait:Get() or 240
					local total, left_cnt, abandoned_cnt = 0, 0, 0
					for _, p in ipairs(plist) do
						if p ~= lp then
							local ok_tm, pteam = pcall(Entity.GetTeamNum, p)
							if ok_tm and pteam == my_team then
								local ok_pd, pd = pcall(Player.GetPlayerData, p)
								local fake = (ok_pd and type(pd) == "table") and pd.fakeClient or nil
								local is_fake = (fake == true) or (fake == 1)
									or (type(fake) == "string" and (fake:lower() == "true" or fake == "1"))
								local gone = (not ok_pd) or type(pd) ~= "table" or pd.valid == false or is_fake
								local cs = 0
								if not gone then
									-- DOTAConnectionState_t: 2=CONNECTED, 3=DISCONNECTED, 4=ABANDONED, 5=LOADING, 6=FAILED
									-- GetPlayerData may return the enum as a number or as its string name.
									local raw_cs = pd.connectionState
									cs = tonumber(raw_cs) or 0
									if cs == 0 and type(raw_cs) == "string" then
										local s = raw_cs:upper()
										if s:find("DISCONNECT", 1, true) then cs = 3
										elseif s:find("ABANDON", 1, true) then cs = 4
										elseif s:find("FAIL", 1, true) then cs = 6
										elseif s:find("CONNECT", 1, true) or s:find("LOAD", 1, true) then cs = 2
										end
									end
								end
								local ok_id, pid = pcall(Player.GetPlayerID, p)
								local key = (ok_id and pid ~= nil and pid >= 0) and pid or Entity.GetIndex(p)
								if not gone then seen[key] = true end
								if seen[key] then
									total = total + 1
									if gone or cs == 4 or cs == 6 then
										left_cnt = left_cnt + 1
										abandoned_cnt = abandoned_cnt + 1
										dc_since[key] = nil
									elseif cs == 3 then
										if not dc_since[key] then dc_since[key] = t end
										-- "Any left" reacts to a disconnect right away (5s grace).
										local wait = (mode == 3) and math.min(dc_wait, 5) or dc_wait
										if t - dc_since[key] >= wait then left_cnt = left_cnt + 1 end
									else
										dc_since[key] = nil
									end
								end
							end
						end
					end
					-- Only arm after 45s in match and when we actually started with at least 1 human teammate
					local need = (mode == 1 and total) or (mode == 2 and 2) or 1
					local triggered = (mode ~= 0) and (t - (ext.leave_start_t or t) >= 45) and total >= 1 and left_cnt >= need
					if mode == 0 then
						ext.leave_countdown_at = nil
					elseif triggered then
						ext.leave_dash_safe_gc = (total >= 1 and abandoned_cnt >= total)
						if abandoned_cnt >= 1 and safe_on then
							-- Official teammate Abandon in Dark Carnival usually flips match Safe to Leave
							ext.sess_safe = true
							ext.sess_safe_reason = "ally_abandon"
						end
						if not ext.leave_countdown_at then
							ext.leave_countdown_at = t + 15
							Log.Write(string.format(
								"[SelfPlay] Авто-выход через 15с: вышли %d/%d союзников (abandon=%d). Нажмите паузу для отмены.",
								math.floor(left_cnt), math.floor(total), math.floor(abandoned_cnt)))
						end
					elseif ext.leave_countdown_at then
						Log.Write("[SelfPlay] Авто-выход отменён: союзник вернулся в игру.")
						ext.leave_countdown_at = nil
					end
				end
			end
		end
	end
	if ext.leave_countdown_at then
		local rem = math.ceil(ext.leave_countdown_at - t)
		if rem <= 0 then
			ext.leave_countdown_at = nil
			if t < (ext.leave_dc_cooldown or 0) then return true end
			ext.leave_dc_cooldown = t + 10
			local real_now = os.clock()
			ext.sess_want_leave = (ui.leave_abandon == nil or ui.leave_abandon:Get())
			ext.sess_leave_since = nil
			ext.sess_next_press = 0
			ext.sess_next_leave = real_now + 10
			ext.leave_dash_started = real_now
			ext.leave_dash_until = real_now + 35
			ext.leave_dash_gc_sent = false
			Log.Write(string.format("[SelfPlay session] Выполняем disconnect (safe=%s, reason=%s).",
				tostring(ext.sess_safe), tostring(ext.sess_safe_reason or "allies_left")))
			shared.tg_safe_leave = true
			if Engine and Engine.ExecuteCommand then
				pcall(Engine.ExecuteCommand, "disconnect")
			end
			return true
		end
		set_task("leaving", math.max(1, rem))
	end
	return false
end

-- Runs BOTH in-game AND on the main menu (called from OnUpdateEx!).
-- Uses DOTAPlay Panorama classes (Connecting / CanReconnect / CanSafeLeaveGame / CanAbandonGame):
--   - Presses SafeLeaveButton ONLY when CanSafeLeaveGame is set and CanAbandonGame is NOT set!
--   - If Safe Leave is not offered within 20s while CanReconnect is visible -> auto-reconnects to avoid penalty/LP.
--   - Also auto-reconnects on unexpected disconnects from Dark Carnival with exponential backoff (5->60s).
function ext.tick_session()
	local rt = os.clock()
	if rt < (ext.sess_next_tick or 0) then return end
	ext.sess_next_tick = rt + 1.0

	local in_game = Engine and Engine.IsInGame and Engine.IsInGame()
	if in_game then
		if in_mode() then ext.sess_was_dc = true end
		ext.sess_reconn_tries, ext.sess_idle_since, ext.sess_leave_since = 0, nil, nil
		if in_mode() and ext.sess_safe and ui.enable and ui.enable:Get() and run.on
			and ui.safe_leave and ui.safe_leave:Get() and not ext.leave_countdown_at
			and rt >= (ext.sess_next_leave or 0) then
			-- Backup trigger in case OnUpdate didn't run the disconnect while paused/transitioning
			ext.sess_next_leave = rt + 10
			ext.sess_want_leave = (ui.leave_abandon == nil or ui.leave_abandon:Get())
			ext.leave_dash_started = rt
			ext.leave_dash_until = rt + 35
			Log.Write("[SelfPlay session] Safe to Leave (backup): выполняем disconnect.")
			pcall(Engine.ExecuteCommand, "disconnect")
			ext.set_session_status(S.sess.leaving)
			return
		end
		ext.set_session_status((in_mode() and ext.sess_safe) and S.sess.in_safe or S.sess.in_match)
		return
	end

	-- Only automate DOTAPlay SafeLeave/Reconnect for our own Dark Carnival sessions (never touch regular ranked!)
	local want_leave_flag = (ext.sess_want_leave or (ext.sess_safe and ui.safe_leave and ui.safe_leave:Get()))
		and (ui.leave_abandon == nil or ui.leave_abandon:Get())
	if not ext.sess_was_dc and not want_leave_flag then
		ext.set_session_status(S.sess.idle)
		return
	end

	local ok_pl, play = pcall(function() return Panorama and Panorama.GetPanelByName("DOTAPlay", true) end)
	if not (ok_pl and play) then
		ext.set_session_status(S.sess.waiting_play)
		return
	end
	local function has_cls(cls)
		local ok, v = pcall(function() return play:IsValid() and play:HasClass(cls) end)
		return ok and v == true
	end
	if has_cls("Connecting") then
		ext.sess_idle_since = nil
		ext.set_session_status(S.sess.reconnecting)
		return
	end

	local can_reconnect = has_cls("CanReconnect")
	local can_abandon = has_cls("CanAbandonGame")
	local can_safe_leave = has_cls("CanSafeLeaveGame") and not can_abandon
	if can_reconnect or can_safe_leave then ext.sess_idle_since = nil end

	-- 1) Strictly safe leave via DOTAPlay's SafeLeaveButton (never presses Abandon!)
	if want_leave_flag and can_safe_leave then
		if rt >= (ext.sess_next_press or 0) then
			ext.sess_next_press = rt + 4.0
			Log.Write("[SelfPlay session] Нажимаем SafeLeaveButton (CanSafeLeaveGame, без штрафа).")
			ext.confirm_safe_leave_popup(false)
			ext.activate_play_btn(play, "SafeLeaveButton")
		else
			-- Confirm popup quickly on the next 1s tick if SafeLeaveButton opened a confirmation dialog
			ext.confirm_safe_leave_popup(false)
		end
		ext.set_session_status(S.sess.leaving)
		return
	end

	-- 2) Custom-game fallback ONLY when every single teammate already had official Abandon (connectionState==4/6)
	-- and DOTAPlay didn't flag CanAbandonGame (or after waiting 14s on post-disconnect menu)
	if want_leave_flag and ext.leave_dash_safe_gc and not can_abandon and rt >= (ext.sess_next_press or 0) then
		ext.sess_next_press = rt + 4.0
		ext.confirm_safe_leave_popup(false)
		ext.activate_play_btn(play, "SafeLeaveButton")
		ext.activate_play_btn(play, "LeaveGameButton")
		ext.set_session_status(S.sess.leaving)
		return
	end

	-- 3) CanReconnect visible while Safe Leave is NOT offered: wait up to 20s, then auto-reconnect to prevent LP/penalty!
	if can_reconnect then
		if want_leave_flag then
			ext.sess_leave_since = ext.sess_leave_since or rt
			local waited = rt - ext.sess_leave_since
			if waited < 20 then
				-- Also confirm any already-open non-abandon leave modal just in case
				ext.confirm_safe_leave_popup(false)
				ext.set_session_status(string.format(S.sess.waiting_safe, math.max(1, math.ceil(20 - waited))))
				return
			end
			Log.Write("[SelfPlay session] Safe Leave не появился за 20с (can_abandon=" .. tostring(can_abandon) .. ") — возвращаемся в матч, чтобы избежать штрафа!")
			ext.sess_want_leave, ext.sess_safe, ext.sess_leave_since = false, false, nil
			ext.leave_dash_until, ext.leave_dash_safe_gc = 0, false
		end
		if not (ui.auto_reconnect and ui.auto_reconnect:Get()) then
			ext.set_session_status(S.sess.dc_off)
			return
		end
		if rt >= (ext.sess_next_reconn or 0) then
			ext.sess_reconn_tries = (ext.sess_reconn_tries or 0) + 1
			local delay = math.min(60, 5 * (2 ^ math.min(ext.sess_reconn_tries - 1, 4)))
			ext.sess_next_reconn = rt + delay
			Log.Write(string.format("[SelfPlay session] Попытка реконнекта #%d (след. через %ds).",
				math.floor(ext.sess_reconn_tries), math.floor(delay)))
			ext.activate_play_btn(play, "ReconnectButton")
		end
		ext.set_session_status(string.format(S.sess.reconnect_try, math.floor(math.max(1, ext.sess_reconn_tries or 1))))
		return
	end

	-- 4) Back on clean main menu (left match cleanly or game ended): reset session after 5s idle
	ext.sess_idle_since = ext.sess_idle_since or rt
	if rt >= ext.sess_idle_since + 5 then
		ext.sess_safe, ext.sess_safe_reason, ext.sess_want_leave = false, nil, false
		ext.sess_leave_since, ext.sess_reconn_tries, ext.sess_next_reconn, ext.sess_next_press = nil, 0, 0, 0
		ext.leave_dash_until, ext.leave_dash_safe_gc, ext.leave_dash_gc_sent = 0, false, false
		ext.sess_was_dc = false
	end
	ext.set_session_status(S.sess.idle)
end

-- Smooth native client-side camera hold (+dota_camera_center_on_hero / -dota_camera_center_on_hero)
-- without per-frame Engine.LookAt teleporting. Sends console commands strictly on state transitions.
ext.cam_held = false

function ext.update_camera(hero)
	local enabled = ui.enable and ui.enable:Get() and run.on and ui.lock_camera and ui.lock_camera:Get() and in_mode()
	local k_m3 = Enum and Enum.ButtonCode and Enum.ButtonCode.KEY_MOUSE3
	local holding_pan = k_m3 ~= nil and Input and Input.IsKeyDown and Input.IsKeyDown(k_m3)
	local target = enabled and not holding_pan and Engine and Engine.IsInGame() and (hero or Heroes.GetLocal()) or nil
	local hold = target ~= nil and target ~= false and Entity.IsEntity(target) and Entity.IsAlive(target)
	if ext.cam_held == hold then return end
	ext.cam_held = hold
	if Engine and Engine.ExecuteCommand then
		pcall(Engine.ExecuteCommand, hold and "+dota_camera_center_on_hero" or "-dota_camera_center_on_hero")
	end
end

function ext.release_camera()
	if not ext.cam_held then return end
	ext.cam_held = false
	if Engine and Engine.ExecuteCommand then
		pcall(Engine.ExecuteCommand, "-dota_camera_center_on_hero")
	end
end
--#endregion
--#endregion

--#region Orders
local function hero_and_player()
	return Heroes.GetLocal(), Players.GetLocal()
end

-- Dark Carnival interact order (user-provided capture snippet).
-- Player.PrepareUnitOrders(player, 43, outpostEntity, Vector(0,0,0), nil,
--     Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_HERO_ONLY, hero, false, true, true, t)
-- The target must be the INTERACTABLE entity itself (outpost / chest), never a watch tower.
-- Returns true when the order was issued; callers fall back to ATTACK_TARGET on failure.
local function order_interact(target)
	local hero, player = hero_and_player()
	if not hero or not player or not target then return false end
	local t = now()
	local cb = ext.enabled()
	run.last_move = nil
	ext.last_cmd = nil
	local ok = pcall(function()
		Player.PrepareUnitOrders(player, 43, target, Vector(0, 0, 0), nil,
			Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_HERO_ONLY, hero, false, false, cb, true, TAG)
	end)
	if not ok then return false end
	run.interact_last = {t = t}
	local ok_nm, nm = pcall(NPC.GetUnitName, target)
	log("order", 43, (ok_nm and nm) or "")
	return true
end


-- A walk from `from` toward `dest` cut short of the first telegraphed hazard the Dodger tracks
-- (boss claws and circles). nil: the hazard starts right in front of us, so don't walk at all.
---@param from Vector
---@param dest Vector
---@param short number? stop this much before dest anyway (attack range)
---@return Vector?
local function hazard_clip(from, dest, short)
	local danger = shared.danger_at
	if not danger or run.encounter == "bonus_tight_rope" then return dest end
	-- already inside one: getting out is the Dodger's call
	if danger(from.x, from.y) > 0 then return dest end
	local dx, dy = dest.x - from.x, dest.y - from.y
	local len = math.sqrt(dx * dx + dy * dy) - (short or 0)
	if len < 30 then return dest end
	local ux, uy = dx / (len + (short or 0)), dy / (len + (short or 0))
	local check = math.min(len, 700)
	local step = 50
	local d = step
	while d <= check do
		if danger(from.x + ux * d, from.y + uy * d) > 0 then
			local stop = d - 80
			if stop < 40 then return nil end
			return Vector(from.x + ux * stop, from.y + uy * stop, dest.z)
		end
		d = d + step
	end
	return dest
end

local function order(kind, target, pos, ability, skip_clip)
	local hero, player = hero_and_player()
	local t = now()
	local mode = ext.mode()
	local cb = mode ~= 2
	local walk = kind == ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION or kind == ORDER.DOTA_UNIT_ORDER_ATTACK_MOVE
	local chase = kind == ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET and target
	-- not with mobs on us: holding at a hazard's edge gets the hero boxed in
	local from = Entity.GetAbsOrigin(hero)
	local pressed = (walk or chase) and #fight.enemies(hero, from, 450) >= 2
	-- skip_clip: "interact right-click" (outpost capture / unicycle & globe mount / chest channel) MUST stay
	-- an ATTACK_TARGET order — hazard_clip would otherwise rewrite it into a harmless MOVE_TO_POSITION!
	if mode ~= 0 and ((walk and pos) or chase) and not pressed and not skip_clip then
		local dest = walk and pos or Entity.GetAbsOrigin(target)
		local clipped = hazard_clip(from, dest, chase and (NPC.GetAttackRange(hero) + 60) or nil)
		if not clipped then
			-- wait at the edge for it to land — but don't freeze tick after tick:
			-- try to slide perpendicular around the hazard first (user report: stand-AFK / 1s-walk stutters).
			if t >= (run.hazard_slide or 0) then
				local ddx, ddy = dest.x - from.x, dest.y - from.y
				local dl = math.sqrt(ddx * ddx + ddy * ddy)
				if dl > 1 then
					local ux, uy = ddx / dl, ddy / dl
					for _, s in ipairs({1, -1}) do
						local px, py = from.x - uy * 170 * s, from.y + ux * 170 * s
						local ok_g = (not GridNav.IsTraversable) or GridNav.IsTraversable(Vector(px, py, from.z))
						if ok_g and (not shared.danger_at or shared.danger_at(px, py) <= 0) then
							Player.PrepareUnitOrders(player, ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, Vector(px, py, from.z), nil, ISSUER, hero, false, false, cb, true, TAG)
							run.hazard_slide = t + 1.0
							run.next_order = t + 0.3
							log("hazard edge, sliding aside")
							return
						end
					end
				end
			end
			if t >= (run.hazard_hold or 0) then
				run.hazard_hold = t + 0.5
				Player.PrepareUnitOrders(player, ORDER.DOTA_UNIT_ORDER_HOLD_POSITION, nil, Vector(0, 0, 0), nil, ISSUER, hero, false, false, cb, true, TAG)
				log("hazard ahead, holding")
			end
			run.next_order = t + 0.15
			return
		end
		if walk and clipped ~= dest then pos = clipped end
		-- the target stands past a hazard: walk up to its edge instead of through
		if chase and clipped ~= dest then kind, target, pos = ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, clipped end
	end
	if cb and ext.block_orders[kind] then
		ext.sent_pending = true
		ext.sent_confirmed = false
		ext.sent_at = t
		ext.sent_kind = kind
	else
		ext.sent_pending = false
	end
	if kind == ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION or kind == ORDER.DOTA_UNIT_ORDER_ATTACK_MOVE then
		ext.last_cmd = pos and {kind = kind, pos = Vector(pos.x, pos.y, pos.z or 0), t = t} or nil
	elseif kind == ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET and target then
		ext.last_cmd = {kind = kind, target = target, t = t}
	else
		ext.last_cmd = nil
	end
	Player.PrepareUnitOrders(player, kind, target, pos or Vector(0, 0, 0), ability, ISSUER, hero, false, false, cb, true, TAG)
	-- `target` can be a non-NPC entity (Ringmaster mystery box, thinker, physical drop):
	-- NPC.GetUnitName validates the class and throws — never let the debug log kill the order!
	local ok_nm, nm = pcall(function()
		if not target then return "" end
		if Entity.GetClassName and NPC.GetUnitName == nil then return Entity.GetClassName(target) or "" end
		local ok1, n1 = pcall(NPC.GetUnitName, target)
		if ok1 and type(n1) == "string" and n1 ~= "" then return n1 end
		local ok2, n2 = pcall(function() return Entity.GetClassName and Entity.GetClassName(target) or "entity" end)
		return (ok2 and n2) or "entity"
	end)
	local ok_ab, ab_n = pcall(function() return ability and Ability.GetName(ability) or "" end)
	log("order", kind, (ok_nm and nm) or "", pos and string.format("%.0f,%.0f", pos.x, pos.y) or "", (ok_ab and ab_n) or "")
	run.next_order = now() + 0.15
	run.last_order_t = now()
end

-- only resent when the goal changes or the hero stopped, or it stutters
local function move_to(pos, attack_move)
	local hero = Heroes.GetLocal()
	-- During an open backstage rush we may WANT to be ordered into the trigger zone even at <40u;
	-- don't silently eat the order (the exit sometimes lives under the arch lip).
	-- 3D distance: a target directly above/below (ramp, ledge) must still get an order.
	if (Entity.GetAbsOrigin(hero) - pos):Length() < 40 and not run.backstage_since then return end
	local last = run.last_move
	local t = now()
	attack_move = attack_move == true
	if last and last.pos and last.attack == attack_move and (last.pos - pos):Length2D() < 60 and t < last.until_t and NPC.IsRunning(hero) then return end
	order(attack_move and ORDER.DOTA_UNIT_ORDER_ATTACK_MOVE or ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, pos)
	run.last_move = {pos = pos, attack = attack_move, until_t = t + 1.5}
	shared.goal = {x = pos.x, y = pos.y, until_t = t + 2}
end

---@type fun(pos: Vector, goal: Vector): number
local path_length -- defined with the pathing below

-- A goal that hasn't got closer in `patience` seconds (a shut gate, the far side of a fence)
-- counts as stalled; measures along the A* path when available so winding corridors don't false-fire.
local function stalled(pos, goal, patience)
	local p = run.progress
	local d = path_length and path_length(pos, goal) or (pos - goal):Length2D()
	local t = now()
	if not p or (p.goal - goal):Length2D() > 200 then
		p = {goal = goal, best = d, best_pos = pos, since = t, move_x = pos.x, move_y = pos.y, moved_at = t}
		run.progress = p
	end
	if math.sqrt((pos.x - p.move_x) ^ 2 + (pos.y - p.move_y) ^ 2) > 100 then
		p.move_x, p.move_y, p.moved_at = pos.x, pos.y, t
	end
	if d < p.best - 100 then p.best, p.best_pos, p.since = d, pos, t end
	local still_walking = (t - p.moved_at) < 3.5 and (t - p.since) < (patience or 6) * 2.5
	return (not still_walking) and (t - p.since > (patience or 6)), p.best_pos, t - p.since
end

-- 3D progress watchdog: the hero can keep jittering while never getting closer
-- to the goal (zigzag rooms, a target above/below).
-- Thresholds: 5% of the best distance (min 35u) within 3.0s. 3% was too twitchy
-- for normal detours, and a raw "no movement for 5s" may never happen at all.
local function walk_3d_stuck(pos, goal, patience)
	local t = now()
	local d = (pos - goal):Length()
	if d < 120 then
		run.walk3d = nil
		return false
	end
	local w = run.walk3d
	if not w or (w.goal - goal):Length() > 180 then
		run.walk3d = {goal = goal, best = d, since = t}
		return false
	end
	if d <= w.best - math.max(w.best * 0.05, 35) then
		w.best, w.since = d, t
	end
	w.goal = goal
	return (t - w.since) >= (patience or 3.0)
end

-- Right-clicking an event NPC is a move-to-target order; the server opens the dialog on arrival.
---@type fun(goal: Vector, attack_move: boolean?)
local walk_to -- defined with the pathing below

local function talk_to(npc)
	local last = run.last_move
	local t = now()
	-- far off: walk our own path, the game's route runs into fences. If that stalls (the
	-- shopkeeper is behind a counter, 400 can't be reached) let the game's right-click take over.
	local hero = Heroes.GetLocal()
	local pos, npos = Entity.GetAbsOrigin(hero), Entity.GetAbsOrigin(npc)
	if (npos - pos):Length2D() > 400 and t >= (run.talk_direct_until or 0) then
		if stalled(pos, npos, 3) then
			run.talk_direct_until, run.progress = t + 8, nil
			log("talk: own path stalled, letting the game walk there")
		else
			walk_to(npos)
			return
		end
	end
	if last and last.npc == npc and t < last.until_t then return end
	order(ORDER.DOTA_UNIT_ORDER_MOVE_TO_TARGET, npc)
	run.last_move = {npc = npc, pos = Entity.GetAbsOrigin(npc), until_t = t + 2}
end
--#endregion

local plates = {}

--#region Hud and events
local hud_cache = {}
local function hud_panel(id)
	local p = hud_cache[id]
	if p and p:IsValid() then return p end
	local root = Panorama.GetPanelByName("DotaHud", false)
	p = root and root:FindChildTraverse(id)
	hud_cache[id] = p
	return p
end

-- objective type -> done, straight from the stage list classes
local function read_hud()
	local was_airlock = run.in_airlock
	local game_hud = hud_panel("DarkCarnivalGameHUD")
	run.in_airlock = game_hud ~= nil and game_hud:HasClass("Airlock")
	shared.in_airlock = run.in_airlock
	if run.in_airlock and not was_airlock then
		local hero = Heroes.GetLocal()
		ext.clear_dodge()
		run.talked, run.visits, run.talk_retries, run.shop_finishes = {}, {}, {}, {}
		run.talk_watch, run.airlock_at, run.backstage_since, run.plate_direct_until = nil, now(), nil, nil
		run.talk_direct_until, run.shop_closed, run.walk_direct = nil, nil, nil
		run.barrier_cache, run.barrier_locked, run.barrier_tgt, run.in_vestibule, run.exit_commit_until = nil, nil, nil, nil, nil
		run.plate_unmet_since, run.shop_click_at = nil, nil
		run.wall_cells, run.path, run.last_move = nil, nil, nil
		run.plate_try, run.plate_spot, run.plate_arrived = 0, nil, nil
		run.backstage_open, run.ten_left, run.timed_stage = false, nil, nil
		run.stage_teleported = false
		-- Drop stage exit markers, cached arch & temporary door walls so we never stick to the entrance curtain
		run.airlock, run.arrow, run.exit_cache, run.exit_last = nil, nil, nil, nil
		run.exit_min_dist, run.finale_commit_until = nil, nil
		run.wall_cells, run.wall_version = nil, (run.wall_version or 0) + 1
		run.path, run.progress, run.spot, run.last_move = nil, nil, nil, nil
		run.bad_airlocks, run.entry_airlocks = {}, {}
		run.bad_airlock_npcs, run.cur_airlock_seen, run.approach_watch, run.explore_pt = {}, {npcs = {}, als = {}}, nil, nil
		run.explore_steps, run.plate_settled, run.plate_recheck, run.plate_ready_cnt = 0, nil, nil, 0
		run.plate_lock_until = nil
		run.nav_cache, run.nav_cache_n, run.path_ok_cache, run.ent_cache, run.walk_detour, run.walk_osc = nil, 0, nil, nil, nil, nil
		run.opened_chests, run.chest_watch, run.chest_loot_until = {}, nil, nil
		run.pickup_watch, run.pickup_skip_temp, run.pickup_skip, run.pickup_meta = nil, {}, {}, nil
		run.airlock_entry = hero and Entity.GetAbsOrigin(hero) or nil
		run.last_al_pos = run.airlock_entry
		if run.airlock_entry and plates.mark_entry_airlock then
			plates.mark_entry_airlock(run.airlock_entry)
		end
		Config.WriteString("dc_shared", "shop_done", "")
	elseif run.in_airlock and was_airlock then
		local hero = Heroes.GetLocal()
		if hero then
			local hpos = Entity.GetAbsOrigin(hero)
			-- Detect direct jump between two backstages (>1400u teleport without Airlock class toggling off)
			if run.last_al_pos and (hpos - run.last_al_pos):Length2D() > 1400 then
				if plates.retire_airlock then plates.retire_airlock() end
				run.airlock_entry = hpos
				run.bad_airlocks, run.entry_airlocks, run.bad_airlock_npcs = {}, {}, {}
				run.cur_airlock_seen, run.approach_watch, run.explore_pt = {npcs = {}, als = {}}, nil, nil
		run.explore_steps, run.plate_settled, run.plate_recheck, run.plate_ready_cnt = 0, nil, nil, 0
				run.plate_spot, run.plate_arrived, run.path = nil, nil, nil
			run.nav_stick = nil
				run.nav_cache, run.nav_cache_n, run.path_ok_cache, run.ent_cache, run.walk_detour, run.walk_osc = nil, 0, nil, nil, nil, nil
				if plates.mark_entry_airlock then plates.mark_entry_airlock(hpos) end
			end
			run.last_al_pos = hpos
			if plates.track_airlock_entities then plates.track_airlock_entities(hero) end
		end
	elseif was_airlock and not run.in_airlock then
		-- Leaving backstage for the next stage: retire its NPCs/arch and clear all stage-exit state
		run.barrier_cache, run.barrier_locked, run.barrier_tgt, run.in_vestibule, run.exit_commit_until = nil, nil, nil, nil, nil
		run.exit_min_dist, run.finale_commit_until = nil, nil
		run.plate_unmet_since, run.shop_click_at = nil, nil
		run.wall_cells, run.path, run.last_move, run.channel_wait = nil, nil, nil, nil
		if plates.retire_airlock then plates.retire_airlock() end
		local lh = Heroes.GetLocal()
		run.stage_start_at = now()
		run.stage_start_pos = lh and Entity.GetAbsOrigin(lh) or run.last_al_pos
		run.stage_teleported = false
		-- Ready buttons in the airlock were pressed: after the gate opens, run into the new
		-- arena center instead of idling at the doorway (user report: stuck at the entrance).
		run.plate_done_at, run.arena_walk_next = now(), nil
		run.backstage_open, run.backstage_event, run.ten_left, run.backstage_since, run.timed_stage = false, false, nil, nil, nil
		run.had_boss_obj, run.had_survive_obj, run.boss_killed, run.boss_killed_at = false, false, false, nil
		run.boss_room = false
		run.gate_hold_since, run.gate_leave, run.leave_team_since, run.leave_clear_since = nil, nil, nil, nil
		run.gate_open_at = nil
		run.gate_hold_until, run.gate_exit_goal = nil, nil
		shared.boss_killed = nil
		shared.final_boss_killed = nil
		run.last_boss_pos, run.boss_center_pt = nil, nil
		run.opened_chests, run.chest_watch, run.chest_loot_until = {}, nil, nil
		run.pickup_watch, run.pickup_skip_temp, run.pickup_meta = nil, {}, nil
		run.airlock, run.arrow, run.exit_cache, run.exit_last = nil, nil, nil, nil
		run.hold, run.hold_override, run.safe = nil, nil, nil
		run.plate_try, run.plate_spot, run.plate_arrived, run.plate_direct_until, run.plate_lock_until = 0, nil, nil, nil, nil
		run.wall_cells, run.wall_version = nil, (run.wall_version or 0) + 1
		run.nav_cache, run.nav_cache_n, run.path_ok_cache, run.walk_detour, run.walk_direct = nil, 0, nil, nil, nil
		run.ent_cache = nil
		run.path, run.progress, run.spot, run.last_move = nil, nil, nil, nil
		run.airlock_entry, run.entry_airlocks, run.bad_airlocks = nil, {}, {}
		run.bad_airlock_npcs, run.cur_airlock_seen, run.approach_watch, run.explore_pt, run.last_al_pos = {}, {npcs = {}, als = {}}, nil, nil, nil
		run.explore_steps, run.plate_settled, run.plate_recheck, run.plate_ready_cnt = 0, nil, nil, 0
		run.plate_avoid, run.plate_entered_at, run.plate_overlap_since = nil, nil, nil
		run.escort_vip, run.escort_since, run.escort_rocks, run.escort_watch, run.escort_roam, run.escort_waiting = nil, nil, nil, nil, nil, nil
		if run.side_reset then run.side_reset() end
		if run.sready_reset then run.sready_reset(run.encounter or "") end
		if plates.get_scene_lists then plates.get_scene_lists(true) end
	end
	-- Also detect instant room-to-room teleports (>950u jump, e.g. entering a minigame or boss arena)
	-- so stale backstage pads/props/paths behind walls are purged immediately!
	do
		local lh_tp = Heroes.GetLocal()
		if lh_tp and Entity.IsAlive(lh_tp) then
			local hp_tp = Entity.GetAbsOrigin(lh_tp)
			if run.last_hero_pos and (hp_tp - run.last_hero_pos):Length2D() > 950 then
				if not run.in_airlock then
					local prev_pos = Vector(run.last_hero_pos.x, run.last_hero_pos.y, run.last_hero_pos.z or 0)
					run.prev_room_pos = prev_pos
					if plates.retire_airlock then plates.retire_airlock(prev_pos) end
					run.stage_start_pos = hp_tp
					run.stage_start_at = now()
					run.stage_teleported = true
					run.plate_spot, run.plate_arrived, run.plate_avoid, run.plate_lock_until = nil, nil, nil, nil
					run.airlock, run.path, run.progress, run.walk_detour, run.walk_direct = nil, nil, nil, nil, nil
					run.nav_cache, run.nav_cache_n, run.path_ok_cache, run.ent_cache = nil, 0, nil, nil
					run.boss_center_pt, run.pickup_watch, run.pickup_meta = nil, nil, nil
					if run.side_reset then run.side_reset() end
					if run.sready_reset then run.sready_reset(run.encounter or "") end
					if plates.get_scene_lists then plates.get_scene_lists(true) end
				end
			end
			run.last_hero_pos = hp_tp
		end
	end
	local prev_enc = run.encounter or ""
	run.encounter = ""
	for _, class in ipairs(game_hud and game_hud:GetClassList() or {}) do
		if class:find("^combat_") or class:find("^bonus_") or class:find("^sideshow_") or class:find("^minigame_") then
			run.encounter = class
		end
	end
	shared.run_stage = run.encounter
	if run.encounter ~= prev_enc then
		run._plate_obj_prev = nil
		run.plate_avoid, run.plate_entered_at, run.plate_overlap_since, run.plate_lock_until = nil, nil, nil, nil
		run.nav_cache, run.nav_cache_n, run.path_ok_cache, run.ent_cache = nil, 0, nil, nil
		run.boss_center_pt, run.last_boss_pos, run.pickup_watch, run.brawl_state, run.brawl_done, run.last_ping = nil, nil, nil, nil, false, nil
		local entering_bonus = run.encounter:find("^bonus_") or run.encounter:find("^sideshow_") or run.encounter:find("^minigame_")
		local leaving_bonus = prev_enc:find("^bonus_") or prev_enc:find("^sideshow_") or prev_enc:find("^minigame_")
		if (entering_bonus or leaving_bonus) and run.side_reset then
			run.side_reset()
		end
		if entering_bonus then
			if plates.retire_airlock and run.prev_room_pos then plates.retire_airlock(run.prev_room_pos) end
			if run.sready_reset then run.sready_reset(run.encounter) end
			if plates.clear_nav_cache then plates.clear_nav_cache() elseif plates.get_scene_lists then plates.get_scene_lists(true) end
			local lh_b = Heroes.GetLocal()
			if lh_b then run.stage_start_pos = Entity.GetAbsOrigin(lh_b) end
			run.stage_start_at = now()
			log("encounter bonus enter", run.encounter)
		end
	end
	-- Keep fight.brawl OFF during Big Top Brawl pre-start (while standing on the 4 corner start buttons!)
	-- and OFF once the round ends (run.brawl_done / run.backstage_open).
	fight.brawl = run.encounter == "bonus_player_battle" and not run.brawl_done
		and (run.brawl_state ~= nil and run.brawl_state.started == true and not run.brawl_state.done)
		and not run.backstage_open
	local t_hud = os.clock()
	if run.in_airlock ~= was_airlock or run.encounter ~= prev_enc or t_hud >= (run._obj_hud_next or 0) then
		run._obj_hud_next = t_hud + 0.25
		local list = hud_panel("StageObjectiveList")
		local out = {}
		if list then
			for i = 0, list:GetChildCount() - 1 do
				local entry = list:GetChild(i)
				if entry and entry:IsVisible() then
					for _, class in ipairs(entry:GetClassList() or {}) do
						local kind = class:match("^DarkCarnival_StageObjective_(%w+)$")
						if kind then
							-- Multiple rows of the same kind (e.g. 2 event NPCs in one airlock):
							-- only Complete when ALL visible entries of that kind are complete.
							-- NOTE: explicit if/else (never Lua `and done or ...`, which turns `false` into `nil`!).
							local done = entry:HasClass("Complete")
							if out[kind] == nil then
								out[kind] = done
							else
								out[kind] = out[kind] and done
							end
						end
					end
				end
			end
		end
		run.objectives = out
		shared.cur_objectives = out
	end
	local out = run.objectives or {}
	-- Last pre-round start pad just completed (arena or airlock ready plate): remember it so
	-- the bot runs into the next room's center instead of idling on the last button.
	local prev_plate_obj = run._plate_obj_prev
	if out.StandOnPressurePlate == true and prev_plate_obj == false then
		run.plate_done_at = now()
		run.arena_walk_next = nil
	end
	run._plate_obj_prev = out.StandOnPressurePlate
	if out.Survive ~= nil or out.DefeatBoss ~= nil then run.timed_stage = true end
	if out.DefeatBoss == false then run.had_boss_obj = true end
	if out.Survive == false then run.had_survive_obj = true end
	if out.DefeatBoss == true then
		if not run.boss_killed then run.boss_killed_at = now() end
		run.boss_killed = true
		shared.boss_killed = true
		local enc_bk = (run.encounter or ""):lower()
		if enc_bk:find("cogliacci", 1, true) or enc_bk:find("ringmaster", 1, true) or enc_bk:find("finale", 1, true) or enc_bk:find("combat_15", 1, true) then
			shared.final_boss_killed = true
		end
		run.backstage_open = true
	elseif run.had_boss_obj and out.DefeatBoss == nil and out.Survive == nil and out.GetBackstage == false then
		-- Boss objective row was replaced by GetBackstage after boss kill: gate is OPEN!
		run.boss_killed = true
		run.backstage_open = true
	elseif run.had_survive_obj and out.Survive == nil and out.DefeatBoss == nil and out.GetBackstage == false then
		run.backstage_open = true
	end
	-- Guard against a stale/false backstage_open carried into an active Survive or DefeatBoss round.
	-- NEVER clear it once ui_notification=2 / airlock arrow fired in THIS round or DefeatBoss turned true/nil.
	if out.Survive == false and out.DefeatBoss == nil and run.backstage_open and not run.backstage_event and not run.arrow then
		local gm = run.gamemode
		local tl = (gm and Entities.Contains(gm)) and Entity.GetField(gm, "m_nPhaseTimeLeft") or nil
		if type(tl) == "number" and tl > 3 then
			run.backstage_open = false
		end
	end
	if out.DefeatBoss == false and (run.backstage_open or run.boss_killed) and not run.backstage_event and not run.arrow then
		run.backstage_open, run.boss_killed, run.backstage_since = false, false, nil
	end
end

-- The way backstage is open: always on stages without a clock (once HUD objectives load),
-- on timed ones once the clock runs out (ui_notification=2 / Survive Complete), the boss drops
-- (DefeatBoss Complete / replaced by GetBackstage / run.boss_killed), or the server shows the airlock arrow.
-- Note: GetBackstage==false can be displayed from the very start of a timed round while the gate is SHUT!
local function backstage_open()
	if run.backstage_open or run.boss_killed or run.objectives.Survive == true or run.objectives.DefeatBoss == true then return true end
	if run.arrow and not (run.objectives.Survive == false) then return true end
	if run.objectives.StandOnPressurePlate == false then return false end
	local enc = (run.encounter or ""):lower()
	local is_bonus = enc:find("^bonus_") ~= nil or enc:find("^sideshow_") ~= nil or enc:find("^minigame_") ~= nil
	if is_bonus then
		if run.objectives.GetBackstage == false and (now() - (run.stage_start_at or 0)) >= 4.0 then
			return true
		end
		return false
	end
	if run.timed_stage then return false end
	if next(run.objectives) == nil then return false end
	return true
end

-- outstanding objective of this type (present and not complete)
local function wants(kind)
	return run.objectives[kind] == false
end

local function on_event(name, data)
	local hero = Heroes.GetLocal()
	local lp = Players and Players.GetLocal and Players.GetLocal() or nil
	local my_pid = lp and Player and Player.GetPlayerID and Player.GetPlayerID(lp) or nil
	local pid_ok = my_pid == nil or (data.player_id == nil or data.player_id == my_pid)
	local mine = hero and pid_ok and (data.entindex_hero == nil or data.entindex_hero == Entity.GetIndex(hero))
	log("event", name, data.notification_type or data.event_npc_name or "")
	if name == "dark_carnival_show_airlock_arrow" then
		local ax, ay, az = tonumber(data.x) or 0, tonumber(data.y) or 0, tonumber(data.z) or 0
		-- Ignore a junk/zero-coordinate arrow event (it poisoned nav goals with (0, ~50) move orders)
		if math.abs(ax) + math.abs(ay) <= 64 then
			log("show_airlock_arrow ignored: junk coordinates", string.format("%.0f,%.0f", ax, ay))
		else
			run.arrow = Vector(ax, ay, az)
			run.exit_last = run.arrow
			-- On boss stages (or once Survive isn't counting down), the airlock arrow only appears when the exit unlocks
			if run.had_boss_obj or run.objectives.DefeatBoss ~= nil or run.objectives.Survive ~= false then
				run.backstage_open = true
				run.backstage_event = true
				if run.had_boss_obj or run.objectives.DefeatBoss ~= nil then run.boss_killed = true end
				if plates.clear_nav_cache then plates.clear_nav_cache() end
			end
		end
	elseif name == "dark_carnival_hide_airlock_arrow" then
		-- When the exit arrow hides while we are right at/past the open door, lock vestibule state so we never snap back to exit_goal
		if hero and run.backstage_open and run.arrow then
			local hp_a = Entity.GetAbsOrigin(hero)
			local d_arch = (hp_a - run.arrow):Length2D()
			-- Only when ACTUALLY through the arch: <=145u, or <=460u but already deeper than the arch
			-- (farther from the stage entry). The arrow often hides while we're still ~400u OUTSIDE
			-- (ally entered first) -> false vestibule made the bot pace via step_to_barrier at the gate.
			local past_arch = run.stage_start_pos ~= nil
				and (hp_a - run.stage_start_pos):Length2D() > (run.arrow - run.stage_start_pos):Length2D() + 60
			if d_arch <= 145 or (d_arch <= 460 and past_arch) then run.in_vestibule = true end
		end
		run.arrow = nil
	elseif name == "dark_carnival_ping" then
		local px, py, pz = tonumber(data.x or data.pos_x), tonumber(data.y or data.pos_y), tonumber(data.z or data.pos_z) or 0
		if px and py and (px ~= 0 or py ~= 0) then
			run.last_ping = {pos = Vector(px, py, pz), at = now()}
		end
	elseif name == "dark_carnival_show_direction_hint" then
		run.hints[data.hint_id or 0] = {pos = Vector(data.x or 0, data.y or 0, data.z or 0), entindex = data.entindex}
	elseif name == "dark_carnival_hide_direction_hint" then
		run.hints[data.hint_id or 0] = nil
	elseif name == "interact_event_npc" and mine then
		local idx = data.entindex_event_npc or -1
		local npc_name = data.event_npc_name or ""
		if npc_name == SHOPKEEPER then
			-- Teammates' shop events broadcast without entindex_hero/player_id:
			-- if ShopIsOpen isn't actually visible on OUR screen, ONLY accept when WE clicked the shopkeeper recently,
			-- haven't already finished shopping here, and aren't parked on a ready pressure plate!
			local ui_root = hud_panel("CustomUIRoot")
			local ok_so, shop_vis = false, false
			if ui_root then ok_so, shop_vis = pcall(ui_root.HasClass, ui_root, "ShopIsOpen") end
			if not (ok_so and shop_vis) then
				local on_plate_now = hero and NPC.HasModifier(hero, PLATE)
				local already_done = run.shop_finishes and (run.shop_finishes[idx] or 0) > 0
				local recent_click = (now() - (run.shop_click_at or -99)) <= 3.8
				local near_shop = false
				if hero and recent_click and not on_plate_now and not already_done then
					local hpos = Entity.GetAbsOrigin(hero)
					for _, u in ipairs(fight.world()) do
						if (idx > 0 and Entity.GetIndex(u) == idx) or NPC.GetUnitName(u) == SHOPKEEPER then
							if (Entity.GetAbsOrigin(u) - hpos):Length2D() <= 460 then near_shop = true break end
						end
					end
				end
				if not near_shop then return end
			end
			shared.shop_entindex = idx
			Config.WriteString("dc_shared", "shop_done", "")
		end
		run.talk_watch = nil
		run.dialog = {npc = npc_name, entindex = idx, opened = now(), visit = (run.visits[idx] or 0) + 1}
		run.visits[idx] = run.dialog.visit
	elseif name == "interact_event_npc_response" and mine then
		local is_dismiss = (data.dismiss or 0) == 1 or (data.event_npc_response or 0) == 0
		if is_dismiss then
			if run.dialog and run.dialog.npc == SHOPKEEPER then
				-- Never let a teammate's shop close event abort OUR open shop while ShopIsOpen is still visible!
				local ui_root = hud_panel("CustomUIRoot")
				local ok_so, shop_vis = false, false
				if ui_root then ok_so, shop_vis = pcall(ui_root.HasClass, ui_root, "ShopIsOpen") end
				if ok_so and shop_vis then return end
				shared.shop_entindex = nil
			end
			run.dialog = nil
			run.last_dialog_end = now()
		elseif run.dialog and run.dialog.npc ~= SHOPKEEPER and run.dialog.picked then
			-- Server acknowledged our non-shop option pick without dismiss=1: release after a brief 0.28s grace
			-- (multi-step dialogs send a fresh interact_event_npc if they stay open).
			run.dialog.picked = math.min(run.dialog.picked, now() - 0.45)
		end
	elseif name == "dark_carnival_respawn_used" then
		-- the server took our revive spot; only mark done when it matches our hero (teammates' revives fire it too!)
		local explicit_other = hero and data.entindex_hero ~= nil and data.entindex_hero ~= Entity.GetIndex(hero)
		if not explicit_other and run.revive_cast then
			run.revive_cast = "done"
			run.revive_done_at = now()
		end
	elseif name == "ui_notification" and data.notification_type == 1 then
		run.ten_left = now()
	elseif name == "ui_notification" and data.notification_type == 2 then
		run.backstage_open = true
		run.backstage_event = true
		fight.brawl = false
		if run.encounter == "bonus_player_battle" or run.brawl_state then
			run.brawl_done = true
			if run.brawl_state then run.brawl_state.done = true end
		end
		run.barrier_cache, run.barrier_locked, run.barrier_tgt, run.in_vestibule = nil, nil, nil, nil
		if plates.clear_nav_cache then plates.clear_nav_cache() else run.wall_cells, run.path, run.last_move = nil, nil, nil end
		run.last_move = nil
		if run.had_boss_obj or run.objectives.DefeatBoss ~= nil then
			if not run.boss_killed then run.boss_killed_at = now() end
			run.boss_killed = true
			shared.boss_killed = true
			ACH.commit_pending_souvenirs()
		end
	elseif name == "ui_notification" and data.notification_type == 0 then
		-- Retire previous backstage arch/NPCs before forgetting them so we never backtrack
		local prev_exit = run.exit_last or run.exit_cache or run.last_al_pos or (hero and Entity.GetAbsOrigin(hero) or nil)
		if prev_exit then run.prev_room_pos = Vector(prev_exit.x, prev_exit.y, prev_exit.z or 0) end
		if plates.retire_airlock then plates.retire_airlock() end
		run.backstage_open, run.backstage_event, run.ten_left, run.exit_cache, run.walls, run.stuck_dirs, run.ground = false, false, nil, nil, nil, nil, nil
		run.barrier_cache, run.barrier_locked, run.barrier_tgt, run.in_vestibule, run.exit_commit_until, run.wall_cells, run.path = nil, nil, nil, nil, nil, nil, nil
		run.chest_stick = nil
		run.nav_stick = nil
	run.plate_unmet_since = nil
		run.had_boss_obj, run.had_survive_obj, run.boss_killed, run.boss_killed_at = false, false, false, nil
		run.boss_room = false
		run.gate_hold_since, run.gate_leave, run.leave_team_since, run.leave_clear_since = nil, nil, nil, nil
		run.gate_open_at = nil
		run.gate_hold_until, run.gate_exit_goal = nil, nil
		shared.boss_killed = nil
		shared.final_boss_killed = nil
		local in_brawl_n0 = (run.encounter == "bonus_player_battle")
		if in_brawl_n0 and run.brawl_state then
			if run.brawl_state.done or run.brawl_done then
				run.brawl_done = true
				run.brawl_state.done = true
				fight.brawl = false
			elseif run.brawl_state.started then
				fight.brawl = true
			elseif (run.brawl_state.max_ready or 0) >= 2
				or (run.brawl_state.saw_ready and (now() - (run.brawl_state.entered or now())) >= 4.0) then
				run.brawl_state.started = true
				run.brawl_state.started_at = now()
				fight.brawl = true
				log("brawl: FIGHT started (ui_notification 0)")
			else
				-- Stage-entry curtain open before heroes stepped onto start buttons: stay in pre-start!
				fight.brawl = false
			end
		elseif not in_brawl_n0 then
			run.brawl_state, run.brawl_done, run.last_ping = nil, false, nil
		end
		run.last_boss_pos, run.boss_center_pt = nil, nil
		run.opened_chests, run.chest_watch, run.chest_loot_until, run.channel_wait = {}, nil, nil, nil
		run.pickup_watch, run.pickup_skip_temp, run.pickup_meta = nil, {}, nil
		run.stage_start_at = now()
		run.stage_start_pos = hero and Entity.GetAbsOrigin(hero) or run.stage_start_pos
		if run.stage_start_pos and plates.is_old_point and plates.is_old_point(run.stage_start_pos, 650) then
			run.stage_teleported = false
		end
		run.mbox_picking = false
		shared.mbox_pick_phase = nil
		run.exit_last = nil
		run.wall_cells, run.wall_version, run.path, run.progress, run.hold_override = nil, (run.wall_version or 0) + 1, nil, nil, nil
		run.nav_cache, run.nav_cache_n, run.path_ok_cache, run.walk_detour, run.ent_cache = nil, 0, nil, nil, nil
		run.safe, run.hold, run.goal_stuck, run.wall_reset_at = nil, nil, nil, nil
		-- a stage started: forget the airlock
		run.talked, run.visits, run.talk_retries, run.talk_watch, run.shop_finishes = {}, {}, {}, nil, {}
		run.plate_try, run.plate_spot, run.airlock, run.plate_arrived, run.airlock_at, run.last_dialog_end, run.plate_lock_until = 0, nil, nil, nil, nil, nil, nil
		run.airlock_entry, run.entry_airlocks, run.bad_airlocks = nil, {}, {}
		run.backstage_since, run.plate_direct_until, run.talk_direct_until, run.shop_closed, run.walk_direct = nil, nil, nil, nil, nil
		Config.WriteString("dc_shared", "shop_done", "")
		run.hints = {}
		run.boss_samples, run.boss_hopeless, run.survive_boss, run.timed_stage, run.arrow = nil, nil, nil, nil, nil
		run.rope_fresh = true
		run.escort_vip, run.escort_since, run.escort_rocks, run.escort_watch, run.escort_roam, run.escort_waiting, run.next_channel_click = nil, nil, nil, nil, nil, nil, nil
		if not (in_brawl_n0 and (run.brawl_done or (run.brawl_state and (run.brawl_state.started or run.brawl_state.done)))) then
			if run.side_reset then run.side_reset() end
			if run.sready_reset then run.sready_reset(run.encounter or "") end
		end
		if plates.clear_nav_cache then plates.clear_nav_cache() elseif plates.get_scene_lists then plates.get_scene_lists(true) end
	elseif name == "ui_notification" and data.notification_type == 18 then
		-- Mystery Box shuffle/preview round started: lock out premature pick clicks until notification 7
		run.mbox_picking = false
		shared.mbox_pick_phase = nil
		if run.mbox_on_notif then run.mbox_on_notif(18) end
	elseif name == "ui_notification" and data.notification_type == 7 then
		-- Mystery Box picking timer started (45s) — safe to walk up and open best closed boxes
		run.mbox_picking = true
		shared.mbox_pick_phase = now()
		if run.mbox_on_notif then run.mbox_on_notif(7) end
	elseif name == "ui_notification" and data.notification_type == 15 and hero then
		-- an optional objective started: log its units (some names are still guesses)
		run.survey_optional_at = now() + 2
	elseif name == "ui_notification" and (data.notification_type == 16 or data.notification_type == 21 or data.notification_type == 22) then
		-- 16 ~ elite NPC/gift toast (elite_name_index/elite_surname_index); 21/22 ~ round start/open.
		-- Never mapped to a panel — log the payload so the next log names it.
		local kv = {}
		for k, v in pairs(data) do kv[#kv + 1] = tostring(k) .. "=" .. tostring(v) end
		log("notif", data.notification_type, table.concat(kv, " "))
	end
end

-- the objective's own units, once, a moment after it starts
local function survey_optional(hero)
	if not (run.survey_optional_at and now() >= run.survey_optional_at) then return end
	run.survey_optional_at = nil
	if not ui.debug:Get() then return end
	local team = Entity.GetTeamNum(hero)
	local seen = {}
	for _, npc in ipairs(fight.world()) do
		local name = NPC.GetUnitName(npc) or ""
		local objective_like = name:find("vip") or name:find("prison") or name:find("outpost") or name:find("crystal")
			or name:find("button") or name:find("capture") or name:find("retrieval") or name:find("escort")
		if name:find("dark_carnival", 1, true) and not name:find("funhouse_event_npc", 1, true)
			and (Entity.GetTeamNum(npc) == team or Entity.GetTeamNum(npc) == 4 or objective_like) then
			local m = NPC.GetModifierByIndex(npc, 0)
			local key = name .. "/" .. (m and Modifier.GetName(m) or "")
			seen[key] = (seen[key] or 0) + 1
		end
	end
	local parts = {}
	for k, n in pairs(seen) do parts[#parts + 1] = n .. "x " .. k end
	table.sort(parts)
	log("optional units", table.concat(parts, ", "))
end

-- the hero's attack animations drive the fight loop's attack clock
function selfplay.OnUnitAnimation(data)
	if not run.on or not data or not data.unit then return end
	local hidx = run._hero_idx
	if not hidx or Entity.GetIndex(data.unit) ~= hidx then return end
	local seq = string.lower(data.sequenceName or "")
	if seq:find("attack", 1, true) then
		local rate = (data.playbackRate and data.playbackRate > 0) and data.playbackRate or 1
		run.anim = {t = now(), point = (data.castpoint or 0.3) / rate}
		run.attacks = (run.attacks or 0) + 1
	end
end

-- Debug ledger of what hurts us, by attacker and spell; printed with the beat and reset there.
function selfplay.OnEntityHurt(data)
	if not run._ui_debug or not data or not data.target or not data.damage then return end
	local hidx = run._hero_idx
	if not hidx or Entity.GetIndex(data.target) ~= hidx then return end
	local src = data.source and Entity.IsNPC(data.source) and NPC.GetUnitName(data.source) or "?"
	src = src:gsub("^npc_dota_", ""):gsub("^dark_carnival_", "")
	local key = data.ability and (src .. "/" .. Ability.GetName(data.ability):gsub("^dark_carnival_", "")) or src
	run.hurt = run.hurt or {}
	run.hurt[key] = (run.hurt[key] or 0) + data.damage
end

function selfplay.OnPostReceivedNetMessage(msg)
	if not msg then return end
	if msg.message_id == 466 then
		local kind = net.parse_chat_event(msg)
		if kind ~= nil then ext.on_chat_event(kind) end
		return
	end
	if msg.message_id ~= 148 or not in_mode() then return end
	local name, data = net.parse(msg)
	if name then on_event(name, data or {}) end
end

function selfplay.OnChatEvent(data)
	if data and data.type ~= nil then ext.on_chat_event(data.type) end
end
--#endregion

--#region Leveling
local function hero_key(hero)
	return NPC.GetUnitName(hero):gsub("^npc_dota_hero_", "")
end

-- Follows live dc-build-brain winning skill_order first; falls back to HERO_PLAN.abilities when offline or exhausted.
local function next_skill(hero)
	local t = now()
	local h_lvl = NPC.GetCurrentLevel(hero)
	local npc_name = NPC.GetUnitName(hero)
	local hkey = hero_key(hero)
	-- Largo's trainable skills are cast by fight.largo_step (only skipped by the generic caster),
	-- so NEVER block leveling Frogstomp / Croak of Genius / Catchy Lick / Amphibian Rhapsody!
	local is_invoker = hkey == "invoker"
	-- Invoker's orbs and Invoke are OUR play tools: they must be leveled even though the
	-- generic caster never presses them (they are in SKIP for cast purposes only).
	-- Invoked spells are NOT trainable by hand at all: never spend a point on them.
	local INVOKED_SPELLS = {
		invoker_sun_strike = true, invoker_cataclysm = true, invoker_chaos_meteor = true,
		invoker_emp = true, invoker_tornado = true, invoker_deafening_blast = true,
		invoker_cold_snap = true, invoker_forge_spirit = true, invoker_alacrity = true,
		invoker_ghost_walk = true, invoker_ice_wall = true,
	}
	local function invoke_locked(nm)
		if not is_invoker or not nm then return false end
		local ln = nm:lower()
		if ln:find("_dc$") then ln = ln:gsub("_dc$", "") end
		if INVOKED_SPELLS[ln] then return true end
		return false
	end
	local function train_skipped(nm)
		if not nm or nm == "" then return false end
		local ln = nm:lower()
		if ln:find("largo", 1, true) and (ln:find("frogstomp", 1, true) or ln:find("croak", 1, true)
			or ln:find("lick", 1, true) or ln:find("amphibian", 1, true) or ln:find("rhapsody", 1, true)) then
			return false
		end
		if is_invoker and (ln:find("^invoker_quas") or ln:find("^invoker_wex")
			or ln:find("^invoker_exort") or ln:find("^invoker_invoke")) then
			return false -- orbs are levelable play tools; invoke must be trained, never skipped
		end
		return fight.skipped(nm)
	end

	-- Sniper: Shrapnel first point, then Take Aim (range = Keen Scope damage) and Headshot.
	-- With an Assassinate augment, Assassinate jumps to the front instead.
	if hkey == "sniper" then
		local function find_ability(stem)
			for i = 0, 23 do
				local ab = NPC.GetAbilityByIndex(hero, i)
				if ab then
					local nm = (Ability.GetName(ab) or ""):lower()
					if nm ~= "" and not nm:find("^special_bonus") and not nm:find("^seasonal_") and nm:find(stem, 1, true) then
						return ab
					end
				end
			end
		end
		local q = find_ability("shrapnel")
		local w = find_ability("headshot")
		local e = find_ability("take_aim")
		local r = find_ability("assassinate")
		local function lvl(ab) return ab and Ability.GetLevel(ab) or 0 end
		local best_sniper, best_sniper_rank
		local function add(ab, rank)
			if not ab or not Ability.CanBeUpgraded(ab) or Ability.IsHidden(ab) then return end
			local idx = Entity.GetIndex(ab)
			local blocked = run.train_blocked[idx]
			if blocked and t < blocked then return end
			if not best_sniper or rank < best_sniper_rank then best_sniper, best_sniper_rank = ab, rank end
		end
		-- One point in Shrapnel at level 1 in both builds.
		if q and lvl(q) == 0 then add(q, -100) end
		if fight.has_relic and fight.has_relic(hero, "item_dark_carnival_relic_training_scope") then
			add(r, 0 + lvl(r) * 10)
			add(e, 20 + lvl(e) * 10)
			add(w, 30 + lvl(w) * 10)
			add(q, 40 + lvl(q) * 10)
		else
			add(e, 10 + lvl(e) * 10)
			add(w, 20 + lvl(w) * 10)
			add(r, 30 + lvl(r) * 10)
			add(q, 40 + lvl(q) * 10)
		end
		if best_sniper then return best_sniper, "sniper" end
	end

	-- 1) Live dc-build-brain skill_order (exact order used by winners at this difficulty)
	local view = STATS and STATS.view and STATS.view(npc_name) or nil
	local sorder = view and view.data and view.data.skill_order
	if type(sorder) == "table" and #sorder > 0 then
		local by_name = {}
		local spent = 0
		local counted = {}
		for i = 0, 23 do
			local ab = NPC.GetAbilityByIndex(hero, i)
			if ab and not Ability.IsHidden(ab) then
				local nm = Ability.GetName(ab)
				if nm and nm ~= "" and not nm:find("^seasonal_") then
					by_name[nm] = ab
					local base = nm:gsub("_dc$", "")
					if not by_name[base] then by_name[base] = ab end
				end
			end
		end
		local function resolve_ab(raw)
			if type(raw) ~= "string" then return nil end
			return by_name[raw] or by_name[raw:gsub("_dc$", "")] or by_name[raw .. "_dc"]
		end
		for _, raw in ipairs(sorder) do
			local ab = resolve_ab(raw)
			if ab and not counted[ab] then
				counted[ab] = true
				spent = spent + Ability.GetLevel(ab)
			end
		end
		local free = math.max(1, Hero.GetAbilityPoints(hero) or 1)
		local win_end = math.min(#sorder, spent + free)
		local function pick_from_range(limit)
			local want, chosen, chosen_ult = {}, nil, false
			for i = 1, limit do
				local ab = resolve_ab(sorder[i])
				if ab then
					want[ab] = (want[ab] or 0) + 1
					local cur_lvl = Ability.GetLevel(ab)
					if want[ab] > cur_lvl then
						local idx = Entity.GetIndex(ab)
						local blocked = run.train_blocked[idx]
						local nm = Ability.GetName(ab) or ""
						local is_dead_talent = nm:find("^special_bonus") ~= nil and nm:find("^special_bonus_attributes") == nil
						local skip_early = train_skipped(nm) and h_lvl < 12
						if (not is_dead_talent) and Ability.CanBeUpgraded(ab) and not (blocked and t < blocked) and not skip_early and not invoke_locked(nm) then
							local is_ult = Ability.IsUltimate(ab)
							if not chosen or (is_ult and not chosen_ult) then
								chosen, chosen_ult = ab, is_ult
							end
						end
					end
				end
			end
			return chosen
		end
		local brain_pick = pick_from_range(win_end) or (win_end < #sorder and pick_from_range(#sorder) or nil)
		if brain_pick then
			return brain_pick, "brain"
		end
	end

	-- 2) Fallback: ultimate first, then HERO_PLAN spells in order, then damaging spells, talents last.
	local plan = HERO_PLAN[hkey]
	local order_of = {}
	if plan then
		for i, name in ipairs(plan.abilities) do order_of[name] = i end
	end
	local best, best_rank
	for i = 0, 23 do
		local ab = NPC.GetAbilityByIndex(hero, i)
		local blocked = ab and run.train_blocked[Entity.GetIndex(ab)]
		if ab and Ability.CanBeUpgraded(ab) and not Ability.IsHidden(ab) and not (blocked and t < blocked) and not invoke_locked(Ability.GetName(ab)) then
			local name = Ability.GetName(ab)
			local short = name:gsub("^dc_", ""):gsub("^" .. hkey .. "_", ""):gsub("_dc$", "")
			local rank
			if name:find("^special_bonus_attributes") then
				rank = 700
			elseif name:find("^special_bonus") then
				-- Regular Dota hero talents are disabled server-side in Dark Carnival Act 2 (prevents lvl 24+ order 11 spam)
				rank = nil
			elseif name:find("^seasonal_") then
				rank = nil
			elseif train_skipped(name) then
				-- never cast by us (Timber Chain, etc.): save the point for one we do
				rank = h_lvl >= 12 and 950 or nil
			elseif Ability.IsUltimate(ab) then
				rank = 0
			elseif order_of[short] then
				-- a point in every planned spell before maxing any: hordes need the AoE early
				local level = Ability.GetLevel(ab)
				rank = level == 0 and (10 + order_of[short]) or (20 + order_of[short] * 10 + level)
			else
				local info = fight.spell_info(ab)
				local damaging = info and (info.kind == "around" or info.kind == "ground" or info.kind == "line" or info.kind == "unit")
				-- one point everywhere first, then the damage spells
				rank = (Ability.GetLevel(ab) == 0 and 50 or 100) + (damaging and 0 or 50) + Ability.GetLevel(ab) * 5 + i
			end
			if rank and (not best_rank or rank < best_rank) then best, best_rank = ab, rank end
		end
	end
	return best, "plan"
end

-- The server can turn a point down (hero level gates, between stages); when the points don't
-- move, that spell waits 10 s and the next one gets a turn.
local function level_up(hero)
	local points = Hero.GetAbilityPoints(hero)
	local last = run.last_train
	if last and now() - last.t < 0.6 then return false end
	if last and points >= last.points then
		run.train_fails = run.train_fails or {}
		local fc = (run.train_fails[last.index] or 0) + 1
		run.train_fails[last.index] = fc
		local cd = fc == 1 and 10 or (fc == 2 and 45 or 120)
		run.train_blocked[last.index] = now() + cd
	elseif last and points < last.points and run.train_fails then
		run.train_fails[last.index] = nil
	end
	run.last_train = nil
	if points <= 0 then return false end
	local ab, src_tag = next_skill(hero)
	if not ab then return false end
	order(ORDER.DOTA_UNIT_ORDER_TRAIN_ABILITY, nil, nil, ab)
	run.last_train = {index = Entity.GetIndex(ab), points = points, t = now()}
	if Log and Log.Write then
		Log.Write(string.format("[SelfPlay] Прокачка: %s -> ур.%d (%s)",
			tostring(Ability.GetName(ab) or "?"), math.floor((Ability.GetLevel(ab) or 0) + 1),
			src_tag == "brain" and "dc-build-brain" or "HERO_PLAN"))
	end
	return true
end
--#endregion

--#region World
local function nearest_npc(hero, match, radius)
	local pos = Entity.GetAbsOrigin(hero)
	local best, pick = radius or math.huge, nil
	for _, npc in ipairs(fight.world()) do
		if Entity.IsAlive(npc) and not Entity.IsDormant(npc) then
			local name = NPC.GetUnitName(npc)
			if name and match(name, npc) then
				local d = (Entity.GetAbsOrigin(npc) - pos):Length2D()
				if d < best then best, pick = d, npc end
			end
		end
	end
	return pick, best
end

-- The airlock whose plates open the way on. The nearest one on arrival can be the previous
-- room's, so it's found by the event NPC beside it (shopkeeper, Crumpy, the door prize).
-- Only a pick made inside the room is kept.
-- Shared helpers for airlock / bonus / start pressure-plate buttons (2x2 squares or 4-pad arcs).
-- Prevents getting stuck near the old entrance airlock while teammates stand on the real buttons.
-- (plates table is declared above read_hud so enter/leave hooks can call plates.retire_airlock)

function plates.clear_nav_cache()
	run.nav_cache, run.nav_cache_n, run.path_ok_cache, run.tree_cache, run.gnav_fast = nil, 0, nil, nil, nil
	run.path, run.nav_stick, run.walk_detour, run.walk_direct = nil, nil, nil, nil
	run.wall_cells, run.wall_version = nil, (run.wall_version or 0) + 1
	run.ent_cache = nil
	if plates.get_scene_lists then plates.get_scene_lists(true) end
end

-- True when stage_start_pos sits at the PREVIOUS backstage airlock (walk-through transition).
-- False when the hero teleported fresh into a minigame lobby whose start buttons may sit 150..500u from spawn!
function plates.start_is_old()
	if not run.stage_start_pos then return false end
	if plates.is_old_point and plates.is_old_point(run.stage_start_pos, 650) then return true end
	return not run.stage_teleported
end

function plates.ally_info(hero)
	local team = Entity.GetTeamNum(hero)
	local peers, ready = {}, {}
	local skip_entry = (not run.in_airlock) and (not backstage_open())
	local start_old = skip_entry and plates.start_is_old()
	local tp_fresh = skip_entry and run.stage_teleported and (now() - (run.stage_start_at or 0)) < 2.5
	local function at_old_start(p)
		if not skip_entry or not p then return false end
		if plates.is_old_point and plates.is_old_point(p, 520) then return true end
		if start_old and run.stage_start_pos and (p - run.stage_start_pos):Length2D() < 560 then return true end
		if tp_fresh and run.stage_start_pos and (p - run.stage_start_pos):Length2D() < 260 then return true end
		return false
	end
	for _, u in ipairs(fight.heroes()) do
		if u ~= hero and Entity.IsAlive(u) and Entity.GetTeamNum(u) == team and NPC.IsHero(u) and not NPC.IsIllusion(u) then
			local p = Entity.GetAbsOrigin(u)
			local is_rope_r = NPC.HasModifier(u, "modifier_dark_carnival_tight_rope_ready")
			local is_r = is_rope_r or (NPC.HasModifier(u, PLATE) and not at_old_start(p))
			local e = {unit = u, pos = p, ready = is_r, old_start = at_old_start(p)}
			peers[#peers + 1] = e
			if is_r then ready[#ready + 1] = e end
		end
	end
	-- Tightest cluster of >= 2 allies (within 780u of each other); outside backstage prefer allies who moved off the old entrance
	local cluster_center, cluster_n = nil, 0
	for pass = 1, 2 do
		for i = 1, #peers do
			if pass == 2 or not peers[i].old_start then
				local sx, sy, sz, cnt = peers[i].pos.x, peers[i].pos.y, peers[i].pos.z, 1
				for j = 1, #peers do
					if j ~= i and (pass == 2 or not peers[j].old_start) and (peers[j].pos - peers[i].pos):Length2D() <= 780 then
						sx, sy, sz, cnt = sx + peers[j].pos.x, sy + peers[j].pos.y, sz + peers[j].pos.z, cnt + 1
					end
				end
				if cnt >= 2 and cnt > cluster_n then
					cluster_n = cnt
					cluster_center = Vector(sx / cnt, sy / cnt, sz / cnt)
				end
			end
		end
		if cluster_center then break end
	end
	return peers, ready, cluster_center, cluster_n
end

-- Cached single-pass scan of static-ish scene entities (C_DynamicProp & Logic_Airlock) so repeated
plates._model_fields = {
	"CBodyComponent.m_modelState.m_ModelName",
	"m_CBodyComponent.m_modelState.m_ModelName",
	"m_CBodyComponent.m_skeletonInstance.m_modelState.m_ModelName",
	"m_skeletonInstance.m_modelState.m_ModelName",
	"m_ModelName",
}
plates._generic_prop_names = {
	prop_dynamic = true,
	prop_dynamic_override = true,
	prop_physics = true,
	info_target = true,
	dota_item_drop = true,
	trigger_dota = true,
	env_deferred_light = true,
}

function plates.prop_model(e)
	if not e then return nil end
	local ec = run.ent_cache
	local idx = Entity.GetIndex and Entity.GetIndex(e) or nil
	if ec and idx then
		ec.models = ec.models or {}
		local cached = ec.models[idx]
		if cached ~= nil then return cached or nil end
	end
	local res = nil
	if Entity.GetModelName then
		local ok, m = pcall(Entity.GetModelName, e)
		if ok and type(m) == "string" and m ~= "" then res = m:lower() end
	end
	if not res and Entity.GetField then
		if plates._model_field then
			local ok, m = pcall(Entity.GetField, e, plates._model_field, false)
			if ok and type(m) == "string" and m ~= "" then res = m:lower() end
		end
		if not res then
			for _, fld in ipairs(plates._model_fields) do
				if fld ~= plates._model_field then
					local ok, m = pcall(Entity.GetField, e, fld, false)
					if ok and type(m) == "string" and m ~= "" then
						plates._model_field = fld
						res = m:lower()
						break
					end
				end
			end
		end
	end
	if not res and Entity.GetUnitName then
		local ok, un = pcall(Entity.GetUnitName, e)
		if ok and type(un) == "string" and un ~= "" then
			local lun = un:lower()
			if not plates._generic_prop_names[lun] then res = lun end
		end
	end
	if not res and Entity.GetUnitDesignerName then
		local ok, dn = pcall(Entity.GetUnitDesignerName, e)
		if ok and type(dn) == "string" and dn ~= "" then
			local ldn = dn:lower()
			if not plates._generic_prop_names[ldn] then res = ldn end
		end
	end
	if ec and idx then
		ec.models = ec.models or {}
		ec.models[idx] = res or false
	end
	return res
end

function plates.entity_tag(e)
	if not e then return "" end
	local parts = {}
	if Entity.GetUnitName then
		local ok, un = pcall(Entity.GetUnitName, e)
		if ok and type(un) == "string" and un ~= "" then parts[#parts + 1] = un:lower() end
	elseif Entity.IsNPC and Entity.IsNPC(e) then
		local ok, un = pcall(NPC.GetUnitName, e)
		if ok and type(un) == "string" and un ~= "" then parts[#parts + 1] = un:lower() end
	end
	if Entity.GetUnitDesignerName then
		local ok, dn = pcall(Entity.GetUnitDesignerName, e)
		if ok and type(dn) == "string" and dn ~= "" then
			local ldn = dn:lower()
			if parts[1] ~= ldn then parts[#parts + 1] = ldn end
		end
	end
	local mdl = plates.prop_model(e)
	if mdl and mdl ~= "" and parts[1] ~= mdl and parts[2] ~= mdl then
		parts[#parts + 1] = mdl
	end
	return table.concat(parts, " ")
end

function plates.is_button_model(m)
	if not m then return false end
	return m:find("pressure_trigger", 1, true) ~= nil
		or m:find("ancient_trigger", 1, true) ~= nil
		or m:find("button", 1, true) ~= nil
		or m:find("pressure_plate", 1, true) ~= nil
		or m:find("floor_plate", 1, true) ~= nil
		or m:find("ready_pad", 1, true) ~= nil
		or m:find("start_pad", 1, true) ~= nil
		or m:find("star_pad", 1, true) ~= nil
end

-- queries inside the same 0.7s window don't hammer Entities.GetAll() and spike frame time.
function plates.get_scene_lists(force)
	local t = now()
	local ec = run.ent_cache
	if not force and ec and t < ec.until_t then
		return ec.props, ec.airlocks
	end
	local props, airlocks, globe_balls, cannons, holdout_logic = {}, {}, {}, {}, nil
	for _, e in ipairs(fight.entities()) do
		local cls = Entity.GetClassName(e)
		if cls == "C_DynamicProp" then
			props[#props + 1] = e
		elseif cls == "CDOTA_DarkCarnival_Logic_Airlock" then
			airlocks[#airlocks + 1] = e
		elseif cls == "CDOTA_DarkCarnival_RollingGlobeBall" then
			globe_balls[#globe_balls + 1] = e
		elseif cls == "CDOTA_DarkCarnival_HeroCannonballCannon" then
			cannons[#cannons + 1] = e
		elseif cls and cls:lower():find("holdout", 1, true) then
			holdout_logic = e
		end
	end
	run.ent_cache = {props = props, airlocks = airlocks, globe_balls = globe_balls, cannons = cannons, holdout_logic = holdout_logic, until_t = t + 1.5}
	return props, airlocks
end

function plates.get_globe_balls(force)
	plates.get_scene_lists(force)
	return (run.ent_cache and run.ent_cache.globe_balls) or {}
end

function plates.get_cannons(force)
	plates.get_scene_lists(force)
	return (run.ent_cache and run.ent_cache.cannons) or {}
end

-- Locate a tight 3..6 cluster of C_DynamicProp pads (like the 2x2 red star plates) on flat traversable ground.
function plates.find_cluster(hero, prefer_pos, max_dist, avoid_pos, avoid_r)
	local hpos = Entity.GetAbsOrigin(hero)
	local peers, ready, team_c = plates.ally_info(hero)
	local ref = (ready[1] and ready[1].pos) or prefer_pos or team_c or hpos
	local rad = max_dist or 3800
	local all_props = plates.get_scene_lists()
	local btn_props, any_props = {}, {}
	for _, e in ipairs(all_props) do
		if Entities.Contains(e) then
			local o = Entity.GetAbsOrigin(e)
			if (o - hpos):Length2D() <= rad or (o - ref):Length2D() <= 1400 then
				if GridNav.IsTraversable(o) then
					local m = plates.prop_model(e)
					if plates.is_button_model(m) then
						btn_props[#btn_props + 1] = o
					end
					any_props[#any_props + 1] = o
				end
			end
		end
	end
	local props = (#btn_props >= 3) and btn_props or any_props
	local n = #props
	if n < 3 then return {} end
	-- Connected components where edges are 85..340u on same elevation (|dz| < 40)
	local visited = {}
	local best_pts, best_score = nil, math.huge
	for i = 1, n do
		if not visited[i] then
			local comp = {i}
			visited[i] = true
			local head = 1
			while head <= #comp do
				local ci = comp[head]
				head = head + 1
				local cp = props[ci]
				for j = 1, n do
					if not visited[j] then
						local jp = props[j]
						if math.abs(jp.z - cp.z) < 40 then
							local d = (jp - cp):Length2D()
							if d >= 85 and d <= 340 then
								visited[j] = true
								comp[#comp + 1] = j
							end
						end
					end
				end
			end
			if #comp >= 3 and #comp <= 6 then
				local pts = {}
				local cx, cy, cz = 0, 0, 0
				for _, idx in ipairs(comp) do
					local p = props[idx]
					pts[#pts + 1] = p
					cx, cy, cz = cx + p.x, cy + p.y, cz + p.z
				end
				cx, cy, cz = cx / #pts, cy / #pts, cz / #pts
				local cvec = Vector(cx, cy, cz)
				-- Reject sprawled fence lines (max distance from centroid > 460u)
				local spread = 0
				for _, p in ipairs(pts) do
					local sd = (p - cvec):Length2D()
					if sd > spread then spread = sd end
				end
				if spread <= 460 then
					local skip = avoid_pos and avoid_r and (cvec - avoid_pos):Length2D() < avoid_r
					local has_ready = false
					for _, rp in ipairs(ready) do
						if (rp.pos - cvec):Length2D() <= 550 then has_ready = true break end
					end
					-- Reject plate clusters belonging to a retired/previous backstage behind a closed fence.
					-- Check reachability on the ACTUAL plate pads `pts` (never only on centroid `cvec`, which
					-- can sit on an impassable post/pillar), and use a heavy score penalty instead of hard-dropping
					-- when it might be the only visible cluster in the room.
					local any_path = true
					if not skip and not has_ready then
						local old_r = run.in_airlock and 290 or ((not backstage_open()) and 520 or 0)
						if old_r > 0 and plates.is_old_point and plates.is_old_point(cvec, old_r) then skip = true end
						if not skip and run.in_airlock and plates.path_ok then
							any_path = false
							for _, pt in ipairs(pts) do
								if plates.path_ok(hpos, pt) then any_path = true break end
							end
						end
					end
					if not skip then
						local sc = (cvec - ref):Length2D()
						if #pts == 4 then sc = sc - 950 end
						if has_ready then sc = sc - 4200 end
						if not any_path then sc = sc + 3800 end
						if run.in_airlock and not has_ready and plates.point_visible then
							local vis = plates.point_visible(cvec)
							if vis == false then sc = sc + 2600 end
						end
						if team_c and (team_c - cvec):Length2D() <= 680 then sc = sc - 1400 end
						if not run.in_airlock and run.safe and (cvec - run.safe):Length2D() < 700 then sc = sc + 1600 end
						if sc < best_score then best_score, best_pts = sc, pts end
					end
				end
			end
		end
	end
	if not best_pts then return {} end
	table.sort(best_pts, function(a, b)
		local oa, ob = false, false
		for _, pe in ipairs(peers) do
			if (pe.pos - a):Length2D() < 88 then oa = true end
			if (pe.pos - b):Length2D() < 88 then ob = true end
		end
		if oa ~= ob then return not oa end
		return (a - hpos):Length2D() < (b - hpos):Length2D()
	end)
	return best_pts
end

-- Record the entrance Logic_Airlock right when stepping into backstage so we never lock onto it as the exit.
-- Geometry-agnostic (works in straight, L-, U-, and Z-shaped backstage rooms without invalid half-plane cuts).
function plates.mark_entry_airlock(entry_pos)
	run.entry_airlocks = run.entry_airlocks or {}
	if not entry_pos then return end
	for _, e in ipairs(fight.entities()) do
		if Entity.GetClassName(e) == "CDOTA_DarkCarnival_Logic_Airlock" then
			local o = Entity.GetAbsOrigin(e)
			if o and (o - entry_pos):Length2D() < 560 then
				run.entry_airlocks[Entity.GetIndex(e)] = o
			end
		end
	end
end

function plates.is_entry_airlock(e, o)
	if not run.in_airlock or not e then return false end
	o = o or Entity.GetAbsOrigin(e)
	if not o then return false end
	if run.entry_airlocks then
		local prev = run.entry_airlocks[Entity.GetIndex(e)]
		if prev and (o - prev):Length2D() < 280 then return true end
	end
	return run.airlock_entry ~= nil and (o - run.airlock_entry):Length2D() < 560
end

-- Optional Fog-of-War check (returns true/false when Umbrella exposes FogOfWar, nil otherwise).
-- NOTE: Do NOT index _G here — Umbrella's Lua sandbox leaves _G as nil!
function plates.point_visible(o)
	if not o then return nil end
	local fow = FogOfWar
	if fow and fow.IsPointVisible then
		local ok, res = pcall(fow.IsPointVisible, o)
		if ok and type(res) == "boolean" then return res end
	end
	return nil
end

-- Helper: append coordinate to a deduplicated list (entindex-independent previous-room memory).
local function push_old_pt(list, o, min_sep)
	if not o then return end
	local sep = min_sep or 110
	for _, p in ipairs(list) do
		if (o.x - p.x) ^ 2 + (o.y - p.y) ^ 2 < sep * sep and math.abs((o.z or 0) - (p.z or 0)) < 120 then
			return
		end
	end
	list[#list + 1] = {x = o.x, y = o.y, z = o.z or 0}
end

function plates.is_old_point(o, rad)
	if not o then return false end
	local r2 = (rad or 210) ^ 2
	if run.old_npc_pts then
		for _, p in ipairs(run.old_npc_pts) do
			local dx, dy = o.x - p.x, o.y - p.y
			if dx * dx + dy * dy <= r2 and math.abs((o.z or 0) - p.z) < 160 then
				return true
			end
		end
	end
	if run.old_plate_pts then
		-- Exact positions of retired backstage airlock pressure plates: tight 110u match so they are
		-- 100% rejected from any direction without expanding a wide ban circle into a close new room.
		for _, p in ipairs(run.old_plate_pts) do
			local dx, dy = o.x - p.x, o.y - p.y
			if dx * dx + dy * dy <= 110 * 110 and math.abs((o.z or 0) - p.z) < 160 then
				return true
			end
		end
	end
	if run.old_al_pts then
		-- CDOTA_DarkCarnival_Logic_Airlock sits ~640u above floor height (z=768 vs floor z=128),
		-- so match retired airlocks with a wide Z tolerance (< 820u).
		for _, p in ipairs(run.old_al_pts) do
			local dx, dy = o.x - p.x, o.y - p.y
			if dx * dx + dy * dy <= r2 and math.abs((o.z or 0) - p.z) < 820 then
				return true
			end
		end
	end
	return false
end

-- Unit-safe previous-airlock check (handles entindex reuse AND respawned NPCs/chests on old rugs).
function plates.is_old_npc(npc)
	if not npc then return false end
	local o = Entity.GetAbsOrigin(npc)
	if not o then return false end
	if run.old_npcs then
		local old = run.old_npcs[Entity.GetIndex(npc)]
		if old and (o - old):Length2D() < 280 then return true end
	end
	if run.old_npc_pts then
		for _, p in ipairs(run.old_npc_pts) do
			local dx, dy = o.x - p.x, o.y - p.y
			if dx * dx + dy * dy <= 210 * 210 and math.abs((o.z or 0) - p.z) < 160 then
				return true
			end
		end
	end
	return false
end

function plates.is_bad_npc(npc)
	if not npc or not run.bad_airlock_npcs then return false end
	local t = now()
	local idx = Entity.GetIndex(npc)
	local rec = run.bad_airlock_npcs[idx]
	if rec and t < rec.until_t then return true end
	local o = Entity.GetAbsOrigin(npc)
	if o then
		for _, r in pairs(run.bad_airlock_npcs) do
			if t < r.until_t and r.pos then
				local dx, dy = o.x - r.pos.x, o.y - r.pos.y
				if dx * dx + dy * dy <= 165 * 165 then return true end
			end
		end
	end
	return false
end

function plates.ban_npc(npc, dur, reason)
	if not npc then return end
	run.bad_airlock_npcs = run.bad_airlock_npcs or {}
	local idx = Entity.GetIndex(npc)
	local o = Entity.GetAbsOrigin(npc)
	run.bad_airlock_npcs[idx] = {until_t = now() + (dur or 45), pos = o and {x = o.x, y = o.y, z = o.z or 0} or nil}
	log("airlock: banned unreachable target", NPC.GetUnitName(npc) or "?", idx, reason or "wall")
end

-- Continuously record visible non-dormant objects we actually saw in the current backstage
-- so even huge winding backstages are completely retired when we leave.
function plates.track_airlock_entities(hero)
	if not run.in_airlock or not hero then return end
	local t = now()
	if t < (run.next_al_track or 0) then return end
	run.next_al_track = t + 0.8
	if type(run.cur_airlock_seen) ~= "table" or type(run.cur_airlock_seen.npcs) ~= "table" or type(run.cur_airlock_seen.als) ~= "table" then
		run.cur_airlock_seen = {npcs = {}, als = {}}
	end
	local seen_n = run.cur_airlock_seen.npcs
	local seen_a = run.cur_airlock_seen.als
	local hpos = Entity.GetAbsOrigin(hero)
	for _, n in ipairs(fight.world()) do
		if Entity.IsAlive(n) and not Entity.IsDormant(n) then
			local nm = NPC.GetUnitName(n) or ""
			if nm:find(NPC_PREFIX, 1, true) == 1 or nm == SHOPKEEPER or nm == "npc_dota_dark_carnival_shrine"
				or nm == "npc_dota_dark_carnival_elite_chest" or nm:find("door_prize", 1, true)
				or nm == "npc_dota_building_airlock_indicator" then
				local o = Entity.GetAbsOrigin(n)
				if o and (o - hpos):Length2D() < 1600 and plates.point_visible(o) ~= false then
					seen_n[Entity.GetIndex(n)] = o
				end
			end
		end
	end
	local _, airlocks = plates.get_scene_lists()
	for _, e in ipairs(airlocks) do
		if Entities.Contains(e) and not Entity.IsDormant(e) then
			local o = Entity.GetAbsOrigin(e)
			if o and (o - hpos):Length2D() < 1600 and plates.point_visible(o) ~= false then
				seen_a[Entity.GetIndex(e)] = o
			end
		end
	end
end

function plates.retire_airlock(origin_override)
	run.old_npcs = run.old_npcs or {}
	run.old_airlocks = run.old_airlocks or {}
	run.old_npc_pts = run.old_npc_pts or {}
	run.old_al_pts = run.old_al_pts or {}
	run.old_plate_pts = run.old_plate_pts or {}
	if run.cur_airlock_seen then
		for idx, o in pairs(run.cur_airlock_seen.npcs or {}) do
			run.old_npcs[idx] = o
			push_old_pt(run.old_npc_pts, o, 110)
		end
		for idx, o in pairs(run.cur_airlock_seen.als or {}) do
			run.old_airlocks[idx] = o
			push_old_pt(run.old_al_pts, o, 140)
		end
	end
	if run.airlock and Entities.Contains(run.airlock) then
		local o = Entity.GetAbsOrigin(run.airlock)
		run.old_airlocks[Entity.GetIndex(run.airlock)] = o
		push_old_pt(run.old_al_pts, o, 140)
	end
	for idx, o in pairs(run.entry_airlocks or {}) do
		run.old_airlocks[idx] = o
		push_old_pt(run.old_al_pts, o, 140)
	end
	local hero = Heroes.GetLocal()
	local hpos = origin_override or (hero and Entity.GetAbsOrigin(hero)) or nil
	local ref = origin_override or run.airlock_entry or hpos
	local function near_room(o, r)
		if not o then return false end
		if ref and (o - ref):Length2D() < r then return true end
		if not origin_override and hpos and (o - hpos):Length2D() < r then return true end
		return false
	end
	if ref or hpos then
		local anchor_p = ref or hpos
		local retired_als = {}
		local all_ents = fight.entities()
		for _, e in ipairs(all_ents) do
			if Entity.GetClassName(e) == "CDOTA_DarkCarnival_Logic_Airlock" then
				local o = Entity.GetAbsOrigin(e)
				if near_room(o, 1100) then
					run.old_airlocks[Entity.GetIndex(e)] = o
					push_old_pt(run.old_al_pts, o, 140)
					retired_als[#retired_als + 1] = o
				end
			end
		end
		if #retired_als > 0 then
			for _, e in ipairs(all_ents) do
				if Entity.GetClassName(e) == "C_DynamicProp" then
					local o = Entity.GetAbsOrigin(e)
					if o and plates.is_button_model(plates.prop_model(e)) then
						for _, ao in ipairs(retired_als) do
							if (o - ao):Length2D() <= 460 then
								push_old_pt(run.old_plate_pts, o, 75)
								break
							end
						end
					end
				end
			end
		end
		for _, n in ipairs(fight.world()) do
			if Entity.IsAlive(n) then
				local nm = NPC.GetUnitName(n) or ""
				if nm:find(NPC_PREFIX, 1, true) == 1 or nm == SHOPKEEPER or nm == "npc_dota_dark_carnival_shrine"
					or nm == "npc_dota_dark_carnival_elite_chest" or nm:find("door_prize", 1, true)
					or nm == "npc_dota_building_airlock_indicator" then
					local o = Entity.GetAbsOrigin(n)
					-- Retire entities that belong to the room we just left (visible/close & path-connected),
					-- without retiring entities sitting inside an UNVISITED adjacent backstage across a wall/arena!
					local vis = plates.point_visible(o)
					local is_lit = not Entity.IsDormant(n) and vis ~= false
					local in_cur = (is_lit and near_room(o, 2600) and (not plates.near_path_ok or plates.near_path_ok(anchor_p, o, 220)))
						or near_room(o, 650)
					if in_cur then
						run.old_npcs[Entity.GetIndex(n)] = o
						push_old_pt(run.old_npc_pts, o, 110)
					end
				end
			end
		end
	end
end

local function find_airlock(hero)
	local peers, ready, team_c = plates.ally_info(hero)
	local hpos = Entity.GetAbsOrigin(hero)
	local bad_map = run.bad_airlocks or {}
	local old_map = run.old_airlocks or {}
	local function is_old_al(e, o)
		local prev = old_map[Entity.GetIndex(e)]
		if prev ~= nil and (o - prev):Length2D() < 280 then return true end
		if run.old_al_pts then
			for _, p in ipairs(run.old_al_pts) do
				local dx, dy = o.x - p.x, o.y - p.y
				if dx * dx + dy * dy <= 310 * 310 and math.abs((o.z or 0) - p.z) < 160 then
					return true
				end
			end
		end
		return false
	end
	local function ready_near(o)
		for _, rp in ipairs(ready) do
			if (rp.pos - o):Length2D() <= 680 then return true end
		end
		return false
	end
	if run.in_airlock and run.airlock and Entities.Contains(run.airlock) then
		local cidx = Entity.GetIndex(run.airlock)
		local cached_o = Entity.GetAbsOrigin(run.airlock)
		local bad = bad_map[cidx] == true or is_old_al(run.airlock, cached_o)
			or (plates.is_entry_airlock(run.airlock, cached_o) and not ready_near(cached_o))
		for _, rp in ipairs(ready) do
			if (rp.pos - cached_o):Length2D() > 700 then bad = true break end
		end
		if not bad and not ready[1] and team_c and run.airlock_entry then
			local td = (team_c - run.airlock_entry):Length2D()
			local cd = (cached_o - run.airlock_entry):Length2D()
			if td > cd + 700 and (team_c - cached_o):Length2D() > 800 then bad = true end
		end
		if not bad then return run.airlock end
		run.airlock = nil
	end
	local anchor = Entity.GetAbsOrigin(hero)
	if ready[1] then
		anchor = ready[1].pos
	elseif run.in_airlock then
		local entry = run.airlock_entry
		-- Prefer the room's event NPC / shopkeeper (the exit plates always sit beside them), then grouped allies
		local npc = nearest_npc(hero, function(name, n)
			if not (name:find(NPC_PREFIX, 1, true) == 1 or name == SHOPKEEPER) then return false end
			if plates.is_old_npc(n) or plates.is_bad_npc(n) then return false end
			local no = Entity.GetAbsOrigin(n)
			if plates.point_visible(no) == false then return false end
			if plates.near_path_ok and not plates.near_path_ok(hpos, no, 150) then return false end
			return not entry or (no - entry):Length2D() > 380
		end, 4600) or nearest_npc(hero, function(name, n)
			if not (name:find(NPC_PREFIX, 1, true) == 1 or name == SHOPKEEPER) then return false end
			if plates.is_old_npc(n) or plates.is_bad_npc(n) then return false end
			local no = Entity.GetAbsOrigin(n)
			if plates.near_path_ok and not plates.near_path_ok(hpos, no, 150) then return false end
			return true
		end, 4600)
		if team_c and entry and (team_c - entry):Length2D() > 500 then
			anchor = team_c
		elseif npc then
			anchor = Entity.GetAbsOrigin(npc)
		elseif team_c then
			anchor = team_c
		elseif entry then
			local best_p, best_pd = nil, 450
			for _, pe in ipairs(peers) do
				local pd = (pe.pos - entry):Length2D()
				if pd > best_pd then best_p, best_pd = pe.pos, pd end
			end
			if best_p then anchor = best_p end
		end
	elseif run.arrow then
		anchor = run.arrow
	elseif team_c then
		anchor = team_c
	end
	local cands = {}
	local _, airlocks = plates.get_scene_lists()
	for _, e in ipairs(airlocks) do
		if Entities.Contains(e) then
			local o = Entity.GetAbsOrigin(e)
			local d = (o - anchor):Length2D()
			if d < 5800 then
				cands[#cands + 1] = {
					e = e, o = o, d = d,
					bad = bad_map[Entity.GetIndex(e)] == true,
					old = is_old_al(e, o),
					entry = plates.is_entry_airlock(e, o),
				}
			end
		end
	end
	local has_non_spawn = false
	if not run.in_airlock and run.safe and not ready[1] then
		for _, c in ipairs(cands) do
			if (c.o - run.safe):Length2D() > 850 and not c.old then has_non_spawn = true break end
		end
	end
	local best, pick = math.huge, nil
	for _, c in ipairs(cands) do
		local skip = false
		local sc = c.d
		if run.in_airlock then
			-- Inside backstage, NEVER return the closed entrance arch or a retired/banned arch
			-- unless an ally is already standing ready on it.
			-- NOTE: Logic_Airlock itself often sits INSIDE an unwalkable archway wall, so check a ring
			-- around it and only penalize (never hard-skip the room's only exit arch!).
			if (c.entry or c.old or c.bad) and not ready_near(c.o) then skip = true end
			if not skip and not ready_near(c.o) and plates.near_path_ok and not plates.near_path_ok(hpos, c.o, 220) then
				sc = sc + 3400
			end
		elseif not ready[1] then
			if c.old or c.bad then skip = true end
			if has_non_spawn and (c.o - run.safe):Length2D() < 750 then skip = true end
		end
		if run.in_airlock and not ready_near(c.o) and plates.point_visible(c.o) == false then
			sc = sc + 2600
		end
		if not skip and sc < best then
			best, pick = sc, c.e
		end
	end
	if run.in_airlock then run.airlock = pick end
	return pick
end

-- Drops from crates and kills; walking over one takes it. The entity list is scanned once a second.
-- Classify a ground pickup (`CDOTA_DarkCarnival_Pickup` or `CDOTA_Item_Physical`) so we can:
--  1) skip HP/mana orbs/potions when hero already has full HP/mana (>= 88%)
--  2) always prioritize bonus lives, boss coins, tomes, and own affixes
--  3) reject teammate-owned affixes/drops immediately when ownership fields exist
function plates.pickup_desc(e)
	local parts = {}
	local cn = Entity.GetClassName(e)
	if cn and cn ~= "" then parts[#parts + 1] = cn:lower() end
	local un = Entity.GetUnitName and Entity.GetUnitName(e)
	if type(un) == "string" and un ~= "" then parts[#parts + 1] = un:lower() end
	if PhysicalItems and PhysicalItems.GetItem then
		local ok_pi, it = pcall(PhysicalItems.GetItem, e)
		if ok_pi and it then
			local ok_nm, nm = pcall(Ability.GetName, it)
			if ok_nm and type(nm) == "string" and nm ~= "" then parts[#parts + 1] = nm:lower() end
		end
	end
	if Entity.GetModelName then
		local ok_m, m = pcall(Entity.GetModelName, e)
		if ok_m and type(m) == "string" and m ~= "" then parts[#parts + 1] = m:lower() end
	end
	if Entity.GetField then
		for _, fld in ipairs({"m_szPickupName", "m_strPickupName", "m_iszPickupName", "m_szItemName", "m_hItem"}) do
			local ok_f, fv = pcall(Entity.GetField, e, fld, false)
			if ok_f and fv then
				if type(fv) == "string" and fv ~= "" then
					parts[#parts + 1] = fv:lower()
				elseif type(fv) == "userdata" and Entity.IsEntity and Entity.IsEntity(fv) then
					local ok_an, an = pcall(Ability.GetName, fv)
					if ok_an and type(an) == "string" and an ~= "" then parts[#parts + 1] = an:lower() end
				end
			end
		end
	end
	return table.concat(parts, " ")
end

function plates.classify_pickup(e)
	local s = plates.pickup_desc(e)
	-- Check bonus lives & revives FIRST so "heart_container"/"life" is never mistaken for an HP orb
	if s:find("extra_life", 1, true) or s:find("bonus_life", 1, true) or s:find("life_pickup", 1, true)
		or s:find("item_dark_carnival_life", 1, true) or s:find("revive", 1, true) or s:find("aegis", 1, true)
		or s:find("1up", 1, true) or s:find("heart_container", 1, true) or s:find("phoenix_ash", 1, true) then
		return "life", s
	end
	-- Affixes / scrolls / socket tools / souvenirs / relics
	if s:find("affix", 1, true) or s:find("scroll", 1, true) or s:find("augment", 1, true)
		or s:find("socket_tool", 1, true) or s:find("relic_", 1, true) or s:find("souvenir", 1, true) then
		return "affix", s
	end
	-- Coins / gold bags / tickets / cogs / treasure
	if s:find("coin", 1, true) or s:find("gold", 1, true) or s:find("bag_of_gold", 1, true)
		or s:find("goblins_greed", 1, true) or s:find("treasure", 1, true) or s:find("jackpot", 1, true)
		or s:find("ticket", 1, true) or s:find("cog", 1, true) or s:find("gem", 1, true)
		or s:find("bounty", 1, true) or s:find("dollar", 1, true) or s:find("money", 1, true) then
		return "coin", s
	end
	-- Tomes / XP / shards / stat books
	if s:find("tome", 1, true) or s:find("aghanim", 1, true) or s:find("shard", 1, true)
		or s:find("xp_pickup", 1, true) or s:find("wisdom", 1, true) or s:find("book", 1, true)
		or s:find("attribute", 1, true) or s:find("star", 1, true) or s:find("cheese", 1, true) then
		return "tome", s
	end
	-- Pure mana pickups (clarities, mangoes, mana potions, blue orbs)
	if s:find("mana", 1, true) or s:find("mp_orb", 1, true) or s:find("mp_pot", 1, true)
		or s:find("clarity", 1, true) or s:find("mango", 1, true) or s:find("famango", 1, true)
		or s:find("blue_potion", 1, true) or s:find("potion_blue", 1, true) or s:find("orb_blue", 1, true)
		or s:find("bottle_mp", 1, true) or s:find("arcane_orb", 1, true) or s:find("soda", 1, true) then
		return "mana", s
	end
	-- Pure HP healing pickups (salves, flasks, tangos, meat/food, health potions, red/green heal orbs)
	if s:find("health", 1, true) or s:find("heal", 1, true) or s:find("hp_orb", 1, true) or s:find("hp_pot", 1, true)
		or s:find("salve", 1, true) or s:find("flask", 1, true) or s:find("tango", 1, true)
		or s:find("faerie", 1, true) or s:find("meat", 1, true) or s:find("drumstick", 1, true)
		or s:find("turkey", 1, true) or s:find("chicken", 1, true) or s:find("ham", 1, true)
		or s:find("apple", 1, true) or s:find("cake", 1, true) or s:find("food", 1, true)
		or s:find("candy_heal", 1, true) or s:find("lollipop", 1, true) or s:find("popcorn", 1, true)
		or s:find("hotdog", 1, true) or s:find("pretzel", 1, true) or s:find("red_potion", 1, true)
		or s:find("potion_red", 1, true) or s:find("potion_green", 1, true) or s:find("green_potion", 1, true)
		or s:find("orb_red", 1, true) or s:find("orb_green", 1, true) or s:find("cube_green", 1, true)
		or s:find("green_cube", 1, true) or s:find("heal_box", 1, true) or s:find("hp_box", 1, true)
		or s:find("medkit", 1, true) or s:find("candy", 1, true) or s:find("berry", 1, true)
		or s:find("lotus", 1, true) or s:find("cookie", 1, true) or s:find("donut", 1, true)
		or s:find("elixir", 1, true) or s:find("present", 1, true) or s:find("gift", 1, true)
		or s:find("regen", 1, true) or s:find("heart_small", 1, true) or s:find("bottle_hp", 1, true) then
		return "hp", s
	end
	-- Hazards on ground (never pick up!)
	if s:find("banana", 1, true) or s:find("peel", 1, true) or s:find("bomb", 1, true)
		or s:find("mine", 1, true) or s:find("trap", 1, true) or s:find("hazard", 1, true) then
		return "hazard", s
	end
	-- Generic "life" after healing checks
	if s:find("life", 1, true) then return "life", s end
	return "other", s
end

function plates.is_other_owner(hero, e)
	if not (Entity.GetField and hero and e) then return false end
	local my_pid = nil
	if Hero and Hero.GetPlayerID then
		local ok_p, pid = pcall(Hero.GetPlayerID, hero)
		if ok_p and type(pid) == "number" and pid >= 0 then my_pid = pid end
	end
	if not my_pid then
		local ok_p, pid = pcall(Entity.GetField, hero, "m_iPlayerID", false)
		if ok_p and type(pid) == "number" and pid >= 0 then my_pid = pid end
	end
	if my_pid then
		for _, fld in ipairs({"m_iOwnerPlayerID", "m_nPlayerOwnerID", "m_nTargetPlayerID", "m_iPlayerOwnerID", "m_iPlayerID"}) do
			local ok_f, ov = pcall(Entity.GetField, e, fld, false)
			if ok_f and type(ov) == "number" and ov >= 0 and ov ~= my_pid then
				return true
			end
		end
	end
	return false
end

function plates.mana_frac(hero)
	local mm = NPC.GetMaxMana and NPC.GetMaxMana(hero) or 0
	if not mm or mm <= 1 then return 1.0 end
	local m = NPC.GetMana and NPC.GetMana(hero) or 0
	return m / mm
end

local function nearest_pickup(hero, radius, opts)
	local t = now()
	-- Boss/captain alive anywhere near the current fight: never detour for coins first.
	if opts and opts.coins_only then
		local hpos = Entity.GetAbsOrigin(hero)
		if hpos then
			local boss_room = run.boss_room or (run.objectives and run.objectives.DefeatBoss ~= nil)
			for _, u in ipairs(fight.enemies(hero, hpos, boss_room and 5000 or 2400)) do
				if fight.is_captain_or_above(u) then return nil end
			end
		end
	end
	local scan_interval = (opts and opts.fast) and 0.35 or 0.75
	if t >= (run.next_pickup_scan or 0) then
		run.next_pickup_scan = t + scan_interval
		local list, seen = {}, {}
		local all_e = fight.entities()
		if type(all_e) == "table" then
			for _, e in pairs(all_e) do
				if e and Entity.IsEntity(e) then
					local cn = Entity.GetClassName(e) or ""
					local is_phys = (cn == "CDOTA_Item_Physical" or cn == "C_DOTA_Item_Physical")
					if cn == "CDOTA_DarkCarnival_Pickup" or cn == "C_DOTA_DarkCarnival_Pickup" or is_phys then
						local idx = Entity.GetIndex(e)
						if not seen[idx] then
							seen[idx] = true
							list[#list + 1] = {e = e, idx = idx, phys = is_phys}
						end
					end
				end
			end
		end
		local plist = fight.physical_items()
		if type(plist) == "table" then
			for _, pi in pairs(plist) do
				if pi and Entity.IsEntity(pi) then
					local idx = Entity.GetIndex(pi)
					if not seen[idx] then
						seen[idx] = true
						list[#list + 1] = {e = pi, idx = idx, phys = true}
					end
				end
			end
		end
		run.pickups = list
	end
	run.pickup_skip = run.pickup_skip or {}
	run.pickup_skip_temp = run.pickup_skip_temp or {}
	run.pickup_meta = run.pickup_meta or {}
	local pos = Entity.GetAbsOrigin(hero)
	local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
	local mp = plates.mana_frac(hero)
	local include_phys = opts == nil or opts.include_physical ~= false
	local coins_only = opts and opts.coins_only == true
	local heal_priority = opts and opts.heal_priority == true
	local heal_only = opts and opts.heal_only == true
	local check_path = opts and opts.check_path == true
	local safe_only = opts and opts.safe_only == true
	local allow_hp_t = (opts and opts.hp_thresh) or 0.86
	local allow_mp_t = (opts and opts.mp_thresh) or 0.86
	local best_sc, pick, pick_info = math.huge, nil, nil
	for _, rec in ipairs(run.pickups or {}) do
		local e, idx = rec.e, rec.idx
		if (include_phys or not rec.phys)
			and Entities.Contains(e) and not Entity.IsDormant(e)
			and not run.pickup_skip[idx]
			and not (run.pickup_skip_temp[idx] and t < run.pickup_skip_temp[idx]) then
			local o = Entity.GetAbsOrigin(e)
			if o and math.abs((o.z or pos.z) - pos.z) <= 280 then
				local d = (o - pos):Length2D()
				if d <= radius then
					local meta = run.pickup_meta[idx]
					if not meta or meta.e ~= e then
						local other_own = plates.is_other_owner(hero, e)
						local k_p, d_p = nil, nil
						if not other_own then k_p, d_p = plates.classify_pickup(e) end
						meta = {e = e, other = other_own, kind = k_p, desc = d_p}
						run.pickup_meta[idx] = meta
					end
					if meta.other then
						run.pickup_skip[idx] = true
					elseif plates.is_old_point(o, 220) then
						run.pickup_skip[idx] = true
					else
						local kind, desc = meta.kind, meta.desc
						-- One-time debug inspect of unknown pickup models so we can expand classify_pickup if needed
						if kind == "other" and ui.debug and ui.debug:Get() then
							run.pickup_seen_dbg = run.pickup_seen_dbg or {}
							if not run.pickup_seen_dbg[desc] then
								run.pickup_seen_dbg[desc] = true
								log("pickup dbg", desc:sub(1, 90))
							end
						end
						local skip_kind = (kind == "hazard")
							or (kind == "hp" and hp >= allow_hp_t)
							or (kind == "mana" and mp >= allow_mp_t)
							or (kind == "other" and not rec.phys and hp >= 0.84 and mp >= 0.78 and d > 180)
							or (heal_only and kind ~= "hp" and kind ~= "life" and not (kind == "other" and hp < 0.45 and not rec.phys))
							or (coins_only and kind ~= "coin" and kind ~= "life" and kind ~= "tome" and kind ~= "affix" and (kind ~= "other" or not rec.phys))
							or (coins_only and kind == "other" and hp >= 0.90 and mp >= 0.85 and not rec.phys and d > 220)
						-- Never detour backwards away from the exit for heal/mana/unknown orbs when healthy
						if not skip_kind and opts and opts.exit_pos and (kind == "hp" or kind == "mana" or kind == "other") and hp >= 0.72 then
							local d_me_ex = (pos - opts.exit_pos):Length2D()
							local d_it_ex = (o - opts.exit_pos):Length2D()
							if d_it_ex > d_me_ex + 200 and d > 180 then
								skip_kind = true
							end
						end
						-- Don't waste backpack/pickup attempts on teammate/unpickable physical items if inventory is totally 9/9 full (unless coin/life/tome)
						if not skip_kind and rec.phys and kind == "affix" then
							local has_free = false
							for sl = 0, 8 do
								if not NPC.GetItemByIndex(hero, sl) then has_free = true; break end
							end
							if not has_free then skip_kind = true end
						end
						if not skip_kind and safe_only then
							if shared.danger_at and shared.danger_at(o.x, o.y) > 0.25 then
								skip_kind = true
							end
						end
						if not skip_kind and check_path then
							if not plates.near_path_ok(pos, o, 110) then
								skip_kind = true
							end
						end
						if not skip_kind then
							-- Priority bias: when low HP with heal_priority, rush healing cubes/orbs first!
							local bonus
							if heal_priority and hp < 0.58 then
								bonus = (kind == "hp" and -1400)
									or (kind == "life" and -900)
									or (kind == "other" and -480)
									or (kind == "coin" and -160)
									or 0
							else
								bonus = (kind == "life" and -420)
									or (kind == "coin" and -90)
									or (kind == "affix" and -220)
									or (kind == "tome" and -200)
									or (kind == "hp" and hp < 0.48 and -520)
									or 0
							end
							local sc = d + bonus
							if sc < best_sc then
								best_sc, pick, pick_info = sc, e, {idx = idx, phys = rec.phys, kind = kind, pos = o, d = d}
							end
						end
					end
				end
			end
		end
	end
	return pick, pick_info
end

-- Walk to or interact with a ground pickup with strict timeout protection against teammate-owned affixes
-- and full-HP/MP orbs that cannot be consumed. Returns true if an action was taken.
function plates.approach_pickup(hero, e, info, max_walk_s)
	if not (e and Entities.Contains(e) and not Entity.IsDormant(e)) then
		run.pickup_watch = nil
		return false
	end
	local t = now()
	local idx = (info and info.idx) or Entity.GetIndex(e)
	local o = (info and info.pos) or Entity.GetAbsOrigin(e)
	local is_phys = info and info.phys == true
	local kind = (info and info.kind) or "other"
	local pos = Entity.GetAbsOrigin(hero)
	local d = (o - pos):Length2D()
	run.pickup_skip = run.pickup_skip or {}
	run.pickup_skip_temp = run.pickup_skip_temp or {}

	local pw = run.pickup_watch
	if not pw or pw.idx ~= idx then
		pw = {idx = idx, started = t, arrived = nil, clicked = 0, last_pos = pos, move_t = t}
		run.pickup_watch = pw
	end
	if (pos - pw.last_pos):Length2D() > 38 then
		pw.last_pos, pw.move_t = pos, t
	end
	local arrive_r = is_phys and 175 or 72
	if d <= arrive_r then
		pw.arrived = pw.arrived or t
		local hold_s = t - pw.arrived
		local max_hold = is_phys and 1.15 or 0.90
		if hold_s >= max_hold then
			-- Still on the ground after standing right on it / clicking PICKUP_ITEM:
			-- if unknown pickup while hero is near-full HP/MP, assume full heal/mana orb (temp skip 10s);
			-- otherwise permanently skip (teammate's affix or already-claimed drop)!
			local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
			local mp = plates.mana_frac(hero)
			if not is_phys and kind == "other" and (hp >= 0.94 or mp >= 0.94) then
				run.pickup_skip_temp[idx] = t + 10.0
				log("pickup: temp skip full-resource orb", idx)
			else
				run.pickup_skip[idx] = true
				log("pickup: skipping unpickable/ally drop", kind, idx)
			end
			run.pickup_watch = nil
			return false
		end
	elseif (t - pw.started > (max_walk_s or 4.0)) or (t - pw.move_t > 2.0 and not NPC.IsStunned(hero)) then
		run.pickup_skip[idx] = true
		run.pickup_watch = nil
		log("pickup: skipping unreachable drop", kind, idx)
		return false
	end

	set_task("pickup")
	if is_phys and d <= 260 then
		if t >= (pw.clicked or 0) then
			pw.clicked = t + 0.45
			if ORDER.DOTA_UNIT_ORDER_PICKUP_ITEM then
				order(ORDER.DOTA_UNIT_ORDER_PICKUP_ITEM, e)
			else
				order(ORDER.DOTA_UNIT_ORDER_MOVE_TO_TARGET, e)
			end
		end
	elseif d <= 130 then
		move_to(o, false)
	else
		walk_to(o, false)
	end
	return true
end

-- Seconds left on the stage clock, from the mode's own entity (nil until it turns up).
local function phase_left()
	local gm = run.gamemode
	if not (gm and Entities.Contains(gm)) then
		gm = nil
		if now() >= (run.next_gm_scan or 0) then
			run.next_gm_scan = now() + 5
			for _, e in ipairs(fight.entities()) do
				if Entity.GetClassName(e) == "CDOTA_DarkCarnival_GameMode" then gm = e break end
			end
		end
		run.gamemode = gm
	end
	if gm then
		local rn = Entity.GetField(gm, "m_nCurrentRoundNumber")
		if type(rn) == "number" and rn > 0 then shared.round_num = rn end
	end
	local left = gm and Entity.GetField(gm, "m_nPhaseTimeLeft")
	-- -1 between stages
	if type(left) == "number" and left >= 0 then return left end
	-- fallback: the "ten seconds left" notice
	if run.ten_left then return math.max(0, 10 - (now() - run.ten_left)) end
	return nil
end

-- Stage 1 and 2 finale bosses leave when the 120 s clock runs out; only Cogliacci (rounds 14-15)
-- has to die. If the boss won't go down in time, just stay alive until the clock frees the way.
local function boss_out_of_reach(hero)
	local round = run.gamemode and Entity.GetField(run.gamemode, "m_nCurrentRoundNumber")
	local left = phase_left()
	-- rounds 11-13 have no boss, so 12 splits the finales from Cogliacci whichever way rounds count
	if type(round) ~= "number" or round >= 12 or not left then return false end
	-- Stay aggressive unless timer is actually getting low!
	if left > 42 then
		run.boss_hopeless = false
		return false
	end
	local boss
	for _, u in ipairs(fight.enemies(hero, Entity.GetAbsOrigin(hero), 14000)) do
		local un = NPC.GetUnitName(u.npc) or ""
		if un:find("_automaton$") or NPC.IsBoss(u.npc) or un:find("_boss_", 1, true) then
			boss = u
			break
		end
	end
	if not boss then return false end
	-- Never give up on a killable boss (below 58% HP) — fight to the death!
	local bmax = math.max(1, Entity.GetMaxHealth(boss.npc))
	if boss.hp / bmax < 0.58 then
		run.boss_hopeless = false
		return false
	end
	local t = now()
	local samples = run.boss_samples or {}
	run.boss_samples = samples
	if #samples == 0 or t - samples[#samples].t >= 1 then samples[#samples + 1] = {t = t, hp = boss.hp} end
	while #samples > 1 and t - samples[1].t > 45 do table.remove(samples, 1) end
	local first = samples[1]
	-- Require a full 36s damage window so invulnerable/jump/spotlight phases never falsely abort DPS!
	if t - first.t < 36 then return false end
	local rate = (first.hp - boss.hp) / (t - first.t)
	local near_allies = 0
	for _, ally in ipairs(Heroes.InRadius(Vector(boss.x, boss.y, boss.z or 0), 1800, Entity.GetTeamNum(hero), Enum.TeamType.TEAM_FRIEND, true, true) or {}) do
		if ally ~= hero and Entity.IsAlive(ally) and not NPC.IsIllusion(ally) then
			near_allies = near_allies + 1
		end
	end
	-- Much stricter threshold: only concede a truly hopeless unkillable DPS wall in the final seconds
	local margin = near_allies >= 2 and 1.95 or 1.60
	local hopeless = (rate <= 0 and left < 22) or (rate > 0 and boss.hp / rate > left * margin and left < 30)
	if hopeless ~= run.boss_hopeless then
		log("boss", hopeless and "out of reach, surviving the clock" or "within reach", string.format("hp %.0f, %.0f/s, %.0fs left", boss.hp, rate, left))
	end
	run.boss_hopeless = hopeless
	return hopeless
end

--#region Pathing
-- Our own path search on the 64-unit nav grid. GridNav.BuildPath doesn't know the stage's fences
-- and props; this one also treats walls learned by bumping into them (run.wall_cells) as shut.
local GRID = 64
local function cell_of(v) return math.floor(v / GRID) end
local function grid_key(cx, cy) return (cx + 1024) * 4096 + (cy + 1024) end

local function wall_cell_blocked(cells, k, t)
	if not cells then return false end
	local exp = cells[k]
	return exp ~= nil and t < exp
end

-- remember a wall point the nav grid doesn't have (with TTL so narrow corridors never stay sealed)
local function learn_wall_cell(x, y, ttl)
	run.wall_cells = run.wall_cells or {}
	local t = now()
	local key = grid_key(cell_of(x), cell_of(y))
	-- During an open-exit rush (or a clocked Survive/DefeatBoss arena) a stamped "wall" inside the
	-- only corridor seals it. Keep those walls short so they decay before they misroute the hero.
	local ttl_eff = ttl or 45
	if run.backstage_since or run.timed_stage then ttl_eff = math.min(ttl_eff, 8) end
	local until_t = t + ttl_eff
	local cur = run.wall_cells[key]
	if cur and cur > t then
		-- Already a live wall cell: only extend expiry. The wall SET is unchanged,
		-- so keep wall_version stable and the A* nav cache stays valid.
		run.wall_cells[key] = math.max(cur, until_t)
		return
	end
	run.wall_cells[key] = until_t
	run.wall_version = (run.wall_version or 0) + 1
end

-- the Dodger plans its escapes over the same wall map
shared.learn_wall = learn_wall_cell
shared.blocked_at = function(x, y)
	return wall_cell_blocked(run.wall_cells, grid_key(cell_of(x), cell_of(y)), now())
end

-- Cached spatial index of active map trees & temp trees (Umbrella API v2.0: GridNav.IsTraversable
-- checks terrain flags only and returns true right on top of C_DOTA_MapTree trunks!).
-- Static map trees never move, so we bucket Trees.GetAll() ONCE per match into 2048u chunks instead of
-- scanning all ~3,500 map trees every 1.2s (which caused 25-30ms think spikes even out of combat!).
function plates.get_tree_cache()
	local f = GlobalVars.GetFrameCount()
	local tc = run.tree_cache
	if tc and tc.last_f == f then return tc end
	local t = now()
	local hero = Heroes.GetLocal()
	local hpos = hero and Entity.GetAbsOrigin(hero) or nil
	if tc and t < tc.until_t then
		if not hpos or not tc.hx then tc.last_f = f; return tc end
		local dx, dy = hpos.x - tc.hx, hpos.y - tc.hy
		if dx * dx + dy * dy <= 750 * 750 then tc.last_f = f; return tc end
	end
	if not run._map_tree_chunks and Trees and Trees.GetAll then
		local chunks = {}
		for _, tr in ipairs(Trees.GetAll()) do
			if tr and Entity.IsEntity(tr) then
				local o = Entity.GetAbsOrigin(tr)
				if o then
					local ck = grid_key(math.floor(o.x / 2048), math.floor(o.y / 2048))
					local list = chunks[ck]
					if not list then list = {}; chunks[ck] = list end
					list[#list + 1] = tr
					list[#list + 1] = o.x
					list[#list + 1] = o.y
				end
			end
		end
		if next(chunks) ~= nil then run._map_tree_chunks = chunks end
	end
	local cells, buckets = {}, {}
	local function stamp_xy(ox, oy)
		local bx, by = math.floor(ox / 256), math.floor(oy / 256)
		local bk = grid_key(bx, by)
		local list = buckets[bk]
		if not list then list = {}; buckets[bk] = list end
		list[#list + 1] = ox
		list[#list + 1] = oy
		local cx0, cy0 = cell_of(ox), cell_of(oy)
		for dx = -1, 1 do
			for dy = -1, 1 do
				local cx, cy = cx0 + dx, cy0 + dy
				local px, py = cx * GRID + 32, cy * GRID + 32
				local ddx, ddy = px - ox, py - oy
				-- Standard Dota 2 tree occupies 128x128 around its center (4 cells at d=45.25u; neighbor lane at d=101u)
				if ddx * ddx + ddy * ddy <= 72 * 72 then
					cells[grid_key(cx, cy)] = true
				end
			end
		end
	end
	local chunks = run._map_tree_chunks
	if chunks and hpos then
		local hx, hy = hpos.x, hpos.y
		local cx0, cy0 = math.floor(hx / 2048), math.floor(hy / 2048)
		local check_act = Tree and Tree.IsActive or nil
		local r2 = 2600 * 2600
		for dx = -1, 1 do
			for dy = -1, 1 do
				local list = chunks[grid_key(cx0 + dx, cy0 + dy)]
				if list then
					for i = 1, #list, 3 do
						local ox, oy = list[i + 1], list[i + 2]
						local ddx, ddy = ox - hx, oy - hy
						if ddx * ddx + ddy * ddy <= r2 then
							local tr = list[i]
							if (not check_act) or (Entity.IsEntity(tr) and check_act(tr)) then
								stamp_xy(ox, oy)
							end
						end
					end
				end
			end
		end
	end
	if TempTrees and TempTrees.GetAll and ((not TempTrees.Count) or TempTrees.Count() > 0) then
		local hx, hy = hpos and hpos.x or 0, hpos and hpos.y or 0
		for _, tr in ipairs(TempTrees.GetAll()) do
			if tr and Entity.IsEntity(tr) then
				local o = Entity.GetAbsOrigin(tr)
				if o and ((not hpos) or ((o.x - hx) ^ 2 + (o.y - hy) ^ 2 <= 2600 * 2600)) then
					stamp_xy(o.x, o.y)
				end
			end
		end
	end
	tc = {
		cells = cells, buckets = buckets, empty = (next(buckets) == nil),
		hx = hpos and hpos.x or nil, hy = hpos and hpos.y or nil,
		last_f = f,
		until_t = t + 2.5,
	}
	run.tree_cache = tc
	return tc
end

function plates.tree_blocked_pt(x, y, rad)
	local tc = plates.get_tree_cache()
	if not tc or tc.empty then return false end
	local buckets = tc.buckets
	local r = rad or 68
	local r2 = r * r
	local bx, by = math.floor(x / 256), math.floor(y / 256)
	for dx = -1, 1 do
		for dy = -1, 1 do
			local list = buckets[grid_key(bx + dx, by + dy)]
			if list then
				for i = 1, #list, 2 do
					local ddx, ddy = list[i] - x, list[i + 1] - y
					if ddx * ddx + ddy * ddy < r2 then return true end
				end
			end
		end
	end
	return false
end

-- Short-TTL (0.4s) 64u-cell cache over GridNav.IsTraversable: eliminates hundreds of repeated
-- C++ GridNav + Vector() calls per 0.1s combat tick across walkable / blocked / clear_line / is_reachable.
function plates.grid_ok(x, y, z)
	local gc = run.gnav_fast
	local f = GlobalVars.GetFrameCount()
	if not gc or gc.n > 10000 then
		gc = {map = {}, n = 0, last_f = f, until_t = now() + 3.0}
		run.gnav_fast = gc
	elseif gc.last_f ~= f then
		local t = now()
		if t >= gc.until_t then
			gc = {map = {}, n = 0, last_f = f, until_t = t + 3.0}
			run.gnav_fast = gc
		else
			gc.last_f = f
		end
	end
	local cx, cy = cell_of(x), cell_of(y)
	local k = grid_key(cx, cy)
	local v = gc.map[k]
	if v == nil then
		v = GridNav.IsTraversable(Vector(cx * GRID + 32, cy * GRID + 32, z))
		gc.map[k] = v
		gc.n = gc.n + 1
	end
	return v
end

function plates.traversable_xyz(x, y, z, tree_rad)
	if not plates.grid_ok(x, y, z) then return false end
	return not plates.tree_blocked_pt(x, y, tree_rad or 68)
end

function plates.traversable(v, tree_rad)
	if not v then return false end
	return plates.traversable_xyz(v.x, v.y, v.z, tree_rad)
end

-- Flat-array binary heap on f-cost (zero per-node table allocations -> eliminates GC FPS spikes)
local function heap_push(hn, hf, node, f)
	local n = #hn + 1
	hn[n], hf[n] = node, f
	while n > 1 do
		local up = n // 2
		if hf[up] <= f then break end
		hn[n], hf[n] = hn[up], hf[up]
		n = up
	end
	hn[n], hf[n] = node, f
end
local function heap_pop(hn, hf)
	local size = #hn
	if size == 0 then return nil end
	local top = hn[1]
	local ln, lf = hn[size], hf[size]
	hn[size], hf[size] = nil, nil
	size = size - 1
	if size > 0 then
		local n = 1
		while true do
			local l = n * 2
			if l > size then break end
			local r = l + 1
			local m = (r <= size and hf[r] < hf[l]) and r or l
			if lf <= hf[m] then break end
			hn[n], hf[n] = hn[m], hf[m]
			n = m
		end
		hn[n], hf[n] = ln, lf
	end
	return top
end

local STEPS = {{1, 0, 1}, {-1, 0, 1}, {0, 1, 1}, {0, -1, 1}, {1, 1, 1.414}, {1, -1, 1.414}, {-1, 1, 1.414}, {-1, -1, 1.414}}

-- Snap a slightly unwalkable cell (e.g. airlock arch / exit marker embedded inside a curtain wall,
-- or hero pressed against a cliff/tree) to the nearest traversable cell within `max_r` rings.
local function snap_walkable(cx, cy, ref_x, ref_y, max_r, is_free)
	if is_free(cx, cy) then return cx, cy end
	local bx, by, best_sc = nil, nil, math.huge
	for r = 1, max_r do
		for dx = -r, r do
			for dy = -r, r do
				if math.abs(dx) == r or math.abs(dy) == r then
					local nx, ny = cx + dx, cy + dy
					if is_free(nx, ny) then
						local sc = (dx * dx + dy * dy) * 100 + math.abs(nx - ref_x) + math.abs(ny - ref_y)
						if sc < best_sc then bx, by, best_sc = nx, ny, sc end
					end
				end
			end
		end
		if bx then return bx, by end
	end
	return cx, cy
end

-- Corner points of a walkable way from `from` to `goal`, total length, and `exhausted` flag
-- (`true` when `from`'s entire connected component was searched without reaching `goal`).
-- Uses a per-stage GridNav traversability cache (`run.nav_cache`) + flat binary heap to avoid FPS drops.
local function find_path(from, goal, ignore_learned, loose_diag, max_budget, max_pad, max_sec)
	local z = from.z
	local t = now()
	local sx, sy, gx, gy = cell_of(from.x), cell_of(from.y), cell_of(goal.x), cell_of(goal.y)
	local pad = max_pad or 38
	local minx, maxx = math.min(sx, gx) - pad, math.max(sx, gx) + pad
	local miny, maxy = math.min(sy, gy) - pad, math.max(sy, gy) + pad
	local walls = (not ignore_learned) and run.wall_cells or nil
	local tree_cells = plates.get_tree_cache().cells
	local nav = run.nav_cache
	local nav_n = run.nav_cache_n or 0
	if not nav or nav_n > 14000 then
		nav, nav_n = {}, 0
		run.nav_cache = nav
	end
	local function raw_free(cx, cy)
		local k = grid_key(cx, cy)
		if tree_cells and tree_cells[k] then return false end
		local v = nav[k]
		if v == nil then
			v = GridNav.IsTraversable(Vector(cx * GRID + 32, cy * GRID + 32, z))
			nav[k] = v
			nav_n = nav_n + 1
		end
		return v
	end
	local function free(cx, cy)
		if cx < minx or cx > maxx or cy < miny or cy > maxy then return false end
		local k = grid_key(cx, cy)
		if walls and wall_cell_blocked(walls, k, t) then return false end
		return raw_free(cx, cy)
	end
	-- Snap goal (up to 4 cells = 256u) & start (up to 2 cells = 128u) out of arches/cliffs/curtain walls
	sx, sy = snap_walkable(sx, sy, gx, gy, 2, free)
	local ogx, ogy = gx, gy
	gx, gy = snap_walkable(gx, gy, sx, sy, 4, free)
	local snapped_goal = (gx ~= ogx or gy ~= ogy)
	local start, target = grid_key(sx, sy), grid_key(gx, gy)
	if start == target then
		run.nav_cache_n = nav_n
		return {snapped_goal and Vector(gx * GRID + 32, gy * GRID + 32, z) or goal}, (goal - from):Length2D(), false
	end
	local function wall_pen(cx, cy)
		local blk = 0
		if not raw_free(cx + 1, cy) then blk = blk + 1 end
		if not raw_free(cx - 1, cy) then blk = blk + 1 end
		if not raw_free(cx, cy + 1) then blk = blk + 1 end
		if not raw_free(cx, cy - 1) then blk = blk + 1 end
		if blk == 0 then return 0 end
		if blk == 1 then return 0.45 end
		return 0.95
	end
	local g, came, closed = {[start] = 0}, {}, {}
	local cx_of, cy_of = {[start] = sx}, {[start] = sy}
	local hn, hf = {}, {}
	heap_push(hn, hf, start, 0)
	local found, timed_out, budget = false, false, max_budget or 1600
	local deadline = os.clock() + (max_sec or 0.0045)
	while budget > 0 do
		if (budget % 64) == 0 and os.clock() >= deadline then
			timed_out = true
			break
		end
		local k = heap_pop(hn, hf)
		if not k then break end
		if k == target then found = true break end
		if not closed[k] then
			closed[k] = true
			budget = budget - 1
			local x, y = cx_of[k], cy_of[k]
			local gk = g[k]
			for i = 1, 8 do
				local s = STEPS[i]
				local nx, ny = x + s[1], y + s[2]
				local nk = grid_key(nx, ny)
				if not closed[nk] then
					local diag_ok = s[3] == 1
						or (loose_diag and (free(x + s[1], y) or free(x, y + s[2])))
						or (free(x + s[1], y) and free(x, y + s[2]))
					if diag_ok and (nk == target or free(nx, ny)) then
						local wpen = (nk == target) and 0 or wall_pen(nx, ny)
						local cost = gk + s[3] + wpen
						local prev = g[nk]
						if not prev or cost < prev then
							g[nk], came[nk], cx_of[nk], cy_of[nk] = cost, k, nx, ny
							local hx, hy = math.abs(nx - gx), math.abs(ny - gy)
							heap_push(hn, hf, nk, cost + math.max(hx, hy) + 0.414 * math.min(hx, hy))
						end
					end
				end
			end
		end
	end
	run.nav_cache_n = nav_n
	if not found then return nil, nil, (not timed_out) and (budget > 0) end
	-- Reconstruct in O(N) by pushing then reversing (avoids O(N^2) table.insert at index 1)
	local rev = {}
	local k = target
	while k do
		rev[#rev + 1] = k
		k = came[k]
	end
	local ncells = #rev
	local cells = {}
	for i = 1, ncells do cells[i] = rev[ncells - i + 1] end
	local points = {}
	for i = 2, ncells do
		local a, b, c = cells[i - 1], cells[i], cells[i + 1]
		local turn = not c or (cx_of[b] - cx_of[a] ~= cx_of[c] - cx_of[b]) or (cy_of[b] - cy_of[a] ~= cy_of[c] - cy_of[b])
		if turn then points[#points + 1] = Vector(cx_of[b] * GRID + 32, cy_of[b] * GRID + 32, z) end
	end
	local final_pt = (snapped_goal and not raw_free(ogx, ogy)) and Vector(gx * GRID + 32, gy * GRID + 32, z) or goal
	if #points == 0 then return {final_pt}, (final_pt - from):Length2D(), false end
	points[#points] = final_pt
	return points, (g[target] or 0) * GRID, false
end
--#endregion

-- a straight walk from a to b stays on open ground (GridNav and active walls learned this stage)
---@param a Vector
---@param b Vector
local function clear_line(a, b)
	local dx, dy, dz = b.x - a.x, b.y - a.y, (b.z or a.z) - a.z
	local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dy * dy) / 24))
	local cells = run.wall_cells
	local t = cells and now() or 0
	for i = 1, steps do
		local k = i / steps
		local x, y, z = a.x + dx * k, a.y + dy * k, a.z + dz * k
		if not plates.traversable_xyz(x, y, z, 64) then return false end
		if cells and wall_cell_blocked(cells, grid_key(cell_of(x), cell_of(y)), t) then return false end
	end
	return true
end

-- Hull-width clear-line check (center ray + perpendicular ±half_w rails) so corner-cutting
-- never scrapes wooden fences, statues, trees, or cliff lips.
function plates.clear_line_wide(a, b, half_w)
	local dx, dy, dz = b.x - a.x, b.y - a.y, (b.z or a.z) - a.z
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist < 1 then return true end
	local hw = half_w or 26
	local px, py = (-dy / dist) * hw, (dx / dist) * hw
	local steps = math.max(1, math.ceil(dist / 28))
	local cells = run.wall_cells
	local t = cells and now() or 0
	for i = 1, steps do
		local k = i / steps
		local x, y, z = a.x + dx * k, a.y + dy * k, a.z + dz * k
		if not plates.traversable_xyz(x, y, z, 66) then return false end
		if cells and wall_cell_blocked(cells, grid_key(cell_of(x), cell_of(y)), t) then return false end
		if i < steps then
			if not plates.traversable_xyz(x + px, y + py, z, 52) then return false end
			if not plates.traversable_xyz(x - px, y - py, z, 52) then return false end
		end
	end
	return true
end

-- Nudge a walkable waypoint slightly away from immediately adjacent walls/fences/trees (keeps clicks in corridor center)
function plates.nudge_center(pt)
	if not pt then return pt end
	local z = pt.z or 0
	local ox, oy, blocked = 0, 0, 0
	for _, d in ipairs({{42, 0}, {-42, 0}, {0, 42}, {0, -42}}) do
		if plates.traversable_xyz(pt.x + d[1], pt.y + d[2], z, 66) then
			ox, oy = ox + d[1], oy + d[2]
		else
			blocked = blocked + 1
		end
	end
	if blocked == 0 or (ox == 0 and oy == 0) then return pt end
	local len = math.sqrt(ox * ox + oy * oy)
	local nx, ny = pt.x + (ox / len) * 26, pt.y + (oy / len) * 26
	return plates.traversable_xyz(nx, ny, z, 66) and Vector(nx, ny, z) or pt
end

-- Thin a dense native GridNav.BuildPath polyline into spaced, wall/tree-nudged waypoints preserving corners
function plates.simplify_path(pos, raw_path)
	if not raw_path or #raw_path == 0 then return nil, 0 end
	local out = {}
	local prev = pos
	local total = 0
	local n = #raw_path
	for i = 1, n do
		local pt = raw_path[i]
		local d = (pt - prev):Length2D()
		local is_corner = false
		if i < n and d >= 55 then
			local nxt = raw_path[i + 1]
			local dx1, dy1 = pt.x - prev.x, pt.y - prev.y
			local dx2, dy2 = nxt.x - pt.x, nxt.y - pt.y
			local l1 = math.sqrt(dx1 * dx1 + dy1 * dy1)
			local l2 = math.sqrt(dx2 * dx2 + dy2 * dy2)
			if l1 > 1 and l2 > 1 and ((dx1 * dx2 + dy1 * dy2) / (l1 * l2)) < 0.92 then
				is_corner = true
			end
		end
		if i == n or d >= 110 or is_corner then
			local kept = (i == n) and pt or plates.nudge_center(pt)
			out[#out + 1] = kept
			total = total + (kept - prev):Length2D()
			prev = kept
		end
	end
	if #out == 0 then return {raw_path[n]}, (raw_path[n] - pos):Length2D() end
	return out, total
end

function plates.path_hits_walls(raw_path, t)
	if not raw_path then return false end
	local cells = run.wall_cells
	local has_walls = cells and next(cells) ~= nil
	local has_temp_trees = TempTrees and TempTrees.Count and TempTrees.Count() > 0
	if not has_walls and not has_temp_trees then return false end
	local now_t = t or now()
	local n = #raw_path
	for i = 1, n do
		local pt = raw_path[i]
		if pt then
			if has_walls and wall_cell_blocked(cells, grid_key(cell_of(pt.x), cell_of(pt.y)), now_t) then
				return true
			end
			if has_temp_trees and plates.tree_blocked_pt(pt.x, pt.y, 64) then
				return true
			end
		end
	end
	return false
end

local function snap_goal_traversable(pos, goal, max_r)
	if GridNav.IsTraversable(goal) then return goal end
	local dx, dy = pos.x - goal.x, pos.y - goal.y
	local dl = math.sqrt(dx * dx + dy * dy)
	local base_a = dl > 1 and math.atan(dy, dx) or 0
	local best, best_d = nil, math.huge
	for _, r in ipairs({80, 160, 250, 360, max_r or 480}) do
		for k = 0, 7 do
			local ang = base_a + (k == 0 and 0 or ((k % 2 == 1 and 1 or -1) * math.ceil(k / 2) * 0.78539816))
			local cand = Vector(goal.x + math.cos(ang) * r, goal.y + math.sin(ang) * r, goal.z or pos.z)
			if GridNav.IsTraversable(cand) then
				local dc = (cand - goal):Length2D()
				if dc < best_d then
					best, best_d = cand, dc
				end
			end
		end
		if best then return best end
	end
	return goal
end

local function ensure_path(pos, goal, force)
	local t = now()
	local c = run.path
	local d_goal = (goal - pos):Length2D()
	local goal_tol = math.min(180, math.max(55, d_goal * 0.14))
	if not force and c and t < c.until_t and (c.goal - goal):Length2D() < goal_tol and c.walls == (run.wall_version or 0) then
		return c
	end
	local points, plen, exhausted = nil, nil, false
	local far_goal = d_goal > 1600 or run.backstage_since ~= nil
	-- Try native C++ GridNav.BuildPath(ignoreTrees=false) FIRST:
	-- it natively handles multi-island bridges, ramps, static trees and cliffs with zero Lua A* timeout.
	-- If the raw goal sits inside a closed curtain/gate lip, also try the nearest walkable point in front of it.
	local native_path = GridNav.BuildPath(pos, goal, false)
	if not (native_path and #native_path > 0 and ((native_path[#native_path] - goal):Length2D() < 520 or (native_path[#native_path] - goal):Length2D() < d_goal - 200)) then
		local snapped = snap_goal_traversable(pos, goal, 480)
		if snapped ~= goal then
			local np2 = GridNav.BuildPath(pos, snapped, false)
			if np2 and #np2 > 0 then native_path = np2 end
		end
	end
	local native_last = native_path and #native_path > 0 and native_path[#native_path] or nil
	local native_progress = native_last and ((native_last - goal):Length2D() < d_goal - 180 and (native_last - pos):Length2D() > 150) or false
	local native_ok = native_last ~= nil and ((native_last - goal):Length2D() < 540 or native_progress)
	local native_hits_wall = native_ok and plates.path_hits_walls(native_path, t) or false
	if native_ok then
		-- Accept native engine path whenever it reaches near goal OR makes substantial real progress across islands/corridors!
		if (far_goal or native_progress or not native_hits_wall) then
			points, plen = plates.simplify_path(pos, native_path)
			if far_goal and now() - (run.nav_far_log or 0) > 3 then
				log("nav: engine route for far goal")
				run.nav_far_log = now()
			end
		end
	end
	if not points then
		points, plen, exhausted = find_path(pos, goal, run.backstage_since ~= nil, false, 1600, 36, 0.004)
	end
	-- Narrow slanted wooden bridges over chasms may only connect diagonally on the 64u grid
	if not points and not native_ok then
		points, plen = find_path(pos, goal, run.backstage_since ~= nil, true, 1000, 30, 0.0025)
	end
	-- Fallback to native GridNav path whenever valid
	if not points and native_ok then
		points, plen = plates.simplify_path(pos, native_path)
	end
	-- Self-heal: if learned walls sealed off the only corridor, retry on raw GridNav and clear them
	if not points and run.wall_cells and next(run.wall_cells) and t >= (run.wall_reset_at or 0) then
		local raw_pts, raw_len = find_path(pos, goal, true, true, 1000, 30, 0.0025)
		if raw_pts then
			run.wall_cells, run.walls = nil, nil
			run.wall_version = (run.wall_version or 0) + 1
			run.wall_reset_at = t + 6
			points, plen = raw_pts, raw_len
			log("cleared learned walls that blocked the corridor")
		elseif exhausted then
			run.wall_reset_at = t + 4
		end
	end
	-- Cache valid paths longer (2.2s) to stop mid-turn island flip-flops; failed lookups stay cached 2.0s
	local ttl = points and 2.2 or 2.0
	c = {goal = goal, until_t = t + ttl, built_at = t, points = points, idx = 1, len = plen, walls = run.wall_version or 0, native = native_ok}
	run.path = c
	return c
end

path_length = function(pos, goal)
	local c = ensure_path(pos, goal, false)
	local points = c and c.points
	if not points or #points == 0 then return (goal - pos):Length2D() end
	local idx = math.max(1, math.min(#points, c.idx or 1))
	local sum = (points[idx] - pos):Length2D()
	for i = idx + 1, #points do
		sum = sum + (points[i] - points[i - 1]):Length2D()
	end
	return sum
end

-- Cached reachability check on raw GridNav (3rd return = true if start component exhausted).
function plates.path_ok(from, to)
	if not from or not to then return false, math.huge, false end
	local d = (to - from):Length2D()
	if d <= 180 then return true, d, false end
	local t = now()
	local cache = run.path_ok_cache
	if not cache or (cache._n or 0) > 220 then
		cache = {_n = 0}
		run.path_ok_cache = cache
	end
	local key = string.format("%d:%d:%d:%d",
		math.floor(from.x / 128), math.floor(from.y / 128),
		math.floor(to.x / 128), math.floor(to.y / 128))
	local hit = cache[key]
	if hit and t < hit.until_t then
		return hit.ok, hit.len, hit.ex
	end
	-- Try native C++ GridNav.BuildPath FIRST (0.1-0.3ms instead of 15-25ms Lua A*!).
	local ok, len, ex = false, math.huge, false
	local bp = GridNav.BuildPath(from, to, false)
	if bp and #bp > 0 and (bp[#bp] - to):Length2D() <= 220 then
		local sum, prev = 0, from
		for i = 1, #bp do
			sum = sum + (bp[i] - prev):Length2D()
			prev = bp[i]
		end
		ok, len, ex = true, sum, false
	else
		local pts, plen, ex2 = find_path(from, to, true, true, 650, 18, 0.0025)
		ok = pts ~= nil
		len = ok and (plen or d) or math.huge
		ex = ex2 == true
	end
	cache[key] = {ok = ok, len = len, ex = ex, until_t = t + (ok and 3.5 or 2.8)}
	cache._n = (cache._n or 0) + 1
	return ok, len, ex
end

-- Same as path_ok, checking a small ring around `to` only when needed; aborts immediately
-- when `from`'s connected component was already exhausted (fixes massive backstage FPS drops!).
function plates.near_path_ok(from, to, rad)
	local ok, plen, ex = plates.path_ok(from, to)
	if ok or ex then return ok, plen end
	local r = rad or 150
	for k = 0, 3 do
		local ang = k * 1.5707963
		local cand = Vector(to.x + math.cos(ang) * r, to.y + math.sin(ang) * r, to.z or 0)
		if GridNav.IsTraversable(cand) then
			local ok2, plen2, ex2 = plates.path_ok(from, cand)
			if ok2 then return true, plen2 end
			if ex2 then return false, math.huge end
		end
	end
	return false, math.huge
end

-- Fast stall-ban while walking to any backstage target (NPC, shopkeeper, elite chest, door prize).
-- Dynamic closed fences between adjacent backstages are NOT always in static GridNav, so if we fail
-- to close >= 80u over 3.2s while still > 210u away, seal a learned wall toward the fence and ban that target.
function plates.watch_approach(hero, npc, label)
	if not hero or not npc then return false end
	local t = now()
	local idx = Entity.GetIndex(npc)
	local hpos = Entity.GetAbsOrigin(hero)
	local npos = Entity.GetAbsOrigin(npc)
	local d = (npos - hpos):Length2D()
	local aw = run.approach_watch
	if not aw or aw.idx ~= idx then
		run.approach_watch = {idx = idx, best_d = d, best_t = t, started = t}
		return true
	end
	if d < aw.best_d - 75 or d <= 215 then
		aw.best_d = math.min(aw.best_d, d)
		aw.best_t = t
		return true
	end
	if hero_restricted(hero) or run.dialog ~= nil then
		aw.best_t = t
		return true
	end
	if run.in_airlock and d > 215 and t - aw.best_t >= 3.2 then
		local vis_close = d <= 900 and plates.point_visible(npos) ~= false
		-- Only stamp a fence wall when far (>420u): close stalls are ally bodyblock/props, not an adjacent-room fence!
		if d > 420 then
			local ux, uy = (npos.x - hpos.x) / math.max(d, 1), (npos.y - hpos.y) / math.max(d, 1)
			local px, py = -uy, ux
			for _, sd in ipairs({85, 145}) do
				learn_wall_cell(hpos.x + ux * sd, hpos.y + uy * sd, 40)
				learn_wall_cell(hpos.x + ux * sd + px * 58, hpos.y + uy * sd + py * 58, 35)
				learn_wall_cell(hpos.x + ux * sd - px * 58, hpos.y + uy * sd - py * 58, 35)
			end
		end
		local ban_dur = vis_close and 8 or 45
		plates.ban_npc(npc, ban_dur, string.format("fence_stall(%s d=%.0f)", tostring(label or "npc"), d))
		run.approach_watch = nil
		run.talk_watch = nil
		run.talk_direct_until = nil
		run.path, run.progress, run.last_move = nil, nil, nil
		return false
	end
	return true
end

-- Local GridNav BFS inside a freshly entered backstage when no reachable NPC/plates are visible yet
-- (replaces the old decorative-shrine fallback and keeps moving forward down curved corridors).
-- Find the walkable point right up against the closed blue backstage barrier (image-1 vestibule)
-- so while waiting for teammates to enter, the bot stages at the barrier facing the shop/next room
-- instead of standing AFK back near the entry arch / shrine.
function plates.barrier_wait_spot(hero, entry_ref)
	if not hero then return nil end
	local t = now()
	local pos = Entity.GetAbsOrigin(hero)
	local cache = run.barrier_cache
	if cache and t < cache.until_t and cache.pos and (cache.from - pos):Length2D() < 260 then
		return cache.pos
	end
	local z = pos.z
	local entry = entry_ref or run.airlock_entry or run.safe
	-- 1) Look for the forward room target behind the barrier (shopkeeper, event NPC, chest, door prize, or next airlock)
	local fwd_tgt, fwd_d = nil, math.huge
	for _, n in ipairs(fight.world()) do
		if n ~= hero and Entity.IsAlive(n) and not Entity.IsDormant(n) and not plates.is_old_npc(n) and not plates.is_bad_npc(n) then
			local nm = NPC.GetUnitName(n) or ""
			local is_fwd = (nm == SHOPKEEPER)
				or (nm:find(NPC_PREFIX, 1, true) == 1)
				or (nm == "npc_dota_dark_carnival_elite_chest")
				or (nm:find("door_prize", 1, true) ~= nil)
				or (nm:find("airlock", 1, true) ~= nil and not plates.is_old_point(Entity.GetAbsOrigin(n), 360) and not plates.is_entry_airlock(n, Entity.GetAbsOrigin(n)))
			if is_fwd then
				local o = Entity.GetAbsOrigin(n)
				if math.abs(o.z - z) <= 260 then
					local d = (o - pos):Length2D()
					if d > 180 and d <= 4800 and d < fwd_d then
						if not entry or (o - entry):Length2D() > (pos - entry):Length2D() - 80 then
							fwd_tgt, fwd_d = o, d
						end
					end
				end
			end
		end
	end
	-- Fallback forward hint: any active server direction hint away from entry
	if not fwd_tgt and run.hints then
		for _, h in pairs(run.hints) do
			local ho = h.pos
			if ho and (math.abs(ho.x) > 1 or math.abs(ho.y) > 1) and math.abs((ho.z or z) - z) <= 260 then
				local d = (ho - pos):Length2D()
				if d > 220 and d <= 4800 and d < fwd_d then
					if not entry or (ho - entry):Length2D() > (pos - entry):Length2D() then
						fwd_tgt, fwd_d = ho, d
					end
				end
			end
		end
	end

	-- 2) Compact BFS over currently walkable GridNav cells inside the closed vestibule (<= 16 cells ~ 1024u)
	local sx, sy = cell_of(pos.x), cell_of(pos.y)
	local q = {{sx, sy, 0}}
	local vis_map = {[grid_key(sx, sy)] = true}
	local cells = run.wall_cells
	local head = 1
	local dirs = {{1,0},{-1,0},{0,1},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1}}
	local best_pt, best_sc = nil, -math.huge
	-- Helper: slight preference for staying centered off side fences (count traversable cardinal neighbors)
	local function open_neighbors(cx, cy)
		local cnt = 0
		for ni = 1, 4 do
			local nv = Vector((cx + dirs[ni][1] + 0.5) * GRID, (cy + dirs[ni][2] + 0.5) * GRID, z)
			if GridNav.IsTraversable(nv) then cnt = cnt + 1 end
		end
		return cnt
	end
	local shrine_pos = nil
	local sn = nearest_npc(hero, function(nm) return nm == "npc_dota_dark_carnival_shrine" end, 1100)
	if sn then shrine_pos = Entity.GetAbsOrigin(sn) end

	while head <= #q and head <= 320 do
		local cur = q[head]
		head = head + 1
		local cx, cy, dist = cur[1], cur[2], cur[3]
		if dist >= 1 and dist <= 22 then
			local wx, wy = (cx + 0.5) * GRID, (cy + 0.5) * GRID
			local wv = Vector(wx, wy, z)
			local is_back_arena = run.safe and entry and (wv - run.safe):Length2D() + 60 < (entry - run.safe):Length2D()
			if not is_back_arena and not plates.is_old_point(wv, 220) then
				local nbrs = open_neighbors(cx, cy)
				-- Only pick a spot with >= 2 open neighbors (or right at the corridor barrier head) so hero doesn't wedge in a fence corner
				local sc
				if fwd_tgt then
					local df = (wv - fwd_tgt):Length2D()
					sc = -df + nbrs * 14
					-- Prefer being deeper inside than the shrine/entry arch
					if entry then sc = sc + math.min(260, (wv - entry):Length2D() * 0.25) end
				else
					-- No target NPC behind barrier yet: hero-independent scoring (never reward `dist` from hero's
					-- moving position, which caused left<->right ping-pong along horizontal corridors!) + deterministic tie-break.
					local de = entry and (wv - entry):Length2D() or 0
					sc = de * 1.15 + nbrs * 18 + wx * 0.0001 + wy * 0.00001
					if shrine_pos then sc = sc + math.min(320, (wv - shrine_pos):Length2D() * 0.42) end
					if nbrs == 3 then sc = sc + 55 end
				end
				if sc > best_sc then
					best_sc, best_pt = sc, wv
				end
			end
		end
		if dist < 22 then
			for _, dv in ipairs(dirs) do
				local nx, ny = cx + dv[1], cy + dv[2]
				local nk = grid_key(nx, ny)
				if not vis_map[nk] and not wall_cell_blocked(cells, nk, t) then
					local nv = Vector((nx + 0.5) * GRID, (ny + 0.5) * GRID, z)
					if GridNav.IsTraversable(nv) and (fwd_tgt or plates.point_visible(nv) ~= false or dist <= 7) then
						vis_map[nk] = true
						q[#q + 1] = {nx, ny, dist + 1}
					end
				end
			end
		end
	end
	-- 45u (was 110): after a boss the blue barrier can sit just ahead of the
	-- arch. 110u made barrier_wait_spot return nil and the bot idled under the exit.
	if best_pt and (not entry or (best_pt - entry):Length2D() >= 45) then
		run.barrier_cache = {pos = best_pt, from = pos, until_t = t + 0.30}
		return best_pt
	end
	run.barrier_cache = {pos = nil, from = pos, until_t = t + 0.30}
	return nil
end

-- Advance up to the closed blue backstage barrier and hold calmly once there,
-- while reacting within ~0.3s the instant the barrier drops / room opens!
-- Fast cached tracker for R'shan (npc_dota_cosmic_roshan), who is invulnerable (invisible to fight.enemies)
-- and insta-kills any hero within 400u! Returns (npc, pos, dist) or (nil, nil, math.huge).
function plates.find_roshan(hero)
	if not hero then return nil, nil, math.huge end
	local t = now()
	local pos = Entity.GetAbsOrigin(hero)
	local rc = run.roshan_cache
	if rc and t < rc.until_t then
		local rn = rc.npc
		if rn and Entities.Contains(rn) and Entity.IsAlive(rn) and not Entity.IsDormant(rn) then
			local rp = Entity.GetAbsOrigin(rn)
			if rp then return rn, rp, (rp - pos):Length2D() end
		end
		return nil, nil, math.huge
	end
	local found = nil
	for _, n in ipairs(fight.world()) do
		if n ~= hero and Entity.IsAlive(n) and not Entity.IsDormant(n) and not NPC.IsHero(n) then
			local nm = (NPC.GetUnitName(n) or ""):lower()
			if nm == "npc_dota_cosmic_roshan" or (nm:find("roshan", 1, true) and not Entity.IsSameTeam(hero, n)) then
				found = n
				break
			end
		end
	end
	run.roshan_cache = {npc = found, until_t = t + 0.25}
	if found then
		local rp = Entity.GetAbsOrigin(found)
		if rp then return found, rp, (rp - pos):Length2D() end
	end
	return nil, nil, math.huge
end

-- R'shan (npc_dota_cosmic_roshan) can be dormant/invulnerable while he is already approaching,
-- and find_roshan skips dormant units. This exact-name scan (short cache) never misses him.
function plates.find_roshan_any(hero)
	if not hero then return nil, nil, math.huge end
	local t = now()
	local pos = Entity.GetAbsOrigin(hero)
	local rc = run.roshan_any_cache
	if rc and t < rc.until_t then
		local rn = rc.npc
		if rn and Entities.Contains(rn) and Entity.IsAlive(rn) then
			local rp = Entity.GetAbsOrigin(rn)
			if rp then return rn, rp, (rp - pos):Length2D() end
		end
		return nil, nil, math.huge
	end
	local found = nil
	for _, n in ipairs(NPCs.GetAll()) do
		if (NPC.GetUnitName(n) or "") == "npc_dota_cosmic_roshan" and Entity.IsAlive(n) then
			found = n
			break
		end
	end
	run.roshan_any_cache = {npc = found, until_t = t + 0.25}
	if found then
		local rp = Entity.GetAbsOrigin(found)
		if rp then return found, rp, (rp - pos):Length2D() end
	end
	return nil, nil, math.huge
end

-- Compute a safe sprint point that curves around R'shan's 400u insta-kill grab ring (560u buffer)
-- while keeping progress toward `goal` (the backstage exit). Returns nil if direct path to `goal` is already clear.
function plates.roshan_escape_pt(pos, goal, rpos)
	if not (pos and rpos) then return nil end
	local rdist = (rpos - pos):Length2D()
	if rdist >= 760 then return nil end
	-- Check whether moving straight toward `goal` enters R'shan's 490u danger disk
	local need_steer = rdist < 560
	if not need_steer and goal then
		local gdx, gdy = goal.x - pos.x, goal.y - pos.y
		local glen = math.sqrt(gdx * gdx + gdy * gdy)
		if glen > 1 then
			local ux, uy = gdx / glen, gdy / glen
			local rx, ry = rpos.x - pos.x, rpos.y - pos.y
			local proj = rx * ux + ry * uy
			if proj > 0 and proj < math.min(glen, 780) then
				local perp = math.abs(rx * (-uy) + ry * ux)
				if perp < 490 then need_steer = true end
			end
		end
	end
	if not need_steer then return nil end
	local z = pos.z
	local base_a = goal and math.atan(goal.y - pos.y, goal.x - pos.x) or math.atan(pos.y - rpos.y, pos.x - rpos.x)
	local best_pt, best_sc = nil, -math.huge
	for k = 0, 15 do
		local a = base_a + k * (math.pi / 8)
		local ca, sa = math.cos(a), math.sin(a)
		local reach = 0
		local min_r = math.huge
		for dist_r = 96, 480, 64 do
			local tx, ty = pos.x + ca * dist_r, pos.y + sa * dist_r
			if not GridNav.IsTraversable(Vector(tx, ty, z)) then break end
			local rd = math.sqrt((tx - rpos.x) ^ 2 + (ty - rpos.y) ^ 2)
			if rd < min_r then min_r = rd end
			reach = dist_r
		end
		if reach >= 160 then
			local fx, fy = pos.x + ca * reach, pos.y + sa * reach
			local end_r = math.sqrt((fx - rpos.x) ^ 2 + (fy - rpos.y) ^ 2)
			local g_gain = goal and ((goal - pos):Length2D() - math.sqrt((goal.x - fx) ^ 2 + (goal.y - fy) ^ 2)) or 0
			-- Strongly prioritize staying outside R'shan's 480u lethal grab zone, then progress toward exit!
			local sc = math.min(end_r, 850) * 2.4 + math.min(min_r, 620) * 1.6 + g_gain * 1.15 + reach * 0.35
			if min_r < 440 then sc = sc - 1800 end
			if sc > best_sc then
				best_sc = sc
				best_pt = Vector(fx, fy, z)
			end
		end
	end
	return best_pt and plates.nudge_center(best_pt) or nil
end

function plates.step_to_barrier(hero, entry_ref)
	if not hero then return false end
	local t = now()
	local pos = Entity.GetAbsOrigin(hero)
	-- A plate/button walk is in progress: never yank the hero back to the barrier line mid-walk —
	-- this was the plate_go <-> barrier ping-pong (hero sprinting 900u apart targets every ~1s).
	-- The plate objective or the walk itself ends first; the barrier resumes afterwards.
	if run.task == "plate" or run.task == "plate_go" then return false end
	-- Fast wake-up: if any visible teammate already pushed clearly further past us away from entry, barrier is OPEN!
	local peers = plates.ally_info(hero)
	local my_de = entry_ref and (pos - entry_ref):Length2D() or 0
	for _, pe in ipairs(peers) do
		if pe.pos and entry_ref and (pe.pos - entry_ref):Length2D() > my_de + 220 and (pe.pos - pos):Length2D() > 180 then
			run.barrier_locked, run.barrier_cache, run.wall_cells = nil, nil, nil
			return false
		end
	end
	local bspot = plates.barrier_wait_spot(hero, entry_ref)
	if not bspot then
		run.barrier_locked = nil
		return false
	end
	local bl = run.barrier_locked
	-- Unlock ONLY when the barrier frontier actually advanced FURTHER away from entry_ref by >160u
	-- (ignores 1-cell diagonal BFS jitter like -8864,-12640 <-> -8992,-12768 that caused back-and-forth pacing!)
	if bl and bl.spot then
		local new_de = entry_ref and (bspot - entry_ref):Length2D() or (bspot - pos):Length2D()
		local old_de = entry_ref and (bl.spot - entry_ref):Length2D() or 0
		if (entry_ref and new_de > old_de + 160) or ((not entry_ref) and (bspot - bl.spot):Length2D() > 210) then
			run.barrier_locked, run.wall_cells = nil, nil
			bl = nil
		end
	end
	if bl and t < bl.until_t and (bl.pos - pos):Length2D() < 130 then
		set_task("barrier")
		return true
	end
	local bd = (bspot - pos):Length2D()
	-- 45u (was 112): 112 treated the arch as "already at the barrier" and the
	-- bot stopped right under the exit instead of walking the last few steps.
	if bd <= 45 then
		run.explore_pt = nil
		run.barrier_locked = {pos = Vector(pos.x, pos.y, pos.z), spot = bspot, until_t = t + 2.0}
		if NPC.IsRunning(hero) and t >= (run.curtain_hold_t or 0) then
			run.curtain_hold_t = t + 0.60
			run.last_move, run.path = nil, nil
			order(ORDER.DOTA_UNIT_ORDER_HOLD_POSITION)
		end
		set_task("barrier")
		return true
	end
	-- Keep current barrier target unless the frontier genuinely advanced much deeper (>220u further from entry)
	-- (prevents left<->right oscillation between symmetric ends of a closed vestibule hallway).
	if run.barrier_tgt and entry_ref and GridNav.IsTraversable(run.barrier_tgt)
		and (run.barrier_tgt - pos):Length2D() <= 1250 then
		local td = (run.barrier_tgt - entry_ref):Length2D()
		local nd = (bspot - entry_ref):Length2D()
		if nd <= td + 220 then
			bspot = run.barrier_tgt
			bd = (bspot - pos):Length2D()
		end
	end
	run.barrier_tgt = bspot
	if bd <= 1250 then
		local moved_from_entry = (not entry_ref) or (my_de >= 140)
		if stalled(pos, bspot, 1.5) then
			if moved_from_entry then
				-- Hero physically hit the blue energy barrier: hold cleanly instead of pacing!
				run.barrier_locked = {pos = Vector(pos.x, pos.y, pos.z), spot = bspot, until_t = t + 2.0}
				run.explore_pt = nil
				if NPC.IsRunning(hero) and t >= (run.curtain_hold_t or 0) then
					run.curtain_hold_t = t + 0.60
					run.last_move, run.path = nil, nil
					order(ORDER.DOTA_UNIT_ORDER_HOLD_POSITION)
				end
				set_task("barrier")
				return true
			end
			return false
		end
		set_task("barrier")
		if bd <= 165 then move_to(bspot, false) else walk_to(bspot, false) end
		return true
	end
	return false
end

function plates.explore_corridor(hero)
	-- Also usable from the EXIT arch (in_vestibule) so we never AFK-idle at the open doorway
	if not hero or (not run.in_airlock and not run.in_vestibule) then return false end
	local t = now()
	local pos = Entity.GetAbsOrigin(hero)
	-- Stand STILL once on/settled at a ready plate or airlock is active; otherwise stage right up at the blue barrier!
	local peers, ready = plates.ally_info(hero)
	-- A new round's enemies on the arena mean the pads are done: never keep waiting on them.
	local arena_combat = ui.fight:Get() and #fight.enemies(hero, pos, 2400) > 0
	-- Idle-on-plate only inside an AIRLOCK (ready/plate logic); at an EXIT arch we march in instead
	if run.in_airlock and not arena_combat and (ready[1] or run.plate_settled or (run.airlock and Entities.Contains(run.airlock))) then
		run.explore_pt = nil
		set_task("wait", "backstage")
		return true
	end
	-- While waiting behind the closed blue backstage barrier for teammates, walk right up to the barrier line
	if plates.step_to_barrier(hero, run.airlock_entry) then return true end
	if (run.explore_steps or 0) >= 2 then
		local any_near_ally = false
		for _, pe in ipairs(peers) do
			if (pe.pos - pos):Length2D() <= 1600 then any_near_ally = true break end
		end
		if any_near_ally or (run.airlock_at and t - run.airlock_at >= 14) then
			run.explore_pt = nil
			set_task("wait", "backstage")
			return true
		end
	end
	local entry = run.airlock_entry
	local ep = run.explore_pt
	if ep and t < ep.until_t and (ep.pos - pos):Length2D() > 140 then
		if ep.last_d and (ep.pos - pos):Length2D() > ep.last_d - 40 and t - ep.last_t > 2.4 then
			-- Stuck walking toward exploration point: stamp wall and pick a fresh direction
			local dd = (ep.pos - pos):Length2D()
			local ux, uy = (ep.pos.x - pos.x) / math.max(dd, 1), (ep.pos.y - pos.y) / math.max(dd, 1)
			learn_wall_cell(pos.x + ux * 85, pos.y + uy * 85, 35)
			run.explore_pt = nil
		else
			local cur_d = (ep.pos - pos):Length2D()
			if not ep.last_d or cur_d < ep.last_d - 40 then ep.last_d, ep.last_t = cur_d, t end
			set_task("explore")
			walk_to(ep.pos, false)
			return true
		end
	end
	-- Only explore when we still haven't walked far from entrance OR haven't explored recently
	if run.explore_next and t < run.explore_next then
		set_task("wait", "backstage")
		return true
	end
	run.explore_next = t + 4.0
	run.explore_steps = (run.explore_steps or 0) + 1
	local sx, sy = cell_of(pos.x), cell_of(pos.y)
	local q = {{sx, sy, 0}}
	local vis_map = {[grid_key(sx, sy)] = true}
	local best_pt, best_sc = nil, -math.huge
	local cells = run.wall_cells
	local z = pos.z
	local head = 1
	local dirs = {{1,0},{-1,0},{0,1},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1}}
	while head <= #q and head <= 220 do
		local cur = q[head]
		head = head + 1
		local cx, cy, dist = cur[1], cur[2], cur[3]
		if dist >= 5 and dist <= 18 then
			local wx, wy = (cx + 0.5) * GRID, (cy + 0.5) * GRID
			local wv = Vector(wx, wy, z)
			local skip = plates.is_old_point(wv, 320)
			if not skip and run.bad_airlock_npcs then
				for _, r in pairs(run.bad_airlock_npcs) do
					if t < r.until_t and r.pos and (wx - r.pos.x) ^ 2 + (wy - r.pos.y) ^ 2 < 420 * 420 then
						skip = true; break
					end
				end
			end
				if not skip then
				local sc = dist * 42
				if entry then sc = sc + (wv - entry):Length2D() * 0.9 end
				-- Prefer the room INTERIOR over backtracking into the arena we just left
				if run.safe then sc = sc + math.min(420, (wv - run.safe):Length2D() * 0.10) end
				local pv = plates.point_visible(wv)
				if pv == true then sc = sc + 350 elseif pv == false then sc = sc - 180 end
				if sc > best_sc then best_sc, best_pt = sc, wv end
			end
		end
		if dist < 18 then
			for _, dv in ipairs(dirs) do
				local nx, ny = cx + dv[1], cy + dv[2]
				local nk = grid_key(nx, ny)
				if not vis_map[nk] and not wall_cell_blocked(cells, nk, t) then
					local nv = Vector((nx + 0.5) * GRID, (ny + 0.5) * GRID, z)
					if GridNav.IsTraversable(nv) then
						vis_map[nk] = true
						q[#q + 1] = {nx, ny, dist + 1}
					end
				end
			end
		end
	end
	if best_pt and (best_pt - pos):Length2D() > 260 then
		-- Stop oscillating back and forth once we're already far inside and everything is visited
		if entry and (best_pt - entry):Length2D() < (pos - entry):Length2D() + 140 and (pos - entry):Length2D() > 850 then
			return false
		end
		run.explore_pt = {pos = best_pt, until_t = t + 5.5, last_d = (best_pt - pos):Length2D(), last_t = t}
		set_task("explore")
		walk_to(best_pt, false)
		log("airlock: exploring open corridor", string.format("%.0f,%.0f", best_pt.x, best_pt.y))
		return true
	end
	return false
end

-- The next corner on the walking path to `goal`. Tracks sequential index `c.idx` and checks
-- `clear_line` so winding corridors never jump across a thin partition to another lane.
---@param pos Vector
---@param goal Vector
---@return Vector
-- No route at all (closed backstage barrier/curtain, a void gap): never order the raw goal straight
-- through it. Creep along the line as far as the ground allows and hold there — like a player walking
-- up to a shut door — instead of charging into the gap and dying in the hazard/edge damage.
-- Returns pos itself when already at the blockage, i.e. "hold, don't move".
local function creep_toward(pos, goal, max_dist)
	local dx, dy = goal.x - pos.x, goal.y - pos.y
	local len = math.max(1, math.sqrt(dx * dx + dy * dy))
	local ux, uy = dx / len, dy / len
	local walls = run.wall_cells
	local t = now()
	local best = nil
	local limit = math.min(len, max_dist or 1500)
	for d = 0, limit, 30 do
		local cx, cy = pos.x + ux * d, pos.y + uy * d
		if not plates.traversable_xyz(cx, cy, pos.z, 64) then break end
		if walls and not run.backstage_since and wall_cell_blocked(walls, grid_key(cell_of(cx), cell_of(cy)), t) then break end
		best = Vector(cx, cy, pos.z)
	end
	return best
end

local pick_skirt_detour

local function waypoint(pos, goal)
	local t = now()
	local wd_act = run.walk_detour
	if wd_act and t < wd_act.until_t and (wd_act.goal - goal):Length2D() < 340
		and (wd_act.pt - pos):Length2D() > 85 and plates.clear_line_wide(pos, wd_act.pt, 22) then
		return wd_act.pt
	end
	-- Sticky waypoint: keep committing to the previously chosen intermediate point instead of
	-- re-picking every frame (route flip-flops made the hero spin around gates / alternate orders).
	-- Accept clear_line (not only wide) so narrow island bridges never discard a valid sticky waypoint!
	local stick = run.nav_stick
	if stick and t < stick.until_t and (stick.goal - goal):Length2D() < 120
		and (stick.pos - pos):Length2D() > 60
		and (plates.clear_line_wide(pos, stick.pos, 20) or clear_line(pos, stick.pos) or stick.native) then
		return stick.pos
	end
	if stick and not (stick.native or clear_line(pos, stick.pos)) then run.nav_stick = nil end
	-- Final hop straight at the goal when it's both close and wide-clear (open exit arch / door):
	-- uses hull-width clearance so we never cut straight into a wooden fence corner!
	if (pos - goal):Length2D() <= 900 and plates.clear_line_wide(pos, goal, 26) then
		-- exit rush: the doorway point itself may sit in an unwalkable lip cell ("1 step short");
		-- aim deeper INSIDE the arch so the hero always completes the step into the trigger zone.
		if run.backstage_since then
			local dx, dy = goal.x - pos.x, goal.y - pos.y
			local dl = math.sqrt(dx * dx + dy * dy)
			if dl > 1 then return Vector(goal.x + dx / dl * 150, goal.y + dy / dl * 150, goal.z) end
		end
		return goal
	end
	local c = ensure_path(pos, goal, false)
	local points = c.points
	if not points or #points == 0 then
		local creep = creep_toward(pos, goal, 1500)
		local creep_d = creep and (creep - pos):Length2D() or 0
		if (not run.in_airlock) and (goal - pos):Length2D() > 320
			and ((not creep) or ((creep - goal):Length2D() > 320 and creep_d < 280)) then
			local sk = pick_skirt_detour(pos, goal, run.detour_side or 1)
			if sk and (sk - pos):Length2D() > 70 then
				sk = plates.nudge_center(sk)
				run.nav_stick = {goal = goal, pos = sk, until_t = t + 1.8}
				return sk
			end
		end
		if creep and creep_d > 70 then return plates.nudge_center(creep) end
		return pos
	end
	local idx = math.max(1, math.min(#points, c.idx or 1))
	while idx < #points do
		local dp = (points[idx] - pos):Length2D()
		if dp < 55 or (dp < 115 and plates.clear_line_wide(pos, points[idx + 1], 24)) then
			idx = idx + 1
		else
			break
		end
	end
	-- Advance sequentially only to corners we can walk to with full hero hull clearance
	local look_end = math.min(#points, idx + 8)
	local pick_idx = nil
	for i = idx, look_end do
		if plates.clear_line_wide(pos, points[i], 26) then
			pick_idx = i
		elseif pick_idx then
			break
		end
	end
	if not pick_idx then
		for i = idx, look_end do
			if clear_line(pos, points[i]) then
				pick_idx = i
			elseif pick_idx then
				break
			end
		end
	end
	-- Off the cached lane (knockback / external dodge around a corner): rebuild, but never hammer A*
	-- when the previous lookup already failed (`points` empty).
	if not pick_idx and t - (c.built_at or 0) >= 0.45 then
		c = ensure_path(pos, goal, true)
		points = c.points
		if not points or #points == 0 then
			local creep = creep_toward(pos, goal, 1500)
			local creep_d = creep and (creep - pos):Length2D() or 0
			if (not run.in_airlock) and (goal - pos):Length2D() > 320
				and ((not creep) or ((creep - goal):Length2D() > 320 and creep_d < 280)) then
				local sk = pick_skirt_detour(pos, goal, run.detour_side or 1)
				if sk and (sk - pos):Length2D() > 70 then
					sk = plates.nudge_center(sk)
					run.nav_stick = {goal = goal, pos = sk, until_t = t + 1.8}
					return sk
				end
			end
			if creep and creep_d > 70 then return plates.nudge_center(creep) end
			return pos
		end
		idx = 1
		while idx < #points do
			local dp = (points[idx] - pos):Length2D()
			if dp < 55 or (dp < 115 and plates.clear_line_wide(pos, points[idx + 1], 24)) then
				idx = idx + 1
			else
				break
			end
		end
		for i = idx, math.min(#points, idx + 6) do
			if plates.clear_line_wide(pos, points[i], 24) then pick_idx = i elseif pick_idx then break end
		end
		if not pick_idx then
			for i = idx, math.min(#points, idx + 6) do
				if clear_line(pos, points[i]) then pick_idx = i elseif pick_idx then break end
			end
		end
	end
	local use_idx = pick_idx or idx
	-- On native multi-island paths where clear_line fails across a curved bridge/ramp, pick a point ~420-680u ahead
	-- along the native polyline so Dota's engine walks smoothly across the bridge instead of jittering!
	if c.native and not pick_idx then
		for i = idx, math.min(#points, idx + 8) do
			local dp = (points[i] - pos):Length2D()
			if dp >= 320 and dp <= 760 then
				use_idx = i
				break
			end
		end
	end
	c.idx = use_idx
	local chosen = (use_idx == #points) and points[use_idx] or plates.nudge_center(points[use_idx])
	if (chosen - pos):Length2D() < 48 and use_idx < #points then
		use_idx = use_idx + 1
		c.idx = use_idx
		chosen = (use_idx == #points) and points[use_idx] or plates.nudge_center(points[use_idx])
	end
	run.nav_stick = {goal = goal, pos = chosen, until_t = t + 1.8, native = c.native == true}
	return chosen
end

-- Pick the cleanest open lateral detour point when direct/A* movement stalls at a cliff, chasm, tree, or fence
-- (scores rays at ±35°..±145° by clear walkable reach, open floor area at tip, and progress toward goal).
pick_skirt_detour = function(pos, goal, prefer_side)
	local base_a = math.atan(goal.y - pos.y, goal.x - pos.x)
	local side = prefer_side or 1
	local offsets = {0.65, 1.05, 1.48, 1.92, 2.35}
	local best_pt, best_sc = nil, -math.huge
	local z = pos.z
	local cells = run.wall_cells
	local t = now()
	for _, sgn in ipairs({side, -side}) do
		for _, off in ipairs(offsets) do
			local a = base_a + sgn * off
			local ca, sa = math.cos(a), math.sin(a)
			local reach = 0
			for dist_r = 64, 480, 48 do
				local tx, ty = pos.x + ca * dist_r, pos.y + sa * dist_r
				if not plates.traversable(Vector(tx, ty, z), 66)
					or (cells and wall_cell_blocked(cells, grid_key(cell_of(tx), cell_of(ty)), t)) then
					break
				end
				reach = dist_r
			end
			if reach >= 160 then
				local fx, fy = pos.x + ca * reach, pos.y + sa * reach
				-- Measure open floor around the ray tip (favors wide lanes around statues/trees over cliff ledges)
				local open_tip = 0
				for k = 0, 7 do
					local ka = k * 0.78539816
					if plates.traversable(Vector(fx + math.cos(ka) * 112, fy + math.sin(ka) * 112, z), 66) then
						open_tip = open_tip + 1
					end
				end
				-- Bonus if from the tip we can advance toward goal (turning the corner past the chasm/statue/tree!)
				local fwd = 0
				local gdx, gdy = goal.x - fx, goal.y - fy
				local gd = math.max(1, math.sqrt(gdx * gdx + gdy * gdy))
				local gcx, gcy = gdx / gd, gdy / gd
				for fd = 64, 320, 64 do
					if plates.traversable(Vector(fx + gcx * fd, fy + gcy * fd, z), 66) then
						fwd = fd
					else
						break
					end
				end
				local sc = reach * 1.15 + open_tip * 68 + fwd * 1.35 + (sgn == side and 45 or 0) - off * 55
				if sc > best_sc then
					best_sc = sc
					best_pt = Vector(fx, fy, z)
				end
			end
		end
	end
	return best_pt
end

-- Follows the path; on stall without mobs/dodge, stamps a 3-cell wall arc and re-routes via A*,
-- GridNav.BuildPath, or a tangential skirt around chasms/cliffs/props (instead of blindly clicking into the cliff!).
walk_to = function(goal, attack_move)
	local hero = Heroes.GetLocal()
	local pos = Entity.GetAbsOrigin(hero)
	local t = now()
	local hp_here = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))

	-- Active tangential detour around a cliff/chasm/statue: abort early if reached or stalled
	local dt = run.walk_detour
	if dt then
		if t >= dt.until_t or (dt.goal - goal):Length2D() > 340 or (dt.pt - pos):Length2D() < 115 then
			run.walk_detour = nil
			run.path = nil
		else
			if t - dt.chk_t > 1.25 then
				local dm = math.sqrt((pos.x - dt.chk_x) ^ 2 + (pos.y - dt.chk_y) ^ 2)
				if dm < 38 and not NPC.IsStunned(hero) then
					run.walk_detour = nil
					run.detour_side = -(dt.side or 1)
					run.path = nil
				else
					dt.chk_x, dt.chk_y, dt.chk_t = pos.x, pos.y, t
				end
			end
			if run.walk_detour then
				move_to(dt.pt, attack_move)
				return
			end
		end
	end

	-- Active native-engine direct walk (for narrow slanted wooden bridges): monitor progress so we never camp in a cliff!
	local wd = run.walk_direct
	if wd and t < wd.until_t and (wd.goal - goal):Length2D() < 260 then
		local interval = wd.long and 2.4 or 1.45
		if t - (wd.chk_t or t) > interval then
			-- Long routes (height/zigzag) may legitimately take a couple of seconds
			-- before they show movement; compare in 3D so a ramp still counts.
			local dm
			if wd.long then
				dm = (pos - Vector(wd.chk_x or pos.x, wd.chk_y or pos.y, wd.chk_z or pos.z)):Length()
			else
				dm = math.sqrt((pos.x - (wd.chk_x or pos.x)) ^ 2 + (pos.y - (wd.chk_y or pos.y)) ^ 2)
			end
			if dm < (wd.long and 30 or 38) and not NPC.IsStunned(hero) then
				run.walk_direct = nil
				local dside = -(run.detour_side or 1)
				run.detour_side = dside
				local sk = pick_skirt_detour(pos, goal, dside)
				if sk then
					run.walk_detour = {goal = goal, pt = sk, side = dside, until_t = t + 3.2, chk_x = pos.x, chk_y = pos.y, chk_t = t}
					move_to(sk, attack_move)
					return
				end
			else
				wd.chk_x, wd.chk_y, wd.chk_z, wd.chk_t = pos.x, pos.y, pos.z, t
			end
		end
		if run.walk_direct then
			move_to(goal, attack_move)
			return
		end
	else
		run.walk_direct = nil
	end

	-- Soft engine fallback by 3D progress. This is the case the raw "no movement"
	-- check misses: the hero keeps moving/jittering but never gets closer to the
	-- goal (zigzag rooms, a target on another floor). Never fires during combat,
	-- dodging, stun or a channel.
	local combat_task = (run.task == "fight" or run.task == "kite" or run.task == "retreat"
		or run.task == "evade" or run.task == "cornered" or run.task == "pull" or run.task == "breakout"
		or run.task == "dodge" or run.task == "dodge_ext" or run.task == "dodge_manual")
	if not run.walk_direct and not run.walk_detour and not combat_task
		and t >= (run.walk3d_cd or 0) and t >= (shared.dodge_until or 0)
		and not NPC.IsStunned(hero) and not __hero_channel_like(hero) and hp_here > 0.25
		and walk_3d_stuck(pos, goal, 3.0) then
		run.walk3d, run.walk3d_cd = nil, t + 4.0
		run.walk_direct = {goal = goal, until_t = t + 5.0, chk_x = pos.x, chk_y = pos.y,
			chk_z = pos.z, chk_t = t, long = true}
		run.path, run.walk_detour = nil, nil
		log("walk: 3D progress <5% for 3s, engine route", string.format("d=%.0f", (pos - goal):Length()))
		move_to(goal, attack_move)
		return
	end

	-- Anti-oscillation (island ping-pong) watchdog: if hero bounces inside a 520u area for 3.6s without
	-- closing toward a distant goal (>450u), clear learned walls/detours and hand a clean native GridNav
	-- checkpoint 650u ahead to Dota's engine so we smoothly cross narrow island bridges.
	local d_goal_now = (goal - pos):Length2D()
	if d_goal_now > 450 and not NPC.IsStunned(hero) and t >= (shared.dodge_until or 0) + 0.6 then
		local osc = run.walk_osc
		if not osc or (osc.goal - goal):Length2D() > 260 or d_goal_now < (osc.best_d - 220) then
			run.walk_osc = {goal = goal, x = pos.x, y = pos.y, best_d = d_goal_now, t = t}
		elseif t - osc.t >= 3.6 and math.sqrt((pos.x - osc.x) ^ 2 + (pos.y - osc.y) ^ 2) < 520 then
			run.walk_osc = {goal = goal, x = pos.x, y = pos.y, best_d = d_goal_now, t = t + 1.0}
			run.wall_cells, run.nav_stick, run.walk_detour, run.path = nil, nil, nil, nil
			run.wall_version = (run.wall_version or 0) + 1
			local snapped_g = snap_goal_traversable(pos, goal, 480)
			local bp = GridNav.BuildPath(pos, snapped_g, false)
			local engine_pt = snapped_g
			if bp and #bp >= 2 then
				for _, bpt in ipairs(bp) do
					local bd = (bpt - pos):Length2D()
					if bd >= 480 and bd <= 950 then engine_pt = bpt break end
				end
			end
			run.walk_direct = {goal = engine_pt, until_t = t + 2.5, chk_x = pos.x, chk_y = pos.y, chk_t = t}
			log("walk: anti-oscillation -> native bridge route", string.format("%.0f,%.0f", engine_pt.x, engine_pt.y))
			move_to(engine_pt, attack_move)
			return
		end
	else
		run.walk_osc = nil
	end

	local w = run.walk
	if not w or (w.goal - goal):Length2D() > 160 or t - w.t > 3.2 then
		w = {goal = goal, x = pos.x, y = pos.y, t = t, stalls = 0}
		run.walk = w
	elseif t - w.t > 1.05 then
		local moved = math.sqrt((pos.x - w.x) ^ 2 + (pos.y - w.y) ^ 2)
		local holding = t < (run.hazard_hold or 0) + 1 or t < (shared.dodge_until or 0) + 1
		if moved < 26 and not holding and not NPC.IsStunned(hero) and (goal - pos):Length2D() > 140 then
			w.stalls = (w.stalls or 0) + 1
			run.nav_stick = nil
			local ahead = w.next or goal
			local dx, dy = ahead.x - pos.x, ahead.y - pos.y
			local len = math.max(1, math.sqrt(dx * dx + dy * dy))
			local ux, uy = dx / len, dy / len
			local x, y = pos.x + ux * 78, pos.y + uy * 78
			local mobs_ahead = #fight.enemies(hero, Vector(x, y, pos.z), 230)
			local open_n = 0
			for _, s in ipairs(STEPS) do
				if GridNav.IsTraversable(Vector(pos.x + s[1] * GRID, pos.y + s[2] * GRID, pos.z)) then
					open_n = open_n + 1
				end
			end
			local ally_near = false
			local team = Entity.GetTeamNum(hero)
			for _, u in ipairs(fight.world()) do
				if u ~= hero and Entity.IsAlive(u) and Entity.GetTeamNum(u) == team and NPC.IsHero(u)
					and (Entity.GetAbsOrigin(u) - Vector(x, y, pos.z)):Length2D() < 135 then
					ally_near = true
					break
				end
			end
			if mobs_ahead > 0 then
				-- narrow bridge/corridor blocked by mobs: clear the way instead of nudging into them
				attack_move = true
			elseif run.backstage_since or run.task == "sideshow" then
				-- Open-exit rush or minigame entry: only click raw goal directly when ALREADY close to the arch (<= 460u).
				-- Farther away (> 460u), route via a nudged BuildPath bend or tangential skirt so we NEVER slam into walls!
				local dist_g = (goal - pos):Length2D()
				if dist_g <= 460 then
					-- aim a bit deeper INSIDE the arch so the step always completes (same reason as the <=900 hop)
					local ok_g = goal
					if run.backstage_since then
						local dx, dy = goal.x - pos.x, goal.y - pos.y
						local dl = math.sqrt(dx * dx + dy * dy)
						if dl > 1 then ok_g = Vector(goal.x + dx / dl * 150, goal.y + dy / dl * 150, goal.z) end
					end
					run.walk_direct = {goal = ok_g, until_t = t + 2.2, chk_x = pos.x, chk_y = pos.y, chk_t = t}
					run.path = nil
					log(run.backstage_since and "exit rush: direct engine route through the arch" or "sideshow: direct engine route")
					w.x, w.y, w.t = pos.x, pos.y, t
					move_to(ok_g, attack_move)
					return
				end
				-- Anti-flap: keep the skirt side while it gains ground; flip it only when its 3.5s window expires
				local dside
				local sk = run.skirt
				local dist_now = (goal - pos):Length2D()
				if sk and dist_now < (sk.best or dist_now) - 40 then
					sk.best, sk.until_t = dist_now, t + 3.5
				elseif not sk or t >= sk.until_t then
					local side = -((sk and sk.side) or run.detour_side or 1)
					sk = {side = side, until_t = t + 3.5, best = dist_now}
					run.skirt = sk
				end
				dside = sk.side
				run.detour_side = dside
				local detour_pt = nil
				local bp = GridNav.BuildPath(pos, goal, false)
				if bp and #bp >= 2 then
					for _, bpt in ipairs(bp) do
						local bd = (bpt - pos):Length2D()
						if bd >= 180 and bd <= 620 and clear_line(pos, bpt) then
							detour_pt = plates.nudge_center(bpt)
							break
						end
					end
					if not detour_pt then
						for _, bpt in ipairs(bp) do
							local bd = (bpt - pos):Length2D()
							if bd >= 180 and bd <= 620 then
								detour_pt = plates.nudge_center(bpt)
								break
							end
						end
					end
				end
				if not detour_pt or (detour_pt - pos):Length2D() < 120 then
					detour_pt = pick_skirt_detour(pos, goal, dside)
					if detour_pt then detour_pt = plates.nudge_center(detour_pt) end
				end
				run.path = nil
				w.x, w.y, w.t = pos.x, pos.y, t
				if detour_pt then
					run.walk_detour = {goal = goal, pt = detour_pt, side = dside, until_t = t + 2.4, chk_x = pos.x, chk_y = pos.y, chk_t = t}
					log("exit rush: wall skirt ->", string.format("%.0f,%.0f", detour_pt.x, detour_pt.y))
					move_to(detour_pt, attack_move)
					return
				end
				run.walk_direct = {goal = goal, until_t = t + 1.6, chk_x = pos.x, chk_y = pos.y, chk_t = t}
				move_to(goal, attack_move)
				return
			elseif open_n <= 2 or ally_near then
				-- truly narrow 1-tile bridge or ally bodyblock: brief engine route with stall watch
				run.walk_direct = {goal = goal, until_t = t + 2.4, chk_x = pos.x, chk_y = pos.y, chk_t = t}
				run.path = nil
				log("walk: narrow bridge, brief engine route")
				w.x, w.y, w.t = pos.x, pos.y, t
				move_to(goal, attack_move)
				return
			elseif w.stalls >= 2 and math.abs((goal.z or 0) - (pos.z or 0)) > 90
				and not NPC.IsStunned(hero) and t >= (shared.dodge_until or 0)
				and hp_here > 0.25 then
				-- Goal is on another level (ramp/ledge/lower floor). The custom A*
				-- can't stitch the height, so let the engine pathfinder build it.
				run.walk_direct = {goal = goal, until_t = t + 5.0, chk_x = pos.x, chk_y = pos.y,
					chk_z = pos.z, chk_t = t, long = true}
				run.path, run.walk_detour = nil, nil
				log("walk: height difference, long engine route", string.format("dz=%.0f", (goal.z or 0) - (pos.z or 0)))
				w.x, w.y, w.t = pos.x, pos.y, t
				move_to(goal, attack_move)
				return
			elseif w.stalls == 1 and open_n >= 4 then
				-- Stamp a small arc across the blocked tree/fence/cliff edge (short 8s TTL on timed stages)
				local ba = math.atan(uy, ux)
				local wttl = run.timed_stage and 8 or 40
				learn_wall_cell(pos.x + ux * 68, pos.y + uy * 68, wttl)
				learn_wall_cell(pos.x + ux * 108, pos.y + uy * 108, wttl)
				learn_wall_cell(pos.x + math.cos(ba + 0.65) * 76, pos.y + math.sin(ba + 0.65) * 76, math.min(wttl, 32))
				learn_wall_cell(pos.x + math.cos(ba - 0.65) * 76, pos.y + math.sin(ba - 0.65) * 76, math.min(wttl, 32))
				run.path = nil
				log("walk blocked at", string.format("%.0f,%.0f", x, y), "- marking arc & rerouting")
			else
				-- Open-gate rush: stop side-stepping, order the doorway itself (watchdog inside walk_direct aborts us back to skirts)
				if run.backstage_since and w.stalls >= 2 then
					local dist_g2 = (goal - pos):Length2D()
					local hp_now = hp_frac and hp_frac(hero) or 1
					if dist_g2 <= 2600 and hp_now > 0.30 and not NPC.IsStunned(hero) then
						-- After repeated failures give the engine a longer window (zigzag/height exits).
						local long_exit = w.stalls >= 3
						run.walk_direct = {goal = goal, until_t = t + (long_exit and 5.0 or 2.1),
							chk_x = pos.x, chk_y = pos.y, chk_z = pos.z, chk_t = t, long = long_exit}
						run.path = nil
						log("exit: pushing through the open gate directly", string.format("dist=%.0f", dist_g2))
						w.x, w.y, w.t = pos.x, pos.y, t
						move_to(goal, attack_move)
						return
					end
				end
				-- Repeated stall (e.g. fence/chasm/statue, including Survive stages): try native BuildPath bend, else skirt laterally!
				learn_wall_cell(x, y, run.timed_stage and 8 or 40)
				run.path = nil
				-- Anti-flap: keep the skirt side while it gains ground; flip it only when its 3.5s window expires
				local dside
				local sk = run.skirt
				local dist_now = (goal - pos):Length2D()
				if sk and dist_now < (sk.best or dist_now) - 40 then
					sk.best, sk.until_t = dist_now, t + 3.5
				elseif not sk or t >= sk.until_t then
					local side = -((sk and sk.side) or run.detour_side or 1)
					sk = {side = side, until_t = t + 3.5, best = dist_now}
					run.skirt = sk
				end
				dside = sk.side
				run.detour_side = dside
				local detour_pt = nil
				local bp = GridNav.BuildPath(pos, goal, false)
				if bp and #bp >= 2 then
					local ga = math.atan(goal.y - pos.y, goal.x - pos.x)
					for _, bpt in ipairs(bp) do
						local bd = (bpt - pos):Length2D()
						if bd >= 160 and bd <= 560 then
							local da = math.abs(math.atan(math.sin(math.atan(bpt.y - pos.y, bpt.x - pos.x) - ga),
								math.cos(math.atan(bpt.y - pos.y, bpt.x - pos.x) - ga)))
							if da > 0.42 then detour_pt = plates.nudge_center(bpt) break end
						end
					end
				end
				detour_pt = detour_pt or pick_skirt_detour(pos, goal, dside)
				if detour_pt then
					detour_pt = plates.nudge_center(detour_pt)
					run.walk_detour = {goal = goal, pt = detour_pt, side = dside, until_t = t + 3.0, chk_x = pos.x, chk_y = pos.y, chk_t = t}
					log("walk: cliff/wall skirt ->", string.format("%.0f,%.0f", detour_pt.x, detour_pt.y))
					w.x, w.y, w.t = pos.x, pos.y, t
					move_to(detour_pt, attack_move)
					return
				end
				local long_walk = w.stalls >= 3
				run.walk_direct = {goal = goal, until_t = t + (long_walk and 5.0 or 2.0),
					chk_x = pos.x, chk_y = pos.y, chk_z = pos.z, chk_t = t, long = long_walk}
				w.x, w.y, w.t = pos.x, pos.y, t
				move_to(goal, attack_move)
				return
			end
		elseif moved >= 70 then
			w.stalls = 0
		end
		w.x, w.y, w.t = pos.x, pos.y, t
	end
	local step = waypoint(pos, goal)
	if (step - pos):Length2D() < 25 and (goal - pos):Length2D() > 140 then
		if run.backstage_since or run.task == "sideshow" then
			-- Custom A* returned our own feet (e.g. dynamic curtain just opened or narrow corridor bend):
			-- pick a nudged intermediate BuildPath point or tangential skirt; only click raw goal when near the arch (<= 520u)!
			local bp = GridNav.BuildPath(pos, goal, false)
			local pick_bp = nil
			if bp and #bp >= 2 then
				for _, bpt in ipairs(bp) do
					local bd = (bpt - pos):Length2D()
					if bd >= 140 and bd <= 620 then pick_bp = plates.nudge_center(bpt) break end
				end
				if not pick_bp then
					for _, bpt in ipairs(bp) do
						if (bpt - pos):Length2D() >= 110 then pick_bp = plates.nudge_center(bpt) break end
					end
				end
			end
			if not pick_bp then
				local sk = pick_skirt_detour(pos, goal, run.detour_side or 1)
				if sk then pick_bp = plates.nudge_center(sk) end
			end
			step = pick_bp or (((goal - pos):Length2D() <= 520) and goal or step)
		elseif not run.in_airlock then
			-- Learned wall / building blocked direct A*: skirt laterally around it instead of freezing in place!
			local dside = run.detour_side or 1
			local sk = pick_skirt_detour(pos, goal, dside)
			if sk then
				sk = plates.nudge_center(sk)
				run.walk_detour = {goal = goal, pt = sk, side = dside, until_t = t + 2.6, chk_x = pos.x, chk_y = pos.y, chk_t = t}
				step = sk
			end
		end
	end
	w.next = step
	move_to(step, attack_move)
end

-- The way out of the stage: the arrow once it shows, then the exit marker that isn't the door we came
-- in through, and when `allow_fallback` is true (gate already open, e.g. boss killed!), also checks
-- ready teammates, direction hints, and Logic_Airlock arches so we never miss a boss stage exit!
local function exit_spot(hero, allow_fallback)
	if run.arrow then return run.arrow end
	-- the marker doesn't move; look it up again every few seconds at most
	local cached = run.exit_cache
	local spot = nil
	if cached and now() < cached.until_t then
		spot = cached.pos
	else
		local safe = run.safe
		local pick = nearest_npc(hero, function(name, npc)
			if name ~= "npc_dota_building_airlock_indicator" or plates.is_old_npc(npc) then return false end
			return not safe or (Entity.GetAbsOrigin(npc) - safe):Length2D() > 1500
		end)
		if not pick and safe then
			local farthest, far_d = nil, 450
			for _, npc in ipairs(fight.world()) do
				if Entity.IsAlive(npc) and NPC.GetUnitName(npc) == "npc_dota_building_airlock_indicator" and not plates.is_old_npc(npc) then
					local no = Entity.GetAbsOrigin(npc)
					if not plates.is_old_point(no, 420) then
						local d = (no - safe):Length2D()
						if d > far_d then farthest, far_d = npc, d end
					end
				end
			end
			pick = farthest
		end
		spot = pick and Entity.GetAbsOrigin(pick)
		-- the marker drops out of sight at times (dark stages, fog): keep the last sighting
		if spot then run.exit_last = spot else spot = run.exit_last end
		run.exit_cache = {pos = spot, until_t = now() + 2.5}
	end
	if spot or not allow_fallback then return spot end
	-- Gate is open (e.g. boss killed or minigame finished) and indicator NPC is absent/fogged:
	-- 1) Ready ally on exit plate, 2) reachable Logic_Airlock, 3) next backstage NPC behind open curtain, 4) allies heading out!
	local hpos = Entity.GetAbsOrigin(hero)
	local peers, rpeers, team_c = plates.ally_info(hero)
	for _, rp in ipairs(rpeers) do
		if rp.pos and not plates.is_old_point(rp.pos, 420) then return rp.pos end
	end
	local al = find_airlock(hero)
	if al and Entities.Contains(al) then
		local ao = Entity.GetAbsOrigin(al)
		if ao and not plates.is_old_point(ao, 420)
			and (not run.safe or (ao - run.safe):Length2D() > 500)
			and (not plates.near_path_ok or plates.near_path_ok(hpos, ao, 160)) then
			return ao
		end
	end
	local next_npc = nearest_npc(hero, function(name, n)
		if plates.is_old_npc(n) or plates.is_bad_npc(n) then return false end
		local is_room = (name == SHOPKEEPER) or (name:find(NPC_PREFIX, 1, true) == 1)
			or (name == "npc_dota_dark_carnival_elite_chest") or (name:find("door_prize", 1, true) ~= nil)
		if not is_room then return false end
		local no = Entity.GetAbsOrigin(n)
		if plates.is_old_point(no, 420) then return false end
		return (not plates.near_path_ok) or plates.near_path_ok(hpos, no, 160)
	end, 4800)
	if next_npc then
		return Entity.GetAbsOrigin(next_npc)
	end
	if team_c and (team_c - hpos):Length2D() > 300 and not plates.is_old_point(team_c, 420)
		and ((not run.safe) or (team_c - run.safe):Length2D() > (hpos - run.safe):Length2D() + 140)
		and ((not plates.near_path_ok) or plates.near_path_ok(hpos, team_c, 160)) then
		return team_c
	end
	local lead_p, lead_d = nil, (run.safe and (hpos - run.safe):Length2D() + 180 or 320)
	for _, pe in ipairs(peers) do
		if pe.pos and not plates.is_old_point(pe.pos, 420) and (pe.pos - hpos):Length2D() > 300 then
			local pd = run.safe and (pe.pos - run.safe):Length2D() or (pe.pos - hpos):Length2D()
			if pd > lead_d and ((not plates.near_path_ok) or plates.near_path_ok(hpos, pe.pos, 160)) then
				lead_p, lead_d = pe.pos, pd
			end
		end
	end
	if lead_p then return lead_p end
	return nil
end

-- Active server direction hint (used on gauntlet / corridor / objective stages when arrow isn't up).
local function hint_spot(hero)
	if not run.hints then return nil end
	local pos = Entity.GetAbsOrigin(hero)
	local best, best_d
	for _, h in pairs(run.hints) do
		local p = h.pos
		if h.entindex and h.entindex > 0 then
			local e = Entity.Get(h.entindex)
			if e and Entity.IsEntity(e) and Entity.IsAlive(e) then p = Entity.GetAbsOrigin(e) end
		end
		if p and (math.abs(p.x) + math.abs(p.y)) > 64 then
			local d = (p - pos):Length2D()
			if d > 180 and (not best_d or d < best_d) then best, best_d = p, d end
		end
	end
	return best
end

-- Where to wait for the exit to open: a reachable walkable staging point on our side of the closed door
-- (handles multi-island rooms where straight-line offsets toward run.safe may fall into water/chasms).
local function hold_spot(exit, hero_pos)
	local over = run.hold_override
	if over and now() < over.until_t then return over.pos end
	local cached = run.hold
	if cached and (cached.exit - exit):Length2D() < 50 then return cached.pos end
	local from = hero_pos or run.safe or exit
	local dx, dy = from.x - exit.x, from.y - exit.y
	local len = math.sqrt(dx * dx + dy * dy)
	local base_a = len > 1 and math.atan(dy, dx) or 0
	local spot = nil
	-- First try direct straight-line offsets toward our side
	if len > 1 then
		for _, d in ipairs({420, 280, 160, 540}) do
			local p = Vector(exit.x + dx / len * d, exit.y + dy / len * d, exit.z)
			if GridNav.IsTraversable(p) and clear_line(exit, p) and (not hero_pos or plates.path_ok(hero_pos, p)) then
				spot = p
				break
			end
		end
	end
	-- Fallback radial search (for island bridges / angled entrances where straight line hits water)
	if not spot then
		local best_p, best_sc = nil, math.huge
		for _, d in ipairs({300, 460, 620}) do
			for k = 0, 7 do
				local ang = base_a + (k == 0 and 0 or ((k % 2 == 1 and 1 or -1) * math.ceil(k / 2) * 0.78539816))
				local p = Vector(exit.x + math.cos(ang) * d, exit.y + math.sin(ang) * d, exit.z)
				if GridNav.IsTraversable(p) then
					local ok_p = (not hero_pos) or plates.path_ok(hero_pos, p)
					if ok_p then
						local sc = d + math.abs(math.atan(math.sin(ang - base_a), math.cos(ang - base_a))) * 140
						if sc < best_sc then best_p, best_sc = p, sc end
					end
				end
			end
			if best_p then break end
		end
		spot = best_p or snap_goal_traversable(from, exit, 480)
	end
	run.hold = {exit = exit, pos = spot}
	return spot
end

-- The plates: four buttons in an arc 150-450 from the airlock, on the room side of it (props
-- behind it are the door). Plain props, so they're told apart by where they sit. The room side
-- is the way to the room's NPC, snapped to the map axis.
local function plate_spots(hero, airlock)
	local _, ready, team_c = plates.ally_info(hero)
	local c = airlock and Entity.GetAbsOrigin(airlock) or nil
	local avoid_p = run.in_airlock and run.airlock_entry or ((not backstage_open() and plates.start_is_old()) and run.stage_start_pos or nil)
	local avoid_r = run.in_airlock and 560 or 680
	-- If an ally is already standing on a plate far from this airlock, locate their real button cluster
	if ready[1] and (not c or (ready[1].pos - c):Length2D() > 550) then
		local cl = plates.find_cluster(hero, ready[1].pos, 4200, avoid_p, avoid_r)
		if #cl >= 2 then return cl end
	end
	if not c then
		return plates.find_cluster(hero, run.arrow or team_c, 4800, avoid_p, avoid_r)
	end
	local anchor = (ready[1] and ready[1].pos) or team_c or Entity.GetAbsOrigin(hero)
	local npc = nearest_npc(hero, function(name, n)
		return (name:find(NPC_PREFIX, 1, true) == 1 or name == SHOPKEEPER) and not plates.is_old_npc(n)
	end, 4200)
	if npc and not ready[1] and run.in_airlock then anchor = Entity.GetAbsOrigin(npc) end
	local rx, ry = anchor.x - c.x, anchor.y - c.y
	if math.abs(rx) >= math.abs(ry) then rx, ry = rx > 0 and 1 or -1, 0 else rx, ry = 0, ry > 0 and 1 or -1 end
	local front, both = {}, {}
	local entry = run.in_airlock and run.airlock_entry or nil
	local all_props = plates.get_scene_lists()
	for _, e in ipairs(all_props) do
		if Entities.Contains(e) then
			local o = Entity.GetAbsOrigin(e)
			local d_entry = entry and (o - entry):Length2D() or 9999
			if d_entry >= 260 then
				local dx, dy = o.x - c.x, o.y - c.y
				local d = math.sqrt(dx * dx + dy * dy)
				if d_entry >= 320 and d > 95 and d < 580 and dx * rx + dy * ry > 5 and GridNav.IsTraversable(o) then
					front[#front + 1] = o
				end
				if d > 85 and d < 760 and GridNav.IsTraversable(o) then both[#both + 1] = o end
			end
		end
	end
	if #front >= 2 then return front end
	-- Hero may be behind the arch (e.g. inside old corridor): keep paired/clustered props on either side
	local paired = {}
	for i, a in ipairs(both) do
		for j, b in ipairs(both) do
			if i ~= j and math.abs(a.z - b.z) < 40 then
				local pd = (a - b):Length2D()
				if pd >= 85 and pd <= 340 then paired[#paired + 1] = a break end
			end
		end
	end
	if #paired >= 2 then return paired end
	if #front > 0 then return front end
	-- Last resort: free-standing 2x2 / 4-pad cluster near allies or arrow (away from entrance arch / stage start)
	local cl = plates.find_cluster(hero, run.arrow or team_c or c, 4800, avoid_p, avoid_r)
	if #cl >= 2 then return cl end
	return both
end

local function stand_on_plate(hero, max_anchor, max_radius)
	local t = now()
	local pos = Entity.GetAbsOrigin(hero)
	local peers, ready, team_c = plates.ally_info(hero)
	local entry = run.in_airlock and run.airlock_entry or nil
	local my_idx = Entity.GetIndex(hero)
	local function in_bounds(pt)
		if not pt then return false end
		if max_anchor and max_radius then
			return (pt - max_anchor):Length2D() <= max_radius
		end
		return true
	end
	-- Reset calm backstage wait if a teammate steps onto a pressure plate
	if #ready ~= (run.plate_ready_cnt or 0) then
		run.plate_ready_cnt = #ready
		if #ready > 0 then
			run.plate_settled = nil
			run.plate_recheck = nil
		end
	end
	-- Discard cached plate_spot if it falls outside caller's max_radius (prevents exit <-> distant plate oscillation!)
	if run.plate_spot and not in_bounds(run.plate_spot) then
		run.plate_spot, run.plate_arrived = nil, nil
	end

	-- Track when teammates stop near a spot so we know who stepped onto a plate first
	run.plate_peer_t = run.plate_peer_t or {}
	local active_peer_ids = {}
	for _, pe in ipairs(peers) do
		local pid = Entity.GetIndex(pe.unit)
		active_peer_ids[pid] = true
		local rec = run.plate_peer_t[pid]
		if not rec or (pe.pos - rec.pos):Length2D() > 38 then
			run.plate_peer_t[pid] = {pos = pe.pos, since = t}
		end
	end
	for pid in pairs(run.plate_peer_t) do
		if not active_peer_ids[pid] then run.plate_peer_t[pid] = nil end
	end

	-- Prune expired temporary avoid list (plates we intentionally stepped off because a teammate shares them)
	if run.plate_avoid then
		local kept = {}
		for _, av in ipairs(run.plate_avoid) do
			if t < av.until_t then kept[#kept + 1] = av end
		end
		run.plate_avoid = kept
	end
	local function is_avoided(pt)
		for _, av in ipairs(run.plate_avoid or {}) do
			if (av.pos - pt):Length2D() < 86 then return true end
		end
		return false
	end
	-- Pressure pads sit ~110-180u apart in narrow corridors, each pad radius is ~55-65u.
	-- Keep occupation radius tight (82u) so a teammate on a NEIGHBORING pad never makes a free pad look busy!
	local function plate_occupied(pt, rad)
		local r = rad or 82
		for _, pe in ipairs(peers) do
			if (pe.pos - pt):Length2D() < r and math.abs(pe.pos.z - pt.z) <= 65 then
				return true, pe
			end
		end
		return false, nil
	end
	local function ally_heading_to(pt)
		local my_d = (pt - pos):Length2D()
		for _, pe in ipairs(peers) do
			if NPC.IsRunning(pe.unit) then
				local pd = (pt - pe.pos):Length2D()
				if pd < my_d - 110 and pd < 280 then
					local fwd = Entity.GetRotation(pe.unit):GetForward()
					local dx, dy = (pt.x - pe.pos.x) / math.max(pd, 1), (pt.y - pe.pos.y) / math.max(pd, 1)
					if dx * fwd.x + dy * fwd.y > 0.86 then return true end
				end
			end
		end
		return false
	end

	-- If already standing on a plate: FIRST verify it is NOT a stale plate from the PREVIOUS backstage room
	-- (e.g. Round 3-3 opens while we still stand physically on the old airlock button -> PLATE stays on,
	--  yet HUD shows StandOnPressurePlate == false and teammates ran ahead to the new 2x2 plates!).
	local has_plate_mod = NPC.HasModifier(hero, PLATE)
	if has_plate_mod and wants("StandOnPressurePlate") then
		run.plate_unmet_since = run.plate_unmet_since or t
		local unmet_s = t - run.plate_unmet_since
		local far_ready_ally, far_allies = false, 0
		for _, pe in ipairs(peers) do
			local pd = (pe.pos - pos):Length2D()
			if pd > 420 and NPC.HasModifier(pe.unit, PLATE) then far_ready_ally = true end
			if pd > 500 then far_allies = far_allies + 1 end
		end
		local on_old_spot = plates.is_old_point(pos, (not run.in_airlock and not backstage_open()) and 520 or 320)
			or ((not run.in_airlock and not backstage_open() and plates.start_is_old()) and run.stage_start_pos ~= nil and (pos - run.stage_start_pos):Length2D() < 560)
			or (run.in_airlock and entry ~= nil and (pos - entry):Length2D() < 260)
		local stale_plate = false
		if not run.in_airlock then
			if on_old_spot or far_ready_ally or far_allies >= 2 then
				stale_plate = true
			end
		else
			if unmet_s >= 2.2 and (far_ready_ally or on_old_spot) then
				stale_plate = true
			end
		end
		if stale_plate then
			run.plate_avoid = run.plate_avoid or {}
			if not is_avoided(pos) then
				run.plate_avoid[#run.plate_avoid + 1] = {pos = Vector(pos.x, pos.y, pos.z), until_t = t + 14.0}
			end
			run.plate_spot, run.plate_arrived, run.plate_overlap_since, run.plate_entered_at = nil, nil, nil, nil
			run.plate_settled, run.plate_recheck, run.plate_unmet_since = nil, nil, nil
			run.plate_direct_until = nil
			if not run.stale_plate_log_at or t - run.stale_plate_log_at > 2.5 then
				run.stale_plate_log_at = t
				log("plate: ignoring stale PLATE (objective still incomplete)", string.format("old=%s far_r=%s far=%d", tostring(on_old_spot), tostring(far_ready_ally), far_allies))
			end
			has_plate_mod = false
		end
	else
		run.plate_unmet_since = nil
	end

	-- Verify NO other stationary ready hero is sharing THIS EXACT SAME plate!
	-- Tight 76u radius + require ally is NOT just running past us and also has PLATE modifier.
	if has_plate_mod then
		run.plate_entered_at = run.plate_entered_at or t
		local sharer, sharer_d = nil, 76
		for _, pe in ipairs(peers) do
			if not NPC.IsRunning(pe.unit) and NPC.HasModifier(pe.unit, PLATE) then
				local pd = (pe.pos - pos):Length2D()
				if pd < sharer_d and math.abs(pe.pos.z - pos.z) <= 65 then
					sharer, sharer_d = pe, pd
				end
			end
		end
		if sharer then
			run.plate_overlap_since = run.plate_overlap_since or t
			local overlap_age = t - run.plate_overlap_since
			local sid = Entity.GetIndex(sharer.unit)
			local s_since = (run.plate_peer_t[sid] and run.plate_peer_t[sid].since) or t
			local i_arrived_later = run.plate_entered_at > s_since + 0.45
			local tie_lose = math.abs(run.plate_entered_at - s_since) <= 0.45 and my_idx > sid
			-- Yield only after we actually overlap the same button; leave enough margin so bots never dance off solo pads
			local should_yield = (i_arrived_later and overlap_age >= 0.65)
				or (tie_lose and overlap_age >= 1.15)
				or (overlap_age >= 2.60)
			if should_yield then
				run.plate_avoid = run.plate_avoid or {}
				run.plate_avoid[#run.plate_avoid + 1] = {pos = Vector(pos.x, pos.y, pos.z), until_t = t + 7.5}
				run.plate_spot, run.plate_arrived, run.plate_overlap_since, run.plate_entered_at = nil, nil, nil, nil
				run.plate_direct_until = t + 3.5
				log("plate: yielding shared button to ally", string.format("d=%.0f overlap=%.1fs", sharer_d, overlap_age))
			else
				run.plate_since = t
				set_task("plate")
				return true
			end
		else
			run.plate_overlap_since = nil
			run.plate_since = t
			run.plate_direct_until = nil
			set_task("plate")
			return true
		end
	else
		run.plate_entered_at = nil
		run.plate_overlap_since = nil
	end

	-- Immediately retarget if a stationary/ready teammate actually occupies the exact button we are walking to
	-- (use short lock hysteresis so two moving bots never oscillate back and forth mid-walk!)
	if run.plate_spot then
		local occ, pe = plate_occupied(run.plate_spot, 74)
		local hard_taken = occ and pe and (NPC.HasModifier(pe.unit, PLATE) or not NPC.IsRunning(pe.unit))
		local soft_bad = is_avoided(run.plate_spot) and t >= (run.plate_lock_until or 0)
		if hard_taken or soft_bad then
			local cur_d = (run.plate_spot - pos):Length2D()
			if cur_d > 50 or not NPC.HasModifier(hero, PLATE) then
				run.plate_spot, run.plate_arrived, run.plate_lock_until = nil, nil, nil
			end
		end
	end
	-- Immediately retarget if a teammate already activated a plate far from our current target spot
	if run.plate_spot and ready[1] and (ready[1].pos - run.plate_spot):Length2D() > 580 then
		-- Make sure at least no ready ally is near our current spot (wide 4-corner buttons can be >580u apart)
		local any_near = false
		for _, rp in ipairs(ready) do
			if (rp.pos - run.plate_spot):Length2D() <= 950 then any_near = true break end
		end
		if not any_near then
			run.airlock, run.plate_spot, run.plate_arrived, run.plate_try = nil, nil, nil, 0
		end
	end
	-- Also drop stale entrance-side spot if >= 2 grouped allies are far away deeper in the room
	if run.plate_spot and team_c and (team_c - run.plate_spot):Length2D() > 750
		and ((not run.in_airlock and (run.plate_try or 0) >= 2)
			or (entry and (team_c - entry):Length2D() > (run.plate_spot - entry):Length2D() + 400)) then
		run.airlock, run.plate_spot, run.plate_arrived, run.plate_try = nil, nil, nil, 0
	end
	-- Inside backstage, never stay glued to a spot right beside the closed entrance curtain
	if entry and run.plate_spot and (run.plate_spot - entry):Length2D() < 460
		and not (ready[1] and (ready[1].pos - entry):Length2D() < 560) then
		if run.airlock and Entities.Contains(run.airlock) and plates.is_entry_airlock(run.airlock) then
			run.bad_airlocks = run.bad_airlocks or {}
			run.bad_airlocks[Entity.GetIndex(run.airlock)] = true
		end
		run.airlock, run.plate_spot, run.plate_arrived, run.path = nil, nil, nil, nil
		run.nav_stick = nil
	end
	local airlock = find_airlock(hero)
	if airlock and not in_bounds(Entity.GetAbsOrigin(airlock)) then airlock = nil end
	-- Outside backstage before the exit opens (e.g. penultimate wave 4-button start):
	-- NEVER pick the entrance airlock behind us near run.stage_start_pos!
	if airlock and not run.in_airlock and not backstage_open() and plates.start_is_old() and run.stage_start_pos then
		if (Entity.GetAbsOrigin(airlock) - run.stage_start_pos):Length2D() < 1100 then
			airlock = nil
		end
	end
	-- Calm idle while waiting in backstage after checking candidate plates (wake up immediately if any ally gets ready!)
	if run.plate_settled and run.in_airlock and not max_anchor then
		if #ready > 0 or t >= (run.plate_recheck or 0) then
			run.plate_settled, run.plate_recheck = nil, nil
		else
			set_task("wait", "backstage")
			return true
		end
	end
	-- Only count as "arrived" when standing right ON the pad center (< 48u), so we never stop outside
	-- the ~55u button hitbox and falsely blacklist a real button!
	if run.plate_spot and (run.plate_spot - pos):Length2D() < 48 then
		run.plate_arrived = run.plate_arrived or t
	end
	local done_here = run.plate_arrived and t - run.plate_arrived > 1.75
	if not run.plate_spot or done_here or t - run.plate_since > 11.5 then
		if done_here and run.plate_spot then
			run.plate_avoid = run.plate_avoid or {}
			run.plate_avoid[#run.plate_avoid + 1] = {pos = Vector(run.plate_spot.x, run.plate_spot.y, run.plate_spot.z), until_t = t + 11.0}
		end
		run.plate_arrived = nil
		run.plate_spot = nil
		run.plate_lock_until = nil
		local spots = {}
		-- After 3+ failed attempts around this airlock, retire it and search deeper ahead (respecting max_radius!)
		if (run.plate_try or 0) >= 3 and not max_anchor then
			local avoid = entry or (airlock and Entity.GetAbsOrigin(airlock)) or pos
			if airlock and Entities.Contains(airlock) and entry
				and (Entity.GetAbsOrigin(airlock) - entry):Length2D() < 700 then
				run.bad_airlocks = run.bad_airlocks or {}
				run.bad_airlocks[Entity.GetIndex(airlock)] = true
			end
			run.airlock = nil
			spots = plates.find_cluster(hero, (ready[1] and ready[1].pos) or team_c or run.arrow, 4800, avoid, 620)
			if #spots == 0 then
				spots = plates.find_cluster(hero, (ready[1] and ready[1].pos) or team_c or run.arrow, 4800)
			end
		end
		if #spots == 0 then
			spots = plate_spots(hero, airlock)
		end
		-- Enforce max_anchor/max_radius, same Z-plane, skip retired previous-room pads behind fences, and verify walkable path
		local bounded, fallback_bounded = {}, {}
		local skip_entry_r = (not run.in_airlock and not backstage_open()) and 560 or 220
		local plate_max_dz = (not run.in_airlock and wants("StandOnPressurePlate")) and 520 or 180
		for _, sp in ipairs(spots) do
			local near_start = (not run.in_airlock and not backstage_open() and plates.start_is_old() and run.stage_start_pos ~= nil)
				and (sp - run.stage_start_pos):Length2D() < 560
			if in_bounds(sp) and math.abs((sp.z or pos.z) - pos.z) <= plate_max_dz
				and not plates.is_old_point(sp, skip_entry_r) and not near_start then
				local sd = (sp - pos):Length2D()
				local max_out = (wants("StandOnPressurePlate") or #fight.enemies(hero, pos, 2000) == 0) and 3800 or 1600
				local far_outside = (not run.in_airlock) and (not ready[1]) and sd > max_out
				if not far_outside then
					local pok, plen = true, sd
					if sd > 140 then
						pok, plen = plates.near_path_ok(pos, sp, 95)
					end
					if pok and plen <= sd * 2.8 + 750 then
						bounded[#bounded + 1] = sp
					elseif pok then
						fallback_bounded[#fallback_bounded + 1] = sp
					end
				end
			end
		end
		spots = #bounded > 0 and bounded or fallback_bounded
		-- After scanning every local plate (>= max(6, #spots + 2) tries) with no ready ally, take a brief 4.5s breather instead of spinning!
		if run.in_airlock and not max_anchor and #ready == 0 and #spots > 0 and (run.plate_try or 0) >= math.max(6, #spots + 2) then
			run.plate_settled = true
			run.plate_recheck = t + 4.5
			run.plate_try = 0
			run.plate_spot = nil
			set_task("wait", "backstage")
			return true
		end
		-- Filter out plates actually occupied by a teammate (tight 82u radius so adjacent pads stay selectable!)
		local free_spots, backup_free = {}, {}
		for _, sp in ipairs(spots) do
			if not plate_occupied(sp, 82) then
				if not is_avoided(sp) and not ally_heading_to(sp) then
					free_spots[#free_spots + 1] = sp
				elseif not is_avoided(sp) then
					backup_free[#backup_free + 1] = sp
				end
			end
		end
		if #free_spots == 0 then free_spots = backup_free end
		-- If every known spot was temporarily avoided/occupied, retry any physically unoccupied spot (ignore avoid list)
		if #free_spots == 0 then
			for _, sp in ipairs(spots) do
				if not plate_occupied(sp, 72) then
					free_spots[#free_spots + 1] = sp
				end
			end
		end
		-- Also append 4th-corner rectangle extrapolation if 3 allies are already ready on 3 corners!
		if #free_spots == 0 and #ready >= 3 then
			for i = 1, #ready do
				for j = i + 1, #ready do
					for k = j + 1, #ready do
						local pts = {ready[i].pos, ready[j].pos, ready[k].pos}
						for ci = 1, 3 do
							local c = pts[ci]
							local a = pts[ci % 3 + 1]
							local b = pts[(ci + 1) % 3 + 1]
							local ax, ay = a.x - c.x, a.y - c.y
							local bx, by = b.x - c.x, b.y - c.y
							local la, lb = math.sqrt(ax * ax + ay * ay), math.sqrt(bx * bx + by * by)
							if la >= 90 and la <= 1900 and lb >= 90 and lb <= 1900 then
								if math.abs((ax * bx + ay * by) / (la * lb)) <= 0.30 then
									local f = Vector(a.x + b.x - c.x, a.y + b.y - c.y, (a.z + b.z + c.z) / 3)
									if not plate_occupied(f, 80) and GridNav.IsTraversable(f) then
										free_spots[#free_spots + 1] = f
									end
								end
							end
						end
					end
				end
			end
		end
		-- Row extrapolation when 2+ allies sit in a line of buttons
		if #free_spots == 0 and #ready >= 2 then
			for i = 1, #ready do
				for j = i + 1, #ready do
					local dx, dy = ready[j].pos.x - ready[i].pos.x, ready[j].pos.y - ready[i].pos.y
					local sd = math.sqrt(dx * dx + dy * dy)
					if sd >= 95 and sd <= 520 then
						for _, cand in ipairs({
							Vector(ready[i].pos.x - dx, ready[i].pos.y - dy, ready[i].pos.z),
							Vector(ready[j].pos.x + dx, ready[j].pos.y + dy, ready[j].pos.z),
							Vector((ready[i].pos.x + ready[j].pos.x) * 0.5, (ready[i].pos.y + ready[j].pos.y) * 0.5, ready[i].pos.z),
						}) do
							if not plate_occupied(cand, 80) and GridNav.IsTraversable(cand) then
								free_spots[#free_spots + 1] = cand
							end
						end
					end
				end
			end
		end

		if #free_spots > 0 then
			-- Pick the closest truly un-avoided, unoccupied pad deterministically (never flip-flop via modulo over
			-- a live-changing distance sort, which previously caused A <-> B back-and-forth oscillation!).
			-- When multiple bots exist and no tries failed yet, break close ties by stable spatial order + hero index.
			table.sort(free_spots, function(a, b)
				local da, db = (a - pos):Length2D(), (b - pos):Length2D()
				if math.abs(da - db) > 90 then return da < db end
				if math.abs(a.x - b.x) > 25 then return a.x < b.x end
				return a.y < b.y
			end)
			if (run.plate_try or 0) == 0 and #free_spots >= 2 then
				local near_tie = ((free_spots[2] - pos):Length2D() - (free_spots[1] - pos):Length2D()) < 140
				run.plate_spot = near_tie and free_spots[(my_idx % math.min(#free_spots, 2)) + 1] or free_spots[1]
			else
				run.plate_spot = free_spots[1]
			end
			run.plate_lock_until = t + 2.2
		elseif ready[1] and in_bounds(ready[1].pos)
			and not plates.is_old_point(ready[1].pos, skip_entry_r)
			and not ((not run.in_airlock and not backstage_open() and plates.start_is_old() and run.stage_start_pos ~= nil) and (ready[1].pos - run.stage_start_pos):Length2D() < 560) then
			-- Ring search around ready ally, strictly skipping any angle occupied by an ally
			local rp = ready[1].pos
			local chosen
			for step_r = 1, 2 do
				local rad = step_r == 1 and 185 or 270
				for k = 0, 7 do
					local ang = math.rad(45 * ((run.plate_try + k) % 8))
					local cand = Vector(rp.x + math.cos(ang) * rad, rp.y + math.sin(ang) * rad, rp.z)
					if in_bounds(cand) and not plate_occupied(cand, 80) and not is_avoided(cand) and GridNav.IsTraversable(cand) then
						chosen = cand
						break
					end
				end
				if chosen then break end
			end
			if chosen then run.plate_spot = chosen end
		elseif team_c and in_bounds(team_c) and (team_c - pos):Length2D() > 300
			and not plates.is_old_point(team_c, skip_entry_r)
			and not ((not run.in_airlock and not backstage_open() and plates.start_is_old() and run.stage_start_pos ~= nil) and (team_c - run.stage_start_pos):Length2D() < 560)
			and (not entry or (team_c - entry):Length2D() > (pos - entry):Length2D() + 120) then
			run.plate_spot = team_c
		elseif airlock and (run.plate_try or 0) < 4 then
			local c = Entity.GetAbsOrigin(airlock)
			for k = 0, 7 do
				local angle = math.rad(45 * ((run.plate_try + k) % 8) + 22.5 * math.floor(run.plate_try / 8))
				local cand = Vector(c.x + math.cos(angle) * 195, c.y + math.sin(angle) * 195, c.z)
				if in_bounds(cand) and not plate_occupied(cand, 118) and not is_avoided(cand) and GridNav.IsTraversable(cand) then
					run.plate_spot = cand
					break
				end
			end
		elseif airlock and run.in_airlock and not max_anchor then
			-- Already checked 4 angles around airlock without PLATE triggering: brief calm wait before rechecking
			run.plate_settled = true
			run.plate_recheck = t + 4.5
			run.plate_try = 0
			set_task("wait", "backstage")
			return true
		elseif run.in_airlock and not max_anchor then
			-- Exit airlock/plates haven't streamed in yet (e.g. long Z/U corridor):
			-- follow a deeper reachable ally or advance toward a reachable new room NPC (never walk to the decorative shrine).
			local dest = nil
			if entry then
				local best_pd = math.max(460, (pos - entry):Length2D() + 180)
				for _, pe in ipairs(peers) do
					local pd = (pe.pos - entry):Length2D()
					if pd > best_pd and not plates.is_old_point(pe.pos, 260) and plates.path_ok(pos, pe.pos) then
						dest, best_pd = pe.pos, pd
					end
				end
			end
			if not dest then
				local npc = nearest_npc(hero, function(name, n)
					if plates.is_old_npc(n) or plates.is_bad_npc(n) then return false end
					local is_room = name:find(NPC_PREFIX, 1, true) == 1 or name == SHOPKEEPER
						or name:find("door_prize", 1, true) or name == "npc_dota_dark_carnival_elite_chest"
					if not is_room then return false end
					local no = Entity.GetAbsOrigin(n)
					if entry and (no - entry):Length2D() <= 380 then return false end
					if plates.point_visible(no) == false then return false end
					return plates.path_ok(pos, no)
				end, 4800)
				if npc and (Entity.GetAbsOrigin(npc) - pos):Length2D() > 260 then
					dest = Entity.GetAbsOrigin(npc)
				end
			end
			if dest then
				run.plate_spot = dest
				log("plate: advancing into backstage", string.format("%.0f,%.0f", dest.x, dest.y))
			else
				return false
			end
		else
			return false
		end
		if not run.plate_spot then return false end
		run.plate_try = run.plate_try + 1
		run.plate_since = t
	end
	if not run.plate_spot then return false end
	local pd_spot = (run.plate_spot - pos):Length2D()
	if pd_spot <= 26 then
		-- Standing squarely on the exact center of the pad: do NOT spam move orders / jitter in place!
		set_task("plate", "wait")
		return true
	end
	set_task("plate_go")
	-- Straight onto the button with the engine route (ПКМ): the server walks around stones/allies
	-- onto the pad. A* bails out when the cell in front is blocked (user: stood beside the button for 15s).
	if pd_spot <= 420 then
		move_to(run.plate_spot, false)
		return true
	end
	-- Fence-ban ONLY for far unreachable backstage plate targets (>320u, stalled >=4.8s after >=5.8s)
	-- so normal navigation around allies/corners near real buttons never false-triggers.
	if run.in_airlock and pd_spot > 320 and t - (run.plate_since or t) > 5.8 and stalled(pos, run.plate_spot, 4.8) then
		local ux, uy = (run.plate_spot.x - pos.x) / math.max(pd_spot, 1), (run.plate_spot.y - pos.y) / math.max(pd_spot, 1)
		learn_wall_cell(pos.x + ux * 85, pos.y + uy * 85, 35)
		learn_wall_cell(pos.x + ux * 145, pos.y + uy * 145, 35)
		run.plate_avoid = run.plate_avoid or {}
		run.plate_avoid[#run.plate_avoid + 1] = {pos = Vector(run.plate_spot.x, run.plate_spot.y, run.plate_spot.z), until_t = t + 16}
		if run.airlock and Entities.Contains(run.airlock) and (Entity.GetAbsOrigin(run.airlock) - run.plate_spot):Length2D() < 550 then
			run.bad_airlocks = run.bad_airlocks or {}
			run.bad_airlocks[Entity.GetIndex(run.airlock)] = true
			run.airlock = nil
		end
		log("plate: banned unreachable plate behind fence", string.format("d=%.0f", pd_spot))
		run.plate_spot, run.plate_arrived, run.plate_direct_until, run.path, run.progress = nil, nil, nil, nil, nil
		return false
	end
	-- If custom grid path stalls against an arch/rock/tree, hand off to engine pathing for 6 s
	if t < (run.plate_direct_until or 0) then
		move_to(run.plate_spot, false)
	elseif stalled(pos, run.plate_spot, 2.0) then
		run.plate_direct_until = t + 6
		run.progress = nil
		log("plate: own path stalled, letting engine walk around obstacle")
		move_to(run.plate_spot, false)
	else
		walk_to(run.plate_spot)
	end
	return true
end
--#endregion

--#region Dialogs
-- dc_build writes "entindex:option" for the dialog it is showing advice on
local function published_pick(entindex)
	local text = Config.ReadString("dc_shared", "npc_pick", "")
	local idx, option = text:match("^(%-?%d+):(%-?%d+)$")
	if tonumber(idx) == entindex then return tonumber(option) end
	return nil
end

-- True while a dialog holds us.
local function handle_dialog(hero)
	local d = run.dialog
	if not d then return false end
	local t = now()
	if d.npc == SHOPKEEPER then
		set_task("shop")
		-- If the shop HUD already closed (e.g. missed interact_event_npc_response or manual Esc), release immediately
		local ui_root = hud_panel("CustomUIRoot")
		local ok_so, shop_vis = false, true
		if ui_root then ok_so, shop_vis = pcall(ui_root.HasClass, ui_root, "ShopIsOpen") end
		if ok_so and not shop_vis and t - d.opened > 2.2 then
			shared.shop_entindex = nil
			run.dialog = nil
			run.shop_closed = t
			return false
		end
		-- buying is the Build Helper's job: close once it says it is done (accept "-1" fallback from recover_dialog).
		-- Allow up to 54s while Build Helper is actively buying/rerolling/socketing (late-game 10k+ pre-boss shopping!).
		local sd = Config.ReadString("dc_shared", "shop_done", "")
		local done = sd ~= "" and (sd == tostring(d.entindex) or sd == "-1")
		local shop_busy = shared.shop_active_at and (os.clock() - shared.shop_active_at < 9.0)
		local shop_limit = shop_busy and 54 or 26
		if (done and t - d.opened > 1.2) or t - d.opened > shop_limit then
			net.pick_option(0, d.entindex)
			run.shop_finishes = run.shop_finishes or {}
			run.shop_finishes[d.entindex] = (run.shop_finishes[d.entindex] or 0) + 1
			Config.WriteString("dc_shared", "shop_done", "")
			shared.shop_entindex = nil
			run.dialog = nil
			run.shop_closed = t
			-- Close lingering shop overlay via gentle step ONLY when our shop panel is actually still open
			-- and we are NOT already standing on a ready pressure plate (never step off a plate on a teammate's shop event!)
			if ok_so and shop_vis and not NPC.HasModifier(hero, PLATE) and not (run.objectives and run.objectives.StandOnPressurePlate == true) then
				local hpos = Entity.GetAbsOrigin(hero)
				move_to(hpos + Vector(140, 0, 0), false)
			end
		end
		return true
	end
	set_task("talk", d.npc:gsub("^" .. NPC_PREFIX, ""))
	if d.picked then
		if t - d.picked > 0.72 then
			run.dialog = nil
			run.last_dialog_end = t
		end
		return true
	end
	local safe_only = d.npc:find("scrappy", 1, true) ~= nil or d.npc:find("life_broker", 1, true) ~= nil
	local is_tuner = d.npc:find("augment_tuner", 1, true) ~= nil
	local pick = published_pick(d.entindex)
	-- Special signal -1 from Build Helper: option 0 looked destructive (e.g. Scrappy item card) and
	-- no safe Leave button was found — step away without picking so we never destroy gear/lives.
	if pick == -1 and t - d.opened > 0.55 then
		log("pick safe walk-away", d.npc)
		run.talked[d.entindex] = "walked"
		run.last_dialog_end = t
		local pos = Entity.GetAbsOrigin(hero)
		move_to(pos + Vector(260, 0, 0), false)
		run.dialog = nil
		return true
	end
	-- For Scrappy / Life Broker, dismiss swiftly if Build Helper didn't publish within ~1.0s (option 0 is Leave/Exit).
	if not pick and safe_only and t - d.opened > (d.visit > 1 and 0.85 or 1.15) then
		pick = 0
	end
	-- No recognized title in Build Helper (e.g. localized RU augment_tuner card): do NOT stall 3s + walk away + revisit!
	-- Build Helper scans every 0.25s, so by 1.10s take option 0 right away when a quest/revisit or tuner dialog is open.
	local need_talk = wants("TalkToEventNPC") or wants("ClaimDoorPrize")
	if not pick and not safe_only and (need_talk or is_tuner or d.visit > 1) and t - d.opened > 1.10 then
		pick = 0
	end
	-- Free-choice funhouse NPCs (Zappy/Tonko/Bashy/Splashy/Tubby/OgreMagi/Ditto/Doozy/ScrollDealer/Crumpy/
	-- Egg Keeper): when Build Helper publishes no pick, take option 0 anyway — every option is a free gain,
	-- walking away grants nothing. Rubick spends gold, Scrappy/LifeBroker are destructive (handled above).
	if not pick and not safe_only then
		local ln = d.npc:lower()
		local free = ln:find("zappy", 1, true) or ln:find("tonko", 1, true) or ln:find("bashy", 1, true)
			or ln:find("splashy", 1, true) or ln:find("tubby", 1, true) or ln:find("ogre_magi", 1, true)
			or ln:find("ditto", 1, true) or ln:find("doozy", 1, true) or ln:find("scroll_dealer", 1, true)
			or ln:find("crumpy", 1, true) or ln:find("souvenir_dealer", 1, true)
			or ln:find("egg_keeper", 1, true) or ln:find("egg", 1, true)
		if free and t - d.opened > (d.visit > 1 and 1.0 or 1.35) then
			pick = 0
		end
	end
	if pick and pick >= 0 and t - d.opened > 0.45 then
		log("pick", pick, d.npc)
		net.pick_option(pick, d.entindex)
		d.picked = t
		run.talked[d.entindex] = ((safe_only or is_tuner) and pick == 0) and "dismiss" or true
		run.last_dialog_end = t
	elseif t - d.opened > 1.45 then
		if not need_talk then
			run.talked[d.entindex] = "walked"
		end
		run.last_dialog_end = t
		-- nothing worth taking: walk away, which dismisses the dialog
		local pos = Entity.GetAbsOrigin(hero)
		move_to(pos + Vector(250, 0, 0), false)
		run.dialog = nil
	end
	return true
end
--#endregion

--#region Fight
local function allowed_item(name, spec)
	spec = spec or fight.ITEMS[name]
	return spec ~= nil and not spec.dodge
end

local fight_step, sustain

-- How much the hero can stand in at once (in enemy weight: creep 1, boss 3, hero 4). Grows with
-- level, shrinks as health drops: ~3 creeps for a fresh level 1 hero, 15+ for a geared one.
local function engage_limit(hero, hp)
	local level = NPC.GetCurrentLevel(hero)
	local limit = 2.5 + level * 0.5 + Entity.GetMaxHealth(hero) / 800
	if fight.brawl then limit = limit * 1.95 end
	-- Ranged heroes (especially squishy casters) must kite earlier instead of face-tanking melee packs!
	if NPC.IsRanged(hero) then
		local pe = HERO_PLAN[hero_key(hero)]
		local is_caster = not (pe and pe.attacker)
		limit = limit * (is_caster and 0.64 or 0.76)
	end
	limit = limit * 0.84
	return limit * (0.4 + 0.6 * hp)
end

local function crowd_weight(hero, units, radius)
	local pos = Entity.GetAbsOrigin(hero)
	local total = 0
	for _, u in ipairs(units) do
		if fight.dist(pos.x, pos.y, u.x, u.y) < radius then total = total + u.weight end
	end
	return total
end

--#region Combat movement
-- One loop for every fight. Spells and items first, right-clicks on the hero's own attack clock,
-- and between shots a step to the best spot nearby. No separate retreat or kite mode; low health
-- only widens the berth (the mode has no fountain).

local RING = {cos = {}, sin = {}}
for i = 0, 11 do
	local a = math.rad(i * 30)
	RING[i + 1] = a
	RING.cos[i + 1] = math.cos(a)
	RING.sin[i + 1] = math.sin(a)
end

local function hp_frac(npc)
	return Entity.GetHealth(npc) / math.max(1, Entity.GetMaxHealth(npc))
end

-- Captains/bosses are the real fight in a boss room: while one is alive, coins can wait.
local function captain_or_boss_alive(hero, radius)
	local pos = Entity.GetAbsOrigin(hero)
	if not pos then return false end
	for _, u in ipairs(fight.enemies(hero, pos, radius or 2400)) do
		if fight.is_captain_or_above(u) then return true end
	end
	return false
end

-- Mobs whose spell outreaches their attack and hits far harder: the reach to keep out of.
local CASTER_REACH = {
	npc_dota_dark_carnival_stun_frog = 650, -- Tendrils of the Deep: 600 line, 333% damage, root
}

-- casters with no attack of their own, counted as ranged so they get killed first
local SHOOTERS = {
	npc_dota_dark_carnival_bubble_frog = true,
}

-- «Гробы»/спавн-боксы/тирревые метки: занимать урон в них бесполезен, бить надо босса.
-- (user: "Предпочел гробы а не босса" — bot hammered npc_dota_cogliacci_summon_box for 20+ seconds.)
local DECOY_KEYS = {"coffin", "casket", "tombstone", "crypt", "summon_box", "summoning"}

-- One-swing burst sources our logs lost us to: these OUT-DAMAGE what the raw swing implies,
-- so the allowance/evade math must count them as harder pressure than their flat swing says.
local DANGER_W = {
	frog_shaman = 1.8,      -- frog_shaman_swing hits 932..1448 on us
	giga_melee_frog = 2.0,  -- giga_frog_melee_smash lands ~2000 true in one go
	giga_frog = 1.8,
	bubble_frog = 1.6,      -- bubble_cannon sprays from range
	bubble_cannon = 1.6,
	cosmic_horror = 1.6,    -- packs spawn with him and burst 400+/swing
	side_gunner = 1.35,     -- npc_dota_side_gunner_dc
	stun_frog = 1.5,
	automaton = 1.5,        -- combat_9_sven_automaton and friends hit like a draft horse
	pugna_automaton = 1.2,
}

-- reach and threat per enemy; threat follows attack damage, ~30 damage is 1
local function size_up(units, hero)
	local hmax = (hero and Entity.GetMaxHealth(hero)) or 700
	local hlvl = (hero and NPC.GetCurrentLevel(hero)) or 1
	-- Scale enemy damage relative to hero EHP (Lv1 600 HP -> 30, Lv10 1400 HP -> ~82, Lv25 3845 HP -> ~320)
	-- so normal late-game mobs no longer read as threat=12..37 against a 3.8k HP tanky hero.
	local dmg_div = math.max(30, (hmax / 24) * (1 + math.min(hlvl, 30) * 0.04))
	local hero_hit = 55
	local hfrac_big = 1
	if hero then
		hero_hit = math.max(45, ((NPC.GetMinDamage(hero) or 0) + (NPC.GetBonusDamage(hero) or 0)))
		hfrac_big = (Entity.GetHealth(hero) or hmax) / math.max(1, hmax)
	end
	local big_push_base = (hmax < 1500) and 1.8 or ((hfrac_big < 0.35) and 1.5 or 1.0)
	local t_now = now()
	local sc = run._unit_stat_c
	if not sc or sc.n > 450 then sc = {n = 0}; run._unit_stat_c = sc end
	for i = 1, #units do
		local u = units[i]
		local npc = u.npc
		local name = u.name or NPC.GetUnitName(npc)
		-- Stamp spawn boxes / revival coffins so every targeting layer can skip them (they are never worth DPS).
		local lname = name and name:lower() or ""
		u.decoy = false
		for _, k in ipairs(DECOY_KEYS) do
			if lname:find(k, 1, true) then u.decoy = true break end
		end
		local idx = Entity.GetIndex(npc)
		local st = sc[idx]
		local dmg, ranged, atk_rng
		if st and st.npc == npc and t_now < st.until_t then
			dmg, ranged, atk_rng = st.dmg, st.ranged, st.atk_rng
		else
			dmg = (NPC.GetMinDamage(npc) or 0) + (NPC.GetBonusDamage(npc) or 0)
			ranged = NPC.IsRanged(npc) or SHOOTERS[name] == true
			atk_rng = NPC.GetAttackRange(npc) or 100
			if not st then sc.n = sc.n + 1 end
			sc[idx] = {npc = npc, dmg = dmg, ranged = ranged, atk_rng = atk_rng, until_t = t_now + 0.75}
		end
		local base_w = u.hero and 4 or u.big and 2.8 or 1
		-- Hurt hero: heavy melee bodies land much harder relative to what we can take — count them extra so
		-- the allowance/evade logic disengages instead of standing and trading (user report).
		local big_push = u.big and big_push_base or 1.0
		local w = math.max(base_w, math.min(u.big and 9.0 or 5.5, dmg / dmg_div)) * big_push
		local uhp = u.hp or Entity.GetHealth(npc) or 0
		local htk = (uhp > 0) and (uhp / hero_hit) or 1
		u.hits_to_kill = htk
		if fight.is_monster(u) then
			if htk <= 1.6 then w = w * 0.38
			elseif htk <= 2.2 then w = w * 0.55
			elseif htk <= 4.2 then w = w * 0.76 end
		end
		-- Buffy AND hitting hard (e.g. DC elite/siege mobs): real pressure, so the allowance/evade
		-- math disengages instead of trading into a wall (user report: strong creeps not detected).
		if not u.hero and htk >= 8 and dmg >= dmg_div * 1.1 then w = w * 1.6 end
		-- a ranged mob can't be outrun, only kept at a distance; its reach counts a bit less
		if ranged then w = w * 0.6 end
		local dw = 1
		for k, mult in pairs(DANGER_W) do
			if name and name:find(k, 1, true) then dw = mult break end
		end
		if dw ~= 1 then w = w * dw end
		u.reach = atk_rng + (u.hull or 24) + (ranged and 0 or 60)
		local cast = CASTER_REACH[name]
		if cast then
			u.reach = math.max(u.reach, cast)
			w = math.max(w, 2.5)
		end
		u.threat, u.ranged, u.caster = w, ranged, cast ~= nil
	end
end

-- Mini-dodger for Puppet King (Cogliacci) moving safe circle (spotlight) + spotlight hooks,
-- plus enemy reachability / stuck-target filtering (stops chasing unreachable grandstand units).
local spot = {
	boss = nil, boss_next = 0, radius = 230,
	lights = {}, tracks = {}, particles = {}, hooks = {},
	active = false, aim = nil, best = nil, logged_far = 0, last_phase = 0,
}

function spot.reset()
	spot.boss, spot.boss_next, spot.radius = nil, 0, 230
	spot.lights, spot.tracks, spot.particles, spot.hooks = {}, {}, {}, {}
	spot.active, spot.aim, spot.best, spot.logged_far, spot.last_phase = false, nil, nil, 0, 0
	spot._any_boss = nil
end

-- Shared with the generic spell caster: fight.is_boss_unit lives in the fight module
-- (a selfplay-module local would be nil across module chunks).
spot.is_boss_unit = fight.is_boss_unit

-- Map-wide boss finder (no small radius cap; also tracks temporarily invulnerable bosses on the same stage plane
-- so the bot never stands AFK in "reposition" when a boss jumps or spawns across a wide arena!)
function spot.find_any_boss(hero, pos)
	if not hero then return nil, nil, false end
	local t_now = now()
	local inv_s = Enum.ModifierState and Enum.ModifierState.MODIFIER_STATE_INVULNERABLE or 8
	local c = spot._any_boss
	if c then
		local cb = c.npc
		if cb and Entity.IsEntity(cb) and Entity.IsAlive(cb) and not Entity.IsDormant(cb) then
			local o = Entity.GetAbsOrigin(cb)
			if o and math.abs((o.z or pos.z) - pos.z) <= 520 and (o - pos):Length2D() <= 16000 then
				local inv = NPC.HasState(cb, inv_s) or (NPC.IsVisible and not NPC.IsVisible(cb))
				run.last_boss_pos = Vector(o.x, o.y, o.z)
				run.last_boss_seen = t_now
				return cb, o, inv
			end
		elseif not cb and t_now < c.next_scan then
			return nil, nil, false
		end
	end
	local my_team = Entity.GetTeamNum(hero)
	local want_boss = wants("DefeatBoss") or run.had_boss_obj
	local best, best_pos, best_inv, best_d = nil, nil, false, math.huge
	for _, npc in ipairs(fight.world()) do
		if npc ~= hero and Entity.IsAlive(npc) and not Entity.IsDormant(npc)
			and not NPC.IsHero(npc) and Entity.GetTeamNum(npc) ~= my_team then
			local un = NPC.GetUnitName(npc) or ""
			local is_b = spot.is_boss_unit(un, npc)
			if not is_b and want_boss then
				local mh = Entity.GetMaxHealth(npc) or 0
				if mh >= 18000 and un ~= "npc_dota_thinker" and not un:find("rescue_prison", 1, true) then
					is_b = true
				end
			end
			if is_b then
				local o = Entity.GetAbsOrigin(npc)
				if o and math.abs((o.z or pos.z) - pos.z) <= 520 then
					local d = (o - pos):Length2D()
					if d <= 16000 and d < best_d then
						best, best_pos, best_d = npc, o, d
						best_inv = NPC.HasState(npc, inv_s) or (NPC.IsVisible and not NPC.IsVisible(npc))
					end
				end
			end
		end
	end
	spot._any_boss = {npc = best, next_scan = t_now + (want_boss and 0.25 or 0.50)}
	if best_pos then
		run.last_boss_pos = Vector(best_pos.x, best_pos.y, best_pos.z)
		run.last_boss_seen = t_now
	end
	return best, best_pos, best_inv
end

function spot.on_particle_create(data)
	if not data or not data.fullName then return end
	local fn = data.fullName:lower()
	if fn:find("cogliacci_spotlight_hook", 1, true) then
		spot.particles[data.index] = {kind = "hook", created = now()}
	elseif fn:find("cogliacci_spotlight_lightshaft", 1, true)
		or (fn:find("cogliacci_spotlight", 1, true)
			and not fn:find("hook", 1, true) and not fn:find("damage", 1, true)
			and not fn:find("hit", 1, true) and not fn:find("burn", 1, true)
			and not fn:find("impact", 1, true) and not fn:find("death", 1, true)
			and not fn:find("spark", 1, true) and not fn:find("dust", 1, true)
			and not fn:find("debuff", 1, true) and not fn:find("chain", 1, true)) then
		spot.particles[data.index] = {kind = "light", created = now(), seen = now()}
	end
end

function spot.on_particle_update(data)
	local p = data and spot.particles[data.index]
	if not p or not data.position then return end
	local cp, pos = data.controlPoint, data.position
	if p.kind == "light" then
		if cp == 0 then
			p.pos = Vector(pos.x, pos.y, pos.z)
			p.seen = now()
		elseif cp == 1 and pos.x and pos.x >= 90 and pos.x <= 650 then
			p.radius = pos.x
		end
	elseif p.kind == "hook" then
		if cp == 0 then
			p.from = Vector(pos.x, pos.y, pos.z)
		elseif cp == 1 then
			p.aim = Vector(pos.x, pos.y, pos.z)
		elseif cp == 2 then
			p.speed, p.range, p.radius = pos.x, pos.y, pos.z
		end
		if not p.added and p.from and p.aim and p.speed and p.speed > 0 then
			local dx, dy = p.aim.x - p.from.x, p.aim.y - p.from.y
			local d = math.sqrt(dx * dx + dy * dy)
			local reach = math.min(d, (p.range and p.range > 0) and p.range or d)
			if d > 1 and reach > 1 then
				p.added = true
				local ux, uy = dx / d, dy / d
				local t0 = p.created or now()
				spot.hooks[data.index] = {
					fx = p.from.x, fy = p.from.y,
					ux = ux, uy = uy, reach = reach,
					half = math.max(90, p.radius or 145),
					speed = p.speed, t0 = t0,
					ends = t0 + reach / p.speed + 0.35,
				}
			end
		end
	end
end

function spot.on_particle_destroy(data)
	if not data or data.index == nil then return end
	spot.particles[data.index] = nil
	spot.hooks[data.index] = nil
end

function spot.is_spotlight_thinker(npc)
	if NPC.HasModifier(npc, "modifier_dark_carnival_cogliacci_spotlight_thinker") then return true end
	for _, m in ipairs(NPC.GetModifiers(npc) or {}) do
		local mn = (Modifier.GetName(m) or ""):lower()
		if mn:find("spotlight_thinker", 1, true) or mn:find("safe_zone_thinker", 1, true) or mn:find("safe_circle_thinker", 1, true)
			or (mn:find("cogliacci", 1, true) and mn:find("spotlight", 1, true)
				and not mn:find("hook", 1, true) and not mn:find("damage", 1, true)
				and not mn:find("burn", 1, true) and not mn:find("debuff", 1, true)) then
			return true
		end
	end
	return false
end

function spot.hook_dist(h, x, y, t)
	local rx, ry = x - h.fx, y - h.fy
	local along = rx * h.ux + ry * h.uy
	local head = (t - h.t0) * h.speed
	if along < head - 180 or along > h.reach + 80 then return math.huge, 0 end
	local side = rx * -h.uy + ry * h.ux
	return math.abs(side), side
end

function spot.in_hook(pos, t, pad)
	local margin = pad or 32
	for _, h in pairs(spot.hooks) do
		if t <= h.ends then
			local ad, side = spot.hook_dist(h, pos.x, pos.y, t)
			if ad <= h.half + margin then return h, side end
		end
	end
	return nil, 0
end

function spot.update_track(key, pos, t)
	local tr = spot.tracks[key]
	if tr and t > tr.t and t - tr.t < 0.8 then
		local dt = t - tr.t
		local vx, vy = (pos.x - tr.x) / dt, (pos.y - tr.y) / dt
		local spd = math.sqrt(vx * vx + vy * vy)
		if spd <= 900 then
			tr.vx = tr.vx * 0.45 + vx * 0.55
			tr.vy = tr.vy * 0.45 + vy * 0.55
		else
			tr.vx, tr.vy = 0, 0
		end
		tr.x, tr.y, tr.z, tr.t = pos.x, pos.y, pos.z, t
	else
		tr = {x = pos.x, y = pos.y, z = pos.z, vx = 0, vy = 0, t = t}
		spot.tracks[key] = tr
	end
	return tr.vx, tr.vy
end

function spot.scan(hero, t)
	for k, h in pairs(spot.hooks) do
		if t > h.ends then spot.hooks[k] = nil end
	end
	for k, p in pairs(spot.particles) do
		if p.kind == "light" and t - (p.seen or p.created or t) > 6.0 then
			spot.particles[k] = nil
		elseif p.kind == "hook" and t - (p.created or t) > 4.0 then
			spot.particles[k] = nil
		end
	end

	if not (ui.spotlight and ui.spotlight:Get()) then
		spot.lights, spot.active, spot.best, spot.aim = {}, false, nil, nil
		return
	end

	-- Keep lightweight boss handle to read exact spotlight radius
	local boss = spot.boss
	if not (boss and Entity.IsEntity(boss) and Entity.IsAlive(boss)) then
		spot.boss = nil
		if t >= spot.boss_next then
			spot.boss_next = t + 0.8
			for _, npc in ipairs(fight.world()) do
				if Entity.IsAlive(npc) and not Entity.IsDormant(npc) and not Entity.IsSameTeam(hero, npc)
					and spot.is_boss_unit(NPC.GetUnitName(npc), npc) then
					spot.boss = npc
					local ab = NPC.GetAbility(npc, "dark_carnival_cogliacci_spotlight")
					local rv = ab and Ability.GetLevelSpecialValueFor(ab, "radius") or 0
					if rv and rv >= 100 and rv <= 700 then spot.radius = rv end
					break
				end
			end
		end
	end

	local lights, live_keys = {}, {}
	local want_scan = spot.boss ~= nil or wants("DefeatBoss") or next(spot.particles) ~= nil or spot.active
	if want_scan then
		local hpos_sp = Entity.GetAbsOrigin(hero)
		for _, npc in ipairs(fight.world()) do
			if not Entity.IsDormant(npc) and NPC.GetUnitName(npc) == "npc_dota_thinker" and spot.is_spotlight_thinker(npc) then
				local p = Entity.GetAbsOrigin(npc)
				if p and (p - hpos_sp):Length2D() < 4500 then
					local key = "e:" .. tostring(Entity.GetIndex(npc))
					local vx, vy = spot.update_track(key, p, t)
					live_keys[key] = true
					lights[#lights + 1] = {x = p.x, y = p.y, z = p.z, vx = vx, vy = vy, r = spot.radius}
				end
			end
		end
	end
	-- Particle fallback catches far spotlights even before/if the thinker is dormant across a huge arena
	if #lights == 0 then
		for idx, p in pairs(spot.particles) do
			if p.kind == "light" and p.pos then
				local key = "p:" .. tostring(idx)
				local vx, vy = spot.update_track(key, p.pos, t)
				live_keys[key] = true
				lights[#lights + 1] = {x = p.pos.x, y = p.pos.y, z = p.pos.z, vx = vx, vy = vy, r = p.radius or spot.radius}
			end
		end
	end
	for k in pairs(spot.tracks) do
		if not live_keys[k] then spot.tracks[k] = nil end
	end

	spot.lights = lights
	if #lights == 0 then
		spot.active, spot.best, spot.aim = false, nil, nil
		return
	end
	if not spot.active then spot.last_phase = t end
	spot.active = true

	local pos = Entity.GetAbsOrigin(hero)
	local best, best_score
	for _, l in ipairs(lights) do
		local d = fight.dist(pos.x, pos.y, l.x, l.y)
		local sc = d
		if spot.in_hook(l, t, 10) then sc = sc + 160 end
		if not best or sc < best_score then best, best_score = l, sc end
	end
	spot.best = best
end

function spot.safe_point_in(l, pref_x, pref_y, z, t)
	local max_r = math.max(25, l.r - 40)
	local dx, dy = pref_x - l.x, pref_y - l.y
	local dl = math.sqrt(dx * dx + dy * dy)
	if dl > max_r and dl > 1 then
		pref_x, pref_y = l.x + dx / dl * max_r, l.y + dy / dl * max_r
	end
	local cand = Vector(pref_x, pref_y, z)
	if GridNav.IsTraversable(cand) and not spot.in_hook(cand, t, 28) then return cand end
	-- Pick the best walkable point inside the circle clear of any active spotlight hook
	local best_p, best_s
	local rings = {0, max_r * 0.48, max_r * 0.85}
	for _, rr in ipairs(rings) do
		local cnt = rr == 0 and 1 or 8
		for i = 0, cnt - 1 do
			local a = i * (math.pi * 2 / cnt)
			local px, py = l.x + math.cos(a) * rr, l.y + math.sin(a) * rr
			local v = Vector(px, py, z)
			if GridNav.IsTraversable(v) then
				local h = spot.in_hook(v, t, 26)
				local sc = (h and 2000 or 0) + fight.dist(px, py, pref_x, pref_y)
				if not best_p or sc < best_s then best_p, best_s = v, sc end
			end
		end
	end
	return best_p or Vector(l.x, l.y, z)
end

function spot.outside_penalty(x, y)
	if not (spot.active and #spot.lights > 0) then return 0 end
	local best_over = math.huge
	for _, l in ipairs(spot.lights) do
		local safe_r = math.max(35, l.r - 42)
		local over = fight.dist(x, y, l.x, l.y) - safe_r
		if over <= 0 then return 0 end
		if over < best_over then best_over = over end
	end
	return 65 + best_over / 20
end

function spot.point_inside(x, y, pad)
	if not (spot.active and #spot.lights > 0) then return true end
	local p = pad or 42
	for _, l in ipairs(spot.lights) do
		if fight.dist(x, y, l.x, l.y) <= math.max(35, l.r - p) then return true end
	end
	return false
end

function spot.draw(hero)
	if not (spot.active and #spot.lights > 0 and hero and Entity.IsAlive(hero)) then return end
	local col = Color(90, 225, 255, 220)
	local steps = 36
	for _, l in ipairs(spot.lights) do
		local pts = {}
		local z = l.z or Entity.GetAbsOrigin(hero).z or 128
		for i = 0, steps do
			local a = i * (math.pi * 2 / steps)
			local s, vis = Render.WorldToScreen(Vector(l.x + math.cos(a) * l.r, l.y + math.sin(a) * l.r, z))
			if vis and s then
				pts[#pts + 1] = s
			elseif #pts > 1 then
				Render.PolyLine(pts, col, 2.5)
				pts = {}
			end
		end
		if #pts > 1 then Render.PolyLine(pts, col, 2.5) end
	end
	if spot.aim then
		local p = Entity.GetAbsOrigin(hero)
		if (spot.aim - p):Length2D() > 60 then
			local sa, va = Render.WorldToScreen(p)
			local sb, vb = Render.WorldToScreen(spot.aim)
			if va and vb and sa and sb then Render.Line(sa, sb, Color(90, 225, 255, 165), 2) end
		end
	end
end

function spot.is_bad_target(npc, t)
	local bt = run.bad_targets
	return bt ~= nil and bt[npc] ~= nil and t < bt[npc]
end

function spot.mark_bad_target(npc, t, dur)
	run.bad_targets = run.bad_targets or {}
	run.bad_targets[npc] = t + (dur or 8)
end

-- Rejects decorative / grandstand enemies behind arena fences (e.g. Puppet King crowd puppets).
-- Boss units (`u.big`) get wider Z and ring margins so raised-stage / edge-hugging bosses never freeze our AI.
spot._dir8, spot._dir12 = {}, {}
for k = 0, 7 do
	local a = k * (math.pi / 4)
	spot._dir8[k + 1] = {math.cos(a), math.sin(a)}
end
for k = 0, 11 do
	local a = k * (math.pi / 6)
	spot._dir12[k + 1] = {math.cos(a), math.sin(a)}
end

function spot.is_reachable(pos, u)
	local uz = u.z or pos.z
	local max_dz = u.big and 290 or 155
	if math.abs(uz - pos.z) > max_dz then return false end
	if plates.grid_ok(u.x, u.y, pos.z) then return true end
	local rr = u.big and math.min(420, (u.hull or 24) + 210) or math.min(220, (u.hull or 24) + 115)
	local dirs = u.big and spot._dir12 or spot._dir8
	for i = 1, #dirs do
		local d = dirs[i]
		if plates.grid_ok(u.x + d[1] * rr, u.y + d[2] * rr, pos.z) then
			return true
		end
	end
	if u.big and rr > 180 then
		local r2 = rr * 0.55
		local dirs8 = spot._dir8
		for i = 1, 8 do
			local d = dirs8[i]
			if plates.grid_ok(u.x + d[1] * r2, u.y + d[2] * r2, pos.z) then
				return true
			end
		end
	end
	return false
end

function spot.filter_reachable(pos, units, t)
	local good = {}
	for _, u in ipairs(units) do
		local is_real_boss = u.big and spot.is_boss_unit(u.name, u.npc)
		if not spot.is_bad_target(u.npc, t) and (is_real_boss or spot.is_reachable(pos, u)) then
			good[#good + 1] = u
		end
	end
	if #good > 0 then return good, true end
	-- Second pass: ignore temporary bad_targets, still prefer navigable ground or real boss
	for _, u in ipairs(units) do
		local is_real_boss = u.big and spot.is_boss_unit(u.name, u.npc)
		if is_real_boss or spot.is_reachable(pos, u) then good[#good + 1] = u end
	end
	return #good > 0 and good or units, #good > 0
end

-- Snap any target point to the nearest traversable tile within a short radial search
function spot.snap_walkable(pt, max_r)
	if not pt then return nil end
	if GridNav.IsTraversable(pt) then return pt end
	for r = 64, (max_r or 384), 64 do
		for k = 0, 11 do
			local a = k * (math.pi / 6)
			local c = Vector(pt.x + math.cos(a) * r, pt.y + math.sin(a) * r, pt.z)
			if GridNav.IsTraversable(c) then return c end
		end
	end
	return nil
end

-- Compute true interior center of a boss arena (used both right after entering a boss room to trigger
-- boss spawn early, AND during invulnerable jump/curtain phases). Never sticks AFK at the entrance door!
function spot.arena_center(hero, pos)
	local start_p = run.stage_start_pos
	-- 1) If we recently saw a live boss in this arena, prefer its arena location
	if run.last_boss_pos and (now() - (run.last_boss_seen or 0)) < 18
		and (run.last_boss_pos - pos):Length2D() < 5500 then
		local snapped = spot.snap_walkable(run.last_boss_pos, 320)
		if snapped then return snapped end
	end
	-- 2) If teammates already walked deep inside the arena (>320u from entrance), join their center
	local sx, sy, n = 0, 0, 0
	for _, u in ipairs(fight.world()) do
		if u ~= hero and Entity.IsAlive(u) and NPC.IsHero(u) and not NPC.IsIllusion(u) and Entity.IsSameTeam(hero, u) then
			local p = Entity.GetAbsOrigin(u)
			local deep = (not start_p) or (p - start_p):Length2D() > 320
			if deep and (p - pos):Length2D() < 4800 and GridNav.IsTraversable(p) then
				sx, sy, n = sx + p.x, sy + p.y, n + 1
			end
		end
	end
	if n > 0 then
		local v = spot.snap_walkable(Vector(sx / n, sy / n, pos.z), 256)
		if v then return v end
	end
	-- 3) Active server direction hint away from entrance
	if run.hints then
		for _, h in pairs(run.hints) do
			if h.pos and (math.abs(h.pos.x) > 1 or math.abs(h.pos.y) > 1) then
				local d_start = start_p and (h.pos - start_p):Length2D() or 999
				if d_start > 280 and (h.pos - pos):Length2D() < 5500 then
					local v = spot.snap_walkable(h.pos, 320)
					if v then return v end
				end
			end
		end
	end
	-- 4) Cached computed arena center for this room
	if run.boss_center_pt and (run.boss_center_pt - pos):Length2D() < 5000 then
		return run.boss_center_pt
	end
	-- 5) Midpoint between room entrance and room exit (in Dark Carnival boss rooms entrance & exit sit opposite!)
	local ex = exit_spot and exit_spot(hero) or nil
	if start_p and ex then
		local span = (ex - start_p):Length2D()
		if span >= 550 and span <= 6500 then
			local mid = Vector((start_p.x + ex.x) * 0.5, (start_p.y + ex.y) * 0.5, pos.z)
			local snapped = spot.snap_walkable(mid, 384)
			if snapped then
				run.boss_center_pt = snapped
				return snapped
			end
		end
	end
	-- 6) 16-ray open-interior projection away from previous backstage room to reach true arena center
	local origin_p = start_p or pos
	local prev_p = run.prev_room_pos
	local best_pt, best_sc = nil, 0
	for k = 0, 15 do
		local a = k * (math.pi / 8)
		local ux, uy = math.cos(a), math.sin(a)
		local clear_d = 0
		for dist_s = 120, 2200, 100 do
			local tp = Vector(origin_p.x + ux * dist_s, origin_p.y + uy * dist_s, pos.z)
			if GridNav.IsTraversable(tp) then
				clear_d = dist_s
			else
				break
			end
		end
		if clear_d >= 420 then
			local sc = clear_d
			if prev_p then
				local px, py = origin_p.x - prev_p.x, origin_p.y - prev_p.y
				local pl = math.sqrt(px * px + py * py)
				if pl > 50 then
					local dot = (ux * px + uy * py) / pl
					sc = sc + dot * 420
				end
			end
			if sc > best_sc then
				best_sc = sc
				local target_d = math.max(420, math.min(1050, clear_d * 0.55))
				best_pt = Vector(origin_p.x + ux * target_d, origin_p.y + uy * target_d, pos.z)
			end
		end
	end
	if best_pt then
		local snapped = spot.snap_walkable(best_pt, 256)
		if snapped then
			run.boss_center_pt = snapped
			return snapped
		end
	end
	if run.safe and (run.safe - pos):Length2D() < 3200 and GridNav.IsTraversable(run.safe) then
		return run.safe
	end
	-- 7) Nothing worked (fresh room, Nav not built yet, fog): step straight INTO the room along the
	--    entry direction (stage_start minus previous room). Being inside the arena is what triggers the
	--    boss spawn; standing at the door waiting for Nav to build is exactly the AFK we keep seeing.
	if start_p and prev_p then
		local ax, ay = start_p.x - prev_p.x, start_p.y - prev_p.y
		local al = math.sqrt(ax * ax + ay * ay)
		if al > 1 then
			return Vector(start_p.x + ax / al * 750, start_p.y + ay / al * 750, start_p.z)
		end
	end
	if start_p then
		return Vector(start_p.x, start_p.y, start_p.z)
	end
	log("arena_center: no reference point available (nav missing & no entry history)")
	return nil
end

local function spot_cost(x, y, units, margin, focus, range, want)
	-- telegraphed spells the Dodger is tracking: never pick a spot inside one
	local c = (shared.danger_at and shared.danger_at(x, y) * 6 or 0) + spot.outside_penalty(x, y)
	local stand = run and run.standoff
	local m = margin or 0
	for i = 1, #units do
		local u = units[i]
		local dx, dy = x - u.x, y - u.y
		local d2 = dx * dx + dy * dy
		local rm = u.reach + m
		local need_d = d2 < 810000 or d2 < rm * rm
		if need_d then
			local d = math.sqrt(d2)
			local depth = rm - d
			if depth > 0 then c = c + u.threat * depth / 100 end
			-- a mild push away from crowds in general, so the hero drifts toward open ground
			if d < 900 then c = c + u.threat * 0.08 * (900 - d) / 900 end
			-- ranged heroes: deep stand-off bonus vs melee while still able to hit from afar (bug #5)
			if stand and not u.ranged and d > rm + 140 then
				local extra = (d - rm - 140) / 420
				if extra > 1.6 then extra = 1.6 end
				c = c - u.threat * 0.05 * extra
			end
		elseif stand and not u.ranged then
			local cap_d = rm + 812 -- rm + 140 + 420 * 1.6
			if d2 >= cap_d * cap_d then
				c = c - u.threat * 0.08
			else
				local d = math.sqrt(d2)
				if d > rm + 140 then
					c = c - u.threat * 0.05 * ((d - rm - 140) / 420)
				end
			end
		end
	end
	if focus then
		local gap = fight.dist(x, y, focus.x, focus.y) - range
		if gap > 0 then c = c + want * gap / 150 end
	end
	return c
end

-- Ground known to be open: every cell a mob or the hero has stood on. The nav grid doesn't see
-- arena walls, so ground nobody has walked yet may be one.
local CELL = 128
local function cell_key(x, y) return math.floor(x / CELL) * 65536 + math.floor(y / CELL) end
local function known_ground(x, y)
	local g = run.ground
	return g ~= nil and g[cell_key(x, y)] == true
end
local function mark_ground(hero)
	local g = run.ground
	if not g then g = {} run.ground = g end
	local p = Entity.GetAbsOrigin(hero)
	g[cell_key(p.x, p.y)] = true
	for _, u in ipairs(fight.enemies(hero, p, 2000)) do g[cell_key(u.x, u.y)] = true end
end

-- Walls learned by walking into them (fences and props the nav grid doesn't have), within 70.
local function learned_wall(x, y, now_t)
	local walls = run.walls
	if not walls then return false end
	local t = now_t or now()
	for _, w in ipairs(walls) do
		local dx, dy = w.x - x, w.y - y
		if dx * dx + dy * dy < 4900 and t < w.until_t then return true end
	end
	return false
end

local function blocked(x, y, z, now_t)
	return not plates.grid_ok(x, y, z) or learned_wall(x, y, now_t)
end

-- how bad it is to keep going one way: enemies further down that line and walls in it
local function lane_cost(hx, hy, z, angle, units, pushing, dx_in, dy_in, now_t)
	local dx = dx_in or math.cos(angle)
	local dy = dy_in or math.sin(angle)
	local c = 0
	-- first wall down the lane: close ahead is a dead end, far off only a bit worse
	for d = 64, 900, 64 do
		if blocked(hx + dx * d, hy + dy * d, z, now_t) then
			c = c + (d < 300 and 8 or d < 550 and 4 or 2)
			break
		end
	end
	if not known_ground(hx + dx * 250, hy + dy * 250) then
		c = c + (pushing and 0.25 or 2)
	end
	if not known_ground(hx + dx * 500, hy + dy * 500) then
		c = c + (pushing and 0.15 or 1)
	end
	local ax, ay = hx + dx * 500, hy + dy * 500
	local bx, by = hx + dx * 900, hy + dy * 900
	for i = 1, #units do
		local u = units[i]
		local adx, ady = ax - u.x, ay - u.y
		if adx * adx + ady * ady < 122500 then c = c + u.threat end
		local bdx, bdy = bx - u.x, by - u.y
		if bdx * bdx + bdy * bdy < 160000 then c = c + u.threat * 0.5 end
	end
	return c
end

-- how cornered a spot is: walls around it at two distances
local OPEN_DIRS = {}
for i = 0, 7 do OPEN_DIRS[#OPEN_DIRS + 1] = {math.cos(i * math.pi / 4), math.sin(i * math.pi / 4)} end
local function closed_cost(x, y, z, pushing, now_t)
	local c = 0
	local u_near = pushing and 0.05 or 0.3
	local u_far = pushing and 0.02 or 0.1
	for _, d in ipairs(OPEN_DIRS) do
		local ax, ay, bx, by = x + d[1] * 350, y + d[2] * 350, x + d[1] * 700, y + d[2] * 700
		if blocked(ax, ay, z, now_t) then c = c + 0.6
		elseif not known_ground(ax, ay) then c = c + u_near
		elseif blocked(bx, by, z, now_t) then c = c + 0.25
		elseif not known_ground(bx, by) then c = c + u_far end
	end
	return c
end

-- spots a move ran into without getting anywhere: ledges and thin walls the grid check misses
local function near_wall(x, y, fx, fy, now_t)
	local walls = run.walls
	if not walls then return false end
	local t = now_t or now()
	local sx, sy = x - fx, y - fy
	local len2 = math.max(1, sx * sx + sy * sy)
	for _, w in ipairs(walls) do
		if t < w.until_t then
			-- distance from the wall point to the segment we'd walk (72u avoids sealing tight corridors)
			local k = math.max(0, math.min(1, ((w.x - fx) * sx + (w.y - fy) * sy) / len2))
			local ddx, ddy = (fx + sx * k) - w.x, (fy + sy * k) - w.y
			if ddx * ddx + ddy * ddy < 5184 then return true end
		end
	end
	return false
end

-- every 40 units along the way: a blocked strip can be a single 64 cell wide
local function walkable(x, y, z, fx, fy, now_t)
	local ddx, ddy = x - fx, y - fy
	local d = math.sqrt(ddx * ddx + ddy * ddy)
	local steps = math.max(1, math.ceil(d / 40))
	local inv = 1 / steps
	for i = 1, steps do
		local k = i * inv
		local px, py = fx + ddx * k, fy + ddy * k
		if not plates.traversable_xyz(px, py, z, 62) then return false end
	end
	return not near_wall(x, y, fx, fy, now_t)
end

-- buffs that turn each attack into area damage (Flak Cannon): worth taking hits to keep swinging
local AOE_ATTACK_BUFFS = {"flak"}
local function attack_buff_up(hero)
	local t = now()
	if run.buff_check and t < run.buff_check.until_t then return run.buff_check.up end
	local up = false
	for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
		local name = Modifier.GetName(m) or ""
		for _, part in ipairs(AOE_ATTACK_BUFFS) do
			if name:find(part, 1, true) then up = true break end
		end
		if up then break end
	end
	run.buff_check = {up = up, until_t = t + 0.25}
	return up
end

-- seconds between attacks and the wind-up before the hit leaves; the engine gives 0 for a
-- moment after respawn, hence the fallbacks
local function attack_interval(hero)
	local v = NPC.GetSecondsPerAttack(hero, false)
	if v > 0.2 then return v end
	local aps = NPC.GetAttacksPerSecond(hero, false)
	if aps > 0 then return 1 / aps end
	return 1.6
end

local function attack_point(hero)
	local v = NPC.GetAttackAnimPoint(hero)
	if v > 0 and v < 1.5 then return v end
	return 0.35
end

local function face_time(hero, target)
	local v = NPC.GetTimeToFace(hero, target)
	if v >= 0 and v < 2 then return v end
	return 0.15
end

-- what to shoot in reach: heroes (FFA), then ranged, then same-lane enemies that die soonest
local function target_in_range(hero, units, hx, hy, range, z)
	local dmg = math.max(1, (NPC.GetMinDamage(hero) or 0) + (NPC.GetBonusDamage(hero) or 0))
	local ranged = NPC.IsRanged(hero)
	local origin = z and Vector(hx, hy, z) or nil
	local want_boss = wants("DefeatBoss")
	local focus_npc = run.focus
	local has_real = false
	for i = 1, #units do
		local u = units[i]
		if u.visible ~= false and not u.decoy then has_real = true break end
	end
	local best, best_score
	for i = 1, #units do
		local u = units[i]
		if u.visible ~= false and not (has_real and u.decoy) then
			local dx, dy = hx - u.x, hy - u.y
			local lim = range + (u.hull or 24)
			local d2 = dx * dx + dy * dy
			if d2 <= lim * lim then
				local d = math.sqrt(d2)
				-- Optimistic score (assuming clear LOS): skip expensive clear_line raycast if it can't beat best!
				local score = math.min(5, u.hp / dmg) + d / 300
				if u.ranged then score = score - 2 end
				local bossish = u.hero or fight.is_boss_target(u)
				if want_boss and bossish then
					-- Final/boss rooms: captains and the boss are equal priority — hit whoever
					-- is physically closer. Normal monsters stay behind them.
					score = d
				elseif want_boss then
					score = 1000 + d
				else
					-- Outside boss rooms: captains and above first, captains outrank bosses.
					if u.hero then
						score = score - 12
					elseif u.big and spot.is_boss_unit(u.name, u.npc) then
						score = score - 9.5
					end
				end
				if focus_npc == u.npc then score = score - 0.5 end
				if not best or score < best_score then
					local los = (not origin) or d <= 185 or clear_line(origin, Vector(u.x, u.y, u.z or z))
					if ranged or los then
						if not los then score = score + 1.8 end
						if not best or score < best_score then best, best_score = u, score end
					end
				end
			end
		end
	end
	return best
end

-- directions a move just went nowhere in, avoided for two seconds
local function stuck_cost(hx, hy, x, y, now_t)
	local dirs = run.stuck_dirs
	if not dirs then return 0 end
	local a, t, c = math.atan(y - hy, x - hx), now_t or now(), 0
	for _, d in ipairs(dirs) do
		if t < d.until_t and math.abs(math.atan(math.sin(a - d.a), math.cos(a - d.a))) < math.rad(45) then c = c + 4 end
	end
	return c
end

-- Best spot to step to, scored on enemy reach, open lanes and distance to `goal`. Also returns
-- the costs of staying and going.
local function best_spot(hx, hy, z, units, margin, goal, pull)
	local t = now()
	local pushing = goal ~= nil and (pull or 0) >= 0.8
	local unknown_pen = pushing and 0.08 or 0.6
	local has_goal = goal ~= nil
	local gx, gy = has_goal and goal.x or 0, has_goal and goal.y or 0
	local gscale = has_goal and ((pull or 0) / 150) or 0
	-- Pre-filter to units within 1650u of hero once: units farther away cannot change spot_cost/lane_cost deltas
	local near_u = units
	if #units > 16 then
		near_u = {}
		local lim2 = 1650 * 1650
		for i = 1, #units do
			local u = units[i]
			local ux, uy = u.x - hx, u.y - hy
			if ux * ux + uy * uy <= lim2 then near_u[#near_u + 1] = u end
		end
	end
	local n_ring = #RING
	local rcos, rsin = RING.cos, RING.sin
	local lanes, lane_sum = {}, 0
	for i = 1, n_ring do
		lanes[i] = lane_cost(hx, hy, z, RING[i], near_u, pushing, rcos[i], rsin[i], t)
		lane_sum = lane_sum + lanes[i]
	end
	local LANE = 0.25
	local here_gc = has_goal and (gscale * fight.dist(hx, hy, gx, gy)) or 0
	local here = spot_cost(hx, hy, near_u, margin, nil, 0, 0) + LANE * lane_sum / n_ring + here_gc + closed_cost(hx, hy, z, pushing, t)
	local best_x, best_y, best_c = hx, hy, here
	-- best place to go even when staying looks as good: evading can't stand still
	local move_x, move_y, move_c
	-- three rings along each ray: if the inner ring hits a wall/tree, skip the outer rings on the same ray!
	local radii = {170, 340, 520}
	for i = 1, n_ring do
		local ca, sa = rcos[i], rsin[i]
		local lcost = LANE * lanes[i]
		local px, py = hx, hy
		for ri = 1, 3 do
			local r = radii[ri]
			local x, y = hx + ca * r, hy + sa * r
			if not walkable(x, y, z, px, py, t) then break end
			px, py = x, y
			local gc = has_goal and (gscale * fight.dist(x, y, gx, gy)) or 0
			local c = spot_cost(x, y, near_u, margin, nil, 0, 0) + r / 600 + lcost + gc + stuck_cost(hx, hy, x, y, t)
				+ closed_cost(x, y, z, pushing, t) + (known_ground(x, y) and 0 or unknown_pen)
			if c < best_c then best_x, best_y, best_c = x, y, c end
			if not move_c or c < move_c then move_x, move_y, move_c = x, y, c end
		end
	end
	-- the spot we're already heading to keeps a small edge, so the hero doesn't zigzag
	-- (skip hysteresis when strongly pushing a goal if the cached spot pulls backwards!)
	local spot = run.spot
	if spot and t < spot.until_t and fight.dist(hx, hy, spot.x, spot.y) > 60 and walkable(spot.x, spot.y, z, hx, hy, t) then
		local pulls_back = has_goal and (pull or 0) >= 2.2
			and fight.dist(spot.x, spot.y, gx, gy) > fight.dist(hx, hy, gx, gy) + 40
		if not pulls_back then
			local a = math.atan(spot.y - hy, spot.x - hx)
			local gc = has_goal and (gscale * fight.dist(spot.x, spot.y, gx, gy)) or 0
			local c = spot_cost(spot.x, spot.y, near_u, margin, nil, 0, 0) + LANE * lane_cost(hx, hy, z, a, near_u, pushing, nil, nil, t) + gc
				+ stuck_cost(hx, hy, spot.x, spot.y, t) + closed_cost(spot.x, spot.y, z, pushing, t)
			if c <= best_c + 0.25 then best_x, best_y, best_c = spot.x, spot.y, c end
		end
	end
	return best_x, best_y, here, best_c, move_x, move_y
end

local function combat_step(hero, units, goal, pull, anchor, goal_final, exit_rush)
	local t = now()
	local pos = Entity.GetAbsOrigin(hero)
	local hx, hy = pos.x, pos.y
	-- King of Puppets safe circle: the dark outside it drains/kills, so step INTO it the moment it
	-- appears - before swinging, kiting or spells. The built-in Dodger only saves against telegraphs;
	-- crossing the open darkness is on us. (user: walk to the circle as soon as it appears)
	if not exit_rush and spot.active and spot.best and ui.spotlight and ui.spotlight:Get()
		and not spot.point_inside(hx, hy, 40) then
		local dest = spot.safe_point_in(spot.best, hx, hy, pos.z, t)
		if dest and (dest - pos):Length2D() > 55 then
			set_task("spotlight_in")
			run.swing = nil
			run.spot = nil
			local dv = Vector(dest.x, dest.y, pos.z)
			order(ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, dv)
			run.last_move = {pos = dv, attack = false, until_t = t + 1}
			return true
		end
	end
	local hp = hp_frac(hero)
	local ranged = NPC.IsRanged(hero)
	run.standoff = ranged
	local range = (NPC.GetAttackRange(hero) or 150) + (NPC.GetAttackRangeBonus(hero) or 0) + (NPC.GetHullRadius(hero) or 24)
	size_up(units, hero)
	set_task(exit_rush and "backstage" or (goal and "to_exit" or "fight"))
	-- the Dodger leans its escapes this way, so a hazard on the way doesn't send us back and forth
	local steer_goal = goal or (anchor and (pull or 0) >= 0.75 and anchor) or nil
	if steer_goal then shared.goal = {x = steer_goal.x, y = steer_goal.y, until_t = t + 2} end
	if not goal then run.goal_stuck = nil end

	-- a move that has had time to get somewhere and didn't: remember that way as temporarily shut
	-- (skip while yielding to external/internal dodger so dodge pauses never paint fake walls!)
	if t < (shared.dodge_until or 0) + 0.8 then run.mv = nil end
	local mv = run.mv
	if mv and t - mv.t > 0.65 then
		if fight.dist(hx, hy, mv.x, mv.y) < 45 and not NPC.IsStunned(hero) then
			local cx, cy = hx + math.cos(mv.a) * 90, hy + math.sin(mv.a) * 90
			local bodies = false
			for _, u in ipairs(units) do
				if fight.dist(cx, cy, u.x, u.y) < 160 then bodies = true break end
			end
			local dirs = {}
			for _, d in ipairs(run.stuck_dirs or {}) do
				if t < d.until_t then dirs[#dirs + 1] = d end
			end
			dirs[#dirs + 1] = {a = mv.a, until_t = t + (bodies and 2.5 or 6)}
			run.stuck_dirs = dirs
			local walls = {}
			for _, w in ipairs(run.walls or {}) do
				if t < w.until_t and #walls < 80 then walls[#walls + 1] = w end
			end
			local keep = t + (bodies and 10 or 45)
			walls[#walls + 1] = {x = cx, y = cy, until_t = keep}
			if not bodies then
				-- mark a 3-cell arc across the building/wall face (35s TTL) so micro-steps don't walk right back into the same wall
				learn_wall_cell(cx, cy, 35)
				learn_wall_cell(hx + math.cos(mv.a + 0.52) * 85, hy + math.sin(mv.a + 0.52) * 85, 30)
				learn_wall_cell(hx + math.cos(mv.a - 0.52) * 85, hy + math.sin(mv.a - 0.52) * 85, 30)
			end
			run.walls = walls
			run.spot = nil
			log("stuck going", string.format("%.0f%s", math.deg(mv.a), bodies and " (bodies)" or " (wall)"))
		end
		run.mv = nil
	end

	local target = target_in_range(hero, units, hx, hy, range, pos.z)
	local nearest = fight.nearest(hx, hy, units)
	-- Surrounded by normal monsters: clear the ones already hitting us instead of walking
	-- through their bodies to a boss. A captain in range still keeps priority.
	if not (target and target.hero) then
		local close_creep, close_n = nil, 0
		for _, u in ipairs(units) do
			if fight.is_monster(u) then
				local d = fight.dist(hx, hy, u.x, u.y)
				if d <= 360 then
					close_n = close_n + 1
					if not close_creep or (u.hp or 0) < (close_creep.hp or 0) then close_creep = u end
				end
			end
		end
		if close_n >= 3 and close_creep then target = close_creep end
	end
	local focus = target or nearest
	run.focus = focus and focus.npc
	-- spells and items aim at the same target the right-click goes to
	if focus then run.last_move = run.last_move or {} run.last_move.attack_target = focus.npc end
	sustain(hero)
	-- Assess close pressure before casting so kiting casters fire quick spells on the run without stopping dead in melee
	local close_melee = 0
	for _, u in ipairs(units) do
		if not u.ranged and fight.dist(hx, hy, u.x, u.y) < u.reach + 95 then close_melee = close_melee + u.threat end
	end
	local kiting_now = exit_rush or hp < 0.64 or close_melee > engage_limit(hero, hp) * 0.78 or t < (shared.kiting_until or 0)
	local cast_max_cp = exit_rush and 0.22 or ((kiting_now and close_melee >= 2.5 and hp < 0.50) and 0.28 or nil)
	if fight_step(hero, units, kiting_now, true, {kiting = kiting_now, max_cp = cast_max_cp}) then return true end

	-- Hero-specific attack positioning (e.g. Kunkka's Tidebringer cleave cone).
	if not exit_rush and shared.hero_attack_steps then
		for _, hs in ipairs(shared.hero_attack_steps) do
			if hs.match(hero) and hs.step(hero, units, target or nearest) then return true end
		end
	end

	-- the swing, read from the hero's own attack animations (+ Umbrella's ZHelpers wind-up tracker when present)
	local spa, point = attack_interval(hero), attack_point(hero)
	local anim, swing = run.anim, run.swing
	local swinging = anim and t < anim.t + anim.point + 0.03
	if not swinging and type(ZHelpers) == "table" and type(ZHelpers.get_attack_phase_left_time) == "function" then
		local ok_zh, left = pcall(ZHelpers.get_attack_phase_left_time, hero)
		if ok_zh and type(left) == "number" and left > 0 and left < 1.5 then
			swinging = true
		end
	end
	local pending = swing and swing.in_range and (not anim or anim.t < swing.t) and t < swing.release
	if (swinging or pending) and hp > 0.2 then return true end
	local ready = not anim or t >= anim.t + spa - 0.05

	-- Gauge pack strength: weak 1-4 hit waves, early stages, and linear corridor rooms should be
	-- cleared boldly instead of panicking backwards with swings=0.
	local left = phase_left()
	local limit = engage_limit(hero, hp)
	local hlvl = NPC.GetCurrentLevel(hero) or 1
	local bold = 1.04 -- unified balanced combat tuning (survival-first)
	local has_sustain = (NPC.GetItem(hero, "item_bloodstone", true) ~= nil)
		or (NPC.GetItem(hero, "item_satanic", true) ~= nil)
		or (NPC.GetItem(hero, "item_voodoo_mask", true) ~= nil)
		or (NPC.GetItem(hero, "item_morbid_mask", true) ~= nil)
		or (NPC.GetItem(hero, "item_vladmir", true) ~= nil)
		or (NPC.GetItem(hero, "item_eternal_shroud", true) ~= nil)
		or (NPC.GetItem(hero, "item_crimson_guard", true) ~= nil)
	-- Boss aggression is gated by HP now: below 50% the bot stops "pumping DPS down" and fights like a
	-- normal low-HP hero (kites out, shields, retreats) instead of trading itself into the boss/add pack.
	-- (User report: way too aggressive on bosses at low hp.)
	local boss_tgt = nil
	for _, u in ipairs(units) do if u.big and spot.is_boss_unit(u.name, u.npc) then boss_tgt = u; break end end
	-- Any real boss in the pack == boss fight, no matter what the objective tracker says (Tide/Morph/finale).
	-- HP no longer switches the mode off — below 50% we stop trading DPS ONLY via evade/pinch, never via a silent orbit.
	local boss_fight_mode = (wants("DefeatBoss") or spot.boss ~= nil or boss_tgt ~= nil) and not run.survive_boss and not exit_rush
	-- Anchor Umbrella's built-in Dodger toward the boss during boss fights so it dodges tightly around the boss instead of fleeing across the map!
	if boss_fight_mode and boss_tgt and not steer_goal then
		shared.goal = {x = boss_tgt.x, y = boss_tgt.y, until_t = t + 1.5}
	end
	local corridor_push = (not boss_fight_mode) and (left == nil) and (goal ~= nil) and hp >= 0.58
	local melee_near, htk_sum, htk_n, close_big, creep_n = 0, 0, 0, 0, 0
	for _, u in ipairs(units) do
		local ud = fight.dist(hx, hy, u.x, u.y)
		if ud < 720 then
			if not u.ranged and ud < 640 then
				melee_near = melee_near + u.threat * (ud > 360 and 0.45 or 1.0)
			end
			if fight.is_captain_or_above(u) and ud < 460 then close_big = close_big + 1 end
			if fight.is_monster(u) then
				if ud < 560 then creep_n = creep_n + 1 end
				if u.hits_to_kill then
					htk_sum = htk_sum + math.min(u.hits_to_kill, 20)
					htk_n = htk_n + 1
				end
			end
		end
	end
	local avg_htk = htk_n > 0 and (htk_sum / htk_n) or 9
	-- Creep pack analysis before we decide how bold to be: count bodies and compare their burst
	-- against our budget. A swarm of 1-hit mobs is just as dangerous as fewer beefy ones.
	local round_n = shared.round_num
	local early_stage = (round_n == nil) or (round_n <= 4)
	local pack_over = melee_near > limit * 2.05
		or (creep_n >= 9 and melee_near > limit * 1.35 and hp < 0.85)
	local easy_pack = (not boss_fight_mode) and close_big == 0 and hp >= 0.62 and not pack_over
		and (avg_htk <= 3.8 or (hlvl <= 10 and hp >= 0.62) or (corridor_push and hp >= 0.64 and avg_htk <= 6.5)
			-- first stages: walk through weak creep packs instead of orbiting them
			or (early_stage and avg_htk <= 6.0 and creep_n >= 2))

	-- who is about to hit us: melee in reach plus a berth that grows as health drops
	local buffer
	if ranged then
		if easy_pack then
			buffer = 22 + 95 * (1 - hp)
		elseif hp >= 0.72 then
			buffer = 38 + 160 * (1 - hp)
		else
			buffer = 60 + 220 * (1 - hp)
		end
	elseif hp < 0.3 then
		buffer = 140
	end
	if buffer then buffer = buffer + 35 end
	-- melee that can hit us this instant, whatever the buffer
	local adjacent = 0
	for _, u in ipairs(units) do
		if not u.ranged and fight.dist(hx, hy, u.x, u.y) < u.reach + 30 then adjacent = adjacent + u.threat end
	end
	-- melee tanks (Axe, Largo, Timbersaw) stand in the pack once they have the health for it
	local tank = not ranged and Entity.GetMaxHealth(hero) >= 1400
	local runs = not tank or hp < 0.35
	-- a frail melee hero fights at the edge of a pack once hurt, not in the middle
	if not ranged and not tank and hp < 0.52 and not easy_pack and melee_near > limit * 1.8 * bold then
		buffer = math.max(buffer or 0, 85)
	end
	-- running is the last resort: never panic-EVADE at high HP when nothing is actually hugging us!
	local late_crowd = (not boss_fight_mode) and (not easy_pack) and left ~= nil and left < 16
		and hp < 0.76 and melee_near > limit * 2.1 * bold
	local overwhelm = melee_near > limit * (boss_fight_mode and 5.4 or 3.8) * bold
		and (hp < 0.76 or adjacent >= limit * 0.85)
	local evade = (runs and (overwhelm or late_crowd)) or run.survive_boss
	if evade then buffer = math.max(buffer or 0, 180 + 150 * (1 - hp)) end
	-- Pinched: several bodies already on top of us at mid/low HP — widen the berth and commit to
	-- breaking out instead of continuing to stand in the pack getting trampled.
	local pinched = (adjacent >= 1.4 and hp < 0.58) or (adjacent >= 2.1 and hp < 0.76) or (close_melee > limit * 1.05 and hp < 0.30)
	if pinched then
		buffer = math.max(buffer or 0, 235 + 165 * (1 - hp))
		shared.kiting_until = t + 0.5
	end
	-- Once the exit gate is OPEN (exit_rush) or almost open, shrink kite buffer so we push through small crowds
	if exit_rush and buffer then
		-- Never shrink the berth at low HP to "push through" the crowd (that got the hero killed at open gates)
		if hp < 0.30 then
			buffer = buffer * 1.15
		else
			buffer = buffer * (hp > 0.45 and 0.48 or 0.68)
		end
	elseif boss_fight_mode and buffer then
		-- Stay glued to the boss while healthy, widen berth below 45% HP so we never trade into a one-shot
		buffer = buffer * ((hp < 0.45) and 0.88 or 0.76)
	elseif corridor_push and buffer and hp >= 0.58 then
		buffer = buffer * 0.65
	end
	local threatened = 0
	if buffer then
		for _, u in ipairs(units) do
			local d = fight.dist(hx, hy, u.x, u.y)
			local big_pad = (u.big and (boss_fight_mode and hp >= 0.40 and 20 or 80) or 0)
			if not u.ranged and d < u.reach + buffer + big_pad then
				threatened = threatened + u.threat
			elseif ranged and (u.caster or u.threat >= 2) and d < u.reach then
				-- hard hitters with long reach; ranged only, melee can't outrange a caster
				threatened = threatened + u.threat * 0.5
			end
		end
	end
	-- Big Top Brawl FFA + boss arena: hold the pocket and pump damage while healthy (>=45% HP) — no orbiting
	local pump = (fight.brawl and hp >= 0.55)
		or (boss_fight_mode and hp >= 0.45)
	local pump_target = target
	if pump_target and pump_target.decoy and boss_tgt then pump_target = boss_tgt end
	if pump and pump_target and not evade and not pinched then
		set_task(fight.brawl and "arena" or "boss")
		order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, pump_target.npc)
		run.swing = {target = target.npc, t = t, in_range = true, release = t + 0.12 + face_time(hero, target.npc) + point + 0.05}
		run.last_shot = t
		run.spot, run.mv = nil, nil
		return true
	end
	run.dbg = string.format("n %d tgt %s near %.0f threat %.1f %s pack %d htk %.1f %s", #units,
		target and NPC.GetUnitName(target.npc):gsub("^npc_dota_", "") or "-",
		nearest and fight.dist(hx, hy, nearest.x, nearest.y) or 0, threatened, ready and "R" or "-",
		creep_n, avg_htk, pack_over and "OVER" or (early_stage and "early" or "late"))

	local function move(x, y, label)
		set_task(label)
		run.swing = nil
		-- progress is measured per heading: a new direction starts a new check
		local a = math.atan(y - hy, x - hx)
		local mv = run.mv
		if not (mv and math.abs(math.atan(math.sin(a - mv.a), math.cos(a - mv.a))) < math.rad(40)) then
			run.mv = {x = hx, y = hy, t = t, a = a}
		end
		run.spot = {x = x, y = y, until_t = t + 0.6}
		local dest = Vector(x, y, pos.z)
		local last = run.last_move
		if not (last and last.pos and not last.attack and (last.pos - dest):Length2D() < 60 and NPC.IsRunning(hero)) then
			order(ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, dest)
			run.last_move = {pos = dest, attack = false, until_t = t + 1, attack_target = focus and focus.npc}
		end
		return true
	end

	-- how much in reach we put up with before stepping away
	local allow_mul = easy_pack and 1.32
		or (boss_fight_mode and 2.2)
		or (hp >= 0.80 and 1.20)
		or (hp >= 0.45 and 0.96)
		or 0.82
	if has_sustain and hp >= 0.42 then allow_mul = allow_mul + 0.22 end
	local allowance = limit * allow_mul * bold
	-- just revived: the mode brings us back where we fell, in the same crowd, so get out first
	if t - (run.revived or -99) < 3 or evade then allowance = 0 end
	-- boxed in: bodies or walls on most sides, open some space while there still is some
	local blocked = 0
	local close_u = {}
	for i = 1, #units do
		local u = units[i]
		local ux, uy = u.x - hx, u.y - hy
		local lim = 240 + (u.hull or 24)
		if ux * ux + uy * uy < lim * lim then close_u[#close_u + 1] = u end
	end
	local rcos, rsin = RING.cos, RING.sin
	for i = 1, #RING do
		local px, py = hx + rcos[i] * 150, hy + rsin[i] * 150
		local shut = not plates.grid_ok(px, py, pos.z) or plates.tree_blocked_pt(px, py, 62)
		if not shut then
			for j = 1, #close_u do
				local u = close_u[j]
				local dx, dy = px - u.x, py - u.y
				local lim = 90 + (u.hull or 24)
				if dx * dx + dy * dy < lim * lim then shut = true break end
			end
		end
		if shut then blocked = blocked + 1 end
	end
	run.dbg = (run.dbg or "") .. string.format(" allow %.1f shut %d%s", allowance, blocked, evade and " EVADE" or "")

	-- Emergency break-off: at low HP with bodies stacking on top of us, stop trading and leave the
	-- pack NOW — ONLY toward goal when the lane is actually wide-clear & not wall-pinned/mob-walled
	-- (otherwise let breakout / evade find the open gap around fences instead of slamming back into the fence!).
	if hp < 0.35 and goal and (not evade or exit_rush) and blocked < 8
		and (threatened > allowance * 0.62 or blocked >= 5 or adjacent >= 2.3) then
		local bd = fight.dist(hx, hy, goal.x, goal.y)
		if bd > 140 then
			local gvec = Vector(goal.x, goal.y, pos.z)
			local ga = math.atan(goal.y - hy, goal.x - hx)
			if plates.clear_line_wide(pos, gvec, 22) and lane_cost(hx, hy, pos.z, ga, units, exit_rush) < 3.5 then
				run.spot = nil
				set_task(exit_rush and "backstage" or "to_exit")
				move_to(gvec, false)
				shared.kiting_until = t + 0.6
				return true
			end
		end
	end

	local function shoot()
		set_task(goal and "to_exit" or "fight")
		order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, target.npc)
		run.swing = {target = target.npc, t = t, in_range = true, release = t + 0.12 + face_time(hero, target.npc) + point + 0.05}
		run.last_shot = t
		run.spot = nil
		run.mv = nil
		return true
	end

	-- a pack closing in around us: go through the widest gap while there still is one
	local angles, pack = {}, 0
	for _, u in ipairs(units) do
		if not u.ranged and fight.dist(hx, hy, u.x, u.y) < 650 then
			angles[#angles + 1] = math.atan(u.y - hy, u.x - hx)
			pack = pack + u.threat
		end
	end
	if runs and pack > math.max(4, allowance * 2) and #angles >= 3 then
		table.sort(angles)
		local gap, mid = 0, 0
		for i, a in ipairs(angles) do
			local g = (angles[i % #angles + 1] - a) % (2 * math.pi)
			if g > gap then gap, mid = g, a + g / 2 end
		end
		-- less than about 200 degrees free: they're wrapping around
		if gap < math.rad(200) then
			local steer = goal or (anchor and (pull or 0) >= 0.45 and anchor) or nil
			local want = steer and math.atan(steer.y - hy, steer.x - hx)
			local dest_ref = goal_final or goal or anchor
			local d_now = dest_ref and fight.dist(hx, hy, dest_ref.x, dest_ref.y) or 0
			if exit_rush and want and dest_ref then
				-- Gate is OPEN: never break out 180 deg backwards away from the door!
				-- Pick the cleanest forward/flanking angle that still gets us closer to the open exit.
				local best, best_c
				local offs = hp > 0.30 and {0, -0.26, 0.26, -0.54, 0.54, -0.84, 0.84}
					or {0, -0.28, 0.28, -0.58, 0.58, -0.90, 0.90, -1.18, 1.18}
				for _, off in ipairs(offs) do
					local a = want + off
					local x, y = hx + math.cos(a) * 420, hy + math.sin(a) * 420
					local d_new = fight.dist(x, y, dest_ref.x, dest_ref.y)
					if walkable(x, y, pos.z, hx, hy) and (d_new < d_now - 30 or (hp <= 0.30 and d_new <= d_now + 60)) then
						local c = lane_cost(hx, hy, pos.z, a, units, true) + math.abs(off) * 1.9
							+ stuck_cost(hx, hy, x, y) + closed_cost(x, y, pos.z, true)
						if not best_c or c < best_c then best, best_c = {x = x, y = y}, c end
					end
				end
				if best then
					shared.kiting_until = t + 0.35
					run.dbg = run.dbg .. " exit-break"
					return move(best.x, best.y, "backstage")
				end
			else
				local want_w = goal and 1.15 or math.min(2.0, (pull or 0.4) * 0.95)
				local pre_gate_hold = (left ~= nil and left <= 14 and anchor ~= nil and d_now <= 950)
				local best, best_c
				for _, off in ipairs({0, -0.25, 0.25, -0.5, 0.5}) do
					if math.abs(off) < gap / 2 - 0.15 or off == 0 then
						local a = mid + off
						local x, y = hx + math.cos(a) * 450, hy + math.sin(a) * 450
						if walkable(x, y, pos.z, hx, hy) then
							local c = lane_cost(hx, hy, pos.z, a, units) + math.abs(off) + stuck_cost(hx, hy, x, y) + closed_cost(x, y, pos.z)
							if want then c = c + want_w * math.abs(math.atan(math.sin(a - want), math.cos(a - want))) end
							-- Last 14s before gate opens: discourage fleeing far away from the door
							if pre_gate_hold then
								local d_new = fight.dist(x, y, dest_ref.x, dest_ref.y)
								if d_new > 820 then c = c + (d_new - 820) / 140 end
							end
							if not best_c or c < best_c then best, best_c = {x = x, y = y}, c end
						end
					end
				end
				if best then
					shared.kiting_until = t + 0.4
					run.dbg = run.dbg .. string.format(" gap %.0f", math.deg(gap))
					return move(best.x, best.y, "breakout")
				end
			end
		end
	end

	-- shoot every time the attack is up, kite between shots (orb-walk instead of fleeing with swings=0!)
	if not exit_rush then
		if evade then
			if ready and target and adjacent == 0 and threatened <= math.max(1.5, limit * 0.25) then return shoot() end
		elseif ready and target and blocked < 9 and (threatened <= allowance or adjacent <= 2.2
			or easy_pack
			or (hp >= 0.56 and adjacent < limit * 0.65)
			or (hp > 0.3 and attack_buff_up(hero))) then return shoot() end
	end

	-- between shots, step away from more than we can take; boxed in, fight where we stand
	-- Ranged standoff: if a melee body stands closer than our attack range, step out to the berth
	-- instead of plinking at point-blank (user: "ranged attacks up close, not at full range").
	local hug = false
	if ranged then
		local reach_cap = range - (NPC.GetHullRadius(hero) or 24) - 150
		for _, u in ipairs(units) do
			if not u.ranged and fight.dist(hx, hy, u.x, u.y) < reach_cap then hug = true break end
		end
	end
	if hug and buffer then buffer = buffer + 80 end
	-- A lone small mob at high HP should not ping-pong us out of the pack: widen the allowance 1.5x.
	if #units == 1 and not units[1].big and not units[1].hero then allowance = allowance * 1.5 end
	if threatened > allowance then
		-- the dodger lets small spray through while we back off from a pack
		shared.kiting_until = t + 0.4
	end
	if threatened > allowance or (ranged and blocked >= 7 and threatened > 0) or (hug and threatened >= 1.2 and not exit_rush) then
		local boss_anchor = (boss_fight_mode and boss_tgt and not goal and not anchor) and Vector(boss_tgt.x, boss_tgt.y, pos.z) or nil
		local eff_goal = goal or anchor or boss_anchor
		local eff_pull = goal and pull or (anchor and pull or (boss_anchor and (hp >= 0.45 and 0.65 or 0.30) or 0.04))
		local x, y, here_c, best_c, mx, my = best_spot(hx, hy, pos.z, units, buffer, eff_goal, eff_pull)
		local hug_need = (hug and not evade) and 0.18 or nil
		if here_c - best_c > (hug_need or (evade and 0.25 or (pinched and 0.24 or (easy_pack and 0.85 or 0.45)))) then
			-- Never let kite/evade walk backwards AWAY from an open or about-to-open exit (fixes 1474u -> 3350u drift!)
			local retreat_from_exit = false
			local dest = goal_final or goal or anchor
			local pinned_low = (not exit_rush) and (blocked >= 6 or hp < 0.32)
			local guard_exit = (not pinned_low) and dest ~= nil and (
				(goal ~= nil and (exit_rush or (left ~= nil and left <= 18 and hp >= 0.20) or (corridor_push and easy_pack and hp >= 0.62)))
				or (goal == nil and left ~= nil and left <= 12 and hp >= 0.30)
			)
			if guard_exit then
				local d_now = fight.dist(hx, hy, dest.x, dest.y)
				local d_new = fight.dist(x, y, dest.x, dest.y)
				-- Gate is open: ANY retreat step that does not strictly close on the door is rejected (was +40 tolerance)
				local pad_d = exit_rush and -25 or 65
				if d_new > d_now + pad_d and (hp > 0.08 or d_now < 2200) then
					retreat_from_exit = true
				end
			end
			-- During a boss fight, never kite/drift far away from the boss (> 860u or range+420u) unless critically low HP (<25%)
			if not retreat_from_exit and boss_anchor and hp >= 0.25 then
				local max_boss_r = math.max(range + 420, 860)
				local d_b_now = fight.dist(hx, hy, boss_anchor.x, boss_anchor.y)
				local d_b_new = fight.dist(x, y, boss_anchor.x, boss_anchor.y)
				if d_b_new > max_boss_r and d_b_new > d_b_now + 60 then
					retreat_from_exit = true
				end
			end
			if not retreat_from_exit then
				return move(x, y, evade and "evade" or hp < 0.4 and "retreat" or "kite")
			end
		end
		-- pressed to a wall with the crowd on the other side: slide along it rather than wait there
		if evade and mx and not exit_rush and (blocked >= 6 or hp < 0.32 or not (goal and left ~= nil and left <= 18 and hp >= 0.20)) then
			return move(mx, my, "evade")
		end
	end
	if not exit_rush and ready and target then return shoot() end

	-- Gate open — or we are standing by the barrier with the door inside arm's reach:
	-- walk INTO it. No dithering micro-moves at the threshold (user report: stood oscillating at the door).
	-- exit_rush must not depend on HP: at <30% HP the bot used to keep kiting outside the open door.
	local dest_commit = goal_final or goal
	local d_commit = dest_commit and fight.dist(hx, hy, dest_commit.x, dest_commit.y) or math.huge
	if goal and (exit_rush or (hp >= 0.30 and not evade and d_commit <= 950)) then
		walk_to(goal_final or goal, false)
		return true
	end
	-- on the way out / pushing through a corridor with obstacles
	if goal then
		local dest_goal = goal_final or goal
		-- Finish any active wall/fence detour cleanly instead of letting best_spot pull us back into the wall!
		if not evade and run.walk_detour and t < run.walk_detour.until_t and (dest_goal - pos):Length2D() > 140 then
			set_task("to_exit")
			walk_to(dest_goal, false)
			return true
		end
		local gs = run.goal_stuck
		if not gs or fight.dist(hx, hy, gs.x, gs.y) > 85 or t < (shared.dodge_until or 0) + 0.5 then
			run.goal_stuck = {x = hx, y = hy, t = t, tries = 0}
			gs = run.goal_stuck
		elseif t - gs.t > 2.2 and not NPC.IsStunned(hero) and (dest_goal - pos):Length2D() > 260 then
			gs.x, gs.y, gs.t, gs.tries = hx, hy, t, (gs.tries or 0) + 1
			run.path, run.last_move, run.spot = nil, nil, nil
			-- body-blocked in a narrow lane: clear the closest visible enemy right in front of us
			local blocker, bd
			for _, u in ipairs(units) do
				local ud = fight.dist(hx, hy, u.x, u.y)
				if ud < 200 and u.visible ~= false and clear_line(pos, Vector(u.x, u.y, pos.z)) and (not bd or ud < bd) then
					blocker, bd = u, ud
				end
			end
			if blocker and ready then
				set_task("to_exit")
				order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, blocker.npc)
				run.swing = {target = blocker.npc, t = t, in_range = true, release = t + 0.12 + face_time(hero, blocker.npc) + point + 0.05}
				return true
			end
			if gs.tries >= 2 then
				local base_a = math.atan(goal.y - hy, goal.x - hx)
				local sign = (gs.tries % 2 == 0) and 1 or -1
				local detour_pt = nil
				for _, off in ipairs({sign * 1.2, -sign * 1.2, sign * 1.8}) do
					local sx, sy = hx + math.cos(base_a + off) * 260, hy + math.sin(base_a + off) * 260
					if walkable(sx, sy, pos.z, hx, hy) then
						detour_pt = plates.nudge_center(Vector(sx, sy, pos.z))
						break
					end
				end
				detour_pt = detour_pt or pick_skirt_detour(pos, dest_goal, sign)
				if detour_pt then
					detour_pt = plates.nudge_center(detour_pt)
					run.walk_detour = {goal = dest_goal, pt = detour_pt, side = sign, until_t = t + 1.9, chk_x = pos.x, chk_y = pos.y, chk_t = t}
					log("corridor unstuck sidestep", gs.tries)
					return move(detour_pt.x, detour_pt.y, "to_exit")
				end
			end
			set_task("to_exit")
			walk_to(dest_goal, true)
			return true
		end
		-- When not under real combat pressure, follow the smooth tree-aware route directly instead of
		-- letting best_spot yank the hero 340..520u sideways around trees/walls every other tick.
		if not evade and threatened <= allowance * 0.70 and (hp > 0.25 or (pull or 0) >= 1.5) and (dest_goal - pos):Length2D() > 140 then
			set_task("to_exit")
			walk_to(dest_goal, target == nil and #units > 0 and (pull or 0) < 1.8)
			return true
		end
		local x, y, here_c, best_c, mx, my = best_spot(hx, hy, pos.z, units, buffer or 0, goal, pull)
		-- Never micro-kite away from the exit: only accept the sideways step when it meaningfully reduces danger
		-- and does not push us back from the door
		local dest_keep = goal_final or goal
		local d_keep_now = fight.dist(hx, hy, dest_keep.x, dest_keep.y)
		local d_keep_new = fight.dist(x, y, dest_keep.x, dest_keep.y)
		if here_c - best_c > 0.30 and d_keep_new <= d_keep_now + 80 then return move(x, y, "to_exit") end
		-- Never freeze in a tight corridor when local rings are hedged by walls/mobs: follow A* instead
		if not evade and (hp > 0.25 or (pull or 0) >= 1.5) and (dest_goal - pos):Length2D() > 140 then
			set_task("to_exit")
			walk_to(dest_goal, target == nil and #units > 0 and (pull or 0) < 1.8)
			return true
		end
		if evade and mx then return move(mx, my, "evade") end
		return true
	end

	-- close in to just inside range: skip unreachable grandstand/behind-fence units when arena targets exist,
	-- prefer enemies in our own lane (clear_line), prioritize the boss during DefeatBoss
	local is_boss_stage = wants("DefeatBoss") or spot.boss ~= nil
	local chase_pool = spot.filter_reachable(pos, units, t)
	-- When the exit hold is urgent, do not chase targets away from the defended point:
	-- keep fighting what is actually near the hold and let ranged spells cover the rest.
	local hold_leash = anchor ~= nil and (pull or 0) >= 1.2
	local best_u, best_score
	for _, u in ipairs(chase_pool) do
		local hold_d = hold_leash and fight.dist(anchor.x, anchor.y, u.x, u.y) or 0
		if not hold_leash or hold_d <= 700 then
			local ud = fight.dist(hx, hy, u.x, u.y)
			local same_lane = ud <= 160 or clear_line(pos, Vector(u.x, u.y, pos.z))
			local sc = ud + (same_lane and 0 or 900)
			-- Teammate-revival coffin / tombstone marker: beating it revives a fallen ally but it is NEVER
			-- worth more than the live fight — hit the boss first (user report). Deprioritize hard.
			local un = NPC.GetUnitName(u.npc) or ""
			if un:find("coffin", 1, true) or un:find("casket", 1, true) or un:find("tombstone", 1, true)
				or un:find("crypt", 1, true) or un:find("revive", 1, true) or un:find("respawn", 1, true) then
				sc = sc + 2600
			end
			if u.decoy then sc = sc + 2600 end
			if is_boss_stage and u.big and spot.is_boss_unit(u.name, u.npc) then
				sc = sc - (same_lane and 1600 or 900)
			elseif is_boss_stage and u.big and same_lane then
				sc = sc - 550
			end
			if u.ranged and ud < 1000 and same_lane then sc = sc - 250 end
			if anchor and not u.ranged then
				sc = sc + 0.8 * math.max(0, fight.dist(anchor.x, anchor.y, u.x, u.y) - 900)
			end
			if not best_u or sc < best_score then best_u, best_score = u, sc end
		end
	end
	if hold_leash then
		nearest = best_u
		focus = best_u
		run.focus = best_u and best_u.npc or nil
	else
		nearest = best_u or nearest
	end
	-- Stay aggressive on bosses (even at 18-30% HP when nothing melee is hugging us)
	local min_chase_hp = (threatened == 0 and (ranged or is_boss_stage)) and (ranged and 0.18 or 0.24)
		or (is_boss_stage and not run.survive_boss and 0.32 or 0.42)
	if not target and nearest and hp >= min_chase_hp and not evade then
		-- Never walk outside an active Puppet King spotlight safe circle — instead hug the nearest safe edge toward the boss!
		if spot.active and not spot.point_inside(nearest.x, nearest.y, 44) then
			if spot.best then
				local edge = spot.safe_point_in(spot.best, nearest.x, nearest.y, pos.z, t)
				if edge and (edge - pos):Length2D() > 52 then
					return move(edge.x, edge.y, "spotlight_in")
				end
			end
			set_task("spotlight_in")
			return true
		end
		local d = fight.dist(hx, hy, nearest.x, nearest.y)
		local stop = math.max(0, range + (nearest.hull or 24) - 85)
		local nvec = Vector(nearest.x, nearest.y, nearest.z or pos.z)
		if d > stop + 30 then
			local f = (d - stop) / d
			local tx, ty = hx + (nearest.x - hx) * f, hy + (nearest.y - hy) * f
			local dest = Vector(tx, ty, nearest.z or pos.z)
			if spot.active and not spot.point_inside(tx, ty, 44) then
				if spot.best then
					local edge = spot.safe_point_in(spot.best, nearest.x, nearest.y, pos.z, t)
					if edge and (edge - pos):Length2D() > 52 then
						return move(edge.x, edge.y, "spotlight_in")
					end
				end
				set_task("spotlight_in")
				return true
			end
			if run.walk_detour and t < run.walk_detour.until_t then
				set_task("approach")
				walk_to(nvec, false)
				return true
			end
			local dir_blocked = false
			if run.stuck_dirs then
				local ga = math.atan(ty - hy, tx - hx)
				for _, sd in ipairs(run.stuck_dirs) do
					if t < sd.until_t and math.abs(math.atan(math.sin(ga - sd.a), math.cos(ga - sd.a))) < 0.72 then
						dir_blocked = true
						break
					end
				end
			end
			if stalled(pos, nvec, 3.0) then
				if #units > 1 then
					spot.mark_bad_target(nearest.npc, t, 8)
					return true
				end
				if dir_blocked then
					-- Blocked by a building/wall: skirt around it via walk_to instead of slamming straight through
					set_task("approach")
					walk_to(nvec, false)
					return true
				end
				-- Single enemy across a narrow slanted bridge: let engine pathfinder route directly
				run.walk_direct = {goal = nvec, until_t = t + 4.0}
				run.progress = nil
				set_task("approach")
				move_to(nvec, true)
				return true
			end
			if dir_blocked or not plates.clear_line_wide(pos, dest, 22) then
				-- Enemy is behind a building / around a corner / across a bridge: route around via A*/skirt instead of running into the wall
				set_task("approach")
				walk_to(nvec, false)
				return true
			end
			return move(tx, ty, "approach")
		elseif d <= range + (nearest.hull or 24) + 55 and nearest.visible ~= false and ready then
			-- Close on a narrow bridge where strict clear_line missed: attack directly instead of freezing
			set_task("fight")
			order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, nearest.npc)
			run.swing = {target = nearest.npc, t = t, in_range = true, release = t + 0.12 + face_time(hero, nearest.npc) + point + 0.05}
			return true
		end
	elseif not target and nearest and threatened == 0 and hp < min_chase_hp and not evade then
		-- Low-HP safety fallback (fixes 15s AFK freeze on Cogliacci at 3..14% HP when boss is ~2000u away!):
		-- 1) First rush any safe nearby healing cube / HP orb / bonus life (respecting active spotlight!)
		local hdrop, hinfo = nearest_pickup(hero, 2600, {fast = true, safe_only = true, heal_priority = true, heal_only = true, hp_thresh = 0.62, include_physical = true})
		if hdrop and hinfo and ((not spot.active) or spot.point_inside(hinfo.pos.x, hinfo.pos.y, 44)) then
			if plates.approach_pickup(hero, hdrop, hinfo, 3.2) then
				return true
			end
		end
		-- 2) If boss/enemy is way out of reach (> range + 260), hover closer at safe spell-cast orbit distance
		--    so we keep casting wards/spells/lifesteal instead of idling near the arena wall.
		if is_boss_stage then
			local d = fight.dist(hx, hy, nearest.x, nearest.y)
			local orbit = ranged and math.min(920, range + 220) or 560
			if d > orbit + 140 then
				local f = (d - orbit) / d
				local tx, ty = hx + (nearest.x - hx) * f, hy + (nearest.y - hy) * f
				if spot.active and not spot.point_inside(tx, ty, 44) then
					if spot.best then
						local edge = spot.safe_point_in(spot.best, nearest.x, nearest.y, pos.z, t)
						if edge and (edge - pos):Length2D() > 52 then
							return move(edge.x, edge.y, "spotlight_in")
						end
					end
					set_task("spotlight_in")
					return true
				end
				if clear_line(pos, Vector(tx, ty, pos.z)) then
					return move(tx, ty, "reposition")
				end
				set_task("reposition")
				walk_to(Vector(tx, ty, nearest.z or pos.z), false)
				return true
			end
		end
	end
	return true
end
--#endregion

local IMMEDIATE, NO_TARGET = 2048, 4
local function has_flag(flags, bit) return math.floor(flags / bit) % 2 == 1 end

-- A spell switched off on the Combo page is off for autoplay as well (bug #8: Sniper's
-- Assassinate kept auto-firing with the combo toggle and kill-stealer turned off).
local function spell_user_enabled(ab)
	local name = Ability.GetName(ab)
	if not name then return true end
	local ok, v = pcall(Config.ReadInt, "dc_combo", "spell:" .. name, 1)
	if not ok then return true end
	return v ~= 0
end

function fight_step(hero, units, on_the_move, no_attack, opts)
	local hx, hy = fight.origin(hero)
	local plan_entry = HERO_PLAN[hero_key(hero)]
	local is_caster = not (plan_entry and plan_entry.attacker)
	opts = opts or {}
	-- focus: heroes first (FFA), then whatever is closest
	local focus
	for _, u in ipairs(units) do
		if u.hero and (not focus or fight.dist(hx, hy, u.x, u.y) < fight.dist(hx, hy, focus.x, focus.y)) then focus = u end
	end
	if not focus and run.last_move and run.last_move.attack_target then
		for _, u in ipairs(units) do
			if u.npc == run.last_move.attack_target then focus = u end
		end
	end
	focus = focus or fight.nearest(hx, hy, units)
	local ctx = fight.context(hero, units, focus, TAG, ext.enabled())
	ctx.caster = is_caster
	ctx.kiting = opts.kiting == true or on_the_move == true
	ctx.max_cast_point = opts.max_cp
	-- Largo swaps to songs while the Rhapsody is up; basic skills hold their full cast point so movement never cancels them!
	local largo_state, largo_cp
	if hero_key(hero):lower():find("largo", 1, true) ~= nil and fight.largo_step then
		largo_state, largo_cp = fight.largo_step(hero, ctx)
		if largo_state == "basic" then
			run.next_order = now() + math.max(0.28, (largo_cp or 0.25) + 0.14)
			run.last_move = nil
			return true
		elseif largo_state == "song" then
			run.next_order = now() + 0.06
			return true
		end
	end
	local largo_in_song = (largo_state == "songmode")
	local hkl = hero_key(hero):lower()
	local is_invoker = hkl:find("invoker", 1, true) ~= nil
	local is_bex = hkl:find("bex", 1, true) ~= nil
	-- Invoker: full 10-spell dynamic brain (casts ready D/F spells, minimal-orb burst invokes, auto-orbs)
	-- CRITICAL: orbs & Invoke are instant 0-cast-point actions — NEVER return true on "invoke",
	-- so selfplay keeps kiting, dodging, moving, using items, and attacking without freezing!
	if is_invoker and fight.invoker_step then
		local inv_state, inv_cp = fight.invoker_step(hero, ctx)
		if inv_state == "cast" then
			run.next_order = now() + math.max(0.05, (inv_cp or 0.05) + 0.03)
			run.last_move = nil
			return true
		end
	end
	if ui.items:Get() then
		for _, item in ipairs(fight.items_in_order(hero, allowed_item)) do
			local spec, iname = fight.item_spec(item)
			local role = spec and spec.role
			local early = role == "heal" or role == "blink" or role == "toggle" or role == "buff" or role == "self" or role == "disable"
			-- On the move: allow all instant heals, defensive/speed buffs, self-casts, and zero-cast-point auras
			local move_ok = role == "heal" or role == "buff" or role == "self"
				or iname == "item_shivas_guard" or iname == "item_phase_boots" or iname == "item_blade_mail"
				or iname == "item_crimson_guard" or iname == "item_pipe"
			if role and early and (not on_the_move or move_ok) and fight.use_item(item, ctx) then
				log("item", iname)
				if on_the_move and move_ok then
					-- Zero-cast-point item: keep moving without halting for 0.1s!
					break
				end
				run.next_order = now() + 0.08
				return true
			end
		end
	end
	-- Bex & Bogg: exact combo brain (Eldritch Grasp -> Tendril -> Cosmic Horrors -> Howling Mass -> Shriek -> Engorge)
	if is_bex and fight.bex_step then
		local bex_state, bex_cp = fight.bex_step(hero, ctx)
		if bex_state == "cast" then
			run.next_order = now() + math.max(0.10, (bex_cp or 0.2) + 0.08)
			run.last_move = nil
			return true
		end
	end
	if not largo_in_song and not is_invoker and not is_bex then
	for _, ab in ipairs(fight.combo_order(hero)) do
		if spell_user_enabled(ab) and fight.cast_spell(ab, ctx) then
			local cp = Ability.GetCastPoint(ab, false) or Ability.GetCastPoint(ab, true) or 0
			local flags = Ability.GetBehavior(ab, false) or Ability.GetBehavior(ab, true) or 0
			local instant_nt = cp <= 0.03 and has_flag(flags, NO_TARGET)
			log("cast", Ability.GetName(ab), "units", #units, opts.kiting and "(kite)" or "")
			if instant_nt and (on_the_move or opts.kiting) then
				-- Instant no-target spell (Whirling Death, Phase/buffs, etc.): don't pause our kite movement!
				return false
			end
			run.next_order = now() + (on_the_move and math.max(0.05, cp + 0.06) or (cp + 0.12))
			run.last_move = nil
			return true
		end
	end
	end -- not largo_in_song

	if ui.items:Get() then
		for _, item in ipairs(fight.items_in_order(hero, allowed_item)) do
			local spec, iname = fight.item_spec(item)
			local role = spec and spec.role
			local is_instant_aoe = role == "heal" or role == "buff" or role == "self"
				or iname == "item_shivas_guard" or iname == "item_blade_mail"
				or iname == "item_crimson_guard" or iname == "item_pipe" or iname == "item_guardian_greaves"
				or iname == "item_veil_of_discord" or iname == "item_crellas_crozier"
			if role and (not on_the_move or is_instant_aoe) and fight.use_item(item, ctx) then
				log("item", iname)
				if on_the_move and is_instant_aoe then return false end
				run.next_order = now() + 0.08
				return true
			end
		end
	end
	if not largo_in_song and focus and not on_the_move and not no_attack then
		-- an attack order restarts the swing, so it only goes out for a new target or a hero gone idle
		local last = run.last_move
		local idle = not NPC.IsAttacking(hero) and not NPC.IsRunning(hero)
		if not (last and last.attack_target == focus.npc and (now() < last.until_t or not idle)) then
			order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, focus.npc)
			run.last_move = {attack_target = focus.npc, pos = Entity.GetAbsOrigin(focus.npc), until_t = now() + 3}
		end
		return true
	end
	return false
end

local function dodge_cast(hero)
	if not Entity.IsAlive(hero) then return end
	-- KotL / Bex: cancel active Illuminate or Shriek channel early when in danger, low HP, or no targets remain!
	if NPC.IsChannellingAbility(hero) then
		local pos_c = Entity.GetAbsOrigin(hero)
		if fight.kotl_check_release and fight.kotl_check_release(hero, fight.enemies(hero, pos_c, 500), TAG, ext.enabled(), shared.danger_at) then
			return
		end
		if fight.bex_check_shriek_stop and fight.bex_check_shriek_stop(hero, fight.enemies(hero, pos_c, 1050), TAG, ext.enabled(), shared.danger_at) then
			return
		end
	end
	if fight.busy(hero) then return end
	-- FINALE phase 3 (last seconds of the clock): no dodging orders, we go in
	if run.finale_commit_until and now() < run.finale_commit_until then return end
	-- Never stop to cast spells while R'shan is closing in! Pure movement toward the exit saves our life.
	local _, rpos_dc, rdist_dc = plates.find_roshan(hero)
	if rpos_dc and rdist_dc < 1200 then return end
	local pos = Entity.GetAbsOrigin(hero)
	local units = fight.enemies(hero, pos, 1200)
	if #units == 0 then return end
	local t = now()
	local hx, hy = pos.x, pos.y
	local hp = hp_frac(hero)
	local plan_entry = HERO_PLAN[hero_key(hero)]
	local is_caster = not (plan_entry and plan_entry.attacker)
	local ctx = fight.context(hero, units, fight.nearest(hx, hy, units), TAG, ext.enabled())
	ctx.caster = is_caster
	ctx.kiting = true
	ctx.dodge_only = true

	-- Let Largo keep strumming instant Rhapsody songs (heal/speed/dmg) while dodging!
	if hero_key(hero):lower():find("largo", 1, true) ~= nil and fight.largo_step then
		local ls = fight.largo_step(hero, ctx)
		if ls == "song" then return end
	end
	-- Invoker: panic Ghost Walk escape when critical HP & surrounded
	if hero_key(hero):lower():find("invoker", 1, true) ~= nil and fight.invoker_step then
		local inv_s = fight.invoker_step(hero, ctx)
		if inv_s then return end
	end

	-- 1) Always allow instant no-turn defensive, heal, buff, self, and AoE items while dodging
	if ui.items:Get() then
		for _, item in ipairs(fight.items_in_order(hero, allowed_item)) do
			local spec, iname = fight.item_spec(item)
			local role = spec and spec.role
			local dodge_ok = role == "heal" or role == "buff" or role == "self"
				or iname == "item_shivas_guard" or iname == "item_veil_of_discord" or iname == "item_crellas_crozier"
			if dodge_ok and fight.use_item(item, ctx) then
				log("item", iname, "while dodging")
				return
			end
		end
	end

	-- 2) Instant no-turn spells + saves / zero-delay self-buffs never break the dodge
	for _, ab in ipairs(fight.hero_spells(hero)) do
		if not spell_user_enabled(ab) then goto continue end
		local flags = Ability.GetBehavior(ab, false) or Ability.GetBehavior(ab, true) or 0
		local info = fight.spell_info(ab)
		local cp = Ability.GetCastPoint(ab, false) or Ability.GetCastPoint(ab, true) or 0
		local no_turn = has_flag(flags, NO_TARGET) and (has_flag(flags, IMMEDIATE) or cp <= 0.05)
		local self_quick = info and (info.kind == "save" or info.kind == "self") and cp <= 0.22
		if info and ((no_turn and (info.kind == "around" or info.kind == "buff" or info.kind == "toggle")) or self_quick) then
			if fight.cast_spell(ab, ctx) then
				log("cast", Ability.GetName(ab), "while dodging")
				return
			end
		end
		::continue::
	end

	-- 3) Quick kite-cast for casters (and fast spells <= 0.28s) under our internal dodger when NOT standing
	--    inside ground danger (avoid interrupting external Umbrella dodger mid-evasion where danger_at isn't populated).
	if not ext.enabled() and hp > 0.30 and t >= (run.next_fast_dodge_cast or 0) then
		local standing_danger = shared.danger_at and (shared.danger_at(hx, hy) or 0) or 0
		if standing_danger <= 0.1 then
			local adj = 0
			for _, u in ipairs(units) do
				local ar = NPC.GetAttackRange(u.npc) or 150
				local u_ranged = u.ranged ~= nil and u.ranged or (ar > 260)
				local u_reach = u.reach or (ar + (u.hull or 24))
				if not u_ranged and fight.dist(hx, hy, u.x, u.y) < u_reach + 45 then
					adj = adj + (u.threat or u.weight or 1)
				end
			end
			if adj <= (is_caster and 3.0 or 1.8) then
				ctx.max_cast_point = is_caster and 0.30 or 0.20
				for _, ab in ipairs(fight.hero_spells(hero)) do
					if spell_user_enabled(ab) and fight.cast_spell(ab, ctx) then
						run.next_fast_dodge_cast = t + 0.55
						log("cast", Ability.GetName(ab), "on the run")
						return
					end
				end
			end
		end
	end
end

-- sustain between fights, so the next pack starts on full health
function sustain(hero)
	-- Hero modules may have a proactive out-of-combat cast (Arc Warden's Runic Infusion).
	for _, hs in ipairs(shared.hero_idle_steps or {}) do
		if hs.match(hero) and hs.step(hero) then
			run.next_order = now() + 0.15
			return true
		end
	end
	local hkl = hero_key(hero):lower()
	if hkl:find("largo", 1, true) ~= nil and fight.largo_idle then
		if fight.largo_idle(hero, TAG, ext.enabled()) then
			run.next_order = now() + 0.08
			return true
		end
	elseif hkl:find("invoker", 1, true) ~= nil and fight.invoker_auto_orbs then
		fight.invoker_auto_orbs(hero, TAG, ext.enabled())
	end
	if not ui.items:Get() then return false end
	local ctx = fight.context(hero, {}, nil, TAG, ext.enabled())
	for _, item in ipairs(fight.items_in_order(hero, allowed_item)) do
		local spec, iname = fight.item_spec(item)
		if spec and spec.role == "heal" and fight.use_item(item, ctx) then
			log("sustain", iname)
			run.next_order = now() + 0.15
			return true
		end
	end
	return false
end
--#endregion

--#region Optional objectives
-- They spawn 15 s into a Survive stage. Each kind is read from its own units; all give up when
-- the stage clock is nearly out.
local OPT = "npc_dota_dark_carnival_"

local function alive_named(name)
	local out = {}
	for _, npc in ipairs(fight.world()) do
		if Entity.IsAlive(npc) and not Entity.IsDormant(npc) and NPC.GetUnitName(npc) == name then out[#out + 1] = npc end
	end
	return out
end

local function closest(hero, list, skip)
	local pos = Entity.GetAbsOrigin(hero)
	local best, pick = math.huge, nil
	for _, npc in ipairs(list) do
		if not (skip and skip(npc)) then
			local d = (Entity.GetAbsOrigin(npc) - pos):Length2D()
			if d < best then best, pick = d, npc end
		end
	end
	return pick, best
end

-- another friendly hero (EXCLUDING our own hero!) is already standing on this objective
local function held(npc, radius, me)
	me = me or Heroes.GetLocal()
	if not me then return false end
	local allies = Heroes.InRadius(Entity.GetAbsOrigin(npc), radius, Entity.GetTeamNum(me), Enum.TeamType.TEAM_FRIEND, true, true) or {}
	for _, a in ipairs(allies) do
		if a ~= me and Entity.IsAlive(a) and not NPC.IsIllusion(a) then
			return true
		end
	end
	return false
end

local function attack(npc)
	local last = run.last_move
	if last and last.attack_target == npc and now() < last.until_t then return end
	order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, npc)
	run.last_move = {attack_target = npc, pos = Entity.GetAbsOrigin(npc), until_t = now() + 3}
end

-- Walk to an objective spot. With mobs about, fight the way there without kiting AFK outside capture rings.
-- `opts.circle_hold`: capture point / defend ring / button pad mode — stays strictly inside `hold_r`
-- while actively casting spells AND stepping/attacking mobs inside/near the ring!
local function objective_walk(hero, obj_pt, close_enough, opts)
	local pos = Entity.GetAbsOrigin(hero)
	local d = (obj_pt - pos):Length2D()
	local hp = hp_frac(hero)
	if opts and opts.circle_hold then
		local hold_r = opts.hold_r or close_enough or 165
		local center_r = opts.center_r or math.min(85, hold_r * 0.55)
		local units = ui.fight:Get() and fight.enemies(hero, pos, 1100) or {}
		-- Outside ring: push straight IN while firing fast spells on the move (don't stall outside the circle!)
		if d > hold_r then
			if #units > 0 then
				if hp < 0.34 then
					combat_step(hero, units, waypoint(pos, obj_pt), 2.2, nil, obj_pt)
					return
				end
				if fight_step(hero, units, true, true, {kiting = true, max_cp = 0.22}) then return end
				if stalled(pos, obj_pt, 1.8) and not NPC.IsStunned(hero) then
					local blk = fight.nearest(pos.x, pos.y, units)
					if blk and fight.dist(pos.x, pos.y, blk.x, blk.y) < 240 then
						order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, blk.npc)
						return
					end
				end
			end
			if d <= 165 then move_to(obj_pt, false) else walk_to(obj_pt, false) end
			return
		end
		-- Inside ring! If critically low HP, kite around the ring edge to survive
		if #units > 0 and hp < 0.25 then
			combat_step(hero, units, obj_pt, 1.6)
			return
		end
		-- If dangerously close to the outer rim of the capture ring, take one clean step back inward first
		if d > hold_r - 22 and not opts.exact_pad then
			if #units > 0 and fight_step(hero, units, true, true, {kiting = true, max_cp = 0.20}) then return end
			move_to(obj_pt, false)
			return
		end
		-- Actively fight inside the ring: cast spells + attack enemies without EVER leaving `hold_r`!
		if #units > 0 then
			if fight_step(hero, units, false, true, {kiting = false}) then return end
			local ar = math.max(150, NPC.GetAttackRange(hero) or 150)
			-- Pick nearest visible enemy we can reach from inside the ring (prefer enemies inside the ring)
			local best_u, best_sc = nil, math.huge
			for _, u in ipairs(units) do
				if u.visible ~= false then
					local ud = fight.dist(pos.x, pos.y, u.x, u.y)
					local cd = fight.dist(obj_pt.x, obj_pt.y, u.x, u.y)
					local reach = ar + (u.hull or 24)
					if ud <= reach + 35 then
						local sc = ud - (cd <= hold_r and 200 or 0)
						if sc < best_sc then best_u, best_sc = u, sc end
					elseif not opts.exact_pad and cd <= hold_r + reach - 20 then
						local sc = ud + 180
						if sc < best_sc then best_u, best_sc = u, sc end
					end
				end
			end
			if best_u then
				local ud = fight.dist(pos.x, pos.y, best_u.x, best_u.y)
				local reach = ar + (best_u.hull or 24)
				if ud <= reach + 35 then
					attack(best_u.npc)
					return
				end
				-- Step toward the enemy clamped strictly inside `hold_r - 28` around `obj_pt`!
				local rx, ry = best_u.x - obj_pt.x, best_u.y - obj_pt.y
				local rlen = math.max(1, math.sqrt(rx * rx + ry * ry))
				local max_off = math.max(24, hold_r - 28)
				local clamp_d = math.min(max_off, math.max(0, rlen - math.max(90, ar - 35)))
				local dest = Vector(obj_pt.x + rx / rlen * clamp_d, obj_pt.y + ry / rlen * clamp_d, pos.z)
				if GridNav.IsTraversable(dest) and (dest - pos):Length2D() > 35 then
					move_to(dest, false)
					return
				end
			end
		end
		-- No reachable enemy right now: settle cleanly near the exact center of the pad/circle
		if d > center_r then
			move_to(obj_pt, false)
		end
		return
	end

	-- Standard smooth transit / anchor walk (used for VIP escort, crystal carry, outpost approach)
	if ui.fight:Get() then
		local scan_r = (opts and opts.fight_r) or 900
		local units = fight.enemies(hero, pos, scan_r)
		if #units > 0 then
			local min_sm_hp = (opts and opts.min_smooth_hp) or 0.42
			if opts and opts.smooth_walk and d > close_enough and hp >= min_sm_hp then
				-- Keep walking smoothly while tossing instant/fast spells instead of stopping every 50u!
				if fight_step(hero, units, true, true, {kiting = true, max_cp = (opts and opts.max_cp) or 0.18}) then return end
				local blk = fight.nearest(pos.x, pos.y, units)
				if blk and fight.dist(pos.x, pos.y, blk.x, blk.y) < 175 and stalled(pos, obj_pt, 1.5) then
					order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, blk.npc)
					return
				end
				walk_to(obj_pt, false)
				return
			end
			if d > close_enough then
				combat_step(hero, units, waypoint(pos, obj_pt), (opts and opts.pull) or 1.6, nil, obj_pt)
			else
				combat_step(hero, units, nil, 1.8, obj_pt)
			end
			return
		end
	end
	if d > close_enough then
		if d <= 145 then move_to(obj_pt, false) else walk_to(obj_pt, false) end
	end
end

-- An objective is worth the detour while we're not about to die and the clock leaves time to
-- reach the exit afterwards.
local function first_modifier(npc)
	local m = NPC.GetModifierByIndex(npc, 0)
	return m and Modifier.GetName(m) or ""
end

-- An outpost that is done for this run (ours or a teammate's). Widened on purpose: the exact
-- completion modifier differs between acts, so any complete/captured/finished-flavoured modifier
-- counts, and we also remember the entity (table-keyed, immune to index reuse) once seen complete
-- so a one-frame sighting disables the outpost for good.
local function outpost_done(npc)
	-- Engine ground truth: CDOTA_DarkCarnival_ChannelOutpost exposes m_bCaptured.
	-- This is the only reliable per-outpost state (the HUD row can be shared by both outposts).
	local ok_cap, captured = pcall(Entity.GetField, npc, "m_bCaptured")
	if ok_cap and (captured == true or captured == 1) then
		run.obj_done = run.obj_done or {}
		run.obj_done[npc] = true
		return true
	end
	-- Ground truth, exactly like the elite chest: the HUD objective panel shows a green checkmark
	-- once the outpost side-objective row is Complete. ANY objectives key mentioning "outpost" that
	-- is Complete means every outpost is done - never approach/interact them again this run.
	if run.objectives then
		for k, v in pairs(run.objectives) do
			if v == true and type(k) == "string" and k:lower():find("outpost", 1, true) then
				run.obj_done = run.obj_done or {}
				run.obj_done[npc] = true
				return true
			end
		end
	end
	if NPC.HasModifier(npc, "modifier_dark_carnival_channel_outpost_complete")
		or NPC.HasModifier(npc, "modifier_dark_carnival_teleport_then_delete") then
		run.obj_done = run.obj_done or {}
		run.obj_done[npc] = true
		return true
	end
	if run.obj_done and run.obj_done[npc] then return true end
	local st_e = Enum.ModifierState
	if (st_e and st_e.MODIFIER_STATE_UNSELECTABLE and NPC.HasState(npc, st_e.MODIFIER_STATE_UNSELECTABLE))
		or (st_e and st_e.MODIFIER_STATE_OUT_OF_GAME and NPC.HasState(npc, st_e.MODIFIER_STATE_OUT_OF_GAME)) then
		run.obj_done = run.obj_done or {}
		run.obj_done[npc] = true
		return true
	end
	for _, m in ipairs(NPC.GetModifiers(npc) or {}) do
		local mn = (Modifier.GetName(m) or ""):lower()
		if mn:find("complete", 1, true) or mn:find("captured", 1, true) or mn:find("finished", 1, true)
			or mn:find("activated", 1, true) or mn:find("claimed", 1, true) or mn:find("disabled", 1, true) then
			run.obj_done = run.obj_done or {}
			run.obj_done[npc] = true
			return true
		end
	end
	return false
end

local function carrying_crystal(hero)
	return hero ~= nil and NPC.HasModifier(hero, "modifier_dark_carnival_retrieval_carrier")
end

local function crystal_vip(hero)
	local vip = closest(hero, alive_named(OPT .. "escort_vip"))
		or closest(hero, alive_named(OPT .. "retrieval_vip"))
		or closest(hero, alive_named(OPT .. "defend_vip"))
	if vip then return vip end
	local hpos = Entity.GetAbsOrigin(hero)
	local best, best_d = nil, math.huge
	for _, npc in ipairs(fight.world()) do
		if Entity.IsAlive(npc) and not Entity.IsDormant(npc) and not NPC.IsHero(npc) then
			local nm = (NPC.GetUnitName(npc) or ""):lower()
			if nm:find("dark_carnival", 1, true) and (nm:find("retrieval_vip", 1, true) or nm:find("escort_vip", 1, true) or nm:find("defend_vip", 1, true)) then
				local d = (Entity.GetAbsOrigin(npc) - hpos):Length2D()
				if d < best_d then best, best_d = npc, d end
			end
		end
	end
	return best
end

local function ally_crystal_carriers(hero)
	local out = {}
	local team = Entity.GetTeamNum(hero)
	for _, h in ipairs(fight.heroes()) do
		if h and h ~= hero and Entity.IsEntity(h) and Entity.IsAlive(h) and not Entity.IsDormant(h)
			and Entity.GetTeamNum(h) == team and not NPC.IsIllusion(h) then
			local has_c = NPC.HasModifier(h, "modifier_dark_carnival_retrieval_carrier")
			if not has_c then
				for _, m in ipairs(NPC.GetModifiers(h) or {}) do
					local mn = (Modifier.GetName(m) or ""):lower()
					if mn:find("retrieval_carrier", 1, true) or mn:find("crystal_carrier", 1, true) then
						has_c = true
						break
					end
				end
			end
			if has_c then out[#out + 1] = h end
		end
	end
	return out
end

local function optional_safe(hero)
	local hp = hp_frac(hero)
	local pos = Entity.GetAbsOrigin(hero)
	-- Already carrying a crystal: prioritize delivering it to the VIP even late in the round
	-- (never run to a closed exit still holding the crystal when we have time to turn it in!)
	if carrying_crystal(hero) then
		if hp < 0.24 then return false end
		local near_c = fight.enemies(hero, pos, 520)
		if #near_c > 0 and crowd_weight(hero, near_c, 460) > engage_limit(hero, hp) * 2.45 then
			return false
		end
		local vip = crystal_vip(hero)
		if not vip then return false end
		local speed = math.max(200, NPC.GetMoveSpeed(hero) or 300)
		local to_vip = 1.25 * (Entity.GetAbsOrigin(vip) - pos):Length2D() / speed
		local left = phase_left()
		if backstage_open() then
			return to_vip <= 2.4 and hp >= 0.36
		end
		if not left then return true end
		return left > to_vip + 1.5
	end
	-- Check if we're near/inside an active capture circle or defend-VIP objective so we HOLD & FIGHT
	-- there instead of repeatedly running out every time a wave approaches!
	local near_hold = false
	for _, nm in ipairs({OPT .. "capture_point", OPT .. "defend_vip", OPT .. "channel_outpost"}) do
		local is_outpost = (nm == OPT .. "channel_outpost")
		local c = closest(hero, alive_named(nm), function(u)
			if is_outpost then return outpost_done(u) end
			return NPC.HasModifier(u, "modifier_dark_carnival_teleport_then_delete")
				or NPC.HasModifier(u, "modifier_dark_carnival_capture_point_complete")
			end)
		if c and (Entity.GetAbsOrigin(c) - pos):Length2D() <= 580 then near_hold = true; break end
	end
	if not near_hold then
		for _, npc in ipairs(fight.world()) do
			if Entity.IsAlive(npc) and not Entity.IsDormant(npc) and not NPC.IsHero(npc) then
				local o = Entity.GetAbsOrigin(npc)
				if (o - pos):Length2D() <= 580 then
					local nm = (NPC.GetUnitName(npc) or ""):lower()
					if nm:find("dark_carnival", 1, true) and (nm:find("capture", 1, true) or nm:find("control_point", 1, true) or nm:find("defend", 1, true)) then
						near_hold = true; break
					elseif nm == "npc_dota_thinker" then
						local fm = first_modifier(npc):lower()
						if (fm:find("capture_point", 1, true) or fm:find("defend_vip", 1, true)) and not fm:find("complete", 1, true) then
							near_hold = true; break
						end
					end
				end
			end
		end
	end
	if hp < (near_hold and 0.28 or 0.42) then return false end
	-- Only step away from an objective if truly swarmed; on capture/defend-VIP stay and cleave inside the ring!
	local near = fight.enemies(hero, pos, 520)
	local cw_mul = near_hold and 2.25 or 1.15
	if #near > 0 and crowd_weight(hero, near, 460) > engage_limit(hero, hp) * cw_mul then
		return false
	end
	local left = phase_left()
	if not left then return true end
	local exit = exit_spot(hero)
	local travel = exit and 1.3 * (exit - pos):Length2D() / math.max(200, NPC.GetMoveSpeed(hero)) or 0
	-- If already right inside an active capture circle / defend VIP / button, finish it up to 16s buffer
	local near_active = near_hold
	if not near_active then
		local cb = closest(hero, alive_named(OPT .. "press_button"))
		if cb and (Entity.GetAbsOrigin(cb) - pos):Length2D() <= 320 then near_active = true end
	end
	return left > travel + (near_active and 16 or 26)
end

-- Deterministic party role helpers for 4-bot stacks & mixed parties (zero networking/chat needed):
-- every bot evaluates the same alive allied heroes sorted by Entity.GetIndex / PlayerID so all 4 agree!
function spot.party_allies(hero, center, radius)
	local out = {}
	local team = Entity.GetTeamNum(hero)
	for _, h in ipairs(fight.heroes()) do
		if h and Entity.IsEntity(h) and Entity.IsAlive(h) and not Entity.IsDormant(h)
			and Entity.GetTeamNum(h) == team and not NPC.IsIllusion(h) then
			local hp_pos = Entity.GetAbsOrigin(h)
			if not center or not radius or (hp_pos - center):Length2D() <= radius then
				local mx = math.max(1, Entity.GetMaxHealth(h) or 1)
				local cur = Entity.GetHealth(h) or 0
				out[#out + 1] = {
					hero = h,
					id = Entity.GetIndex(h),
					pos = hp_pos,
					hp = cur / mx,
					max_hp = mx,
					melee = (NPC.GetAttackRange(h) or 150) <= 260,
					is_me = (h == hero),
				}
			end
		end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end

-- Greedy deterministic 1-to-1 pairing of alive heroes to multi-point objectives (buttons / outposts).
-- Preserves any ally already standing right on a pad (<= lock_r and healthy) so players never swap needlessly.
-- Returns (my_target_npc_or_nil, assigned_map[npc]=hero_entry).
function spot.assign_pads(hero, pads, lock_r, max_team_r)
	if #pads == 0 then return nil, {} end
	local plist = {}
	local cx, cy = 0, 0
	for _, p in ipairs(pads) do
		local po = Entity.GetAbsOrigin(p)
		cx, cy = cx + po.x, cy + po.y
		plist[#plist + 1] = {npc = p, id = Entity.GetIndex(p), pos = po}
	end
	cx, cy = cx / #plist, cy / #plist
	table.sort(plist, function(a, b)
		if math.abs(a.pos.x - b.pos.x) > 8 then return a.pos.x < b.pos.x end
		if math.abs(a.pos.y - b.pos.y) > 8 then return a.pos.y < b.pos.y end
		return a.id < b.id
	end)
	local allies = spot.party_allies(hero, Vector(cx, cy, Entity.GetAbsOrigin(hero).z), max_team_r or 2800)
	local taken_pad, taken_hero = {}, {}
	local assigned = {}
	local lr = lock_r or 120
	-- Pass 1: lock allies already standing right on a pad (closest wins, deterministic tie-break by id).
	-- Hard team-play rule: NEVER walk onto a pad a teammate is standing on — even a nearly dead one —
	-- while another pad is open. Low HP is only a tie-break nudge (Pass 2), not a license to double-stack.
	for _, pe in ipairs(plist) do
		local best_a, best_d = nil, math.huge
		for _, ae in ipairs(allies) do
			if not taken_hero[ae.id] then
				local d = (ae.pos - pe.pos):Length2D()
				if d <= lr and (d < best_d - 4 or (math.abs(d - best_d) <= 4 and (not best_a or ae.id < best_a.id))) then
					best_a, best_d = ae, d
				end
			end
		end
		if best_a then
			taken_pad[pe.id] = true
			taken_hero[best_a.id] = true
			assigned[pe.npc] = best_a
		end
	end
	-- Pass 2: greedy minimum-distance pairing for remaining uncovered pads & free allies
	local pairs_cand = {}
	for _, pe in ipairs(plist) do
		if not taken_pad[pe.id] then
			for _, ae in ipairs(allies) do
				if not taken_hero[ae.id] then
					local d = (ae.pos - pe.pos):Length2D()
					-- Slight penalty for critically low-HP ally so healthy bot takes the pad first
					local sc = d + (ae.hp < 0.35 and 950 or 0)
					pairs_cand[#pairs_cand + 1] = {pe = pe, ae = ae, sc = sc}
				end
			end
		end
	end
	table.sort(pairs_cand, function(a, b)
		if math.abs(a.sc - b.sc) > 8 then return a.sc < b.sc end
		if a.pe.id ~= b.pe.id then return a.pe.id < b.pe.id end
		return a.ae.id < b.ae.id
	end)
	for _, pr in ipairs(pairs_cand) do
		if not taken_pad[pr.pe.id] and not taken_hero[pr.ae.id] then
			taken_pad[pr.pe.id] = true
			taken_hero[pr.ae.id] = true
			assigned[pr.pe.npc] = pr.ae
		end
	end
	local my_id = Entity.GetIndex(hero)
	for npc, ae in pairs(assigned) do
		if ae.id == my_id then return npc, assigned end
	end
	return nil, assigned
end

-- Determine whether hero is a "capture" (top 2 inside the ring) or "guard" (outer defender intercepting waves).
-- Dynamic peel: if a capturer is overwhelmed/low HP, returns "peel" and healthy guards rotate inside automatically!
function spot.ring_role(hero, center, hold_r)
	local pos = Entity.GetAbsOrigin(hero)
	local hp = hp_frac(hero)
	local t = now()
	local close_e = ui.fight:Get() and #fight.enemies(hero, pos, 275) or 0
	local ring_e = ui.fight:Get() and #fight.enemies(hero, pos, 430) or 0
	local overwhelmed = hp < 0.44
		or (close_e >= 4 and hp < 0.72)
		or (ring_e >= 7 and hp < 0.62)
		or (close_e >= 3 and hp < 0.56)
	if overwhelmed then
		run.cap_peel_until = t + 2.2
	end
	local party_on = not ui.party_roles or ui.party_roles:Get()
	if not party_on then
		if t < (run.cap_peel_until or 0) and (hp < 0.58 or close_e >= 4) then
			return "peel"
		end
		return "capture"
	end
	local allies = spot.party_allies(hero, center, 1900)
	if #allies <= 2 then
		if t < (run.cap_peel_until or 0) and (hp < 0.56 or close_e >= 4) then
			return "peel"
		end
		return "capture"
	end
	-- Count healthy allies already inside the ring; score all nearby allies deterministically
	local my_id = Entity.GetIndex(hero)
	local scored = {}
	local healthy_in_ring = 0
	for _, ae in ipairs(allies) do
		local da = (ae.pos - center):Length2D()
		local ae_close = #fight.enemies(hero, ae.pos, 275)
		local ae_bad = ae.hp < 0.44 or (ae_close >= 4 and ae.hp < 0.70)
		local in_ring = da <= hold_r + 45
		if in_ring and not ae_bad then healthy_in_ring = healthy_in_ring + 1 end
		-- Prefer already-inside healthy allies (stability!), then tankier/melee & closer heroes
		local sc = (in_ring and 1400 or 0)
			- (ae_bad and 2200 or 0)
			+ (ae.melee and 180 or 0)
			+ math.min(400, ae.max_hp * 0.08)
			+ ae.hp * 320
			- da * 0.55
		scored[#scored + 1] = {ae = ae, sc = sc, bad = ae_bad, in_ring = in_ring}
	end
	table.sort(scored, function(a, b)
		if math.abs(a.sc - b.sc) > 18 then return a.sc > b.sc end
		return a.ae.id < b.ae.id
	end)
	local want_cap = math.min(2, #scored)
	local my_is_cap = false
	for i = 1, want_cap do
		if scored[i].ae.id == my_id then my_is_cap = true; break end
	end
	-- Self-preservation peel: if I'm assigned to capture (or inside) and getting killed/swarmed, step out & defend!
	if t < (run.cap_peel_until or 0) and (hp < 0.58 or close_e >= 3) then
		return "peel"
	end
	if my_is_cap then return "capture" end
	-- Guard rotation: if fewer than 2 healthy teammates are inside right now and I'm healthy, cover if I'm the next best
	if healthy_in_ring < 2 and hp >= 0.52 and scored[want_cap + 1] and scored[want_cap + 1].ae.id == my_id
		and (scored[1].bad or (scored[2] and scored[2].bad)) then
		return "capture"
	end
	return "guard"
end

-- Guard outer perimeter of an objective point: intercept creep packs threatening the capturers/channelers/button-holders
function spot.guard_perimeter(hero, center, inner_r, outer_r, detail_tag)
	local pos = Entity.GetAbsOrigin(hero)
	local d_c = (center - pos):Length2D()
	local enemies = ui.fight:Get() and fight.enemies(hero, center, outer_r + 280) or {}
	if #enemies > 0 then
		-- Focus threats closest to the guarded objective ring!
		local best_u, best_d = nil, math.huge
		for _, u in ipairs(enemies) do
			if u.visible ~= false then
				local du = fight.dist(center.x, center.y, u.x, u.y)
				if du < best_d then best_u, best_d = u, du end
			end
		end
		if best_u then
			local local_e = fight.enemies(hero, pos, 950)
			if #local_e > 0 then
				local tgt_v = Vector(best_u.x, best_u.y, pos.z)
				local pull_pt = d_c > outer_r + 180 and center or tgt_v
				combat_step(hero, local_e, pull_pt, d_c > outer_r + 180 and 3.0 or 1.4)
				set_task("optional", detail_tag or "guard")
				return true
			end
			walk_to(Vector(best_u.x, best_u.y, pos.z), false)
			set_task("optional", detail_tag or "guard")
			return true
		end
	end
	-- No mobs near ring yet: spread guards smoothly on opposite sides of the outer perimeter
	local ring_d = (inner_r + outer_r) * 0.5
	local ang = ((Entity.GetIndex(hero) * 1.91) % (math.pi * 2))
	local guard_pt = spot.snap_walkable and spot.snap_walkable(
		Vector(center.x + math.cos(ang) * ring_d, center.y + math.sin(ang) * ring_d, pos.z), 180)
		or Vector(center.x + math.cos(ang) * ring_d, center.y + math.sin(ang) * ring_d, pos.z)
	if (guard_pt - pos):Length2D() > 110 then
		walk_to(guard_pt, false)
	end
	set_task("optional", detail_tag or "guard")
	return true
end

local function optional_step(hero)
	local pos = Entity.GetAbsOrigin(hero)
	local inv_state = Enum.ModifierState and Enum.ModifierState.MODIFIER_STATE_INVULNERABLE or 8
	-- Rescue: break the cage (skip invulnerable/completed cages; navigate via objective_walk & clear blockers when far!)
	local cage = closest(hero, alive_named(OPT .. "rescue_prison"), function(npc)
		return NPC.HasState(npc, inv_state) or NPC.HasModifier(npc, "modifier_dark_carnival_teleport_then_delete")
	end)
	if cage then
		set_task("optional", "rescue")
		local cpos = Entity.GetAbsOrigin(cage)
		local cd = (cpos - pos):Length2D()
		local ar = math.max(150, NPC.GetAttackRange(hero) or 150)
		if cd > ar + 140 then
			objective_walk(hero, cpos, math.max(120, ar - 40))
		else
			if ui.fight:Get() and fight_step then
				local near_m = fight.enemies(hero, pos, 560)
				if #near_m > 0 then
					-- Cast AoE spells only (`no_attack = true`) so we keep auto-attacking the 30k HP cage!
					pcall(fight_step, hero, near_m, true, true, {kiting = false, max_cp = 0.25})
				end
			end
			attack(cage)
		end
		return true
	end
	-- Channel: "right-click both outposts to channel them". Support standard & variant outpost names,
	-- never interrupt our own right-click / CastTarget approach with objective_walk, and alternate modes on retry!
	local outposts = alive_named(OPT .. "channel_outpost")
	if #outposts == 0 then
		for _, npc in ipairs(fight.world()) do
			if Entity.IsAlive(npc) and not Entity.IsDormant(npc) and not NPC.IsHero(npc) then
				local nm = (NPC.GetUnitName(npc) or ""):lower()
				-- Watch towers are NOT capturable outposts — never feed them to the interact order (user report).
				if nm:find("npc_dota_watch_tower", 1, true) or nm:find("watch_tower", 1, true) then
					-- not an outpost: skip
				elseif (nm:find("dark_carnival", 1, true) and nm:find("outpost", 1, true))
					or nm:find("outpost", 1, true) then
					outposts[#outposts + 1] = npc
				end
			end
		end
	end
	if #outposts > 0 then
		-- mid-channel: ANY order would break it! Track channeling so when it finishes we immediately resume acting (zero 5-10s AFK!)
		if __hero_channel_like(hero) then
			-- A washout crowd is closing in / we're already hurt: abandon the channel NOW instead of dying on it
			-- (user report: channeled under 17 enemies from 100% -> 15% hp and died on the spot twice).
			local hp_ch_now = hp_frac(hero)
			local foes_now = ui.fight:Get() and fight.enemies(hero, pos, 520) or {}
			if hp_ch_now <= 0.32 or #foes_now >= 10 or (#foes_now >= 6 and hp_ch_now <= 0.62) then
				__reset_pchan()
				run.channel_wait = nil
				run.outpost_abort_at = now()
				local cx, cy = 0, 0
				for _, f in ipairs(foes_now) do cx = cx + f.x; cy = cy + f.y end
				local away = pos
				if #foes_now > 0 then
					cx, cy = cx / #foes_now, cy / #foes_now
					local ang = math.atan(pos.y - cy, pos.x - cx)
					away = Vector(pos.x + math.cos(ang) * 750, pos.y + math.sin(ang) * 750, pos.z)
				end
				log("outpost: abort channel, retreat", string.format("hp=%.2f foes=%d", hp_ch_now, #foes_now))
				set_task("retreat")
				move_to(away, false)
				return true
			end
			if run.channel_wait then
				run.channel_wait.was_chan = true
				run.channel_wait.chan_start = run.channel_wait.chan_start or now()
			end
			set_task("optional", "channel")
			return true
		end
		-- A dodge/order interruption can leave a stale "attempt" that never started a channel.
		-- Drop it so its try counter cannot permanently mark a live outpost as captured.
		if run.channel_wait and not run.channel_wait.was_chan and run.channel_wait.npc
			and now() > (run.channel_wait.until_t or 0) + 2.0 then
			run.channel_wait = nil
		end
		if run.channel_wait and run.channel_wait.was_chan and run.channel_wait.npc then
			local cw_prev = run.channel_wait
			local chan_dur = now() - (cw_prev.chan_start or now())
			run.channel_wait = nil
			if __reset_pchan then __reset_pchan() end
			-- If we channeled cleanly for >= 2.2s and weren't stunned, mark this outpost done right away!
			if chan_dur >= 2.2 and not NPC.IsStunned(hero) then
				run.obj_done = run.obj_done or {}
				run.obj_done[cw_prev.npc] = true
				run.outpost_goal = nil
			end
		end
		local spell = NPC.GetAbility(hero, "ability_dark_carnival_channel_outpost")
			or NPC.GetAbility(hero, "ability_capture")
		local op_done = outpost_done
		local party_on = not ui.party_roles or ui.party_roles:Get()
		local inc_ops = {}
		for _, op in ipairs(outposts) do
			if not op_done(op) then inc_ops[#inc_ops + 1] = op end
		end
		if #inc_ops == 0 then run.outpost_goal = nil end
		-- Remember the outpost we were capturing before a dodge/interrupt. Returning to it has
		-- priority over picking a different (nearer) one.
		local goal = run.outpost_goal
		if goal and (not Entity.IsEntity(goal) or not Entity.IsAlive(goal) or op_done(goal)) then
			goal, run.outpost_goal = nil, nil
		end
		local free = goal
		if not free then
			-- If we're standing right next to an UNATTENDED incomplete outpost (<= 480u, no ally within 260u), grab it ourselves!
			local near_empty = closest(hero, inc_ops, function(npc) return held(npc, 260, hero) end)
			if near_empty and (Entity.GetAbsOrigin(near_empty) - pos):Length2D() <= 480 then
				free = near_empty
			elseif party_on and #inc_ops > 0 then
				local my_op = spot.assign_pads(hero, inc_ops, 200, 2600)
				if my_op then
					free = my_op
				else
					-- Only guard if teammates are actually near every outpost; otherwise grab the closest empty one!
					if near_empty then
						free = near_empty
					else
						local g_op = closest(hero, inc_ops)
						if g_op then
							run.outpost_goal = g_op
							return spot.guard_perimeter(hero, Entity.GetAbsOrigin(g_op), 210, 460, "guard")
						end
					end
				end
			else
				free = closest(hero, inc_ops, function(npc) return held(npc, 200, hero) end) or closest(hero, inc_ops)
			end
		end
		if free then
			run.outpost_goal = free
			-- Fresh off an abort: keep kiting, but come back soon instead of forgetting the outpost.
			if run.outpost_abort_at and now() - run.outpost_abort_at < 10 then return false end
			local fpos = Entity.GetAbsOrigin(free)
			local d = (fpos - pos):Length2D()
			local t_now = now()
			local hp_ch = hp_frac(hero)
			local cw = run.channel_wait
			-- Respect in-flight channel/right-click order so objective_walk NEVER cancels it mid-approach!
			if cw and cw.npc == free and t_now < cw.until_t and d <= 480 and hp_ch >= 0.28 then
				set_task("optional", "channel")
				return true
			end
			-- If far away (> 380u), run straight in while firing fast spells on the move
			if d > 380 then
				objective_walk(hero, fpos, 260, {smooth_walk = true})
				set_task("optional", "channel")
				return true
			end
			-- Close (<= 380u): thin out only if truly low HP or heavily mobbed right on top of us
			local near_mobs = ui.fight:Get() and fight.enemies(hero, pos, 240) or {}
			if #near_mobs >= 6 and hp_ch < 0.58 then
				if fight_step(hero, near_mobs, true, true, {kiting = false, max_cp = 0.25}) then
					set_task("optional", "channel")
					return true
				end
			end
			-- The capture is an ATTACK-order channel (like Dota's watch towers: the outpost holds ability_capture).
			-- Right-clicking sends DOTA_UNIT_ORDER_ATTACK_TARGET: never MOVE_TO_TARGET (walked up forever, d=121, try=19),
			-- and skip_clip so the hazard rewriter can't downgrade it into a plain move either.
			local tries = (cw and cw.npc == free and cw.tries or 0) + 1
			-- Fail-safe: only trust a real completion signal. If the attempts were interrupted
			-- (dodger/stun) the outpost is still live — reset the counter and keep returning to it.
			if tries >= 5 then
				if outpost_done(free) then
					run.channel_wait = nil
					run.outpost_goal = nil
					set_task("optional", "outpost")
					return true
				end
				tries = 0
				run.channel_wait = nil
			end
			local can_spell = spell ~= nil and Ability.IsCastable(spell, NPC.GetMana(hero))
			if can_spell and (tries % 3 == 0) then
				Ability.CastTarget(spell, free, false, ext.enabled(), true, TAG)
				log("cast", Ability.GetName(spell) or "channel_outpost", string.format("d=%.0f", d))
				run.channel_wait = {npc = free, until_t = t_now + 1.6, tries = tries}
			elseif d > 210 then
				-- Step right up next to the outpost first if we're out of right-click range
				move_to(fpos, false)
				run.channel_wait = {npc = free, until_t = t_now + 0.65, tries = tries}
			else
				run.last_move = nil
				if not order_interact(free) then
					-- fallback: pre-2.5 capture path (ATTACK_TARGET right-click)
					order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, free, nil, nil, true)
				end
				if tries <= 3 or tries % 5 == 0 then
					log("channel: interact outpost", string.format("d=%.0f try=%d", d, math.floor(tries)))
				end
				-- Re-issue at most every 1.9s and NEVER while a channel is live (checked at the top of this block).
				-- Solo channel = 6s; two heroes = 3s — so only ever top-up the attack order, never spam it every frame.
				run.channel_wait = {npc = free, until_t = t_now + 1.9, tries = tries}
			end
			set_task("optional", "channel")
			return true
		end
	end
	-- Retrieval: carry a crystal to the VIP (sprint smoothly without stopping for mobs, and NEVER steal
	-- a crystal back from a teammate who is already carrying it!).
	if carrying_crystal(hero) then
		run.had_crystal_at = now()
		local vip = crystal_vip(hero)
		if vip then
			local vpos = Entity.GetAbsOrigin(vip)
			local vd = (vpos - pos):Length2D()
			if ui.items:Get() and vd > 260 then
				local mana_now = NPC.GetMana(hero)
				for _, spd_name in ipairs({"item_phase_boots", "item_dc_boots_of_bearing", "item_boots_of_bearing", "item_ancient_janggo", "item_dc_mistwoods_striders"}) do
					local sb = NPC.GetItem(hero, spd_name, true)
					if sb and not (Ability.IsPassive and Ability.IsPassive(sb)) and Ability.IsCastable(sb, mana_now) then
						Ability.CastNoTarget(sb, false, ext.enabled(), true, TAG)
						break
					end
				end
			end
			if vd > 190 then
				objective_walk(hero, vpos, 110, {smooth_walk = true, min_smooth_hp = 0.24, max_cp = 0.06, pull = 3.2})
			else
				move_to(vpos, false)
			end
			set_task("optional", "crystal")
			return true
		end
		return false
	end
	local all_crystals = {}
	for _, npc in ipairs(alive_named(OPT .. "retrieval_object")) do
		if not NPC.HasModifier(npc, "modifier_dark_carnival_teleport_then_delete") then
			all_crystals[#all_crystals + 1] = npc
		end
	end
	if #all_crystals > 0 then
		local t_cr = now()
		if run.crystal_click_t and run.crystal_click_t > t_cr + 10 then run.crystal_click_t = 0 end
		if run.crystal_yield_until and run.crystal_yield_until > t_cr + 20 then run.crystal_yield_until = nil end
		if run.had_crystal_at and run.had_crystal_at > t_cr + 10 then run.had_crystal_at = nil end
		local carriers = ally_crystal_carriers(hero)
		if run.had_crystal_at and t_cr - run.had_crystal_at < 6.0 and #carriers > 0 then
			run.crystal_yield_until = t_cr + 6.5
		end
		local function crystal_taken_by_ally(npc)
			local cp = Entity.GetAbsOrigin(npc)
			for _, a in ipairs(carriers) do
				if (Entity.GetAbsOrigin(a) - cp):Length2D() <= 280 then return true end
			end
			for _, m in ipairs(NPC.GetModifiers(npc) or {}) do
				local mn = (Modifier.GetName(m) or ""):lower()
				if mn:find("carrier", 1, true) or mn:find("carried", 1, true)
					or mn:find("attached", 1, true) or mn:find("picked_up", 1, true) then
					return true
				end
			end
			return false
		end
		local free_crystals = {}
		if #carriers < #all_crystals then
			for _, npc in ipairs(all_crystals) do
				if not crystal_taken_by_ally(npc) then
					free_crystals[#free_crystals + 1] = npc
				end
			end
		end
		-- Never chase/steal a crystal while an ally already holds the only one or just took ours
		if #free_crystals > 0 and (not run.crystal_yield_until or t_cr >= run.crystal_yield_until or #carriers == 0) then
			local crystal = closest(hero, free_crystals, function(npc)
				-- If a teammate is already standing right on this crystal and we're far, let them pick it up if another exists
				if #free_crystals > 1 and held(npc, 145, hero) and (Entity.GetAbsOrigin(npc) - pos):Length2D() > 240 then
					return true
				end
				return false
			end) or closest(hero, free_crystals)
			if crystal then
				set_task("optional", "crystal")
				local crp = Entity.GetAbsOrigin(crystal)
				local crd = (crp - pos):Length2D()
				if crd > 210 then
					objective_walk(hero, crp, 155, {smooth_walk = true, min_smooth_hp = 0.30, max_cp = 0.08, pull = 2.4})
				elseif t_cr >= (run.crystal_click_t or 0) then
					run.crystal_click_t = t_cr + 0.75
					talk_to(crystal)
				end
				return true
			end
		end
	end
	-- Press: deterministic 1-hero-per-button party pairing (never double-stacks while another button is empty;
	-- extra bots guard the perimeter and instantly take over if a holder steps off or drops low HP!)
	local buttons = alive_named(OPT .. "press_button")
	if #buttons > 0 then
		local active_btns = {}
		for _, b in ipairs(buttons) do
			if not NPC.HasModifier(b, "modifier_dark_carnival_teleport_then_delete") then
				active_btns[#active_btns + 1] = b
			end
		end
		if #active_btns > 0 then
			local party_on = not ui.party_roles or ui.party_roles:Get()
			if party_on then
				local my_btn = spot.assign_pads(hero, active_btns, 118, 2800)
				-- Team-play hard rule: never walk onto a button a teammate is standing on, even if
				-- our (deterministic) pairing said it was ours. Re-check unoccupied right here and
				-- fall back to the guard role when every pad is taken.
				if my_btn and held(my_btn, 92, hero) then
					-- closest()'s 3rd arg is `skip(npc)` (true = skip!): skip occupied buttons so we pick a FREE button!
					my_btn = closest(hero, active_btns, function(b) return held(b, 92, hero) end)
				end
				if my_btn then
					-- Step dead-center onto the button (hold_r=28, center_r=14) so we never stop 48u beside it
					objective_walk(hero, Entity.GetAbsOrigin(my_btn), 24, {circle_hold = true, hold_r = 28, center_r = 14, exact_pad = true})
					set_task("optional", "button")
					return true
				end
				-- All buttons are covered by healthy assigned teammates: guard the nearest button & intercept mobs
				local g_btn = closest(hero, active_btns)
				if g_btn then
					return spot.guard_perimeter(hero, Entity.GetAbsOrigin(g_btn), 210, 430, "guard")
				end
			else
				local staying_btn = closest(hero, active_btns, function(npc)
					return (Entity.GetAbsOrigin(npc) - pos):Length2D() > 110 or held(npc, 120, hero)
				end)
				local free_btn = staying_btn or closest(hero, active_btns, function(npc)
					return held(npc, 120, hero)
				end)
				if free_btn then
					objective_walk(hero, Entity.GetAbsOrigin(free_btn), 24, {circle_hold = true, hold_r = 28, center_r = 14, exact_pad = true})
					set_task("optional", "button")
					return true
				end
			end
		end
	end
	-- Capture point & Defend VIP: stay STRICTLY inside the circle while actively casting & melee/ranged fighting mobs!
	local function pt_done(npc)
		if NPC.HasModifier(npc, "modifier_dark_carnival_teleport_then_delete") then return true end
		if NPC.HasModifier(npc, "modifier_dark_carnival_capture_point_complete") then return true end
		for mi = 0, 10 do
			local m = NPC.GetModifierByIndex(npc, mi)
			if not m then break end
			local mn = (Modifier.GetName(m) or ""):lower()
			if mn:find("complete", 1, true) or mn:find("captured", 1, true) then return true end
		end
		return false
	end
	local cap_list = alive_named(OPT .. "capture_point")
	if #cap_list == 0 then
		-- Act 2 fallback: match variant capture / control point unit or thinker names
		for _, npc in ipairs(fight.world()) do
			if Entity.IsAlive(npc) and not Entity.IsDormant(npc) and not NPC.IsHero(npc) then
				local nm = (NPC.GetUnitName(npc) or ""):lower()
				if nm:find("dark_carnival", 1, true) and (nm:find("capture", 1, true) or nm:find("control_point", 1, true) or nm:find("defend_point", 1, true)) then
					cap_list[#cap_list + 1] = npc
				elseif nm == "npc_dota_thinker" then
					local fm = (first_modifier(npc) or ""):lower()
					if fm:find("capture_point", 1, true) and not fm:find("complete", 1, true) then
						cap_list[#cap_list + 1] = npc
					end
				end
			end
		end
	end
	local cap_pt = closest(hero, cap_list, pt_done)
	if cap_pt then
		local cp = Entity.GetAbsOrigin(cap_pt)
		local role = spot.ring_role(hero, cp, 155)
		if role == "peel" then
			local pe = ui.fight:Get() and fight.enemies(hero, pos, 950) or {}
			if #pe > 0 then
				combat_step(hero, pe, cp, 1.35)
			else
				objective_walk(hero, cp, 145, {circle_hold = true, hold_r = 155, center_r = 65})
			end
			set_task("optional", "peel")
			return true
		elseif role == "guard" then
			return spot.guard_perimeter(hero, cp, 240, 520, "guard")
		end
		objective_walk(hero, cp, 145, {circle_hold = true, hold_r = 155, center_r = 65})
		set_task("optional", "capture")
		return true
	end
	local def_pt = closest(hero, alive_named(OPT .. "defend_vip"), pt_done)
	if def_pt then
		local dp = Entity.GetAbsOrigin(def_pt)
		local role = spot.ring_role(hero, dp, 225)
		if role == "peel" then
			local pe = ui.fight:Get() and fight.enemies(hero, pos, 950) or {}
			if #pe > 0 then
				combat_step(hero, pe, dp, 1.4)
			else
				objective_walk(hero, dp, 210, {circle_hold = true, hold_r = 225, center_r = 95})
			end
			set_task("optional", "peel")
			return true
		elseif role == "guard" then
			return spot.guard_perimeter(hero, dp, 280, 560, "guard")
		end
		objective_walk(hero, dp, 210, {circle_hold = true, hold_r = 225, center_r = 95})
		set_task("optional", "defend")
		return true
	end
	-- Escort: walk right up and interact with the VIP to actually link them, then lead them along
	-- the walkable A* path to each crystal/gem (checking explicit unit names, Act 2 wildcard names,
	-- remembered positions of dormant crystals, direction hints, and arena exploration so we never go AFK!).
	local vip = closest(hero, alive_named(OPT .. "escort_vip"), function(npc) return NPC.HasModifier(npc, "modifier_dark_carnival_teleport_then_delete") end)
	if vip and not NPC.HasModifier(vip, "modifier_dark_carnival_retrieval_vip") then
		set_task("optional", "escort")
		local t_esc = now()
		local vpos = Entity.GetAbsOrigin(vip)
		local d = (vpos - pos):Length2D()
		run.escort_rocks = run.escort_rocks or {}

		-- 1) Record any visible/known escort crystal/gem units (including Act 2 variants)
		local rock_npc, rock_pos, rock_d = nil, nil, math.huge
		for _, npc in ipairs(fight.world()) do
			if npc ~= vip and Entity.IsAlive(npc) then
				local nm = (NPC.GetUnitName(npc) or ""):lower()
				if not NPC.HasModifier(npc, "modifier_dark_carnival_teleport_then_delete") then
					local is_rock = nm == (OPT .. "escort_crystal")
						or nm == (OPT .. "retrieval_object")
						or (nm:find("dark_carnival", 1, true) and (
							(nm:find("escort", 1, true) and not nm:find("vip", 1, true))
							or nm:find("crystal", 1, true)
							or nm:find("escort_gem", 1, true)
							or nm:find("gem_node", 1, true)
							or nm:find("shard", 1, true)
							or nm:find("mineral", 1, true)
							or nm:find("ore_node", 1, true)
						))
					if is_rock then
						local idx = Entity.GetIndex(npc)
						local ro = Entity.GetAbsOrigin(npc)
						if ro and (math.abs(ro.x) > 1 or math.abs(ro.y) > 1) then
							run.escort_rocks[idx] = {npc = npc, pos = ro, seen = t_esc}
						end
					end
				end
			end
		end
		-- Prune destroyed/completed crystal entries and pick nearest active crystal to the VIP
		for idx, rec in pairs(run.escort_rocks) do
			local ent = rec.npc
			local valid = ent and Entity.IsEntity(ent) and Entity.IsAlive(ent)
				and not NPC.HasModifier(ent, "modifier_dark_carnival_teleport_then_delete")
			if not valid then
				run.escort_rocks[idx] = nil
			else
				if not Entity.IsDormant(ent) then
					rec.pos = Entity.GetAbsOrigin(ent)
					rec.seen = t_esc
				elseif (rec.pos - pos):Length2D() < 420 and t_esc - (rec.seen or 0) > 2.5 then
					-- We walked right over a stale dormant spot and nothing is there anymore
					run.escort_rocks[idx] = nil
					valid = false
				end
				if valid then
					local rd = (rec.pos - vpos):Length2D()
					if rd < rock_d then rock_npc, rock_pos, rock_d = ent, rec.pos, rd end
				end
			end
		end
		-- Fallback: active server direction hint that points away from the VIP and exit door
		if not rock_pos and run.hints then
			local ex = exit_spot(hero)
			local hd_best = math.huge
			for _, h in pairs(run.hints) do
				local hp_pos = h.pos
				if h.entindex and h.entindex > 0 then
					local he = Entity.Get(h.entindex)
					if he and Entity.IsEntity(he) and Entity.IsAlive(he) then hp_pos = Entity.GetAbsOrigin(he) end
				end
				if hp_pos and (math.abs(hp_pos.x) > 1 or math.abs(hp_pos.y) > 1) then
					local dv = (hp_pos - vpos):Length2D()
					local de = ex and (hp_pos - ex):Length2D() or 9999
					if dv > 240 and de > 280 and dv < hd_best then
						rock_pos, rock_d, hd_best = hp_pos, dv, dv
					end
				end
			end
		end

		-- Check if VIP currently has a follow/linked/escort modifier or is actively moving
		local vip_has_follow = false
		local vip_moving = NPC.IsRunning(vip)
		local vip_attacking = NPC.IsAttacking(vip)
		for mi = 0, 12 do
			local m = NPC.GetModifierByIndex(vip, mi)
			if not m then break end
			local mn = (Modifier.GetName(m) or ""):lower()
			if mn:find("follow", 1, true) or mn:find("lead", 1, true) or mn:find("tether", 1, true) or mn:find("escort_active", 1, true) then
				vip_has_follow = true
				break
			end
		end
		-- Check if a teammate is already tightly leading the VIP away from us
		local ally_leading = false
		for _, u in ipairs(Heroes.InRadius(vpos, 240, Entity.GetTeamNum(hero), Enum.TeamType.TEAM_FRIEND, true, true) or {}) do
			if u ~= hero and Entity.IsAlive(u) and not NPC.IsIllusion(u) and (Entity.GetAbsOrigin(u) - vpos):Length2D() + 60 < d then
				ally_leading = true
				break
			end
		end

		-- Only mark VIP as linked after we actually reached interact range (<= 175u) or VIP started following
		local leading = run.escort_vip == vip and (t_esc - (run.escort_since or 0) < 90)
		if not leading and (vip_has_follow and d <= 360) then
			run.escort_vip, run.escort_since = vip, t_esc
			leading = true
		end
		-- Verify the VIP is actually moving with us; if stuck idle > 3.2s while we stand 180..360u ahead, re-click VIP
		local ew = run.escort_watch
		if not ew or ew.vip ~= vip then
			ew = {vip = vip, vx = vpos.x, vy = vpos.y, t = t_esc, reclicks = 0}
			run.escort_watch = ew
		elseif math.sqrt((vpos.x - ew.vx) ^ 2 + (vpos.y - ew.vy) ^ 2) > 45 or vip_moving or vip_attacking then
			ew.vx, ew.vy, ew.t, ew.reclicks = vpos.x, vpos.y, t_esc, 0
			if d <= 420 and not ally_leading then
				run.escort_vip, run.escort_since = vip, t_esc
				leading = true
			end
		elseif leading and not ally_leading and d > 195 and (not rock_pos or rock_d > 275) and t_esc - ew.t > 4.2 then
			ew.t = t_esc
			ew.reclicks = (ew.reclicks or 0) + 1
			if ew.reclicks <= 3 then
				run.escort_vip = nil
				run.escort_waiting = nil
				leading = false
				log("escort: VIP stayed idle, re-clicking to lead")
			elseif ew.reclicks >= 6 then
				-- After a ~12s breather, retry linking once again instead of giving up permanently
				ew.reclicks = 0
				run.escort_vip = nil
				run.escort_waiting = nil
				leading = false
				log("escort: cooldown elapsed, retrying VIP interact")
			end
		end

		-- Party role split on VIP escort: closest 2 healthy heroes lead/tether the VIP while the other 1-2 sweep mobs ahead/around!
		if (not ui.party_roles or ui.party_roles:Get()) and d > 220 then
			local esc_allies = spot.party_allies(hero, vpos, 1150)
			if #esc_allies >= 3 then
				table.sort(esc_allies, function(a, b)
					local da = (a.pos - vpos):Length2D() + (a.hp < 0.40 and 800 or 0)
					local db = (b.pos - vpos):Length2D() + (b.hp < 0.40 and 800 or 0)
					if math.abs(da - db) > 25 then return da < db end
					return a.id < b.id
				end)
				local my_id = Entity.GetIndex(hero)
				if esc_allies[1].id ~= my_id and esc_allies[2].id ~= my_id then
					local anchor = vpos
					if rock_pos and rock_d > 300 then
						local rx, ry = rock_pos.x - vpos.x, rock_pos.y - vpos.y
						local rl = math.max(1, math.sqrt(rx * rx + ry * ry))
						anchor = Vector(vpos.x + rx / rl * math.min(340, rl * 0.5), vpos.y + ry / rl * math.min(340, rl * 0.5), pos.z)
					end
					return spot.guard_perimeter(hero, anchor, 230, 520, "escort guard")
				end
			end
		end

		-- Link with VIP if unlinked
		if not leading then
			if d <= 185 then
				run.escort_vip, run.escort_since, run.escort_waiting = vip, t_esc, nil
				ew.vx, ew.vy, ew.t = vpos.x, vpos.y, t_esc
				talk_to(vip)
				return true
			end
			if d > 280 and ui.fight:Get() and #fight.enemies(hero, pos, 700) > 0 then
				objective_walk(hero, vpos, 165, {smooth_walk = true, pull = 2.0})
			else
				talk_to(vip)
			end
			return true
		end
		-- Smooth hysteresis tether (eliminates 100cm -> stop -> 30cm -> stop micro-jitter!):
		-- only pause to let VIP catch up once >500u ahead, and resume walking smoothly at <=340u!
		if d > 500 then
			run.escort_waiting = true
		elseif d <= 340 then
			run.escort_waiting = nil
		end
		if run.escort_waiting then
			if d > 580 or not vip_moving then
				-- Truly too far or VIP stopped: step back toward VIP smoothly
				objective_walk(hero, vpos, 260, {smooth_walk = true, pull = 2.0})
			else
				-- VIP is actively running toward us: hold position cleanly & fight nearby mobs instead of oscillating!
				local units = ui.fight:Get() and fight.enemies(hero, pos, 850) or {}
				if #units > 0 then
					objective_walk(hero, pos, 180, {circle_hold = true, hold_r = 180, center_r = 80})
				end
			end
			return true
		end

		-- 2) Lead the VIP to the nearest crystal with a LONG smooth lookahead (click far down the A* path,
		-- NEVER `vpos + 280u` right in front of the hero's feet, so the hero walks continuously without stops!)
		if rock_pos then
			run.escort_roam = nil
			if rock_d > 225 then
				local wp = waypoint(pos, rock_pos)
				local dx, dy = wp.x - pos.x, wp.y - pos.y
				local len = math.sqrt(dx * dx + dy * dy)
				local lead_pt = rock_pos
				if len > 120 and (wp - rock_pos):Length2D() > 140 then
					lead_pt = wp
				elseif len > 720 then
					local cand = Vector(pos.x + dx / len * 680, pos.y + dy / len * 680, pos.z)
					if GridNav.IsTraversable(cand) then lead_pt = cand end
				end
				objective_walk(hero, lead_pt, 120, {smooth_walk = true, pull = 2.1, fight_r = 750})
				return true
			end
			-- VIP is at the crystal mining/hitting it: help attack if hostile, otherwise defend VIP inside a ring!
			if rock_npc and not Entity.IsSameTeam(hero, rock_npc)
				and not NPC.HasState(rock_npc, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE or 8)
				and ui.fight:Get() and #fight.enemies(hero, pos, 420) == 0 then
				attack(rock_npc)
			else
				objective_walk(hero, vpos, 220, {circle_hold = true, hold_r = 240, center_r = 110})
			end
			return true
		end

		-- 3) No crystal visible yet (hidden in fog of war): roam smoothly in big arcs while keeping VIP tethered
		local roam = run.escort_roam
		if roam and (t_esc >= roam.until_t or (roam.pos - pos):Length2D() < 180) then
			roam = nil
			run.escort_roam = nil
		end
		if not roam then
			local ang_idx = ((run.escort_roam_i or 0) % 8)
			run.escort_roam_i = ang_idx + 1
			local best_p = nil
			for step_i = 0, 7 do
				local a = ((ang_idx + step_i) % 8) * 0.78539816
				for _, rr in ipairs({920, 680, 480}) do
					local cand = Vector(vpos.x + math.cos(a) * rr, vpos.y + math.sin(a) * rr, vpos.z)
					if GridNav.IsTraversable(cand) then
						best_p = cand
						break
					end
				end
				if best_p then break end
			end
			if best_p then
				roam = {pos = best_p, until_t = t_esc + 7.5}
				run.escort_roam = roam
			end
		end
		if roam then
			objective_walk(hero, roam.pos, 140, {smooth_walk = true, pull = 2.0, fight_r = 750})
			return true
		end
		objective_walk(hero, vpos, 220, {circle_hold = true, hold_r = 220, center_r = 95})
		return true
	end
	return false
end
--#endregion

--#region Sideshows
-- Bonus rounds. Their props aren't in the mode's unit files, so with the debug log on every
-- sideshow logs what is on the field.
local side = {
	next_scan = 0,
	hazards = {},   -- [idx] = {pos=Vec, r=num, expires=t, name=str, entity=ent, ent_id=id}
	rewards = {},   -- [idx] = {pos=Vec, land_pos=Vec, val=num, expires=t, name=str, entity=ent, ent_id=id, is_globe_drop=bool, bad=bool}
	pads = {},      -- [idx] = {pos=Vec, expires=t, name=str}
	projs = {},     -- [handle] = {x,y,vx,vy,t,life}
	seen_fx = {},   -- one-shot debug log of unique bonus particle names
	pick_ents = {},
	prop_ents = {},
	globe = {enc = nil, center = nil, min_x = 0, max_x = 0, min_y = 0, max_y = 0, safe_r = 680, grid_ok = true, mounted_cal = false, prev_pos = nil, prev_t = 0, vel_x = 0, vel_y = 0, wind_x = 0, wind_y = 0, cmd_dx = 0, cmd_dy = 0, cmd_t = 0, logged = false, mount_flip = 0, fx_spots = {}, room_o = nil, explore_pt = nil, explored = {}, mount_try = 0, mount_step_t = 0},
	cannon_ready_since = nil,
	rope_still_since = nil,
	rope_last_pos = nil,
	mbox_ready_since = nil,
	live_enc = nil, -- encounter whose first reward particle was seen; marks the round as live
}

function side.reset_fx()
	side.hazards, side.rewards, side.pads, side.projs, side.seen_fx = {}, {}, {}, {}, {}
	side.pick_ents, side.prop_ents, side.next_ent_scan = {}, {}, 0
	side.cannon_ready_since, side.rope_still_since, side.rope_last_pos, side.mbox_ready_since = nil, nil, nil, nil
	side.cannon_open, side.cannon_mounted, side.cannon_done, side.globe_done, side.uni_done, side.rope_done, side.brawl_done = false, false, false, false, false, false, false
	side.cannon_was_ready, side.cannon_ready_pos, side.cannon_ready_last_t, side.cannon_prev_pos = false, nil, nil, nil
	side.cannon_click_t, side.cannon_try, side.cannon_tgt, side.cannon_bad, side.cannon_mount_id, side.cannon_mount_since, side.cannon_diag_logged, side.cannon_ent_refresh = 0, 0, nil, {}, nil, nil, false, nil
	side.uni_open, side.uni_was_ready, side.uni_ready_pos, side.uni_ready_last_t, side.uni_prev_pos = false, false, nil, nil, nil
	side.uni_bad, side.uni_tgt, side.uni_mount_id, side.uni_mount_since, side.uni_mount_flip = {}, nil, nil, nil, 0
	side.post_loot_since, side.uni_exit_open_t, side.uni_exit_pos, side.uni_exit_still_t = nil, nil, nil, nil
	side.live_enc = nil
	side.mbox_tries, side.mbox_bad, side.mbox_pos, side.mbox_last_move, side.mbox_saw_move = nil, nil, nil, nil, nil
	side.mbox_started, side.mbox_saw_boxes, side.mbox_done, side.mbox_wait, side.mbox_mode, side.mbox_saw_spell, side.mbox_spell_has_charges = false, false, false, nil, nil, false, false
	run.rope_fresh = true
	run.had_crystal_at, run.crystal_yield_until = nil, nil
	run.mbox_picking = false
	shared.mbox_pick_phase = nil
	shared.selfplay_mystery_until = nil
	shared.in_mystery_round = nil
	side.globe = {enc = nil, center = nil, min_x = 0, max_x = 0, min_y = 0, max_y = 0, safe_r = 680, grid_ok = true, mounted_cal = false, prev_pos = nil, prev_t = 0, vel_x = 0, vel_y = 0, wind_x = 0, wind_y = 0, cmd_dx = 0, cmd_dy = 0, cmd_t = 0, logged = false, mount_flip = 0, open = false, mounted_ever = false, was_ready = false, ready_pos = nil, ready_last_t = nil, prev_scan_pos = nil, bad_mounts = {}, tgt = nil, mount_id = nil, mount_since = nil, fx_spots = {}, room_o = nil, explore_pt = nil, explored = {}, mount_try = 0, mount_step_t = 0}
end
run.side_reset = side.reset_fx
run.mbox_on_notif = function(nt)
	side.mbox_started = true
	if nt == 18 then
		side.mbox_done = false
		side.mbox_wait, side.mbox_tries, side.mbox_bad = nil, nil, nil
	elseif nt == 7 then
		side.mbox_done = false
		side.mbox_wait = nil
	end
end

local function side_resolve_ent(ent, id)
	if ent and Entity.IsEntity and Entity.IsEntity(ent) and Entities.Contains(ent) then
		return ent
	end
	if type(id) == "number" and math.floor(id) == id and id >= 0 and id < 32768 and Entity.Get then
		local ok, e = pcall(Entity.Get, id)
		if ok and e and Entity.IsEntity(e) and Entities.Contains(e) and Entity.GetIndex(e) == id then
			return e
		end
	end
	return nil
end

local function side_ent_pos(entry)
	if not entry then return nil end
	local e = side_resolve_ent(entry.entity, entry.ent_id)
	if e and not Entity.IsDormant(e) then
		entry.entity = e
		local ok, o = pcall(Entity.GetAbsOrigin, e)
		if ok and o and (o.x ~= 0 or o.y ~= 0) and o:Length() < math.huge then
			return o
		end
	end
	if entry.land_pos then return entry.land_pos end
	return entry.pos
end

local function side_is_globe_drop_fx(nm)
	return nm:find("rolling_globe_drop", 1, true) ~= nil
		or nm:find("globe_drop", 1, true) ~= nil
		or nm:find("globe_prize", 1, true) ~= nil
		or nm:find("globe_reward", 1, true) ~= nil
		or nm:find("globe_pickup", 1, true) ~= nil
end

local function side_is_reward_fx(nm)
	if side_is_globe_drop_fx(nm) then return true end
	return nm:find("coin", 1, true) ~= nil or nm:find("tome", 1, true) ~= nil
		or nm:find("life_pickup", 1, true) ~= nil or nm:find("gold_pickup", 1, true) ~= nil
		or nm:find("gold_bag", 1, true) ~= nil or nm:find("bag_of_gold", 1, true) ~= nil
		or nm:find("xp_pickup", 1, true) ~= nil or nm:find("attribute_tome", 1, true) ~= nil
		or nm:find("jackpot", 1, true) ~= nil or nm:find("prize", 1, true) ~= nil
		or nm:find("reward", 1, true) ~= nil or nm:find("treasure", 1, true) ~= nil
		or nm:find("loot_drop", 1, true) ~= nil or nm:find("bonus_drop", 1, true) ~= nil
		or nm:find("star_pickup", 1, true) ~= nil or nm:find("candy", 1, true) ~= nil
		or (nm:find("pickup", 1, true) ~= nil and not nm:find("bomb", 1, true) and not nm:find("hazard", 1, true))
end

local function side_decode_globe_cp2(v)
	-- Matches Valve's rolling_globe_drop.vpcf CP2 encoding (same particle used in Mystery Box):
	-- (0, 0.7)=150 gold, (0, 1.5)=500 gold, (1, *)=XP/small prize, (2, 1)=+3 stats tome, (3, 1)=extra life
	if not v then return 50, nil, false end
	local x, y = v.x, v.y
	if math.abs(x - 3) < 0.08 then return 180, "life", false end
	if math.abs(x - 2) < 0.08 then return 135, "tome+3", false end
	if math.abs(x) < 0.08 and y >= 1.2 then return 120, "gold500", false end
	if math.abs(x) < 0.08 and y >= 0.3 then return 72, "gold150", false end
	if math.abs(x - 1) < 0.08 then return 60, "drop_xp", false end
	if x < -0.1 or x > 3.5 then return 0, "unknown_cp2", true end
	return 52, "globe_drop", false
end

function side.on_particle_create(data)
	if not (data and data.index) then return end
	local nm = ((data.fullName or data.name) or ""):lower()
	if nm == "" then return end
	local t = now()
	local enc = run.encounter or ""
	-- Track glowing start pads / pressure plates in airlocks and bonus pre-start
	if run.in_airlock or enc:find("^bonus_") then
		if nm:find("pressure_plate", 1, true) or nm:find("start_pad", 1, true) or nm:find("ready_pad", 1, true)
			or nm:find("press_button", 1, true) or (nm:find("dark_carnival", 1, true) and (nm:find("button", 1, true) or nm:find("plate", 1, true) or nm:find("pad", 1, true))) then
			side.pads[data.index] = {pos = data.position or nil, expires = t + 30, name = nm}
			return
		end
	end
	local is_gdrop = side_is_globe_drop_fx(nm)
	if enc == "bonus_player_battle" or enc == "bonus_mystery_box" then return end
	if not enc:find("^bonus_") and not (is_gdrop and not run.in_airlock) then return end
	if ui.debug:Get() and not side.seen_fx[nm] then
		side.seen_fx[nm] = true
		log("bonus fx", enc, nm)
	end
	local ent = side_resolve_ent(data.entity, data.entity_id) or side_resolve_ent(data.entityForModifiers, data.entity_for_modifiers_id)
	local eid = data.entity_id or data.entity_for_modifiers_id
	local init_pos = (data.position and (data.position.x ~= 0 or data.position.y ~= 0)) and Vector(data.position.x, data.position.y, data.position.z) or nil
	-- Track minigame reward particles (including Valve's rolling_globe_drop.vpcf!)
	if side_is_reward_fx(nm) and not nm:find("bomb", 1, true) and not nm:find("hazard", 1, true) and not nm:find("trap", 1, true) then
		local val = nm:find("life", 1, true) and 170
			or (nm:find("tome", 1, true) and 125
			or ((nm:find("gold_bag", 1, true) or nm:find("bag_of_gold", 1, true) or nm:find("jackpot", 1, true)) and 95
			or (is_gdrop and 65 or (nm:find("gold", 1, true) and 60 or 40))))
		side.rewards[data.index] = {
			pos = init_pos, land_pos = nil, val = val,
			expires = t + (is_gdrop and 35 or 18),
			name = nm, entity = ent, ent_id = eid,
			is_globe_drop = is_gdrop, bad = false,
		}
		-- first reward particle of this encounter => the round is live (used to skip pre-open behavior)
		side.live_enc = enc
		return
	end
	-- Track bomb / meteor / ground-warning / AoE hazard particles in rolling globe / unicycle / bonus rooms
	if nm:find("bomb", 1, true) or nm:find("meteor", 1, true) or nm:find("warning", 1, true)
		or nm:find("telegraph", 1, true) or nm:find("target_ground", 1, true) or nm:find("ground_marker", 1, true)
		or nm:find("marker_red", 1, true) or nm:find("danger", 1, true) or nm:find("explosion", 1, true)
		or nm:find("anvil", 1, true) or nm:find("aoe_indicator", 1, true) or nm:find("hazard", 1, true)
		or nm:find("ring_red", 1, true) or nm:find("fire_patch", 1, true) or nm:find("lava", 1, true)
		or nm:find("spike", 1, true) or nm:find("mine", 1, true) or nm:find("saw", 1, true)
		or nm:find("pie_splat", 1, true) or nm:find("banana", 1, true) or nm:find("whoopee", 1, true) then
		if not nm:find("wind", 1, true) and not nm:find("dust", 1, true) and not nm:find("confetti", 1, true)
			and not nm:find("green", 1, true) and not nm:find("arrow", 1, true) and not nm:find("drop", 1, true) then
			side.hazards[data.index] = {pos = init_pos, r = 190, expires = t + 3.2, name = nm, entity = ent, ent_id = eid}
			return
		end
	end
	-- Track free Rolling Globe overhead indicator / arrow / mount ring particles
	if (enc:find("globe", 1, true) or enc:find("ball", 1, true)) and side.globe then
		local is_ball_fx = (nm:find("globe", 1, true) or nm:find("carnival_ball", 1, true) or nm:find("player_ball", 1, true)
			or nm:find("arrow", 1, true) or nm:find("interact", 1, true) or nm:find("mount", 1, true)
			or nm:find("ring_green", 1, true) or nm:find("overhead", 1, true) or nm:find("start_marker", 1, true))
			and not nm:find("drop", 1, true) and not nm:find("wind", 1, true) and not nm:find("dust", 1, true)
			and not nm:find("confetti", 1, true) and not nm:find("trail", 1, true) and not nm:find("dash", 1, true)
			and not nm:find("firework", 1, true) and not nm:find("balloon", 1, true) and not nm:find("pie", 1, true)
		if is_ball_fx then
			side.globe.fx_spots = side.globe.fx_spots or {}
			side.globe.fx_spots[data.index] = {pos = init_pos, expires = t + 45, name = nm, entity = ent, ent_id = eid}
		end
	end
end

function side.on_particle_update(data)
	if not (data and data.index and data.position) then return end
	local cp = data.controlPoint
	if cp ~= nil and cp ~= 0 and cp ~= 1 and cp ~= 2 then return end
	local p = data.position
	local h = side.hazards[data.index]
	if h then
		if p.x == 0 and p.y == 0 and p.z == 0 then return end
		if cp == 1 and p.x > 60 and p.x < 520 and p.y == 0 and p.z == 0 then
			h.r = math.max(125, math.min(340, p.x))
		elseif cp == 0 or not h.pos then
			h.pos = Vector(p.x, p.y, p.z)
		end
		return
	end
	local rw = side.rewards[data.index]
	if rw then
		if cp == 2 and rw.is_globe_drop then
			local val, lbl, bad = side_decode_globe_cp2(p)
			rw.val, rw.bad = val, bad
			if lbl then rw.name = "globe_drop:" .. lbl end
			if ui.debug:Get() and bad then
				log("globe drop unknown cp2", string.format("x=%.2f y=%.2f z=%.2f", p.x, p.y, p.z))
			end
			return
		end
		if p.x == 0 and p.y == 0 and p.z == 0 then return end
		if cp == 0 then
			rw.pos = Vector(p.x, p.y, p.z)
			rw.expires = now() + (rw.is_globe_drop and 35 or 18)
		elseif cp == 1 and rw.is_globe_drop then
			-- In rolling_globe_drop.vpcf, CP1 can hold the world landing point (far from 0,0)
			if math.abs(p.x) > 120 or math.abs(p.y) > 120 then
				rw.land_pos = Vector(p.x, p.y, p.z)
			end
		elseif not rw.pos and cp ~= 2 then
			rw.pos = Vector(p.x, p.y, p.z)
		end
		return
	end
	if p.x == 0 and p.y == 0 and p.z == 0 then return end
	local pd = side.pads[data.index]
	if pd and (cp == 0 or not pd.pos) then pd.pos = Vector(p.x, p.y, p.z) end
	local gf = side.globe and side.globe.fx_spots and side.globe.fx_spots[data.index]
	if gf and (cp == 0 or not gf.pos) then
		gf.pos = Vector(p.x, p.y, p.z)
		gf.expires = now() + 45
	end
end

function side.on_particle_update_ent(data)
	if not (data and data.index) then return end
	if data.controlPoint ~= nil and data.controlPoint ~= 0 then return end
	local entry = side.rewards[data.index] or side.hazards[data.index]
		or (side.globe and side.globe.fx_spots and side.globe.fx_spots[data.index])
	if not entry then return end
	local e = side_resolve_ent(data.entity, data.entIdx or data.entity_id)
	if e then
		entry.entity = e
		entry.ent_id = Entity.GetIndex(e)
	elseif data.entIdx or data.entity_id then
		entry.ent_id = data.entIdx or data.entity_id
	end
end

function side.on_entity_destroy(ent)
	if not ent then return end
	for k, v in pairs(side.rewards) do
		if v.entity == ent then side.rewards[k] = nil end
	end
	for k, v in pairs(side.hazards) do
		if v.entity == ent then side.hazards[k] = nil end
	end
	if side.globe and side.globe.fx_spots then
		for k, v in pairs(side.globe.fx_spots) do
			if v.entity == ent then side.globe.fx_spots[k] = nil end
		end
	end
end

function side.on_particle_destroy(data)
	if not (data and data.index) then return end
	side.hazards[data.index] = nil
	side.rewards[data.index] = nil
	side.pads[data.index] = nil
	if side.globe and side.globe.fx_spots then
		side.globe.fx_spots[data.index] = nil
	end
end

function side.prune_fx(t)
	for k, v in pairs(side.hazards) do if t > v.expires then side.hazards[k] = nil end end
	for k, v in pairs(side.rewards) do if t > v.expires then side.rewards[k] = nil end end
	for k, v in pairs(side.pads) do if t > v.expires then side.pads[k] = nil end end
	for k, v in pairs(side.projs) do if t - v.t > v.life then side.projs[k] = nil end end
	if side.globe and side.globe.fx_spots then
		for k, v in pairs(side.globe.fx_spots) do if t > v.expires then side.globe.fx_spots[k] = nil end end
	end
end

-- Cached 0.30s: building the lowered modifier-name string per NPC per frame was one of the biggest FPS sinks.
side.mods_cache = side.mods_cache or {n = 0}
function side.all_mods_str(npc)
	local t = now()
	local key = Entity.GetIndex and Entity.GetIndex(npc) or tostring(npc)
	local cache = side.mods_cache
	local hit = cache[key]
	if hit and hit.e == npc and t < hit.until_t then return hit.s end
	local ok, ms = pcall(NPC.GetModifiers, npc)
	local s = ""
	if ok and ms then
		local out = {}
		for _, m in ipairs(ms) do
			local mn = Modifier.GetName(m)
			if mn and mn ~= "" then out[#out + 1] = mn:lower() end
		end
		s = table.concat(out, " ")
	end
	cache[key] = {s = s, e = npc, until_t = t + 0.30}
	cache.n = (cache.n or 0) + 1
	if cache.n > 420 then side.mods_cache = {n = 0} end
	return s
end

function side.is_hazard_str(s)
	if not s or s == "" then return false end
	if s:find("rolling_globe_drop", 1, true) or s:find("globe_drop", 1, true)
		or s:find("coin", 1, true) or s:find("tome", 1, true) or s:find("life_pickup", 1, true)
		or s:find("gold_bag", 1, true) or s:find("bag_of_gold", 1, true) or s:find("xp_pickup", 1, true)
		or s:find("reward", 1, true) or s:find("prize", 1, true) or s:find("shield", 1, true)
		or s:find("boost", 1, true) or s:find("speed_pad", 1, true) or s:find("checkpoint", 1, true) then
		return false
	end
	return s:find("banana", 1, true) ~= nil or s:find("peel", 1, true) ~= nil
		or s:find("slip", 1, true) ~= nil or s:find("trip_", 1, true) ~= nil
		or s:find("bomb", 1, true) ~= nil
		or s:find("barrel", 1, true) ~= nil or s:find("cone", 1, true) ~= nil
		or s:find("spike", 1, true) ~= nil or s:find("mine", 1, true) ~= nil
		or s:find("trap", 1, true) ~= nil or s:find("hazard", 1, true) ~= nil
		or s:find("pie_splat", 1, true) ~= nil or s:find("pie_", 1, true) ~= nil
		or s:find("oil", 1, true) ~= nil or s:find("slime", 1, true) ~= nil
		or s:find("puddle", 1, true) ~= nil or s:find("saw", 1, true) ~= nil
		or s:find("wheel", 1, true) ~= nil or s:find("meteor", 1, true) ~= nil
		or s:find("anvil", 1, true) ~= nil or s:find("obstacle", 1, true) ~= nil
		or s:find("danger", 1, true) ~= nil or s:find("warning", 1, true) ~= nil
		or s:find("explod", 1, true) ~= nil or s:find("fire_", 1, true) ~= nil
		or s:find("lava", 1, true) ~= nil or s:find("poison", 1, true) ~= nil
		or s:find("laser", 1, true) ~= nil or s:find("stun", 1, true) ~= nil
		or s:find("boulder", 1, true) ~= nil or s:find("rock_", 1, true) ~= nil
		or s:find("dummy_block", 1, true) ~= nil or s:find("barricade", 1, true) ~= nil
		or s:find("bumper", 1, true) ~= nil or s:find("hay_bale", 1, true) ~= nil
		or s:find("mud", 1, true) ~= nil or s:find("red_ring", 1, true) ~= nil
		or s:find("whoopee", 1, true) ~= nil or s:find("skull", 1, true) ~= nil
		or s:find("curse", 1, true) ~= nil
end

function side.reward_value(s)
	if not s or s == "" then return 0 end
	if side.is_hazard_str(s) then return 0 end
	if s:find("life", 1, true) or s:find("aegis", 1, true) or s:find("heart", 1, true) then return 165 end
	if s:find("tome", 1, true) or s:find("attribute", 1, true) or s:find("book", 1, true) then return 125 end
	if s:find("jackpot", 1, true) or s:find("chest", 1, true) or s:find("big_coin", 1, true) or s:find("mega", 1, true) or s:find("treasure", 1, true) or s:find("cheese", 1, true) then return 105 end
	if s:find("gold_bag", 1, true) or s:find("bag_of_gold", 1, true) or s:find("big_gold", 1, true) then return 95 end
	if s:find("rolling_globe_drop", 1, true) or s:find("globe_drop", 1, true) then return 72 end
	if s:find("gold", 1, true) or s:find("star", 1, true) or s:find("gem", 1, true) or s:find("ticket", 1, true) or s:find("crown", 1, true) or s:find("trophy", 1, true) or s:find("cog", 1, true) then return 62 end
	if s:find("xp_pickup", 1, true) or s:find("_xp", 1, true) or s:find("xp_", 1, true) or s:find("wisdom", 1, true) or s:find("rune", 1, true) then return 55 end
	if s:find("boost", 1, true) or s:find("turbo", 1, true) or s:find("speed_pad", 1, true) or s:find("magnet", 1, true) or s:find("shield_pick", 1, true) then return 46 end
	if s:find("coin", 1, true) or s:find("ring", 1, true) or s:find("pickup", 1, true) or s:find("candy", 1, true) or s:find("prize", 1, true) or s:find("reward", 1, true) or s:find("loot", 1, true) or s:find("gift", 1, true) or s:find("present", 1, true) or s:find("bag", 1, true) or s:find("_drop", 1, true) or s:find("checkpoint", 1, true) then return 42 end
	return 0
end

local function side_add_reward(rewards, o, val, tag)
	if not o or val <= 0 then return end
	-- Deduplicate particle + entity for the same pickup within 65u, keeping highest value
	for _, r in ipairs(rewards) do
		local dx, dy = r.pos.x - o.x, r.pos.y - o.y
		if dx * dx + dy * dy <= 65 * 65 then
			if val > r.val then r.val, r.tag, r.pos = val, tag, o end
			return
		end
	end
	rewards[#rewards + 1] = {pos = o, val = val, tag = tag}
end

function side.scan_pickups_and_hazards(hero, pos, max_r)
	local t = now()
	local hp_pct = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
	local mp_pct = NPC.GetMana(hero) / math.max(1, NPC.GetMaxMana(hero))
	-- Short-lived reuse of the previous scan (position-and-encounter bound): halves the per-frame NPC sweep cost.
	local sc = side.scan_cache
	if sc and (t - sc.t) < 0.12 and (pos.x - sc.px) ^ 2 + (pos.y - sc.py) ^ 2 < 70 * 70
		and sc.enc == (run.encounter or "") and sc.max_r == max_r then
		-- shallow copies so callers can append safely without polluting the cached tables
		local rw2, hz2 = {}, {}
		for i = 1, #sc.rewards do rw2[i] = sc.rewards[i] end
		for i = 1, #sc.hazards do hz2[i] = sc.hazards[i] end
		return rw2, hz2
	end
	side.prune_fx(t)
	local rewards, hazards = {}, {}
	local team = Entity.GetTeamNum(hero)
	local enc = (run.encounter or ""):lower()
	local is_globe_enc = enc:find("globe", 1, true) ~= nil or enc:find("ball", 1, true) ~= nil
	for _, npc in ipairs(fight.world()) do
		if npc ~= hero and not NPC.IsHero(npc) and not Entity.IsDormant(npc) then
			local o = Entity.GetAbsOrigin(npc)
			if o and (o - pos):Length2D() <= max_r and math.abs((o.z or pos.z) - pos.z) <= 450 then
				local un = (NPC.GetUnitName(npc) or ""):lower()
				local ms = side.all_mods_str(npc)
				local mdl = ""
				if Entity.GetModelName then
					local ok_m, m_res = pcall(Entity.GetModelName, npc)
					if ok_m and type(m_res) == "string" then mdl = m_res:lower() end
				end
				local both = un .. " " .. ms .. " " .. mdl
				local skip_npc = un:find("shopkeeper", 1, true) or un:find("event_npc", 1, true)
					or un:find("ringmaster_box", 1, true) or un:find("press_button", 1, true)
					or un:find("airlock", 1, true) or un:find("crowd", 1, true) or un:find("audience", 1, true)
				local is_mount_unit = un:find("unicycle", 1, true) or un:find("cannon", 1, true)
					or un:find("balloon", 1, true)
					or ((un:find("globe", 1, true) or un:find("sphere", 1, true) or un:find("ball", 1, true))
						and not un:find("drop", 1, true) and not un:find("pickup", 1, true) and not un:find("bomb", 1, true))
				local rv = (not skip_npc and not is_mount_unit) and side.reward_value(both) or 0
				if rv > 0 then
					side_add_reward(rewards, o, rv, un ~= "" and un or "npc_rw")
				elseif side.is_hazard_str(both) and not is_mount_unit then
					local vx, vy = 0, 0
					if Entity.IsAlive(npc) then
						local _, _, mvx, mvy = fight.motion(npc)
						vx, vy = mvx or 0, mvy or 0
					end
					hazards[#hazards + 1] = {pos = o, vx = vx, vy = vy, r = both:find("bomb", 1, true) and 205 or 150, tag = un}
				elseif not is_globe_enc and Entity.IsAlive(npc) and Entity.GetTeamNum(npc) ~= team
					and un ~= "npc_dota_thinker" and not skip_npc and not is_mount_unit
					and not un:find("drop", 1, true) and not un:find("pickup", 1, true) then
					-- Only treat unknown enemy NPCs as hazards if they aren't harmless passive pickup dummies
					local st_inv = Enum.ModifierState and Enum.ModifierState.MODIFIER_STATE_INVULNERABLE
					local st_uns = Enum.ModifierState and Enum.ModifierState.MODIFIER_STATE_UNSELECTABLE
					local invuln = st_inv ~= nil and NPC.HasState(npc, st_inv)
					local unsel = st_uns ~= nil and NPC.HasState(npc, st_uns)
					if not (invuln and unsel) then
						local _, _, mvx, mvy = fight.motion(npc)
						hazards[#hazards + 1] = {pos = o, vx = mvx or 0, vy = mvy or 0, r = 150, tag = un}
					end
				end
			end
		end
	end
	-- Physical dropped coins / gold bags / tomes / lives / runes / dynamic props (cached 0.25s)
	if t >= (side.next_ent_scan or 0) then
		side.next_ent_scan = t + 0.25
		local plist, props, hprops, mcounts, hmcounts = {}, {}, {}, {}, {}
		for _, e in ipairs(fight.entities()) do
			local cn = Entity.GetClassName(e) or ""
			local lcn = cn:lower()
			if cn == "CDOTA_DarkCarnival_Pickup" or cn == "C_DOTA_DarkCarnival_Pickup"
				or cn == "CDOTA_Item_Physical" or cn == "C_DOTA_Item_Physical"
				or cn == "CDOTA_Item_Rune" or cn == "C_DOTA_Item_Rune"
				or lcn:find("pickup", 1, true) or lcn:find("goldbag", 1, true)
				or lcn:find("globedrop", 1, true) or lcn:find("treasure", 1, true)
				or lcn:find("banana", 1, true) or lcn:find("hazard", 1, true) then
				plist[#plist + 1] = e
			elseif Entity.GetModelName and (cn == "CDynamicProp" or cn == "C_DynamicProp" or cn == "CBaseModelEntity" or cn == "C_BaseModelEntity") and not Entity.IsDormant(e) then
				local ok_m, mn = pcall(Entity.GetModelName, e)
				if ok_m and type(mn) == "string" and mn ~= "" then
					local lmn = mn:lower()
					local is_bg = lmn:find("tree", 1, true) or lmn:find("wall", 1, true)
						or lmn:find("banner", 1, true) or lmn:find("lamp", 1, true)
						or lmn:find("tent", 1, true) or lmn:find("fence", 1, true)
						or lmn:find("bridge", 1, true) or lmn:find("floor", 1, true)
						or lmn:find("gear", 1, true) or lmn:find("arrow", 1, true)
						or lmn:find("crowd", 1, true) or lmn:find("arch", 1, true)
					if not is_bg and (lmn:find("banana", 1, true) or lmn:find("peel", 1, true)
						or lmn:find("bomb", 1, true) or lmn:find("cone", 1, true)
						or lmn:find("whoopee", 1, true) or lmn:find("oil", 1, true)
						or lmn:find("puddle", 1, true) or lmn:find("spike", 1, true)
						or lmn:find("mine", 1, true) or lmn:find("hay_bale", 1, true)
						or lmn:find("pie_splat", 1, true) or lmn:find("barricade", 1, true)) then
						hmcounts[lmn] = (hmcounts[lmn] or 0) + 1
						hprops[#hprops + 1] = {e = e, m = lmn}
					elseif not is_bg and not lmn:find("wheel", 1, true) and side.reward_value(lmn) > 0 then
						mcounts[lmn] = (mcounts[lmn] or 0) + 1
						props[#props + 1] = {e = e, m = lmn}
					end
				end
			end
		end
		-- Reject repetitive background map decorations (>14 copies of same reward prop model, >60 for hazards)
		local filtered_props, filtered_hprops = {}, {}
		for _, pr in ipairs(props) do
			if (mcounts[pr.m] or 0) <= 14 then filtered_props[#filtered_props + 1] = pr end
		end
		for _, hp in ipairs(hprops) do
			if (hmcounts[hp.m] or 0) <= 60 then filtered_hprops[#filtered_hprops + 1] = hp end
		end
		side.pick_ents = plist
		side.prop_ents = filtered_props
		side.haz_props = filtered_hprops
	end
	for _, pe in ipairs(side.pick_ents or {}) do
		if Entities.Contains(pe) and not Entity.IsDormant(pe) then
			local o = Entity.GetAbsOrigin(pe)
			if o and (o - pos):Length2D() <= max_r and math.abs((o.z or pos.z) - pos.z) <= 420 then
				local val, tag = 58, "dc_pickup"
				local cn_l = (Entity.GetClassName(pe) or ""):lower()
				local ok_in, inm = pcall(function()
					if PhysicalItems and PhysicalItems.GetItem then
						local it = PhysicalItems.GetItem(pe)
						if it then return Ability.GetName(it) or "" end
					end
					if Entity.GetModelName then return Entity.GetModelName(pe) or "" end
					return ""
				end)
				local mdl_l = ""
				if Entity.GetModelName then
					local ok_mm, mm = pcall(Entity.GetModelName, pe)
					if ok_mm and type(mm) == "string" then mdl_l = mm:lower() end
				end
				local full_s = cn_l .. " " .. ((ok_in and type(inm) == "string") and inm:lower() or "") .. " " .. mdl_l
				-- CRITICAL: Never classify dropped bananas / peels / traps / bombs as rewards!
				if side.is_hazard_str(full_s) then
					local hr = full_s:find("bomb", 1, true) and 205 or 150
					hazards[#hazards + 1] = {pos = o, vx = 0, vy = 0, r = hr, tag = "haz_pick:" .. full_s:sub(1, 32)}
				else
					if ok_in and type(inm) == "string" and inm ~= "" then
						local rv = side.reward_value(inm:lower())
						if rv > val then val = rv end
						tag = inm:lower()
					end
					side_add_reward(rewards, o, val, tag)
				end
			end
		end
	end
	-- Direct PhysicalItems / Runes APIs (catches dropped bags/tomes/runes even if class name differs)
	if PhysicalItems and PhysicalItems.GetAll then
		local ok_pi, pilist = pcall(PhysicalItems.GetAll)
		if ok_pi and type(pilist) == "table" then
			for _, pi in ipairs(pilist) do
				if pi and not Entity.IsDormant(pi) then
					local o = Entity.GetAbsOrigin(pi)
					if o and (o - pos):Length2D() <= max_r and math.abs((o.z or pos.z) - pos.z) <= 420 then
						local rv, tag, is_hz = 65, "phys_item", false
						local ok_it, it = pcall(function() return PhysicalItems.GetItem and PhysicalItems.GetItem(pi) end)
						local nm = (ok_it and it and (Ability.GetName(it) or ""):lower()) or ""
						local mdl_l = ""
						if Entity.GetModelName then
							local ok_mm, mm = pcall(Entity.GetModelName, pi)
							if ok_mm and type(mm) == "string" then mdl_l = mm:lower() end
						end
						if side.is_hazard_str(nm .. " " .. mdl_l) then
							is_hz = true
						elseif nm ~= "" then
							tag = nm
							local v2 = side.reward_value(nm)
							if v2 > 0 then rv = v2 end
						end
						if is_hz then
							hazards[#hazards + 1] = {pos = o, vx = 0, vy = 0, r = 155, tag = nm ~= "" and nm or "phys_haz"}
						else
							side_add_reward(rewards, o, rv, tag)
						end
					end
				end
			end
		end
	end
	if Runes and Runes.GetAll then
		local ok_rn, rlist = pcall(Runes.GetAll)
		if ok_rn and type(rlist) == "table" then
			-- Regeneration runes are emergency healing: only detour for them below 50% HP/mana.
			-- Every other rune (haste, illusion, damage, shield, XP, arcane, custom buffs) is auto-picked.
			local regen_type = Enum and Enum.RuneType and Enum.RuneType.DOTA_RUNE_REGENERATION or 4
			for _, rn in ipairs(rlist) do
				if rn and not Entity.IsDormant(rn) then
					local o = Entity.GetAbsOrigin(rn)
					if o and (o - pos):Length2D() <= max_r and math.abs((o.z or pos.z) - pos.z) <= 380 then
						local is_regen = false
						if Rune and Rune.GetRuneType then
							local ok_rt, rt = pcall(Rune.GetRuneType, rn)
							is_regen = ok_rt and rt == regen_type
						end
						if not (is_regen and hp_pct >= 0.5 and mp_pct >= 0.5) then
							side_add_reward(rewards, o, is_regen and 72 or 68, "rune")
						end
					end
				end
			end
		end
	end
	for _, pr in ipairs(side.prop_ents or {}) do
		if Entities.Contains(pr.e) and not Entity.IsDormant(pr.e) then
			local o = Entity.GetAbsOrigin(pr.e)
			if o and (o - pos):Length2D() <= max_r and math.abs((o.z or pos.z) - pos.z) <= 220 then
				side_add_reward(rewards, o, side.reward_value(pr.m), pr.m)
			end
		end
	end
	for _, hp in ipairs(side.haz_props or {}) do
		if Entities.Contains(hp.e) and not Entity.IsDormant(hp.e) then
			local o = Entity.GetAbsOrigin(hp.e)
			if o and (o - pos):Length2D() <= max_r and math.abs((o.z or pos.z) - pos.z) <= 240 then
				local hr = hp.m:find("bomb", 1, true) and 195 or ((hp.m:find("banana", 1, true) or hp.m:find("peel", 1, true)) and 145 or 130)
				hazards[#hazards + 1] = {pos = o, vx = 0, vy = 0, r = hr, tag = "prop_haz"}
			end
		end
	end
	-- Particle-tracked rewards (incl. rolling_globe_drop.vpcf with live entity position!) & bomb telegraphs
	-- Note: falling sky-drops can have high Z (>650u above planks) while their XY is already the landing spot!
	for _, rw in pairs(side.rewards) do
		if not rw.bad then
			local ro = side_ent_pos(rw)
			local max_dz = rw.is_globe_drop and 3200 or 700
			if ro and (ro - pos):Length2D() <= max_r and math.abs((ro.z or pos.z) - pos.z) <= max_dz then
				side_add_reward(rewards, ro, rw.val or 55, rw.name or "fx_rw")
			end
		end
	end
	for _, hz in pairs(side.hazards) do
		local ho = side_ent_pos(hz)
		if ho and (ho - pos):Length2D() <= max_r then
			hazards[#hazards + 1] = {pos = ho, vx = 0, vy = 0, r = hz.r or 185, tag = hz.name}
		end
	end
	-- Active linear projectiles predicted ahead
	for _, pr in pairs(side.projs) do
		local dt = t - pr.t
		local cx, cy = pr.x + pr.vx * dt, pr.y + pr.vy * dt
		if fight.dist(cx, cy, pos.x, pos.y) <= max_r then
			hazards[#hazards + 1] = {pos = Vector(cx, cy, pos.z), vx = pr.vx, vy = pr.vy, r = 135, tag = "proj"}
		end
	end
	side.scan_cache = {t = t, px = pos.x, py = pos.y, enc = (run.encounter or ""), max_r = max_r, rewards = rewards, hazards = hazards}
	return rewards, hazards
end

function side.find_ability_matching(hero, pats)
	for i = 0, 23 do
		local ab = NPC.GetAbilityByIndex(hero, i)
		if ab and not Ability.IsHidden(ab) and Ability.IsActivated(ab) then
			local an = (Ability.GetName(ab) or ""):lower()
			for _, pat in ipairs(pats) do
				if an:find(pat, 1, true) then return ab, an end
			end
		end
	end
	return nil, nil
end

function side.ray_clear_dist(pos, ux, uy, max_d, step)
	step = step or 60
	local d = step
	while d <= max_d do
		local pt = Vector(pos.x + ux * d, pos.y + uy * d, pos.z)
		if not GridNav.IsTraversable(pt) then return d - step end
		d = d + step
	end
	return max_d
end

local function scan_field(hero)
	local t = now()
	if not ui.debug:Get() or t < side.next_scan then return end
	side.next_scan = t + 6
	local pos = Entity.GetAbsOrigin(hero)
	local seen = {}
	for _, npc in ipairs(fight.world()) do
		if npc ~= hero and (Entity.GetAbsOrigin(npc) - pos):Length2D() < 2500 then
			local key = NPC.GetUnitName(npc) .. "/" .. first_modifier(npc)
			seen[key] = (seen[key] or 0) + 1
		end
	end
	local parts = {}
	for key, n in pairs(seen) do parts[#parts + 1] = n .. "x " .. key end
	table.sort(parts)
	log("field", run.encounter, table.concat(parts, ", "))
	local spells = {}
	for i = 0, 23 do
		local ab = NPC.GetAbilityByIndex(hero, i)
		if ab and not Ability.IsHidden(ab) then spells[#spells + 1] = Ability.GetName(ab) end
	end
	log("spells", table.concat(spells, ","))
end

-- Cannonball auto-aim/fire REMOVED: Umbrella's Cannonball Auto Fire owns the shooting.
-- The bot only walks to the cannons and mounts (see sideshow_step).

-- Unicycle Derby autoplay REMOVED: Umbrella now plays the race itself (its built-in autoplay).
-- The bot only WALKS to the minigame (see sideshow_step). Fixed track + coin loop code deleted.

-- Rolling Globe autoplay REMOVED: Umbrella's Rolling Globe Helper plays the globe run.
-- The bot only walks to the globe / start and waits out the round (see sideshow_step).

-- Balance Act: Umbrella's Tightrope Helper plays the rope walk. The bot ONLY walks to the green
-- start pad / into the room pre-start (rope_setup), then waits out the walk without ordering anything.
local rope = {logic = nil, surveyed = false, ready_logged = false, start_seen = nil, curtain_open = nil, on_since = nil, was_ready = nil, ready_pos = nil, ready_last_t = nil, enter_since = nil, prev_scan_pos = nil, open_logged = nil, exit_seen = nil, axis = nil, daggers = {}, last_pos = nil, still_since = nil, logged = {}}
local ROPE_WALKING = "modifier_dark_carnival_walking_tight_rope"
local ROPE_READY = "modifier_dark_carnival_tight_rope_ready"


-- start pad relative to the rope's logic unit, learned from the first walk
local rope_pad_offset

-- Generic sideshow / bonus start-button & pressure-plate helper so Self-Play never sits AFK
-- waiting out the 45-60s lobby timer when a minigame requires every player to step on a start pad.
local sready = {enc = "", started = 0, cur = nil, arrived = nil, clicked = false, tried = {}, still = {}, logged = false}
side.sready = sready

function sready.reset(enc)
	sready.enc = enc or ""
	sready.started = now()
	sready.cur = nil
	sready.arrived = nil
	sready.hold_sent = nil
	sready.clicked = false
	sready.tried = {}
	sready.bad_wall = {}
	sready.cooldown = {}
	sready.still = {}
	sready.logged = false
	sready.ref_pos = nil
	sready.holdout_bad = {}
	sready.holdout_cur = nil
	sready.holdout_overlap_since = nil
	sready.holdout_entered_at = nil
end
run.sready_reset = sready.reset

function sready.has_ready_mod(unit, opts)
	if not (unit and Entity.IsAlive(unit)) then return false end
	if opts and opts.rope then
		-- Tight-rope start pads grant ROPE_READY (or PLATE on the launch pad before curtain opens);
		-- ALWAYS ignore stale backstage airlock PLATE and NEVER treat buttons as ready once curtain_open is true!
		if NPC.HasModifier(unit, ROPE_READY) or NPC.HasModifier(unit, ROPE_WALKING) then return true end
		if rope.curtain_open then return false end
		if NPC.HasModifier(unit, PLATE) then
			local upos = Entity.GetAbsOrigin(unit)
			if not upos then return false end
			if plates.is_old_point(upos, 560) then return false end
			if run.stage_start_pos and (upos - run.stage_start_pos):Length2D() < 560 then
				return false
			end
			return true
		end
		return false
	end
	if opts and opts.mystery then
		-- Note: modifier_dark_carnival_mystery_box_silence is applied to ALL heroes upon entering the room
		-- (even at the doorway!), so NEVER treat it as standing on a start button!
		-- Only active PLATE (pressure_plate_standing) outside the old backstage airlock buttons counts as ready.
		if NPC.HasModifier(unit, PLATE) then
			local upos = Entity.GetAbsOrigin(unit)
			if not upos then return false end
			if plates.is_old_point(upos, 430) then return false end
			if run.stage_start_pos and (upos - run.stage_start_pos):Length2D() < 180
				and (now() - (run.stage_start_at or 0)) < 2.0 then
				return false
			end
			return true
		end
		return false
	end
	if opts and opts.cannon then
		-- Ignore stale airlock pressure_plate_standing right after room teleport;
		-- once cannons are open (curtain opened / ejected), start buttons are NEVER valid "ready" states!
		local spell_c = NPC.GetAbility(unit, "dark_carnival_hero_cannonball_fire")
		if spell_c and not Ability.IsHidden(spell_c) and Ability.IsActivated(spell_c) then return true end
		for _, m in ipairs(NPC.GetModifiers(unit) or {}) do
			local mn = (Modifier.GetName(m) or ""):lower()
			if (mn:find("cannonball", 1, true) or mn:find("in_cannon", 1, true))
				and not mn:find("cooldown", 1, true) then
				return true
			end
		end
		if side.cannon_open then return false end
		local upos = Entity.GetAbsOrigin(unit)
		local stale_tp = run.stage_start_pos and upos and (upos - run.stage_start_pos):Length2D() < 260
			and (now() - (run.stage_start_at or 0)) < 2.5
		if stale_tp then return false end
	end
	if opts and opts.globe then
		-- Mounted on a globe = ready; once the globe curtain/round is open, start buttons are NEVER valid ready states!
		if NPC.HasModifier(unit, "modifier_dark_carnival_rolling_globe_on_ball") then
			return true
		end
		local dash_ab = NPC.GetAbility(unit, "dark_carnival_rolling_globe_mad_dash")
		if dash_ab and not Ability.IsHidden(dash_ab) and Ability.IsActivated(dash_ab) then
			return true
		end
		local upos_g = Entity.GetAbsOrigin(unit)
		if upos_g then
			for _, ball in ipairs(plates.get_globe_balls()) do
				if Entities.Contains(ball) then
					local bo = Entity.GetAbsOrigin(ball)
					if bo and (upos_g - bo):Length2D() < 120 and ((upos_g.z or 0) - (bo.z or 0)) >= 70 then
						return true
					end
				end
			end
		end
		for _, m in ipairs(NPC.GetModifiers(unit) or {}) do
			local mn = (Modifier.GetName(m) or ""):lower()
			if mn ~= "" and not mn:find("cooldown", 1, true) and not mn:find("ready", 1, true)
				and not mn:find("souvenir", 1, true) and not mn:find("affix", 1, true)
				and not mn:find("relic", 1, true) and not mn:find("ambient", 1, true)
				and not mn:find("watcher", 1, true) and not mn:find("reward", 1, true)
				and not mn:find("complete", 1, true) and not mn:find("finished", 1, true)
				and not mn:find("snowball", 1, true) and not mn:find("gyroshell", 1, true)
				and not mn:find("rolling_thunder", 1, true) then
				if mn:find("globe", 1, true) or mn:find("rolling", 1, true)
					or mn:find("balance", 1, true) or mn:find("mount", 1, true) or mn:find("vehicle", 1, true) then
					return true
				end
			end
		end
		if side.globe and (side.globe.open or side.globe.mounted_ever) then return false end
		if NPC.HasModifier(unit, PLATE) then
			local upos = Entity.GetAbsOrigin(unit)
			if not upos then return false end
			if plates.is_old_point(upos, 240) then return false end
			if run.stage_start_pos and (upos - run.stage_start_pos):Length2D() < 180
				and (now() - (run.stage_start_at or 0)) < 2.0 then
				return false
			end
			return true
		end
		return false
	end
	if opts and opts.brawl then
		-- Once Brawl fight has started or finished, start buttons are NEVER valid ready states!
		if run.brawl_done or side.brawl_done or (run.brawl_state and (run.brawl_state.started or run.brawl_state.done)) then
			return false
		end
		-- Same clean logic as Mystery Boxes: only active PLATE outside old backstage airlock buttons counts as ready!
		if NPC.HasModifier(unit, PLATE) then
			local upos = Entity.GetAbsOrigin(unit)
			if not upos then return false end
			if plates.is_old_point(upos, 240) then return false end
			if run.stage_start_pos and (upos - run.stage_start_pos):Length2D() < 180
				and (now() - (run.stage_start_at or 0)) < 2.0 then
				return false
			end
			return true
		end
		return false
	end
	if not run.in_airlock and not backstage_open() and not (opts and opts.rope) then
		local upos = Entity.GetAbsOrigin(unit)
		if upos then
			if plates.is_old_point(upos, 520) then return false end
			if plates.start_is_old() and run.stage_start_pos and (upos - run.stage_start_pos):Length2D() < 560 then
				return false
			end
			if run.stage_teleported and run.stage_start_pos and (upos - run.stage_start_pos):Length2D() < 260
				and (now() - (run.stage_start_at or 0)) < 2.5 then
				return false
			end
		end
	end
	if NPC.HasModifier(unit, PLATE) or NPC.HasModifier(unit, ROPE_READY) then return true end
	for _, m in ipairs(NPC.GetModifiers(unit) or {}) do
		local mn = (Modifier.GetName(m) or ""):lower()
		if mn ~= "" and not mn:find("unready", 1, true) and not mn:find("not_ready", 1, true)
			and not mn:find("already", 1, true) and not mn:find("cooldown", 1, true) then
			if mn:find("pressure_plate", 1, true) or mn:find("tight_rope_ready", 1, true)
				or mn:find("ready_pad", 1, true) or mn:find("start_pad", 1, true)
				or mn:find("on_button", 1, true) or mn:find("on_plate", 1, true)
				or mn:find("button_stand", 1, true) or mn:find("plate_stand", 1, true)
				or (mn:find("dark_carnival", 1, true) and (mn:find("ready", 1, true) or mn:find("stand", 1, true))) then
				return true
			end
		end
	end
	return false
end

function sready.was_tried(pt, radius)
	local r = radius or 95
	local t = now()
	for _, tp in ipairs(sready.tried) do
		if (tp - pt):Length2D() < r then return true end
	end
	-- Short-term ban list: a pad we just peeled off because a teammate took it stays banned this stage
	local keep = {}
	for _, cd in ipairs(sready.cooldown or {}) do
		if t < cd.until_t then
			keep[#keep + 1] = cd
			if (cd.pos - pt):Length2D() < r then sready.cooldown = keep return true end
		end
	end
	sready.cooldown = keep
	return false
end

function sready.mark_cooldown(pt, ttl)
	sready.cooldown = sready.cooldown or {}
	sready.cooldown[#sready.cooldown + 1] = {pos = Vector(pt.x, pt.y, pt.z), until_t = now() + (ttl or 6.0)}
end

function sready.occupied(others, pt, radius)
	local r = radius or 118
	for _, o in ipairs(others) do
		if (o.pos - pt):Length2D() < r then return true end
	end
	return false
end

function sready.is_button_unit(name)
	if not name or name == "" then return false end
	if name:find("shopkeeper", 1, true) or name:find("shrine", 1, true) or name:find("thinker", 1, true) then return false end
	return name == "npc_dota_dark_carnival_press_button"
		or name:find("press_button", 1, true) ~= nil
		or name:find("pressure_plate", 1, true) ~= nil
		or name:find("start_pad", 1, true) ~= nil
		or name:find("ready_pad", 1, true) ~= nil
		or name:find("start_button", 1, true) ~= nil
		or name:find("ready_button", 1, true) ~= nil
		or name:find("trigger_pad", 1, true) ~= nil
		or name:find("pedestal", 1, true) ~= nil
		or name:find("lever", 1, true) ~= nil
		or (name:find("dark_carnival", 1, true) ~= nil and (name:find("button", 1, true) ~= nil or name:find("plate", 1, true) ~= nil))
end

function sready.update_peers(hero, t, opts)
	local peers, ready_peers, still_peers = {}, {}, {}
	for _, u in ipairs(fight.world()) do
		if u ~= hero and Entity.IsAlive(u) and NPC.IsHero(u) and not NPC.IsIllusion(u) then
			local idx = Entity.GetIndex(u)
			local p = Entity.GetAbsOrigin(u)
			local is_r = sready.has_ready_mod(u, opts)
			local st = sready.still[idx]
			if not st or (st.pos - p):Length2D() > 35 then
				sready.still[idx] = {pos = p, since = t}
				st = sready.still[idx]
			end
			local info = {unit = u, pos = p, ready = is_r, still_s = t - st.since}
			peers[#peers + 1] = info
			if is_r then ready_peers[#ready_peers + 1] = info end
			if info.still_s >= 2.2 then still_peers[#still_peers + 1] = info end
		end
	end
	return peers, ready_peers, still_peers
end

function sready.is_bad_wall(pt, t)
	if not (sready.bad_wall and pt) then return false end
	local now_t = t or now()
	for _, bw in ipairs(sready.bad_wall) do
		if now_t < bw.until_t and (bw.pos - pt):Length2D() < 115 then return true end
	end
	return false
end

function sready.push_pt(out, pt, prio, npc, click, min_sep, pad_ok)
	if not pt then return end
	if not GridNav.IsTraversable(pt) then
		-- Tightrope room: floor buttons/plates often sit on GridNav-blocked cells but the engine walks
		-- onto them fine (ПКМ). Feasibility-check a snapped neighbour, keep the exact pad point.
		if pad_ok or sready.rope_mode then
			if not spot.snap_walkable(pt, 150) then return end
		else
			return
		end
	end
	local vis = plates.point_visible(pt) ~= false
	-- Reject retired backstage start plates behind walls / closed curtains AND entrance buttons near stage_start_pos!
	-- In Mystery Box the new 1x4 start buttons sit ~250..450u past the entrance curtain (visible & reachable via GridNav),
	-- while old airlock plates sit behind the closed curtain (fogged / unreachable / within 240u of old_al_pts).
	local near_room = sready.brawl_mode or sready.globe_mode
	local old_r = sready.globe_mode and 620
		or (sready.rope_mode and (vis and 560 or 820)
		or (sready.mystery_mode and (vis and 430 or 480)
		or (near_room and (vis and 240 or 750)
		or (sready.exclude_start and (vis and 560 or 900) or (vis and 420 or 820)))))
	if plates.is_old_point(pt, old_r) then return false end
	if sready.exclude_start and run.stage_start_pos then
		local start_ban = (sready.mystery_mode and 200) or (sready.rope_mode and 560) or ((near_room and vis) and 160 or 560)
		if (pt - run.stage_start_pos):Length2D() < start_ban then return false end
	end
	local rpos = sready.ref_pos
	if rpos then
		local max_dz = sready.max_dz or 520
		if math.abs((pt.z or rpos.z) - rpos.z) > max_dz then return false end
		local d = (pt - rpos):Length2D()
		if d > 130 then
			local ok_p, plen = plates.near_path_ok(rpos, pt, 105)
			if not ok_p then return false end
			-- Allow real U/Z corridor detours to visible room buttons while blocking loops into unrelated rooms
			local max_plen = vis and (d * 4.5 + 1600) or (d * 3.0 + 900)
			if plen > max_plen then return false end
		end
		-- Strongly penalize fogged buttons (usually old/next backstage behind a closed curtain),
		-- except verified Mystery Box plates right beside RingmasterBox which may sit at vision edge at t=0.
		if not vis then
			local is_mbox_btn = sready.mystery_mode and prio <= 0.90
			-- Also skip fogged points sitting right behind our room entry spawn (previous backstage airlock!)
			if not is_mbox_btn and run.stage_start_pos and (pt - run.stage_start_pos):Length2D() < 680 then return false end
			prio = prio + (is_mbox_btn and 0.3 or 6.5)
		end
	end
	if sready.is_bad_wall(pt) then return false end
	if sready.was_tried(pt, min_sep or 90) then return false end
	for _, c in ipairs(out) do
		if (c.pos - pt):Length2D() < (min_sep or 75) then return false end
	end
	out[#out + 1] = {pos = pt, prio = prio, npc = npc, click = click == true, vis = vis, pad = pad_ok == true or nil}
	return true
end

function sready.prop_model(e)
	return plates.prop_model(e)
end

function sready.is_button_model(m)
	return plates.is_button_model(m)
end

-- Exact Valve map-lump trigger & button coordinates (extracted from dota_addons/dark_carnival/maps/*.vpk).
-- Rooms are placed by pure world translation (zero rotation), so room_origin + offset gives exact coordinates
-- even when server-side trigger_dota entities (cannon_trigger / player_ball_start / unicycle_start) aren't networked.
sready.MAP_OFFSETS = {
	cannon = {
		logic = "npc_dota_dark_carnival_hero_cannonball",
		pts = { {128, 128, 512}, {128, -128, 512}, {-128, -128, 512}, {-128, 128, 512} },
	},
	globe = {
		logic = "npc_dota_dark_carnival_rolling_globe",
		pts = { {-448, 384, 0}, {-448, -512, 0}, {448, -512, 0}, {448, 448, 0} },
	},
	unicycle = {
		logic = "npc_dota_dark_carnival_unicycle_race",
		pts = { {-1408, -192, 512}, {-1600, -448, 512}, {-1792, -768, 512}, {-1984, -1024, 512} },
	},
	rope = {
		logic = "npc_dota_dark_carnival_tight_rope",
		pts = { {-3520, -291, 0}, {-3520, -102, 0}, {-3520, 104, 0}, {-3520, 296, 0} },
		exit_pts = { {3372, -291, 0}, {3372, -102, 0}, {3372, 104, 0}, {3372, 296, 0} },
	},
	brawl = {
		logic = "npc_dota_dark_carnival_player_battle_arena",
		pts = { {640, -704, 384}, {-704, -640, 384}, {640, 704, 384}, {-640, 640, 384} },
	},
	holdout = {
		bridges_pts = { {128, 576, 128}, {-128, 576, 128}, {128, 832, 128}, {-128, 832, 128} },
		stadium_pts = { {128, -128, 391}, {-128, -128, 391}, {128, 128, 391}, {-128, 128, 391} },
	},
}

function sready.offset_pt(room_o, off, fallback_z)
	local rz = room_o.z or 0
	local oz = off[3] or 0
	local z
	if oz == 0 then
		z = (math.abs(rz) > 32) and rz or (fallback_z or rz)
	elseif math.abs(rz) <= 64 then
		z = rz + oz
	else
		z = oz
	end
	return Vector(room_o.x + off[1], room_o.y + off[2], z)
end

function sready.find_room_origin(hero, kind)
	local cfg = sready.MAP_OFFSETS[kind]
	local pos = Entity.GetAbsOrigin(hero)
	if cfg and cfg.logic then
		local best_o, best_d = nil, 7500
		for _, npc in ipairs(fight.world()) do
			if npc ~= hero and Entity.IsEntity(npc) then
				local un = NPC.GetUnitName(npc)
				if un == cfg.logic then
					local o = Entity.GetAbsOrigin(npc)
					local d = (o - pos):Length2D()
					if d < best_d then best_o, best_d = o, d end
				end
			end
		end
		if best_o then return best_o end
		for _, e in ipairs(fight.entities()) do
			if e ~= hero and Entity.IsEntity(e) then
				local matched = false
				if Entity.GetUnitName then
					local ok_u, un = pcall(Entity.GetUnitName, e)
					if ok_u and un == cfg.logic then matched = true end
				end
				if not matched and Entity.GetUnitDesignerName then
					local ok_d, dn = pcall(Entity.GetUnitDesignerName, e)
					if ok_d and dn == cfg.logic then matched = true end
				end
				if not matched and kind == "globe" then
					local ok_c, cn = pcall(Entity.GetClassName, e)
					if ok_c and type(cn) == "string" then
						local lcn = cn:lower()
						if (lcn:find("rolling_globe", 1, true) or lcn:find("rollingglobe", 1, true) or lcn:find("globetrot", 1, true))
							and not lcn:find("ball", 1, true) then
							matched = true
						end
					end
				end
				if matched then
					local ok_o, o = pcall(Entity.GetAbsOrigin, e)
					if ok_o and o then
						local d = (o - pos):Length2D()
						if d < best_d then best_o, best_d = o, d end
					end
				end
			end
		end
		if best_o then
			if kind == "globe" and side.globe then
				side.globe.enc = run.encounter
				side.globe.room_o = best_o
			end
			return best_o
		end
	end
	if kind == "globe" then
		-- Exact centroid of live CDOTA_DarkCarnival_RollingGlobeBall entities (works from second 1!)
		local bsx, bsy, bsz, bcnt = 0, 0, 0, 0
		for _, ball in ipairs(plates.get_globe_balls()) do
			if Entities.Contains(ball) then
				local bo = Entity.GetAbsOrigin(ball)
				if bo and (bo - pos):Length2D() < 5500 and not plates.is_old_point(bo, 240) then
					bsx, bsy, bsz, bcnt = bsx + bo.x, bsy + bo.y, bsz + bo.z, bcnt + 1
				end
			end
		end
		if bcnt >= 2 then
			local ctr = Vector(bsx / bcnt, bsy / bcnt, bsz / bcnt)
			if side.globe then side.globe.enc, side.globe.room_o = run.encounter, ctr end
			return ctr
		end
		if side.globe and side.globe.room_o and side.globe.enc == run.encounter
			and (side.globe.room_o - pos):Length2D() < 6000 then
			return side.globe.room_o
		end
		local all_props = plates.get_scene_lists()
		local sx, sy, sz, cnt = 0, 0, 0, 0
		local by_m = {}
		for _, e in ipairs(all_props) do
			if Entities.Contains(e) then
				local o = Entity.GetAbsOrigin(e)
				if o and (o - pos):Length2D() < 5500 and not plates.is_old_point(o, 240) then
					local tag = plates.entity_tag(e)
					local m = plates.prop_model(e)
					if tag ~= "" and (tag:find("carnival_ball", 1, true) or tag:find("rolling_globe", 1, true)
						or tag:find("player_ball", 1, true) or tag:find("globe", 1, true))
						and not tag:find("target", 1, true) and not tag:find("cannon", 1, true)
						and not tag:find("debris", 1, true) and not tag:find("projectile", 1, true)
						and not tag:find("dummy", 1, true) and not tag:find("button", 1, true) and not tag:find("plate", 1, true) then
						sx, sy, sz, cnt = sx + o.x, sy + o.y, sz + o.z, cnt + 1
					elseif m then
						local g4 = by_m[m]
						if not g4 then g4 = {}; by_m[m] = g4 end
						g4[#g4 + 1] = o
					end
				end
			end
		end
		if cnt >= 2 then
			local ctr = Vector(sx / cnt, sy / cnt, sz / cnt)
			if side.globe then side.globe.enc, side.globe.room_o = run.encounter, ctr end
			return ctr
		end
		-- Model-agnostic 4-ball rectangle detector (Valve's 4 globes sit at {±448, -512/+384/+448}: r ~640u, min_edge ~896u)
		for _, g4 in pairs(by_m) do
			if #g4 == 4 then
				local cx = (g4[1].x + g4[2].x + g4[3].x + g4[4].x) * 0.25
				local cy = (g4[1].y + g4[2].y + g4[3].y + g4[4].y) * 0.25
				local cz = (g4[1].z + g4[2].z + g4[3].z + g4[4].z) * 0.25
				local rmin, rmax, zmin, zmax = math.huge, 0, math.huge, -math.huge
				for _, p4 in ipairs(g4) do
					local rd = math.sqrt((p4.x - cx) ^ 2 + (p4.y - cy) ^ 2)
					if rd < rmin then rmin = rd end
					if rd > rmax then rmax = rd end
					if p4.z < zmin then zmin = p4.z end
					if p4.z > zmax then zmax = p4.z end
				end
				if (zmax - zmin) <= 45 and rmin >= 480 and rmax <= 820 and rmax <= rmin * 1.35 then
					local min_edge, max_edge = math.huge, 0
					for a = 1, 4 do
						for b = a + 1, 4 do
							local ed = (g4[a] - g4[b]):Length2D()
							if ed < min_edge then min_edge = ed end
							if ed > max_edge then max_edge = ed end
						end
					end
					if min_edge >= 720 and max_edge <= 1450 then
						local ctr = Vector(cx, cy, cz)
						if side.globe then side.globe.enc, side.globe.room_o = run.encounter, ctr end
						return ctr
					end
				end
			end
		end
		return nil
	end
	if kind == "rope" then
		-- 1) True logic entity `npc_dota_dark_carnival_tight_rope` (chasm center) if networked
		if rope.logic and rope.logic ~= false and (rope.logic - pos):Length2D() < 7500 then
			return rope.logic
		end
		-- 2) Exact center of the 4 `rope_model` props over the chasm (when in view: verified 0u match!)
		local all_props, airlocks = plates.get_scene_lists()
		local rx, ry, rz, rcnt = 0, 0, 0, 0
		for _, e in ipairs(all_props) do
			if Entities.Contains(e) then
				local m = plates.prop_model(e)
				if m and m:find("rope_model", 1, true) then
					local o = Entity.GetAbsOrigin(e)
					if o and (o - pos):Length2D() < 6500 then
						rx, ry, rz, rcnt = rx + o.x, ry + o.y, rz + o.z, rcnt + 1
					end
				end
			end
		end
		if rcnt >= 2 then
			local ctr = Vector(rx / rcnt, ry / rcnt, pos.z)
			rope.derived_origin = ctr
			return ctr
		end
		-- 3) Cached room origin for this Balance Act instance
		if rope.derived_origin and (rope.derived_origin - pos):Length2D() < 7500 then
			return rope.derived_origin
		end
		-- 4) Entrance CDOTA_DarkCarnival_Logic_Airlock -> chasm center (+4462, 0), verified across all map instances
		-- (pure world translation, zero rotation; yields exact launch pads at airlock.x + 942, airlock.y + {-291,-102,+104,+296}).
		local ref_sp = run.stage_start_pos or pos
		local best_al, best_ad = nil, 750
		for _, al in ipairs(airlocks or {}) do
			if Entities.Contains(al) then
				local ao = Entity.GetAbsOrigin(al)
				if ao then
					local d = (ao - ref_sp):Length2D()
					if d < best_ad then best_al, best_ad = ao, d end
				end
			end
		end
		if best_al then
			local ctr = Vector(best_al.x + 4462, best_al.y, pos.z)
			rope.derived_origin = ctr
			return ctr
		end
		return nil
	elseif kind == "cannon" then
		local all_props = plates.get_scene_lists()
		local sx, sy, sz, cnt = 0, 0, 0, 0
		local by_m = {}
		for _, e in ipairs(all_props) do
			if Entities.Contains(e) then
				local o = Entity.GetAbsOrigin(e)
				if o and (o - pos):Length2D() < 5500 then
					local m = plates.prop_model(e)
					if m then
						if (m:find("canival_cannon", 1, true) or m:find("cannon", 1, true) or m:find("launcher", 1, true))
							and not m:find("target", 1, true) and not m:find("duck", 1, true)
							and not m:find("ring", 1, true) and not m:find("balloon", 1, true)
							and not m:find("dummy", 1, true) and not m:find("gold", 1, true)
							and not m:find("button", 1, true) and not m:find("plate", 1, true)
							and not m:find("debris", 1, true) and not m:find("projectile", 1, true) then
							sx, sy, sz, cnt = sx + o.x, sy + o.y, sz + o.z, cnt + 1
						else
							local g = by_m[m]
							if not g then g = {}; by_m[m] = g end
							g[#g + 1] = o
						end
					end
				end
			end
		end
		if cnt >= 2 then return Vector(sx / cnt, sy / cnt, sz / cnt) end
		-- Model-name-agnostic 2x2 elevated square detector (Valve's 4 cannons sit at {±128, ±128}, edge ~256u, r ~181u)
		for _, g in pairs(by_m) do
			if #g == 4 then
				local cx = (g[1].x + g[2].x + g[3].x + g[4].x) * 0.25
				local cy = (g[1].y + g[2].y + g[3].y + g[4].y) * 0.25
				local cz = (g[1].z + g[2].z + g[3].z + g[4].z) * 0.25
				local rmin, rmax, zmin, zmax = math.huge, 0, math.huge, -math.huge
				for _, p4 in ipairs(g) do
					local rd = math.sqrt((p4.x - cx) ^ 2 + (p4.y - cy) ^ 2)
					if rd < rmin then rmin = rd end
					if rd > rmax then rmax = rd end
					if p4.z < zmin then zmin = p4.z end
					if p4.z > zmax then zmax = p4.z end
				end
				if (zmax - zmin) <= 40 and rmin >= 140 and rmax <= 230 and rmax <= rmin * 1.20 then
					local min_edge = math.huge
					for a = 1, 4 do
						for b = a + 1, 4 do
							local ed = (g[a] - g[b]):Length2D()
							if ed < min_edge then min_edge = ed end
						end
					end
					if min_edge >= 200 and min_edge <= 320 then
						return Vector(cx, cy, cz)
					end
				end
			end
		end
		-- Verified Act 2 Cannonball hill center fallback (-6400, 2048, 512): only accept if within this room & reachable!
		local known_c = Vector(-6400, 2048, 512)
		if (known_c - pos):Length2D() < 4600 then
			for _, off in ipairs(sready.MAP_OFFSETS.cannon.pts) do
				local pt = Vector(known_c.x + off[1], known_c.y + off[2], off[3])
				local wp = GridNav.IsTraversable(pt) and pt or spot.snap_walkable(pt, 210)
				if wp and plates.near_path_ok(pos, wp, 160) then
					return known_c
				end
			end
		end
	end
	return nil
end

function sready.post_round_loot(hero, pos)
	if hp_frac(hero) <= 0.35 then return false end
	if #fight.enemies(hero, pos, 550) > 0 then return false end
	local t = now()
	side.post_loot_since = side.post_loot_since or t
	if t - side.post_loot_since > 5.5 then return false end
	local drop, info = nearest_pickup(hero, 1500, {fast = true, coins_only = true, safe_only = true, include_physical = true, check_path = true})
	if drop and info then
		if plates.approach_pickup(hero, drop, info, 2.8) then
			set_task("sideshow", "loot coins")
			return true
		end
	end
	local rewards = side.scan_pickups_and_hazards(hero, pos, 1400)
	if rewards and #rewards > 0 then
		local best_r = rewards[1]
		if best_r and best_r.pos and (best_r.val or 0) >= 35 and plates.near_path_ok(pos, best_r.pos, 110) then
			set_task("sideshow", "loot coins")
			walk_to(best_r.pos, false)
			return true
		end
	end
	return false
end

function sready.add_rect_extrapolation(out, group, peers, props, prio)
	if #group < 3 then return false end
	local added = false
	for i = 1, #group do
		for j = i + 1, #group do
			for k = j + 1, #group do
				local pts = {group[i].pos, group[j].pos, group[k].pos}
				for ci = 1, 3 do
					local c = pts[ci]
					local a = pts[ci == 1 and 2 or 1]
					local b = pts[ci == 3 and 2 or 3]
					if math.abs(a.z - c.z) <= 65 and math.abs(b.z - c.z) <= 65 then
						local dax, day = a.x - c.x, a.y - c.y
						local dbx, dby = b.x - c.x, b.y - c.y
						local la = math.sqrt(dax * dax + day * day)
						local lb = math.sqrt(dbx * dbx + dby * dby)
						if la >= 95 and la <= 1900 and lb >= 95 and lb <= 1900 then
							local cos_ang = (dax * dbx + day * dby) / (la * lb)
							-- ~66..114 degrees catches square & rectangular 4-corner button arenas
							if math.abs(cos_ang) <= 0.40 then
								local dpt = Vector(a.x + b.x - c.x, a.y + b.y - c.y, (a.z + b.z) * 0.5)
								-- Snap onto the exact C_DynamicProp button if one sits near the predicted corner
								local best_pd, snap = 280, nil
								for _, pr in ipairs(props) do
									if math.abs(pr.pos.z - dpt.z) <= 65 then
										local pd = (pr.pos - dpt):Length2D()
										if pd < best_pd then best_pd, snap = pd, pr.pos end
									end
								end
								local target = snap or dpt
								if not sready.occupied(peers, target, 95) then
									local score = prio + math.abs(cos_ang) * 0.5 - (snap and 0.15 or 0)
									sready.push_pt(out, target, score, nil, false, 85)
									added = true
								end
							end
						end
					end
				end
			end
		end
	end
	return added
end

function sready.add_line_extrapolation(out, group, peers, prio)
	if #group < 2 then return end
	-- Find closest pair spaced like start pads (90..480u) and project the rest of the row
	local best_d, a, b = math.huge, nil, nil
	for i = 1, #group do
		for j = i + 1, #group do
			local d = (group[j].pos - group[i].pos):Length2D()
			if d >= 90 and d <= 480 and d < best_d then
				best_d, a, b = d, group[i].pos, group[j].pos
			end
		end
	end
	if not a then return end
	local dx, dy = b.x - a.x, b.y - a.y
	local z = a.z
	-- Check midpoint if spacing looks like 1 skipped pad in a row of 4
	if best_d >= 250 then
		local mid = Vector((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, z)
		if not sready.occupied(peers, mid, 80) then sready.push_pt(out, mid, prio, nil, false, 75) end
	end
	for _, k in ipairs({-1, 2, -2, 3}) do
		local p = Vector(a.x + dx * k, a.y + dy * k, z)
		if not sready.occupied(peers, p, 80) then sready.push_pt(out, p, prio + math.abs(k) * 0.1, nil, false, 75) end
	end
	-- Also project 2x2 square perpendicular corners (both adjacent & diagonal pairs when ready_peers == 2!)
	if best_d >= 95 and best_d <= 440 then
		local px, py = -dy, dx
		for _, pt in ipairs({
			Vector(a.x + px, a.y + py, z),
			Vector(a.x - px, a.y - py, z),
			Vector(b.x + px, b.y + py, z),
			Vector(b.x - px, b.y - py, z),
			Vector((a.x + b.x) * 0.5 + px * 0.5, (a.y + b.y) * 0.5 + py * 0.5, z),
			Vector((a.x + b.x) * 0.5 - px * 0.5, (a.y + b.y) * 0.5 - py * 0.5, z),
		}) do
			if not sready.occupied(peers, pt, 80) then
				sready.push_pt(out, pt, prio + 0.08, nil, false, 75)
			end
		end
	end
end

function sready.gather(hero, pos, anchor, opts)
	local t = now()
	local want_cannon = opts and opts.cannon
	sready.ref_pos = pos
	sready.mystery_mode = (opts and opts.mystery) == true
	sready.brawl_mode = (opts and opts.brawl) == true
	sready.rope_mode = (opts and opts.rope) == true
	sready.globe_mode = (opts and opts.globe) == true
	local rope_from_old = (opts and opts.rope) and run.stage_start_pos ~= nil and plates.is_old_point(run.stage_start_pos, 650)
	sready.exclude_start = (not run.in_airlock) and (not backstage_open()) and ((opts and opts.rope) and rope_from_old or plates.start_is_old())
	-- Allow multi-tier ramps/staircases out of backstage (GridNav near_path_ok already validates reachability!)
	sready.max_dz = 520
	local peers, ready_peers, still_peers = sready.update_peers(hero, t, opts)
	local strict = opts and opts.strict
	local out = {}
	local saw_signal = (#ready_peers > 0) or wants("StandOnPressurePlate")

	-- Check if >=2 ready peers stand far apart (proves individual buttons, never a single shared pad)
	local individual_pads = false
	for i = 1, #ready_peers do
		for j = i + 1, #ready_peers do
			if (ready_peers[j].pos - ready_peers[i].pos):Length2D() > 120 then
				individual_pads = true
				break
			end
		end
		if individual_pads then break end
	end

	-- 0) Particle-tracked glowing start pads / pressure plates
	side.prune_fx(t)
	for _, pd in pairs(side.pads) do
		if pd.pos and (pd.pos - pos):Length2D() < 3800 and not sready.occupied(peers, pd.pos, 118) then
			saw_signal = true
			sready.push_pt(out, pd.pos, 1.15, nil, false, 85)
		end
	end

	-- 1) Explicit button / plate / lever / cannon NPCs (skip dormant & retired previous-room NPCs!)
	local mbox_pts = {}
	for _, npc in ipairs(fight.world()) do
		if npc ~= hero and Entity.IsAlive(npc) and not Entity.IsDormant(npc) and not NPC.IsHero(npc) and not plates.is_old_npc(npc) then
			local name = (NPC.GetUnitName(npc) or ""):lower()
			local o = Entity.GetAbsOrigin(npc)
			local d = (o - pos):Length2D()
			if sready.mystery_mode and name == "npc_dota_dark_carnival_ringmaster_box" and d < 5200 then
				mbox_pts[#mbox_pts + 1] = o
			elseif d < 4200 then
				if want_cannon and (name:find("cannon", 1, true) or name:find("launcher", 1, true))
					and name ~= "npc_dota_dark_carnival_hero_cannonball"
					and not name:find("target", 1, true) and not name:find("duck", 1, true)
					and not name:find("ring", 1, true) and not name:find("balloon", 1, true)
					and not name:find("dummy", 1, true) then
					saw_signal = true
					if not sready.occupied(peers, o, 115) then
						sready.push_pt(out, o, 0.75, npc, true, 85)
					end
				elseif sready.is_button_unit(name) then
					saw_signal = true
					if not sready.occupied(peers, o, 118) then
						sready.push_pt(out, o, 1, npc, true, 85)
					end
				elseif name == "npc_dota_thinker" then
					local mod = (first_modifier(npc) or ""):lower()
					if mod:find("plate", 1, true) or mod:find("button", 1, true)
						or mod:find("start_pad", 1, true) or mod:find("ready_pad", 1, true)
						or mod:find("start_zone", 1, true) or (mod:find("ready", 1, true) and mod:find("dark_carnival", 1, true)) then
						saw_signal = true
						if not sready.occupied(peers, o, 118) then
							sready.push_pt(out, o, 1.35, nil, false, 85)
						end
					end
				end
			end
		end
	end

	-- Reuse cached C_DynamicProp list instead of scanning every world entity every tick
	local props = {}
	local all_props = plates.get_scene_lists()
	for _, e in ipairs(all_props) do
		if Entities.Contains(e) then
			local o = Entity.GetAbsOrigin(e)
			if (o - pos):Length2D() < 4600 then
				local m = sready.prop_model(e)
				props[#props + 1] = {pos = o, model = m}
				local is_cannon_prop = want_cannon and m ~= nil
					and (m:find("canival_cannon", 1, true) or m:find("cannon", 1, true) or m:find("launcher", 1, true))
					and not m:find("target", 1, true) and not m:find("duck", 1, true)
					and not m:find("ring", 1, true) and not m:find("balloon", 1, true)
					and not m:find("debris", 1, true) and not m:find("projectile", 1, true)
				if is_cannon_prop then
					saw_signal = true
					if not sready.occupied(peers, o, 110) then
						local stand_p = GridNav.IsTraversable(o) and o or spot.snap_walkable(o, 180)
						if stand_p then sready.push_pt(out, stand_p, 0.95, nil, false, 80) end
					end
				elseif sready.is_button_model(m) and (not strict or saw_signal or #still_peers >= 2) then
					local btn_old_r = sready.rope_mode and 560 or (sready.mystery_mode and 430 or 320)
					local btn_is_old = plates.is_old_point(o, btn_old_r)
						or (sready.exclude_start and run.stage_start_pos and (o - run.stage_start_pos):Length2D() < (sready.rope_mode and 560 or 200))
					if not btn_is_old then
						local occ = sready.occupied(peers, o, sready.brawl_mode and 105 or 90)
						if occ then
							saw_signal = true
						else
							local pad_ok = nil
							if sready.rope_mode and not GridNav.IsTraversable(o) then pad_ok = true end
							local b_prio = 1.5
							if sready.mystery_mode and #mbox_pts > 0 then
								local min_d2 = math.huge
								for _, bp in ipairs(mbox_pts) do
									local dx, dy = o.x - bp.x, o.y - bp.y
									local d2 = dx * dx + dy * dy
									if d2 < min_d2 then min_d2 = d2 end
								end
								if min_d2 <= 1450 * 1450 then
									b_prio = 0.75 + math.sqrt(min_d2) / 12000
								end
							end
							if b_prio > 0.90 and #ready_peers > 0 then
								for _, rp in ipairs(ready_peers) do
									if math.abs((o.z or rp.pos.z) - rp.pos.z) <= 65 and (o - rp.pos):Length2D() <= 950 then
										b_prio = 0.85
										break
									end
								end
							end
							if sready.push_pt(out, o, b_prio, nil, false, 80, pad_ok) then
								saw_signal = true
							end
						end
					end
				end
			end
		end
	end

	-- Learn button prop model from props sitting directly under ready peers (or >=2 still peers on identical model)
	local learned_models = {}
	for _, rp in ipairs(ready_peers) do
		local best_d, best_m, best_z = 110, nil, rp.pos.z
		for _, pr in ipairs(props) do
			if pr.model and math.abs(pr.pos.z - rp.pos.z) <= 55 then
				local d = (pr.pos - rp.pos):Length2D()
				if d < best_d then best_d, best_m, best_z = d, pr.model, pr.pos.z end
			end
		end
		if best_m then learned_models[best_m] = best_z end
	end
	if not next(learned_models) and #still_peers >= 2 then
		local seen_m, seen_z = {}, {}
		for _, sp in ipairs(still_peers) do
			local best_d, best_m, best_z = 95, nil, sp.pos.z
			for _, pr in ipairs(props) do
				if pr.model and math.abs(pr.pos.z - sp.pos.z) <= 55 then
					local d = (pr.pos - sp.pos):Length2D()
					if d < best_d then best_d, best_m, best_z = d, pr.model, sp.pos.z end
				end
			end
			if best_m then
				seen_m[best_m] = (seen_m[best_m] or 0) + 1
				seen_z[best_m] = best_z
			end
		end
		for m, cnt in pairs(seen_m) do
			if cnt >= 2 then learned_models[m] = seen_z[m] end
		end
	end
	if next(learned_models) then
		-- Filter out common floor/wall/torch decoration models (>6 copies at this height): real buttons come in sets of 2..6
		local model_counts = {}
		for _, pr in ipairs(props) do
			local ref_z = pr.model and learned_models[pr.model]
			if ref_z and math.abs(pr.pos.z - ref_z) <= 60 then
				model_counts[pr.model] = (model_counts[pr.model] or 0) + 1
			end
		end
		for _, pr in ipairs(props) do
			local ref_z = pr.model and learned_models[pr.model]
			local cnt = pr.model and model_counts[pr.model] or 0
			if ref_z and cnt >= 2 and cnt <= 6 and math.abs(pr.pos.z - ref_z) <= 60 and not sready.occupied(peers, pr.pos, 90) then
				saw_signal = true
				sready.push_pt(out, pr.pos, 1.3, nil, false, 80)
			end
		end
	end

	-- Proactive 4-button identical-model walkable quad detector (finds 4-corner star buttons & 2x2 start pads on second 1!)
	-- Runs for brawl, explicit quad_ok, or StandOnPressurePlate — checks same-Z among the 4 pads (not hero's doorway Z!).
	if (opts and (opts.brawl or opts.quad_ok)) or wants("StandOnPressurePlate") then
		local by_m = {}
		local q_max_d = (opts and opts.brawl) and 3200 or 4400
		local q_near = sready.brawl_mode or sready.globe_mode
		local q_old_r = sready.rope_mode and 560 or (sready.mystery_mode and 430 or (q_near and 240 or (sready.exclude_start and 560 or 420)))
		local q_start_ban = sready.rope_mode and 560 or (sready.mystery_mode and 200 or (q_near and 160 or 560))
		for _, pr in ipairs(props) do
			if pr.model and math.abs(pr.pos.z - pos.z) <= 520 and (pr.pos - pos):Length2D() <= q_max_d
				and GridNav.IsTraversable(pr.pos) and not plates.is_old_point(pr.pos, q_old_r)
				and not (sready.exclude_start and run.stage_start_pos and (pr.pos - run.stage_start_pos):Length2D() < q_start_ban) then
				local g = by_m[pr.model]
				if not g then g = {}; by_m[pr.model] = g end
				g[#g + 1] = pr.pos
			end
		end
		local min_r = (opts and opts.brawl) and 240 or 75
		local min_e = (opts and opts.brawl) and 280 or 95
		for _, g in pairs(by_m) do
			if #g == 4 then
				local cx = (g[1].x + g[2].x + g[3].x + g[4].x) * 0.25
				local cy = (g[1].y + g[2].y + g[3].y + g[4].y) * 0.25
				local rmin, rmax = math.huge, 0
				local zmin, zmax = math.huge, -math.huge
				for _, p4 in ipairs(g) do
					local rd = math.sqrt((p4.x - cx) ^ 2 + (p4.y - cy) ^ 2)
					if rd < rmin then rmin = rd end
					if rd > rmax then rmax = rd end
					if p4.z < zmin then zmin = p4.z end
					if p4.z > zmax then zmax = p4.z end
				end
				if (zmax - zmin) <= 65 and rmin >= min_r and rmax <= 1550 and rmax <= rmin * 1.24 then
					local min_edge = math.huge
					for a = 1, 4 do
						for b = a + 1, 4 do
							local ed = (g[a] - g[b]):Length2D()
							if ed < min_edge then min_edge = ed end
						end
					end
					if min_edge >= min_e then
						saw_signal = true
						for _, p4 in ipairs(g) do
							if not sready.occupied(peers, p4, 92) then
								sready.push_pt(out, p4, 1.42, nil, false, 80)
							end
						end
					end
				end
			end
		end
	end

	-- Strict mode (used in non-bonus rooms & mystery box): only act when a real button or ready peer exists
	-- (or when rect_only=true and 3 stationary peers form 3 corners of a wide 4-button rectangle)
	if strict and not saw_signal then
		if opts and opts.rect_ok and #still_peers >= 3 then
			if sready.add_rect_extrapolation(out, still_peers, peers, props, 2.0) then
				table.sort(out, function(a, b)
					if math.abs(a.prio - b.prio) > 0.05 then return a.prio < b.prio end
					return (a.pos - pos):Length2D() < (b.pos - pos):Length2D()
				end)
				return out, true, peers, ready_peers
			end
		end
		return out, false, peers, ready_peers
	end

	-- 2) 4-corner rectangle extrapolation (e.g. wide 2x2 minigame button arenas 200..1900u apart)
	if opts and opts.brawl then
		-- Mix in exact Valve map-lump corner button coordinates relative to player_battle_arena (covers fogged corners!)
		local brawl_o = sready.find_room_origin(hero, "brawl")
		if brawl_o then
			for _, off in ipairs(sready.MAP_OFFSETS.brawl.pts) do
				local pt = sready.offset_pt(brawl_o, off, pos.z)
				if math.abs((pt.z or pos.z) - pos.z) > 120 then pt = Vector(pt.x, pt.y, pos.z) end
				local best_pd, snap = 180, nil
				for _, pr in ipairs(props) do
					if sready.is_button_model(pr.model) and math.abs(pr.pos.z - pos.z) <= 260 then
						local pd = (pr.pos - pt):Length2D()
						if pd < best_pd then best_pd, snap = pd, pr.pos end
					end
				end
				local target = snap or pt
				local wp = GridNav.IsTraversable(target) and target or spot.snap_walkable(target, 160)
				if wp and not sready.occupied(peers, wp, 105) then
					saw_signal = true
					sready.push_pt(out, wp, snap and 1.38 or 1.75, nil, false, 80)
				end
			end
		end
		-- Also honor fresh teammate pings (e.g. "Someone stand on this button!")
		if run.last_ping and run.last_ping.pos and (t - (run.last_ping.at or 0)) < 18.0 then
			local lp = run.last_ping.pos
			if (lp - pos):Length2D() < 2800 and not sready.occupied(peers, lp, 95) then
				local best_pd, snap = 220, nil
				for _, pr in ipairs(props) do
					if math.abs(pr.pos.z - pos.z) <= 85 then
						local pd = (pr.pos - lp):Length2D()
						if pd < best_pd then best_pd, snap = pd, pr.pos end
					end
				end
				sready.push_pt(out, snap or Vector(lp.x, lp.y, pos.z), 1.60, nil, false, 80)
			end
		end
	end
	if opts and opts.rope then
		local rope_o = sready.find_room_origin(hero, "rope")
		if rope_o then
			for _, off in ipairs(sready.MAP_OFFSETS.rope.pts) do
				local pt = sready.offset_pt(rope_o, off, pos.z)
				local best_pd, snap = 160, nil
				for _, pr in ipairs(props) do
					if sready.is_button_model(pr.model) and math.abs(pr.pos.z - pt.z) <= 85 then
						local pd = (pr.pos - pt):Length2D()
						if pd < best_pd then best_pd, snap = pd, pr.pos end
					end
				end
				local target = snap or pt
				local wp = GridNav.IsTraversable(target) and target or spot.snap_walkable(target, 150)
				if wp and not sready.occupied(peers, wp, 86) then
					saw_signal = true
					sready.push_pt(out, wp, snap and 1.10 or 1.45, nil, false, 75)
				end
			end
		end
	end
	if not (opts and opts.rope) then
		if #ready_peers >= 3 then
			sready.add_rect_extrapolation(out, ready_peers, peers, props, 1.65)
		end
		-- Combine ready + still peers in case some teammates' pads don't grant a known ready modifier
		if #still_peers >= 3 then
			sready.add_rect_extrapolation(out, still_peers, peers, props, #ready_peers > 0 and 1.9 or 2.8)
		elseif #ready_peers > 0 and #ready_peers + #still_peers >= 3 then
			local combo_peers, seen_u = {}, {}
			for _, rp in ipairs(ready_peers) do combo_peers[#combo_peers + 1] = rp; seen_u[rp.unit] = true end
			for _, sp in ipairs(still_peers) do if not seen_u[sp.unit] then combo_peers[#combo_peers + 1] = sp end end
			if #combo_peers >= 3 then
				sready.add_rect_extrapolation(out, combo_peers, peers, props, 1.85)
			end
		end
	end

	-- 2a) Learned row extrapolation from ready peers (or stationary peers inside non-rope bonus setup).
	-- On tight-rope NEVER extrapolate from non-ready still_peers (random teammates standing in the waiting area
	-- project bogus targets into the room corners!); only extrapolate from actual ROPE_READY peers.
	local ref_group = #ready_peers >= 2 and ready_peers or ((not (opts and opts.rope) and #still_peers >= 2) and still_peers or {})
	if #ref_group >= 2 then
		local line_prio = (opts and opts.rope and #ready_peers >= 2) and 0.85 or (#ready_peers >= 2 and 2.2 or 4.2)
		sready.add_line_extrapolation(out, ref_group, peers, line_prio)
	end

	-- 2b) Standalone 2x2 / 4-pad C_DynamicProp button cluster near ready allies or grouped team (skipping old entrance!)
	local _, _, team_c = plates.ally_info(hero)
	local cl_avoid = sready.exclude_start and run.stage_start_pos or nil
	local cl_avoid_r = cl_avoid and (sready.mystery_mode and 220 or ((sready.brawl_mode or sready.rope_mode or sready.globe_mode) and 200 or 680)) or nil
	local has_good_btn = false
	for _, c in ipairs(out) do
		if c.prio <= 1.6 and (c.vis ~= false or sready.mystery_mode) then has_good_btn = true break end
	end
	if not has_good_btn then
		local cluster = plates.find_cluster(hero, (ready_peers[1] and ready_peers[1].pos) or anchor or team_c, 4600, cl_avoid, cl_avoid_r)
		if #cluster >= 3 then
			local base_p = (#ready_peers > 0) and 2.3 or (team_c and 3.1 or 3.8)
			for ci, pt in ipairs(cluster) do
				local occ = sready.occupied(peers, pt, 88)
				if not occ then
					sready.push_pt(out, pt, base_p + ci * 0.05, nil, false, 78)
				end
			end
		end
	end

	-- 3) Dynamic props near ready peers or the mode's logic anchor (expanded to 1650u for wide arenas)
	-- Skip arbitrary decorative props when we already have explicit free buttons, or on tight-rope.
	local hubs = {}
	if not has_good_btn and not (opts and opts.rope) then
		for _, rp in ipairs(ready_peers) do hubs[#hubs + 1] = {pos = rp.pos, p = 2.9} end
		if anchor then hubs[#hubs + 1] = {pos = anchor, p = 3.6} end
		if #hubs == 0 then
			for _, sp in ipairs(still_peers) do hubs[#hubs + 1] = {pos = sp.pos, p = 4.8} end
			if #hubs == 0 and team_c and (team_c - pos):Length2D() > 450 then
				hubs[#hubs + 1] = {pos = team_c, p = 5.2}
			end
		end
	end
	if #hubs > 0 then
		for _, pr in ipairs(props) do
			local pm = pr.model and pr.model:lower() or ""
			local skip_decor = pm:find("door", 1, true) or pm:find("filler", 1, true) or pm:find("pipe", 1, true)
				or pm:find("crumpy", 1, true) or pm:find("wagon", 1, true) or pm:find("closet", 1, true)
				or pm:find("banner", 1, true) or pm:find("fence", 1, true) or pm:find("wall", 1, true)
			if not skip_decor then
				local o = pr.pos
				for _, h in ipairs(hubs) do
					local d = (o - h.pos):Length2D()
					if d >= 80 and d <= 1650 and math.abs(o.z - h.pos.z) <= 65 then
						if not sready.occupied(peers, o, 88) then
							sready.push_pt(out, o, h.p + d / 2600, nil, false, 80)
						end
						break
					end
				end
			end
		end
	end

	-- 4) Shared button fallback: ONLY when ready peers aren't spread across individual buttons,
	-- and ranked last so we never stack on top of a teammate while an empty button exists.
	if not has_good_btn and not (opts and opts.rope) then
		if not individual_pads and #ready_peers == 1 then
			sready.push_pt(out, ready_peers[1].pos, 8.8, nil, false, 70)
		end
		if anchor and not sready.occupied(peers, anchor, 88) then
			sready.push_pt(out, anchor, 5.6, nil, false, 70)
		end

		-- 5) Search ring around ready peer / anchor / stationary peer cluster
		local center = (ready_peers[1] and ready_peers[1].pos) or anchor or (still_peers[1] and still_peers[1].pos)
		if center then
			for _, r in ipairs({180, 300, 440}) do
				for k = 0, 7 do
					local ang = k * math.pi / 4
					local pt = Vector(center.x + math.cos(ang) * r, center.y + math.sin(ang) * r, center.z)
					if not sready.occupied(peers, pt, 88) then
						sready.push_pt(out, pt, 7.2 + r / 500, nil, false, 95)
					end
				end
			end
		end
	end

	-- On tight-rope, once at least one teammate has ROPE_READY, drop stale entrance-airlock pads
	-- and far-side chasm props (>900u away from every ready peer) so we never stall like 3885/-13311 or 8192/-13412.
	if opts and opts.rope and #ready_peers > 0 then
		local filtered = {}
		for _, c in ipairs(out) do
			local near_rp = false
			for _, rp in ipairs(ready_peers) do
				if (c.pos - rp.pos):Length2D() <= 900 then near_rp = true break end
			end
			local stale_entry = run.stage_start_pos and (c.pos - run.stage_start_pos):Length2D() < 360
				and (ready_peers[1].pos - run.stage_start_pos):Length2D() > 500
			if near_rp and not stale_entry then filtered[#filtered + 1] = c end
		end
		if #filtered > 0 then out = filtered end
	end

	table.sort(out, function(a, b)
		if (a.vis ~= false) ~= (b.vis ~= false) then return a.vis ~= false end
		if math.abs(a.prio - b.prio) > 0.05 then return a.prio < b.prio end
		return (a.pos - pos):Length2D() < (b.pos - pos):Length2D()
	end)
	return out, saw_signal or (#out > 0), peers, ready_peers
end

-- Fallback for cannonball sideshow: if no button/launcher entity was found yet (or while down at the entry arch),
-- climb up onto the visible raised central cannon hill (dz >= +64u) toward cannon props / peers.
function sready.cannon_hill_fallback(hero, pos)
	local best, best_sc = nil, math.huge
	for _, npc in ipairs(fight.world()) do
		if npc ~= hero and Entity.IsAlive(npc) and not Entity.IsDormant(npc) and not NPC.IsHero(npc) and not plates.is_old_npc(npc) then
			local nm = (NPC.GetUnitName(npc) or ""):lower()
			if nm ~= "npc_dota_dark_carnival_hero_cannonball"
				and (nm:find("cannon", 1, true) or nm:find("launcher", 1, true))
				and not nm:find("target", 1, true) and not nm:find("duck", 1, true)
				and not nm:find("ring", 1, true) and not nm:find("balloon", 1, true)
				and not nm:find("dummy", 1, true) and not nm:find("gold", 1, true)
				and not nm:find("button", 1, true) and not nm:find("plate", 1, true)
				and not nm:find("debris", 1, true) and not nm:find("projectile", 1, true) then
				local o = Entity.GetAbsOrigin(npc)
				local d = (o - pos):Length2D()
				if d > 110 and d < 3600 and plates.point_visible(o) ~= false and not plates.is_old_point(o, 500) then
					local wp = GridNav.IsTraversable(o) and o or spot.snap_walkable(o, 210)
					if wp then
						local sc = d - math.max(0, (wp.z or pos.z) - pos.z) * 2.5 - 300
						if sc < best_sc then best, best_sc = wp, sc end
					end
				end
			end
		end
	end
	local all_props = plates.get_scene_lists()
	for _, e in ipairs(all_props) do
		if Entities.Contains(e) then
			local m = sready.prop_model(e)
			if m and (m:find("canival_cannon", 1, true) or m:find("cannon", 1, true) or m:find("launcher", 1, true))
				and not m:find("target", 1, true) and not m:find("duck", 1, true)
				and not m:find("ring", 1, true) and not m:find("balloon", 1, true)
				and not m:find("dummy", 1, true) and not m:find("gold", 1, true)
				and not m:find("button", 1, true) and not m:find("plate", 1, true)
				and not m:find("debris", 1, true) and not m:find("projectile", 1, true) then
				local o = Entity.GetAbsOrigin(e)
				local d = (o - pos):Length2D()
				if d > 110 and d < 4600 and not plates.is_old_point(o, 240) then
					local wp = GridNav.IsTraversable(o) and o or spot.snap_walkable(o, 220)
					if wp then
						local sc = d - math.max(0, (wp.z or pos.z) - pos.z) * 2.5
						if sc < best_sc then best, best_sc = wp, sc end
					end
				end
			end
		end
	end
	if not best then
		local room_o = sready.find_room_origin(hero, "cannon")
		if room_o then
			for _, off in ipairs(sready.MAP_OFFSETS.cannon.pts) do
				local o = sready.offset_pt(room_o, off, pos.z)
				local d = (o - pos):Length2D()
				if d > 110 and d < 4800 and not plates.is_old_point(o, 240) then
					local wp = GridNav.IsTraversable(o) and o or spot.snap_walkable(o, 220)
					if wp then
						local sc = d - math.max(0, (wp.z or pos.z) - pos.z) * 2.5
						if sc < best_sc then best, best_sc = wp, sc end
					end
				end
			end
		end
	end
	-- High-ground climb fallback: even if cannon props aren't matched by name, climb up the nearest reachable elevated hill (dz >= +96u)!
	if not best then
		for _, e in ipairs(all_props) do
			if Entities.Contains(e) then
				local o = Entity.GetAbsOrigin(e)
				if o and (o.z or pos.z) >= pos.z + 96 then
					local d = (o - pos):Length2D()
					if d > 180 and d < 3800 and not plates.is_old_point(o, 240) then
						local wp = GridNav.IsTraversable(o) and o or spot.snap_walkable(o, 220)
						if wp and plates.near_path_ok(pos, wp, 160) then
							local sc = d - math.max(0, (o.z or pos.z) - pos.z) * 3.0
							if sc < best_sc then best, best_sc = wp, sc end
						end
					end
				end
			end
		end
	end
	if not best then
		local t_now = now()
		local peers = sready.update_peers(hero, t_now, {cannon = true})
		for _, pr in ipairs(peers) do
			if pr.pos and (pr.pos.z or pos.z) >= pos.z + 48 and (pr.pos - pos):Length2D() > 140 then
				local wp = spot.snap_walkable(pr.pos, 180)
				if wp then
					local d = (wp - pos):Length2D()
					if d < best_sc then best, best_sc = wp, d end
				end
			end
		end
	end
	if best and (best - pos):Length2D() > 110 then
		set_task("sideshow", "cannonball: to cannons")
		walk_to(best)
		return true
	end
	return false
end

-- Walk to the nearest FREE reachable launcher cannon and mount it (entry only, no aiming).
-- Keeps sticky target lock and skips unresponsive/stalled cannons. Umbrella's Cannonball Auto Fire
-- owns the shooting once the hero is inside.
function sready.cannon_mount(hero, only_reachable)
	local pos = Entity.GetAbsOrigin(hero)
	local t = now()
	side.cannon_bad = side.cannon_bad or {}
	local allies = sready.mount_allies(hero, {cannon = true})
	local function is_bad_id(id)
		return id ~= nil and side.cannon_bad[id] ~= nil and t < side.cannon_bad[id]
	end
	-- Track live CDOTA_DarkCarnival_HeroCannonballCannon entities and mark every cannon
	-- with an ally standing on/in it (<105u) or owning it as occupied so we NEVER walk into taken cannons!
	local occupied_cannons, live_cannons = {}, {}
	local raw_cannons = plates.get_cannons()
	if #raw_cannons == 0 and t - (side.cannon_ent_refresh or 0) >= 0.65 then
		side.cannon_ent_refresh = t
		raw_cannons = plates.get_cannons(true)
	end
	for _, can in ipairs(raw_cannons) do
		if Entities.Contains(can) and not Entity.IsDormant(can) then
			local co = Entity.GetAbsOrigin(can)
			if co and (co - pos):Length2D() < 5200 and not plates.is_old_point(co, 240) then
				local occ = false
				for _, a in ipairs(allies) do
					if (a.pos - co):Length2D() < 105 and math.abs((a.pos.z or co.z) - co.z) <= 110 then
						occ = true
						break
					end
				end
				if not occ and Entity.GetField then
					for _, rf in ipairs({"m_hRider", "m_hHero", "m_hOwnerEntity"}) do
						local ok_r, rv = pcall(Entity.GetField, can, rf, false)
						if ok_r and rv and rv ~= hero and Entity.IsEntity(rv) and Entity.IsHero(rv) then
							occ = true
							break
						end
					end
				end
				if occ then
					occupied_cannons[#occupied_cannons + 1] = co
				else
					live_cannons[#live_cannons + 1] = {ent = can, pos = co, id = Entity.GetIndex(can)}
				end
			end
		end
	end
	local function scan(npc)
		local nm = (NPC.GetUnitName(npc) or ""):lower()
		if nm ~= "npc_dota_dark_carnival_hero_cannonball"
			and (nm:find("cannon", 1, true) or nm:find("launcher", 1, true))
			and not nm:find("target", 1, true) and not nm:find("duck", 1, true)
			and not nm:find("ring", 1, true) and not nm:find("balloon", 1, true)
			and not nm:find("dummy", 1, true) and not nm:find("gold", 1, true)
			and not nm:find("button", 1, true) and not nm:find("plate", 1, true)
			and not nm:find("debris", 1, true) and not nm:find("projectile", 1, true) then
			return true
		end
		return false
	end
	local function build_list(ignore_bad)
		local out_l = {}
		local function add_cand(id, npc, o, prio, ent)
			if (not ignore_bad and is_bad_id(id)) or not o then return end
			local d = (o - pos):Length2D()
			if d >= 5200 or plates.is_old_point(o, 240) then return end
			for _, oc in ipairs(occupied_cannons) do
				if (oc - o):Length2D() < 115 then return end
			end
			for _, c in ipairs(out_l) do
				if (c.pos - o):Length2D() < 95 then
					if ent and not c.ent then c.ent = ent end
					return
				end
			end
			local tk, ct = sready.spot_status(hero, pos, o, allies, 105, 115, 165)
			if tk then return end
			local wp = GridNav.IsTraversable(o) and o or spot.snap_walkable(o, 140)
			if not wp then return end
			local reach = plates.near_path_ok(pos, wp, 140)
				or (GridNav.IsTraversableFromTo ~= nil and GridNav.IsTraversableFromTo(pos, wp, false) == true)
			out_l[#out_l + 1] = {id = id, npc = npc, ent = ent, pos = o, wp = wp, d = d, reach = reach, taken = tk, contested = ct, prio = prio}
		end
		-- 0) Live CDOTA_DarkCarnival_HeroCannonballCannon entities (exact Valve cannon objects — highest priority!)
		for _, lc in ipairs(live_cannons) do
			add_cand(lc.id, nil, lc.pos, 0.5, lc.ent)
		end
		-- 1) Matching cannon props (NO point_visible gate — the hill top is in high-ground fog from below!)
		local all_props = plates.get_scene_lists()
		local by_m = {}
		for _, e in ipairs(all_props) do
			if Entities.Contains(e) then
				local eid = Entity.GetIndex(e)
				local m = (ignore_bad or not is_bad_id(eid)) and sready.prop_model(e) or nil
				local o = Entity.GetAbsOrigin(e)
				if m and o and (o - pos):Length2D() < 4800 then
					if (m:find("canival_cannon", 1, true) or m:find("cannon", 1, true) or m:find("launcher", 1, true))
						and not m:find("target", 1, true) and not m:find("duck", 1, true)
						and not m:find("ring", 1, true) and not m:find("balloon", 1, true)
						and not m:find("dummy", 1, true) and not m:find("gold", 1, true)
						and not m:find("button", 1, true) and not m:find("plate", 1, true)
						and not m:find("debris", 1, true) and not m:find("projectile", 1, true) then
						add_cand(eid, nil, o, 1.0)
					else
						local g = by_m[m]
						if not g then g = {}; by_m[m] = g end
						g[#g + 1] = {id = eid, pos = o}
					end
				end
			end
		end
		-- 2) Model-agnostic 2x2 elevated cannon pedestal detector (4 identical props spaced ~256u apart)
		for _, g in pairs(by_m) do
			if #g == 4 then
				local cx = (g[1].pos.x + g[2].pos.x + g[3].pos.x + g[4].pos.x) * 0.25
				local cy = (g[1].pos.y + g[2].pos.y + g[3].pos.y + g[4].pos.y) * 0.25
				local rmin, rmax, zmin, zmax = math.huge, 0, math.huge, -math.huge
				for _, p4 in ipairs(g) do
					local rd = math.sqrt((p4.pos.x - cx) ^ 2 + (p4.pos.y - cy) ^ 2)
					if rd < rmin then rmin = rd end
					if rd > rmax then rmax = rd end
					if p4.pos.z < zmin then zmin = p4.pos.z end
					if p4.pos.z > zmax then zmax = p4.pos.z end
				end
				if (zmax - zmin) <= 40 and rmin >= 140 and rmax <= 230 and rmax <= rmin * 1.20 then
					local min_edge = math.huge
					for a = 1, 4 do
						for b = a + 1, 4 do
							local ed = (g[a].pos - g[b].pos):Length2D()
							if ed < min_edge then min_edge = ed end
						end
					end
					if min_edge >= 200 and min_edge <= 320 then
						for _, p4 in ipairs(g) do
							add_cand("sq_cannon_" .. tostring(p4.id), nil, p4.pos, 1.3)
						end
					end
				end
			end
		end
		-- 3) Exact Valve MAP_OFFSETS from room origin (logic entity, cannon props, 2x2 square, or verified hill center)
		local room_o = sready.find_room_origin(hero, "cannon")
		if room_o then
			for i, off in ipairs(sready.MAP_OFFSETS.cannon.pts) do
				local o = sready.offset_pt(room_o, off, pos.z)
				add_cand("map_cannon_" .. i, nil, o, 1.8)
			end
		end
		-- 4) Cannon NPCs (if any are networked)
		for _, npc in ipairs(fight.world()) do
			if npc ~= hero and Entity.IsAlive(npc) and not Entity.IsDormant(npc) and not NPC.IsHero(npc) and not plates.is_old_npc(npc) then
				if scan(npc) and not sready.npc_is_occupied(hero, npc, allies, 135) then
					add_cand(Entity.GetIndex(npc), npc, Entity.GetAbsOrigin(npc), 2.5)
				end
			end
		end
		return out_l
	end
	local list = build_list(false)
	if #list == 0 and next(side.cannon_bad) ~= nil then
		side.cannon_bad = {}
		list = build_list(true)
	end
	if #list == 0 then
		side.cannon_tgt = nil
		if t - (sready.last_mount_nav_clear or 0) >= 1.2 then
			sready.last_mount_nav_clear = t
			plates.clear_nav_cache()
		end
		if ui.debug:Get() and not side.cannon_diag_logged then
			side.cannon_diag_logged = true
			local hi = {}
			for _, e in ipairs(plates.get_scene_lists()) do
				if Entities.Contains(e) and #hi < 8 then
					local o = Entity.GetAbsOrigin(e)
					local m = sready.prop_model(e)
					if o and m and (o - pos):Length2D() < 4500 and (o.z or 0) >= (pos.z or 0) + 64 then
						hi[#hi + 1] = string.format("%s@%.0f,%.0f,%.0f", m:match("([^/\\]+)$") or m, o.x, o.y, o.z)
					end
				end
			end
			log("cannonball diag: 0 candidates", string.format("me=%.0f,%.0f,%.0f hi=[%s]", pos.x, pos.y, pos.z, table.concat(hi, ",")))
		end
		return false
	end
	table.sort(list, function(a, b)
		if a.contested ~= b.contested then return not a.contested end
		if a.reach ~= b.reach then return a.reach end
		if a.prio ~= b.prio then return a.prio < b.prio end
		return a.d < b.d
	end)
	local best = nil
	local have_free_uncontested = list[1] and not list[1].contested
	if side.cannon_tgt then
		for _, c in ipairs(list) do
			if not c.taken and (not c.contested or not have_free_uncontested) and ((c.npc and side.cannon_tgt.npc and c.npc == side.cannon_tgt.npc)
				or (side.cannon_tgt.id ~= nil and c.id == side.cannon_tgt.id)
				or (not c.npc and side.cannon_tgt.pos and (c.pos - side.cannon_tgt.pos):Length2D() < 80)) then
				best = c
				break
			end
		end
	end
	if not best then
		best = list[1]
		side.cannon_tgt = best and {npc = best.npc, pos = best.pos, id = best.id} or nil
		side.cannon_try = 0
		side.cannon_mount_id, side.cannon_mount_since = nil, nil
	end
	if not best or (only_reachable and not best.reach) then
		if only_reachable and t - (sready.last_mount_nav_clear or 0) >= 1.2 then
			sready.last_mount_nav_clear = t
			plates.clear_nav_cache()
		end
		return false
	end
	local d_wp = (best.wp - pos):Length2D()
	if d_wp > 140 and stalled(pos, best.wp, 4.5) then
		side.cannon_bad[best.id] = t + 7.0
		side.cannon_tgt, side.cannon_mount_id, side.cannon_mount_since = nil, nil, nil
		return true
	end
	set_task("sideshow", "cannonball: enter cannon")
	if best.npc then
		if best.d <= 220 then
			if side.cannon_mount_id ~= best.id or not side.cannon_mount_since then
				side.cannon_mount_id, side.cannon_mount_since = best.id, t
			elseif t - side.cannon_mount_since > 4.8 then
				side.cannon_bad[best.id] = t + 8.0
				side.cannon_tgt, side.cannon_mount_id, side.cannon_mount_since = nil, nil, nil
				log("cannonball: skipping unresponsive cannon", best.id)
				return true
			end
			if t >= (side.cannon_click_t or 0) then
				side.cannon_click_t = t + 0.65
				side.cannon_try = (side.cannon_try or 0) + 1
				local mode = (side.cannon_try - 1) % 3
				run.last_move = nil
				if mode == 0 then
					order(ORDER.DOTA_UNIT_ORDER_MOVE_TO_TARGET, best.npc, nil, nil, true)
				elseif mode == 1 then
					order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, best.npc, nil, nil, true)
				else
					move_to(best.wp, false)
				end
			end
			return true
		end
		side.cannon_mount_id, side.cannon_mount_since = best.id, nil
		walk_to(best.wp, false)
		return true
	end
	if d_wp > 105 then
		side.cannon_mount_id, side.cannon_mount_since = best.id, nil
		walk_to(best.wp, false)
	else
		if side.cannon_mount_id ~= best.id or not side.cannon_mount_since then
			side.cannon_mount_id, side.cannon_mount_since = best.id, t
		elseif t - side.cannon_mount_since > 3.8 then
			side.cannon_bad[best.id] = t + 8.0
			side.cannon_tgt, side.cannon_mount_id, side.cannon_mount_since = nil, nil, nil
			log("cannonball: skipping unresponsive trigger", best.id)
			return true
		end
		if best.ent and Entities.Contains(best.ent) and t >= (side.cannon_click_t or 0) then
			side.cannon_click_t = t + 0.65
			side.cannon_try = (side.cannon_try or 0) + 1
			local mode = (side.cannon_try - 1) % 3
			run.last_move = nil
			if mode == 0 then
				move_to((d_wp > 30) and best.wp or best.pos, false)
			elseif mode == 1 then
				order(ORDER.DOTA_UNIT_ORDER_MOVE_TO_TARGET, best.ent, nil, nil, true)
			else
				if not order_interact(best.ent) then
					move_to(best.pos, false)
				end
			end
		elseif d_wp > 35 then
			move_to(best.wp, false)
		elseif (best.pos - pos):Length2D() > 30 then
			move_to(best.pos, false)
		end
	end
	return true
end

-- Walk to the nearest FREE reachable unicycle/vehicle and mount it (entry only; Umbrella owns the race).
function sready.unicycle_mount(hero, only_reachable)
	local pos = Entity.GetAbsOrigin(hero)
	local t = now()
	local allies = sready.mount_allies(hero, {unicycle = true})
	side.uni_bad = side.uni_bad or {}
	local function is_bad_id(id)
		return id ~= nil and side.uni_bad[id] ~= nil and t < side.uni_bad[id]
	end
	local list = {}
	local function add_cand(id, npc, o, prio)
		if is_bad_id(id) or not o then return end
		local d = (o - pos):Length2D()
		if d >= 5500 or plates.is_old_point(o, 260) then return end
		for _, c in ipairs(list) do
			if (c.pos - o):Length2D() < 95 then return end
		end
		local tk, ct = sready.spot_status(hero, pos, o, allies, 140, 175, 260)
		if tk then return end
		local wp = GridNav.IsTraversable(o) and o or spot.snap_walkable(o, 180)
		if not wp then return end
		local reach = plates.near_path_ok(pos, wp, 140)
		list[#list + 1] = {id = id, npc = npc, pos = o, wp = wp, d = d, reach = reach, taken = tk, contested = ct, prio = prio}
	end
	local all_props = plates.get_scene_lists()
	for _, e in ipairs(all_props) do
		if Entities.Contains(e) then
			local eid = Entity.GetIndex(e)
			local m = not is_bad_id(eid) and sready.prop_model(e) or nil
			if m and (m:find("unicycle", 1, true) or m:find("motorcycle", 1, true) or m:find("motorbike", 1, true))
				and not m:find("target", 1, true) and not m:find("debris", 1, true)
				and not m:find("projectile", 1, true) and not m:find("dummy", 1, true)
				and not m:find("button", 1, true) and not m:find("plate", 1, true) then
				add_cand(eid, nil, Entity.GetAbsOrigin(e), 1)
			end
		end
	end
	local room_o = sready.find_room_origin(hero, "unicycle")
	if room_o then
		for i, off in ipairs(sready.MAP_OFFSETS.unicycle.pts) do
			local o = sready.offset_pt(room_o, off, pos.z)
			add_cand("map_uni_" .. i, nil, o, 2)
		end
	end
	for _, n in ipairs(fight.world()) do
		if n ~= hero and Entity.IsAlive(n) and not Entity.IsDormant(n) and not NPC.IsHero(n) and not plates.is_old_npc(n) then
			local ln = (NPC.GetUnitName(n) or ""):lower()
			local skip_n = ln == "npc_dota_dark_carnival_unicycle_race"
				or ln:find("thinker", 1, true) or ln:find("target", 1, true)
				or ln:find("banana", 1, true) or ln:find("coin", 1, true)
				or ln:find("pickup", 1, true) or ln:find("drop", 1, true)
				or ln:find("button", 1, true) or ln:find("plate", 1, true)
				or ln:find("dummy", 1, true)
			local is_veh = not skip_n and (ln == "npc_dota_ringmaster_unicycle"
				or ln:find("unicycle", 1, true) ~= nil
				or ln:find("motorcycle", 1, true) ~= nil
				or ln:find("motorbike", 1, true) ~= nil
				or (ln:find("bike", 1, true) ~= nil and not ln:find("spike", 1, true))
				or ln:find("vehicle", 1, true) ~= nil)
			if is_veh and not sready.npc_is_occupied(hero, n, allies, 175) then
				add_cand(Entity.GetIndex(n), n, Entity.GetAbsOrigin(n), 3)
			end
		end
	end
	if #list == 0 then
		side.uni_tgt = nil
		return false
	end
	table.sort(list, function(a, b)
		if a.contested ~= b.contested then return not a.contested end
		if a.reach ~= b.reach then return a.reach end
		if a.prio ~= b.prio then return a.prio < b.prio end
		return a.d < b.d
	end)
	local best = nil
	local have_free_uncontested = list[1] and not list[1].contested
	if side.uni_tgt then
		for _, c in ipairs(list) do
			if not c.taken and (not c.contested or not have_free_uncontested) and ((c.npc and side.uni_tgt.npc and c.npc == side.uni_tgt.npc)
				or (side.uni_tgt.id ~= nil and c.id == side.uni_tgt.id)
				or (not c.npc and side.uni_tgt.pos and (c.pos - side.uni_tgt.pos):Length2D() < 80)) then
				best = c
				break
			end
		end
	end
	if not best then
		best = list[1]
		side.uni_tgt = best and {npc = best.npc, pos = best.pos, id = best.id} or nil
		side.uni_mount_id, side.uni_mount_since = nil, nil
	end
	if not best or (only_reachable and not best.reach) then
		if only_reachable and t - (sready.last_mount_nav_clear or 0) >= 1.2 then
			sready.last_mount_nav_clear = t
			plates.clear_nav_cache()
		end
		return false
	end
	local d_wp = (best.wp - pos):Length2D()
	if d_wp > 140 and stalled(pos, best.wp, 3.0) then
		side.uni_bad[best.id] = t + 8.0
		side.uni_tgt, side.uni_mount_id, side.uni_mount_since = nil, nil, nil
		return true
	end
	set_task("sideshow", "unicycle: getting on")
	if best.npc then
		if best.d > 190 then
			side.uni_mount_id, side.uni_mount_since = best.id, nil
			walk_to(best.wp, false)
		else
			if side.uni_mount_id ~= best.id or not side.uni_mount_since then
				side.uni_mount_id, side.uni_mount_since = best.id, t
			elseif t - side.uni_mount_since > 4.5 then
				side.uni_bad[best.id] = t + 9.0
				side.uni_tgt, side.uni_mount_id, side.uni_mount_since = nil, nil, nil
				log("unicycle: skipping unresponsive ride", best.id)
				return true
			end
			if t >= (side.uni_mount_flip or 0) then
				side.uni_mount_flip = t + 0.70
				run.last_move = nil
				order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, best.npc, nil, nil, true)
			else
				move_to(best.wp, false)
			end
		end
		return true
	end
	if d_wp > 105 then
		side.uni_mount_id, side.uni_mount_since = best.id, nil
		walk_to(best.wp, false)
	else
		if side.uni_mount_id ~= best.id or not side.uni_mount_since then
			side.uni_mount_id, side.uni_mount_since = best.id, t
		elseif t - side.uni_mount_since > 3.8 then
			side.uni_bad[best.id] = t + 9.0
			side.uni_tgt, side.uni_mount_id, side.uni_mount_since = nil, nil, nil
			log("unicycle: skipping unresponsive trigger", best.id)
			return true
		end
		if d_wp > 35 then
			move_to(best.wp, false)
		elseif (best.pos - pos):Length2D() > 30 then
			move_to(best.pos, false)
		end
	end
	return true
end

-- Collect all alive ally heroes from BOTH Heroes.GetAll() and NPCs.GetAll() (deduped),
-- tagging which allies are already mounted/ready so minigame mounts never target occupied spots.
function sready.mount_allies(hero, opts)
	local team = Entity.GetTeamNum(hero)
	local seen, out = {}, {}
	local function add_hero(u)
		if not u or u == hero or not Entity.IsAlive(u) or Entity.GetTeamNum(u) ~= team then return end
		if not NPC.IsHero(u) or NPC.IsIllusion(u) then return end
		local idx = Entity.GetIndex(u)
		if seen[idx] then return end
		seen[idx] = true
		local p = Entity.GetAbsOrigin(u)
		if not p then return end
		local mounted = sready.has_ready_mod(u, opts)
		if not mounted and opts and opts.unicycle then
			if side.has_unicycle_race_mod(u, true) then
				mounted = true
			end
		end
		out[#out + 1] = {unit = u, pos = p, idx = idx, mounted = mounted}
	end
	for _, u in ipairs(fight.heroes()) do add_hero(u) end
	for _, u in ipairs(fight.world()) do add_hero(u) end
	return out
end

-- Check whether a mount spot `pt` is already occupied by an ally (wider radius for already-mounted allies)
-- or contested by an unmounted ally who is clearly closer to it than us.
function sready.spot_status(hero, pos, pt, allies, free_r, mounted_r, contest_r)
	local my_d = (pt - pos):Length2D()
	local my_idx = Entity.GetIndex(hero)
	local contested = false
	for _, a in ipairs(allies) do
		local ad = (a.pos - pt):Length2D()
		if a.mounted and ad < (mounted_r or free_r) then
			return true, true
		end
		if ad < free_r then
			return true, true
		end
		if contest_r and not a.mounted and ad < contest_r then
			if ad + 55 < my_d or (math.abs(ad - my_d) <= 55 and a.idx < my_idx) then
				contested = true
			end
		end
	end
	return false, contested
end

-- True when a vehicle/mount NPC already belongs to / is being ridden by a teammate
function sready.npc_is_occupied(hero, n, allies, rad)
	if not n then return false end
	if NPC.IsRunning(n) then return true end
	for _, m in ipairs(NPC.GetModifiers(n) or {}) do
		local mn = (Modifier.GetName(m) or ""):lower()
		if mn:find("rider", 1, true) or mn:find("mounted", 1, true)
			or mn:find("occupied", 1, true) or mn:find("in_use", 1, true)
			or mn:find("driver", 1, true) then
			return true
		end
	end
	local o = Entity.GetAbsOrigin(n)
	if o then
		for _, a in ipairs(allies) do
			if (a.pos - o):Length2D() < (rad or 180) then return true end
		end
	end
	return false
end

-- Walk to the nearest FREE reachable Rolling Globe unit and mount it (entry only; Umbrella owns the roll).
function sready.globe_mount(hero, only_reachable)
	local pos = Entity.GetAbsOrigin(hero)
	local t = now()
	local g = side.globe
	g.bad_mounts = g.bad_mounts or {}
	side.prune_fx(t)
	local allies = sready.mount_allies(hero, {globe = true})
	-- Also track ACTUALLY occupied ball entities (CDOTA_DarkCarnival_RollingGlobeBall with ally perched on/near it,
	-- or moving/ridden ball NPCs). NEVER walk onto a ball already occupied by Largo/Kunkka/ally!
	local occupied_balls = {}
	local live_balls = {}
	for _, ball in ipairs(plates.get_globe_balls()) do
		if Entities.Contains(ball) and not Entity.IsDormant(ball) then
			local bo = Entity.GetAbsOrigin(ball)
			if bo and (bo - pos):Length2D() < 5200 and not plates.is_old_point(bo, 240) then
				local occ = false
				for _, a in ipairs(allies) do
					local ad = (a.pos - bo):Length2D()
					local az = (a.pos.z or 0) - (bo.z or 0)
					if ad < 145 or (a.mounted and ad < 190) or (az >= 65 and ad < 165) then
						occ = true
						break
					end
				end
				if not occ and Entity.GetField then
					for _, rf in ipairs({"m_hRider", "m_hHero", "m_hOwnerEntity"}) do
						local ok_r, rv = pcall(Entity.GetField, ball, rf, false)
						if ok_r and rv and rv ~= hero and Entity.IsEntity(rv) and Entity.IsHero(rv) then
							occ = true
							break
						end
					end
				end
				if occ then
					occupied_balls[#occupied_balls + 1] = bo
				else
					live_balls[#live_balls + 1] = {ent = ball, pos = bo, id = Entity.GetIndex(ball)}
				end
			end
		end
	end
	local free_ball_npcs = {}
	for _, n in ipairs(fight.world()) do
		if n ~= hero and Entity.IsAlive(n) and not Entity.IsDormant(n) and not NPC.IsHero(n) and not plates.is_old_npc(n) then
			local ln = (NPC.GetUnitName(n) or ""):lower()
			local tag = plates.entity_tag(n)
			local s = tag ~= "" and (ln .. " " .. tag) or ln
			local skip_n = ln == "npc_dota_dark_carnival_rolling_globe"
				or s:find("thinker", 1, true) or s:find("target", 1, true) or s:find("cannon", 1, true)
				or s:find("fireball", 1, true) or s:find("snowball", 1, true) or s:find("bone_ball", 1, true)
				or s:find("bomb", 1, true) or s:find("drop", 1, true) or s:find("pickup", 1, true)
				or s:find("button", 1, true) or s:find("plate", 1, true) or s:find("dummy", 1, true)
				or s:find("shopkeeper", 1, true) or s:find("shrine", 1, true) or s:find("souvenir", 1, true)
			local ok_m = not skip_n and (s:find("rolling_globe", 1, true) ~= nil or s:find("carnival_ball", 1, true) ~= nil
				or s:find("player_ball", 1, true) ~= nil or s:find("globe", 1, true) ~= nil
				or s:find("sphere", 1, true) ~= nil or s:find("ball", 1, true) ~= nil)
			if ok_m then
				local bo = Entity.GetAbsOrigin(n)
				if bo then
					if sready.npc_is_occupied(hero, n, allies, 140) then
						occupied_balls[#occupied_balls + 1] = bo
					else
						free_ball_npcs[#free_ball_npcs + 1] = {npc = n, pos = bo, id = Entity.GetIndex(n)}
					end
				end
			end
		end
	end
	local function is_bad_id(id)
		return id ~= nil and g.bad_mounts[id] ~= nil and t < g.bad_mounts[id]
	end
	local function eval_taken(pt, relaxed_taken)
		for _, bo in ipairs(occupied_balls) do
			if (bo - pt):Length2D() < 165 then return true, true end
		end
		if relaxed_taken then
			for _, a in ipairs(allies) do
				local ad = (a.pos - pt):Length2D()
				if ad < 120 or (a.mounted and ad < 185) then return true, true end
			end
			local _, ct = sready.spot_status(hero, pos, pt, allies, 120, 185, 250)
			return false, ct
		end
		local tk, ct = sready.spot_status(hero, pos, pt, allies, 130, 185, 250)
		if tk then return true, true end
		return false, ct
	end
	local function build_list(ignore_bad, relaxed_taken)
		local out_l = {}
		local function add_cand(id, npc, o, prio, check_dz)
			if (not ignore_bad and is_bad_id(id)) or not o then return end
			local d = (o - pos):Length2D()
			if d >= 5200 or plates.is_old_point(o, 240) then return end
			if check_dz and math.abs((o.z or pos.z) - pos.z) > 360 then return end
			for _, c in ipairs(out_l) do
				if (c.pos - o):Length2D() < 110 then
					if npc and not c.npc then c.npc = npc end
					return
				end
			end
			local wp = GridNav.IsTraversable(o) and o or spot.snap_walkable(o, 256)
			if not wp then return end
			local tk, ct = eval_taken(o, relaxed_taken)
			if tk then return end
			local reach = plates.near_path_ok(pos, wp, 160)
				or (GridNav.IsTraversableFromTo ~= nil and GridNav.IsTraversableFromTo(pos, wp, false) == true)
			if not npc then
				for _, fn in ipairs(free_ball_npcs) do
					if (fn.pos - o):Length2D() < 130 then npc = fn.npc; break end
				end
			end
			out_l[#out_l + 1] = {id = id, npc = npc, pos = o, wp = wp, d = d, reach = reach, taken = tk, contested = ct, prio = prio}
		end
		-- 0) Live CDOTA_DarkCarnival_RollingGlobeBall entities (exact Valve ball objects — highest priority!)
		for _, lb in ipairs(live_balls) do
			add_cand(lb.id, nil, lb.pos, 0.5, true)
		end
		-- 1) Untouched static carnival_ball props (using Umbrella API v2.0 schema/name tag!)
		local all_props = plates.get_scene_lists()
		for _, e in ipairs(all_props) do
			if Entities.Contains(e) then
				local eid = Entity.GetIndex(e)
				local tag = (ignore_bad or not is_bad_id(eid)) and plates.entity_tag(e) or ""
				if tag ~= "" and (tag:find("carnival_ball", 1, true) or tag:find("rolling_globe", 1, true)
					or tag:find("player_ball", 1, true) or tag:find("globe", 1, true))
					and not tag:find("target", 1, true) and not tag:find("cannon", 1, true)
					and not tag:find("debris", 1, true) and not tag:find("projectile", 1, true)
					and not tag:find("dummy", 1, true) and not tag:find("button", 1, true) and not tag:find("plate", 1, true) then
					add_cand(eid, nil, Entity.GetAbsOrigin(e), 1.0, true)
				end
			end
		end
		-- 2) Exact Valve MAP_OFFSETS start triggers (covers fogged free balls across the arena!)
		local room_o = sready.find_room_origin(hero, "globe")
		if room_o then
			for i, off in ipairs(sready.MAP_OFFSETS.globe.pts) do
				local o = sready.offset_pt(room_o, off, pos.z)
				add_cand("map_globe_" .. i, nil, o, 1.8, false)
			end
		end
		-- 3) Particle-tracked free globe indicator / overhead arrow spots
		if g.fx_spots then
			for fidx, fx in pairs(g.fx_spots) do
				local fo = side_ent_pos(fx)
				if fo then
					add_cand("fx_globe_" .. tostring(fidx), nil, fo, 2.2, true)
				end
			end
		end
		-- 4) Stationary, unoccupied globe NPC fallback (regardless of team — free mounts can spawn on TEAM_GOODGUYS!)
		for _, fn in ipairs(free_ball_npcs) do
			add_cand(fn.id, fn.npc, fn.pos, 2.5, true)
		end
		return out_l
	end
	local list = build_list(false, false)
	if #list == 0 then
		list = build_list(false, true)
	end
	if #list == 0 and next(g.bad_mounts) ~= nil then
		g.bad_mounts = {}
		list = build_list(true, true)
	end
	if #list == 0 then
		g.tgt = nil
		if t - (g.last_nav_clear or 0) >= 1.2 then
			g.last_nav_clear = t
			plates.clear_nav_cache()
		end
		return false
	end
	table.sort(list, function(a, b)
		if a.contested ~= b.contested then return not a.contested end
		if a.reach ~= b.reach then return a.reach end
		if a.prio ~= b.prio then return a.prio < b.prio end
		return a.d < b.d
	end)
	local best = nil
	local have_free_uncontested = list[1] and not list[1].contested
	if g.tgt then
		for _, c in ipairs(list) do
			if not c.taken and (not c.contested or not have_free_uncontested) and ((c.npc and g.tgt.npc and c.npc == g.tgt.npc)
				or (g.tgt.id ~= nil and c.id == g.tgt.id)
				or (not c.npc and g.tgt.pos and (c.pos - g.tgt.pos):Length2D() < 90)) then
				best = c
				break
			end
		end
	end
	if not best then
		best = list[1]
		g.tgt = best and {npc = best.npc, pos = best.pos, id = best.id} or nil
		g.mount_id, g.mount_since, g.mount_try = nil, nil, 0
	end
	if not best or (only_reachable and not best.reach) then
		if only_reachable and t - (sready.last_mount_nav_clear or 0) >= 1.2 then
			sready.last_mount_nav_clear = t
			plates.clear_nav_cache()
		end
		return false
	end
	g.explore_pt = nil
	local d_wp = (best.wp - pos):Length2D()
	if d_wp > 140 and stalled(pos, best.wp, 3.2) then
		g.bad_mounts[best.id] = t + 8.0
		g.tgt, g.mount_id, g.mount_since, g.mount_try = nil, nil, nil, 0
		return true
	end
	set_task("sideshow", "globe: mount")
	if best.npc and Entity.IsEntity(best.npc) and Entities.Contains(best.npc) and Entity.IsAlive(best.npc) then
		if best.d > 210 then
			g.mount_id, g.mount_since, g.mount_try = best.id, nil, 0
			walk_to(best.wp, false)
		else
			if g.mount_id ~= best.id or not g.mount_since then
				g.mount_id, g.mount_since, g.mount_try = best.id, t, 0
			elseif t - g.mount_since > 4.5 then
				g.bad_mounts[best.id] = t + 9.0
				g.tgt, g.mount_id, g.mount_since, g.mount_try = nil, nil, nil, 0
				log("globe: skipping unresponsive mount", best.id)
				return true
			end
			if t >= (g.mount_flip or 0) then
				g.mount_flip = t + 0.65
				g.mount_try = (g.mount_try or 0) + 1
				local mode = (g.mount_try - 1) % 3
				run.last_move = nil
				if mode == 0 then
					order(ORDER.DOTA_UNIT_ORDER_MOVE_TO_TARGET, best.npc, nil, nil, true)
				elseif mode == 1 then
					order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, best.npc, nil, nil, true)
				else
					order(ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, best.pos, nil, true)
				end
			end
		end
		return true
	end
	if d_wp > 120 then
		g.mount_id, g.mount_since, g.mount_try = best.id, nil, 0
		walk_to(best.wp, false)
	else
		if g.mount_id ~= best.id or not g.mount_since then
			g.mount_id, g.mount_since, g.mount_try = best.id, t, 0
		elseif t - g.mount_since > 4.2 then
			g.bad_mounts[best.id] = t + 9.0
			g.tgt, g.mount_id, g.mount_since, g.mount_try = nil, nil, nil, 0
			log("globe: skipping unresponsive trigger", best.id)
			return true
		end
		if t >= (g.mount_step_t or 0) then
			local d_pos = (best.pos - pos):Length2D()
			local step_tgt = (d_wp > 28) and best.wp or best.pos
			if d_pos <= 28 and (t - g.mount_since) > 1.1 then
				-- Cross trigger boundary slightly in case trigger_dota requires fresh entry
				g.mount_try = (g.mount_try or 0) + 1
				local ang = (g.mount_try * 1.5707963)
				local wig = Vector(best.pos.x + math.cos(ang) * 26, best.pos.y + math.sin(ang) * 26, best.pos.z)
				step_tgt = GridNav.IsTraversable(wig) and wig or best.pos
			end
			if (step_tgt - pos):Length2D() > 16 then
				g.mount_step_t = t + 0.45
				run.last_move = nil
				order(ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, step_tgt, nil, true)
			end
		end
	end
	return true
end

-- Tightrope entry: walk onto the nearest FREE reachable tightrope launch pad (entry only; Umbrella owns the walk).
-- Checks verified MAP_OFFSETS, visible button props / glowing pads, rope NPCs, ally lane extrapolation, and near rope props.
function sready.rope_mount(hero)
	local pos = Entity.GetAbsOrigin(hero)
	local t = now()
	rope.bad_ents = rope.bad_ents or {}
	local allies = sready.mount_allies(hero, {rope = true})
	-- Track allies already walking across a tightrope lane (they move >110u east over the chasm,
	-- so proximity alone would stop seeing that lane as occupied!).
	local walking_allies, ready_allies = {}, {}
	for _, a in ipairs(allies) do
		if NPC.HasModifier(a.unit, ROPE_WALKING) then
			walking_allies[#walking_allies + 1] = a
		elseif NPC.HasModifier(a.unit, ROPE_READY) then
			ready_allies[#ready_allies + 1] = a
		end
	end
	local function lane_occupied(o)
		for _, wa in ipairs(walking_allies) do
			if math.abs(wa.pos.y - o.y) < 88 and wa.pos.x >= o.x - 160 then
				return true
			end
		end
		return false
	end
	local function is_bad_id(id)
		return id ~= nil and rope.bad_ents[id] ~= nil and t < rope.bad_ents[id]
	end
	local all_props = plates.get_scene_lists()
	local btn_props, rope_props = {}, {}
	for _, e in ipairs(all_props) do
		if Entities.Contains(e) then
			local m = plates.prop_model(e)
			if m then
				local o = Entity.GetAbsOrigin(e)
				if o and (o - pos):Length2D() < 2600 then
					if plates.is_button_model(m) then
						btn_props[#btn_props + 1] = o
					elseif m:find("tight_rope", 1, true) then
						rope_props[#rope_props + 1] = o
					end
				end
			end
		end
	end

	local function build_list(ignore_bad)
		local list = {}
		local function add_cand(id, npc, o, prio, check_dz)
			if (not ignore_bad and is_bad_id(id)) or not o then return end
			local d = (o - pos):Length2D()
			if d >= 3200 or plates.is_old_point(o, 560) then return end
			if run.stage_start_pos and (o - run.stage_start_pos):Length2D() < 560 then
				return
			end
			if check_dz and math.abs((o.z or pos.z) - pos.z) > 220 then return end
			for _, c in ipairs(list) do
				if (c.pos - o):Length2D() < 95 then return end
			end
			if lane_occupied(o) then return end
			local tk, ct = sready.spot_status(hero, pos, o, allies, 90, 110, 155)
			if tk then return end
			local wp = GridNav.IsTraversable(o) and o or spot.snap_walkable(o, 180)
			if not wp then return end
			local reach = plates.near_path_ok(pos, wp, 160)
			if not reach then return end
			list[#list + 1] = {id = id, npc = npc, pos = o, wp = wp, d = d, reach = reach, taken = tk, contested = ct, prio = prio}
		end

		-- 1) Exact Valve MAP_OFFSETS from verified tightrope chasm center (logic entity / rope_model / entrance airlock +4462x)
		local room_o = sready.find_room_origin(hero, "rope")
		if room_o then
			for i, off in ipairs(sready.MAP_OFFSETS.rope.pts) do
				local pt = sready.offset_pt(room_o, off, pos.z)
				if #ready_allies > 0 and math.abs(ready_allies[1].pos.x - pt.x) < 350 then
					pt = Vector(ready_allies[1].pos.x, pt.y, pt.z)
				end
				local best_pd, snap = 160, nil
				for _, bo in ipairs(btn_props) do
					if math.abs((bo.z or pos.z) - pos.z) <= 180 then
						local pd = (bo - pt):Length2D()
						if pd < best_pd then best_pd, snap = pd, bo end
					end
				end
				add_cand("map_rope_" .. i, nil, snap or pt, 1.0, false)
			end
		end

		-- 2) Particle-tracked glowing start pads + visible C_DynamicProp start buttons
		-- (skip pre-curtain PLATE buttons if curtain already opened from them!)
		side.prune_fx(t)
		for idx_p, pd in pairs(side.pads) do
			if pd.pos and plates.point_visible(pd.pos) ~= false
				and (not rope.pre_curtain_pos or (pd.pos - rope.pre_curtain_pos):Length2D() > 420) then
				add_cand("pad_fx_" .. tostring(idx_p), nil, pd.pos, 1.3, true)
			end
		end
		for bi, bo in ipairs(btn_props) do
			if plates.point_visible(bo) ~= false
				and (not rope.pre_curtain_pos or (bo - rope.pre_curtain_pos):Length2D() > 420) then
				add_cand("btn_prop_" .. bi, nil, bo, 1.5, true)
			end
		end

		-- 3) Tightrope launch NPCs (if any are networked)
		for _, n in ipairs(fight.world()) do
			if n ~= hero and Entity.IsAlive(n) and not Entity.IsDormant(n) and not NPC.IsHero(n) and not plates.is_old_npc(n) then
				local ln = (NPC.GetUnitName(n) or ""):lower()
				if ln ~= "npc_dota_dark_carnival_tight_rope"
					and not ln:find("dagger", 1, true) and not ln:find("thinker", 1, true)
					and not ln:find("target", 1, true) and not ln:find("dummy", 1, true)
					and (ln:find("tight_rope", 1, true) or ln:find("rope", 1, true))
					and not sready.npc_is_occupied(hero, n, allies, 110) then
					add_cand(Entity.GetIndex(n), n, Entity.GetAbsOrigin(n), 1.8, true)
				end
			end
		end

		-- 4) Ally lane extrapolation (4 parallel tightropes spaced ~195u apart in Y along the chasm launch edge)
		local ref_allies = (#ready_allies > 0) and ready_allies or walking_allies
		if #ref_allies > 0 then
			local launch_x = nil
			if #ready_allies > 0 then
				launch_x = ready_allies[1].pos.x
			elseif rope.ready_pos then
				launch_x = rope.ready_pos.x
			else
				-- Scan east (+X) from hero to find the chasm launch edge
				local ay0 = ref_allies[1].pos.y
				for dx = 0, 1200, 48 do
					local probe = Vector(pos.x + dx, ay0, pos.z)
					if GridNav.IsTraversable(probe) then
						launch_x = probe.x
					elseif launch_x then
						break
					end
				end
			end
			if launch_x then
				for ai, ra in ipairs(ref_allies) do
					for _, k in ipairs({-3, -2, -1, 1, 2, 3}) do
						local cy = ra.pos.y + k * 195
						local cand = Vector(launch_x, cy, pos.z)
						-- Only accept real chasm-edge launch pads (walkable here, chasm 180u to the east)
						if GridNav.IsTraversable(cand) and not GridNav.IsTraversable(Vector(cand.x + 180, cy, pos.z)) then
							add_cand("lane_" .. ai .. "_" .. k, nil, cand, 2.1, false)
						end
					end
				end
			end
		end

		-- 5) Near-side tight_rope C_DynamicProp anchor positions (actual position snapped to ledge — NEVER minus 3520!)
		for ri, ro in ipairs(rope_props) do
			if (ro - pos):Length2D() < 2200 then
				add_cand("rope_prop_" .. ri, nil, ro, 2.5, true)
			end
		end

		-- 5c) Per-lane TightRope ability entities (`C_DOTA_Ability_DarkCarnival_TightRope_Jump` / `..._Shield`):
		-- the [bdump] entity survey showed these sitting on the launch ledges (x~5643, y~737/1122/1300).
		-- They are the actual per-lane buttons: the bot never stepped on the free one and stood
		-- ~2s "searching" at the mid curtain. Treat their positions as mount pads.
		for _, e in ipairs(fight.entities()) do
			if e ~= hero then
				local okc, cn = pcall(Entity.GetClassName, e)
				local cls = okc and cn and cn:lower() or ""
				if cls:find("tight_rope", 1, true) then
					local ok_o, o = pcall(Entity.GetAbsOrigin, e)
					if ok_o and o and (o - pos):Length2D() < 2400 then
						add_cand("rope_ab_" .. tostring(Entity.GetIndex(e)), nil, o, 1.45, true)
					end
				end
			end
		end
		return list
	end

	local list = build_list(false)
	if #list == 0 and next(rope.bad_ents) ~= nil then
		rope.bad_ents = {}
		list = build_list(true)
	end
	if #list == 0 then
		rope.tgt = nil
		local enc_key = tostring(run.encounter or "?")
		if rope.mount_diag_enc ~= enc_key then
			rope.mount_diag_enc = enc_key
			log("rope: 0 mount candidates (props/pads/NPC/ab-entities all absent or taken — holding for lane)")
		end
		if t - (rope.last_nav_clear or 0) >= 1.2 then
			rope.last_nav_clear = t
			plates.clear_nav_cache()
		end
		return false
	end
	table.sort(list, function(a, b)
		if a.contested ~= b.contested then return not a.contested end
		if math.abs(a.prio - b.prio) > 0.05 then return a.prio < b.prio end
		return a.d < b.d
	end)
	local best = nil
	local have_free_uncontested = list[1] and not list[1].contested
	if rope.tgt then
		for _, c in ipairs(list) do
			if not c.taken and (not c.contested or not have_free_uncontested) and ((c.npc and rope.tgt.npc and c.npc == rope.tgt.npc)
				or (rope.tgt.id ~= nil and c.id == rope.tgt.id)
				or (not c.npc and rope.tgt.pos and (c.pos - rope.tgt.pos):Length2D() < 80)) then
				best = c
				break
			end
		end
	end
	if not best then
		best = list[1]
		rope.tgt = best and {npc = best.npc, pos = best.pos, id = best.id} or nil
		rope.mount_id, rope.mount_since = nil, nil
	end
	if not best then return false end
	set_task("sideshow", "balance act: onto rope")
	local d_wp = (best.wp - pos):Length2D()
	if d_wp > 140 and stalled(pos, best.wp, 2.5) then
		rope.bad_ents[best.id] = t + 8.0
		rope.tgt, rope.mount_id, rope.mount_since = nil, nil, nil
		return true
	end
	if best.npc then
		if d_wp > 140 then
			rope.mount_id, rope.mount_since = best.id, nil
			walk_to(best.wp, false)
		else
			if rope.mount_id ~= best.id or not rope.mount_since then
				rope.mount_id, rope.mount_since = best.id, t
			elseif t - rope.mount_since > 3.5 then
				rope.bad_ents[best.id] = t + 8.0
				rope.tgt, rope.mount_id, rope.mount_since = nil, nil, nil
				return true
			end
			if t >= (rope.mount_flip or 0) then
				rope.mount_flip = t + 0.65
				run.last_move = nil
				order(ORDER.DOTA_UNIT_ORDER_MOVE_TO_TARGET, best.npc, nil, nil, true)
			else
				move_to(best.wp, false)
			end
		end
		return true
	end
	if d_wp > 105 then
		rope.mount_id, rope.mount_since = best.id, nil
		walk_to(best.wp, false)
	else
		local is_map_pad = type(best.id) == "string" and best.id:sub(1, 9) == "map_rope_"
		if rope.mount_id ~= best.id or not rope.mount_since then
			rope.mount_id, rope.mount_since = best.id, t
		elseif not is_map_pad and t - rope.mount_since > 3.6 then
			rope.bad_ents[best.id] = t + 8.0
			rope.tgt, rope.mount_id, rope.mount_since = nil, nil, nil
			return true
		end
		if d_wp > 35 then
			move_to(best.wp, false)
		elseif (best.pos - pos):Length2D() > 30 then
			-- Nudge onto exact launch trigger center when snap_walkable stopped slightly short of the pad
			move_to(best.pos, false)
		end
	end
	return true
end

-- Stage 3-3 Holdout (bridges / stadium): locate the exact 2x2 square of 4 pressure_trigger props
-- (distinct from 1x4 airlock door rows), navigate out of fog toward holdout_logic if hidden,
-- claim the nearest free corner, yield on ally overlap, and hold calmly once PLATE is active.
function sready.holdout_plate_step(hero)
	local enc = run.encounter or ""
	if sready.enc ~= enc then sready.reset(enc) end
	local pos = Entity.GetAbsOrigin(hero)
	local t = now()
	local all_props = plates.get_scene_lists()
	local hlogic = run.ent_cache and run.ent_cache.holdout_logic
	if hlogic and not Entities.Contains(hlogic) then hlogic = nil end
	local is_holdout = (hlogic ~= nil) or (enc:lower():find("holdout", 1, true) ~= nil)
	local peers, ready_peers, team_c = plates.ally_info(hero)
	local start_old = plates.start_is_old()

	local strict_btns, any_btns = {}, {}
	for _, e in ipairs(all_props) do
		if Entities.Contains(e) then
			local m = plates.prop_model(e)
			if m and plates.is_button_model(m) then
				local o = Entity.GetAbsOrigin(e)
				if o and (o - pos):Length2D() <= 4600 and math.abs((o.z or pos.z) - pos.z) <= 560
					and not plates.is_old_point(o, 520)
					and not (start_old and run.stage_start_pos and (o - run.stage_start_pos):Length2D() < 560) then
					any_btns[#any_btns + 1] = o
					if m:find("pressure_trigger", 1, true) or m:find("ancient_trigger", 1, true) then
						strict_btns[#strict_btns + 1] = o
					end
				end
			end
		end
	end

	local function check_2x2(g)
		local cx = (g[1].x + g[2].x + g[3].x + g[4].x) * 0.25
		local cy = (g[1].y + g[2].y + g[3].y + g[4].y) * 0.25
		local rmin, rmax = math.huge, 0
		local zmin, zmax = math.huge, -math.huge
		for i = 1, 4 do
			local p = g[i]
			local rd = math.sqrt((p.x - cx) ^ 2 + (p.y - cy) ^ 2)
			if rd < rmin then rmin = rd end
			if rd > rmax then rmax = rd end
			if p.z < zmin then zmin = p.z end
			if p.z > zmax then zmax = p.z end
		end
		if (zmax - zmin) > 45 then return false end
		if rmin < 120 or rmax > 260 or rmax > rmin * 1.35 then return false end
		local min_edge = math.huge
		for a = 1, 4 do
			for b = a + 1, 4 do
				local ed = (g[a] - g[b]):Length2D()
				if ed < min_edge then min_edge = ed end
			end
		end
		if min_edge < 170 then return false end
		return true, Vector(cx, cy, (zmin + zmax) * 0.5)
	end

	local function find_square(pts)
		local n = #pts
		if n < 4 then return nil end
		local visited = {}
		local best_sq, best_sc = nil, math.huge
		local ref = (hlogic and Entity.GetAbsOrigin(hlogic)) or (ready_peers[1] and ready_peers[1].pos) or pos
		for i = 1, n do
			if not visited[i] then
				local comp = {i}
				visited[i] = true
				local head = 1
				while head <= #comp do
					local cp = pts[comp[head]]
					head = head + 1
					for j = 1, n do
						if not visited[j] then
							local jp = pts[j]
							if math.abs(jp.z - cp.z) <= 45 then
								local d = (jp - cp):Length2D()
								if d >= 165 and d <= 385 then
									visited[j] = true
									comp[#comp + 1] = j
								end
							end
						end
					end
				end
				if #comp == 4 then
					local g = {pts[comp[1]], pts[comp[2]], pts[comp[3]], pts[comp[4]]}
					local ok_sq, ctr = check_2x2(g)
					if ok_sq then
						local sc = (ctr - ref):Length2D()
						if sc < best_sc then best_sq, best_sc = g, sc end
					end
				elseif #comp > 4 and #comp <= 8 then
					for a = 1, #comp - 3 do
						for b = a + 1, #comp - 2 do
							for c = b + 1, #comp - 1 do
								for d_i = c + 1, #comp do
									local g = {pts[comp[a]], pts[comp[b]], pts[comp[c]], pts[comp[d_i]]}
									local ok_sq, ctr = check_2x2(g)
									if ok_sq then
										local sc = (ctr - ref):Length2D()
										if sc < best_sc then best_sq, best_sc = g, sc end
									end
								end
							end
						end
					end
				end
			end
		end
		return best_sq
	end

	local square = find_square(strict_btns)
	if not square and #any_btns >= 4 then
		square = find_square(any_btns)
	end
	-- Model-agnostic fallback (user report: "не детектит штуки куда встать", bot stood in the center of
	-- the 4-button square in stage 3-3 instead of stepping ONTO a button). Any flat traversable
	-- C_DynamicProps in a tight 2x2 grid around the room reference is a valid candidate set.
	if not square then
		local ref2 = hlogic and Entity.GetAbsOrigin(hlogic) or pos
		local raw = {}
		for _, e in ipairs(all_props) do
			if Entities.Contains(e) then
				local o = Entity.GetAbsOrigin(e)
				if o and (o - ref2):Length2D() <= 850 and math.abs((o.z or ref2.z) - ref2.z) <= 60 then
					local wp = GridNav.IsTraversable(o) and o or (spot.snap_walkable and spot.snap_walkable(o, 40))
					if wp then raw[#raw + 1] = o end
				end
			end
		end
		-- keep the tightest candidate set around the reference so find_square's 2x2 geometry test stays meaningful
		if #raw > 14 then
			table.sort(raw, function(a, b) return (a - ref2):Length2D() < (b - ref2):Length2D() end)
			local trimmed = {}
			for i = 1, 14 do trimmed[i] = raw[i] end
			raw = trimmed
		end
		if #raw >= 4 then
			local sq = find_square(raw)
			if sq then
				square = sq
				log("holdout: 2x2 button square found via model-agnostic fallback")
			end
		end
	end

	if not square then
		if not is_holdout then return false end
		sready.holdout_entered_at = sready.holdout_entered_at or t
		local goals = {}
		if hlogic then
			local ho = Entity.GetAbsOrigin(hlogic)
			if ho then
				if (ho - pos):Length2D() > 380 and (t - sready.holdout_entered_at) < 8.5 then
					goals[#goals + 1] = ho
					goals[#goals + 1] = Vector(ho.x, ho.y + 704, pos.z)
				else
					goals[#goals + 1] = Vector(ho.x, ho.y + 704, pos.z)
					goals[#goals + 1] = ho
				end
			end
		end
		local hs = hint_spot(hero)
		if hs then goals[#goals + 1] = hs end
		if ready_peers[1] and ready_peers[1].pos then goals[#goals + 1] = ready_peers[1].pos end
		if team_c then goals[#goals + 1] = team_c end
		local ac = spot.arena_center(hero, pos)
		if ac then goals[#goals + 1] = ac end
		for _, g in ipairs(goals) do
			local wp = GridNav.IsTraversable(g) and g or spot.snap_walkable(g, 240)
			if wp and (wp - pos):Length2D() > 160 and plates.near_path_ok(pos, wp, 160) then
				set_task("plate_go", "holdout")
				walk_to(wp, false)
				return true
			end
		end
		return false
	end

	-- Prune expired holdout bans
	local keep_bad = {}
	for _, b in ipairs(sready.holdout_bad or {}) do
		if t < b.until_t then keep_bad[#keep_bad + 1] = b end
	end
	sready.holdout_bad = keep_bad
	local function is_bad_pt(pt)
		for _, b in ipairs(sready.holdout_bad) do
			if (b.pos - pt):Length2D() < 75 then return true end
		end
		return false
	end
	local function ban_pt(pt, ttl)
		sready.holdout_bad[#sready.holdout_bad + 1] = {pos = Vector(pt.x, pt.y, pt.z), until_t = t + (ttl or 7.0)}
	end
	local function ally_on_pt(pt, rad)
		for _, pe in ipairs(peers) do
			if math.abs((pe.pos.z or pt.z) - pt.z) <= 55 then
				local pd = (pe.pos - pt):Length2D()
				if pd < rad and (NPC.HasModifier(pe.unit, PLATE) or not NPC.IsRunning(pe.unit) or pd < 62) then
					return pe
				end
			end
		end
		return nil
	end

	-- Already standing on one of the 4 holdout buttons with PLATE modifier: hold calmly unless overlapping an ally
	local my_pt, my_d = nil, math.huge
	for _, pt in ipairs(square) do
		local d = (pt - pos):Length2D()
		if d < my_d then my_pt, my_d = pt, d end
	end
	if NPC.HasModifier(hero, PLATE) and my_pt and my_d < 95 then
		local sharer = ally_on_pt(pos, 95)
		if sharer then
			sready.holdout_overlap_since = sready.holdout_overlap_since or t
			local ov = t - sready.holdout_overlap_since
			local my_id = Entity.GetIndex(hero)
			local s_id = Entity.GetIndex(sharer.unit)
			if (my_id > s_id and ov >= 0.7) or ov >= 2.0 then
				ban_pt(my_pt, 7.0)
				sready.holdout_cur = nil
				sready.holdout_overlap_since = nil
				log("holdout: yielding shared 2x2 plate to ally")
			else
				set_task("plate", "holdout")
				return true
			end
		else
			sready.holdout_overlap_since = nil
			sready.holdout_cur = my_pt
			if NPC.IsRunning(hero) then order(ORDER.DOTA_UNIT_ORDER_STOP) end
			set_task("plate", "holdout")
			return true
		end
	else
		sready.holdout_overlap_since = nil
	end

	-- Pick the nearest free reachable corner of the 2x2 square
	local cands = {}
	for _, pt in ipairs(square) do
		local wp = GridNav.IsTraversable(pt) and pt or spot.snap_walkable(pt, 95)
		if wp then
			local d = (wp - pos):Length2D()
			local reach = (d <= 120) or plates.near_path_ok(pos, wp, 105)
			cands[#cands + 1] = {
				pos = pt,
				wp = wp,
				d = d,
				reach = reach,
				occ = ally_on_pt(pt, 95) ~= nil,
				bad = is_bad_pt(pt),
			}
		end
	end
	if #cands == 0 then return false end
	table.sort(cands, function(a, b)
		if a.occ ~= b.occ then return not a.occ end
		if a.bad ~= b.bad then return not a.bad end
		if a.reach ~= b.reach then return a.reach end
		return a.d < b.d
	end)

	local best = nil
	if sready.holdout_cur then
		for _, c in ipairs(cands) do
			if not c.occ and not c.bad and c.reach and (c.pos - sready.holdout_cur):Length2D() < 65 then
				best = c
				break
			end
		end
	end
	best = best or cands[1]
	if not best or not best.reach then return false end
	sready.holdout_cur = best.pos

	local d_wp = (best.wp - pos):Length2D()
	if d_wp > 120 and stalled(pos, best.wp, 3.0) then
		ban_pt(best.pos, 7.0)
		sready.holdout_cur = nil
		return true
	end
	set_task("plate", "holdout")
	if d_wp > 105 then
		walk_to(best.wp, false)
	elseif d_wp > 32 then
		move_to(best.wp, false)
	end
	return true
end

function sready.log_once(hero, pos, ready_peers)
	if sready.logged then return end
	sready.logged = true
	local mods = {}
	for _, rp in ipairs(ready_peers) do
		for _, m in ipairs(NPC.GetModifiers(rp.unit) or {}) do
			local mn = Modifier.GetName(m) or ""
			if mn:find("dark_carnival", 1, true) then mods[#mods + 1] = mn end
		end
		if #mods >= 4 then break end
	end
	local units = {}
	for _, npc in ipairs(fight.world()) do
		if npc ~= hero and Entity.IsAlive(npc) and not NPC.IsHero(npc) then
			local d = (Entity.GetAbsOrigin(npc) - pos):Length2D()
			if d < 1800 then
				local n = NPC.GetUnitName(npc) or ""
				if n ~= "" and n ~= "npc_dota_thinker" and #units < 6 then
					units[#units + 1] = string.format("%s@%.0f", n:gsub("^npc_dota_dark_carnival_", "dc_"), d)
				end
			end
		end
	end
	Log.Write(string.format("[Self-Play] Поиск стартовой кнопки (%s): ready_peers=%d mods=[%s] near=[%s]",
		tostring(run.encounter), #ready_peers, table.concat(mods, ","), table.concat(units, ",")))
end

function sready.step(hero, label, anchor, opts)
	local enc = run.encounter or ""
	if sready.enc ~= enc then sready.reset(enc) end
	local pos = Entity.GetAbsOrigin(hero)
	local t = now()

	if sready.has_ready_mod(hero, opts) then
		-- Never sit AFK stacked on top of another teammate sharing the exact same individual start pad!
		local r_peers, r_ready = sready.update_peers(hero, t, opts)
		local sharer, individual = nil, false
		for _, pe in ipairs(r_peers) do
			if (pe.pos - pos):Length2D() < 116 and math.abs(pe.pos.z - pos.z) <= 65 then
				sharer = pe
				break
			end
		end
		if sharer then
			if opts and (opts.rope or opts.mystery or opts.brawl) then
				individual = true
			else
				for _, rp in ipairs(r_ready) do
					if (rp.pos - pos):Length2D() > 140 then individual = true break end
				end
			end
		end
		-- Walking past a teammate's occupied plate toward our own free sready.cur: don't stall on their plate!
		local passing_ally_pad = sharer and individual and sready.cur
			and (sready.cur.pos - pos):Length2D() > 110
			and not sready.occupied(r_peers, sready.cur.pos, (opts and opts.brawl) and 105 or 96)
		if passing_ally_pad then
			sready.overlap_since, sready.ready_since = nil, nil
		-- Only peel off when pads are actually individual (never step off a shared group ready pad every 0.7s!)
		elseif sharer and individual then
			sready.overlap_since = sready.overlap_since or t
			sready.ready_since = sready.ready_since or t
			local my_id = Entity.GetIndex(hero)
			local s_id = Entity.GetIndex(sharer.unit)
			local ov = t - sready.overlap_since
			if (my_id > s_id and ov >= 0.7) or ov >= 2.0 then
				sready.tried[#sready.tried + 1] = Vector(pos.x, pos.y, pos.z)
				sready.cur, sready.arrived, sready.clicked = nil, nil, false
				sready.overlap_since, sready.ready_since = nil, nil
				log("sready: yielding shared start button to ally", label)
			else
				set_task("sideshow", label .. ": ready")
				return true
			end
		else
			sready.overlap_since = nil
			sready.ready_since = sready.ready_since or t
			if opts and opts.rope and rope.logic and not rope_pad_offset then
				rope_pad_offset = pos - rope.logic
				log("rope pad learned on ready", string.format("%.0f,%.0f", rope_pad_offset.x, rope_pad_offset.y))
			end
			-- If we stepped onto a free ready plate while moving (e.g. walking along a 1x4 row of plates),
			-- finish centering on it or stop cleanly so momentum doesn't carry us right off the plate!
			if NPC.IsRunning(hero) then
				if sready.cur and (sready.cur.pos - pos):Length2D() <= 95 then
					if (sready.cur.pos - pos):Length2D() > 24 then
						move_to(sready.cur.pos, false)
					end
				elseif t >= (sready.hold_sent or 0) then
					sready.hold_sent = t + 0.45
					order(ORDER.DOTA_UNIT_ORDER_HOLD_POSITION)
					run.last_move, run.path = nil, nil
					sready.cur, sready.arrived = nil, nil
				end
			else
				sready.cur, sready.arrived = nil, nil
			end
			set_task("sideshow", label .. ": ready")
			return true
		end
	else
		sready.overlap_since, sready.ready_since = nil, nil
	end

	-- Fast path when a genuine destination airlock plate circle exists right here
	-- (skip the old entrance airlock behind us if teammates or ready peers are elsewhere!)
	if not (opts and opts.rope) and not (opts and opts.cannon) and not (opts and opts.brawl) and not (opts and opts.globe) and not (opts and opts.mystery) then
		local _, rpeers, team_c = plates.ally_info(hero)
		local airlock = find_airlock(hero)
		if airlock and (not (opts and opts.strict) or wants("StandOnPressurePlate") or #rpeers > 0) then
			local ao = Entity.GetAbsOrigin(airlock)
			local is_old_spawn = (not run.in_airlock) and (
				(run.safe and (ao - run.safe):Length2D() < 1100)
				or (run.stage_start_pos and (ao - run.stage_start_pos):Length2D() < 1100)
			)
			local peer_elsewhere = (rpeers[1] and (rpeers[1].pos - ao):Length2D() > 550)
				or (team_c and (team_c - ao):Length2D() > 750)
			if (ao - pos):Length2D() < 1600 and not is_old_spawn and not peer_elsewhere then
				return stand_on_plate(hero)
			end
		end
	end

	-- Re-evaluate active candidate (immediately peel off if a teammate occupies it or it hits a wall!)
	if sready.cur then
		local cur = sready.cur
		local d = (cur.pos - pos):Length2D()
		local cur_peers = sready.update_peers(hero, t, opts)
		local taken = (cur.prio < 8.5) and sready.occupied(cur_peers, cur.pos, (opts and opts.brawl) and 105 or 96)
		if d < 52 then
			sready.arrived = sready.arrived or t
			if cur.click and not sready.clicked and cur.npc and Entity.IsEntity(cur.npc) and Entity.IsAlive(cur.npc) and t - sready.arrived > 0.45 then
				sready.clicked = true
				talk_to(cur.npc)
			end
		end
		local hit_wall = d > 95 and stalled(pos, cur.pos, 3.4)
		local hold_lim = (opts and opts.brawl and cur.prio <= 2.85) and 3.6
			or ((opts and opts.mystery and cur.prio <= 2.5) and 2.4 or 0.95)
		local expired = (taken and (d > 85 or (sready.arrived and t - sready.arrived > 0.55)))
			or (sready.arrived and t - sready.arrived > hold_lim)
			or hit_wall
		if expired then
			if hit_wall then
				sready.bad_wall = sready.bad_wall or {}
				sready.bad_wall[#sready.bad_wall + 1] = {pos = Vector(cur.pos.x, cur.pos.y, cur.pos.z), until_t = t + 28.0}
				log("sready: skipping behind-wall/stalled start button", string.format("%.0f,%.0f", cur.pos.x, cur.pos.y))
			elseif taken then
				-- Teammate claimed this pad while we stood there: ban it briefly so gather doesn't ping-pong us back into it
				sready.mark_cooldown(cur.pos, 6.5)
				log("sready: yielding start pad (teammate claimed it)", string.format("%.0f,%.0f", cur.pos.x, cur.pos.y))
			end
			sready.tried[#sready.tried + 1] = cur.pos
			sready.cur, sready.arrived, sready.clicked = nil, nil, false
		end
	end

	if not sready.cur then
		local cands, found, _, ready_peers = sready.gather(hero, pos, anchor, opts)
		if #cands == 0 then
			if not (opts and opts.strict) and #sready.tried > 0 then
				-- Reset tried list (keeping `sready.bad_wall` blocked so we NEVER rub the same wall again!)
				sready.tried = {}
				cands, found, _, ready_peers = sready.gather(hero, pos, anchor, opts)
			end
			if #cands == 0 then
				if not (opts and opts.strict) and t - sready.started > 4 then
					sready.log_once(hero, pos, ready_peers)
				end
				return false
			end
		end
		if t - sready.started > 4 then sready.log_once(hero, pos, ready_peers) end
		sready.cur = cands[1]
		sready.arrived, sready.clicked = nil, false
	end

	set_task("sideshow", label .. ": start button")
	local cur = sready.cur
	local cur_d = (cur.pos - pos):Length2D()
	if cur.click and cur.npc and Entity.IsEntity(cur.npc) and Entity.IsAlive(cur.npc) and cur_d < 190 then
		talk_to(cur.npc)
	elseif cur_d <= 26 then
		-- Standing squarely on the exact center of the start pad
		return true
	elseif cur.pad or cur_d <= 135 then
		-- Pads straddling GridNav-blocked cells: right-click them like a player would (engine route)
		move_to(cur.pos, false)
	else
		walk_to(cur.pos)
	end
	return true
end

-- Universal room-entry fallback for minigames: when start buttons aren't visible/found yet (still at the backstage
-- doorway, buttons in fog, or teammates still running ahead), walk forward into the minigame room instead of idling!
function sready.advance_into_room(hero, label, opts)
	local pos = Entity.GetAbsOrigin(hero)
	local t = now()
	local peers, ready_peers, still_peers = sready.update_peers(hero, t, opts)
	local rope_from_old = (opts and opts.rope) and run.stage_start_pos ~= nil and plates.is_old_point(run.stage_start_pos, 650)
	local start_p = (not run.in_airlock and not backstage_open() and ((opts and opts.rope) and rope_from_old or plates.start_is_old())) and run.stage_start_pos or nil
	local my_from_start = start_p and (pos - start_p):Length2D() or 0
	local is_mys = opts and opts.mystery
	local is_brawl = opts and opts.brawl
	local is_rope = opts and opts.rope
	local is_globe = opts and opts.globe
	local is_cannon = opts and opts.cannon
	local is_near = is_mys or is_brawl or is_rope or is_globe or is_cannon
	local function is_old(pt)
		if not pt then return true end
		if start_p and (pt - start_p):Length2D() < (is_rope and 560 or (is_near and 180 or 560)) then return true end
		if plates.is_old_point and plates.is_old_point(pt, is_rope and 560 or (is_mys and 430 or (is_near and 240 or (start_p and 520 or 320)))) then return true end
		return false
	end
	local dest = nil
	-- 1) Ready teammates first (even if their exact neighbor pad is still hidden in fog)
	--    In Rolling Globe, never walk onto an already-mounted teammate's occupied ball once near the arena!
	if #ready_peers > 0 then
		local sx, sy, sz, cnt = 0, 0, 0, 0
		for _, rp in ipairs(ready_peers) do
			if not is_old(rp.pos) then
				sx, sy, sz, cnt = sx + rp.pos.x, sy + rp.pos.y, sz + rp.pos.z, cnt + 1
			end
		end
		if cnt > 0 then
			local c = Vector(sx / cnt, sy / cnt, sz / cnt)
			local min_rp_d = is_globe and 900 or 220
			if (c - pos):Length2D() > min_rp_d then dest = c end
		end
	end
	-- 2) Furthest teammate who already ran ahead into the minigame room (skip mounted globe allies!)
	if not dest and #peers > 0 then
		local best_p, best_score = nil, -1
		for _, pe in ipairs(peers) do
			if not is_old(pe.pos) and not (is_globe and pe.ready) then
				local d_me = (pe.pos - pos):Length2D()
				local d_st = start_p and (pe.pos - start_p):Length2D() or d_me
				local ahead = (not start_p and d_me > 260) or (start_p and d_st > my_from_start + 200 and d_me > 220)
				if ahead and d_me < 4800 and plates.near_path_ok(pos, pe.pos, 160) then
					if d_st > best_score then best_p, best_score = pe.pos, d_st end
				end
			end
		end
		if best_p then dest = best_p end
	end
	-- 3) Mode landmark (e.g. rope.logic / mystery room center), map hint/arrow, or arena center ahead of entrance
	if not dest then
		local mys_ctr = nil
		if is_mys then
			local bx, by, bz, bn = 0, 0, 0, 0
			for _, n in ipairs(fight.world()) do
				if n ~= hero and Entity.IsEntity(n) then
					local un = NPC.GetUnitName(n) or ""
					if un == "npc_dota_dark_carnival_mystery_box" then
						local o = Entity.GetAbsOrigin(n)
						if o and (o - pos):Length2D() < 5000 then mys_ctr = o break end
					elseif un == "npc_dota_dark_carnival_ringmaster_box" then
						local o = Entity.GetAbsOrigin(n)
						if o and (o - pos):Length2D() < 5200 then
							bx, by, bz, bn = bx + o.x, by + o.y, bz + o.z, bn + 1
						end
					end
				end
			end
			if not mys_ctr and bn >= 1 then mys_ctr = Vector(bx / bn, by / bn, bz / bn) end
		end
		local brawl_ctr = is_brawl and sready.find_room_origin(hero, "brawl") or nil
		local globe_ctr = is_globe and sready.find_room_origin(hero, "globe") or nil
		local cannon_ctr = is_cannon and sready.find_room_origin(hero, "cannon") or nil
		local cands = {
			opts and opts.fallback_pos,
			mys_ctr,
			brawl_ctr,
			globe_ctr,
			cannon_ctr,
			hint_spot(hero),
			run.arrow,
			spot.arena_center and spot.arena_center(hero, pos),
		}
		for i = 1, 8 do
			local cand = cands[i]
			if cand and not is_old(cand) and (cand - pos):Length2D() > 260 and plates.near_path_ok(pos, cand, 160) then
				dest = cand
				break
			end
		end
	end
	if dest then
		set_task("sideshow", label .. ": into room")
		walk_to(dest, false)
		return true
	end
	-- 4) Last resort when standing right at the entrance doorway with fog ahead: step along the deepest open ray into the room
	-- NEVER run the 780u longest-ray probe on Balance Act (narrow vertical ledge: longest ray points straight into a corner wall!).
	if not is_rope and ((not start_p) or my_from_start < 650) then
		local best_ray, best_reach = nil, 240
		for k = 0, 11 do
			local ang = k * (math.pi / 6)
			local ca, sa = math.cos(ang), math.sin(ang)
			local reach, last_ok = 0, nil
			for dist_r = 96, 780, 64 do
				local cand = Vector(pos.x + ca * dist_r, pos.y + sa * dist_r, pos.z)
				if not GridNav.IsTraversable(cand) then break end
				if is_old(cand) and dist_r > 260 then break end
				reach, last_ok = dist_r, cand
			end
			if last_ok and not is_old(last_ok) and reach > best_reach then
				best_reach, best_ray = reach, last_ok
			end
		end
		if best_ray then
			set_task("sideshow", label .. ": into room")
			walk_to(best_ray, false)
			return true
		end
	end
	-- 4b) Rolling Globe active arena/fog explorer: the corridor from the previous airlock can exceed 650u
	--     and balls/logic entities may sit in Fog of War ahead. Push deeper into unexplored arena space instead of idling!
	if is_globe and side.globe then
		local g = side.globe
		g.explored = g.explored or {}
		local ep = g.explore_pt
		if ep then
			local cur_d = (ep.pos - pos):Length2D()
			if cur_d <= 160 then
				g.explored[#g.explored + 1] = ep.pos
				g.explore_pt = nil
			elseif t >= ep.until_t or (ep.last_d and cur_d > ep.last_d - 45 and t - (ep.last_t or t) > 2.2) then
				g.explored[#g.explored + 1] = ep.pos
				if cur_d > 160 then
					local ux, uy = (ep.pos.x - pos.x) / math.max(cur_d, 1), (ep.pos.y - pos.y) / math.max(cur_d, 1)
					learn_wall_cell(pos.x + ux * 90, pos.y + uy * 90, 22)
				end
				g.explore_pt = nil
			else
				if not ep.last_d or cur_d < ep.last_d - 45 then ep.last_d, ep.last_t = cur_d, t end
				set_task("sideshow", label .. ": into room")
				walk_to(ep.pos, false)
				return true
			end
		end
		-- Reference origin to push away from (entrance / previous airlock)
		local ref_old = start_p
		if not ref_old and run.old_al_pts and #run.old_al_pts > 0 then
			local od = math.huge
			for _, op in ipairs(run.old_al_pts) do
				local dd = math.sqrt((pos.x - op.x) ^ 2 + (pos.y - op.y) ^ 2)
				if dd < od then od, ref_old = dd, Vector(op.x, op.y, op.z or pos.z) end
			end
		end
		local fx, fy = 0, 0
		if ref_old then
			local dx, dy = pos.x - ref_old.x, pos.y - ref_old.y
			local dl = math.sqrt(dx * dx + dy * dy)
			if dl > 60 then fx, fy = dx / dl, dy / dl end
		end
		local function pick_globe_explore(ignore_visited)
			local step = 128
			local sx, sy = math.floor(pos.x / step), math.floor(pos.y / step)
			local q = {{sx, sy, 0}}
			local vis_m = {[(sx + 1024) * 4096 + (sy + 1024)] = true}
			local cells = run.wall_cells
			local z = pos.z
			local dirs = {{1,0},{-1,0},{0,1},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1}}
			local head = 1
			local best_pt, best_sc = nil, -math.huge
			while head <= #q and head <= 240 do
				local cur = q[head]
				head = head + 1
				local cx, cy, dist = cur[1], cur[2], cur[3]
				if dist >= 4 and dist <= 16 then
					local wx, wy = (cx + 0.5) * step, (cy + 0.5) * step
					local wv = Vector(wx, wy, z)
					local skip = is_old(wv)
					if not skip and not ignore_visited then
						for _, vp in ipairs(g.explored) do
							if (vp - wv):Length2D() < 420 then skip = true; break end
						end
					end
					if not skip then
						local sc = dist * 55
						if ref_old then
							sc = sc + math.min(1800, (wv - ref_old):Length2D() * 0.55)
							if fx ~= 0 or fy ~= 0 then
								local vx, vy = wx - pos.x, wy - pos.y
								local vl = math.sqrt(vx * vx + vy * vy)
								if vl > 1 then sc = sc + ((vx * fx + vy * fy) / vl) * 350 end
							end
						end
						if plates.point_visible(wv) == false then sc = sc + 480 end
						if sc > best_sc then best_sc, best_pt = sc, wv end
					end
				end
				if dist < 16 then
					for _, dv in ipairs(dirs) do
						local nx, ny = cx + dv[1], cy + dv[2]
						local mk = (nx + 1024) * 4096 + (ny + 1024)
						if not vis_m[mk] then
							local wx, wy = (nx + 0.5) * step, (ny + 0.5) * step
							local mx, my = (cx + nx + 1) * 64, (cy + ny + 1) * 64
							local wk = grid_key(cell_of(wx), cell_of(wy))
							if not wall_cell_blocked(cells, wk, t) then
								local nv = Vector(wx, wy, z)
								if GridNav.IsTraversable(nv) and GridNav.IsTraversable(Vector(mx, my, z)) then
									vis_m[mk] = true
									q[#q + 1] = {nx, ny, dist + 1}
								end
							end
						end
					end
				end
			end
			return best_pt
		end
		local next_pt = pick_globe_explore(false)
		if not next_pt and #g.explored > 0 then
			g.explored = {Vector(pos.x, pos.y, pos.z)}
			next_pt = pick_globe_explore(true)
		end
		if next_pt and (next_pt - pos):Length2D() > 220 then
			g.explore_pt = {pos = next_pt, until_t = t + 6.5, last_d = (next_pt - pos):Length2D(), last_t = t}
			set_task("sideshow", label .. ": into room")
			walk_to(next_pt, false)
			return true
		end
	end
	return false
end

-- Before the start: stand on a start pad until the mode says we're ready. Uses learned offset first,
-- then ready teammates / row extrapolation / nearby props so we never stall on the first run.
local function rope_setup(hero, pos, is_ready)
	if is_ready or NPC.HasModifier(hero, ROPE_READY) then
		if rope.logic and not rope_pad_offset then
			rope_pad_offset = pos - rope.logic
		end
		if not rope.ready_logged then
			rope.ready_logged = true
			log("rope ready at", string.format("%.0f,%.0f", pos.x, pos.y))
		end
		set_task("sideshow", "balance act: ready")
		return true
	end
	if not rope.surveyed and ui.debug:Get() then
		rope.surveyed = true
		local count, near = {}, {}
		for _, e in ipairs(fight.entities()) do
			local class = Entity.GetClassName(e) or "?"
			local o = Entity.GetAbsOrigin(e)
			local d = (o - pos):Length2D()
			if d < 3000 then
				count[class] = (count[class] or 0) + 1
				if not near[class] or d < near[class].d then near[class] = {d = d, p = o} end
			end
		end
		for class, n in pairs(count) do
			log("rope survey", class, n, string.format("nearest %.0f,%.0f", near[class].p.x, near[class].p.y))
		end
	end
	local room_o = sready.find_room_origin(hero, "rope")
	local entry_anchor = room_o and sready.offset_pt(room_o, {-3520, 0, 0}, pos.z) or nil
	local anchor = entry_anchor or (rope.logic and rope_pad_offset and (rope.logic + rope_pad_offset)) or nil
	-- Prefer direct free-tightrope mount (handles exact offsets, visible pads, ally lanes & chasm edge with zero corner wandering!)
	if sready.rope_mount(hero) then return true end
	if sready.step(hero, "balance act", anchor, {rope = true, strict = true, quad_ok = true}) then return true end
	if sready.advance_into_room(hero, "balance act", {rope = true, fallback_pos = anchor}) then return true end
	set_task("sideshow", "balance act")
	return true
end

function selfplay.OnLinearProjectileCreate(data)
	if not run._ui_en or not run._in_mode_v then return end
	local enc = run.encounter or ""
	if not enc:find("^bonus_") or enc == "bonus_player_battle" then return end
	local name = (data and (data.fullName or data.name) or ""):lower()
	-- Event pickups, wind gusts, consumables and rolling_globe_drop effects also travel as linear projectiles!
	if side_is_reward_fx(name) or name:find("wind", 1, true) or name:find("confetti", 1, true)
		or name:find("balloon", 1, true) or name:find("firework", 1, true) or name:find("gold", 1, true)
		or name:find("bag", 1, true) or name:find("xp", 1, true) or name:find("drop", 1, true)
		or name:find("unicycle", 1, true) then
		return
	end
	local o, v = data.origin, data.velocity
	if not o or not v then return end
	local speed = math.sqrt(v.x * v.x + v.y * v.y)
	if speed < 50 then return end
	local distance = (data.distance and data.distance > 0) and data.distance or 3000
	local entry = {x = o.x, y = o.y, vx = v.x, vy = v.y, t = now(), life = distance / speed}
	-- Only generic projectile tracking remains (used for hazard dodging in fights);
	-- Tightrope/Globe no longer self-play, their projectile consumers were removed.
	side.projs[data.handle or (#side.projs + 1)] = entry
end

function selfplay.OnLinearProjectileDestroy(data)
	if data and data.handle then
		side.projs[data.handle] = nil
	end
end

-- True only for actual Unicycle Derby race modifiers (never Unicycle souvenir/relic/affix/item modifiers).
function side.has_unicycle_race_mod(npc, include_extra)
	for _, m in ipairs(NPC.GetModifiers(npc) or {}) do
		local mn = (Modifier.GetName(m) or ""):lower()
		if mn ~= ""
			and not mn:find("item_", 1, true)
			and not mn:find("relic", 1, true)
			and not mn:find("souvenir", 1, true)
			and not mn:find("affix", 1, true)
			and not mn:find("cooldown", 1, true)
			and not mn:find("ready", 1, true)
			and not mn:find("ambient", 1, true)
			and not mn:find("watcher", 1, true)
			and not mn:find("reward", 1, true)
			and not mn:find("complete", 1, true)
			and not mn:find("finished", 1, true)
			and not mn:find("cogliacci", 1, true) then
			if mn:find("unicycle_race", 1, true)
				or mn:find("motorcycle", 1, true)
				or mn:find("motorbike", 1, true) then
				return true
			end
			if include_extra and (mn:find("unicycle", 1, true) or mn:find("chopper", 1, true)
				or mn:find("scooter", 1, true) or mn:find("trike", 1, true)
				or mn:find("kart", 1, true) or mn:find("vehicle", 1, true)
				or mn:find("derby", 1, true)) then
				return true
			end
		end
	end
	return false
end

-- Active sideshow auto-detector: catches Act 2 minigames even if the HUD class name omits `bonus_`
-- (e.g. `sideshow_*`, `minigame_*`, or delayed HUD class update right after teleport).
function side.detect_kind(hero)
	local enc = (run.encounter or ""):lower()
	if enc:find("cannon", 1, true) then return "cannon" end
	if enc:find("unicycle", 1, true) or enc:find("motorcycle", 1, true) or enc:find("motorbike", 1, true)
		or enc:find("bike", 1, true) or enc:find("race", 1, true) or enc:find("derby", 1, true) then
		return "unicycle"
	end
	if enc:find("globe", 1, true) or enc:find("balloon", 1, true)
		or (enc:find("ball", 1, true) and not enc:find("cannon", 1, true)) then
		return "globe"
	end
	if enc:find("tight_rope", 1, true) or enc:find("rope", 1, true) then return "rope" end
	if enc:find("mystery", 1, true) or enc:find("shuffle", 1, true) then return "mystery" end
	if enc == "bonus_player_battle" or enc:find("brawl", 1, true) or enc:find("player_battle", 1, true) then
		return "brawl"
	end
	-- Ability / modifier fingerprint fallback (zero false positives on normal combat waves!)
	if NPC.GetAbility(hero, "dark_carnival_hero_cannonball_fire")
		or side.find_ability_matching(hero, {"cannonball_fire", "cannon_fire"}) then
		return "cannon"
	end
	if NPC.GetAbility(hero, "dark_carnival_mystery_box_open")
		or NPC.HasModifier(hero, "modifier_dark_carnival_mystery_box_in_box") then
		return "mystery"
	end
	if NPC.GetAbility(hero, "dark_carnival_rolling_globe_mad_dash") then
		return "globe"
	end
	local hmods = side.all_mods_str(hero)
	if hmods:find("tight_rope", 1, true) then return "rope" end
	if hmods:find("rolling_globe", 1, true) or hmods:find("globetrot", 1, true) then return "globe" end
	if side.has_unicycle_race_mod(hero, false) then
		return "unicycle"
	end
	if enc:find("^bonus_") or enc:find("^sideshow_") or enc:find("^minigame_") then
		return "other"
	end
	return nil
end

local function sideshow_step(hero, forced_kind)
	scan_field(hero)
	local t = now()
	local name = run.encounter or ""
	local kind = forced_kind or side.detect_kind(hero)
	if not kind then return false end

	if kind == "cannon" then
		local pos = Entity.GetAbsOrigin(hero)
		if side.cannon_done then
			if backstage_open() and sready.post_round_loot(hero, pos) then return true end
			return false
		end
		local spell = NPC.GetAbility(hero, "dark_carnival_hero_cannonball_fire")
			or side.find_ability_matching(hero, {"cannonball_fire", "cannon_fire"})
		local spell_active = spell ~= nil and not Ability.IsHidden(spell) and Ability.IsActivated(spell)
		local in_cannon_mod = false
		for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
			local mn = (Modifier.GetName(m) or ""):lower()
			if (mn:find("cannonball", 1, true) or mn:find("in_cannon", 1, true))
				and not mn:find("cooldown", 1, true) then
				in_cannon_mod = true
				break
			end
		end

		-- 1) Round is OVER: grab nearby post-round coins/drops first, then hand straight back to stage_step!
		if backstage_open() and not spell_active and not in_cannon_mod then
			if sready.post_round_loot(hero, pos) then return true end
			side.cannon_done = true
			side.cannon_ready_since = nil
			return false
		end

		-- 2) Already mounted inside a cannon: Umbrella's Cannonball Auto Fire owns the shooting now.
		-- Do not order anything; just wait out the round (it will eject us when over).
		if spell_active or in_cannon_mod then
			if not side.cannon_open then
				side.cannon_open = true
				plates.clear_nav_cache()
			end
			side.cannon_mounted = true
			side.cannon_ready_since = nil
			set_task("sideshow", "cannonball")
			return true
		end
		side.cannon_ready_since = nil

		-- 3) No pressure_trigger buttons exist in Cannonball: go straight to a FREE cannon on the hill!
		if sready.cannon_mount(hero) then return true end
		if sready.cannon_hill_fallback(hero, pos) then return true end
		if sready.advance_into_room(hero, "cannonball", {cannon = true, fallback_pos = sready.find_room_origin(hero, "cannon")}) then return true end
		set_task("sideshow", "cannonball: to cannons")
		return true

	elseif kind == "unicycle" then
		-- Umbrella auto-plays the race itself: the bot handles ONLY entry (mounting a free vehicle directly),
		-- yields completely while riding, and exits once backstage opens (even if still mounted & stationary)!
		local pos = Entity.GetAbsOrigin(hero)
		local function active_uni_ab(ab_name)
			local ab = NPC.GetAbility(hero, ab_name)
			if ab and not Ability.IsHidden(ab) and Ability.IsActivated(ab) then return ab end
			return nil
		end
		local riding = (active_uni_ab("unicycle_race_speed_boost") ~= nil)
			or (active_uni_ab("unicycle_race_slow_down") ~= nil)
			or (active_uni_ab("unicycle_race_bananas") ~= nil)
			or (active_uni_ab("unicycle_race_summon_unicycle") ~= nil)
			or (side.find_ability_matching(hero, {"unicycle_race_speed", "unicycle_race_slow", "unicycle_jump", "motorcycle_boost", "race_boost", "race_jump"}) ~= nil)
		if not riding and side.has_unicycle_race_mod(hero, true) then
			riding = true
		end
		-- 1) Round is OVER (not riding): sweep nearby coins/drops first, then hand straight back to stage_step!
		if backstage_open() and not riding then
			if sready.post_round_loot(hero, pos) then return true end
			side.uni_done = true
			return false
		end
		-- 2) Already riding: yield completely to Umbrella's Unicycle autoplay; if backstage is open ("RIDE BACKSTAGE!")
		-- and we sit stationary for > 3.5s, return false so stage_step drives us into backstage.
		if riding then
			if not side.uni_open then
				side.uni_open = true
				plates.clear_nav_cache()
			end
			if backstage_open() then
				side.uni_exit_open_t = side.uni_exit_open_t or t
				if not side.uni_exit_pos or (pos - side.uni_exit_pos):Length2D() > 45 then
					side.uni_exit_pos = pos
					side.uni_exit_still_t = t
				elseif (t - (side.uni_exit_still_t or t)) > 3.5 then
					side.uni_done = true
					return false
				end
			else
				side.uni_exit_open_t, side.uni_exit_pos, side.uni_exit_still_t = nil, nil, nil
			end
			set_task("sideshow", "unicycle")
			return true
		end
		-- 3) No pressure_trigger buttons exist in Unicycle Derby: go straight to a FREE unicycle trigger!
		if sready.unicycle_mount(hero) then return true end
		if sready.advance_into_room(hero, "unicycle", {}) then return true end
		set_task("sideshow", "unicycle")
		return true

	elseif kind == "globe" then
		-- Umbrella's Rolling Globe Helper plays the globe run: the bot handles ONLY entry (mounting a free
		-- globe directly), yields 100% while mounted, and exits once backstage opens (never re-mounting once done)!
		local pos = Entity.GetAbsOrigin(hero)
		local g = side.globe
		local open_g = backstage_open()
		if side.globe_done then
			if open_g and sready.post_round_loot(hero, pos) then return true end
			return false
		end
		local dash_ab = NPC.GetAbility(hero, "dark_carnival_rolling_globe_mad_dash")
		local dash_live = dash_ab ~= nil and not Ability.IsHidden(dash_ab) and Ability.IsActivated(dash_ab)
		local has_mount_mod = dash_live or NPC.HasModifier(hero, "modifier_dark_carnival_rolling_globe_on_ball")
		if not has_mount_mod then
			for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
				local mn = (Modifier.GetName(m) or ""):lower()
				if mn ~= "" and not mn:find("cooldown", 1, true) and not mn:find("ready", 1, true)
					and not mn:find("souvenir", 1, true) and not mn:find("affix", 1, true)
					and not mn:find("relic", 1, true) and not mn:find("ambient", 1, true)
					and not mn:find("watcher", 1, true) and not mn:find("reward", 1, true)
					and not mn:find("complete", 1, true) and not mn:find("finished", 1, true)
					and not mn:find("snowball", 1, true) and not mn:find("gyroshell", 1, true)
					and not mn:find("rolling_thunder", 1, true) then
					if mn:find("globe", 1, true) or mn:find("rolling", 1, true) or mn:find("balloon", 1, true)
						or mn:find("balance", 1, true) or mn:find("mount", 1, true) or mn:find("vehicle", 1, true) then
						has_mount_mod = true
						break
					end
				end
			end
		end
		local cur_left = phase_left()
		if has_mount_mod and cur_left ~= nil and cur_left > 0 then
			g.min_left = g.min_left and math.min(g.min_left, cur_left) or cur_left
		end
		-- 1) Round is OVER (backstage open or dismounted at timer 0): grab nearby coins, lock globe_done, and exit!
		local dismounted_end = g.mounted_ever and not has_mount_mod
			and (open_g or (cur_left == 0 and g.min_left ~= nil and g.min_left <= 3))
		if (open_g and not has_mount_mod) or dismounted_end then
			if open_g and sready.post_round_loot(hero, pos) then return true end
			side.globe_done = true
			plates.clear_nav_cache()
			return false
		end
		-- 2) Mounted on globe: collect books/hearts first, dodge hazards second; exit once
		-- the backstage opens (with the still-hero escape for lingering mount mods).
		if has_mount_mod then
			if not g.open then
				g.open = true
				plates.clear_nav_cache()
			end
			g.mounted_ever = true
			if open_g then
				if not g.exit_pos or (pos - g.exit_pos):Length2D() > 45 then
					g.exit_pos = pos
					g.exit_still_t = t
				elseif (t - (g.exit_still_t or t)) > (dash_live and 3.5 or 1.8) then
					side.globe_done = true
					plates.clear_nav_cache()
					return false
				end
			else
				g.exit_pos, g.exit_still_t = nil, nil
			end
			-- Do not chase loot once the exit is open: stand still so the escape can trigger.
			if not open_g and globe_autoplay(hero) then return true end
			set_task("sideshow", "globe")
			return true
		end
		-- 3) No pressure_trigger start buttons exist in Rolling Globe (the 4 CDOTA_DarkCarnival_RollingGlobeBall
		--    entities ARE the start spots!). Never call sready.step here or the bot walks backwards onto the
		--    previous airlock's `61_pressure_plate_prop` as soon as the entrance curtain opens!
		if not g.open then
			local ally_mounted = false
			for _, pe in ipairs(plates.ally_info(hero)) do
				if sready.has_ready_mod(pe.unit, {globe = true}) then
					ally_mounted = true
					break
				end
			end
			if ally_mounted or #plates.get_globe_balls() > 0 then
				g.open = true
				plates.clear_nav_cache()
				log("globe: arena balls live -> mounting free globe")
			end
		end
		if sready.globe_mount(hero, true) then return true end
		if sready.globe_mount(hero, false) then return true end
		if sready.advance_into_room(hero, "globe", {globe = true, fallback_pos = sready.find_room_origin(hero, "globe")}) then return true end
		set_task("sideshow", "globe")
		return true

	elseif kind == "rope" then
		-- Umbrella's Tightrope Helper plays the rope walk: the bot handles ONLY entry (green start pad /
		-- room entry), yields completely while walking on the rope or waiting on the far side, and exits
		-- immediately once backstage opens!
		local pos = Entity.GetAbsOrigin(hero)
		if run.rope_fresh then
			run.rope_fresh = false
			rope.logic, rope.derived_origin, rope.logic_scan_t, rope.surveyed, rope.ready_logged, rope.start_seen = nil, nil, 0, false, false, nil
			rope.curtain_open, rope.was_ready, rope.was_plate_only, rope.ready_pos, rope.pre_curtain_pos, rope.ready_last_t = false, false, false, nil, nil, nil
			rope.prev_scan_pos, rope.finished, rope.bad_ents, rope.tgt = nil, false, {}, nil
			rope.mount_id, rope.mount_since, rope.mount_flip = nil, nil, 0
			rope.last_nav_clear, rope.ally_ready_cleared = 0, false
		end
		local jump_ab = NPC.GetAbility(hero, "dark_carnival_tight_rope_jump")
		local shield_ab = NPC.GetAbility(hero, "dark_carnival_tight_rope_shield")
		local on_rope = NPC.HasModifier(hero, ROPE_WALKING)
			or (jump_ab ~= nil and not Ability.IsHidden(jump_ab))
			or (shield_ab ~= nil and not Ability.IsHidden(shield_ab))
		local is_ready = NPC.HasModifier(hero, ROPE_READY)
		-- 1) Round is OVER: grab nearby post-round coins/drops first, then hand straight back to stage_step!
		if backstage_open() and not on_rope then
			if sready.post_round_loot(hero, pos) then return true end
			side.rope_done = true
			return false
		end
		-- 2) Currently walking on the rope: yield 100% to Umbrella's Tightrope Helper (NEVER call sready.step!)
		if on_rope then
			if not rope.curtain_open then
				rope.curtain_open = true
				plates.clear_nav_cache()
			end
			rope.start_seen = rope.start_seen or pos
			set_task("sideshow", "balance act")
			return true
		end
		-- 3) Already crossed to the far platform before backstage_open fires: hold calmly, NEVER walk back!
		if rope.finished or (rope.start_seen and (pos - rope.start_seen):Length2D() > 700) then
			rope.finished = true
			set_task("sideshow", "balance act: done")
			return true
		end
		if not rope.logic and t >= (rope.logic_scan_t or 0) then
			rope.logic_scan_t = t + 1.0
			local npc = nearest_npc(hero, function(name) return name == "npc_dota_dark_carnival_tight_rope" end)
			if npc then rope.logic = Entity.GetAbsOrigin(npc) end
		end
		-- 4) Detect curtain open (ally walking on rope, hero lost ROPE_READY/PLATE, or ejected >160u)
		if not rope.curtain_open then
			local ally_walking, ally_ready = false, false
			for _, pe in ipairs(plates.ally_info(hero)) do
				if NPC.HasModifier(pe.unit, ROPE_WALKING) then ally_walking = true break end
				if NPC.HasModifier(pe.unit, ROPE_READY) then ally_ready = true end
			end
			if ally_ready and not rope.ally_ready_cleared then
				rope.ally_ready_cleared = true
				plates.clear_nav_cache()
			end
			local has_pad = is_ready or (NPC.HasModifier(hero, PLATE) and not plates.is_old_point(pos, 560)
				and not (run.stage_start_pos and (pos - run.stage_start_pos):Length2D() < 560))
			if has_pad then
				local stale_tp = run.stage_start_pos and (pos - run.stage_start_pos):Length2D() < 180
					and (t - (run.stage_start_at or 0)) < 2.0
				if not stale_tp then
					rope.was_ready = true
					rope.was_plate_only = (not is_ready) and NPC.HasModifier(hero, PLATE)
					rope.ready_pos = pos
					rope.ready_last_t = t
				end
			end
			local jumped_out = rope.prev_scan_pos and (pos - rope.prev_scan_pos):Length2D() > 160
			rope.prev_scan_pos = pos
			local lost_ready = rope.was_ready and not has_pad and rope.ready_pos
				and (pos - rope.ready_pos):Length2D() <= 110
				and rope.ready_last_t and (t - rope.ready_last_t) <= 2.5
			if ally_walking or jumped_out or lost_ready then
				rope.curtain_open = true
				if rope.was_plate_only and rope.ready_pos then
					rope.pre_curtain_pos = rope.ready_pos
				end
				plates.clear_nav_cache()
				log("rope: curtain open -> stepping onto rope")
			end
		end
		if rope.curtain_open then
			-- If already standing alone on a ROPE_READY launch pad, hold calmly instead of stepping off!
			if is_ready then
				local shared_pad = false
				for _, pe in ipairs(plates.ally_info(hero)) do
					if (pe.pos - pos):Length2D() < 90 then shared_pad = true break end
				end
				if not shared_pad then
					set_task("sideshow", "balance act: ready")
					return true
				end
			end
			if sready.rope_mount(hero) then return true end
			if sready.step(hero, "balance act", nil, {rope = true, strict = true}) then return true end
			local ro_c = sready.find_room_origin(hero, "rope")
			local anc_c = ro_c and sready.offset_pt(ro_c, {-3520, 0, 0}, pos.z) or nil
			if anc_c and (anc_c - pos):Length2D() > 260 and plates.near_path_ok(pos, anc_c, 160) then
				set_task("sideshow", "balance act: into room")
				walk_to(anc_c, false)
				return true
			end
			set_task("sideshow", "balance act")
			return true
		end
		return rope_setup(hero, pos, is_ready)

	elseif kind == "mystery" then
		-- Umbrella auto-plays Mystery Shuffle (boxes included). The bot handles ONLY entry (stepping onto a
		-- free start button / entering the room pre-start), yields once shuffle begins, and exits once backstage opens!
		if backstage_open() then
			local pos = Entity.GetAbsOrigin(hero)
			if sready.post_round_loot(hero, pos) then return true end
			side.mbox_done = true
			return false
		end
		local has_open = NPC.GetAbility(hero, "dark_carnival_mystery_box_open")
			or side.find_ability_matching(hero, {"mystery_box_open", "open_box"})
		local in_box = NPC.HasModifier(hero, "modifier_dark_carnival_mystery_box_in_box")
		local open_ready = has_open and (not Ability.IsHidden or not Ability.IsHidden(has_open))
			and (not Ability.IsActivated or Ability.IsActivated(has_open))
		local round_live = side.mbox_started or in_box or open_ready or run.mbox_picking
		if not round_live then
			if sready.step(hero, "mystery", nil, {mystery = true, rect_ok = true, quad_ok = true}) then return true end
			if sready.advance_into_room(hero, "mystery", {mystery = true}) then return true end
		end
		set_task("sideshow", "mystery")
		return true

	elseif kind == "brawl" then
		-- Big Top Brawl (FFA PvP):
		-- Phase 1 (pre-start): 4 red star start buttons sit in the 4 corners of the wooden arena.
		-- Keep fight.brawl = false and claim a FREE corner button using the same clean logic as Mystery Boxes!
		-- Phase 2 (active fight): once pads deactivate together, real HP drops occur, timer resets, active mod /
		-- enemy team activates, or the 45s prep clock expires -> clear nav cache, turn fight.brawl = true and fight!
		-- Phase 3 (done / ejected / backstage open): mark brawl_done so we NEVER return to start buttons and exit cleanly.
		local pos = Entity.GetAbsOrigin(hero)
		local open_b = backstage_open()
		if run.brawl_done or side.brawl_done or (run.brawl_state and run.brawl_state.done) or open_b then
			fight.brawl = false
			run.brawl_done = true
			side.brawl_done = true
			if run.brawl_state then run.brawl_state.done = true end
			if open_b and sready.post_round_loot(hero, pos) then return true end
			return false
		end
		local bs = run.brawl_state
		if not bs or bs.enc ~= name then
			bs = {
				enc = name, entered = t, started = false, started_at = nil, done = false,
				saw_ready = false, max_ready = 0, my_ready_pos = nil, my_ready_t = nil,
				no_ready_since = nil, last_left = phase_left(), min_left = nil,
				logged_wait = false, hp_snap = {}, alive_snap = {}, last_nav_clear = t, brawl_o = nil,
			}
			run.brawl_state = bs
			plates.clear_nav_cache()
		end
		local t_in = t - bs.entered
		local cur_left = phase_left()
		local me_ready = sready.has_ready_mod(hero, {brawl = true})
		local peers, ready_peers, still_peers = sready.update_peers(hero, t, {brawl = true})
		local any_hurt, any_dead, any_real_enemy = false, false, false
		local dmg_n = 0
		local inv_st = Enum.ModifierState and Enum.ModifierState.MODIFIER_STATE_INVULNERABLE or 8
		local my_idx = Entity.GetIndex(hero)
		local my_hp = hp_frac(hero)
		if bs.hp_snap[my_idx] == nil or my_hp > bs.hp_snap[my_idx] then bs.hp_snap[my_idx] = my_hp end
		if t_in >= 2.5 and (bs.hp_snap[my_idx] - my_hp) >= 0.10 then dmg_n = dmg_n + 1 end
		for _, u in ipairs(fight.world()) do
			if u ~= hero and NPC.IsHero(u) and not NPC.IsIllusion(u) and not Entity.IsDormant(u) then
				local uid = Entity.GetIndex(u)
				if not Entity.IsAlive(u) then
					if t_in >= 2.0 and bs.alive_snap[uid] then any_dead = true end
				else
					bs.alive_snap[uid] = true
					local ud = (Entity.GetAbsOrigin(u) - pos):Length2D()
					if ud <= 3600 then
						local uhp = hp_frac(u)
						if bs.hp_snap[uid] == nil or uhp > bs.hp_snap[uid] then bs.hp_snap[uid] = uhp end
						if t_in >= 2.5 and (bs.hp_snap[uid] - uhp) >= 0.10 then dmg_n = dmg_n + 1 end
						if not Entity.IsSameTeam(hero, u) and not NPC.HasState(u, inv_st) then
							any_real_enemy = true
						end
					end
				end
			end
		end
		local ready_n = (me_ready and 1 or 0) + #ready_peers
		if ready_n > (bs.max_ready or 0) then bs.max_ready = ready_n end
		if me_ready then
			bs.my_ready_pos = pos
			bs.my_ready_t = t
		end
		if ready_n >= 1 then
			bs.saw_ready = true
			bs.no_ready_since = nil
		elseif bs.saw_ready then
			bs.no_ready_since = bs.no_ready_since or t
		end
		local lost_my_ready = bs.my_ready_pos ~= nil and not me_ready and #ready_peers == 0
			and (pos - bs.my_ready_pos):Length2D() <= 115
			and bs.my_ready_t ~= nil and (t - bs.my_ready_t) <= 2.5
		if dmg_n >= 2 or (dmg_n >= 1 and ready_n == 0 and ((bs.max_ready or 0) >= 2 or t_in >= 8.0)) then
			any_hurt = true
		end
		local active_mod = false
		for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
			local mn = (Modifier.GetName(m) or ""):lower()
			if (mn:find("player_battle", 1, true) or mn:find("brawl", 1, true))
				and (mn:find("active", 1, true) or mn:find("fight", 1, true) or mn:find("combat", 1, true) or mn:find("pvp", 1, true))
				and not mn:find("prep", 1, true) and not mn:find("wait", 1, true) and not mn:find("ready", 1, true) then
				active_mod = true
				break
			end
		end
		local timer_jumped = t_in >= 3.0 and cur_left ~= nil and bs.last_left ~= nil and (cur_left > bs.last_left + 8)
		if cur_left ~= nil then bs.last_left = cur_left end

		if not bs.started then
			local reason = nil
			if any_hurt then reason = "hero_damaged"
			elseif any_dead then reason = "hero_dead"
			elseif active_mod then reason = "active_mod"
			elseif timer_jumped then reason = "timer_reset"
			elseif any_real_enemy and #ready_peers == 0 and not me_ready and t_in >= 2.5 then reason = "enemy_team"
			elseif lost_my_ready and (bs.max_ready or 0) >= 2 then reason = "my_pad_cleared"
			elseif (bs.max_ready or 0) >= 3 and bs.no_ready_since and (t - bs.no_ready_since) >= 0.8 and t_in >= 3.5 then reason = "ready_cleared"
			elseif t_in >= 46.5 then reason = "prep_timeout"
			end
			if reason then
				bs.started = true
				bs.started_at = t
				fight.brawl = true
				plates.clear_nav_cache()
				log("brawl: FIGHT started", reason, string.format("t=%.1fs left=%s max_r=%d", t_in, tostring(cur_left), bs.max_ready or 0))
			else
				fight.brawl = false
				bs.brawl_o = bs.brawl_o or sready.find_room_origin(hero, "brawl")
				if not bs.logged_wait then
					bs.logged_wait = true
					log("brawl: pre-start -> stepping onto free corner button")
				end
				if sready.step(hero, "brawl", bs.brawl_o, {rect_ok = true, quad_ok = true, brawl = true}) then return true end
				if not me_ready then
					if t - (bs.last_nav_clear or 0) >= 1.5 then
						bs.last_nav_clear = t
						plates.clear_nav_cache()
					end
					if sready.advance_into_room(hero, "brawl", {brawl = true, fallback_pos = bs.brawl_o}) then return true end
				end
				-- While teammates are still running toward the 4 corner buttons,
				-- stay calmly in the arena instead of falling through to stage_step / running to the exit!
				if me_ready then
					set_task("sideshow", "brawl: ready")
				else
					set_task("sideshow", "brawl: find button")
				end
				return true
			end
		end

		if cur_left ~= nil and cur_left > 0 then
			bs.min_left = bs.min_left and math.min(bs.min_left, cur_left) or cur_left
		elseif bs.started_at and (t - bs.started_at) >= 12.0 and cur_left == 0 and bs.min_left and bs.min_left <= 4 then
			fight.brawl = false
			run.brawl_done = true
			side.brawl_done = true
			bs.done = true
			plates.clear_nav_cache()
			log("brawl: round ended (timer 0)")
			return false
		end

		fight.brawl = true
		-- Mid-brawl: prioritize nearby green heal cubes when injured, or close arena drops/crates when nobody is hugging us
		local near_foes = fight.enemies(hero, pos, 540)
		local hp_b = hp_frac(hero)
		if hp_b < 0.68 and #fight.enemies(hero, pos, 300) == 0 then
			local hdrop, hinfo = nearest_pickup(hero, 1100, {fast = true, safe_only = true, heal_priority = true, heal_only = true, hp_thresh = 0.78, check_path = true})
			if hdrop and hinfo and plates.approach_pickup(hero, hdrop, hinfo, 2.6) then
				set_task("sideshow", "brawl heal")
				return true
			end
		end
		if #near_foes == 0 then
			local bdrop, binfo = nearest_pickup(hero, 950, {fast = true, safe_only = true, check_path = true})
			if bdrop and binfo and (binfo.kind == "life" or binfo.kind == "coin" or binfo.kind == "tome" or binfo.kind == "affix" or hp_b < 0.76) then
				if plates.approach_pickup(hero, bdrop, binfo, 2.8) then
					set_task("sideshow", "brawl loot")
					return true
				end
			end
		end
		-- Hand off to aggressive stage_step combat (which suppresses exit push_goal while in brawl!)
		return false
	end

	-- Any other / future Act 2 bonus minigame:
	local pos = Entity.GetAbsOrigin(hero)
	-- Round over -> grab nearby coins/drops first, then hand straight back to stage_step (it walks out through the open exit)
	if backstage_open() then
		if sready.post_round_loot(hero, pos) then return true end
		return false
	end
	-- 0) Claim a FREE start button FIRST. Never loot / wander in before the mode has
	--    seen every player standing on the start pads (bot walked in early in chest rounds!).
	local short = (name ~= "" and name or "bonus"):gsub("^bonus_", ""):gsub("_", " ")
	if sready.step(hero, short, nil, {rect_ok = true, quad_ok = true}) then return true end
	if side.unknown_logged ~= name and name ~= "" then
		side.unknown_logged = name
		log("sideshow unknown encounter", name)
	end
	-- 1) Active enemies -> hand back to combat logic (hazard/reward self-play removed)
	if #fight.enemies(hero, pos, 3000) > 0 then return false end
	-- 2) Collect visible rewards on the way in (pure walk-to-pickup; no self-play)
	local rewards, hazards = side.scan_pickups_and_hazards(hero, pos, 2200)
	if #rewards > 0 then
		local best_r = rewards[1]
		if best_r and best_r.pos then
			walk_to(best_r.pos, false)
			set_task("sideshow", short)
			return true
	end
	end
	-- 3) Still at the doorway of an unknown bonus room: walk forward into the room to reveal start buttons!
	if sready.advance_into_room(hero, short, {}) then return true end
	-- 3) Ground pickups (coins / lives / tomes) in quiet bonus rooms
	local gdrop, ginfo = nearest_pickup(hero, 1800, {fast = true, safe_only = true, check_path = true})
	if gdrop and plates.approach_pickup(hero, gdrop, ginfo, 3.5) then
		set_task("sideshow", (name ~= "" and name or "bonus"):gsub("^bonus_", ""):gsub("_", " "))
		return true
	end
	return false
end
--#endregion

--#region Brain
local function airlock_step(hero)
	local function in_this_room(n)
		return n ~= nil and not Entity.IsDormant(n) and not plates.is_old_npc(n) and not plates.is_bad_npc(n)
	end
	local hpos_room = Entity.GetAbsOrigin(hero)
	-- Pick the best REACHABLE matching NPC inside this backstage room.
	-- Always runs wall-aware GridNav pathing (even for a single candidate) and penalizes fogged / heavily detoured
	-- targets so we never walk straight into a fence toward an adjacent or previous backstage.
	local function pick_room_npc(pred, max_r)
		local list = {}
		for _, n in ipairs(fight.world()) do
			if n ~= hero and Entity.IsAlive(n) and in_this_room(n) then
				local nm = NPC.GetUnitName(n) or ""
				if pred(nm, n) then
					local o = Entity.GetAbsOrigin(n)
					local d = (o - hpos_room):Length2D()
					if d <= (max_r or 4600) then
						local vis = plates.point_visible(o)
						list[#list + 1] = {n = n, o = o, d = d, vis = vis}
					end
				end
			end
		end
		if #list == 0 then return nil, math.huge end
		local best_it, best_sc = nil, math.huge
		for _, it in ipairs(list) do
			-- Use near_path_ok (checks 220u walkable ring) so shopkeepers behind counters / NPCs on unwalkable rugs always match!
			local ok, plen = plates.near_path_ok(hpos_room, it.o, 220)
			if ok then
				local sc = plen
				-- Adjacent/previous backstage behind a closed fence sits in fog of war: strongly prefer lit targets
				if it.vis == false then sc = sc + 2800 end
				-- Huge detour ratio usually means looping through another sector/wall gap
				if it.d > 260 and plen > it.d * 2.8 + 750 then sc = sc + 2200 end
				if sc < best_sc then best_sc, best_it = sc, it end
			end
		end
		if best_it then return best_it.n, best_it.d end
		return nil, math.huge
	end
	-- Note: post-round heal is granted automatically as a buff; the backstage shrine is decorative only.
	if not ui.objectives:Get() then return false end

	-- Backstage chests FIRST (right upon entering backstage / on the way to the shop!):
	-- open BOTH required elite chests AND proactive bonus/treasure/wooden chests + crates/vases,
	-- then immediately scoop up their dropped gold/loot BEFORE visiting the shopkeeper!
	local function hero_chest_channeling()
		if NPC.IsChannellingAbility(hero) then return true end
		for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
			local mn = (Modifier.GetName(m) or ""):lower()
			if mn:find("open_chest", 1, true) or mn:find("channel_chest", 1, true)
				or mn:find("channel_outpost", 1, true) or mn:find("elite_chest", 1, true) then
				return true
			end
		end
		return false
	end
	local function find_chest_spell()
		local direct = NPC.GetAbility(hero, "ability_dark_carnival_open_chest")
			or NPC.GetAbility(hero, "ability_dark_carnival_channel_chest")
			or NPC.GetAbility(hero, "ability_dark_carnival_channel_outpost")
			or NPC.GetAbility(hero, "ability_capture")
		if direct then return direct end
		for ai = 0, 15 do
			local ab = NPC.GetAbilityByIndex(hero, ai)
			if ab then
				local an = (Ability.GetName(ab) or ""):lower()
				if an ~= "" and not an:find("^special_bonus") and not an:find("balloon", 1, true) and not an:find("pie", 1, true)
					and (an:find("open_chest", 1, true) or an:find("channel_chest", 1, true) or an:find("capture", 1, true)
						or (an:find("dark_carnival", 1, true) and (an:find("chest", 1, true) or an:find("interact", 1, true)))) then
					return ab
				end
			end
		end
		return nil
	end
	local function is_backstage_chest(name, n, for_quest)
		if not name or name == "" then return false end
		local ln = name:lower()
		if ln:find("ringmaster_box", 1, true) or ln:find("mystery_box", 1, true)
			or ln:find("thinker", 1, true) or ln:find("shopkeeper", 1, true) then
			return false
		end
		local is_elite = (ln == "npc_dota_dark_carnival_elite_chest")
		local is_ch = is_elite
			or ln:find("chest", 1, true) ~= nil
			or ln:find("treasure", 1, true) ~= nil
			or ln:find("coffer", 1, true) ~= nil
			or ln:find("strongbox", 1, true) ~= nil
			or ln == "npc_dota_crate" or ln == "npc_dota_vase"
		if not is_ch then return false end
		local idx = Entity.GetIndex(n)
		if run.opened_chests and run.opened_chests[idx] then return false end
		-- If the OpenEliteChest objective already shows a green checkmark (teammate opened it),
		-- NEVER walk back to the lingering npc_dota_dark_carnival_elite_chest entity!
		if is_elite and not for_quest and run.objectives and run.objectives.OpenEliteChest == true then
			run.opened_chests = run.opened_chests or {}
			run.opened_chests[idx] = true
			return false
		end
		local st_enum = Enum.ModifierState
		local st_oog = st_enum and st_enum.MODIFIER_STATE_OUT_OF_GAME
		local st_unsel = st_enum and st_enum.MODIFIER_STATE_UNSELECTABLE
		if (st_oog and NPC.HasState(n, st_oog))
			or (not for_quest and st_unsel and NPC.HasState(n, st_unsel)) then
			run.opened_chests = run.opened_chests or {}
			run.opened_chests[idx] = true
			return false
		end
		if NPC.HasModifier(n, "modifier_dark_carnival_teleport_then_delete") then return false end
		for _, m in ipairs(NPC.GetModifiers(n) or {}) do
			local mn = (Modifier.GetName(m) or ""):lower()
			if mn:find("opened", 1, true) or mn:find("looted", 1, true) or mn:find("empty", 1, true)
				or mn:find("chest_open", 1, true) or mn:find("claimed", 1, true)
				or mn:find("complete", 1, true) or mn:find("captured", 1, true)
				or mn:find("unlocked", 1, true) or mn:find("activated", 1, true)
				or mn:find("already_open", 1, true) or mn:find("reward_given", 1, true)
				or mn:find("disabled", 1, true) or mn:find("inactive", 1, true)
				or mn:find("_used", 1, true) or mn:find("chest_used", 1, true) then
				run.opened_chests = run.opened_chests or {}
				run.opened_chests[idx] = true
				return false
			end
		end
		return true
	end
	local function open_chest_npc(chest, is_quest)
		local idx = Entity.GetIndex(chest)
		local ok_cn, cn_tmp = pcall(NPC.GetUnitName, chest)
		local cname = ((ok_cn and cn_tmp) or "chest"):lower()
		local cpos = Entity.GetAbsOrigin(chest)
		local cd = (cpos - hpos_room):Length2D()
		local t = now()
		run.opened_chests = run.opened_chests or {}
		local cw = run.chest_watch
		if not cw or cw.idx ~= idx then
			cw = {idx = idx, started = t, arrived = nil, wait_until = 0, tries = 0, channeling = false, chan_end = nil}
			run.chest_watch = cw
		end
		local is_elite = (cname == "npc_dota_dark_carnival_elite_chest")
		-- If the OpenEliteChest objective already completed (opened instantly or by teammate), stop immediately and loot!
		if is_elite and run.objectives and run.objectives.OpenEliteChest == true then
			run.opened_chests[idx] = true
			run.chest_watch = nil
			run.chest_stick = nil
			run.chest_loot_until = t + 2.6
			run.next_pickup_scan = 0
			return false
		end
		-- Active channel on the chest: NEVER interrupt or time out prematurely!
		if hero_chest_channeling() then
			cw.channeling = true
			cw.chan_end = nil
			cw.arrived = cw.arrived or t
			cw.tries = 0
			set_task("chest")
			run.chest_loot_until = t + 2.6
			if t - cw.started < 11.5 then return true end
		elseif cw.channeling then
			-- Channel just finished: short 0.45s grace, then mark opened and immediately sweep dropped loot!
			cw.chan_end = cw.chan_end or t
			if t - cw.chan_end >= 0.45 then
				run.opened_chests[idx] = true
				run.chest_watch = nil
				run.chest_stick = nil
				run.chest_loot_until = t + 2.6
				run.next_pickup_scan = 0
				log("chest: channel finished", cname, idx)
				return false
			end
			set_task("chest")
			return true
		end
		-- Watchdog: several interact attempts with zero channel ever starting (wrong interaction,
		-- dead server object, chest already consumed by a teammate) — stop standing forever (user report:
		-- chest approached but never opened). Give up and let the run continue.
		if not cw.channeling and (cw.tries or 0) >= 6 then
			run.opened_chests = run.opened_chests or {}
			run.opened_chests[idx] = true
			run.chest_watch = nil
			run.chest_stick = nil
			log("chest: giving up (no channel after 6 tries)", cname, idx)
			return false
		end
		if cd <= 220 then cw.arrived = cw.arrived or t end
		local ally_ch = false
		if cd <= 420 then
			for _, u in ipairs(fight.heroes()) do
				if u ~= hero and Entity.IsAlive(u) and NPC.IsHero(u) and not NPC.IsIllusion(u) and Entity.IsSameTeam(hero, u) then
					if (Entity.GetAbsOrigin(u) - cpos):Length2D() <= 240 and NPC.IsChannellingAbility(u) then
						ally_ch = true
						break
					end
				end
			end
		end
		local arrive_lim = ally_ch and 6.0 or (is_quest and 3.8 or 2.6)
		if (cw.arrived and t - cw.arrived > arrive_lim) or (t - cw.started > 9.5) then
			run.opened_chests[idx] = true
			run.chest_watch = nil
			run.chest_stick = nil
			run.chest_loot_until = t + 2.0
			local mnames = {}
			for _, m in ipairs(NPC.GetModifiers(chest) or {}) do
				local mn = Modifier.GetName(m) or ""
				if mn ~= "" and #mnames < 4 then mnames[#mnames + 1] = mn end
			end
			log("chest: done/skip", cname, idx, #mnames > 0 and table.concat(mnames, ",") or "nomods")
			return false
		end
		if not plates.watch_approach(hero, chest, cname) then
			run.opened_chests[idx] = true
			run.chest_watch = nil
			run.chest_stick = nil
			return false
		end
		set_task("chest")
		run.chest_loot_until = t + 2.2
		local is_crate = (cname == "npc_dota_crate" or cname == "npc_dota_vase")
		local inv_s = Enum.ModifierState and Enum.ModifierState.MODIFIER_STATE_INVULNERABLE or 8
		local can_hit = (not Entity.IsSameTeam(hero, chest)) and not NPC.HasState(chest, inv_s)
		if is_crate and can_hit then
			if t >= (cw.wait_until or 0) then
				cw.wait_until = t + 0.75
				order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, chest)
			end
			return true
		end
		-- Hold in-flight interact / channel click so we don't cancel our own approach/channel!
		if t < (cw.wait_until or 0) and cd <= 420 then
			return true
		end
		if cd > 360 then
			walk_to(cpos)
			return true
		end
		-- Chest open: cycle MOVE_TO_TARGET (native right-click) -> order_interact (43) -> ATTACK_TARGET
		-- so a single non-matching order never stalls for 3.8s (previously order_interact always returned true,
		-- making MOVE_TO_TARGET / ATTACK_TARGET unreachable dead code!).
		cw.tries = (cw.tries or 0) + 1
		local cspell = find_chest_spell()
		local can_spell = cspell ~= nil and Ability.IsCastable(cspell, NPC.GetMana(hero))
		local m = cw.tries % 3
		if can_spell and (cw.tries % 2 == 1) then
			Ability.CastTarget(cspell, chest, false, ext.enabled(), true, TAG)
			log("chest: cast interact", Ability.GetName(cspell) or "?", string.format("d=%.0f", cd))
			run.last_move = nil
			cw.wait_until = t + 0.85
		elseif m == 1 then
			run.last_move = nil
			order(ORDER.DOTA_UNIT_ORDER_MOVE_TO_TARGET, chest, nil, nil, true)
			cw.wait_until = t + 0.65
		elseif m == 2 then
			if not order_interact(chest) then
				order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, chest, nil, nil, true)
			end
			cw.wait_until = t + 0.65
		else
			run.last_move = nil
			order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, chest, nil, nil, true)
			cw.wait_until = t + 0.65
		end
		return true
	end

	-- 1) Open required elite chests AND proactive backstage chests IMMEDIATELY upon entering backstage (before shopping!)
	if wants("OpenEliteChest") then
		local chest = pick_room_npc(function(name, n)
			return is_backstage_chest(name, n, true)
		end, 4200)
		if chest and open_chest_npc(chest, true) then return true end
	end
	if run.in_airlock and (now() - (run.airlock_at or now())) < 70 then
		-- Detect a chest entity that just vanished after being opened so we sweep its burst loot right away
		if run.chest_watch then
			local ok_ce, ce = false, nil
			if Entity.Get then ok_ce, ce = pcall(Entity.Get, run.chest_watch.idx) end
			if not (ok_ce and ce and Entities.Contains(ce) and Entity.IsAlive(ce)) then
				run.opened_chests = run.opened_chests or {}
				run.opened_chests[run.chest_watch.idx] = true
				run.chest_watch = nil
				run.chest_stick = nil
				run.chest_loot_until = now() + 1.6
				run.next_pickup_scan = 0
			end
		end
		local _, r_al = plates.ally_info(hero)
		local bc_range = (#r_al >= 2) and 900 or 2600
		local t_bc = now()
		local bonus_chest = nil
		local stick_c = run.chest_stick
		if stick_c and t_bc < stick_c.until_t then
			local ok_e, e2 = pcall(Entity.Get, stick_c.idx)
			if ok_e and e2 and Entities.Contains(e2) and Entity.IsNPC(e2) and Entity.IsAlive(e2)
				and not (run.opened_chests and run.opened_chests[stick_c.idx])
				and is_backstage_chest(NPC.GetUnitName(e2), e2, false) then
				bonus_chest = e2
			else
				run.chest_stick = nil
			end
		end
		if not bonus_chest then
			bonus_chest = pick_room_npc(function(name, n)
				return is_backstage_chest(name, n, false)
			end, bc_range)
			if bonus_chest then run.chest_stick = {idx = Entity.GetIndex(bonus_chest), until_t = t_bc + 2.0} end
		end
		if bonus_chest and open_chest_npc(bonus_chest, false) then return true end
		-- Immediately grab loot dropped by the chest (or coins/lives right along our path) BEFORE shopping!
		local loot_r = (t_bc < (run.chest_loot_until or 0)) and 1600 or 750
		local early_drop, early_info = nearest_pickup(hero, loot_r, {fast = t_bc < (run.chest_loot_until or 0), check_path = true, include_physical = true})
		if early_drop and early_info and plates.approach_pickup(hero, early_drop, early_info, 3.6) then
			return true
		end
	end

	if wants("ClaimDoorPrize") then
		local npc = pick_room_npc(function(name)
			return name:find("door_prize", 1, true) ~= nil
		end, 4600)
		if npc and plates.watch_approach(hero, npc, "door_prize") then
			set_task("talk", "door prize"); talk_to(npc); return true
		end
	end
	local function is_event_npc(name)
		if not name or name == "" or name == SHOPKEEPER or name:find("door_prize", 1, true) then return false end
		if name:find(NPC_PREFIX, 1, true) == 1 then return true end
		if name:find("^npc_dota_dark_carnival_") then
			if name:find("shrine", 1, true) or name:find("chest", 1, true) or name:find("crate", 1, true)
				or name:find("vase", 1, true) or name:find("thinker", 1, true) or name:find("airlock", 1, true)
				or name:find("button", 1, true) or name:find("frog", 1, true) or name:find("broodmother", 1, true)
				or name:find("vip", 1, true) or name:find("prison", 1, true) or name:find("outpost", 1, true)
				or name:find("ringmaster_box", 1, true) or name:find("lamp", 1, true) or name:find("rope", 1, true)
				or name:find("tombstone", 1, true) then
				return false
			end
			for _, kw in ipairs({"event_npc", "scrappy", "crumpy", "souvenir", "scroll_dealer", "life_broker",
				"augment_smith", "augment_tuner", "egg_keeper", "egg", "ditto", "doozy", "tubby", "tonko",
				"zappy", "bashy", "splashy", "rubick", "ogre_magi"}) do
				if name:find(kw, 1, true) then return true end
			end
		end
		return false
	end
	local function approach_event_npc(npc)
		if not plates.watch_approach(hero, npc, NPC.GetUnitName(npc)) then return false end
		local idx = Entity.GetIndex(npc)
		local t = now()
		local w = run.talk_watch
		if not w or w.idx ~= idx then
			run.talk_watch = {idx = idx, since = t}
		elseif t - w.since > 11 then
			log("talk timeout", NPC.GetUnitName(npc), idx)
			run.talked[idx] = "timeout"
			run.talk_watch = nil
			return false
		end
		set_task("talk", NPC.GetUnitName(npc):gsub("^" .. NPC_PREFIX, ""):gsub("^npc_dota_dark_carnival_", ""))
		talk_to(npc)
		return true
	end
	if wants("TalkToEventNPC") then
		local npc = pick_room_npc(function(name, n)
			return is_event_npc(name) and not run.talked[Entity.GetIndex(n)]
		end, 4800)
		if not npc and now() - (run.last_dialog_end or -99) > 3.2 then
			-- Objective still incomplete after visiting all known NPCs: retry dismissed/walked/timed-out ones (up to 3x)
			run.talk_retries = run.talk_retries or {}
			local best, best_pri, best_d
			local hpos = Entity.GetAbsOrigin(hero)
			for _, n in ipairs(fight.world()) do
				if n ~= hero and Entity.IsAlive(n) and not Entity.IsDormant(n) and not plates.is_old_npc(n) then
					local name = NPC.GetUnitName(n)
					local idx = Entity.GetIndex(n)
					local tries = run.talk_retries[idx] or 0
					if is_event_npc(name) and tries < 3 then
						local o = Entity.GetAbsOrigin(n)
						local d = (o - hpos):Length2D()
						local banned = plates.is_bad_npc(n)
						local can_unban = banned and d <= 1400 and plates.point_visible(o) ~= false
						if (not banned or can_unban) and d <= 4400 and plates.near_path_ok(hpos, o, 220) then
							local st = run.talked[idx]
							local pri = (st == "walked" and 1) or (st == "dismiss" and 2) or (st == "timeout" and 3) or (banned and 5 or 4)
							if not best or pri < best_pri or (pri == best_pri and d < best_d) then
								best, best_pri, best_d = n, pri, d
							end
						end
					end
				end
			end
			if best then
				local bidx = Entity.GetIndex(best)
				run.talk_retries[bidx] = (run.talk_retries[bidx] or 0) + 1
				run.talked[bidx] = nil
				if run.bad_airlock_npcs then run.bad_airlock_npcs[bidx] = nil end
				log("talk retry", NPC.GetUnitName(best), run.talk_retries[bidx])
				npc = best
			end
		end
		if npc and approach_event_npc(npc) then return true end
	end
	if wants("GoShopping") and now() - (run.shop_closed or -99) > 4 then
		run.shop_finishes = run.shop_finishes or {}
		local npc = pick_room_npc(function(name, n)
			local idx = Entity.GetIndex(n)
			return name == SHOPKEEPER and (run.shop_finishes[idx] or 0) == 0 and run.talked[idx] ~= "timeout"
		end, 4800)
		if not npc and run.in_airlock then
			-- Recovery if the current room's shopkeeper was falsely retired (e.g. visible across a minigame fence)
			-- or sits behind a wide counter (>220u ring): accept a lit, close, reachable shopkeeper in this backstage.
			local best_s, best_sd = nil, math.huge
			for _, n in ipairs(fight.world()) do
				if n ~= hero and Entity.IsAlive(n) and not Entity.IsDormant(n) then
					local nm = NPC.GetUnitName(n) or ""
					local idx = Entity.GetIndex(n)
					if nm == SHOPKEEPER and (run.shop_finishes[idx] or 0) == 0 and run.talked[idx] ~= "timeout" then
						local o = Entity.GetAbsOrigin(n)
						local d = (o - hpos_room):Length2D()
						local banned = plates.is_bad_npc(n)
						local vis_ok = plates.point_visible(o) ~= false
						if d <= 3600 and vis_ok and (not banned or d <= 1400)
							and plates.near_path_ok(hpos_room, o, 340) then
							if d < best_sd then best_s, best_sd = n, d end
						end
					end
				end
			end
			if best_s then
				local sidx = Entity.GetIndex(best_s)
				if run.old_npcs then run.old_npcs[sidx] = nil end
				if run.old_npc_pts then
					local so = Entity.GetAbsOrigin(best_s)
					for pi = #run.old_npc_pts, 1, -1 do
						local p = run.old_npc_pts[pi]
						if (so.x - p.x) ^ 2 + (so.y - p.y) ^ 2 <= 240 * 240 then
							table.remove(run.old_npc_pts, pi)
						end
					end
				end
				if run.bad_airlock_npcs then run.bad_airlock_npcs[sidx] = nil end
				log("shop: recovered active backstage shopkeeper", sidx, string.format("d=%.0f", best_sd))
				npc = best_s
			end
		end
		if npc and plates.watch_approach(hero, npc, "shopkeeper") then
			local idx = Entity.GetIndex(npc)
			local t = now()
			local w = run.talk_watch
			if not w or w.idx ~= idx then
				run.talk_watch = {idx = idx, since = t}
			elseif t - w.since > 14 then
				log("shop talk timeout", idx)
				run.talked[idx] = "timeout"
				run.talk_watch = nil
				npc = nil
			end
			if npc then run.shop_click_at = now(); set_task("shop"); talk_to(npc); return true end
		elseif run.in_airlock and (now() - (run.airlock_at or now())) < 18 then
			-- Shopkeeper is still dormant (>2400u down the backstage corridor right after entering the arch):
			-- explore deeper into the backstage first instead of prematurely locking onto StandOnPressurePlate!
			if plates.explore_corridor(hero) then return true end
		end
	end
	-- Multi-NPC / silent-HUD airlocks: visit any unvisited event NPC, shopkeeper,
	-- and sweep any remaining dropped coins / bonus lives / own affixes before parking on the pressure plate!
	if run.in_airlock and (now() - (run.airlock_at or now())) < 70 then
		local extra = pick_room_npc(function(name, n)
			local idx = Entity.GetIndex(n)
			return is_event_npc(name) and not run.talked[idx] and (run.visits[idx] or 0) == 0
		end, 4200)
		if extra and approach_event_npc(extra) then return true end
		if run.objectives.GoShopping == nil and now() - (run.shop_closed or -99) > 4 then
			run.shop_finishes = run.shop_finishes or {}
			local shop_npc = pick_room_npc(function(name, n)
				local idx = Entity.GetIndex(n)
				return name == SHOPKEEPER and not run.talked[idx] and (run.visits[idx] or 0) == 0 and (run.shop_finishes[idx] or 0) == 0
			end, 4200)
			if shop_npc and approach_event_npc(shop_npc) then
				run.shop_click_at = now()
				set_task("shop")
				return true
			end
		end
		-- Sweep any remaining coins, bonus lives, tomes, and own affixes dropped in backstage
		local bdrop, binfo = nearest_pickup(hero, 2400, {fast = now() < (run.chest_loot_until or 0), check_path = true, include_physical = true})
		if bdrop and binfo and plates.approach_pickup(hero, bdrop, binfo, 4.2) then
			return true
		end
	end
	run.chest_watch = nil
	run.talk_watch = nil
	run.approach_watch = nil
	-- Buttons pressed and a new round started: enemies are already on the arena, so stop camping
	-- on the ready pads. This check must run here because airlock_step/explore_corridor handle the
	-- pre-round room and otherwise keep waiting on the plate.
	local arena_combat = ui.fight:Get() and #fight.enemies(hero, Entity.GetAbsOrigin(hero), 2400) > 0
	if (wants("StandOnPressurePlate") or run.in_airlock) and not arena_combat then
		if stand_on_plate(hero) then return true end
	end
	if run.in_airlock and plates.explore_corridor(hero) then return true end
	return false
end

-- How many teammates already crossed the open exit (only strictly past the gate).
local function allies_past_exit(hero, exit)
	if not exit then return 0 end
	local base = run.safe or run.stage_start_pos
	local team = Entity.GetTeamNum(hero)
	local count = 0
	-- Abandoned allies are now driven by our own unit controller; they must not
	-- count as "the team crossed the door" and force the main hero to leave.
	local lp = Players.GetLocal()
	local pid
	if lp and Player and Player.GetPlayerID then
		local ok, v = pcall(Player.GetPlayerID, lp)
		if ok and type(v) == "number" and v >= 0 then pid = v end
	end
	for _, h in ipairs(Heroes.GetAll()) do
		if h ~= hero and Entity.IsAlive(h) and Entity.GetTeamNum(h) == team and not NPC.IsIllusion(h)
			and not (pid and NPC.IsControllableByPlayer(h, pid)) then
			local p = Entity.GetAbsOrigin(h)
			local crossed = false
			if base then
				local vx, vy = exit.x - base.x, exit.y - base.y
				local vl = math.sqrt(vx * vx + vy * vy)
				if vl > 1 then
					local ax, ay = p.x - base.x, p.y - base.y
					local proj = (ax * vx + ay * vy) / vl
					local lat = math.abs(ax * vy - ay * vx) / vl
					if proj > vl + 90 and lat < 600 then crossed = true end
				end
			else
				crossed = (p - exit):Length2D() <= 180
			end
			if crossed then count = count + 1 end
		end
	end
	return count
end

-- Legion Commander: stay near an allied LC and inside Gladiators Unite when it is active.
local legion_ult_mem = {}

local function allied_legion(hero, radius)
	if NPC.GetUnitName(hero) == "npc_dota_hero_legion_commander" then return nil end
	local team = Entity.GetTeamNum(hero)
	local best, best_d
	for _, h in ipairs(Heroes.GetAll()) do
		if h ~= hero and Entity.IsAlive(h) and Entity.GetTeamNum(h) == team and not NPC.IsIllusion(h)
			and NPC.GetUnitName(h) == "npc_dota_hero_legion_commander" then
			local d = (Entity.GetAbsOrigin(h) - Entity.GetAbsOrigin(hero)):Length2D()
			if d <= radius and (not best_d or d < best_d) then best, best_d = h, d end
		end
	end
	return best
end

---@return boolean active
---@return number radius
-- The Gladiators Unite arena is a point-target AoE (radius 625, 12s) at the cast location.
-- Allied units inside get a "gladiators unite" buff, so that buff is our client-side way to
-- find active arenas: stand near a buffed ally, not behind the LC.
local GLADIATOR_MODS = {
	"modifier_legion_commander_gladiators_unite",
	"modifier_dark_carnival_gladiators_unite",
}

local function gladiator_buffed(unit)
	if not unit then return false end
	for _, m in ipairs(GLADIATOR_MODS) do
		local ok, v = pcall(NPC.HasModifier, unit, m)
		if ok and v == true then return true end
	end
	for _, m in ipairs(NPC.GetModifiers(unit) or {}) do
		local mn = (Modifier.GetName(m) or ""):lower()
		-- Only the arena buff itself; permanent damage/armor stacks also contain "gladiators_unite"
		-- in their names and must NOT be treated as an active arena.
		if mn:find("gladiators_unite", 1, true)
			and not mn:find("permanent", 1, true) and not mn:find("bonus", 1, true)
			and not mn:find("cooldown", 1, true) and not mn:find("passive", 1, true) then
			return true
		end
	end
	return false
end

local legion_arena_cache = {at = 0, pt = nil, inside = false}
local legion_arena_last = {pt = nil, until_t = 0}

---@return Vector|nil nearest active arena center, boolean hero_inside
local function legion_arena_pt(hero, lc)
	local t = now()
	if t < legion_arena_cache.at then return legion_arena_cache.pt, legion_arena_cache.inside end
	local hpos = Entity.GetAbsOrigin(hero)
	local inside = gladiator_buffed(hero)
	local team = Entity.GetTeamNum(hero)
	local best, best_d
	local function consider(unit)
		if unit ~= hero and Entity.IsAlive(unit) and gladiator_buffed(unit) then
			local p = Entity.GetAbsOrigin(unit)
			local d = (p - hpos):Length2D()
			if not best_d or d < best_d then best, best_d = p, d end
		end
	end
	for _, h in ipairs(Heroes.GetAll()) do consider(h) end
	if not best then
		local ok, allies = pcall(NPCs.InRadius, hpos, 2600, team, Enum.TeamType.TEAM_FRIEND, true, false)
		if ok and type(allies) == "table" then
			for _, a in ipairs(allies) do consider(a) end
		end
	end
	if not best and lc and Entity.IsAlive(lc) and gladiator_buffed(lc) then
		best = Entity.GetAbsOrigin(lc)
	end
	if not best and inside then best = hpos end
	if best then
		legion_arena_last.pt, legion_arena_last.until_t = best, t + 12.0
	end
	legion_arena_cache.at, legion_arena_cache.pt, legion_arena_cache.inside = t + 0.25, best, inside
	return best, inside
end

local function legion_ult_state(lc, t)
	if not lc then return false, 700 end
	local idx = Entity.GetIndex(lc)
	local mem = legion_ult_mem[idx]
	if not mem or (mem.t or 0) > t + 5 then
		mem = {t = t}
		legion_ult_mem[idx] = mem
	end
	local ult, fallback
	for i = 0, 23 do
		local ab = NPC.GetAbilityByIndex(lc, i)
		if ab and not Ability.IsHidden(ab) then
			local nm = (Ability.GetName(ab) or ""):lower()
			if nm:find("gladiators_unite", 1, true) or nm:find("gladiator", 1, true) then
				ult = ab
				break
			elseif not fallback and Ability.IsUltimate(ab) then
				fallback = ab
			end
		end
	end
	ult = ult or fallback
	local radius, duration = 700, 8
	if ult then
		local level = math.max(1, Ability.GetLevel(ult))
		local function special(keys)
			for _, key in ipairs(keys) do
				local ok, v = pcall(Ability.GetLevelSpecialValueFor, ult, key, level)
				if ok and type(v) == "number" and v > 0 then return v end
			end
			return nil
		end
		radius = special({"radius", "aoe_radius", "area_of_effect", "effect_radius", "unite_radius", "gladiators_unite_radius"}) or 700
		duration = special({"duration", "unite_duration", "gladiators_unite_duration", "buff_duration"}) or 8
		local cd = Ability.GetCooldown(ult) or 0
		if cd > (mem.last_cd or 0) + 0.15 then
			mem.active_until = t + duration
		end
		mem.last_cd = cd
		if Ability.IsInAbilityPhase(ult) then
			mem.active_until = math.max(mem.active_until or 0, t + duration)
		end
		local ok_t, toggled = pcall(Ability.GetToggleState, ult)
		if ok_t and toggled == true then
			mem.active_until = math.max(mem.active_until or 0, t + duration)
		end
		if ui.debug:Get() and not mem.logged then
			mem.logged = true
			Log.Write(string.format("[SelfPlay] LC ult detected: %s, radius %.0f, duration %.1fs",
				tostring(Ability.GetName(ult) or "?"), radius, duration))
		end
	end
	local active = (mem.active_until or 0) > t
	local function has_mod(unit)
		for _, m in ipairs(NPC.GetModifiers(unit) or {}) do
			local mn = (Modifier.GetName(m) or ""):lower()
			-- Arena buff only: permanent damage/armor stacks contain the same words.
			if mn:find("gladiators_unite", 1, true)
				and not mn:find("permanent", 1, true) and not mn:find("bonus", 1, true)
				and not mn:find("cooldown", 1, true) and not mn:find("passive", 1, true)
				and not mn:find("talent", 1, true) then
				return true
			end
		end
		return false
	end
	if not active and has_mod(lc) then
		active, mem.active_until = true, t + duration
	end
	if not active then
		local pos = Entity.GetAbsOrigin(lc)
		local team = Entity.GetTeamNum(lc)
		local ok, allies = pcall(Heroes.InRadius, Vector(pos.x, pos.y, pos.z), math.max(radius, 1200), team, Enum.TeamType.TEAM_FRIEND, true, true)
		if ok and type(allies) == "table" then
			for _, a in ipairs(allies) do
				if a ~= lc and Entity.IsAlive(a) and not NPC.IsIllusion(a) and has_mod(a) then
					active, mem.active_until = true, t + duration
					break
				end
			end
		end
	end
	mem.t = t
	local ready = false
	if ult and Ability.GetLevel(ult) > 0 then
		ready = (Ability.GetCooldown(ult) or 0) <= 0.05 and not active
	end
	return active, radius, ready
end

local function stage_step(hero)
	local pos = Entity.GetAbsOrigin(hero)
	if not run.safe then run.safe = pos end
	-- Remember a boss room ONLY when the current stage actually has a DefeatBoss
	-- objective. A boss seen in a normal room must not disable the door hold.
	if wants("DefeatBoss") or run.had_boss_obj then
		run.boss_room = true
	end
	-- R'shan's grab one-shots anything within ~400, and he is often dormant while approaching.
	-- Open exit: go THROUGH the door (never kite at the threshold). Arena: sprint straight away
	-- from him until he is out of reach.
	local gate_open_now = backstage_open()
	local rs_npc, rs_pos, rs_dist = plates.find_roshan_any(hero)
	if gate_open_now and rs_npc and rs_dist <= 1100 then
		local door = run.arrow or exit_spot(hero, true) or hint_spot(hero)
		if door then
			-- Direction from the arena side through the arch: stage start -> door.
			local base = run.safe or run.stage_start_pos or pos
			local bx, by = door.x - base.x, door.y - base.y
			local blen = math.sqrt(bx * bx + by * by)
			if blen < 1 then bx, by, blen = 1, 0, 1 end
			local dirx, diry = bx / blen, by / blen
			local through
			for _, d in ipairs({650, 450, 300}) do
				local p = Vector(door.x + dirx * d, door.y + diry * d, door.z)
				if GridNav.IsTraversable(p) then through = p break end
			end
			local proj = (pos.x - door.x) * dirx + (pos.y - door.y) * diry
			local d_door = (door - pos):Length2D()
			if d_door <= 180 then run.in_vestibule = true end
			if through and proj < 380 and (through - pos):Length2D() > 60 then
				sustain(hero)
				set_task("backstage", "R'shan")
				run.last_move = nil
				move_to(plates.roshan_escape_pt(pos, through, rs_pos) or through, false)
				return true
			end
		end
	end
	if rs_npc and rs_dist <= 900 and not gate_open_now and not run.backstage_since
		and not run.in_vestibule then
		local z = pos.z
		local dx, dy = pos.x - rs_pos.x, pos.y - rs_pos.y
		local base = math.atan(dy, dx)
		local best, best_d
		for _, radius in ipairs({600, 350}) do
			for _, off in ipairs({0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.0, -2.0}) do
				local a = base + off
				local x, y = pos.x + math.cos(a) * radius, pos.y + math.sin(a) * radius
				if GridNav.IsTraversable(Vector(x, y, z)) then
					local d = math.sqrt((x - rs_pos.x) ^ 2 + (y - rs_pos.y) ^ 2)
					if not best_d or d > best_d then best, best_d = Vector(x, y, z), d end
				end
			end
			if best then break end
		end
		if best and (best - pos):Length2D() > 60 then
			sustain(hero)
			set_task("evade", "R'shan")
			-- re-issue every tick: a stale move marker would make the flee "stutter"
			run.last_move = nil
			move_to(best, false)
			return true
		end
	end
	-- Never interrupt an active outpost/objective channel (unless spotlight forces moving, the door is open,
	-- a washout crowd is closing in, or we're critically hurt — then the channel is over, run!)
	local ch_foes = ui.fight:Get() and fight.enemies(hero, pos, 520) or {}
	if __hero_channel_like(hero)
		and not spot.active and not backstage_open() and hp_frac(hero) >= 0.24 and #ch_foes < 6 then
		set_task("optional", "channel")
		return true
	end
	run.survive_boss = ui.fight:Get() and wants("DefeatBoss") and boss_out_of_reach(hero)
	if ui.sideshows:Get() then
		local skind = side.detect_kind(hero)
		if skind then
			local ok_ss, res_ss = pcall(sideshow_step, hero, skind)
			if not ok_ss then
				log("sideshow error", skind, tostring(res_ss))
			elseif res_ss then
				return true
			end
		end
	end
	-- Explicit pressure-plate objective outside airlock (e.g. stage 3-3 / penultimate holdout 4-button start):
	-- Hold the button ONLY while StandOnPressurePlate is still incomplete (false) OR before the holdout wave
	-- actually begins (modifier_dark_carnival_holdout_waiting / no Survive clock ticking & no arena enemies).
	-- Once StandOnPressurePlate turns complete (+) AND the Survive wave/timer is running (or enemies spawn in arena),
	-- NEVER walk back to sit AFK on the empty start button!
	local bonus_done_early = run.brawl_done or side.brawl_done or side.mbox_done or side.cannon_done or side.globe_done or side.uni_done or side.rope_done
	local holdout_wait = NPC.HasModifier(hero, "modifier_dark_carnival_holdout_waiting")
	local holdout_wave_live = (run.objectives.StandOnPressurePlate == true)
		and (wants("Survive") or (phase_left() ~= nil) or (#fight.enemies(hero, pos, 2800) > 0))
	local on_stage_plate = (not holdout_wave_live)
		and (wants("StandOnPressurePlate") or (holdout_wait and NPC.HasModifier(hero, PLATE))
			or (run.objectives.StandOnPressurePlate == true and NPC.HasModifier(hero, PLATE) and not wants("Survive") and phase_left() == nil))
	if ui.objectives:Get() and on_stage_plate and not backstage_open() and not bonus_done_early then
		local near_e = ui.fight:Get() and fight.enemies(hero, pos, 600) or {}
		-- A new round starts with the plate row still shown as incomplete in the HUD. As soon as
		-- combat objective appears or enemies are on the arena, the pads are done: leave them and
		-- go hunt instead of standing on the buttons forever.
		local pads_done = wants("Survive") or wants("DefeatBoss")
			or (ui.fight:Get() and #fight.enemies(hero, pos, 2200) > 0)
		if not pads_done and #near_e == 0 then
			if sready.holdout_plate_step(hero) then return true end
			if wants("StandOnPressurePlate") then
				if stand_on_plate(hero) then return true end
				local _, rp_st, tc_st = plates.ally_info(hero)
				local anc_st = (rp_st[1] and rp_st[1].pos) or tc_st
				if sready.step(hero, "plate", anc_st, {rect_ok = true, quad_ok = true}) then return true end
				-- Buttons still deeper ahead in fog: walk out into the room so they enter vision and lock on!
				local fwd = hint_spot(hero) or run.arrow or exit_spot(hero, true) or spot.arena_center(hero, pos)
				if fwd and (fwd - pos):Length2D() > 260 then
					set_task("plate_go")
					walk_to(fwd, false)
					return true
				end
			elseif NPC.HasModifier(hero, PLATE) then
				if NPC.IsRunning(hero) then order(ORDER.DOTA_UNIT_ORDER_STOP) end
				set_task("plate", "holdout")
				return true
			end
		end
	end
	-- R'shan is coming / gate is ACTUALLY open (or boss is dead!): prioritize entering the exit immediately.
	-- Never fake `open = true` while a timed Survive/DefeatBoss clock is still running (GetBackstage can sit false early!).
	if wants("DefeatBoss") and not run.backstage_event and not run.arrow and (run.backstage_open or run.boss_killed) then
		run.backstage_open, run.boss_killed, run.backstage_since = false, false, nil
	end
	local open = backstage_open()
	-- Extra boss-stage safeguard: ONLY after DefeatBoss is no longer pending (DefeatBoss ~= false),
	-- at least 15s into the stage, with no live boss nearby, AND an ally on a ready plate >1200u away
	-- from the starting airlock (so lingering ready-plate modifiers right at stage transition NEVER false-trigger!).
	run.stage_start_at = run.stage_start_at or now()
	if not open and run.had_boss_obj and run.objectives.DefeatBoss ~= false
		and (now() - run.stage_start_at) >= 15 then
		local _, rpeers = plates.ally_info(hero)
		local far_ready = false
		for _, rp in ipairs(rpeers) do
			if not run.stage_start_pos or (rp.pos - run.stage_start_pos):Length2D() > 1200 then
				far_ready = true
				break
			end
		end
		if far_ready then
			local boss_alive = false
			for _, u in ipairs(fight.enemies(hero, pos, 4500)) do
				local un = NPC.GetUnitName(u.npc) or ""
				if un:find("_automaton$") or (spot.is_boss_unit and spot.is_boss_unit(un)) then
					boss_alive = true
					break
				end
			end
			if not boss_alive then
				if not run.boss_killed then run.boss_killed_at = now() end
				run.boss_killed = true
				run.backstage_open = true
				open = true
				log("gate OPEN (ally on ready plate after boss)")
			end
		end
	end
	local _, roshan_pos, roshan_dist = plates.find_roshan(hero)
	local roshan_live = roshan_pos ~= nil
	-- Latch "the exit was open this stage": the HUD class flickers, and without the latch the
	-- leave decision kept falling back to "hold" (the bot could not decide at the doorway).
	if open and not run.gate_open_at then run.gate_open_at = now() end
	local gate_open = open or run.gate_open_at ~= nil
	local want_exit = ui.objectives:Get() and (gate_open or roshan_live)
		and (roshan_live or wants("GetBackstage") or run.backstage_open or run.boss_killed
			or run.objectives.Survive == true or run.objectives.DefeatBoss == true or run.arrow ~= nil)
	-- Sticky gate context: the "open" HUD class and objective flags can flicker for a frame.
	-- Without this, one flicker drops us out of the hold branch into the generic exit walker,
	-- which walks toward the door and then the next frame holds again (the visible ping-pong).
	local gate_sticky = run.gate_hold_until and now() < run.gate_hold_until
	local exit_goal = want_exit and (run.arrow or exit_spot(hero, true) or hint_spot(hero)) or nil
	if not exit_goal and gate_sticky and run.gate_exit_goal then
		exit_goal = run.gate_exit_goal
		want_exit = true
	end
	if want_exit and exit_goal then
		local t_now = now()
		-- FINALE urgency phases for the OPEN door (Survive curtain), by seconds left on the clock:
		-- 1 = clock is generous: calm approach; backing off a camped doorway is allowed.
		-- 2 = clock running out: push hard, the door matters more than another soaked pack.
		-- 3 = last seconds: commit at the doorway — the dodger does not get a say, we go IN.
		local fleft = phase_left()
		local finale_phase = fleft and (fleft > 20 and 1 or (fleft > 3 and 2 or 3)) or 2
		-- Hold the door and keep fighting. Do NOT commit by the clock: the phase
		-- timer can already read 0 when the gate opens, which used to send the bot
		-- through immediately. Entering is decided by the hold logic below
		-- (room clear / allies crossed / HP / R'shan).
		-- Sticky gate context: a single HUD flicker must not drop the hold/exit branch.
		run.gate_hold_until, run.gate_exit_goal = t_now + 2.5, exit_goal
		-- Occupied the hold spot with enemies around: no loot runs at all. The door is where
		-- every monster piles up, so stepping out for a coin is what gets the hero killed.
		local hold_pt0 = hold_spot(exit_goal)
		local near_foes = #fight.enemies(hero, pos, 1800)
		local close_foes = #fight.enemies(hero, pos, 700)
		local hold_guard = (not run.gate_leave) and hp_frac(hero) > 0.30 and not roshan_live
			and (near_foes >= 3 or close_foes > 0)
		-- Post-kill boss coin sweep (controlled by UI toggle "Loot Boss Coins"):
		-- grab dropped boss coins / bonus lives / affixes within 2200u right after boss death (up to 9.5s cap)
		-- before rushing into the backstage exit! NEVER stop for coins if R'shan is alive!
		local boss_just_died = (not roshan_live) and (run.boss_killed or run.objectives.DefeatBoss == true)
			and (ui.boss_coins and ui.boss_coins:Get())
		if boss_just_died and not run.boss_killed_at then run.boss_killed_at = t_now end
		if boss_just_died and finale_phase ~= 3 and not hold_guard
			and not captain_or_boss_alive(hero, 2400)
			and (t_now - (run.boss_killed_at or t_now)) < 9.5 and hp_frac(hero) > 0.25 then
			-- The boss just died: refresh the pickup cache ONCE (forcing it every tick
			-- here made the entity scan run per frame and tanked FPS after the finale).
			if run.boss_coin_scan_at ~= run.boss_killed_at then
				run.boss_coin_scan_at = run.boss_killed_at
				run.next_pickup_scan = 0
			end
			local b_coin, b_info = nearest_pickup(hero, 2200, {fast = true, coins_only = true, safe_only = true, include_physical = true})
			-- A coin sitting safely inside the Puppet King's ring is fair game; nothing else is worth it while spotlighting
			local in_spot_ok = (not spot.active) or (b_info and spot.point_inside(b_info.pos.x, b_info.pos.y, 44))
			if b_coin and b_info and in_spot_ok then
				local near_threat = fight.enemies(hero, pos, 420)
				if #near_threat == 0 or hp_frac(hero) > 0.50 then
					if plates.approach_pickup(hero, b_coin, b_info, 3.2) then
						return true
					end
				end
			elseif (t_now - (run.boss_killed_at or t_now)) < 0.85 and run.last_boss_pos
				and (run.last_boss_pos - pos):Length2D() < 850 and #fight.enemies(hero, pos, 500) == 0 then
				-- Short moment for boss death coin fountain to finish landing
				run.next_pickup_scan = 0
				set_task("pickup")
				return true
			end
		end
		-- Gate hold: stand at the open door and defend. While holding we never step
		-- into / through the exit. Low HP or R'shan at the gate must trigger a real,
		-- latched retreat through the exit (survival first), not a hover in place.
		local hp_gate = hp_frac(hero)
		local guard_units = fight.enemies(hero, pos, 1800)
		local roshan_danger = roshan_live and roshan_dist <= 1100
		local rs_by_name = false
		if not roshan_danger then
			-- R'shan is npc_dota_cosmic_roshan. find_roshan skips dormant units, so scan by exact
			-- name as well: during the approach he can be dormant/invulnerable yet already lethal.
			for _, n in ipairs(NPCs.GetAll()) do
				if (NPC.GetUnitName(n) or "") == "npc_dota_cosmic_roshan" and Entity.IsAlive(n) then
					local np = Entity.GetAbsOrigin(n)
					if np and (np - pos):Length2D() <= 1100 then
						roshan_danger = true
						rs_by_name = true
						break
					end
				end
			end
		end
		if ui.debug:Get() and rs_by_name and (not run.rs_name_log_at or t_now - run.rs_name_log_at >= 2) then
			run.rs_name_log_at = t_now
			Log.Write("[Rshan] detected by exact name; find_roshan missed it (dormant?)")
		end
		if ui.debug:Get() and roshan_live and (not run.rs_log_at or t_now - run.rs_log_at >= 1) then
			run.rs_log_at = t_now
			Log.Write(string.format("[Rshan] hold open=%s want=%s live=%s dist=%s leave=%s hp=%.2f",
				tostring(open), tostring(want_exit), tostring(roshan_live),
				roshan_dist == math.huge and "inf" or string.format("%.0f", roshan_dist or -1),
				tostring(run.gate_leave ~= nil), hp_gate))
		end
		if not run.gate_leave then
			-- Survival first: hurt or R'shan at the gate -> commit to leaving immediately.
			-- No debounce here: HP hovering around 30% used to reset the timer every frame
			-- and the bot could never decide at the doorway.
			if hp_gate <= 0.30 then
				run.gate_leave = t_now
				log("gate hold: low HP, leaving")
			elseif roshan_danger then
				run.gate_leave = t_now
				log("gate hold: R'shan close, leaving")
			elseif run.boss_room then
				-- Boss room: leave immediately after the kill, but give the freshly dropped
				-- boss coins one short extra beat to become targetable instead of rushing out.
				local coin_grace = boss_just_died and (t_now - (run.boss_killed_at or t_now)) < 2.0
					and not captain_or_boss_alive(hero, 2400)
				if not coin_grace then
					run.gate_leave = t_now
					log((run.boss_killed or run.objectives.DefeatBoss == true)
						and "gate hold: boss defeated, leaving" or "gate hold: boss alive, going out")
				end
			end
		end
		-- Hold as long as possible: only HP or R'shan makes us leave the door.
		-- (No "2 allies crossed" and no "room clear" auto-leave.)
		if not run.gate_leave and not run.in_vestibule then
			run.gate_hold_since = run.gate_hold_since or t_now
			local hold_pt = hold_spot(exit_goal)
			local at_hold = (hold_pt - pos):Length2D() <= 200
			if at_hold and #guard_units > 0 then
				-- Position occupied and enemies around: do not move at all. Attack only what is
				-- already within reach; monsters will come to the door on their own.
				if ui.fight:Get() then
					local reach = (NPC.GetAttackRange(hero) or 600) + 220
					local in_range = fight.enemies(hero, pos, reach)
					local target
					for _, e in ipairs(in_range) do
						if run.focus and e.npc == run.focus then target = e break end
					end
					if not target then
						local bd
						for _, e in ipairs(in_range) do
							local d = fight.dist(pos.x, pos.y, e.x, e.y)
							if not bd or d < bd then target, bd = e, d end
						end
					end
					if target then
						if run.gate_attack_target ~= target.npc or not NPC.IsAttacking(hero) then
							order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, target.npc)
							run.gate_attack_target = target.npc
						end
					else
						run.gate_attack_target = nil
					end
					-- Standing at the open gate must still fire spells/items; only movement is banned.
					fight_step(hero, guard_units, true, true, {kiting = true, max_cp = 0.30})
				end
				sustain(hero)
				set_task("backstage", "guard")
				return true
			end
			if ui.fight:Get() and #guard_units > 0 then
				local reachable = spot.filter_reachable(pos, guard_units, t_now)
				local list = (#reachable > 0) and reachable or guard_units
				combat_step(hero, list, waypoint(pos, hold_pt), 1.9, hold_pt, hold_pt)
			else
				sustain(hero)
				if (hold_pt - pos):Length2D() > 140 then
					walk_to(hold_pt)
				else
					local poke = ui.fight:Get() and fight.enemies(hero, hold_pt, 900) or {}
					if #poke > 0 then fight_step(hero, poke, true, true, {kiting = true, max_cp = 0.20}) end
				end
			end
			set_task("backstage", "guard")
			return true
		end
		run.gate_hold_since = nil
		if not run.backstage_since then
			-- Gate JUST opened: purge stale closed-curtain nav cache & drop any old kite heading immediately!
			run.backstage_since = t_now
			run.barrier_cache, run.barrier_locked, run.barrier_tgt, run.in_vestibule, run.wall_cells, run.channel_wait, run.curtain_hold_t = nil, nil, nil, nil, nil, nil, nil
			run.door_hyst = nil
			run.spot, run.path, run.mv, run.last_move, run.stuck_dirs = nil, nil, nil, nil, nil
			run.walk_detour, run.walk_direct = nil, nil
			run.exit_push, run.exit_push_ban, run.skirt = nil, nil, nil
			run.rush_commit_until, run.rush_blk_at = nil, nil
			run.exit_min_dist, run.finale_commit_until = nil, nil
			if plates.clear_nav_cache then plates.clear_nav_cache() end
			shared.kiting_until = 0
			log("gate OPEN -> rushing exit", string.format("%.0f,%.0f (d=%.0f)", exit_goal.x, exit_goal.y, (exit_goal - pos):Length2D()))
		end
		local rush_s = t_now - run.backstage_since
		local dist_exit = (exit_goal - pos):Length2D()
		local eff_exit = path_length(pos, exit_goal)
		-- Anti-ping-pong across the arch: track how close we got; creeping further out again means
		-- we crossed. The door is behind us now — hand over to the room/barrier logic, stop pulling in.
		run.exit_min_dist = run.exit_min_dist and math.min(run.exit_min_dist, dist_exit) or dist_exit
		if not run.in_vestibule and run.exit_min_dist and run.exit_min_dist <= 450 and dist_exit > run.exit_min_dist + 150 and rush_s > 1.4 then
			run.in_vestibule = true
			log("exit: past the arch, handing over to the backstage room logic")
		end
		local hp = hp_frac(hero)
		local exit_wp = waypoint(pos, exit_goal)
		shared.goal = {x = exit_wp.x, y = exit_wp.y, until_t = t_now + 2.5}
		-- Pop Phase Boots / Bearings / Drums / Striders while rushing the open door to slip past mobs & reach exit faster
		if ui.items:Get() and dist_exit > 140 then
			local mana_now = NPC.GetMana(hero)
			for _, spd_name in ipairs({"item_phase_boots", "item_dc_boots_of_bearing", "item_boots_of_bearing", "item_ancient_janggo", "item_dc_mistwoods_striders", "item_spider_legs"}) do
				local sb = NPC.GetItem(hero, spd_name, true)
				if sb and not (Ability.IsPassive and Ability.IsPassive(sb)) and Ability.IsCastable(sb, mana_now) then
					Ability.CastNoTarget(sb, false, ext.enabled(), true, TAG)
					break
				end
			end
		end
		-- Only treat ourselves as "at the doorway" when we are ACTUALLY close along the walkable path
		-- (prevents false doorway triggers when standing <240u across a black chasm or fence from the arch!).
		-- If R'shan is within 900u, NEVER stop at the outside threshold: sprint all the way past the arch (<= 145u)!
		local roshan_close = roshan_live and roshan_dist < 900
		local door_hyst = (not roshan_close) and run.door_hyst and t_now < run.door_hyst
		local at_door = (run.in_vestibule and dist_exit <= 1250)
			or (not roshan_close and dist_exit <= (door_hyst and 330 or 240) and (door_hyst or eff_exit <= 380 or clear_line(pos, exit_goal)))
			or (roshan_close and dist_exit <= 145)
		if not at_door and roshan_live and roshan_dist < 760 then
			-- Active R'shan evasion: curve around R'shan's 400u insta-kill grab zone while sprinting toward the exit!
			local esc_pt = plates.roshan_escape_pt(pos, exit_wp, roshan_pos)
			if esc_pt then
				sustain(hero)
				set_task("backstage")
				move_to(esc_pt, false)
				return true
			end
		end
		-- Near the open gate our A* may still treat the curtain as closed and hand out sideways/backward
		-- waypoints (bot zig-zags in front of the arch). Commit to the engine route straight into the arch
		-- while we keep getting closer; drop back to A* only if the direct push makes no progress.
		local ep = run.exit_push
		if ep and (t_now >= ep.until_t or (ep.goal - exit_goal):Length2D() > 200) then
			run.exit_push, ep = nil, nil
		end
		local wp_off = false
		if not ep and dist_exit <= 900 and dist_exit > 1 and t_now >= (run.exit_push_ban or 0) then
			local wdx, wdy = exit_wp.x - pos.x, exit_wp.y - pos.y
			local wl = math.sqrt(wdx * wdx + wdy * wdy)
			local cos_w = wl > 25 and ((wdx * (exit_goal.x - pos.x) + wdy * (exit_goal.y - pos.y)) / (wl * dist_exit)) or 1
			wp_off = cos_w < 0.5 or eff_exit > dist_exit * 1.6 + 120
		end
		if not at_door and dist_exit <= 1500 and not NPC.IsStunned(hero) and not (roshan_live and roshan_dist < 760)
			and (ep or wp_off
				or (dist_exit <= 1500 and stalled(pos, exit_goal, 1.1) and (dist_exit <= 680 or hp > 0.34))
				-- Open-gate rush window (<=12s after backstage opened): commit to the direct push through
				-- the arch instead of A* sideways flip-flop (user: "на выходу покрутился как идиот")
				or (run.backstage_since and (t_now - run.backstage_since) <= 12 and dist_exit <= 1500)) then
			if not ep then
				ep = {goal = exit_goal, until_t = t_now + 3.0, best = dist_exit, chk_t = t_now}
				run.exit_push = ep
				log("exit: pushing through the open gate directly", string.format("dist=%.0f", dist_exit))
			end
			if dist_exit < ep.best - 30 then
				ep.best, ep.chk_t = dist_exit, t_now
				ep.until_t = math.max(ep.until_t, t_now + 1.5)
			end
			if t_now - ep.chk_t <= 1.3 then
				set_task("backstage")
				move_to(exit_goal, false)
				return true
			end
			-- Direct push stuck (real wall in between): let A*/skirt logic handle it for a while
			run.exit_push, run.exit_push_ban = nil, t_now + 2.5
			log("exit: direct push stalled, back to A*", string.format("dist=%.0f", dist_exit))
		end
		if at_door then
			run.door_hyst = t_now + 1.5 -- keep the doorway alive for 1.5s so orders don't flap at the boundary
			-- Mark vestibule ONLY once actually crossing the arch (<= 145u), never while still 220u outside in R'shan's reach!
			if dist_exit <= 145 or (not roshan_close and run.objectives and run.objectives.GetBackstage == true and dist_exit <= 240) then run.in_vestibule = true end
			if dist_exit > 1250 then run.in_vestibule = nil end
			if roshan_close and dist_exit > 145 and not run.in_vestibule then
				set_task("backstage")
				walk_to(exit_goal, false)
				return true
			end
			-- If we already crossed the open curtain before HUD toggles HasClass("Airlock"),
			-- step inward toward ready/grouped allies or a reachable room NPC (never stop at the decorative shrine).
			if #fight.enemies(hero, pos, 360) == 0 then
				local _, rpeers, team_c = plates.ally_info(hero)
				local inner_tgt = (rpeers[1] and rpeers[1].pos) or nil
				if not inner_tgt and team_c and (team_c - pos):Length2D() > 360
					and (team_c - exit_goal):Length2D() > 950
					and (not run.safe or (team_c - run.safe):Length2D() > (exit_goal - run.safe):Length2D() + 100)
					and plates.path_ok(pos, team_c) then
					inner_tgt = team_c
				end
				if not inner_tgt then
					local rn = nearest_npc(hero, function(name, n)
						if plates.is_old_npc(n) or plates.is_bad_npc(n) then return false end
						return name:find(NPC_PREFIX, 1, true) == 1 or name == SHOPKEEPER
							or name == "npc_dota_dark_carnival_elite_chest" or name:find("door_prize", 1, true) ~= nil
					end, 1600)
					if rn then
						local ro = Entity.GetAbsOrigin(rn)
						if (ro - pos):Length2D() > 180 and plates.point_visible(ro) ~= false and plates.path_ok(pos, ro) then
							inner_tgt = ro
						end
					end
				end
				if inner_tgt then
					set_task("backstage")
					walk_to(inner_tgt, false)
					return true
				end
			end
			local plate_done = run.objectives and (
				run.objectives.StandOnPressurePlate == true
				or (run.objectives.GetBackstage == true and run.objectives.StandOnPressurePlate == nil)
			)
			local al = find_airlock(hero)
			if not plate_done and al and (Entity.GetAbsOrigin(al) - exit_goal):Length2D() < 650 then
				if stand_on_plate(hero, exit_goal, 550) then return true end
			end
			-- Prevent plate_go <-> backstage oscillation: never chase a distant/completed plate (e.g. 884u back in arena)
			-- when already standing at the exit doorway! Only step onto active plates within 480u of exit_goal.
			if not plate_done and run.plate_spot and (run.plate_spot - exit_goal):Length2D() <= 480 and dist_exit <= 520 then
				if stand_on_plate(hero, exit_goal, 480) then return true end
			end
			-- Once we have stepped through the exit arch into the vestibule (dist_exit <= 145), remember it
			-- so advancing 400..800u left/forward up to the blue energy barrier isn't pulled back onto exit_goal!
			if dist_exit <= 145 or (not roshan_close and run.objectives and run.objectives.GetBackstage == true and dist_exit <= 240) then run.in_vestibule = true end
			if dist_exit > 1250 then run.in_vestibule = nil end
			if dist_exit > 110 and not run.in_vestibule then
				set_task("backstage")
				-- Open-gate rush: bias hard onto the engine route through the arch right away
				-- (was: fresh A*/skirt every frame — hero vibrated sideways in front of the door).
				if dist_exit <= 1500 and not NPC.IsStunned(hero) then
					if not run.exit_push then
						run.exit_push = {goal = exit_goal, until_t = now() + 3.0, best = dist_exit, chk_t = now()}
						log("exit: pushing through the open gate directly", string.format("dist=%.0f", dist_exit))
					end
					move_to(exit_goal, false)
					return true
				end
				walk_to(exit_goal, false)
				return true
			end
			if not plate_done and stand_on_plate(hero, exit_goal, 480) then return true end
			-- Inside the backstage curtain waiting for remaining teammates to enter:
			-- stand still calmly instead of running back and forth along the closed vestibule hallway.
			-- As soon as all teammates enter (`run.in_airlock` -> airlock_step) or `inner_tgt` opens above, bot resumes normally.
			run.in_vestibule = true
			run.barrier_cache, run.barrier_locked, run.barrier_tgt, run.explore_pt = nil, nil, nil, nil
			if NPC.IsRunning(hero) and t_now >= (run.curtain_hold_t or 0) then
				run.curtain_hold_t = t_now + 0.60
				run.last_move, run.path = nil, nil
				order(ORDER.DOTA_UNIT_ORDER_HOLD_POSITION)
			end
			set_task("backstage", "wait")
			return true
		end
		local units = ui.fight:Get() and fight.enemies(hero, pos, 950) or {}
		-- Check lane threat along the actual A* waypoint direction (NOT straight across a chasm!)
		local lane_threat = 0
		local wp_dist = (exit_wp - pos):Length2D()
		if wp_dist > 1 and #units > 0 then
			local dx, dy = (exit_wp.x - pos.x) / wp_dist, (exit_wp.y - pos.y) / wp_dist
			local check_len = math.min(wp_dist, 720)
			for _, u in ipairs(units) do
				local ux, uy = u.x - pos.x, u.y - pos.y
				local proj = ux * dx + uy * dy
				if proj > -40 and proj < check_len then
					local perp = math.abs(ux * (-dy) + uy * dx)
					if perp < 195 + (u.hull or 24) then
						lane_threat = lane_threat + (u.threat or u.weight or 1)
					end
				end
			end
		end
		local lane_clear = lane_threat <= 3.5
		-- Survival-first through an OPEN gate (user report: 30+ clowns zerged the bot at the crossing, hp 100->16%).
		-- Don't walk/burn straight into a clump camping the lane at low HP: kite toward the exit instead,
		-- the gate does NOT close on us. Only commit when the lane or HP actually allows it.
		local clump_threat = 0
		for _, u in ipairs(units) do
			if fight.dist(pos.x, pos.y, u.x, u.y) < 330 then
				clump_threat = clump_threat + (u.threat or u.weight or 1)
			end
		end
		local door_camped = clump_threat >= 5.0 and hp < 0.55
		-- Wide boss arenas can be 2500-4000u across: commit to the open exit when boss is dead or lane is clear,
		-- but never into a camped doorway with hp already falling.
		local boss_done = run.boss_killed or run.objectives.DefeatBoss == true
		local direct_commit = roshan_live or (not door_camped and (
			(boss_done and hp > 0.34 and (#units == 0 or lane_clear or rush_s > 2.5))
			or (lane_clear and eff_exit <= 4200 and hp > 0.32)
			or (eff_exit <= 860 and hp > 0.28)
			or (eff_exit <= 2200 and hp > 0.36)
			or (rush_s > 2.5 and eff_exit <= 4200 and hp > 0.32)))
		-- FINALE phases: 3 always commits at the door; 2 commits from close range regardless of a camp
		if finale_phase == 3 or (finale_phase == 2 and eff_exit <= 1600 and hp > 0.20) then direct_commit = true end
		-- Hysteresis: once committed (or mid-wall-detour), don't flap back to combat_step every 0.3s
		if direct_commit then
			run.rush_commit_until = t_now + 1.4
		elseif not door_camped and hp > 0.32 and (t_now < (run.rush_commit_until or 0) or (run.walk_detour and t_now < run.walk_detour.until_t)) then
			direct_commit = true
		end
		if direct_commit then
			sustain(hero)
			local sprint_only = finale_phase >= 3
			-- When R'shan is closing in (< 1400u), NEVER stop to cast spells or swing at creeps: pure sprint to backstage!
			if ui.fight:Get() and #units > 0 and not (roshan_live and roshan_dist < 1400) and not sprint_only then
				-- Instant/fast spells, shields (Crimson/Pipe), heals on the move
				if fight_step(hero, units, true, true, {kiting = true, max_cp = eff_exit > 480 and 0.22 or 0.05}) then
					set_task("backstage")
					return true
				end
				-- Only take a single anti-bodyblock swing if a mob is ACTUALLY in front of our movement vector
				-- (never stop for 3.5s attacking side/rear mobs when we're actually routing around a wall!)
				if finale_phase < 3 and stalled(pos, exit_goal, 1.8) and t_now >= (run.rush_blk_at or 0) and not NPC.IsStunned(hero) then
					local fdx, fdy = exit_wp.x - pos.x, exit_wp.y - pos.y
					local flen = math.sqrt(fdx * fdx + fdy * fdy)
					if flen > 1 then fdx, fdy = fdx / flen, fdy / flen end
					local blk, bd
					for _, u in ipairs(units) do
						local ux, uy = u.x - pos.x, u.y - pos.y
						local ud = math.sqrt(ux * ux + uy * uy)
						if ud < 155 and ud > 1 and (flen <= 1 or (ux * fdx + uy * fdy) / ud > 0.35)
							and clear_line(pos, Vector(u.x, u.y, pos.z)) and (not bd or ud < bd) then
							blk, bd = u, ud
						end
					end
					if blk then
						run.rush_blk_at = t_now + 1.4
						set_task("backstage")
						order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, blk.npc)
						return true
					end
				end
			end
			set_task("backstage")
			if finale_phase >= 2 then move_to(exit_goal, false) else walk_to(exit_goal, false) end
			return true
		end
		if ui.fight:Get() and #units > 0 then
			local rush_pull = math.min(10.0, 5.2 + (eff_exit < 1400 and 2.2 or 0) + math.min(2.6, rush_s * 0.30))
			combat_step(hero, units, exit_wp, rush_pull, nil, exit_goal, true)
			set_task("backstage")
			return true
		end
		set_task("backstage")
		walk_to(exit_goal, false)
		return true
	elseif roshan_live and roshan_dist < 760 then
		local esc_pt = plates.roshan_escape_pt(pos, nil, roshan_pos)
		if esc_pt then
			sustain(hero)
			set_task("backstage")
			move_to(esc_pt, false)
			return true
		end
	else
		run.backstage_since = nil
		run.rush_commit_until, run.rush_blk_at = nil, nil
		run.in_vestibule, run.barrier_locked, run.door_hyst = nil, nil, nil
		run.exit_push, run.exit_push_ban = nil, nil
		run.gate_hold_since = nil
		run.leave_team_since, run.leave_clear_since = nil, nil
		run.gate_hold_until, run.gate_exit_goal = nil, nil
	end
	-- Adaptive exit positioning on Survive stages (auto balance, no user setting):
	-- On easy/safe rooms (healthy HP, manageable crowd), fight actively across the ENTIRE arena for 3★ Cogs & gold
	-- instead of camping AFK next to a closed door 35s early! Pull back early only when low HP, overwhelmed,
	-- or near the end of the clock.
	local hold, hold_exit, hold_left, hunt_reach, corridor_goal, anchor_pull
	if ui.objectives:Get() and wants("Survive") and not wants("DefeatBoss") then
		local left = phase_left()
		local exit = left and exit_spot(hero)
		if exit then
			hold_exit, hold_left = exit, left
			hold = hold_spot(exit, pos)
			if run.hold_override and now() >= run.hold_override.until_t then run.hold_override = nil end
			local d = (hold - pos):Length2D()
			local plen = path_length(pos, hold)
			local corridor = plen > d * 1.35 and plen > 1200
			local eff_d = math.max(d, plen)
			local speed = math.max(200, NPC.GetMoveSpeed(hero))
			local travel = math.max(1.22 * plen, 1.45 * d) / speed
			local hp_now = hp_frac(hero)
			local units = ui.fight:Get() and fight.enemies(hero, pos, 1050) or {}
			local cw = 0
			for _, u in ipairs(units) do
				if fight.dist(pos.x, pos.y, u.x, u.y) <= 650 then
					cw = cw + (u.weight or 1)
				end
			end
			local lim_s = engage_limit(hero, hp_now)
			local overwhelmed = (hp_now < 0.72 and cw > lim_s * 1.45) or (cw > lim_s * 2.25)
			local in_danger = hp_now < 0.44 or overwhelmed
			-- Buffer before gate opens: 9s standard (14s when hurt/overwhelmed, 12s in multi-island/long corridors)
			local buf = (in_danger and 14 or (corridor and 12 or 9))
			local flood_raw = left < travel + buf
			local t_fl = now()
			-- 3.2s hysteresis stops fight/approach <-> to_exit flip-flopping on island/corridor approaches
			if flood_raw then
				run.exit_commit_until = t_fl + 3.2
			elseif run.exit_commit_until and (t_fl >= run.exit_commit_until or eff_d <= 420) then
				run.exit_commit_until = nil
			end
			local flood = flood_raw or (run.exit_commit_until ~= nil and left < travel + buf + 4.5)
			if ui.optional:Get() and carrying_crystal(hero) and optional_safe(hero) and optional_step(hero) then return true end
			if not flood and ui.optional:Get() and optional_safe(hero) and optional_step(hero) then return true end
			local leash = left <= 6 and 210 or (flood and (in_danger and 360 or 520) or 2600)
			-- Smooth Rolling Advance: starting at left <= 30s, progressively funnel fights toward the gate
			-- so the hero drifts into position while fighting instead of panic-sprinting in the final 10s.
			local pull_win = in_danger and 34 or 28
			if left <= math.max(10, buf + 3) then
				anchor_pull = 1.35 + (1 - left / math.max(10, buf + 3)) * 1.15
			elseif left <= pull_win then
				anchor_pull = 0.35 + (pull_win - left) / math.max(8, pull_win) * 0.85
			else
				anchor_pull = (in_danger and 0.24) or 0.10
			end
			local hurt = not flood and hp_now < 0.42
			local shrink_t = in_danger and 18 or 11
			local reach = math.max(leash, (left - shrink_t) * speed * 0.78)
			local fighting = (not flood or (left > 10 and d <= 420 and not in_danger)) and #units > 0 and eff_d <= reach
			hunt_reach = (left > 20 and not in_danger) and 5800
				or (left > 12 and math.max(2600, reach) or (left > 8 and 650 or 320))
			if fighting then run.progress = nil end
			-- Always gently bias corridor/funnel movement toward exit in the final 28s so we fight TOWARD the door
			if (corridor or left <= 28) and fighting and eff_d > leash then corridor_goal = hold end
			local stuck, closest, slow = false, nil, 0
			local far = eff_d > (flood and leash or reach)
			if far and not hurt and not fighting then stuck, closest, slow = stalled(pos, hold, 10) end
			if stuck and #units == 0 and not run.hold_override then
				run.hold_override = {pos = closest, until_t = now() + 12}
				run.progress = nil
				log("exit hold out of reach, waiting at", string.format("%.0f,%.0f", closest.x, closest.y))
				hold, d, eff_d = closest, (closest - pos):Length2D(), (closest - pos):Length2D()
				far = eff_d > (flood and leash or reach)
			end
			if far and not hurt and not fighting then
				local urgency = flood and math.min(3.5, math.max(1.5, (travel + buf - left) / 4.2)) or (corridor and 1.35 or 1.15)
				if flood then urgency = math.min(4.0, urgency + math.min(1.6, slow / 5.5)) end
				set_task("to_exit")
				-- Final doorway commit: within 600u in the last 9s, walk straight into the arch while firing instant spells
				if left <= 9 and eff_d <= 600 then
					if ui.fight:Get() and #units > 0 then
						fight_step(hero, units, true, true, {kiting = true, max_cp = 0.12})
					end
					move_to(hold)
					return true
				end
				-- During exit push on corridors/islands: if no enemy is actually close (< 520u), keep walking smoothly
				-- via walk_to(hold) while casting ranged spells instead of dropping into close-range approach jitter!
				local close_for_exit = false
				if ui.fight:Get() and #units > 0 then
					for _, u in ipairs(units) do
						if fight.dist(pos.x, pos.y, u.x, u.y) <= 520 then close_for_exit = true break end
					end
				end
				if ui.fight:Get() and #units > 0 and close_for_exit then
					combat_step(hero, units, waypoint(pos, hold), urgency, hold, hold, false)
					return true
				end
				-- No enemies inside 520u: fire spells while advancing straight along the exit route without stalling
				if ui.fight:Get() then
					local poke = #units > 0 and units or fight.enemies(hero, pos, 1300)
					if #poke > 0 then
						local poke_cp = (left > 5 and hp_now > 0.35) and 0.32 or 0.18
						fight_step(hero, poke, true, true, {kiting = true, max_cp = poke_cp})
					end
				end
				if left <= 8 and eff_d <= 650 then move_to(hold) else walk_to(hold, false) end
				return true
			end
		end
	elseif run.survive_boss then
		-- When surviving a truly unkillable Act 1/2 boss clock, only lean toward the exit in the final 14s
		local left = phase_left()
		local exit = left and left <= 14 and exit_spot(hero)
		if exit then
			hold, hold_exit, hold_left = hold_spot(exit), exit, left
			anchor_pull = left <= 7 and 1.75 or 0.75
		end
	end
	-- Open exit / last seconds of a Survive clock: holding the exit beats any "approach" task.
	-- (At exactly 0s the gate opens and the ordinary hold branch may have no `hold` value yet.)
	local hold_urgent = open or (hold ~= nil and hold_left ~= nil and hold_left <= 12)
	-- optional objective first, unless something is already on top of us
	if not hold and ui.optional:Get() and wants("Survive") and optional_safe(hero) and optional_step(hero) then return true end
	-- On non-timed gauntlet/corridor stages (no Survive / DefeatBoss), keep advancing toward exit/hint while fighting
	-- NEVER pull toward the closed exit during active Big Top Brawl (bonus_player_battle) — fight across the whole arena!
	local is_brawl = (run.encounter == "bonus_player_battle") and not open
		and not run.brawl_done and not side.brawl_done
		and (run.brawl_state ~= nil and run.brawl_state.started == true and not run.brawl_state.done)
	local push_goal = corridor_goal
	if not is_brawl and not push_goal and ui.objectives:Get() and not wants("Survive") and not wants("DefeatBoss") then
		push_goal = (open and run.arrow) or hint_spot(hero) or (not run.timed_stage and exit_spot(hero)) or nil
	end
	local enc_l = (run.encounter or ""):lower()
	-- ringmaster = King of Puppets room; "king" catches combat_king-style slugs for the same boss
	local is_boss_enc = enc_l:find("boss", 1, true) ~= nil or enc_l:find("cogliacci", 1, true) ~= nil
		or enc_l:find("automaton", 1, true) ~= nil or enc_l:find("puppet", 1, true) ~= nil
		or enc_l:find("finale", 1, true) ~= nil or enc_l:find("ringmaster", 1, true) ~= nil
		or enc_l:find("king", 1, true) ~= nil
	local live_boss, live_boss_pos, live_boss_inv = nil, nil, false
	if not open and not run.boss_killed then
		live_boss, live_boss_pos, live_boss_inv = spot.find_any_boss(hero, pos)
	end
	local is_boss_stage = (not open and not run.boss_killed)
		and (wants("DefeatBoss") or run.had_boss_obj or spot.boss ~= nil or live_boss ~= nil or is_boss_enc)
	-- While holding the exit with enemies around, never run out for a healing cube: the door area
	-- is where the whole crowd is. Only pick up when the position is not under threat.
	local exit_hold_danger = false
	if backstage_open() then
		local door0 = run.arrow or exit_spot(hero, true)
		if door0 and (door0 - pos):Length2D() <= 900 and #fight.enemies(hero, pos, 1800) > 0 then
			exit_hold_danger = true
		end
	end
	-- Urgent low-HP healing cube / orb grab on boss stages (even when Loot Boss Coins is off!)
	if is_boss_stage and not exit_hold_danger then
		local hp_low = hp_frac(hero)
		if hp_low < 0.46 then
			local hdrop, hinfo = nearest_pickup(hero, 2400, {fast = true, safe_only = true, heal_priority = true, heal_only = true, hp_thresh = 0.62, include_physical = true})
			if hdrop and hinfo then
				local in_spot_ok = (not spot.active) or spot.point_inside(hinfo.pos.x, hinfo.pos.y, 44)
				local hugs = fight.enemies(hero, pos, 280)
				if in_spot_ok and #hugs == 0 then
					if ui.fight:Get() then
						local poke_h = fight.enemies(hero, pos, 1100)
						if #poke_h > 0 then fight_step(hero, poke_h, true, true, {kiting = true, max_cp = 0.16}) end
					end
					if plates.approach_pickup(hero, hdrop, hinfo, 3.2) then return true end
				end
			end
		end
	end
	-- Mid-fight boss coin pickup DISABLED (bug: robbed boss DPS, got the hero killed).
	-- Coins don't despawn — the post-kill sweep above collects them.
	-- On boss stages the LC arena is a distraction: full damage on the boss + dodging its
	-- attacks matters more than stacking next to the Legion Commander.
	local legion = (not open and not is_brawl and not is_boss_stage) and allied_legion(hero, 2400) or nil
	local legion_pos = legion and Entity.GetAbsOrigin(legion) or nil
	local left_now = phase_left()
	local exit_priority = open or run.exit_commit_until ~= nil or (left_now ~= nil and left_now <= 12)
	-- Incomplete outpost: generic combat must not pull us away forever. While it is safe
	-- enough to hold a capture (optional_safe allows a wider crowd near objectives), resume it
	-- BEFORE the generic fight branch below.
	if ui.optional:Get() and not exit_priority and not open and run.outpost_goal then
		local op = run.outpost_goal
		if not (Entity.IsEntity(op) and Entity.IsAlive(op)) or outpost_done(op) then
			run.outpost_goal = nil
		else
			local op_pos = Entity.GetAbsOrigin(op)
			if op_pos and (op_pos - pos):Length2D() <= 1200 and optional_safe(hero) then
				if optional_step(hero) then return true end
			end
		end
	end
	local legion_ult, legion_ult_r, legion_ready = false, 700, false
	if legion and not exit_priority then
		legion_ult, legion_ult_r, legion_ready = legion_ult_state(legion, now())
	end
	-- Active Gladiators Unite arenas are detected by the ally buff (they are placed at the cast
	-- point, not on the LC). Follow the nearest buffed ally, not the LC's movement.
	local arena_pt, arena_inside = nil, false
	if not exit_priority and not is_boss_stage then
		arena_pt, arena_inside = legion_arena_pt(hero, legion)
	end
	local arena_mem = (legion_arena_last.pt and now() < legion_arena_last.until_t) and legion_arena_last.pt or nil
	if not legion_ult and not arena_pt then legion_arena_last.pt, legion_arena_last.until_t = nil, 0 end
	local legion_zone = arena_pt or (legion_ult and (arena_mem or legion_pos)) or nil
	local close_foes = fight.enemies(hero, pos, 720)
	local in_danger = #close_foes > 0
	local zone_dist = legion_zone and (legion_zone - pos):Length2D() or math.huge
	-- Do not spend the fight running to the LC/arena: if monsters are already on top of us,
	-- only step into the zone when it is right next to us.
	local can_run_zone = legion_zone ~= nil and zone_dist <= 1200 and (not in_danger or zone_dist <= 450)
	if legion_zone and not exit_priority and (arena_inside or can_run_zone) then
		local inside = arena_inside
		if not inside and arena_pt == nil then
			inside = zone_dist <= math.max(120, legion_ult_r - 120)
		end
		if not inside then
			if ui.fight:Get() then
				local zone_units = fight.enemies(hero, pos, 900)
				if #zone_units > 0 then fight_step(hero, zone_units, true, true, {kiting = true, max_cp = 0.20}) end
			end
			set_task("fight", "legion zone")
			walk_to(legion_zone, false)
			return true
		end
	end
	if ui.fight:Get() then
		-- Boss & Brawl arenas are wide spaces: engage up to 3400u directly before dropping to map-wide hunt!
		local raw_units = fight.enemies(hero, pos, (is_boss_stage or is_brawl) and 3400 or 1400)
		local units, has_reach = spot.filter_reachable(pos, raw_units, now())
		if #units > 0 and (has_reach or not is_boss_stage) then
			run.combat_since = run.combat_since or now()
			if push_goal and (push_goal - pos):Length2D() > 280 then
				local p_pull = corridor_goal and 1.15 or 1.45
				if combat_step(hero, units, waypoint(pos, push_goal), p_pull, nil, push_goal) then return true end
			else
				-- On killable boss stages, NEVER drift toward the exit — keep full aggression on the boss!
				local eff_hold = (is_boss_stage and not run.survive_boss) and nil or hold
				local eff_pull = (is_boss_stage and not run.survive_boss) and nil or anchor_pull
				local follow_ok = legion_ready and not in_danger and legion_pos
					and (legion_pos - pos):Length2D() <= 900
				local anchor_zone = legion_zone and (arena_inside or can_run_zone) or nil
				local leg_anchor = anchor_zone or (follow_ok and legion_pos) or nil
				if leg_anchor and (not is_boss_stage or (leg_anchor - pos):Length2D() <= 1000) then
					eff_hold = leg_anchor
					local strong_zone = anchor_zone ~= nil and (arena_inside or zone_dist <= 450)
					eff_pull = strong_zone and 1.6 or math.max(eff_pull or 0, 0.9)
				end
				if combat_step(hero, units, nil, eff_pull, eff_hold) then return true end
			end
		else
			run.combat_since = nil
		end
	end
	-- Never idle on the last pre-round pad / at the door after the button room: run into the
	-- arena center (usually the pre-boss room, where the boss/objective appears a moment later).
	local center_until = (run.plate_done_at and run.plate_done_at <= now()
		and now() - run.plate_done_at <= 45) and (run.plate_done_at + 45) or nil
	if center_until and not exit_priority and not open and not is_brawl and not run.in_airlock
		and not run.survive_boss and not wants("StandOnPressurePlate")
		and #fight.enemies(hero, pos, 3200) == 0 then
		local amid = spot.arena_center(hero, pos) or hint_spot(hero)
		if amid and (amid - pos):Length2D() > 180 then
			set_task("plate_go", "arena")
			-- re-issue at most every 1.3s: other systems overwrite last_move and the hero
			-- would otherwise stand still at the entrance (user report).
			if now() >= (run.arena_walk_next or 0) then
				run.arena_walk_next = now() + 1.3
				walk_to(amid, false)
			end
			return true
		end
		run.plate_done_at = nil
	end
	if not exit_priority and not open and not is_brawl then
		if arena_inside then
			-- Already inside an active arena: hold it, fighting whatever is in reach.
			sustain(hero)
			set_task("fight", "legion zone")
			return true
		elseif legion_zone and can_run_zone then
			local inside = arena_pt == nil and zone_dist <= math.max(120, legion_ult_r - 120)
			if not inside then
				set_task("fight", "legion zone")
				walk_to(legion_zone, false)
				return true
			end
			sustain(hero)
			set_task("fight", "legion zone")
			return true
		elseif legion_ready and legion_pos and not in_danger
			and (legion_pos - pos):Length2D() <= 900 then
			if (legion_pos - pos):Length2D() > 500 then
				set_task("hunt", "legion ready")
				walk_to(legion_pos, false)
				return true
			end
		elseif legion_pos and not in_danger and #fight.enemies(hero, pos, 900) == 0
			and (legion_pos - pos):Length2D() > 650 and (legion_pos - pos):Length2D() <= 1200 then
			set_task("hunt")
			walk_to(legion_pos)
			return true
		end
	end
	-- Quiet room button/plate pickup: includes penultimate / pre-boss 4-button rooms when no enemies have spawned yet!
	-- NEVER run pre-round start-button fallback after any minigame has already finished or while Big Top Brawl is active!
	-- DefeatBoss stages have NO pressure-plate objective: never stand/wait on star pads silently there.
	-- (User report: hero idled at the boss-room door 10+ seconds while Nav built and buttons/ready kept saying "wait".)
	local quiet_no_enemies = #fight.enemies(hero, pos, 3200) == 0
	local enc_low = (run.encounter or ""):lower()
	local bonus_done = run.brawl_done or side.brawl_done or side.mbox_done or side.cannon_done or side.globe_done or side.uni_done or side.rope_done
	local pads_allowed = wants("StandOnPressurePlate") or not wants("DefeatBoss")
	local may_have_start_pads = pads_allowed and (not bonus_done) and (not is_brawl) and (is_boss_stage or wants("StandOnPressurePlate")
		or enc_low:find("^bonus_") ~= nil or enc_low:find("finale", 1, true) ~= nil
		or enc_low:find("stage_3", 1, true) ~= nil or enc_low:find("act2_3", 1, true) ~= nil)
	if pads_allowed and (not is_boss_stage or open or quiet_no_enemies) and ui.objectives:Get() and (not wants("Survive") or (hold_left and hold_left <= 4)) then
		local _, rpeers, team_c = plates.ally_info(hero)
		if #rpeers > 0 and (open or (not bonus_done and not is_brawl)) then
			if open then
				local rp_d = (rpeers[1].pos - pos):Length2D()
				if rp_d > 520 then
					set_task("backstage")
					walk_to(rpeers[1].pos, false)
					return true
				end
				if stand_on_plate(hero, rpeers[1].pos, 520) then return true end
			else
				if stand_on_plate(hero) then return true end
				if sready.step(hero, "plate", rpeers[1].pos, {rect_ok = true, quad_ok = true}) then return true end
			end
		elseif quiet_no_enemies and not open and not bonus_done and not is_brawl then
			-- Search for a fresh 2x2 / 4-button cluster ahead (even when all 4 bots are still grouped at the entrance!)
			local team_ahead = team_c and (team_c - pos):Length2D() > 500
			if may_have_start_pads or team_ahead then
				local cl_anchor = team_ahead and team_c or (hint_spot(hero) or run.arrow or pos)
				local cl = plates.find_cluster(hero, cl_anchor, 4200, run.stage_start_pos, 680)
				if #cl >= 3 and (may_have_start_pads or (team_c and (cl[1] - team_c):Length2D() <= 750)) then
					if stand_on_plate(hero) then return true end
					if sready.step(hero, "plate", cl[1], {rect_ok = true, quad_ok = true}) then return true end
				end
			end
			-- Wide 4-corner or 2x2 start button room without ready modifiers yet (e.g. penultimate fight / Brawl)
			if sready.step(hero, "plate", team_c, {strict = true, rect_ok = true, quad_ok = may_have_start_pads}) then return true end
		end
	end
	if ui.objectives:Get() and open and (wants("GetBackstage") or (run.arrow and not wants("Survive") and not wants("DefeatBoss"))) then
		if run.arrow then
			if (run.arrow - pos):Length2D() > 250 then
				set_task("backstage")
				walk_to(run.arrow)
				return true
			end
			return stand_on_plate(hero)
		end
	end
	if ui.objectives:Get() and wants("OpenEliteChest") then
		local chest = nearest_npc(hero, function(name, n)
			return name == "npc_dota_dark_carnival_elite_chest"
				and not NPC.HasModifier(n, "modifier_dark_carnival_teleport_then_delete")
		end)
		if chest then
			set_task("chest")
			local cd = (Entity.GetAbsOrigin(chest) - pos):Length2D()
			local cs = NPC.GetAbility(hero, "ability_dark_carnival_open_chest")
				or NPC.GetAbility(hero, "ability_dark_carnival_channel_chest")
				or NPC.GetAbility(hero, "ability_dark_carnival_channel_outpost")
				or NPC.GetAbility(hero, "ability_capture")
			if cd <= 360 and cs and Ability.IsCastable(cs, NPC.GetMana(hero)) then
				Ability.CastTarget(cs, chest, false, ext.enabled(), true, TAG)
			else
				talk_to(chest)
			end
			return true
		end
	end
	if not hold and ui.optional:Get() and wants("Survive") and optional_step(hero) then return true end
	if sustain(hero) then return true end
	if ui.fight:Get() then
		local hp_l = hp_frac(hero)
		local mp_l = plates.mana_frac(hero)
		local need_res = hp_l < 0.72 or mp_l < 0.50
		-- When healthy (full HP/MP), ONLY grab high-value drops (life/affix/tome/coin) right along our path
		-- BEFORE hunting the next creep pack — never wander backwards for heal orbs or distant crates!
		if not spot.active then
			local p_opts = {
				safe_only = true,
				include_physical = true,
				coins_only = not need_res,
				exit_pos = hold or hold_exit,
			}
			local drop, dinfo = nearest_pickup(hero, need_res and 850 or 460, p_opts)
			if drop and plates.approach_pickup(hero, drop, dinfo, 3.0) then
				return true
			end
			if need_res then
				local crate = nearest_npc(hero, function(name) return name == "npc_dota_crate" or name == "npc_dota_vase" end, 620)
				if crate then
					set_task("pickup")
					if not (run.last_move and run.last_move.attack_target == crate) then
						order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, crate)
						run.last_move = {attack_target = crate, pos = Entity.GetAbsOrigin(crate), until_t = now() + 3}
					end
					return true
				end
			end
		end
		-- nothing close: go after the enemy cheapest to reach and fight (map-wide 16000u on boss stages so
		-- distant bosses are ALWAYS detected instead of dropping into AFK "reposition"!).
		local t_now = now()
		local fresh_stage = (t_now - (run.stage_start_at or 0)) < 7.0
		local hunt_r = is_boss_stage and 16000 or (fresh_stage and 2400 or 9000)
		local raw_far = fight.enemies(hero, pos, hunt_r)
		local far, far_reach = spot.filter_reachable(pos, raw_far, t_now)
		local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
		local prev_rm = fresh_stage and run.prev_room_pos or nil
		local cur_exit = fresh_stage and exit_spot(hero) or nil
		local my_exit_d = cur_exit and fight.dist(pos.x, pos.y, cur_exit.x, cur_exit.y) or nil
		local my_prev_d = prev_rm and fight.dist(pos.x, pos.y, prev_rm.x, prev_rm.y) or nil
		local target, target_pack, best = nil, 0, math.huge
		if not spot.active and (far_reach or not is_boss_stage) then
			local pack_buckets
			if not is_boss_stage and #far > 16 then
				pack_buckets = {}
				for i = 1, #far do
					local o = far[i]
					local bk = math.floor(o.x / 700) * 65536 + math.floor(o.y / 700)
					local bl = pack_buckets[bk]
					if not bl then bl = {}; pack_buckets[bk] = bl end
					bl[#bl + 1] = o
				end
			end
			for _, u in ipairs(far) do
				-- On the first 7s after ui_notification 0, ignore straggler enemies lingering in the previous room behind us
				local du = fight.dist(pos.x, pos.y, u.x, u.y)
				local behind_prev = false
				if fresh_stage and du > 1050 then
					if cur_exit and my_exit_d and fight.dist(u.x, u.y, cur_exit.x, cur_exit.y) > my_exit_d + 950 then
						behind_prev = true
					elseif prev_rm and my_prev_d and fight.dist(u.x, u.y, prev_rm.x, prev_rm.y) + 600 < my_prev_d then
						behind_prev = true
					end
				end
				-- holding the exit: keep hunting widely early; tighten smoothly as the door is about to open
				if not behind_prev and (not hold or fight.dist(hold.x, hold.y, u.x, u.y) <= (hunt_reach or 1800)) then
					local pack = 0
					if not is_boss_stage then
						local ux, uy = u.x, u.y
						if pack_buckets then
							local bx0, by0 = math.floor(ux / 700), math.floor(uy / 700)
							for bdx = -1, 1 do
								for bdy = -1, 1 do
									local bl = pack_buckets[(bx0 + bdx) * 65536 + (by0 + bdy)]
									if bl then
										for bi = 1, #bl do
											local o = bl[bi]
											local odx, ody = ux - o.x, uy - o.y
											if odx * odx + ody * ody < 490000 then pack = pack + o.weight end
										end
									end
								end
							end
						else
							for _, o in ipairs(far) do
								local odx, ody = ux - o.x, uy - o.y
								if odx * odx + ody * ody < 490000 then pack = pack + o.weight end
							end
						end
					end
					local elite_bonus = 0
					if is_boss_stage and fight.is_captain_or_above(u) then
						-- Boss room: captains and the boss are equal priority; distance decides.
						elite_bonus = 600
					end
					local score = du + 500 * pack - elite_bonus
					if score < best then target, target_pack, best = u, pack, score end
				end
			end
		end
		if target and not hold_urgent then
			local tvec = Vector(target.x, target.y, pos.z)
			if stalled(pos, tvec, 2.8) then
				spot.mark_bad_target(target.npc, t_now, 9)
				log("unreachable hunt target skipped", target.name or "?")
			else
				-- a plain walk: the fight loop picks the target and the spacing once they're in sight
				local label = (is_boss_stage and target.big) and "approach" or (target_pack > engage_limit(hero, hp) and "pull" or "hunt")
				set_task(label)
				walk_to(tvec)
				return true
			end
		end
		-- Boss arena with no immediately targetable enemy:
		--  1) If a live boss exists anywhere on the map (even far away or temporarily invulnerable),
		--     advance smoothly toward it so we engage the instant it is in range/vulnerable!
		--  2) If the boss hasn't spawned yet after entering the room, walk straight to the TRUE arena center
		--     (`spot.arena_center`) to trigger boss spawn immediately instead of standing AFK at the door!
		if is_boss_stage and not spot.active and not hold_urgent then
			if live_boss_pos then
				local db = (live_boss_pos - pos):Length2D()
				local stand_off = live_boss_inv and 420 or math.max(180, (NPC.GetAttackRange(hero) or 150) - 40)
				if db > stand_off + 70 then
					-- Boss still alive & far: advance to the arena CENTER (roughly), not straight at a
					-- boss that might sit behind walls/chasm/fog — entering the room is what triggers the fight.
					local dest_b = nil
					if db > 1400 then
						local mid_b = spot.arena_center(hero, pos)
						if mid_b then dest_b = spot.snap_walkable(mid_b, 320) or mid_b end
					end
					dest_b = dest_b or spot.snap_walkable(live_boss_pos, 320) or live_boss_pos
					set_task("approach")
					walk_to(dest_b)
					return true
				end
			end
			local mid = spot.arena_center(hero, pos)
			if mid and (mid - pos):Length2D() > 240 then
				set_task("approach")
				-- re-issue at most every 1.3s: NPC.IsRunning flickers and other systems overwrite last_move,
				-- which used to leave the hero silently standing at the door. (user report: AFK at boss entrance)
				if (now() or 0) >= (run.boss_walk_next or 0) then
					run.boss_walk_next = now() + 1.3
					walk_to(mid)
				end
				return true
			end
			-- Boss door is open but nothing targetable yet and arena_center found nothing:
			-- DO NOT stand AFK at the entrance — push INTO the room along the most open direction
			-- away from where we came from. Entering the arena is what actually triggers the spawn.
			local base_p = run.airlock_entry or run.prev_room_pos or run.stage_start_pos
			local base_a = nil
			if base_p then
				local ax, ay = pos.x - base_p.x, pos.y - base_p.y
				local al = math.sqrt(ax * ax + ay * ay)
				if al > 1 then base_a = math.atan(ay / al, ax / al) end
			end
			local angles = base_a
				and {base_a, base_a + 0.55, base_a - 0.55, base_a + 1.1, base_a - 1.1, base_a + 1.65, base_a - 1.65, base_a + 2.2, base_a - 2.2}
				or {0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, 3.0, -3.0}
			for _, a in ipairs(angles) do
				local step_pt = Vector(pos.x + math.cos(a) * 750, pos.y + math.sin(a) * 750, pos.z)
				if (not GridNav.IsTraversable) or GridNav.IsTraversable(step_pt) then
					set_task("approach")
					walk_to(step_pt)
					return true
				end
			end
			log("boss: no walkable entry direction found — pushing straight in")
			local fwd = base_a and Vector(pos.x + math.cos(base_a) * 650, pos.y + math.sin(base_a) * 650, pos.z) or nil
			if fwd then
				set_task("approach")
				walk_to(fwd)
				return true
			end
			set_task("reposition")
			return true
		end
		if spot.active then
			-- The safe circle is out there: order the walk INTO it, never just flip the task and stand.
			-- (user report: stood AFK while the circle was on the ground)
			if spot.best and not spot.point_inside(pos.x, pos.y, 40) then
				local dest = spot.safe_point_in(spot.best, spot.best.x, spot.best.y, pos.z, now())
				if dest and (dest - pos):Length2D() > 60 then
					set_task("spotlight_in")
					walk_to(dest)
					return true
				end
			end
			set_task("spotlight_in")
			return true
		end
		if hold then
			local min_roam_t = 10
			-- Boss stages keep the door shut until the boss spawns; walking to the room center
			-- accelerates the spawn (user report) — never stand AFK at the gate on a boss stage.
			if (is_boss_enc or wants("DefeatBoss")) and not hold_urgent and #fight.enemies(hero, pos, 3400) == 0 then
				local bmid2 = spot.arena_center(hero, pos)
				if bmid2 and (bmid2 - pos):Length2D() > 300 then
					set_task("approach")
					walk_to(bmid2)
					return true
				end
			end
			-- Don't stand AFK at the closed door when healthy and plenty of time remains:
			-- do optional objectives, grab pickups/crates, or go help teammates fighting in the arena!
			if ui.optional:Get() and carrying_crystal(hero) and optional_safe(hero) and optional_step(hero) then
				return true
			end
			if hp >= 0.48 and hold_left and hold_left > min_roam_t then
				if hold_left > min_roam_t + 3 and ui.optional:Get() and optional_safe(hero) and optional_step(hero) then
					return true
				end
				if not spot.active then
					local need_r2 = hp < 0.72 or plates.mana_frac(hero) < 0.50
					local far_drop, fdinfo = nearest_pickup(hero, need_r2 and 1200 or 720, {
						safe_only = true,
						include_physical = true,
						coins_only = not need_r2,
						exit_pos = hold,
					})
					if far_drop and fdinfo and (fdinfo.pos - hold):Length2D() <= (hunt_reach or 2200) then
						if plates.approach_pickup(hero, far_drop, fdinfo, 3.2) then return true end
					end
					-- Prioritize roaming toward active fighting teammates (where waves spawn) BEFORE breaking crates!
					if hold_left > min_roam_t + 3 then
						local peers, _, team_c = plates.ally_info(hero)
						local roam = team_c or (peers[1] and peers[1].pos)
						local mspd = math.max(220, NPC.GetMoveSpeed(hero) or 320)
						local max_back = (hold_left - 9) * mspd * 0.62
						if roam and (roam - pos):Length2D() > 520 and (roam - hold):Length2D() <= max_back then
							set_task("hunt")
							walk_to(roam)
							return true
						end
					end
					local crate_r = need_r2 and 900 or 360
					local far_crate = nearest_npc(hero, function(name) return name == "npc_dota_crate" or name == "npc_dota_vase" end, crate_r)
					if far_crate and (Entity.GetAbsOrigin(far_crate) - hold):Length2D() <= (hunt_reach or 2200) then
						set_task("pickup")
						if not (run.last_move and run.last_move.attack_target == far_crate) then
							order(ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, far_crate)
							run.last_move = {attack_target = far_crate, pos = Entity.GetAbsOrigin(far_crate), until_t = now() + 3}
						end
						return true
					end
				end
			end
			-- Standing on the defended point must not mean "stop playing the game":
			-- cast ranged spells/items without issuing a single movement order.
			local hold_units = fight.enemies(hero, pos, 1300)
			if #hold_units > 0 and fight_step(hero, hold_units, true, true, {kiting = true, max_cp = 0.30}) then
				set_task("hold")
				return true
			end
			local wait_pt = (hold_left and hold_left <= 6 and hold_exit) and hold_exit or hold
			local tol = (hold_left and hold_left <= 8) and 130 or 200
			set_task("hold")
			if (hp >= 0.45 or (hold_left and hold_left <= 12)) and (wait_pt - pos):Length2D() > tol then
				walk_to(wait_pt)
			end
			return true
		end
		-- Corridor / gauntlet / post-boss fallback: when no visible mobs remain, walk ahead to exit / spawn next wave
		-- (NEVER walk to the closed exit during active Big Top Brawl PvP!)
		-- If the gate is open but the exit indicator is fogged/missing, follow ready allies (they walk it).
		local ally_lead = nil
		if open then
			local _, rpeers_g = plates.ally_info(hero)
			ally_lead = rpeers_g and rpeers_g[1] and rpeers_g[1].pos or nil
		end
		local nav_goal = (open and (run.arrow or exit_spot(hero, true) or ally_lead))
			or ((not is_brawl) and ui.objectives:Get() and (open or not wants("DefeatBoss")) and (exit_spot(hero, true) or hint_spot(hero)))
			or (open and ally_lead)
			or ((not is_brawl) and hint_spot(hero))
			or nil
		if is_brawl and not nav_goal then
			local bmid = sready.find_room_origin(hero, "brawl") or spot.arena_center(hero, pos)
			if bmid and (bmid - pos):Length2D() > 260 then
				set_task("sideshow", "brawl roam")
				walk_to(bmid)
				return true
			end
		end
		if nav_goal and (nav_goal - pos):Length2D() > 260 then
			set_task("to_exit")
			walk_to(nav_goal, true)
			return true
		end
		-- Pre-round start button / plate fallback when room is quiet, exit is STILL closed, and a button/quad/ready peer is visible
		if ui.sideshows:Get() and not open and not is_brawl and not bonus_done
			and sready.step(hero, "start", nil, {strict = true, rect_ok = true, quad_ok = true}) then
			return true
		end
		-- If a boss/penultimate room hasn't started yet (0 enemies, gate closed) and buttons are still ahead in fog,
		-- step forward toward the arena center / hint instead of idling at the entrance!
		if not open and not is_brawl and not hold_urgent and #fight.enemies(hero, pos, 3200) == 0 and (wants("DefeatBoss") or wants("StandOnPressurePlate") or is_boss_enc) then
			local amid = hint_spot(hero) or spot.arena_center(hero, pos)
			if amid and (amid - pos):Length2D() > 280 then
				set_task("plate_go")
				walk_to(amid, false)
				log("boss: anti-afk -> stepping into the room", string.format("%.0f,%.0f", amid.x, amid.y))
				return true
			end
		end
	end
	-- Absolute last resort (DefeatBoss pending, quiet room, every branch above declined):
	-- NEVER stand at the door — shove into the room along the entry direction.
	if wants("DefeatBoss") and not hold_urgent and #fight.enemies(hero, pos, 3200) == 0 and not backstage_open() then
		local push = spot.arena_center(hero, pos) or hint_spot(hero)
		if push and (push - pos):Length2D() > 80 then
			set_task("approach")
			walk_to(push, false)
			log("anti-afk failsafe: no branch matched, forcing entry step")
			return true
		end
	end
	set_task("idle")
	return false
end

-- Dead with a life left, the mode lets us pick where to come back (dark_carnival_respawn).
-- Always prefers teleporting close to the stage EXIT (open door, exit hold, direction hint, or the
-- forward-most living ally), stepping back progressively if the server rejects a spot near a closed gate.
local REVIVE_RINGS = {0, 260, 560, 950, 1450, 2100, 2900, 3600}
local function revive_goal(hero)
	if run.arrow then return run.arrow, true end
	local exit = exit_spot(hero)
	if exit then
		if backstage_open() then return exit, true end
		return (run.hold and run.hold.pos) or hold_spot(exit) or exit, false
	end
	if run.hold and run.hold.pos then return run.hold.pos, false end
	local hint = hint_spot(hero)
	if hint then return hint, false end
	if spot.active and spot.best then return spot.best, false end
	return nil, false
end

local function revive_spot(hero, center, rings, goal, goal_w, units)
	units = units or fight.enemies(hero, center, 4500)
	local best, best_c
	local z = center.z or Entity.GetAbsOrigin(hero).z
	for _, r in ipairs(rings) do
		for _, a in ipairs(r == 0 and {0} or RING) do
			local x, y = center.x + math.cos(a) * r, center.y + math.sin(a) * r
			if GridNav.IsTraversable(Vector(x, y, z)) and not shared.blocked_at(x, y) then
				local c = closed_cost(x, y, z)
				if shared.danger_at then c = c + (shared.danger_at(x, y) or 0) * 5 end
				for _, u in ipairs(units) do
					local d = fight.dist(x, y, u.x, u.y)
					if d < 950 then c = c + (u.weight or 1) * (950 - d) / 340 end
				end
				if goal then c = c + fight.dist(x, y, goal.x, goal.y) / (goal_w or 120) end
				if not best_c or c < best_c then best, best_c = Vector(x, y, z), c end
			end
		end
	end
	return best, best_c
end

local function pick_revive(hero)
	local ab = NPC.GetAbility(hero, "dark_carnival_respawn")
	if not ab or Ability.IsHidden(ab) or Ability.GetCooldown(ab) > 0 then return end
	local t = now()
	-- If "done" came from a teammate's revive event and we're STILL dead after 4.5s with ability ready, retry!
	if run.revive_cast == "done" then
		if t - (run.revive_done_at or run.revive_at or t) < 4.5 then return end
		run.revive_cast = nil
		run.revive_step = 0
		log("revive: still dead after 4.5s, retrying toward exit")
	end
	-- Give each candidate 1.75s for the server to accept before stepping back one tier
	if run.revive_cast and t - (run.revive_at or t) < 1.75 then return end

	local fell = Entity.GetAbsOrigin(hero)
	local goal, gate_open = revive_goal(hero)
	-- Boss room: revive in the ARENA CENTER, not next to the sealed gate.
	local boss_mode = (wants("DefeatBoss") or spot.boss ~= nil) and not gate_open
	local boss_mid = boss_mode and spot.arena_center(hero, fell) or nil
	if boss_mid then
		goal = boss_mid
		log("revive: boss stage -> anchoring to arena center", string.format("%.0f,%.0f", boss_mid.x, boss_mid.y))
	end
	local step = (run.revive_step or 0) + 1
	if step > 6 then step = 1 end
	run.revive_step = step

	-- Build ordered cascade anchored as close to the EXIT as the server accepts
	local team = Entity.GetTeamNum(hero)
	local fwd_ally, fwd_score = nil, math.huge
	for _, u in ipairs(fight.heroes()) do
		if u ~= hero and Entity.IsAlive(u) and Entity.GetTeamNum(u) == team and NPC.IsHero(u) and not NPC.IsIllusion(u) then
			local up = Entity.GetAbsOrigin(u)
			local sc = goal and (up - goal):Length2D() or -(up - fell):Length2D()
			if sc < fwd_score then fwd_ally, fwd_score = up, sc end
		end
	end

	local best, best_c, tag_name
	local function try_step(s)
		if s == 1 and goal then
			-- Tier 1: right in front of the exit gate (slightly inset toward hero if gate is still closed)
			local anchor = goal
			if not gate_open and (goal - fell):Length2D() > 350 then
				local d = (fell - goal):Length2D()
				anchor = Vector(goal.x + (fell.x - goal.x) / d * 240, goal.y + (fell.y - goal.y) / d * 240, goal.z)
			end
			local rings = gate_open and {0, 140, 280, 460, 680, 950} or {160, 340, 560, 820, 1150}
			local b, bc = revive_spot(hero, anchor, rings, goal, gate_open and 65 or 95)
			return b, bc, "exit"
		elseif s == 2 and goal and (goal - fell):Length2D() > 900 then
			-- Tier 2: inset 1100u ahead of the exit toward us (safe if exit arch itself is restricted)
			local d = (fell - goal):Length2D()
			local inset = math.min(1150, d * 0.35)
			local mid = Vector(goal.x + (fell.x - goal.x) / d * inset, goal.y + (fell.y - goal.y) / d * inset, goal.z)
			local b, bc = revive_spot(hero, mid, {0, 240, 520, 850, 1250}, goal, 95)
			return b, bc, "exit_near"
		elseif s == 3 and fwd_ally then
			-- Tier 3: beside the living teammate closest to the exit
			local b, bc = revive_spot(hero, fwd_ally, {180, 380, 650, 980}, goal or fwd_ally, 110)
			return b, bc, "ally_fwd"
		elseif s == 4 and goal and (goal - fell):Length2D() > 1200 then
			-- Tier 4: halfway from death spot to exit
			local half = Vector((fell.x + goal.x) * 0.5, (fell.y + goal.y) * 0.5, fell.z)
			local b, bc = revive_spot(hero, half, {0, 280, 600, 1000, 1450}, goal, 105)
			return b, bc, "half_exit"
		elseif s == 5 then
			-- Tier 5: wide rings from where we fell, heavily pulled toward the exit
			local b, bc = revive_spot(hero, fell, REVIVE_RINGS, goal, 100)
			return b, bc, "far_to_exit"
		else
			-- Tier 6: close fallback near body (always accepted when map forbids far revive)
			local b, bc = revive_spot(hero, fell, {0, 220, 460, 760}, goal, 140)
			return b, bc, "near"
		end
	end

	for off = 0, 5 do
		local s = ((step - 1 + off) % 6) + 1
		best, best_c, tag_name = try_step(s)
		if best then
			run.revive_step = s
			break
		end
	end
	if not best then return end
	order(ORDER.DOTA_UNIT_ORDER_CAST_POSITION, nil, best, ab)
	run.revive_cast, run.revive_at = tag_name, t
	local goal_lbl = boss_mid and "arena" or "exit"
	local dex = goal and string.format(", %.0f from %s", (best - goal):Length2D(), goal_lbl) or ""
	log("revive spot", string.format("[%s] %.0f,%.0f (%.0f from body%s, cost %.1f)",
		tag_name, best.x, best.y, (best - fell):Length2D(), dex, best_c))
end

--#region Controlled units (summons, dominated creeps, clones, illusions)
local pets = {next = 0, pid = nil, pid_at = 0, last = {}}

local function pets_player_id(hero, t)
	if pets.pid ~= nil and t - (pets.pid_at or 0) < 30 then return pets.pid end
	local pid
	if Hero and Hero.GetPlayerID then
		local ok, v = pcall(Hero.GetPlayerID, hero)
		if ok and type(v) == "number" and v >= 0 then pid = v end
	end
	if not pid and Players and Players.GetLocal and Player and Player.GetPlayerID then
		local ok, v = pcall(Player.GetPlayerID, Players.GetLocal())
		if ok and type(v) == "number" and v >= 0 then pid = v end
	end
	pets.pid, pets.pid_at = pid, t
	return pid
end

local function pets_order(units, kind, target, pos)
	Player.PrepareUnitOrders(Players.GetLocal(), kind, target, pos or Vector(0, 0, 0), nil,
		ISSUER, units, false, false, true, true, TAG)
end

-- Orders our own controllable units (summons, dominated creeps, clones, illusions):
-- attack the hero's current target, otherwise pick a nearby enemy, otherwise follow the hero.
local function pets_step(hero)
	if not ui.pets:Get() or not run.on or not Entity.IsAlive(hero) then return end
	local lp = Players.GetLocal()
	if not lp then return end
	local t = now()
	if t < pets.next then return end
	pets.next = t + 0.30
	local pid = pets_player_id(hero, t)
	if not pid then return end
	local hpos = Entity.GetAbsOrigin(hero)
	local focus = run.focus
	if focus and not (Entity.IsAlive(focus) and not Entity.IsDormant(focus)) then focus = nil end
	local n = 0
	for _, u in ipairs(NPCs.GetAll()) do
		if u ~= hero and Entity.IsAlive(u) and not Entity.IsDormant(u) and NPC.IsControllableByPlayer(u, pid) then
			local un = (NPC.GetUnitName(u) or ""):lower()
			local handled = false
			-- Hero modules may drive their own summons/clones (e.g. Arc Warden's Tempest Double):
			-- those units cast copied spells/items and dodge instead of blindly tanking a pack.
			for _, hs in ipairs(shared.hero_unit_steps or {}) do
				if hs.match(u) then
					handled = hs.step(u, hero, t) == true
					if handled then break end
				end
			end
			if not handled and not un:find("courier", 1, true) and not NPC.IsStunned(u) and not NPC.IsChannellingAbility(u) then
				n = n + 1
				local upos = Entity.GetAbsOrigin(u)
				local idx = Entity.GetIndex(u)
				local rec = pets.last[idx]
				local target
				if focus and (Entity.GetAbsOrigin(focus) - upos):Length2D() <= 1400
					and (Entity.GetAbsOrigin(focus) - hpos):Length2D() <= 1500 then
					target = focus
				end
				if not target then
					local best, best_d
					for _, e in ipairs(fight.enemies(hero, upos, 900)) do
						if fight.dist(hpos.x, hpos.y, e.x, e.y) <= 1600 then
							local d = fight.dist(upos.x, upos.y, e.x, e.y)
							if not best_d or d < best_d then best, best_d = e.npc, d end
						end
					end
					target = best
				end
				if target then
					if not (rec and rec.mode == "attack" and rec.target == target and t < (rec.until_t or 0) and NPC.IsAttacking(u)) then
						pets_order(u, ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, target, nil)
						pets.last[idx] = {mode = "attack", target = target, until_t = t + 0.8}
					end
				elseif (upos - hpos):Length2D() > 380 then
					local ang = n * 2.399963
					local goal = Vector(hpos.x + math.cos(ang) * 170, hpos.y + math.sin(ang) * 170, hpos.z)
					if not (rec and rec.mode == "move" and rec.pos and (rec.pos - goal):Length2D() < 70
						and t < (rec.until_t or 0) and NPC.IsRunning(u)) then
						pets_order(u, ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, goal)
						pets.last[idx] = {mode = "move", pos = goal, until_t = t + 0.8}
					end
				end
			end
		end
	end
end

-- Abandoned/left allied heroes are controllable like our own hero: cast their
-- spells and items at the current focus (the shop is still off-limits for them).
local ally_cast = {next = 0}
local ALLY_EARLY = {blink = true, toggle = true, buff = true, self = true, disable = true, pull = true}
local function ally_heroes_step(hero)
	if not (ui.pets:Get() and ui.fight:Get() and run.on) then return end
	local lp = Players.GetLocal()
	if not lp then return end
	local t = now()
	if t < ally_cast.next then return end
	ally_cast.next = t + 0.20
	local pid = pets_player_id(hero, t)
	if not pid then return end
	local focus = run.focus
	if focus and not (Entity.IsAlive(focus) and not Entity.IsDormant(focus)) then focus = nil end
	local function hero_unit_handled(u)
		for _, hs in ipairs(shared.hero_unit_steps or {}) do
			if hs.match(u) then return true end
		end
		return false
	end
	for _, u in ipairs(NPCs.GetAll()) do
		if u ~= hero and Entity.IsAlive(u) and not Entity.IsDormant(u)
			and NPC.IsHero(u) and not NPC.IsIllusion(u)
			and not hero_unit_handled(u)
			and not NPC.IsStunned(u) and not NPC.IsChannellingAbility(u)
			and not fight.busy(u)
			and NPC.IsControllableByPlayer(u, pid) then
			local upos = Entity.GetAbsOrigin(u)
			local units = fight.enemies(u, upos, 1200)
			local f = focus
			if f and (Entity.GetAbsOrigin(f) - upos):Length2D() > 1600 then f = nil end
			if not f and #units > 0 then f = fight.nearest(upos.x, upos.y, units) end
			if f then
				local ctx = fight.context(u, units, f, TAG, false)
				local acted = false
				if ui.items:Get() then
					for _, item in ipairs(fight.items_in_order(u, function(name) return fight.ITEMS[name] ~= nil end)) do
						local spec = fight.item_spec(item)
						if spec and ALLY_EARLY[spec.role] and fight.use_item(item, ctx) then acted = true; break end
					end
				end
				if not acted then
					for _, ab in ipairs(fight.combo_order(u)) do
						if fight.cast_spell(ab, ctx) then acted = true; break end
					end
				end
				if not acted and ui.items:Get() then
					for _, item in ipairs(fight.items_in_order(u, function(name) return fight.ITEMS[name] ~= nil end)) do
						local spec = fight.item_spec(item)
						if spec and not ALLY_EARLY[spec.role] and fight.use_item(item, ctx) then acted = true; break end
					end
				end
			end
		end
	end
end
--#endregion

local function think(hero)
	if not Entity.IsAlive(hero) then
		set_task("dead")
		run.was_dead = true
		if ui.fight:Get() or ui.objectives:Get() then pick_revive(hero) end
		return
	end
	if run.was_dead then
		run.was_dead, run.revived, run.revive_cast, run.revive_step, run.revive_done_at = false, now(), nil, 0, nil
	end
	if ui.level:Get() and level_up(hero) then return end
	if fight.invoker_pick_aghanim then fight.invoker_pick_aghanim(hero) end
	if fight.busy(hero) then return end
	if ui.fight:Get() and fight.recall_chakram(hero, TAG, ext.enabled()) then
		log("recall chakram")
		return
	end
	if handle_dialog(hero) then return end
	-- Quiet DefeatBoss room watchdog: curtain already open, boss hasn't spawned, yet NOTHING got ordered
	-- for 4s (nav not built / every plate branch silently declined). Force one entry step.
	if Entity.IsAlive(hero) and not run.in_airlock and ui.fight:Get() and wants("DefeatBoss")
		and (now() - (run.last_order_t or 0)) > 4.0 and #fight.enemies(hero, Entity.GetAbsOrigin(hero), 3400) == 0 then
		local pos_w = Entity.GetAbsOrigin(hero)
		local step_w = spot.arena_center(hero, pos_w) or hint_spot(hero)
		if step_w and (step_w - pos_w):Length2D() > 120 then
			log("anti-afk watchdog: 4s without orders on a quiet boss room, stepping in")
			set_task("approach")
			walk_to(step_w, false)
		end
	end
	if run.in_airlock then
		run.safe, run.hold = nil, nil
		if hero_key(hero):lower():find("largo", 1, true) ~= nil and fight.largo_idle then
			fight.largo_idle(hero, TAG, ext.enabled())
		end
		if not airlock_step(hero) then set_task("idle") end
	else
		-- NOTE: no "safe circle" mini-dodger override here anymore — it fought Umbrella's real dodger
		-- on Cogliacci sawblade waves (mod confirms sawblades work fine with Dodger only).
		stage_step(hero)
	end
end

local function combo_held()
	return false
end

-- Dota un-minimizes itself on match found / ready check / hero pick / unpause. These ConVars
-- control that; while Self-Play is enabled we pin them to 0 so a minimized window stays minimized.
local WINDOW_ACTIVATE_CVARS = {
	"dota_activate_window_on_match_found",
	"dota_activate_window_on_ready_check",
	"dota_activate_window_on_hero_picking_start",
	"dota_activate_window_on_unpause",
}
local window_saved, window_disabled = nil, false

local function set_window_activation(disable)
	if window_disabled == disable then return end
	window_disabled = disable
	if disable then
		window_saved = window_saved or {}
		for _, name in ipairs(WINDOW_ACTIVATE_CVARS) do
			local ok_f, cv = pcall(function() return ConVar and ConVar.Find and ConVar.Find(name) end)
			cv = ok_f and cv or nil
			if cv then
				if window_saved[name] == nil then
					local ok, v = pcall(ConVar.GetInt, cv)
					window_saved[name] = ok and v or 1
				end
				pcall(ConVar.SetInt, cv, 0)
			else
				pcall(Engine.ExecuteCommand, name .. " 0")
			end
		end
	else
		for _, name in ipairs(WINDOW_ACTIVATE_CVARS) do
			local v = window_saved and window_saved[name]
			if v ~= nil then
				local ok_f, cv = pcall(function() return ConVar and ConVar.Find and ConVar.Find(name) end)
				cv = ok_f and cv or nil
				if cv then
					pcall(ConVar.SetInt, cv, v)
				else
					pcall(Engine.ExecuteCommand, string.format("%s %d", name, v))
				end
			end
		end
		window_saved = nil
	end
end

local function apply_window_setting()
	local want = ui.enable and ui.enable:Get() and (ui.keep_min == nil or ui.keep_min:Get())
	set_window_activation(want == true)
end

-- Called both in-game AND on the main menu (unlike OnUpdate which only runs inside a match!)
function selfplay.OnUpdateEx()
	apply_window_setting()
	ext.tick_session()
end

local function selfplay_on_update_body()
	if not ui.enable:Get() then
		run._ui_en = false
		run.on, run.armed = false, false
		ext.leave_countdown_at = nil
		set_task("off")
		return
	end
	run._ui_en = true
	-- switching it on starts it; the key pauses and resumes
	if not run.armed then run.on, run.armed = true, true end
	if ui.key:IsPressed() then
		run.on = not run.on
		if not run.on and (ext.leave_countdown_at or ext.sess_safe) then
			ext.leave_countdown_at = nil
			ext.sess_safe = false
			ext.sess_want_leave = false
			Log.Write("[SelfPlay] Авто-выход отменён пользователем (пауза).")
		end
	end
	if not run.on or not in_mode() then
		set_task("off")
		return
	end
	-- Post-game teardown: never issue unit/hero orders while the client is
	-- dismantling the match (a common source of native client.dll crashes).
	local ok_st, state = pcall(GameRules.GetGameState)
	if ok_st and (state == STATE_POST_GAME or state == STATE_DISCONNECT) then
		set_task("off")
		return
	end
	local hero = Heroes.GetLocal()
	if not hero then return end
	local t = now()
	-- Frame-accurate rhythm beat strummer for Largo (runs before 0.1s think throttle so beats hit within ±16ms!)
	local hidx = Entity.GetIndex(hero)
	run._hero_idx = hidx
	if run._is_largo_idx ~= hidx then
		run._is_largo_idx = hidx
		local hkl = hero_key(hero):lower()
		run._is_largo = hkl:find("largo", 1, true) ~= nil
		run._is_invoker = hkl:find("invoker", 1, true) ~= nil
		run._is_bex = hkl:find("bex", 1, true) ~= nil
	end
	if Entity.IsAlive(hero) and not combo_held() then
		if run._is_largo and fight.largo_beat_tick then
			fight.largo_beat_tick(hero, TAG, ext.enabled())
		elseif run._is_invoker and fight.invoker_fast_tick then
			fight.invoker_fast_tick(hero, TAG, ext.enabled())
		elseif run._is_bex and fight.bex_check_shriek_stop and NPC.IsChannellingAbility(hero) then
			local pos_b = Entity.GetAbsOrigin(hero)
			fight.bex_check_shriek_stop(hero, fight.enemies(hero, pos_b, 1050), TAG, ext.enabled(), shared.danger_at)
		end
	end
	if t < run.next_think then return end
	run.next_think = t + 0.1
	run._ui_debug = ui.debug:Get()
	run._ui_side_or_obj = ui.sideshows:Get() or ui.objectives:Get()
	run._ui_spot = (ui.spotlight and ui.spotlight:Get()) == true
	if combo_held() then
		set_task("paused")
		return
	end
	if ext.check_auto_leave(hero, t) then return end
	read_hud()
	-- State heartbeat: makes a stuck state visible in the log (task names from the status bar).
	if ui.debug:Get() and (not run.dbg_state_at or t - run.dbg_state_at >= 5) then
		run.dbg_state_at = t
		local objs = {}
		for k, v in pairs(run.objectives) do objs[#objs + 1] = k .. (v and "+" or "-") end
		table.sort(objs)
		Log.Write(string.format("[State] task=%s detail=%s on=%s hp=%.0f%% dodge=%.1f enc=%s airlock=%s objs=%s",
			tostring(run.task), tostring(run.detail), tostring(run.on),
			(Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))) * 100,
			(shared.dodge_until or 0) - t, tostring(run.encounter), tostring(run.in_airlock),
			table.concat(objs, ",")))
	end
	survey_optional(hero)
	if Entity.IsAlive(hero) then spot.scan(hero, t) else spot.active, spot.aim, spot.best = false, nil, nil end
	if ext.enabled() then ext.tick(hero, t) end
	if ui.debug:Get() and t >= (run.next_beat or 0) and Entity.IsAlive(hero) then
		run.next_beat = t + 1
		local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
		local near = fight.enemies(hero, Entity.GetAbsOrigin(hero), 650)
		local exit = exit_spot(hero)
		log("beat", string.format("hp %.0f%% (%d) crowd %.1f limit %.1f lvl %d left %s exit %s", hp * 100, math.floor(Entity.GetHealth(hero) or 0),
			crowd_weight(hero, near, 650), engage_limit(hero, hp), math.floor(NPC.GetCurrentLevel(hero) or 0), tostring(phase_left()),
			exit and string.format("%.0f at %.0f,%.0f me %.0f,%.0f", (exit - Entity.GetAbsOrigin(hero)):Length2D(), exit.x, exit.y,
				Entity.GetAbsOrigin(hero).x, Entity.GetAbsOrigin(hero).y) or "-"))
		log("combat", string.format("think %.1fms swings %d xp %.0f ", run.think_ms or 0, run.attacks or 0, Hero.GetCurrentXP(hero)) .. (run.dbg or ""))
		run.think_ms, run.dbg, run.attacks = 0, nil, 0
		if run.hurt then
			local rows = {}
			for k, v in pairs(run.hurt) do rows[#rows + 1] = {k, v} end
			table.sort(rows, function(a, b) return a[2] > b[2] end)
			local parts = {}
			for i = 1, math.min(4, #rows) do parts[i] = string.format("%s %.0f", rows[i][1], rows[i][2]) end
			log("hurt", table.concat(parts, ", "))
			run.hurt = nil
		end
	end
	if ui.debug:Get() then
		local seen = {}
		for kind, done in pairs(run.objectives) do seen[#seen + 1] = kind .. (done and "+" or "-") end
		table.sort(seen)
		local key = table.concat(seen, " ") .. (run.in_airlock and " [airlock]" or "")
		if key ~= run.last_objectives then
			run.last_objectives = key
			log("objectives", key)
		end
	end
	if t < run.next_order then return end
	-- the Dodger is stepping out of something: our orders would walk it back in.
	-- Exception: if Puppet King's spotlight is far away and Umbrella is NOT moving us toward it,
	-- our mini-dodger steps in so the hero doesn't get stranded in the dark.
	if (shared.dodge_until or 0) > t + 2.5 then shared.dodge_until = t + 2.5 end
	-- Never pause for Umbrella Dodger while backstage between waves or inside a shop/NPC dialog
	if t < (shared.dodge_until or 0) and ext.reason ~= "manual" and ext.safe_no_dodge(t) then
		ext.clear_dodge()
	end
	if t < (shared.dodge_until or 0) then
		-- Anti-freeze guard inside dodge_ext: if Umbrella holds us stationary (>4.0s without moving >45u), break yield
		local broke_stuck = false
		if Entity.IsAlive(hero) and ext.reason ~= "manual" and not hero_restricted(hero) then
			local hpos = Entity.GetAbsOrigin(hero)
			if not ext.stuck_pos or (hpos - ext.stuck_pos):Length2D() > 45 then
				ext.stuck_pos = hpos
				ext.stuck_since = t
			elseif t - (ext.stuck_since or t) >= 4.0 then
				Log.Write("[SelfPlay] Сброс зависшей уступки доджеру Umbrella (герой стоял >4с).")
				ext.clear_dodge()
				ext.ignore_until = t + 2.0
				broke_stuck = true
			end
		else
			ext.stuck_pos = nil
		end
		if not broke_stuck then
			-- Right on the doorstep of the OPEN exit gate: slip inside instead of dodging sideways forever
			local rush_door = false
			if Entity.IsAlive(hero) and not run.in_airlock and ext.reason ~= "manual"
				and ui.objectives:Get() and backstage_open() and run.backstage_since then
				-- FINALE phase 3 (last seconds of the clock): never yield — the door is closer than death
				if run.finale_commit_until and t < run.finale_commit_until then rush_door = true end
				local door = run.arrow or exit_spot(hero)
				if door then
					local hpos = Entity.GetAbsOrigin(hero)
					local d_door = (door - hpos):Length2D()
					local dang = shared.danger_at and (shared.danger_at(hpos.x, hpos.y) or 0) or 0
					if d_door <= 440 and hp_frac(hero) > 0.34 and dang <= 1.2 then
						rush_door = true
					end
				end
			end
			if not rush_door then
				local dtask = ext.enabled() and (ext.reason == "manual" and "dodge_manual" or "dodge_ext") or "dodge"
				if run.task ~= dtask then log("yield to dodger", dtask) end
				run.last_move = nil
				set_task(dtask)
				-- instant spells/items + quick caster spells when not standing inside danger
				if ui.fight:Get() and t >= (run.next_dodge_cast or 0) then
					run.next_dodge_cast = t + 0.22
					dodge_cast(hero)
				end
				return
			end
		end
	else
		ext.stuck_pos = nil
	end
	local c0 = os.clock()
	if t >= (run.next_ground or 0) then
		run.next_ground = t + 0.3
		mark_ground(hero)
	end
	pets_step(hero)
	ally_heroes_step(hero)
	think(hero)
	-- Keep auto-leave countdown visible in the status bar while still ticking safely
	if ext.leave_countdown_at then
		set_task("leaving", math.max(1, math.ceil(ext.leave_countdown_at - t)))
	end
	-- Anti-freeze watchdog: if alive and unexpectedly idle/stationary for >6.5s outside valid waits
	-- (standing ready on a plate, shopping, mystery box, stunned, spotlight safe zone, holding exit),
	-- flush stuck caches and nudge toward the active room/teammate so Self-Play never silently stalls.
	local enc_now = (run.encounter or ""):lower()
	if Entity.IsAlive(hero) and not hero_restricted(hero) and not run.dialog
		and not sready.has_ready_mod(hero)
		and not NPC.HasModifier(hero, "modifier_dark_carnival_mystery_box_in_box")
		and not __hero_channel_like(hero)
		and not (run.task == "sideshow" and (run.detail == "mystery shuffle" or run.detail == "mystery opening" or run.detail == "mystery done"))
		and not enc_now:find("tight_rope", 1, true) and not enc_now:find("rope", 1, true)
		and run.task ~= "hold" and run.task ~= "spotlight_in" and run.task ~= "dodge_manual" and run.task ~= "dodge_ext" then
		local hpos = Entity.GetAbsOrigin(hero)
		local moving = NPC.IsRunning(hero) or fight.busy(hero)
			or ((run.task == "fight" or run.task == "optional") and ((run.attacks or 0) > 0 or NPC.IsAttacking(hero)))
		local wd = run.wd
		if moving or not wd or (hpos - wd.pos):Length2D() > 55 then
			run.wd = {pos = hpos, since = t, nudged = 0}
		elseif t - wd.since > 6.5 and t - (wd.last_reset or 0) > 6.0 then
			wd.last_reset = t
			wd.nudged = (wd.nudged or 0) + 1
			ext.clear_dodge()
			run.last_move, run.path, run.mv, run.progress = nil, nil, nil, nil
			run.plate_spot, run.plate_arrived = nil, nil
			run.plate_direct_until = t + 4.5
			run.walk_direct = nil
			run.explore_pt, run.explore_next, run.explore_steps, run.plate_settled, run.plate_recheck, run.plate_ready_cnt = nil, nil, 0, nil, nil, 0
			sready.cur, sready.arrived = nil, nil
			if side.globe then
				side.globe.tgt, side.globe.explore_pt, side.globe.mount_id, side.globe.mount_since = nil, nil, nil, nil
			end
			run.next_order = 0
			if ui.debug:Get() or wd.nudged == 1 then
				Log.Write(string.format("[SelfPlay] Watchdog: сброс застревания (task=%s, airlock=%s, enc=%s)",
					tostring(run.task), tostring(run.in_airlock), tostring(run.encounter)))
			end
			-- If truly idle with no action taken, walk toward the nearest living teammate (>320u away)
			if run.task == "idle" or ((run.task == "plate" or run.task == "plate_go") and wd.nudged >= 2) then
				local _, rpeers, team_c = plates.ally_info(hero)
				local dest = (rpeers[1] and rpeers[1].pos) or team_c or run.arrow
				if dest and (dest - hpos):Length2D() > 260 then
					move_to(dest, false)
				end
			end
		end
	else
		run.wd = nil
	end
	local spent = (os.clock() - c0) * 1000
	if spent > (run.think_ms or 0) then run.think_ms = spent end
end

function selfplay.OnUpdate()
	local ok, err = pcall(selfplay_on_update_body)
	if not ok then
		local key = tostring(err)
		run.err_seen = run.err_seen or {}
		if not run.err_seen[key] then
			run.err_seen[key] = true
			log("OnUpdate error (suppressed after first):", key)
	end
	end
end

function selfplay.OnPrepareUnitOrders(data)
	ext.on_order("prep", data)
	return true
end

function selfplay.OnUnitOrderAdded(data)
	ext.on_order("added", data)
end

function selfplay.OnParticleCreate(data)
	if not run._ui_en or not run._in_mode_v then return end
	if run._is_largo and fight.largo_on_particle then fight.largo_on_particle(data) end
	local raw_nm = data and (data.fullName or data.name)
	if not raw_nm or raw_nm == "" then return end
	if run._ui_side_or_obj then
		local enc = run.encounter or ""
		if run.in_airlock or enc:find("^bonus_") or raw_nm:find("globe", 1, true) or raw_nm:find("Globe", 1, true) then
			side.on_particle_create(data)
		end
	end
	if run.on and run._ui_spot then
		local fn = data.fullName
		if fn and (fn:find("cogliacci_spotlight", 1, true) or fn:find("Cogliacci", 1, true)) then
			spot.on_particle_create(data)
		end
	end
end

function selfplay.OnParticleUpdate(data)
	if not run._ui_en or not run._in_mode_v then return end
	if next(side.hazards) or next(side.rewards) or next(side.pads)
		or (side.globe and side.globe.fx_spots and next(side.globe.fx_spots)) then
		side.on_particle_update(data)
	end
	if run._ui_spot and next(spot.particles) then
		spot.on_particle_update(data)
	end
end

selfplay.OnParticleUpdateFallback = selfplay.OnParticleUpdate

function selfplay.OnParticleUpdateEntity(data)
	if not run._ui_en or not run._in_mode_v then return end
	if next(side.rewards) or next(side.hazards)
		or (side.globe and side.globe.fx_spots and next(side.globe.fx_spots)) then
		side.on_particle_update_ent(data)
	end
end

function selfplay.OnEntityCreate(entity)
	if fight.invalidate_world then fight.invalidate_world(entity) end
end

function selfplay.OnEntityDestroy(entity)
	if fight.invalidate_world then fight.invalidate_world(entity) end
	if next(side.rewards) or next(side.hazards)
		or (side.globe and side.globe.fx_spots and next(side.globe.fx_spots)) then
		side.on_entity_destroy(entity)
	end
end

function selfplay.OnParticleDestroy(data)
	if not run._ui_en or not run._in_mode_v then return end
	if next(side.hazards) or next(side.rewards) or next(side.pads)
		or (side.globe and side.globe.fx_spots and next(side.globe.fx_spots)) then
		side.on_particle_destroy(data)
	end
	if run._ui_spot and next(spot.particles) then
		spot.on_particle_destroy(data)
	end
end

function selfplay.OnDraw()
	local in_m = in_mode()
	local tc = os.clock()
	if tc >= (ext._cam_next or 0) then
		ext._cam_next = tc + 0.10
		ext.update_camera(in_m and Heroes.GetLocal() or nil)
	end
	if not in_m or not ui.enable:Get() or not ui.status:Get() then return end
	local dc = run._draw_c
	local warn = run.on and ext.umb_warn(now())
	local tone = not run.on and 0 or ((warn or run.task == "leaving") and 2 or 1)
	if not dc or dc.task ~= run.task or dc.detail ~= run.detail or dc.on ~= run.on or dc.warn ~= warn or tc >= dc.style_t then
		local state = S.state[run.task] or run.task
		if run.detail then
			local ok_f, fmt = pcall(string.format, state, run.detail)
			if ok_f and fmt then state = fmt end
		end
		local text = DC_VERSION .. " · " .. (run.on and state or S.state.off) .. (warn and S.umb_off_warn or "")
		local size = Render.TextSize(font, 13, text)
		local screen = Render.ScreenSize()
		local dot_w, pad_x, pad_y = 13, 11, 5
		local box_w = size.x + dot_w + pad_x * 2
		local bx = math.floor(screen.x * 0.5 - box_w * 0.5)
		local by = 90
		local bg = Menu.Style("additional_background")
		local accent = Menu.Style("primary")
		local col = tone == 0 and Color(155, 160, 170, 235)
			or (tone == 2 and Color(255, 185, 70, 255) or Color(235, 238, 245, 245))
		local dot_col = tone == 0 and Color(120, 125, 135, 220)
			or (tone == 2 and Color(255, 185, 70, 255) or accent)
		dc = {
			task = run.task, detail = run.detail, on = run.on, warn = warn, style_t = tc + 0.5,
			text = text,
			p0 = Vec2(bx, by), p1 = Vec2(bx + box_w, by + size.y + pad_y * 2),
			dot_p = Vec2(bx + pad_x + 3.5, by + pad_y + size.y * 0.5),
			txt_p = Vec2(bx + pad_x + dot_w, by + pad_y - 0.5),
			bg_col = Color(bg.r, bg.g, bg.b, 210),
			br_col = Color(dot_col.r, dot_col.g, dot_col.b, 95),
			dot_col = dot_col, col = col,
		}
		run._draw_c = dc
	end
	Render.FilledRect(dc.p0, dc.p1, dc.bg_col, 6, Enum.DrawFlags.RoundCornersAll)
	Render.Rect(dc.p0, dc.p1, dc.br_col, 6, Enum.DrawFlags.RoundCornersAll, 1.0)
	Render.FilledCircle(dc.dot_p, 3.2, dc.dot_col)
	Render.Text(font, 13, dc.text, dc.txt_p, dc.col)
end

function selfplay.OnGameEnd()
	run._in_mode_t, run._is_largo_idx, run._is_largo, run._is_invoker, run._is_bex, run._draw_c = nil, nil, nil, nil, nil, nil
	run._hero_idx, run._ui_en, run._ui_debug, run._ui_side_or_obj, run._ui_spot = nil, nil, nil, nil, nil
	run._map_tree_chunks, run.tree_cache, run.gnav_fast, run.pickup_meta = nil, nil, nil, nil
	run._unit_stat_c, run._obj_hud_next = nil, nil
	__reset_pchan()
	run.on, run.armed = false, false
	pets.last, pets.pid, pets.pid_at, pets.next = {}, nil, 0, 0
	run.arrow, run.hints, run.dialog, run.talked, run.visits, run.talk_retries, run.talk_watch, run.airlock = nil, {}, nil, {}, {}, {}, nil, nil
	run.shop_finishes, run.shop_closed, run.talk_direct_until, run.walk_direct = {}, nil, nil, nil
	run.airlock_at, run.last_dialog_end, run.backstage_since, run.plate_direct_until = nil, nil, nil, nil
	run.backstage_open, run.timed_stage, run.ten_left, run.stage_start_at, run.stage_start_pos = false, nil, nil, nil, nil
	run.airlock_entry, run.entry_airlocks, run.old_npcs, run.old_airlocks, run.bad_airlocks = nil, {}, {}, {}, {}
	run.old_npc_pts, run.old_al_pts, run.old_plate_pts, run.bad_airlock_npcs, run.cur_airlock_seen = {}, {}, {}, {}, {npcs = {}, als = {}}
	run.nav_cache, run.nav_cache_n, run.path_ok_cache, run.ent_cache, run.walk_detour, run.walk_osc = nil, 0, nil, nil, nil, nil
	run.had_boss_obj, run.had_survive_obj, run.boss_killed, run.backstage_event = false, false, false, false
	run.boss_room = false
	run.gate_hold_since = nil
	run.gate_leave, run.leave_team_since, run.leave_clear_since = nil, nil, nil
	run.gate_open_at = nil
	run.gate_hold_until, run.gate_exit_goal = nil, nil
	run.escort_vip, run.escort_since, run.escort_rocks, run.escort_watch, run.escort_roam = nil, nil, nil, nil, nil
	run.approach_watch, run.explore_pt, run.explore_next, run.last_al_pos, run.next_al_track = nil, nil, nil, nil, nil
	run.barrier_cache, run.barrier_locked, run.barrier_tgt, run.in_vestibule, run.exit_commit_until, run.cap_peel_until = nil, nil, nil, nil, nil, nil
	run.plate_unmet_since, run.shop_click_at = nil, nil
	run.explore_steps, run.plate_settled, run.plate_recheck, run.plate_ready_cnt = 0, nil, nil, 0
	run.revive_cast, run.revive_step, run.revive_at, run.revive_done_at, run.next_fast_dodge_cast = nil, 0, nil, nil, nil
	run.next_order, run.next_pickup_scan, run.hazard_hold = 0, 0, nil
	run.crystal_click_t, run.crystal_yield_until, run.had_crystal_at = nil, nil, nil
	run.channel_wait, run.nav_stick, run.nav_far_log, run.skirt, run.door_hyst = nil, nil, nil, nil, nil
	run.rush_commit_until, run.rush_blk_at, run.exit_min_dist, run.finale_commit_until = nil, nil, nil, nil
	run.exit_push, run.exit_push_ban, run.boss_walk_next, run.combat_since, run.revived = nil, nil, nil, nil, nil
	run.mv, run.stuck_dirs, run.last_move, run.swing, run.anim, run.spot = nil, nil, nil, nil, nil, nil
	shared.dodge_until, shared.kiting_until, shared.goal = 0, 0, nil
	Config.WriteString("dc_shared", "shop_done", "")
	run.wall_cells, run.walls, run.path, run.progress, run.hold_override, run.goal_stuck, run.safe, run.hold = nil, nil, nil, nil, nil, nil, nil, nil
	run.exit_cache, run.exit_last, run.wall_reset_at, run.bad_targets, run.wd = nil, nil, nil, nil, nil
	run.plate_avoid, run.plate_entered_at, run.plate_overlap_since, run.plate_peer_t = nil, nil, nil, nil
	ext.last_ds_all, ext.cb_dodger_next, ext.sess_reconn_tries, ext._cam_next = 0, 0, 0, nil
	shared.in_airlock = nil
	if STATS and STATS.check_version then STATS.check_version(false) end
	shared.shop_entindex = nil
	side.reset_fx()
	spot.reset()
	sready.reset("")
	ext.reset()
	ext.release_camera()
	fight.forget()
end

function selfplay.OnPreReload()
	ext.release_camera()
end
--#endregion
return selfplay
end
