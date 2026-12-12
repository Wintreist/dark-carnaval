-- Extracted from dark_carnival.lua: module autoplay
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version
-- Act 2 hero select, Ready Up, Strange Exchange upgrades, and fast post-game disconnect.
-- (Match search itself is handled by Umbrella's built-in Auto-Search.)
local autoplay = {}

local ok_pb, protobuf = pcall(__require, "protobuf")
if not ok_pb then protobuf = nil end
local ok_js, JSON_MOD = pcall(__require, "assets.JSON")
if not ok_js then JSON_MOD = JSON end
local PAGES = __require("assets.menu")
local STATS = __require("assets.stats")
local ACH = __require("assets.ach")
local shared = __require("assets.shared")

--#region Text
local TEXT = {
	en = {
		pick = "Hero Select", auto_pick = "Auto Pick", ready = "Auto Ready",
		pick_tip = "Picks the first available unlocked hero from the list below.",
		ready_tip = "Clicks Ready once your hero is locked and upgrades are applied.",
		heroes = "Hero Priority", heroes_tip = "Checked heroes are picked strictly from top to bottom.",
		farm_tickets = "Farm Scarce Tickets",
		farm_tickets_tip = "Picks the checked hero whose event tickets you have the fewest of. Uses ticket counts from the GC.\nWhen fresh Cogs info arrives, buys this hero's unlock first (if it is locked).",
		tokens = {
			[1] = {"The Fool", "The Magician", "The High Priestess", "The Devil", "The Emperor", "The Lovers", "Strength", "The Hermit", "The Star", "Wheel of Fortune", "Death"},
			[2] = {"The Empress", "The Hierophant", "The Chariot", "Justice", "The Hanged Man", "Temperance", "The Tower", "The Moon", "The Sun", "Judgement", "The World"},
		},
		upgrades = "Upgrades", apply = "Auto-Spend Points",
		apply_tip = "Applies the best upgrade path for the picked hero.",
		buy_points = "Buy Points (Cogs)", buy_tip = "Spends Cogs on extra points. Cannot be refunded.",
		unlock = "Unlock Heroes (Cogs)", unlock_tip = "On fresh Cogs info, unlocks the best locked hero: the Farm Scarce Tickets target first, otherwise the next locked hero in the event roster (100 Cogs).",
		build = "Preset", build_modes = {"Auto", "Caster", "Right-Click"},
		apply_now = "Apply Now",
		status_points = "points: %d · cogs: %d",
	},
	ru = {
		pick = "Выбор героя", auto_pick = "Авто-пик", ready = "Авто-готовность",
		pick_tip = "Берёт первого свободного открытого героя из списка ниже.",
		ready_tip = "Нажимает «Готов» после выбора героя и прокачки дерева.",
		heroes = "Список героев", heroes_tip = "Выбирает отмеченных героев строго сверху вниз.",
		farm_tickets = "Фармить дефицитные билеты",
		farm_tickets_tip = "Из отмеченных героев выбирает того, кто даёт самые дефицитные билеты события. Данные берутся из GC.\nПри обновлении шестерёнок сначала покупает открытие этого героя (если он закрыт).",
		tokens = {
			[1] = {"Шут", "Маг", "Верховная жрица", "Дьявол", "Император", "Влюблённые", "Сила", "Отшельник", "Звезда", "Колесо фортуны", "Смерть"},
			[2] = {"Императрица", "Верховный жрец", "Колесница", "Правосудие", "Повешенный", "Умеренность", "Башня", "Луна", "Солнце", "Суд", "Мир"},
		},
		upgrades = "Дерево улучшений", apply = "Тратить очки",
		apply_tip = "Автоматически распределяет очки улучшений под выбранного героя.",
		buy_points = "Покупать очки", buy_tip = "Тратит шестерёнки на очки улучшений. Не возвращаются.",
		unlock = "Открывать героев", unlock_tip = "При обновлении шестерёнок открывает лучшего закрытого героя: сначала цель фарма билетов, иначе следующего закрытого из списка ивента (100 шестерёнок).",
		build = "Стиль", build_modes = {"Авто", "Маг", "Физ. урон"},
		apply_now = "Применить сейчас",
		status_points = "очки: %d · шестерёнки: %d",
	},
}

local language_setting = Menu.Find("SettingsHidden", "", "", "", "Main", "Language")
local language_name = language_setting and language_setting:List()[language_setting:Get() + 1]
local language_code = language_name and language_name:match("%a+")
local S = TEXT[language_code] or TEXT.en
--#endregion

--#region Menu
local function group(name, title)
	local g = PAGES.group(PAGES.pick, name)
	g:ForceLocalization(title)
	return g
end

local ui = {}
local pick_group = group("Hero Select", S.pick)
ui.auto_pick = pick_group:Find("Auto Pick") or pick_group:Switch("Auto Pick", true, "\u{f007}")
ui.auto_pick:ForceLocalization(S.auto_pick)
ui.auto_pick:ToolTip(S.pick_tip)
do
	-- Hide legacy Hero Order combo if reloading over v17 without restarting Dota
	local old_ord = pick_group:Find("Hero Order")
	if old_ord and old_ord.Visible then pcall(old_ord.Visible, old_ord, false) end
end
ui.ready = pick_group:Find("Ready Up") or pick_group:Switch("Ready Up", true, "\u{f00c}")
ui.ready:ForceLocalization(S.ready)
ui.ready:ToolTip(S.ready_tip)

-- Above the hero list: farm the tickets you own the fewest of.
ui.farm_tickets = pick_group:Find("Farm Scarce Tickets") or pick_group:Switch("Farm Scarce Tickets", false, "\u{f145}")
ui.farm_tickets:ForceLocalization(S.farm_tickets)
ui.farm_tickets:ToolTip(S.farm_tickets_tip)

local upgrade_group = group("Upgrades", S.upgrades)
ui.apply = upgrade_group:Find("Spend Upgrade Points") or upgrade_group:Switch("Spend Upgrade Points", true, "\u{f062}")
ui.apply:ForceLocalization(S.apply)
ui.apply:ToolTip(S.apply_tip)
ui.build = upgrade_group:Find("Build") or upgrade_group:Combo("Build", S.build_modes, 0)
ui.build:Icon("\u{f0ad}")
ui.build:ForceLocalization(S.build)
ui.buy_points = upgrade_group:Find("Buy Points With Cogs") or upgrade_group:Switch("Buy Points With Cogs", false, "\u{f013}")
ui.buy_points:ForceLocalization(S.buy_points)
ui.buy_points:ToolTip(S.buy_tip)
ui.unlock = upgrade_group:Find("Unlock Heroes With Cogs") or upgrade_group:Switch("Unlock Heroes With Cogs", false, "\u{f09c}")
ui.unlock:ForceLocalization(S.unlock)
ui.unlock:ToolTip(S.unlock_tip)
ui.apply_now = upgrade_group:Find("Apply Now") or upgrade_group:Button("Apply Now", function() end)
ui.apply_now:ForceLocalization(S.apply_now)

--#endregion

--#region Data
local EVENT_ID = 54
local ACTION_LEVEL, ACTION_COGS_IN, ACTION_COGS_OUT = 12000, 9000, 9001
local LEVEL_MAX, LEVEL_BASE, LEVEL_STEP, UNLOCK_COST = 80, 20, 2, 100

local MSG = {
	points = 7387, points_reply = 7388,
	buy_level = 9131, buy_level_reply = 9132,
	save = 9133, save_reply = 9134,
	unlock = 9139, unlock_reply = 9140,
	ow_get = 8944, ow_get_reply = 8945,
}

local BLESSINGS = {
	primary_stat_1 = {id = 48, cost = 1}, primary_stat_2 = {id = 49, cost = 1}, all_stat_1 = {id = 112, cost = 1},
	starting_augment_1 = {id = 19, cost = 3}, primary_stat_3 = {id = 93, cost = 2}, starting_augment_2 = {id = 20, cost = 2},
	all_stat_2 = {id = 129, cost = 2}, starting_augment_3 = {id = 21, cost = 6},
	health_per_level_1 = {id = 29, cost = 1}, mana_per_level_1 = {id = 32, cost = 1}, potion_recovery_1 = {id = 34, cost = 1},
	starting_life_1 = {id = 41, cost = 3}, potion_recovery_2 = {id = 35, cost = 2}, mana_per_level_2 = {id = 33, cost = 2},
	health_per_level_2 = {id = 30, cost = 2}, max_life_1 = {id = 46, cost = 6},
	attack_damage_1 = {id = 121, cost = 1}, attack_speed_1 = {id = 51, cost = 1}, attack_damage_2 = {id = 122, cost = 1},
	attack_range_1 = {id = 54, cost = 3}, attack_speed_2 = {id = 52, cost = 2}, attack_damage_3 = {id = 123, cost = 2},
	attack_speed_pct_1 = {id = 96, cost = 2}, lifesteal_1 = {id = 62, cost = 6},
	cast_range_1 = {id = 58, cost = 1}, spell_amp_1 = {id = 60, cost = 1}, cast_range_2 = {id = 59, cost = 1},
	cooldown_1 = {id = 108, cost = 3}, spell_amp_2 = {id = 61, cost = 2}, aoe_bonus_1 = {id = 56, cost = 4},
	spell_amp_3 = {id = 100, cost = 2}, spell_lifesteal_1 = {id = 64, cost = 6},
	magic_resistance_1 = {id = 125, cost = 1}, movement_speed_1 = {id = 42, cost = 1}, armor_1 = {id = 124, cost = 1},
	evasion_1 = {id = 126, cost = 3}, movement_speed_2 = {id = 43, cost = 2}, magic_resistance_2 = {id = 127, cost = 2},
	movement_speed_3 = {id = 92, cost = 2}, movement_speed_pct_1 = {id = 44, cost = 6},
	starting_gold_1 = {id = 7, cost = 1}, shop_reroll_cost_1 = {id = 11, cost = 1}, starting_gold_2 = {id = 8, cost = 1},
	lto_slot_1 = {id = 23, cost = 3}, free_reroll_2 = {id = 12, cost = 2}, starting_gold_3 = {id = 9, cost = 2},
	free_reroll_3 = {id = 111, cost = 2}, shop_slot_1 = {id = 22, cost = 6},
}

local PLANS = {
	caster = {
		"health_per_level_1", "mana_per_level_1", "potion_recovery_1", "starting_life_1",
		"primary_stat_1", "primary_stat_2", "all_stat_1", "starting_augment_1",
		"cast_range_1", "spell_amp_1", "cast_range_2", "cooldown_1",
		"starting_gold_1", "shop_reroll_cost_1", "starting_gold_2", "lto_slot_1",
		"potion_recovery_2", "mana_per_level_2", "health_per_level_2", "max_life_1",
		"primary_stat_3", "starting_augment_2", "all_stat_2", "starting_augment_3",
		"spell_amp_2", "aoe_bonus_1", "spell_amp_3", "spell_lifesteal_1",
		"free_reroll_2", "starting_gold_3", "free_reroll_3", "shop_slot_1",
		"magic_resistance_1", "movement_speed_1", "armor_1", "evasion_1",
	},
	attacker = {
		"health_per_level_1", "mana_per_level_1", "potion_recovery_1", "starting_life_1",
		"primary_stat_1", "primary_stat_2", "all_stat_1", "starting_augment_1",
		"attack_damage_1", "attack_speed_1", "attack_damage_2", "attack_range_1",
		"starting_gold_1", "shop_reroll_cost_1", "starting_gold_2", "lto_slot_1",
		"potion_recovery_2", "mana_per_level_2", "health_per_level_2", "max_life_1",
		"primary_stat_3", "starting_augment_2", "all_stat_2", "starting_augment_3",
		"attack_speed_2", "attack_damage_3", "attack_speed_pct_1", "lifesteal_1",
		"free_reroll_2", "starting_gold_3", "free_reroll_3", "shop_slot_1",
		"magic_resistance_1", "movement_speed_1", "armor_1", "evasion_1", "movement_speed_2",
	},
}

-- Exact 1-to-1 row layout matching dc-build-brain/tools/aggregate.py UPGRADE_TREE (left-to-right prerequisite chains).
-- Only rows with verified GC node IDs in BLESSINGS are listed (never invent unverified IDs).
local BLESSING_ROWS = {
	power = {"primary_stat_1", "primary_stat_2", "all_stat_1", "starting_augment_1", "primary_stat_3", "starting_augment_2", "all_stat_2", "starting_augment_3"},
	resources = {"health_per_level_1", "mana_per_level_1", "potion_recovery_1", "starting_life_1", "potion_recovery_2", "mana_per_level_2", "health_per_level_2", "max_life_1"},
	attack = {"attack_damage_1", "attack_speed_1", "attack_damage_2", "attack_range_1", "attack_speed_2", "attack_damage_3", "attack_speed_pct_1", "lifesteal_1"},
	spells = {"cast_range_1", "spell_amp_1", "cast_range_2", "cooldown_1", "spell_amp_2", "aoe_bonus_1", "spell_amp_3", "spell_lifesteal_1"},
	survival = {"magic_resistance_1", "movement_speed_1", "armor_1", "evasion_1", "movement_speed_2", "magic_resistance_2", "movement_speed_3", "movement_speed_pct_1"},
	shop = {"starting_gold_1", "shop_reroll_cost_1", "starting_gold_2", "lto_slot_1", "free_reroll_2", "starting_gold_3", "free_reroll_3", "shop_slot_1"},
}

local HEROES = {
	gyrocopter = {id = 72, attacker = true},
	crystal_maiden = {id = 5},
	shredder = {id = 98},
	legion_commander = {id = 104, attacker = true},
	lina = {id = 25, attacker = true},
	axe = {id = 2, unlock = 12012, attacker = true},
	sniper = {id = 35, unlock = 12010, attacker = true},
	mirana = {id = 9, unlock = 12003, attacker = true},
	kunkka = {id = 23, attacker = true},
	dark_seer = {id = 55},
	hoodwink = {id = 123, attacker = true},
	troll_warlord = {id = 95, unlock = 12004, attacker = true},
	venomancer = {id = 40, unlock = 12007},
	snapfire = {id = 128, unlock = 12005, attacker = true},
	void_spirit = {id = 126, unlock = 12011},
	muerta = {id = 138, unlock = 12002, attacker = true},
	ursa = {id = 70, unlock = 12014, attacker = true},
	mars = {id = 129, unlock = 12022, attacker = true},
	windrunner = {id = 21, unlock = 12020, attacker = true},
	keeper_of_the_light = {id = 90, unlock = 12019},
	spirit_breaker = {id = 71, unlock = 12016, attacker = true},
	techies = {id = 105, unlock = 12006},
	marci = {id = 136, unlock = 12009, attacker = true},
	kez = {id = 145, unlock = 12001, attacker = true},
	dazzle = {id = 50, unlock = 12015},
	oracle = {id = 111, unlock = 12018},
	arc_warden = {id = 113, unlock = 12017, attacker = true},
	invoker = {id = 74, unlock = 12008},
	largo = {id = 155, unlock = 12013},
	-- Dark Carnival Act II roster = 31 heroes (8 free starters + Timbersaw free; Bex & Bogg free since 7.42b).
	-- Dawnbreaker (100 cogs, new in the 7.42b Act II Finale) has no GC id recorded yet:
	-- try_pick only — the selection command fails on a locked one and the bot moves on.
	bex = {id = 0},
	dawnbreaker = {id = 135, attacker = true},
}

local ORDER = {
	"axe", "largo", "shredder", "sniper", "gyrocopter", "crystal_maiden", "legion_commander", "lina", "troll_warlord",
	"mirana", "kunkka", "ursa", "mars", "windrunner", "dark_seer", "hoodwink", "venomancer", "snapfire",
	"void_spirit", "muerta", "keeper_of_the_light", "spirit_breaker", "techies", "marci", "kez",
	"dazzle", "oracle", "arc_warden", "invoker",
	"bex", "dawnbreaker",
}

-- Event season -> overworld id (from scripts/events/dark_carnival.eventdef / .vdata).
local SEASON_OVERWORLD = { [1] = 11, [2] = 12 }

-- Hero -> ticket token ids, extracted from darkcarnival_act1/act2.vdata (m_vecHeroRewards).
-- Index = event season. Sum of these tokens decides who to pick when farming scarce tickets.
local HERO_TICKETS = {
	[1] = {
		gyrocopter = {1, 7, 9}, -- TheFool, Strength, TheStar
		crystal_maiden = {2, 1, 1}, -- TheMagician, TheFool, TheFool
		shredder = {1, 10, 1}, -- TheFool, WheelOfFortune, TheFool
		legion_commander = {5, 5, 11}, -- TheEmperor, TheEmperor, Death
		lina = {2, 2, 4}, -- TheMagician, TheMagician, TheDevil
		axe = {8, 7, 7}, -- TheHermit, Strength, Strength
		sniper = {8, 8, 7}, -- TheHermit, TheHermit, Strength
		mirana = {9, 5, 6}, -- TheStar, TheEmperor, TheLovers
		kunkka = {7, 5, 5}, -- Strength, TheEmperor, TheEmperor
		dark_seer = {3, 3, 8}, -- TheHighPriestess, TheHighPriestess, TheHermit
		hoodwink = {1, 6, 2}, -- TheFool, TheLovers, TheMagician
		troll_warlord = {4, 5, 7}, -- TheDevil, TheEmperor, Strength
		venomancer = {11, 11, 10}, -- Death, Death, WheelOfFortune
		snapfire = {6, 9, 1}, -- TheLovers, TheStar, TheFool
		void_spirit = {8, 3, 3}, -- TheHermit, TheHighPriestess, TheHighPriestess
		muerta = {11, 11, 11}, -- Death, Death, Death
		ursa = {5, 9, 6}, -- TheEmperor, TheStar, TheLovers
		mars = {5, 7, 5}, -- TheEmperor, Strength, TheEmperor
		windrunner = {8, 7, 9}, -- TheHermit, Strength, TheStar
		keeper_of_the_light = {9, 9, 9}, -- TheStar, TheStar, TheStar
		spirit_breaker = {10, 7, 10}, -- WheelOfFortune, Strength, WheelOfFortune
		techies = {1, 1, 11}, -- TheFool, TheFool, Death
		marci = {8, 7, 7}, -- TheHermit, Strength, Strength
		kez = {7, 7, 5}, -- Strength, Strength, TheEmperor
		dazzle = {9, 6, 6}, -- TheStar, TheLovers, TheLovers
		oracle = {3, 3, 3}, -- TheHighPriestess, TheHighPriestess, TheHighPriestess
		arc_warden = {6, 9, 6}, -- TheLovers, TheStar, TheLovers
		invoker = {2, 2, 4}, -- TheMagician, TheMagician, TheDevil
		largo = {9, 3, 9}, -- TheStar, TheHighPriestess, TheStar
		bex = {9, 11, 6}, -- TheStar, Death, TheLovers
		dawnbreaker = {1, 7, 9}, -- TheFool, Strength, TheStar
	},
	[2] = {
		gyrocopter = {3, 9, 10}, -- TheChariot, TheSun, Judgement
		crystal_maiden = {1, 5, 6}, -- TheEmpress, TheHangedMan, Temperance
		shredder = {7, 8, 3}, -- TheTower, TheMoon, TheChariot
		legion_commander = {4, 4, 3}, -- Justice, Justice, TheChariot
		lina = {6, 7, 9}, -- Temperance, TheTower, TheSun
		axe = {10, 10, 3}, -- Judgement, Judgement, TheChariot
		sniper = {4, 4, 9}, -- Justice, Justice, TheSun
		mirana = {8, 8, 3}, -- TheMoon, TheMoon, TheChariot
		kunkka = {7, 10, 11}, -- TheTower, Judgement, TheWorld
		dark_seer = {2, 2, 11}, -- TheHierophant, TheHierophant, TheWorld
		hoodwink = {1, 5, 8}, -- TheEmpress, TheHangedMan, TheMoon
		troll_warlord = {3, 6, 7}, -- TheChariot, Temperance, TheTower
		venomancer = {1, 1, 6}, -- TheEmpress, TheEmpress, Temperance
		snapfire = {1, 1, 9}, -- TheEmpress, TheEmpress, TheSun
		void_spirit = {11, 6, 11}, -- TheWorld, Temperance, TheWorld
		muerta = {10, 10, 8}, -- Judgement, Judgement, TheMoon
		ursa = {1, 1, 3}, -- TheEmpress, TheEmpress, TheChariot
		mars = {3, 3, 4}, -- TheChariot, TheChariot, Justice
		windrunner = {9, 1, 3}, -- TheSun, TheEmpress, TheChariot
		keeper_of_the_light = {9, 9, 11}, -- TheSun, TheSun, TheWorld
		spirit_breaker = {3, 3, 3}, -- TheChariot, TheChariot, TheChariot
		techies = {7, 7, 9}, -- TheTower, TheTower, TheSun
		marci = {3, 9, 1}, -- TheChariot, TheSun, TheEmpress
		kez = {4, 3, 6}, -- Justice, TheChariot, Temperance
		dazzle = {2, 2, 10}, -- TheHierophant, TheHierophant, Judgement
		oracle = {2, 2, 11}, -- TheHierophant, TheHierophant, TheWorld
		arc_warden = {11, 11, 6}, -- TheWorld, TheWorld, Temperance
		invoker = {6, 6, 11}, -- Temperance, Temperance, TheWorld
		largo = {9, 6, 1}, -- TheSun, Temperance, TheEmpress
		bex = {8, 11, 10}, -- TheMoon, TheWorld, Judgement
		dawnbreaker = {9, 9, 10}, -- TheSun, TheSun, Judgement
	},
}

--#endregion

local GS = (Enum and Enum.GameState) or {}
local STATE_HERO_SELECTION = GS.DOTA_GAMERULES_STATE_HERO_SELECTION or 2
local STATE_STRATEGY = GS.DOTA_GAMERULES_STATE_STRATEGY_TIME or 3
local STATE_GAME_IN_PROGRESS = GS.DOTA_GAMERULES_STATE_GAME_IN_PROGRESS or 5
local STATE_POST_GAME = GS.DOTA_GAMERULES_STATE_POST_GAME or 6
local STATE_DISCONNECT = GS.DOTA_GAMERULES_STATE_DISCONNECT or 7

do
	local list = {}
	for _, name in ipairs(ORDER) do
		list[#list + 1] = {name, "panorama/images/heroes/icons/npc_dota_hero_" .. name .. "_png.vtex_c", true}
	end
	ui.heroes = pick_group:Find("Heroes") or pick_group:MultiSelect("Heroes", list, false)
	ui.heroes:Icon("\u{f0c0}")
	ui.heroes:ForceLocalization(S.heroes)
	ui.heroes:ToolTip(S.heroes_tip)
end

local gc = {
	account = nil, -- cached on first successful GC.GetSteamID lookup
	known = false,
	level = 0, cogs = 0,
	unlocked = {},
	pending = nil,
	pending_since = 0,
	saved = false,
	asked_at = -100,
	season = nil,
	need_points = false, -- unlock reply arrived: refresh cogs/unlocks before auto-pick
	need_unlock = false, -- fresh points reply: decide whether to buy a hero unlock
	unlock_info_at = 0,
	need_unlock_refresh = true, -- request fresh cogs/unlocks when the event menu is available
	last_unlock_name = nil,
	last_unlock_at = 0,
}

-- Ticket farming state (populated from the GC when the gear switch is on).
local tickets = {
	season = nil,          -- season the counts belong to
	counts = {},           -- token_id -> owned count
	ow = nil,              -- overworld the counts were read from
	requested_ow = nil,
	season_asked_at = -100,
	ow_asked_at = -100,
	fetched_at = 0,
	first_frame = true,
	need_ow = false,
	diag_done = false,
	retry_at = 0,
	retry_step = 0,
	deferred = false,      -- GC refresh postponed while the match tears down
	deferred_at = 0,       -- earliest time the postponed refresh may run
}

local pick = {tried = {}, current = nil, since = 0, done = false, ready_sent = false, ready_at = 0,
	selection_since = 0}
local post = {in_match_since = nil, saw_in_progress = false, end_seen_at = nil, next_dc = 0, tries = 0, next_ui_scan = 0}
-- Post-game/menu frame profiler (the in-game Self-Play profiler cannot see menu freezes).
local menu_perf = {until_t = 0, next_t = 0, err_seen = {}}

local function now() return os.clock() end

-- Autoplay diagnostics only in Developer Mode (never spam the normal log).
local _dev_mode
local function dev_log(msg)
	if not (Log and Log.Write) then return end
	if _dev_mode == nil and Menu and Menu.Find then
		_dev_mode = Menu.Find("SettingsHidden", "", "", "", "Main", "Developer Mode") or false
	end
	if _dev_mode and _dev_mode:Get() then Log.Write(msg) end
end

-- Reuse the last known act immediately: the points reply will correct it if the
-- player switched acts. This lets the overworld request start before the reply.
do
	local ok, cached = pcall(Config.ReadInt, "dc_tickets", "season", 0)
	if ok and cached and cached > 0 and not gc.season then
		gc.season, tickets.season = cached, cached
		dev_log("[Tickets] using cached season=" .. tostring(cached))
	end
end

local function level_is_camp()
	local ok, name = pcall(Engine.GetLevelNameShort)
	return ok and name == "camp"
end

-- POST_GAME / DISCONNECT means the engine is tearing the match down. Sending GC
-- messages in that window races the network teardown (the client has crashed right
-- after POST_GAME), so ticket requests are postponed until the menu settles.
local function match_teardown()
	if not level_is_camp() then return false end
	local ok, st = pcall(GameRules.GetGameState)
	return ok and (st == STATE_POST_GAME or st == STATE_DISCONNECT)
end

local function json_encode(tbl)
	if not JSON_MOD then return nil end
	if type(JSON_MOD.encode) == "function" then
		local ok, res = pcall(JSON_MOD.encode, JSON_MOD, tbl)
		if ok and type(res) == "string" then return res end
		local ok2, res2 = pcall(JSON_MOD.encode, tbl)
		if ok2 and type(res2) == "string" then return res2 end
	end
	return nil
end

local function json_decode(str)
	if not (JSON_MOD and type(str) == "string" and str ~= "") then return nil end
	if type(JSON_MOD.decode) == "function" then
		local ok, res = pcall(JSON_MOD.decode, JSON_MOD, str)
		if ok and type(res) == "table" then return res end
		local ok2, res2 = pcall(JSON_MOD.decode, str)
		if ok2 and type(res2) == "table" then return res2 end
	end
	return nil
end

local function send_gc(name, body, msg_type, reply)
	if not (protobuf and protobuf.encodeFromJSON and GC and GC.SendMessage) then return false end
	local payload = json_encode(body)
	if not payload then return false end
	local ok, request = pcall(protobuf.encodeFromJSON, name, payload)
	if not (ok and request and request.binary) then return false end
	local ok_s = pcall(GC.SendMessage, request.binary, msg_type, request.size)
	if not ok_s then return false end
	gc.pending, gc.pending_since = reply, now()
	return true
end

-- Send without touching gc.pending, so ticket polling never blocks upgrades.
local function send_gc_plain(name, body, msg_type)
	if not (protobuf and protobuf.encodeFromJSON and GC and GC.SendMessage) then return false end
	local payload = json_encode(body)
	if not payload then return false end
	local ok, request = pcall(protobuf.encodeFromJSON, name, payload)
	if not (ok and request and request.binary) then return false end
	local ok_s = pcall(GC.SendMessage, request.binary, msg_type, request.size)
	return ok_s == true
end

-- Account id is always derived from the current Steam session (never a hardcoded value).
-- The GC needs it in CMsgDOTAGetEventPoints: without it the reply is empty
-- (level 0, no active_season_id), so the overworld/ticket request never starts.
local function account_id()
	-- Cached after the first successful lookup: the Steam account cannot change
	-- without restarting the game/cheat, so there is nothing to refresh.
	if gc.account then return gc.account end
	if not (GC and GC.GetSteamID) then return nil end
	local ok, raw = pcall(GC.GetSteamID)
	local steam = ok and math.tointeger(tonumber(raw or "")) or nil
	if steam and steam > 76561197960265728 then
		gc.account = steam - 76561197960265728
	end
	return gc.account
end

local function points_request()
	local req = {event_id = EVENT_ID}
	local account = account_id()
	if account then req.account_id = account end
	return req
end

local function ask_event_points()
	gc.asked_at = now()
	send_gc("CMsgDOTAGetEventPoints", points_request(), MSG.points, MSG.points_reply)
end

-- Refresh the selected act and its ticket inventory (only when the gear switch is on).
-- Event-driven: script start, game end, new match, hero select (before auto-pick),
-- switch toggled on. `force` also re-requests the act; otherwise only chains the
-- overworld request after the act response.
local function ask_tickets(force)
	if not (ui.farm_tickets and ui.farm_tickets:Get()) then return end
	if not protobuf then return end
	if match_teardown() then
		if not tickets.deferred then
			tickets.deferred = true
			tickets.deferred_at = now() + 5
		end
		return
	end
	local t = os.time()
	if force and t - tickets.season_asked_at >= 1 then
		tickets.season_asked_at = t
		local req = points_request()
		dev_log(string.format("[Tickets] request points (event=%s account=set)",
			tostring(req.event_id)))
		send_gc_plain("CMsgDOTAGetEventPoints", req, MSG.points)
	end
	local season = gc.season
	local ow = season and SEASON_OVERWORLD[season]
	if not ow then
		-- season == nil is the normal "GC has not replied yet" state:
		-- do not log it on every retry. Log only a real unmapped season.
		if season ~= nil then
			dev_log("[Tickets] no overworld for season=" .. tostring(season))
		end
		return
	end
	if (force or tickets.ow ~= ow) and t - tickets.ow_asked_at >= 1 then
		tickets.ow_asked_at = t
		tickets.requested_ow = ow
		dev_log("[Tickets] request overworld=" .. tostring(ow))
		send_gc_plain("CMsgClientToGCOverworldGetUserData", {overworld_id = ow}, MSG.ow_get)
	end
end

-- Toggling the gear switch on requests fresh data immediately.
ui.farm_tickets:SetCallback(function()
	if ui.farm_tickets:Get() then ask_tickets(true) end
end, true)

-- Turning hero purchase on immediately refreshes cogs/unlocks; the resulting points reply
-- triggers the deferred hero-unlock decision in OnFrame.
ui.unlock:SetCallback(function()
	if ui.unlock:Get() then
		gc.known = false
		gc.need_unlock_refresh = true
		if not match_teardown() and not level_is_camp() then ask_event_points() end
	end
end)

local function is_unlocked(name)
	local hero = HEROES[name]
	if not hero then return false end
	if not hero.unlock then return true end
	if not gc.known then return true end -- if GC hasn't replied yet, allow try_pick fallback
	return gc.unlocked[hero.unlock] == true
end

local function hero_order()
	-- Respect exact order of enabled heroes in the MultiSelect widget (incl. drag-reordering if supported)
	local out = {}
	if ui.heroes and ui.heroes.ListEnabled then
		local ok, enabled = pcall(ui.heroes.ListEnabled, ui.heroes)
		if ok and type(enabled) == "table" and #enabled > 0 then
			for _, name in ipairs(enabled) do
				if HEROES[name] then out[#out + 1] = name end
			end
		end
	end
	if #out == 0 then
		for _, name in ipairs(ORDER) do
			if ui.heroes:Get(name) then
				out[#out + 1] = name
			end
		end
	end
	if ACH.diff5_mode() and #out > 1 then
		local need, done = {}, {}
		for _, name in ipairs(out) do
			if ACH.has_diff5(name) then done[#done + 1] = name else need[#need + 1] = name end
		end
		if #need > 0 then
			for _, name in ipairs(done) do need[#need + 1] = name end
			return need
		end
	end
	return out
end

-- Lower = the hero gives tickets you own fewer of (sum over its 3 tickets).
local function ticket_score(name)
	local season = gc.season
	local map = season and HERO_TICKETS[season]
	local ids = map and map[name]
	if not ids then return nil end
	local total = 0
	for _, id in ipairs(ids) do
		total = total + (tickets.counts[id] or 0)
	end
	return total
end

-- Same as hero_order, but when farming scarce tickets the checked heroes are
-- re-sorted: the hero whose ticket set is the least-owned goes first.
local function pick_order()
	local out = hero_order()
	if not (ui.farm_tickets and ui.farm_tickets:Get()) then return out end
	if not next(tickets.counts) then return out end
	local scored = {}
	for i, name in ipairs(out) do
		scored[#scored + 1] = {name = name, score = ticket_score(name) or 1e9, idx = i}
	end
	table.sort(scored, function(a, b)
		if a.score == b.score then return a.idx < b.idx end
		return a.score < b.score
	end)
	local sorted = {}
	for _, e in ipairs(scored) do sorted[#sorted + 1] = e.name end
	return sorted
end

-- First hero in the ticket order that can actually be picked (unlocked).
local function first_pickable(order)
	for _, name in ipairs(order) do
		if is_unlocked(name) then return name end
	end
	return order[1]
end

local function ticket_summary(name)
	local ids = HERO_TICKETS[gc.season] and HERO_TICKETS[gc.season][name]
	local names = S.tokens and S.tokens[gc.season]
	local parts, total = {}, 0
	if ids then
		for _, id in ipairs(ids) do
			local n = tickets.counts[id] or 0
			total = total + n
			parts[#parts + 1] = string.format("%s=%d", (names and names[id]) or tostring(id), n)
		end
	end
	return table.concat(parts, ", "), total
end

-- Main-menu preview (Developer Mode only): which checked hero auto-pick would take.
local preview_hero, preview_at = nil, 0
local function log_pick_preview()
	if not (ui.farm_tickets and ui.farm_tickets:Get()) then return end
	if not next(tickets.counts) then return end
	local t = os.time()
	if t == preview_at then return end
	preview_at = t
	local hero = first_pickable(pick_order())
	if not hero or hero == preview_hero then return end
	preview_hero = hero
	local summary, total = ticket_summary(hero)
	dev_log(string.format("[DCAutoplay] Потенциальный пик: %s (%s; сумма %d)",
		hero, summary, total))
end

local function level_cost(level)
	return LEVEL_BASE + LEVEL_STEP * level
end

local function affordable_levels(level, cogs)
	local n, spent = 0, 0
	while level + n < LEVEL_MAX and spent + level_cost(level + n) <= cogs do
		spent = spent + level_cost(level + n)
		n = n + 1
	end
	return n
end

local function chosen_hero()
	if pick.current then return pick.current end
	local o = (ui.farm_tickets and ui.farm_tickets:Get()) and pick_order() or hero_order()
	for _, name in ipairs(o) do
		if is_unlocked(name) then return name end
	end
	-- GC data may be stale or partial; the user's ticked list wins over our reconstruction
	if o[1] then return o[1] end
	return "gyrocopter"
end

local function brain_upgrade_stats(hero_name)
	if not (STATS and STATS.view and hero_name) then return nil, nil end
	local npc = "npc_dota_hero_" .. hero_name
	local view = STATS.view(npc)
	local up = view and view.data and view.data.upgrades
	local base = view and view.data and view.data.wr
	if type(up) ~= "table" or (up.players or 0) < 20 then
		local h = STATS.heroes and STATS.heroes[npc]
		local all = type(h) == "table" and h.by_difficulty and h.by_difficulty.all
		if all and type(all.upgrades) == "table" and (all.upgrades.players or 0) > (type(up) == "table" and up.players or 0) then
			up, base = all.upgrades, all.wr
		end
	end
	if type(up) ~= "table" or type(up.rows) ~= "table" or (up.players or 0) < 20 then return nil, nil end
	return up.rows, base or 0.5
end

local function plan_for(hero_name, points)
	local mode = ui.build:Get()
	local attacker = mode == 2 or (mode == 0 and HEROES[hero_name] and HEROES[hero_name].attacker)
	local fallback = PLANS[attacker and "attacker" or "caster"]

	-- In Auto mode (mode == 0), build the tree directly from live dc-build-brain winning upgrade stats
	-- across the 6 verified prerequisite chains (strictly left-to-right per row so GC always accepts it).
	if mode == 0 and points > 0 then
		local rows_data, base_wr = brain_upgrade_stats(hero_name)
		if rows_data then
			local row_names = {"power", "resources", "attack", "spells", "survival", "shop"}
			local node_score = {}
			for _, rname in ipairs(row_names) do
				local rlist = BLESSING_ROWS[rname]
				local cells = type(rows_data[rname]) == "table" and rows_data[rname] or {}
				-- A dump cell that zero players bought used to HARD-BLOCK the rest of the row, which made
				-- the imbalanced 4- (3 cost) and 8-position (6 cost) capstones — the exact picks the author
				-- demands on every line, "8 не качает вообще" — unreachable. Rows stay traversable now:
				-- nodes with dump data dominate normally; data-dead nodes carry a modest default score,
				-- so the chain keeps advancing toward the end-cap nodes the author wants.
				for idx = 1, #rlist do
					local c = cells[idx]
					local rate = nil
					local wr = base_wr
					if type(c) == "table" and type(c.rate) == "number" then
						rate = c.rate
						wr = (type(c.n) == "number" and c.n >= 10 and type(c.wr) == "number") and c.wr or base_wr
					end
					local off_role = (attacker and rname == "spells") or ((not attacker) and rname == "attack")
					local role_mult = (off_role and (rate or 0) < 0.35) and 0.32 or 1.0
					local delta = wr - base_wr
					if delta < -0.14 then delta = -0.14 elseif delta > 0.25 then delta = 0.25 end
					local nkey = rlist[idx]
					local cid = BLESSINGS[nkey] and BLESSINGS[nkey].cost or 1
					-- Imbalance picks the author insists are mandatory: the 3-cost (position 4) and
					-- 6-cost (position 8) end nodes of every chain. Reward them on top of raw data.
					local imbalance = (cid >= 6 and 1.6) or (cid >= 3 and 1.3) or 1.0
					if rate then
						node_score[nkey] = math.max(0.001, math.sqrt(rate) * (1.0 + delta * 2.0) * role_mult * imbalance)
					else
						-- data-dead cell (nobody bought it / dump hole): still purchasable, modest score
						node_score[nkey] = math.max(0.001, 0.38 * role_mult * imbalance)
					end
				end
			end

			local depth = {power = 0, resources = 0, attack = 0, spells = 0, survival = 0, shop = 0}
			local taken_id, ids, used = {}, {}, 0
			-- Greedy lookahead over prefix bundles of 1..4 nodes per row; value = branch data only (rate x winrate delta), no cost boosts
			while used < points do
				local rem = points - used
				local best_row, best_len, best_val, best_cost = nil, 0, 0, 0
				for _, rname in ipairs(row_names) do
					local rlist = BLESSING_ROWS[rname]
					local d0 = depth[rname]
					local row_end = #rlist
					local b_cost, b_sum = 0, 0
					for step = 1, math.min(4, row_end - d0) do
						local nkey = rlist[d0 + step]
						local row = BLESSINGS[nkey]
						if not row then break end
						b_cost = b_cost + row.cost
						if b_cost > rem then break end
						b_sum = b_sum + (node_score[nkey] or 0)
						-- Tiny cost damping (0.12, was 0.35) so 3- and 6-cost imbalance nodes are no longer
						-- priced out of the value-per-point race. Winrate-first value, sqrt popularity.
						local vpp = b_sum / (b_cost ^ 0.12)
						if vpp > best_val then
							best_row, best_len, best_val, best_cost = rname, step, vpp, b_cost
						end
					end
				end
				if not best_row or best_val <= 0.001 then break end
				local rlist = BLESSING_ROWS[best_row]
				for step = 1, best_len do
					local nkey = rlist[depth[best_row] + step]
					local row = BLESSINGS[nkey]
					ids[#ids + 1] = row.id
					taken_id[row.id] = true
				end
				depth[best_row] = depth[best_row] + best_len
				used = used + best_cost
			end
			-- Spend any leftover points via fallback plan while preserving strict left-to-right row order
			if used < points then
				local node_pos = {}
				for _, rname in ipairs(row_names) do
					for idx, nkey in ipairs(BLESSING_ROWS[rname]) do
						node_pos[nkey] = {r = rname, i = idx}
					end
				end
				for _, nkey in ipairs(fallback) do
					local row = BLESSINGS[nkey]
					local np = node_pos[nkey]
					if row and np and not taken_id[row.id] and depth[np.r] == np.i - 1 and used + row.cost <= points then
						ids[#ids + 1] = row.id
						taken_id[row.id] = true
						depth[np.r] = np.i
						used = used + row.cost
					end
				end
			end
			if #ids > 0 then
				return ids, used
			end
		end
	end

	local ids, used = {}, 0
	for _, node in ipairs(fallback) do
		local row = BLESSINGS[node]
		if used + row.cost > points then break end
		used = used + row.cost
		ids[#ids + 1] = row.id
	end
	return ids, used
end

-- Farm Scarce Tickets: the top ticket hero must actually be pickable. If it is locked and we
-- can afford the cog unlock, the points-reply purchase buys exactly that hero first.
local function ticket_unlock_target()
	if not (ui.farm_tickets and ui.farm_tickets:Get()) then return nil end
	if not gc.known then return nil end
	if not next(tickets.counts) then
		-- Wait up to 5s for the ticket inventory; never spend cogs on a guess.
		if os.time() - (tickets.wait_since or os.time()) < 5 then return nil end
		return nil
	end
	local top = pick_order()[1]
	local hero = top and HEROES[top]
	if hero and hero.unlock and gc.unlocked[hero.unlock] ~= true then
		return top
	end
	return nil
end

local function next_unlock()
	-- Ticket farming has priority: unlocking a random checked hero while the best ticket hero
	-- stays locked would not improve the farm. The caller waits for fresh ticket data first.
	local ft = ticket_unlock_target()
	if ft then return ft end
	-- Auto-purchase uses the FULL event roster, not the autopick checklist: the first hero in
	-- the canonical ORDER that is still locked (and has an unlock action) is bought next.
	local ord = ORDER
	-- When Diff 5+ rotation is active, prioritize unlocking locked heroes that haven't beaten Diff 5+ yet!
	if ACH and ACH.diff5_mode and ACH.diff5_mode() then
		for _, name in ipairs(ord) do
			local hero = HEROES[name]
			if hero and hero.unlock and gc.unlocked[hero.unlock] ~= true and not ACH.has_diff5(name) then
				return name
			end
		end
	end
	for _, name in ipairs(ord) do
		local hero = HEROES[name]
		if hero and hero.unlock and gc.unlocked[hero.unlock] ~= true then return name end
	end
end

local function upgrade_step()
	if not protobuf then return end
	if gc.pending then
		if now() - gc.pending_since > 6 then gc.pending = nil end
		return
	end
	if not gc.known then
		if now() - gc.asked_at > 8 then ask_event_points() end
		return
	end
	if ui.buy_points:Get() then
		local n = affordable_levels(gc.level, gc.cogs)
		if n > 0 then
			send_gc("CMsgClientToGCDarkCarnivalPurchaseBlessingLevel", {current_level = gc.level, num_levels = n},
				MSG.buy_level, MSG.buy_level_reply)
			return
		end
	end
	if ui.apply:Get() and not gc.saved and gc.level > 0 then
		local ids = plan_for(chosen_hero(), gc.level)
		if #ids > 0 then
			send_gc("CMsgClientToGCDarkCarnivalSaveActivatedBlessings", {blessings = {blessing_ids = ids}}, MSG.save, MSG.save_reply)
		else
			gc.saved = true
		end
	end
end

-- After a fresh points reply (cogs/unlocks just refreshed) buy ONE hero if the gear switch is on:
-- the best ticket-farm target when it is still locked, otherwise the next unowned hero from the
-- full event roster. Returns true when the decision is final (no retry needed).
local function maybe_buy_hero()
	if not (ui.unlock and ui.unlock:Get()) then return true end
	if not gc.known or gc.pending then return false end
	if gc.cogs < UNLOCK_COST then return true end
	local name = next_unlock()
	if not (name and HEROES[name] and (HEROES[name].id or 0) > 0) then return true end
	-- Do not re-send the same unlock before the fresh points reply proves whether it landed.
	if name == gc.last_unlock_name and now() - (gc.last_unlock_at or 0) < 5 then return false end
	local best_ticket = ticket_unlock_target()
	dev_log("[DCAutoplay] Покупка героя по очкам: " .. tostring(name)
		.. (best_ticket and " (лучший по билетам)" or ""))
	gc.last_unlock_name, gc.last_unlock_at = name, now()
	send_gc("CMsgClientToGCDarkCarnivalPurchaseHeroUnlock", {hero_id = HEROES[name].id}, MSG.unlock, MSG.unlock_reply)
	return true
end

local function read_points(response)
	if response.event_id ~= EVENT_ID then return end
	local season = response.active_season_id
	if season ~= nil and season ~= gc.season then
		gc.season = season
		tickets.retry_step, tickets.retry_at = 0, 0
		pcall(Config.WriteInt, "dc_tickets", "season", season)
		-- Counts are per act; never rank heroes against another act's tickets.
		if tickets.season ~= season then
			tickets.season = season
			tickets.counts = {}
			tickets.ow = nil
		end
	end
	local granted, spent = 0, 0
	gc.level, gc.unlocked = 0, {}
	for _, action in ipairs(response.completed_actions or {}) do
		local id, times = action.action_id, action.times_completed or 1
		if id == ACTION_LEVEL then gc.level = times
		elseif id == ACTION_COGS_IN then granted = times
		elseif id == ACTION_COGS_OUT then spent = times
		elseif id and id > ACTION_LEVEL and id < ACTION_LEVEL + 100 then gc.unlocked[id] = true end
	end
	gc.cogs = granted - spent
	gc.known = true
	tickets.retry_step, tickets.retry_at = 0, 0
	dev_log(string.format("[DCAutoplay] " .. S.status_points, math.floor(gc.level), math.floor(gc.cogs)))
	dev_log(string.format("[Tickets] points reply: event=%s season=%s actions=%d",
		tostring(response.event_id), tostring(response.active_season_id), #(response.completed_actions or {})))
	-- Chain the overworld (ticket inventory) request for the act we just learned.
	-- Do it from OnFrame, never from inside OnGCMessage: sending a GC message
	-- re-entrantly from its own callback can crash the network layer.
	tickets.need_ow = true
	-- Defer the hero-unlock decision to OnFrame (same reason: never send GC from OnGCMessage).
	-- If ticket farming is on, wait for the overworld reply so "best by tickets" is fresh.
	gc.need_unlock = true
	gc.unlock_info_at = now()
end

local function decode(name, msg)
	if not (protobuf and protobuf.decodeToJSON) then return nil end
	if not (msg and msg.binary_buffer_recv and (msg.size or 0) > 0) then return nil end
	local ok, js = pcall(protobuf.decodeToJSON, name, msg.binary_buffer_recv, msg.size)
	if not (ok and js) then return nil end
	return json_decode(js)
end

function autoplay.OnGCMessage(msg)
	if not (msg and msg.binary_buffer_recv and (msg.size or 0) > 0) then return true end
	local t = msg.msg_type
	if t == MSG.points_reply then
		local r = decode("CMsgDOTAGetEventPointsResponse", msg)
		if r and r.event_id == EVENT_ID then
			read_points(r)
			if ACH and ACH.on_gc_event_points then ACH.on_gc_event_points(r) end
			if gc.pending == MSG.points_reply then gc.pending = nil end
		end
	elseif t == MSG.buy_level_reply then
		local r = decode("CMsgClientToGCDarkCarnivalPurchaseBlessingLevelResponse", msg)
		gc.pending, gc.known = nil, false
		if r then dev_log("[DCAutoplay] buy points: " .. tostring(r.result) .. " level " .. tostring(r.blessing_level)) end
	elseif t == MSG.unlock_reply then
		gc.pending, gc.known, gc.need_points = nil, false, true
	elseif t == MSG.save_reply then
		local r = decode("CMsgClientToGCDarkCarnivalSaveActivatedBlessingsResponse", msg)
		gc.pending, gc.saved = nil, true
		if r then dev_log("[DCAutoplay] save upgrades: " .. tostring(r.result)) end
	elseif t == MSG.ow_get_reply then
		local r = decode("CMsgClientToGCOverworldGetUserDataResponse", msg)
		dev_log(string.format("[Tickets] ow reply: decoded=%s user_data=%s inventory=%s",
			tostring(r ~= nil), tostring(r and r.user_data ~= nil),
			tostring(r and r.user_data and r.user_data.token_inventory ~= nil)))
		if r and not tickets.diag_done then
			tickets.diag_done = true
			local js = json_encode(r) or ""
			dev_log("[Tickets] ow json: " .. js:sub(1, 600))
		end
		local list = r and r.user_data and r.user_data.token_inventory
			and r.user_data.token_inventory.token_counts
		if list then
			local counts = {}
			for _, tc in ipairs(list) do
				local id = tonumber(tc.token_id)
				if id then counts[id] = tonumber(tc.token_count) or 0 end
			end
			tickets.counts = counts
			tickets.ow = tickets.requested_ow
			tickets.fetched_at = os.time()
			dev_log(string.format("[DCAutoplay] Билеты: сезон %s, overworld %s, типов %d.",
				tostring(gc.season), tostring(tickets.ow), #list))
		end
	end
	return true
end

local function selected_hero_id()
	local player = Players.GetLocal()
	if not player then return 0 end
	local ok, td = pcall(Player.GetTeamData, player)
	return (ok and td and td.selected_hero_id) or 0
end

local function hero_name_by_id(id)
	id = tonumber(id) or 0
	if id <= 0 then return nil end
	for name, hero in pairs(HEROES) do
		if hero.id == id then return name end
	end
end

local function teammate_picked_ids()
	local taken = {}
	local lp = Players and Players.GetLocal and Players.GetLocal() or nil
	local ok_all, plist = pcall(Players.GetAll)
	if ok_all and type(plist) == "table" then
		for _, p in ipairs(plist) do
			if p ~= lp then
				local ok_td, td = pcall(Player.GetTeamData, p)
				local hid = ok_td and td and tonumber(td.selected_hero_id) or 0
				if hid and hid > 0 then taken[hid] = true end
			end
		end
	end
	return taken
end

local function try_pick()
	if pick.done then return end
	if selected_hero_id() > 0 then
		pick.done = true
		return
	end
	-- Wait briefly if we just triggered an auto-unlock for a Diff 5+ hero so we pick the newly unlocked hero!
	if gc.pending == MSG.unlock and (now() - (gc.pending_since or 0)) < 4.5 then
		return
	end
	-- wait for the engine to register the previous selection instead of re-firing after 2s:
	-- a laggy confirmation used to arrive AFTER the next hero's command landed, booting the
	-- player onto a hero they never ticked ("выбрал одного, пикнулся второй")
	if pick.current and now() - pick.since < 4.5 then return end
	if pick.current then
		pick.tried[pick.current] = true
		-- re-check once before advancing to a different hero
		if selected_hero_id() > 0 then
			pick.done = true
			pick.current = nil
			return
		end
	end
	pick.current = nil
	local order = pick_order()
	-- Diff 5+ rotation: if the checked heroes are already cleared, append remaining unlocked un-cleared ones.
	if ACH and ACH.diff5_mode and ACH.diff5_mode() then
		local in_ord = {}
		for _, n in ipairs(order) do in_ord[n] = true end
		for _, n in ipairs(ORDER) do
			if not in_ord[n] and not ACH.has_diff5(n) and is_unlocked(n) then
				order[#order + 1] = n
			end
		end
	end
	local marked = {}
	for _, name in ipairs(order) do
		marked[#marked + 1] = is_unlocked(name) and name or (name .. "(lock)")
	end
	local sig = table.concat(marked, ",")
	if pick.last_order ~= sig then
		pick.last_order = sig
		dev_log("[DCAutoplay] Порядок пика: " .. (sig ~= "" and sig or "(пусто)"))
	end
	local taken = teammate_picked_ids()
	for pass = 1, 2 do
		for _, name in ipairs(order) do
			local hid = HEROES[name] and HEROES[name].id or 0
			local by_ally = (hid > 0 and taken[hid] == true)
			if not pick.tried[name] and not by_ally and (pass == 2 or is_unlocked(name)) then
				pick.current, pick.since = name, now()
				gc.saved = false
				local summary, total = ticket_summary(name)
				dev_log(string.format("[DCAutoplay] Авто-пик героя: %s (%s; сумма %d)%s", name, summary, total,
					pass == 2 and " (GC-данные неполные — берём по списку галочек)" or ""))
				pcall(Engine.ExecuteCommand, "dota_select_hero npc_dota_hero_" .. name)
				return
			end
		end
	end
end

local READY_BTN_JS = [[
(function(){
	try {
		var root = $.GetContextPanel();
		if (!root) return;
		var isReadyBlocked = function(p) {
			if (!p || !p.IsValid || !p.IsValid()) return true;
			if (p.visible === false || p.enabled === false) return true;
			if ((p.actuallayoutwidth || 0) <= 20 || (p.actuallayoutheight || 0) <= 14) return true;
			if (p.actualopacity !== undefined && p.actualopacity <= 0.1) return true;
			if (p.BHasClass && (p.BHasClass("Disabled") || p.BHasClass("AlreadyReady") || p.BHasClass("IsReady") || p.BHasClass("Ready") || p.BHasClass("Checked") || p.BHasClass("Hidden"))) return true;
			return false;
		};
		var ids = [
			"ReadyUpButton", "ReadyButton", "LockInButton", "LockInHeroButton",
			"SkipIntoGameButton", "ConfirmPickButton", "HeroPickReadyButton",
			"DarkCarnivalReadyButton", "StrategyReadyButton", "ReadyCheckButton",
			"EnterGameButton", "StartGameButton", "PlayButton"
		];
		for (var i = 0; i < ids.length; i++) {
			var p = root.FindChildTraverse ? root.FindChildTraverse(ids[i]) : null;
			if (p && !isReadyBlocked(p)) {
				$.DispatchEvent("Activated", p, "mouse");
				return;
			}
		}
		// Localized EN/RU fallback inside PreGame / CustomUIRoot (after Russian localization patch)
		var badRe = /(cancel|decline|disconnect|leave|abandon|random|repick|suggest|ban|unlock|upgrade|buy|shop|settings|close|back|exit|chat|отмен|отклон|отключ|выйт|покин|случайн|репик|предлож|бан|открыт|разблок|улучш|куп|лавк|настрой|закры|назад|чат|ожидан|не\s+готов)/i;
		var okExact = /^(ready|ready\s*up|i'?m\s*ready|lock\s*in|confirm|confirm\s*pick|skip|enter\s*game|start\s*game|continue|готов[аы]?|к\s*игре\s*готов[аы]?|подтвердить|подтверди|зафиксировать|пропустить|в\s*игру|начать\s*игру|продолжить)!?$/i;
		var skipSub = {'hudchat':1,'scoreboard':1,'minimap_container':1,'combat_events':1,'HeroGrid':1};
		var found = null;
		var walk = function(p, d) {
			if (!p || found || d > 11 || p.visible === false) return;
			var pid = p.id || '';
			if (skipSub[pid] || skipSub[pid.toLowerCase()]) return;
			if (p.actualopacity !== undefined && p.actualopacity <= 0.1) return;
			var pt = p.paneltype || '';
			if (pt === 'Button' || pt === 'TextButton' || pt === 'ToggleButton') {
				if (!isReadyBlocked(p) && !badRe.test(pid)) {
					var lblText = '';
					var collect = function(q, qd) {
						if (!q || qd > 4 || q.visible === false) return;
						if (q.paneltype === 'Label' && q.text) {
							var tx = String(q.text).trim();
							if (tx) lblText = lblText ? (lblText + ' ' + tx) : tx;
						}
						var cn = q.GetChildCount ? q.GetChildCount() : 0;
						for (var j = 0; j < cn; j++) collect(q.GetChild(j), qd + 1);
					};
					collect(p, 0);
					if (lblText && lblText.length <= 28 && !badRe.test(lblText) && okExact.test(lblText)) {
						var lid = pid.toLowerCase();
						if (lid.indexOf('ready') !== -1 || lid.indexOf('lock') !== -1 || lid.indexOf('confirm') !== -1
							|| lid.indexOf('skip') !== -1 || lid.indexOf('start') !== -1 || lid.indexOf('play') !== -1
							|| (p.actuallayoutwidth || 0) >= 90) {
							found = p;
							return;
						}
					}
				}
			}
			var n = p.GetChildCount ? p.GetChildCount() : 0;
			for (var k = 0; k < n; k++) walk(p.GetChild(k), d + 1);
		};
		walk(root, 0);
		if (found) $.DispatchEvent("Activated", found, "mouse");
	} catch (e) {}
})();
]]

local function send_ready()
	pcall(Engine.ExecuteCommand, "skip_into_game")
	if not (Panorama and Panorama.GetPanelByName and Engine and Engine.RunScript) then return end
	local ok_h, hud = pcall(Panorama.GetPanelByName, "DotaHud", false)
	if ok_h and hud then
		pcall(Engine.RunScript, READY_BTN_JS, hud)
	end
	local ok_c, cur = pcall(Panorama.GetPanelByName, "CustomUIRoot", false)
	if ok_c and cur and cur ~= hud then
		pcall(Engine.RunScript, READY_BTN_JS, cur)
	end
end

local function reset_post()
	post.in_progress_since = nil
	post.saw_in_progress = false
	post.saw_zero_end_time = false
	post.end_seen_at = nil
	post.next_dc = 0
	post.tries = 0
end

local function in_mode()
	return level_is_camp()
end

local was_selecting = false
local manual = false

local function autoplay_frame_body()
	local t = now()
	-- Right after issuing our own disconnect the client is in the middle of the
	-- network teardown: skip all engine calls for a few seconds.
	if t < (post.quiet_until or 0) then return end
	-- Ticket requests were postponed while the match was tearing down: run them
	-- once the client is back in the menu and the 5s grace period has passed.
	if tickets.deferred and not match_teardown() and t >= (tickets.deferred_at or 0) then
		tickets.deferred = false
		ask_tickets(true)
	end
	-- Ticket farming: one refresh after script start (no periodic polling).
	if tickets.first_frame then
		tickets.first_frame = false
		ask_tickets(true)
	end
	-- Deferred: never send GC messages from inside OnGCMessage.
	if tickets.need_ow then
		tickets.need_ow = false
		ask_tickets(false)
	end
	-- An unlock reply does not carry the new unlock list: refresh points before auto-pick.
	if gc.need_points then
		gc.need_points = false
		ask_event_points()
	end
	-- The first points reply can be lost right after a reload. Retry until the
	-- season is known (Developer Mode log only).
	if ui.farm_tickets and ui.farm_tickets:Get() and not gc.known and not match_teardown() then
		local tt = os.time()
		if tt >= (tickets.retry_at or 0) then
			local delays = {1, 2, 5, 10, 15}
			local step = (tickets.retry_step or 0) + 1
			tickets.retry_step = step
			tickets.retry_at = tt + delays[math.min(step, #delays)]
			dev_log(string.format("[Tickets] retry points #%d (points pending)", step))
			ask_tickets(true)
		end
	end
	-- Main menu: show which hero auto-pick would take (Developer Mode only).
	if not in_mode() then log_pick_preview() end
	if not manual and t < (post.frame_next or 0) then return end
	if STATS and STATS.load_hero and t >= (gc.stats_next or 0) then
		gc.stats_next = t + 5.0
		STATS.load_index()
		local ch = chosen_hero()
		if ch then STATS.load_hero("npc_dota_hero_" .. ch) end
	end
	if manual then
		upgrade_step()
		if gc.saved and not gc.pending then manual = false end
	end
	if not in_mode() then
		was_selecting = false
		reset_post()
		post.match_id = nil
		post.frame_next = t + 0.5
		-- Post-game / startup: refresh cogs/unlocks in the menu (never during the match teardown).
		if gc.need_unlock_refresh and not match_teardown() then
			gc.need_unlock_refresh = false
			if (ui.unlock and ui.unlock:Get()) or (ui.farm_tickets and ui.farm_tickets:Get()) then
				ask_event_points()
			end
		end
		if gc.need_unlock then
			-- Fresh points info just arrived. If ticket farming is on, give the chained
			-- overworld reply up to 10s so "best by tickets" ranks against current counts.
			local need_tickets = (ui.farm_tickets and ui.farm_tickets:Get()) and not next(tickets.counts)
			if not need_tickets or (os.time() - (gc.unlock_info_at or os.time())) >= 10 then
				if maybe_buy_hero() then gc.need_unlock = false end
			end
		end
		return
	end
	local ok_ig, in_game = pcall(Engine.IsInGame)
	in_game = (ok_ig and in_game == true)
	local ok_st, state = pcall(GameRules.GetGameState)
	state = ok_st and state or 0
	post.frame_next = t + ((state == STATE_GAME_IN_PROGRESS) and 0.45 or 0.15)

	if in_game then
		local ok_mid, mid = false, 0
		if GameRules.GetMatchID then ok_mid, mid = pcall(GameRules.GetMatchID) end
		if ok_mid and mid and mid ~= 0 and post.match_id ~= mid then
			post.match_id = mid
			reset_post()
		end
		local ok_et, end_t = false, 0
		if GameRules.GetGameEndTime then ok_et, end_t = pcall(GameRules.GetGameEndTime) end
		end_t = (ok_et and type(end_t) == "number") and end_t or 0

		if state == STATE_GAME_IN_PROGRESS then
			if not post.saw_in_progress then
				post.saw_in_progress = true
				post.in_progress_since = t
			end
			if end_t <= 0 then
				post.saw_zero_end_time = true
			end
		end

		-- Fast post-game disconnect (ONLY after real GAME_IN_PROGRESS >= 15s and true POST_GAME transition!
		-- Never checks GetServerGameState() [can be SIGNONSTATE_FULL=6] or hidden opacity:0 HUD containers.)
		if not post.dc_w then post.dc_w = PAGES.find(PAGES.autoplay, "Auto-Leave", "Auto Disconnect End") end
		if not post.sp_w then post.sp_w = PAGES.find(PAGES.autoplay, "Self-Play", "Enable") end
		local want_dc = post.dc_w and post.dc_w:Get() and (not post.sp_w or post.sp_w:Get())
		if want_dc and post.saw_in_progress and post.in_progress_since and (t - post.in_progress_since >= 15) then
			local by_state = (state == STATE_POST_GAME)
			local by_end_t = (post.saw_zero_end_time and end_t > 1
				and state ~= STATE_GAME_IN_PROGRESS
				and state ~= STATE_HERO_SELECTION
				and state ~= STATE_STRATEGY)
			if by_state or by_end_t then
				post.end_seen_at = post.end_seen_at or t
				if not post.del_w then post.del_w = PAGES.find(PAGES.autoplay, "Auto-Leave", "End Disconnect Delay") end
				local delay = (post.del_w and post.del_w:Get()) or 3
				if t - post.end_seen_at >= delay and t >= (post.next_dc or 0) and post.tries < 3 then
					post.next_dc = t + 4.5
					post.tries = post.tries + 1
					dev_log(string.format("[DCAutoplay] Матч завершён (state=%s, end_t=%.1f, why=%s) — быстрый disconnect (попытка %d/3).",
						tostring(state), end_t, by_state and "POST_GAME" or "end_time", math.floor(post.tries)))
					pcall(Engine.ExecuteCommand, "disconnect")
					-- Stay out of the engine's way while it tears the match down:
					-- no native getters / panorama reads from our frame loop.
					post.quiet_until = t + 5
				end
				return
			else
				post.end_seen_at = nil
			end
		else
			post.end_seen_at = nil
		end
	else
		reset_post()
	end

	-- Hero select, upgrades & Ready Up
	local selecting = state == STATE_HERO_SELECTION or state == STATE_STRATEGY
	if selecting and not was_selecting then
		gc.known, gc.saved, gc.pending, gc.need_points = false, false, nil, false
		gc.asked_at = -100 -- force a fresh points/unlock reply for the pick decision
		pick.tried, pick.current, pick.done, pick.ready_sent, pick.ready_at, pick.ready_tries = {}, nil, false, false, 0, 0
		pick.selection_since = now()
		pick.last_state = state
		-- Force a fresh act + ticket poll at hero select (the act may have been switched in the menu).
		tickets.season_asked_at, tickets.ow_asked_at = -100, -100
		tickets.wait_since = os.time()
		ask_tickets(true)
		-- Unlock data is needed for auto-pick even when ticket farming is off; hero purchases
		-- themselves now happen only from a fresh points reply in the menu.
		if not (ui.farm_tickets and ui.farm_tickets:Get()) and ui.auto_pick:Get() then
			ask_event_points()
		end
	elseif selecting and pick.last_state ~= state then
		-- Transition HERO_SELECTION -> STRATEGY: allow immediate Ready Up click again on the Strategy screen!
		pick.last_state = state
		pick.ready_sent, pick.ready_at, pick.ready_tries = false, 0, 0
	end
	was_selecting = selecting
	if not selecting then return end

	if ui.apply:Get() or ui.buy_points:Get() then
		upgrade_step()
	end
	-- When farming scarce tickets, wait briefly for the ticket inventory before
	-- committing to a hero (the GC replies in ~1s; fall back after 5s anyway).
	local farm_ready = true
	if ui.farm_tickets and ui.farm_tickets:Get() then
		local have = next(tickets.counts) ~= nil
		local waited = os.time() - (tickets.wait_since or os.time())
		farm_ready = have or waited >= 5
	end
	-- No hero purchases during pick any more: just wait briefly for the unlock list so the
	-- pick never grabs a still-locked hero. After 4s fall back to the existing heuristics.
	local waited = now() - (pick.selection_since or now())
	local initial_wait = not gc.known and waited < 4
	if state == STATE_HERO_SELECTION and ui.auto_pick:Get() and farm_ready
		and not initial_wait
		and (gc.known or t - gc.asked_at > 4) then
		ask_tickets(false) -- before auto-pick: refresh if the act changed
		try_pick()
	end
	if ui.ready:Get() and selected_hero_id() > 0 then
		local upgrades_busy = protobuf ~= nil and ((ui.apply:Get() and not gc.saved and gc.level > 0 and t - gc.asked_at < 12) or gc.pending ~= nil)
		if not upgrades_busy then
			if not pick.ready_sent then
				pick.ready_sent = true
				pick.ready_at = t
				pick.ready_tries = 1
				dev_log("[DCAutoplay] Герой выбран: " .. (hero_name_by_id(selected_hero_id()) or pick.current or "?")
					.. " — жмём Ready Up (skip_into_game + UI).")
				send_ready()
			elseif (pick.ready_tries or 0) < 8 and t - (pick.ready_at or 0) >= 3.0 then
				pick.ready_at = t
				pick.ready_tries = (pick.ready_tries or 0) + 1
				send_ready()
			end
		end
	end
end

local function menu_perf_log(t0, ms)
	if not (Log and Log.Write) then return end
	local function write(line)
		Log.Write(line)
		if shared and shared.push_log then shared.push_log(line) end
	end
	local t = os.clock()
	local ok_ig, ig = pcall(Engine.IsInGame)
	local ok_st, st = pcall(GameRules.GetGameState)
	local ok_mem, mem = pcall(collectgarbage, "count")
	-- Always surface a visibly slow frame, even outside the post-game window.
	if ms >= 120 then
		write(string.format("[PerfMenu] SLOW %.0fms in_game=%s state=%s level=%s selecting=%s gc=%s unlock=%s tickets=%s",
			ms, tostring(ok_ig and ig), tostring(ok_st and st), tostring(level_is_camp()),
			tostring(was_selecting), tostring(gc.known), tostring(gc.need_unlock),
			tostring(next(tickets.counts) ~= nil)))
	end
	if t >= menu_perf.until_t or t < menu_perf.next_t then return end
	menu_perf.next_t = t + 3.0
	write(string.format("[PerfMenu] frame %.0fms in_game=%s state=%s level=%s selecting=%s gc=%s unlock=%s tickets=%s mem=%sKB",
		ms, tostring(ok_ig and ig), tostring(ok_st and st), tostring(level_is_camp()),
		tostring(was_selecting), tostring(gc.known), tostring(gc.need_unlock),
		tostring(next(tickets.counts) ~= nil), ok_mem and string.format("%.0f", mem) or "?"))
end

function autoplay.OnFrame()
	local t0 = os.clock()
	local ok, err = pcall(autoplay_frame_body)
	local ms = (os.clock() - t0) * 1000
	if not ok then
		local key = tostring(err)
		if not menu_perf.err_seen[key] then
			menu_perf.err_seen[key] = true
			if Log and Log.Write then Log.Write("[PerfMenu] OnFrame error: " .. key) end
		end
	end
	menu_perf_log(t0, ms)
end

function autoplay.OnGameEnd()
	reset_post()
	post.match_id = nil
	post.frame_next = nil
	-- Keep the menu profiler running for a while after the match: the hard freezes happen here.
	menu_perf.until_t, menu_perf.next_t = os.clock() + 180, 0
	was_selecting = false
	-- The just-finished match changed cogs/tickets: never re-use the pre-game snapshot.
	gc.known, gc.saved = false, false
	gc.need_unlock, gc.unlock_info_at, gc.need_unlock_refresh = false, 0, true
	tickets.counts, tickets.ow = {}, nil
	tickets.wait_since = os.time()
	-- Tickets were just earned, but the engine is disconnecting right now:
	-- postpone the GC refresh until the menu so it cannot race the teardown.
	tickets.deferred = true
	tickets.deferred_at = now() + 5
end

ui.apply_now:SetCallback(function()
	gc.known, gc.saved, gc.pending = false, false, nil
	manual = true
	ask_event_points()
end)
return autoplay
end
