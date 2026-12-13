-- Text and menu for Self-Play (extracted from selfplay.lua).
return function(env, shared, PAGES)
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
		items = "Use Items", items_tip = "Activates combat and heal items. BKB/Manta are left to the Dodger while it runs; without it the bot presses them itself.",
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
		items = "Предметы", items_tip = "Нажимает боевые и хил-предметы. BKB и Manta отдаёт доджеру, пока тот работает; без него жмёт сам.",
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
	return {S = S, ui = ui, font = font}
end
