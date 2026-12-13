-- Extracted from dark_carnival.lua: module build
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version
local build = {}

local protobuf = __require("protobuf")
local JSON = __require("assets.JSON")
local PAGES = __require("assets.menu")
local STATS = __require("assets.stats_data")
local fight = __require("assets.fight")
local ACH = __require("assets.ach")
local DEV = __require("assets.dev")
local affix_set

--#region Text
local TEXT = {
	en = {
		group = "Build Helper", enable = "Enable",
		enable_tip = "Shows winrates, item picks, build guide and skill hints.\nRequired for bot auto-buy.",
		profile = "Perf Log", profile_tip = "Logs shop parsing and render timings every 5s.",
		survivability = "Prefer Tank Items",
		survivability_tip = "Favors HP, armor, magic resist and lifesteal when auto-buying.",
		max_lives = "Keep Target Lives",
		max_lives_tip = "Buys lives on regular stages up to 'Hearts Regular'.\nBefore boss stages it buys up to 'Hearts Before Boss' (max 4).\nTurn OFF to save gold for core items (optionally buying lives only before bosses).",
		target_lives = "Hearts Regular",
		target_lives_tip = "How many hearts to keep between regular rounds (0-4; 0 = never buy on regular rounds).",
		target_lives_boss = "Hearts Before Boss",
		target_lives_boss_tip = "How many hearts to have before every boss and in the final shop (0-4, max is 4).",
		boss_lives = "Lives Only Before Boss",
		boss_lives_tip = "When Keep Target Lives is OFF: skip hearts on regular stages so gold goes into items, but buy up to 'Hearts Before Boss' before every boss.",
		auto_reroll = "Auto-Reroll",
		auto_reroll_tip = "Rerolls the shop when spare gold allows and offers are weak.",
		auto_pin = "Auto-Pin",
		auto_pin_tip = "Pins wanted or half-crafted items so rerolls keep them.",
		pinned_badge = "PINNED",
		save_for = "Save for", life = "Life", advice = "Build Helper", nothing = "Nothing here beats what you have",
		why_copy = "copy: unique effect won't stack", why_cant = "can't afford", why_have_shard = "shard already owned",
		why_life = "lives %d/%d", why_tier = "%s tier", recommended = "pick this", plan_title = "Build",
		worth_price = "worth %s · price %s", socket_short = "into", reroll_chip = "Re-roll the shop · %d",
		buy_n = "BUY %d", best_buy = "Best buy", also_buy = "Worth buying too", worse_than = "worse than your %s",
		not_now = "not worth it now", sock_place = "best socket", sock_swap = "replace this one",
		sock_park = "park it here (inactive)", sock_keep = "keep it in the stash for now",
		sock_inactive = "backpack: augments off", core = "core item", core_share = "CORE · %d%% OF WINNERS", core_part = "PART OF", win_word = "win", of_winners = "% of winners", wr_caption = "win rate", usually_on = "winners put it here", runs = "%d runs", best_pick = "BEST PICK", guide = "BUILD GUIDE", guide_custom = "Custom RU Guide Panel", guide_custom_tip = "Draws our extra localized build panel to the right of the shop frame.\nTurn this off to avoid a second panel overlapping the game's own guide.", core_items = "CORE ITEMS", situational = "SITUATIONAL", augments_title = "AUGMENTS", souvenirs_title = "SOUVENIRS", skills_title = "SKILL BUILD", games_n = "%d games", all_diff = "all difficulties", no_data = "no replay data yet", win_runs = "win · %d runs", picked_word = "picked", aug_great = "top aug", aug_good = "good aug", aug_weak = "weak aug", aug_curse = "curse",
		npc_hint = {
			scroll_dealer = "Random Augment", tubby_melee = "Grow (+25% HP)", tubby_ranged = "Take the gold",
			ogre_magi = "Reach for the Chest (100-1000 gold)", tonko_caster = "Area of Effect augment",
			tonko_other = "Cooldown Reduction augment", bashy = "Take the gold", splashy = "Take the gold",
			zappy_caster = "Spell Amplification augment", zappy_other = "Magic Resistance augment",
			life_broker = "Don't trade lives", augment_smith = "Fill sockets on an item you won't sell",
			augment_tuner = "Tune augments onto your main spell", scrappy = "Only scrap an item you've outgrown",
			ditto = "Duplicate on the item with main-spell augments", doozy = "Augment Amplifier on your best item",
			egg_keeper = "Take the egg, turn it in after the boss", rubick = "Buy the Tome of Aghanim",
			souvenir = "Best souvenir: %s (%s tier)",
			scope_augment = "Training Scope: take the rare/legendary augment, not a new souvenir",
		},
	},
	ru = {
		group = "Помощник сборки", enable = "Включить",
		enable_tip = "Показывает винрейты, гайд, сувениры и подсказки в лавке.\nНужен для авто-закупа бота.",
		profile = "Лог таймингов", profile_tip = "Пишет в консоль время разбора лавки и отрисовки каждые 5с.",
		survivability = "Упор в выживаемость",
		survivability_tip = "Приоритет на HP, броню, резист и вампиризм при авто-закупе.",
		max_lives = "Держать жизни по цели",
		max_lives_tip = "Покупает жизни на обычных этапах до «Сердец на обычных раундах».\nПеред боссами — до «Сердец перед боссом» (максимум 4).\nВыключить, чтобы копить на предметы (можно оставить покупку только перед боссами).",
		target_lives = "Сердца на обычных раундах",
		target_lives_tip = "Сколько сердец держать между обычными раундами (0-4; 0 = не покупать на обычных этапах).",
		target_lives_boss = "Сердца перед боссом",
		target_lives_boss_tip = "Сколько сердец иметь перед каждым боссом и в финальной лавке (0-4, максимум 4).",
		boss_lives = "Жизни только перед боссом",
		boss_lives_tip = "Когда «Держать жизни по цели» выключено: не покупать жизни на обычных этапах, но добирать до «Сердец перед боссом» перед каждым боссом.",
		auto_reroll = "Авто-реролл",
		auto_reroll_tip = "Обновляет лавку при хорошем запасе золота и слабых слотах.",
		auto_pin = "Авто-закреп",
		auto_pin_tip = "Закрепляет нужные и начатые предметы перед рероллом.",
		pinned_badge = "ЗАКРЕП",
		save_for = "Копить на", life = "Жизнь", advice = "Помощник сборки", nothing = "Ничего лучше ваших предметов",
		why_copy = "копия: эффект не складывается", why_cant = "не хватает", why_have_shard = "шард уже есть",
		why_life = "жизни %d/%d", why_tier = "ранг %s", recommended = "берите это", plan_title = "Сборка",
		worth_price = "ценность %s · цена %s", socket_short = "в", reroll_chip = "Обновить лавку · %d",
		buy_n = "КУПИТЬ %d", best_buy = "Лучшая покупка", also_buy = "Тоже стоит взять", worse_than = "хуже вашего %s",
		not_now = "сейчас не стоит", sock_place = "лучше сюда", sock_swap = "заменить эту",
		sock_park = "в запас (не работает)", sock_keep = "пока оставьте в запасе",
		sock_inactive = "в рюкзаке: примочки выкл.", core = "основной", core_share = "ОСНОВНОЙ · У %d%% ПОБЕДИТЕЛЕЙ", core_part = "ЧАСТЬ", win_word = "побед", of_winners = "% победителей", wr_caption = "% побед", usually_on = "победители ставят сюда", runs = "игр: %d", best_pick = "ЛУЧШИЙ ВЫБОР", guide = "ГАЙД ПО СБОРКЕ", guide_custom = "Свой RU-гайд", guide_custom_tip = "Рисует дополнительную локализованную панель сборки справа от окна магазина.\nВыключи, чтобы не было второй панели поверх гайда игры.", core_items = "ОСНОВНЫЕ ПРЕДМЕТЫ", situational = "ПО СИТУАЦИИ", augments_title = "ПРИМОЧКИ", souvenirs_title = "СУВЕНИРЫ", skills_title = "ПРОКАЧКА", games_n = "игр: %d", all_diff = "все сложности", no_data = "пока нет данных", win_runs = "побед · игр: %d", picked_word = "берут", aug_great = "топ прим.", aug_good = "примочка", aug_weak = "слаб. прим.", aug_curse = "проклятие",
		npc_hint = {
			scroll_dealer = "Случайная примочка", tubby_melee = "Рост (+25% здоровья)", tubby_ranged = "Взять золото",
			ogre_magi = "Открыть шкатулку (100-1000 золота)", tonko_caster = "Примочка на радиус",
			tonko_other = "Примочка на перезарядку", bashy = "Взять золото", splashy = "Взять золото",
			zappy_caster = "Примочка на усиление заклинаний", zappy_other = "Примочка на сопротивление магии",
			life_broker = "Не менять жизни", augment_smith = "Заполнить ячейки предмета, который не продадите",
			augment_tuner = "Перенастроить примочки на главный навык", scrappy = "Разбирать только ненужный предмет",
			ditto = "Копировать на предмете с примочками главного навыка", doozy = "Усилитель на лучший предмет",
			egg_keeper = "Взять яйцо и сдать после босса", rubick = "Купить Tome of Aghanim",
			souvenir = "Лучший сувенир: %s (ранг %s)",
			scope_augment = "Training Scope: берём редкую/легендарную примочку, а не новый сувенир",
		},
	},
}

local language_setting = Menu.Find("SettingsHidden", "", "", "", "Main", "Language")
local language_name = language_setting and language_setting:List()[language_setting:Get() + 1]
local language_code = language_name and language_name:match("%a+")
local S = TEXT[language_code] or TEXT.en
--#endregion

--#region Menu
local menu = PAGES.group(PAGES.shop, "Build Helper")
menu:ForceLocalization(language_code == "ru" and "Подсказки" or "Overlay")
local ui = {}
do
	ui.enable = menu:Find("Enable") or menu:Switch("Enable", true, "\u{f0ad}")
	ui.enable:ForceLocalization(language_code == "ru" and "Включить" or "Enable")
	ui.enable:ToolTip(S.enable_tip)
	ui.refresh_stats = menu:Find("Refresh Stats") or menu:Button("Refresh Stats", function() end)
	ui.refresh_stats:SetCallback(function()
		if STATS and STATS.force_refresh then STATS.force_refresh() end
	end)
	ui.refresh_stats:ForceLocalization(language_code == "ru" and "Обновить статистику" or "Refresh Stats")
	ui.refresh_stats:ToolTip(language_code == "ru"
		and "Загрузить свежую статистику сборок и винрейтов."
		or "Re-download latest replay stats and item builds.")

	local ab_menu = PAGES.group(PAGES.shop, "Auto-Buy")
	ab_menu:ForceLocalization(language_code == "ru" and "Авто-закуп" or "Auto-Buy")
	ui.max_lives = ab_menu:Find("Max Lives First") or ab_menu:Switch("Max Lives First", true, "\u{f21e}")
	ui.max_lives:ForceLocalization(S.max_lives)
	ui.max_lives:ToolTip(S.max_lives_tip)
	local life_gear = ui.max_lives:Gear("Lives Settings")
	local old_tl = life_gear:Find("Target Lives")
	if old_tl and old_tl.Visible then pcall(old_tl.Visible, old_tl, false) end
	local old_th = life_gear:Find("Target Hearts")
	if old_th and old_th.Visible then pcall(old_th.Visible, old_th, false) end
	ui.target_lives = life_gear:Find("Hearts Regular") or life_gear:Slider("Hearts Regular", 0, 4, 2, "%d")
	ui.target_lives:Icon("\u{f004}")
	ui.target_lives:ForceLocalization(S.target_lives)
	ui.target_lives:ToolTip(S.target_lives_tip)
	ui.target_lives_boss = life_gear:Find("Hearts Boss") or life_gear:Slider("Hearts Boss", 0, 4, 4, "%d")
	ui.target_lives_boss:Icon("\u{f004}")
	ui.target_lives_boss:ForceLocalization(S.target_lives_boss)
	ui.target_lives_boss:ToolTip(S.target_lives_boss_tip)
	ui.boss_lives = ab_menu:Find("Lives Only Before Boss") or ab_menu:Switch("Lives Only Before Boss", true, "\u{f6e2}")
	ui.boss_lives:ForceLocalization(S.boss_lives)
	ui.boss_lives:ToolTip(S.boss_lives_tip)
	local function sync_lives_vis()
		local show_boss = not (ui.max_lives and ui.max_lives:Get() == true)
		if ui.boss_lives and ui.boss_lives.Visible then pcall(ui.boss_lives.Visible, ui.boss_lives, show_boss) end
	end
	ui.max_lives:SetCallback(sync_lives_vis)
	sync_lives_vis()
	ui.survivability = ab_menu:Find("Favor Survivability") or ab_menu:Switch("Favor Survivability", false, "\u{f004}")
	ui.survivability:ForceLocalization(S.survivability)
	ui.survivability:ToolTip(S.survivability_tip)
	ui.auto_pin = ab_menu:Find("Auto-Pin Build Items") or ab_menu:Switch("Auto-Pin Build Items", true, "\u{f08d}")
	ui.auto_pin:ForceLocalization(S.auto_pin)
	ui.auto_pin:ToolTip(S.auto_pin_tip)
	ui.auto_reroll = ab_menu:Find("Auto-Reroll Shop") or ab_menu:Switch("Auto-Reroll Shop", true, "\u{f021}")
	ui.auto_reroll:ForceLocalization(S.auto_reroll)
	ui.auto_reroll:ToolTip(S.auto_reroll_tip)
	ui.custom_guide = ab_menu:Find("Custom RU Guide Panel") or ab_menu:Switch("Custom RU Guide Panel", false, "\u{f2be}")
	ui.custom_guide:ForceLocalization(S.guide_custom)
	ui.custom_guide:ToolTip(S.guide_custom_tip)

	local dbg_menu = PAGES.group(PAGES.shop, "Shop Debug")
	dbg_menu:ForceLocalization(language_code == "ru" and "Отладка" or "Debug")
	ui.profile = dbg_menu:Find("Profile Shop Performance") or dbg_menu:Switch("Profile Shop Performance", false, "\u{f201}")
	ui.profile:ForceLocalization(S.profile)
	ui.profile:ToolTip(S.profile_tip)
end

local font = Render.LoadFont("Inter", Enum.FontCreate.FONTFLAG_ANTIALIAS, 600)

-- cached text widths
local sizes, sizes_n = {}, 0
---@param size number
---@param text string
---@return Vec2
local function measure(size, text)
	local key = size .. "\0" .. text
	local v = sizes[key]
	if v then return v end
	if sizes_n > 4000 then sizes, sizes_n = {}, 0 end
	v = Render.TextSize(font, size, text)
	sizes[key] = v
	sizes_n = sizes_n + 1
	return v
end
--#endregion

--#region Data
-- @generated by research/dark_carnival/tools
local HERO_PLAN = __require("assets.hero_plan")
local SOUVENIR_TIER = {
	adepts_talon = "B", admirals_cutlass = "B", aether_echoes = "A", aggrons_lucky_tibia = "A", arcane_bolt = "A",
	arctic_coat = "S", attunement_core = "B", autocannon = "S", aviators_radio = "A", bandits_net = "A",
	barbed_plate = "A", bear_scouts_sash = "A", behemoths_sinew = "A", berserkers_blood = "B", berserkers_kit = "A",
	blade_dance = "A", bladed_fletchettes = "B", blastfire_wraith = "A", bloody_stew = "B", bombastic_ordnance = "A",
	bone_guard = "B", boomstick = "A", bottomless_gullet = "B", brightest_core = "S", bristleback = "B",
	bronze_legion_emblem = "S", captains_wheel = "S", caustic_finale = "A", celestial_saddle = "A",
	chaotic_sacrifice = "B", chilling_cane = "A", claddish_cutlass = "A", clasureme_cloak = "B", cluster_charge = "S",
	colosseum = "A", commanders_warhorn = "A", conifer_caltrops = "B", counter_helix = "A", curiosity = "C",
	damathryx_belt = "C", dancing_dragon = "C", dark_rift_scythe = "A", deadeye_flintlocks = "A", death_ward = "A",
	deploy_turrets = "A", dezun_charm = "B", dimensional_blade = "A", dirty_claws = "A", double_bubble = "B",
	dragon_shells = "A", drum_magazine = "B", eldwurms_heart = "A", emberfall_gauntlets = "B",
	executioners_whetstone = "B", false_prophets_manuscripts = "C", fatal_bonds = "A", fatespinners_threads = "B",
	fire_remnant = "C", flak_bombs = "S", flux_repulsor = "A", frenzied_whistle = "A", frogling_flippers = "A",
	froglings = "B", frostbite_skull = "A", frostbound_compass = "A", frosty_locket = "A", gatling_core = "B",
	goblins_greed = "A", gorgons_gem = "B", gravediggers_cloak = "B", gummy_vitamin = "B", healing_hammer = "B",
	healing_ward = "D", heavy_dice = "A", hexbloom_orchid = "A", holy_persuasion = "C", hypnotic_salts = "B",
	imperators_regalia = "B", ishkafels_kaleidoscope = "A", jaw_of_the_vile = "S", juxtapose = "B",
	kazurai_katana = "A", kraken_shell = "A", kraws_old_faithful = "B", legion_standard = "B", lifeline_chain = "C",
	lightning_hands = "A", mark = "B", medic_spring = "D", meteoric_lodestone = "S", miasma_fang = "A",
	miniature_igloo = "B", moon_glaive = "S", moonlit_fletching = "B", moonstrider_saddle = "C", napalm_array = "S",
	nesting_urn = "A", nishai_totem = "S", nothl_sigil = "B", old_pebble = "A", overload = "S", oyo_malt_draught = "B",
	planeshifting_gauntlets = "B", pocket_mirror = "A", porters_gauntlets = "A", prayer_beads = "C",
	proximity_mine = "B", purification = "B", pyrebrand = "B", pyromancers_flint = "A", quantum_knuckles = "A",
	rage_band = "B", raging_rotor = "A", rampage_paws = "A", red_mist_war_drum = "S", resonant_uchigatana = "A",
	resounding_gong = "A", restless_round = "B", revenant_charm = "A", reverberating_gloves = "B", rift_aid_kit = "C",
	rocket_rig = "A", royal_escort_sash = "B", runic_infusion = "B", sanctified_shroud = "B", sawed_off_barrel = "A",
	scattering_prism = "S", sea_legs = "A", seed_repeater = "A", serpent_locket = "B", shadow_wave = "B",
	shadowhawks_charm = "B", sharp_shredders = "A", shopkeepers_favor = "A", shukuchi = "C", side_gunner = "A",
	smoldering_soul = "A", solar_mirror = "C", spare_coil = "B", spectral_prowlers = "B", spiteblood_gland = "B",
	splintered_bolt = "A", spread_shooter = "A", springstep_boots = "B", squirrel_scope = "A", starcallers_sight = "S",
	stomping_metronome = "B", stonehall_gauntlet = "A", stormcrafters_armor = "B", strygwyrs_tooth = "A",
	sugarsnaps = "C", sun_beam = "B", sunbreeze_twine = "B", sunburst_quiver = "B", supernova = "C",
	swan_song_score = "A", tag_team = "B", tailwind = "B", tempest_wraps = "A", tether = "B", tiny_boat = "A",
	total_rebuke = "A", training_scope = "B", trample_hooves = "A", trick_hatchets = "A", unicycle = "D",
	veil_of_avernus = "A", veilwalkers_shroud = "B", warped_saw = "A", wheel_of_fortune = "A", whirling_death = "A",
	whirlwind_rig = "S", wild_raptors = "S", wingmans_badge = "S", wisp_spirits = "A", wizards_staff = "B",
}
local OPTION_TITLES = {
	scroll_dealer_random_affix = {"Random Augment", "Случайное улучшение", "Случайная примочка", "Случайный аффикс", "Случайный свиток"},
	tubby_grow = {"Grow Augment", "Примочка роста", "Увеличение", "Рост", "Усилить улучшение", "Вырастить"},
	tubby_gold = {"Take the Gold", "Золото", "Взять золото", "Забрать золото"},
	ogre_magi_random_gold = {"Reach for the Chest", "Открыть шкатулку", "Потянуться к сундуку", "Открыть сундук"},
	tonko_aoe_bonus = {"Area of Effect Augment", "Область действия", "Радиус", "Улучшение радиуса"},
	tonko_cooldown_reduction = {"Cooldown Reduction Augment", "Перезарядка", "Снижение перезарядки", "Уменьшение перезарядки"},
	bashy_gold = {"Take the Gold", "Золото", "Взять золото", "Забрать золото"},
	splashy_gold = {"Take the Gold", "Золото", "Взять золото", "Забрать золото"},
	zappy_spell_amp = {"Spell Amplification Augment", "Усиление заклинаний", "Урон от заклинаний"},
	zappy_magic_resistance = {"Magic Resistance Augment", "Сопротивление магии", "Сопротивление магическому урону"},
	augment_smith_fill = {"Fill Augment Slots", "Заполнить слоты примочек", "Заполнить ячейки примочек", "Заполнить гнёзда примочек", "Вставить примочки", "Заполнить ячейки", "Заполнить слоты", "Заполнить гнёзда"},
	augment_tuner_reroll = {"Tune Augments", "Reroll Augments", "Настроить примочки", "Настройка примочек", "Перенастроить примочки", "Перековать примочки", "Сменить примочку", "Изменить примочку", "Улучшить примочку", "Подкрутить примочки", "Настроить улучшения", "Перековать", "Перенастроить"},
	ditto_duplicate = {"Duplicate Augment", "Дублировать примочку", "Скопировать примочку", "Копия примочки", "Дублировать", "Скопировать", "Копия улучшения"},
	doozy_universal_amplifier = {"Augment Amplifier", "Усилитель примочек", "Универсальный усилитель примочек", "Усилитель улучшений", "Универсальный усилитель"},
	doozy_item_extra_charge = {"+1 Item Charge augment", "Примочка +1 заряд", "+1 заряд", "Дополнительный заряд"},
	egg_keeper_take_egg = {"Take the Egg", "Accept the Egg", "Carry the Egg", "Hold the Egg", "Взять яйцо", "Забрать яйцо", "Принять яйцо", "Взять"},
	egg_keeper_turn_in_egg = {"TURN IN THE EGG", "Hand in the Egg", "Return the Egg", "Give the Egg", "Hatch the Egg", "СДАТЬ ЯЙЦО", "ВЕРНУТЬ ЯЙЦО", "ОТДАТЬ ЯЙЦО", "ПЕРЕДАТЬ ЯЙЦО", "ВЫСИДЕТЬ ЯЙЦО", "ОТДАТЬ", "СДАТЬ"},
	rubick_buy_item_dark_carnival_tome_of_aghanim = {"Buy a Tome of Aghanim", "Купить Tome of Aghanim", "Книга Аганима", "Купить книгу Аганима", "Фолиант Аганима"},
}
-- shop card titles, upper-cased, EN and RU, to item names
local ITEM_BY_TITLE = {
	-- 7.41 / 7.42 component items missing from older generated table (fixes Arcane Boots, Blade Mail, Gleipnir, etc.)
	["WIZARD HAT"] = "item_wizard_hat",
	["WIZARD'S HAT"] = "item_wizard_hat",
	["ШЛЯПА ВОЛШЕБНИКА"] = "item_wizard_hat",
	["КОЛПАК ВОЛШЕБНИКА"] = "item_wizard_hat",
	["SHAWL"] = "item_shawl",
	["ШАЛЬ"] = "item_shawl",
	["SPLINTMAIL"] = "item_splintmail",
	["ПЛАСТИНЧАТАЯ КОЛЬЧУГА"] = "item_splintmail",
	["ЛАМЕЛЛЯРНЫЙ ДОСПЕХ"] = "item_splintmail",
	["CHASM STONE"] = "item_chasm_stone",
	["КАМЕНЬ БЕЗДНЫ"] = "item_chasm_stone",
	["PELT OF THE OLD WOLF"] = "item_pelt_of_the_old_wolf",
	["VAMPIRE FANGS"] = "item_vampire_fangs",
	["КЛЫКИ ВАМПИРА"] = "item_vampire_fangs",
	["DAGON 5"] = "item_dagon_5",
	["NECRONOMICON 2"] = "item_necronomicon_2",
	["NECRONOMICON 3"] = "item_necronomicon_3",
	["ABYSSAL BLADE"] = "item_abyssal_blade",
	["ABYSSAL BLADE RECIPE"] = "item_recipe_abyssal_blade",
	["ACORN SHOT TOME"] = "item_dc_acorn_shot_tome",
	["ADEPT'S TALON"] = "item_dark_carnival_relic_adepts_talon",
	["ADJACENT AMPLIFIER"] = "item_dark_carnival_affix_support_adjacent",
	["ADMIRAL'S CUTLASS"] = "item_dark_carnival_relic_admirals_cutlass",
	["AEGIS OF THE IMMORTAL"] = "item_aegis",
	["AEON DISK"] = "item_aeon_disk",
	["AEON DISK RECIPE"] = "item_recipe_aeon_disk",
	["AETHER ECHOES"] = "item_dark_carnival_relic_aether_echoes",
	["AETHER LENS"] = "item_aether_lens",
	["AETHER LENS RECIPE"] = "item_recipe_aether_lens",
	["AGGRON'S LUCKY TIBIA"] = "item_dark_carnival_relic_aggrons_lucky_tibia",
	["AGHANIM'S BLESSING"] = "item_ultimate_scepter_2",
	["AGHANIM'S BLESSING - ROSHAN"] = "item_ultimate_scepter_roshan",
	["AGHANIM'S BLESSING RECIPE"] = "item_recipe_ultimate_scepter_2",
	["AGHANIM'S BLESSING — РОШАН"] = "item_ultimate_scepter_roshan",
	["AGHANIM'S SCEPTER"] = "item_ultimate_scepter",
	["AGHANIM'S SHARD"] = "item_aghanims_shard",
	["AGHANIM'S SHARD - CONSUMABLE"] = "item_aghanims_shard_roshan",
	["AGHANIM'S SHARD CONSUMED RECIPE"] = "item_recipe_aghanims_shard_2",
	["AGHANIM'S SHARD RECIPE"] = "item_recipe_aghanims_shard",
	["AGHANIM'S SHARD — РОШАН"] = "item_aghanims_shard_roshan",
	["AGHANIM'S TOME"] = "item_dark_carnival_aghanims_tome",
	["AIUSHTHA'S PENDANT"] = "item_dark_carnival_relic_holy_persuasion",
	["ANCIENT GUARDIAN"] = "item_ancient_guardian",
	["APEX"] = "item_apex",
	["ARCANE BLINK"] = "item_arcane_blink",
	["ARCANE BLINK RECIPE"] = "item_recipe_arcane_blink",
	["ARCANE BOOTS"] = "item_arcane_boots",
	["ARCANE BOOTS RECIPE"] = "item_recipe_arcane_boots",
	["ARCANE RING"] = "item_arcane_ring",
	["ARCANIST'S ARMOR"] = "item_force_field",
	["ARCTIC COAT"] = "item_dark_carnival_relic_arctic_coat",
	["ARMLET OF MORDIGGIAN"] = "item_armlet",
	["ARMLET OF MORDIGGIAN RECIPE"] = "item_recipe_armlet",
	["ASCETIC'S CAP"] = "item_ascetic_cap",
	["ASSAULT CUIRASS"] = "item_assault",
	["ASSAULT CUIRASS RECIPE"] = "item_recipe_assault",
	["ATTUNEMENT CORE"] = "item_dark_carnival_relic_attunement_core",
	["AUGMENT"] = "item_dark_carnival_enchantment_paper",
	["AUGMENT AMPLIFIER"] = "item_dark_carnival_affix_support_all",
	["AUGMENT DUPLICATOR"] = "item_dark_carnival_socket_tool_duplicate",
	["AUGMENT EXTRACTOR"] = "item_dark_carnival_socket_tool_extract",
	["AUGMENT UPGRADER"] = "item_dark_carnival_socket_tool_upgrade",
	["AUTOCANNON"] = "item_dark_carnival_relic_autocannon",
	["AVIANA'S FEATHER"] = "item_avianas_feather",
	["AVIATOR'S RADIO"] = "item_dark_carnival_relic_aviators_radio",
	["AXE"] = "item_dark_carnival_relic_counter_helix",
	["AZIYOG SCYTHE"] = "item_dark_carnival_relic_dark_rift_scythe",
	["AZWRAITH'S SPEAR"] = "item_dark_carnival_relic_juxtapose",
	["BAG OF GOLD"] = "item_furion_gold_bag",
	["BALL OF LIGHT"] = "item_dark_carnival_relic_wisp_spirits",
	["BALLISTA"] = "item_dc_ballista",
	["BALLISTA RECIPE"] = "item_recipe_dc_ballista",
	["BAND OF ELVENSKIN"] = "item_boots_of_elves",
	["BANDIT'S ARBALEST"] = "item_dc_bandits_arbalest",
	["BANDIT'S NET"] = "item_dark_carnival_relic_bandits_net",
	["BARBED PLATE"] = "item_dark_carnival_relic_barbed_plate",
	["BATTLE FURY"] = "item_bfury",
	["BATTLE FURY RECIPE"] = "item_recipe_bfury",
	["BEAR SCOUT'S SASH"] = "item_dark_carnival_relic_bear_scouts_sash",
	["BEHEMOTH'S SINEW"] = "item_dark_carnival_relic_behemoths_sinew",
	["BELOVED MEMORY"] = "item_dc_ofrenda",
	["BELT OF STRENGTH"] = "item_belt_of_strength",
	["BERSERKER'S KIT"] = "item_dark_carnival_relic_berserkers_kit",
	["BLACK GRIMOIRE\\N(WARLOCK)"] = "item_black_grimoire",
	["BLACK KING BAR"] = "item_black_king_bar",
	["BLACK KING BAR RECIPE"] = "item_recipe_black_king_bar",
	["BLADE MAIL"] = "item_blade_mail",
	["BLADE MAIL RECIPE"] = "item_recipe_blade_mail",
	["BLADE OF ALACRITY"] = "item_blade_of_alacrity",
	["BLADED FLETCHETTES"] = "item_dark_carnival_relic_bladed_fletchettes",
	["BLADES OF ATTACK"] = "item_blades_of_attack",
	["BLAST RIG"] = "item_black_powder_bag",
	["BLASTFIRE WRAITH"] = "item_dark_carnival_relic_blastfire_wraith",
	["BLINK DAGGER"] = "item_blink",
	["BLITZ KNUCKLES"] = "item_blitz_knuckles",
	["BLOCK OF CHEESE"] = "item_royale_with_cheese",
	["BLOOD GRENADE"] = "item_blood_grenade",
	["BLOODSLINGER"] = "item_bloodslinger",
	["BLOODSTONE"] = "item_bloodstone",
	["BLOODSTONE RECIPE"] = "item_recipe_bloodstone",
	["BLOODTHORN"] = "item_bloodthorn",
	["BLOODTHORN RECIPE"] = "item_recipe_bloodthorn",
	["BLOODY BANNER"] = "item_dark_carnival_relic_red_mist_war_drum",
	["BLOODY STEW"] = "item_dark_carnival_relic_bloody_stew",
	["BOMBASTIC ORDNANCE"] = "item_dark_carnival_relic_bombastic_ordnance",
	["BOOK OF SHADOWS"] = "item_book_of_shadows",
	["BOOK OF THE DEAD"] = "item_necronomicon_4",
	["BOOMSTICK"] = "item_dark_carnival_relic_boomstick",
	["BOOTS OF BEARING"] = "item_boots_of_bearing",
	["BOOTS OF BEARING RECIPE"] = "item_recipe_boots_of_bearing",
	["BOOTS OF SPEED"] = "item_boots",
	["BOOTS OF TRAVEL"] = "item_travel_boots",
	["BOOTS OF TRAVEL 2"] = "item_travel_boots_2",
	["BOOTS OF TRAVEL RECIPE"] = "item_recipe_travel_boots",
	["BOTTLE"] = "item_bottle",
	["BOTTOMLESS GULLET"] = "item_dark_carnival_relic_bottomless_gullet",
	["BRACER"] = "item_bracer",
	["BRACER RECIPE"] = "item_recipe_bracer",
	["BRIGHT FEATHER"] = "item_dark_carnival_relic_sun_beam",
	["BRIGHTEST CORE"] = "item_dark_carnival_relic_brightest_core",
	["BROADSWORD"] = "item_broadsword",
	["BRONZE LEGION EMBLEM"] = "item_dark_carnival_relic_bronze_legion_emblem",
	["BRONZE LEGION GAUNTLETS"] = "item_dc_bronze_legion_gauntlets",
	["BROOM HANDLE"] = "item_broom_handle",
	["BROOM HANDLE RECIPE"] = "item_recipe_broom_handle",
	["BUCKLER"] = "item_buckler",
	["BUCKLER RECIPE"] = "item_recipe_buckler",
	["BULLWHIP"] = "item_bullwhip",
	["BULUPHONT'S AUREAL HALO"] = "item_dark_carnival_relic_resounding_gong",
	["BUSHWHACK TOME"] = "item_dc_bushwhack_tome",
	["BUTTERFLY"] = "item_butterfly",
	["CADUCEUS"] = "item_caduceus",
	["CADUCEUS RECIPE"] = "item_recipe_caduceus",
	["CALMING MASK"] = "item_dark_carnival_relic_healing_ward",
	["CAPTAIN'S WHEEL"] = "item_dark_carnival_relic_captains_wheel",
	["CELESTIAL SADDLE"] = "item_dark_carnival_relic_celestial_saddle",
	["CHAINMAIL"] = "item_chainmail",
	["CHAOTIC SACRIFICE"] = "item_dark_carnival_relic_chaotic_sacrifice",
	["CHEESE"] = "item_cheese",
	["CHILLING CANE"] = "item_dark_carnival_relic_chilling_cane",
	["CIRCLET"] = "item_circlet",
	["CIRCLET OF THE OMNISCIENCE"] = "item_dark_carnival_relic_purification",
	["CLADDISH CUTLASS"] = "item_dark_carnival_relic_claddish_cutlass",
	["CLARITY"] = "item_clarity",
	["CLASZUREME CLOAK"] = "item_dark_carnival_relic_clasureme_cloak",
	["CLAYMORE"] = "item_claymore",
	["CLOAK"] = "item_cloak",
	["CLOAK OF FLAMES"] = "item_cloak_of_flames",
	["CLUMSY NET"] = "item_clumsy_net",
	["CLUSTER BOMB"] = "item_dc_cluster_bomb",
	["CLUSTER CHARGE"] = "item_dark_carnival_relic_cluster_charge",
	["COLOSSEUM"] = "item_dark_carnival_relic_colosseum",
	["COMMANDER'S WARHORN"] = "item_dark_carnival_relic_commanders_warhorn",
	["CONIFER CALTROPS"] = "item_dark_carnival_relic_conifer_caltrops",
	["CONJURER'S CATALYST"] = "item_dc_conjurers_catalyst",
	["CONSECRATED WRAPS"] = "item_consecrated_wraps",
	["CONSECRATED WRAPS RECIPE"] = "item_recipe_consecrated_wraps",
	["CORNUCOPIA"] = "item_cornucopia",
	["CRAGGY COAT"] = "item_craggy_coat",
	["CRELLA'S CROZIER"] = "item_crellas_crozier",
	["CRELLA'S CROZIER RECIPE"] = "item_recipe_crellas_crozier",
	["CRIMSON GUARD"] = "item_crimson_guard",
	["CRIMSON GUARD RECIPE"] = "item_recipe_crimson_guard",
	["CROWN"] = "item_crown",
	["CRUSADER'S SABATONS"] = "item_dc_crusaders_sabatons",
	["CRYSTALYS"] = "item_lesser_crit",
	["CRYSTALYS RECIPE"] = "item_recipe_lesser_crit",
	["DAEDALUS"] = "item_greater_crit",
	["DAEDALUS RECIPE"] = "item_recipe_greater_crit",
	["DAGON"] = "item_dagon",
	["DAGON RECIPE"] = "item_recipe_dagon",
	["DAMATHRYX' BELT"] = "item_dark_carnival_relic_damathryx_belt",
	["DANDELION AMULET"] = "item_dandelion_amulet",
	["DEADEYE FLINTLOCKS"] = "item_dark_carnival_relic_deadeye_flintlocks",
	["DEMOLITIONIST'S BOOTS"] = "item_dc_demolitionists_boots",
	["DEMOLITIONIST'S BOOTS RECIPE"] = "item_recipe_dc_demolitionists_boots",
	["DEMON EDGE"] = "item_demon_edge",
	["DESOLATOR"] = "item_desolator",
	["DEVIL'S WILL"] = "item_dc_devils_will",
	["DEVIL'S WILL RECIPE"] = "item_recipe_dc_devils_will",
	["DEZUN CHARM"] = "item_dark_carnival_relic_dezun_charm",
	["DIADEM"] = "item_diadem",
	["DIFFUSAL BLADE"] = "item_diffusal_blade",
	["DIFFUSAL BLADE RECIPE"] = "item_recipe_diffusal_blade",
	["DIMENSIONAL BLADE"] = "item_dark_carnival_relic_dimensional_blade",
	["DIRTY CLAWS"] = "item_dark_carnival_relic_dirty_claws",
	["DISGRACED REGALIA"] = "item_dc_divine_regalia_broken",
	["DISPERSER"] = "item_disperser",
	["DISPERSER RECIPE"] = "item_recipe_disperser",
	["DIVINE RAPIER"] = "item_rapier",
	["DIVINE RAPIER RECIPE"] = "item_recipe_rapier",
	["DIVINE REGALIA"] = "item_dc_divine_regalia",
	["DOUBLE BUBBLE"] = "item_dark_carnival_relic_double_bubble",
	["DOUBLOON"] = "item_doubloon",
	["DRAGON LANCE"] = "item_dragon_lance",
	["DRAGON LANCE RECIPE"] = "item_recipe_dragon_lance",
	["DRAGON SCALE"] = "item_dragon_scale",
	["DRAGON SHELLS"] = "item_dark_carnival_relic_dragon_shells",
	["DRAGON WINGS"] = "item_dark_carnival_relic_dancing_dragon",
	["DRUM MAGAZINE"] = "item_dark_carnival_relic_drum_magazine",
	["DRUM OF ENDURANCE"] = "item_ancient_janggo",
	["DRUM OF ENDURANCE RECIPE"] = "item_recipe_ancient_janggo",
	["DUST OF APPEARANCE"] = "item_dust",
	["EAGLESONG"] = "item_eagle",
	["ECHO SABRE"] = "item_echo_sabre",
	["ELDRITCH"] = "item_dark_carnival_affix_eldritch_agility",
	["ELDWURM'S EDDA"] = "item_eldwurms_edda",
	["ELIXIR"] = "item_elixer",
	["ELVEN TUNIC"] = "item_dc_elven_tunic",
	["ELVEN TUNIC RECIPE"] = "item_recipe_dc_elven_tunic",
	["ENCHANTED MANGO"] = "item_enchanted_mango",
	["ENCHANTED QUIVER"] = "item_dc_enchanted_quiver",
	["ENCHANTED QUIVER RECIPE"] = "item_recipe_dc_enchanted_quiver",
	["ENERGY BOOSTER"] = "item_energy_booster",
	["ESSENCE DISTILLER"] = "item_essence_distiller",
	["ESSENCE DISTILLER RECIPE"] = "item_recipe_essence_distiller",
	["ETERNAL SHROUD"] = "item_eternal_shroud",
	["ETERNAL SHROUD RECIPE"] = "item_recipe_eternal_shroud",
	["ETHEREAL BLADE"] = "item_ethereal_blade",
	["ETHEREAL BLADE RECIPE"] = "item_recipe_ethereal_blade",
	["EUL'S SCEPTER OF DIVINITY"] = "item_cyclone",
	["EUL'S SCEPTER RECIPE"] = "item_recipe_cyclone",
	["EX MACHINA"] = "item_ex_machina",
	["EXECUTIONER'S WHETSTONE"] = "item_dark_carnival_relic_executioners_whetstone",
	["EXPLOSIVE BOOTS"] = "item_dark_carnival_relic_proximity_mine",
	["EXPLOSIVE SPRING"] = "item_dc_explosive_spring",
	["EXPLOSIVE SPRING RECIPE"] = "item_recipe_dc_explosive_spring",
	["EYE OF SKADI"] = "item_skadi",
	["EYE OF SKADI RECIPE"] = "item_recipe_skadi",
	["EYE OF THE VIZIER"] = "item_eye_of_the_vizier",
	["FADED BROACH"] = "item_faded_broach",
	["FAE GRENADE"] = "item_paintball",
	["FAERIE FIRE"] = "item_faerie_fire",
	["FAIRY'S TRINKET"] = "item_mysterious_hat",
	["FAIRY'S TRINKET RECIPE"] = "item_recipe_dc_fairy_trinket",
	["FALCON BLADE"] = "item_falcon_blade",
	["FALCON BLADE RECIPE"] = "item_recipe_falcon_blade",
	["FALSE PROPHET'S MANUSCRIPTS"] = "item_dark_carnival_relic_false_prophets_manuscripts",
	["FATESPINNER'S THREADS"] = "item_dark_carnival_relic_fatespinners_threads",
	["FISHING POLE"] = "item_dark_carnival_relic_kraken_shell",
	["FLAK BOMBS"] = "item_dark_carnival_relic_flak_bombs",
	["FLAMEWEAVER'S SPARK"] = "item_dark_carnival_relic_pyromancers_flint",
	["FLICKER"] = "item_flicker",
	["FLIGHTLESS TACHI"] = "item_dark_carnival_kazurai_katana",
	["FLUFFY HAT"] = "item_fluffy_hat",
	["FLUX CAPACITOR"] = "item_dark_carnival_relic_flux_repulsor",
	["FORCE BOOTS"] = "item_dc_force_boots",
	["FORCE BOOTS RECIPE"] = "item_recipe_dc_force_boots",
	["FORCE STAFF"] = "item_force_staff",
	["FORCE STAFF RECIPE"] = "item_recipe_force_staff",
	["FOREBEARER'S FORTUNE"] = "item_ofrenda_pledge",
	["FRAGILE EGG"] = "item_dark_carnival_fragile_egg",
	["FRENZIED WHISTLE"] = "item_dark_carnival_relic_frenzied_whistle",
	["FROGLING BELL"] = "item_dark_carnival_relic_froglings",
	["FROGLING FLIPPERS"] = "item_dark_carnival_relic_frogling_flippers",
	["FROSTBURN SKULL"] = "item_dark_carnival_relic_frostbite_skull",
	["FROSTY LOCKET"] = "item_dark_carnival_relic_frosty_locket",
	["FUNDAMENTAL THREADS"] = "item_dark_carnival_relic_tether",
	["FUSION RUNE"] = "item_fusion_rune",
	["GASTER'S FOCUSING LENS"] = "item_dark_carnival_relic_emberfall_gauntlets",
	["GATLING CORE"] = "item_dark_carnival_relic_gatling_core",
	["GAUNTLETS OF STRENGTH"] = "item_gauntlets",
	["GEM OF TRUE SIGHT"] = "item_gem",
	["GHOST SCEPTER"] = "item_ghost",
	["GIANT'S RING"] = "item_dc_giants_ring",
	["GIANT'S RING RECIPE"] = "item_recipe_dc_giants_ring",
	["GLASS CANNON"] = "item_dark_carnival_affix_event_npc_glass_cannon",
	["GLEIPNIR"] = "item_gungir",
	["GLEIPNIR RECIPE"] = "item_recipe_gungir",
	["GLIMMER CAPE"] = "item_glimmer_cape",
	["GLIMMER CAPE RECIPE"] = "item_recipe_glimmer_cape",
	["GLOVES OF HASTE"] = "item_gloves",
	["GORGON'S GEM"] = "item_dark_carnival_relic_gorgons_gem",
	["GRAND MAGUS STAFF"] = "item_dark_carnival_relic_curiosity",
	["GRAVEDIGGER'S CLOAK"] = "item_dark_carnival_relic_gravediggers_cloak",
	["GREAT HEALING LOTUS"] = "item_great_famango",
	["GREATER FAERIE FIRE"] = "item_greater_faerie_fire",
	["GREATER HEALING LOTUS"] = "item_greater_famango",
	["GREATER HORN OF BATTLE"] = "item_horn_of_battle_greater",
	["GREEVIL TAFFY"] = "item_halloween_candy_corn",
	["GRIS-GRIS"] = "item_grisgris",
	["GROVE BOW"] = "item_dc_grove_bow",
	["GROVE BOW RECIPE"] = "item_recipe_dc_grove_bow",
	["GROW"] = "item_dark_carnival_affix_event_npc_tiny_grow",
	["GUARDIAN GREAVES"] = "item_guardian_greaves",
	["GUARDIAN GREAVES RECIPE"] = "item_recipe_guardian_greaves",
	["GUMMY VITAMIN"] = "item_dark_carnival_relic_gummy_vitamin",
	["HAND OF MIDAS"] = "item_hand_of_midas",
	["HAND OF MIDAS RECIPE"] = "item_recipe_hand_of_midas",
	["HARPOON"] = "item_harpoon",
	["HARPOON RECIPE"] = "item_recipe_harpoon",
	["HAVOC HAMMER"] = "item_dc_havoc_hammer",
	["HAVOC HAMMER RECIPE"] = "item_recipe_dc_havoc_hammer",
	["HEADDRESS"] = "item_headdress",
	["HEADDRESS RECIPE"] = "item_recipe_headdress",
	["HEALING LOTUS"] = "item_famango",
	["HEALING SALVE"] = "item_flask",
	["HEART OF TARRASQUE"] = "item_heart",
	["HEART OF TARRASQUE RECIPE"] = "item_recipe_heart",
	["HEAVEN'S HALBERD"] = "item_heavens_halberd",
	["HEAVEN'S HALBERD RECIPE"] = "item_recipe_heavens_halberd",
	["HEAVY DICE"] = "item_dark_carnival_relic_heavy_dice",
	["HELM OF IRON WILL"] = "item_helm_of_iron_will",
	["HELM OF THE DOMINATOR"] = "item_helm_of_the_dominator",
	["HELM OF THE DOMINATOR RECIPE"] = "item_recipe_helm_of_the_dominator",
	["HELM OF THE OVERLORD"] = "item_helm_of_the_overlord",
	["HELM OF THE OVERLORD RECIPE"] = "item_recipe_helm_of_the_overlord",
	["HEXBLOOM ORCHID"] = "item_dark_carnival_relic_hexbloom_orchid",
	["HEXED BARGIN"] = "item_dark_carnival_affix_event_npc_life_broker_shop_discount",
	["HOLY LOCKET"] = "item_holy_locket",
	["HOLY LOCKET RECIPE"] = "item_recipe_holy_locket",
	["HOOD OF DEFIANCE"] = "item_hood_of_defiance",
	["HORN OF BATTLE"] = "item_horn_of_battle",
	["HURRICANE PIKE"] = "item_hurricane_pike",
	["HURRICANE PIKE RECIPE"] = "item_recipe_hurricane_pike",
	["HYDRA'S BREATH"] = "item_hydras_breath",
	["HYDRA'S BREATH RECIPE"] = "item_recipe_hydras_breath",
	["HYPERSTONE"] = "item_hyperstone",
	["HYPNOTIC SALTS"] = "item_dark_carnival_relic_hypnotic_salts",
	["ILLUSIONIST'S CAPE"] = "item_illusionsts_cape",
	["IMP CLAW"] = "item_dc_imp_claw",
	["IMP CLAW RECIPE"] = "item_recipe_dc_imp_claw",
	["IMPERATOR'S REGALIA"] = "item_dark_carnival_relic_imperators_regalia",
	["INFUSED RAINDROPS"] = "item_infused_raindrop",
	["IRON BRANCH"] = "item_branches",
	["IRON TALON RECIPE"] = "item_recipe_iron_talon",
	["IRONWOOD NUT"] = "item_foragers_stats",
	["IRONWOOD TREE"] = "item_ironwood_tree",
	["ISHKAFEL'S KALEIDOSCOPE"] = "item_dark_carnival_relic_ishkafels_kaleidoscope",
	["ITEM ACTIVE ABILITY"] = "item_dark_carnival_affix_item_active_bonus",
	["ITEM BASE STATS"] = "item_dark_carnival_affix_item_stat_bonus",
	["ITEM EXTRA CHARGE"] = "item_dark_carnival_affix_item_extra_charge",
	["JAVELIN"] = "item_javelin",
	["JAW OF THE VILE"] = "item_dark_carnival_relic_jaw_of_the_vile",
	["KAYA"] = "item_kaya",
	["KAYA AND SANGE"] = "item_kaya_and_sange",
	["KAYA AND SANGE RECIPE"] = "item_recipe_kaya_and_sange",
	["KAYA RECIPE"] = "item_recipe_kaya",
	["KEEN BEACON"] = "item_dark_carnival_relic_deploy_turrets",
	["KEEN OPTIC"] = "item_dc_keen_optic",
	["KEEN OPTIC RECIPE"] = "item_recipe_dc_keen_optic",
	["KHANDA"] = "item_dc_khanda",
	["KHANDA RECIPE"] = "item_recipe_dc_khanda",
	["KING'S PINCER"] = "item_dark_carnival_relic_caustic_finale",
	["KRAW'S OLD FAITHFUL"] = "item_dark_carnival_relic_kraws_old_faithful",
	["LANCE OF PURSUIT"] = "item_lance_of_pursuit",
	["LEGION STANDARD"] = "item_dark_carnival_relic_legion_standard",
	["LEVIATHAN'S FISH"] = "item_tidehunter_fish",
	["LIFELINE CHAIN"] = "item_dark_carnival_relic_lifeline_chain",
	["LIGHT COLLECTOR"] = "item_light_collector",
	["LIGHTNING GENERAL'S HAT"] = "item_dark_carnival_relic_overload",
	["LINKEN'S SPHERE"] = "item_sphere",
	["LINKEN'S SPHERE RECIPE"] = "item_recipe_sphere",
	["LOOMKEEPER'S CHAUSSES"] = "item_dark_carnival_relic_shukuchi",
	["LOTUS ORB"] = "item_lotus_orb",
	["LOTUS ORB RECIPE"] = "item_recipe_lotus_orb",
	["MADSTONE BUNDLE"] = "item_madstone_bundle",
	["MAELSTROM"] = "item_maelstrom",
	["MAELSTROM RECIPE"] = "item_recipe_maelstrom",
	["MAGE SLAYER"] = "item_mage_slayer",
	["MAGE SLAYER RECIPE"] = "item_recipe_mage_slayer",
	["MAGIC STICK"] = "item_magic_stick",
	["MAGIC WAND"] = "item_magic_wand",
	["MAGIC WAND RECIPE"] = "item_recipe_magic_wand",
	["MANGO TREE"] = "item_mango_tree",
	["MANTA STYLE"] = "item_manta",
	["MANTA STYLE RECIPE"] = "item_recipe_manta",
	["MANTLE OF INTELLIGENCE"] = "item_mantle",
	["MARTYR'S PLATE"] = "item_martyrs_plate",
	["MASK OF MADNESS"] = "item_mask_of_madness",
	["MASK OF MADNESS RECIPE"] = "item_recipe_mask_of_madness",
	["MEDIC SPRING"] = "item_dark_carnival_relic_medic_spring",
	["MEKANSM"] = "item_mekansm",
	["MEKANSM RECIPE"] = "item_recipe_mekansm",
	["MERCY & GRACE"] = "item_muertas_gun",
	["METEOR HAMMER"] = "item_meteor_hammer",
	["METEOR HAMMER RECIPE"] = "item_recipe_meteor_hammer",
	["MIASMA FANG"] = "item_dark_carnival_relic_miasma_fang",
	["MINIATURE IGLOO"] = "item_dark_carnival_relic_miniature_igloo",
	["MINOTAUR HORN"] = "item_dc_minotaur_horn",
	["MINOTAUR HORN RECIPE"] = "item_recipe_dc_minotaur_horn",
	["MIRROR SHIELD"] = "item_mirror_shield",
	["MISTWOODS STRIDERS"] = "item_dc_mistwoods_striders",
	["MITHRIL HAMMER"] = "item_mithril_hammer",
	["MJOLLNIR"] = "item_mjollnir",
	["MJOLLNIR RECIPE"] = "item_recipe_mjollnir",
	["MOMENT OF COURAGE TOME"] = "item_dc_moment_of_courage_tome",
	["MONKEY KING BAR"] = "item_monkey_king_bar",
	["MONKEY KING BAR RECIPE"] = "item_recipe_monkey_king_bar",
	["MONKEY'S PAW"] = "item_dark_carnival_relic_monkeys_paw",
	["MOON SHARD"] = "item_moon_shard",
	["MOONLIT FLETCHING"] = "item_dark_carnival_relic_moonlit_fletching",
	["MOONSTRIDER SADDLE"] = "item_dark_carnival_relic_moonstrider_saddle",
	["MORBID MASK"] = "item_lifesteal",
	["MYSTIC STAFF"] = "item_mystic_staff",
	["NAPALM ARRAY"] = "item_dark_carnival_relic_napalm_array",
	["NECRONOMICON"] = "item_necronomicon",
	["NECRONOMICON RECIPE"] = "item_recipe_necronomicon",
	["NESTING URN"] = "item_dark_carnival_relic_nesting_urn",
	["NETHER SHAWL"] = "item_nether_shawl",
	["NIGHTSILVER GLAIVE"] = "item_dark_carnival_relic_moon_glaive",
	["NISHAI TOTEM"] = "item_dark_carnival_relic_nishai_totem",
	["NIVAN DICE"] = "item_dark_carnival_relic_nivan_dice",
	["NOTHL SIGIL"] = "item_dark_carnival_relic_nothl_sigil",
	["NOTHL SPEAR"] = "item_dark_carnival_relic_berserkers_blood",
	["NULL TALISMAN"] = "item_null_talisman",
	["NULL TALISMAN RECIPE"] = "item_recipe_null_talisman",
	["NULLIFIER"] = "item_nullifier",
	["NULLIFIER RECIPE"] = "item_recipe_nullifier",
	["OBLIVION PENDANT"] = "item_dark_carnival_relic_oblivion_pendant",
	["OBLIVION STAFF"] = "item_oblivion_staff",
	["OBSERVER AND SENTRY WARDS"] = "item_ward_dispenser",
	["OBSERVER WARD"] = "item_ward_observer",
	["OCEAN HEART"] = "item_ocean_heart",
	["OCTARINE CORE"] = "item_octarine_core",
	["OCTARINE CORE RECIPE"] = "item_recipe_octarine_core",
	["OCTARINE WAND"] = "item_dark_carnival_relic_octarine_wand",
	["OFRENDA"] = "item_dc_ofrenda",
	["OGRE AXE"] = "item_ogre_axe",
	["OGRE SEAL TOTEM"] = "item_dc_ogre_seal_totem",
	["OLD PEBBLE"] = "item_dark_carnival_relic_old_pebble",
	["OLYMPIAN GAUNTLETS"] = "item_dark_carnival_relic_lightning_hands",
	["ORB OF BLIGHT"] = "item_blight_stone",
	["ORB OF CORROSION"] = "item_orb_of_corrosion",
	["ORB OF CORROSION RECIPE"] = "item_recipe_orb_of_corrosion",
	["ORB OF FROST"] = "item_orb_of_frost",
	["ORB OF VENOM"] = "item_orb_of_venom",
	["ORCHID MALEVOLENCE"] = "item_orchid",
	["ORCHID MALEVOLENCE RECIPE"] = "item_recipe_orchid",
	["OVERPROTECTIVE WISPS"] = "item_dark_carnival_relic_enchantress_wisps",
	["OVERWHELMING BLINK"] = "item_overwhelming_blink",
	["OVERWHELMING BLINK RECIPE"] = "item_recipe_overwhelming_blink",
	["OVERWHELMING ODDS TOME"] = "item_dc_overwhelming_odds_tome",
	["OYO MALT DRAUGHT"] = "item_dark_carnival_relic_oyo_malt_draught",
	["PALADIN SWORD"] = "item_dc_paladin_sword",
	["PALADIN SWORD RECIPE"] = "item_recipe_dc_paladin_sword",
	["PARAGON'S HAMMER"] = "item_dark_carnival_relic_healing_hammer",
	["PARASMA"] = "item_devastator",
	["PARASMA RECIPE"] = "item_recipe_devastator",
	["PAVISE"] = "item_pavise",
	["PAVISE RECIPE"] = "item_recipe_pavise",
	["PELT OF THE OLD WOLF RECIPE"] = "item_recipe_pelt_of_the_old_wolf",
	["PENTA-EDGED SWORD"] = "item_dc_penta_edged_sword",
	["PENTA-EDGED SWORD RECIPE"] = "item_recipe_dc_penta_edged_sword",
	["PERSEVERANCE"] = "item_pers",
	["PHASE BOOTS"] = "item_phase_boots",
	["PHILOSOPHER'S STONE"] = "item_philosophers_stone",
	["PHOENIX ASH"] = "item_phoenix_ash",
	["PHYLACTERY"] = "item_phylactery",
	["PHYLACTERY RECIPE"] = "item_recipe_phylactery",
	["PIPE OF INSIGHT"] = "item_pipe",
	["PIPE OF INSIGHT RECIPE"] = "item_recipe_pipe",
	["PLANESHIFTING GAUNTLETS"] = "item_dark_carnival_relic_planeshifting_gauntlets",
	["PLATEMAIL"] = "item_platemail",
	["PLUNGE"] = "item_dark_carnival_affix_event_npc_splashy_plunge_str_agi",
	["POCKET MIRROR"] = "item_dark_carnival_relic_pocket_mirror",
	["POINT BOOSTER"] = "item_point_booster",
	["PORTER'S GAUNTLETS"] = "item_dark_carnival_relic_porters_gauntlets",
	["POSSESSED MASK"] = "item_possessed_mask",
	["POWER TREADS"] = "item_power_treads",
	["PRAYER BEADS"] = "item_dark_carnival_relic_prayer_beads",
	["PRESS THE ATTACK TOME"] = "item_dc_press_the_attack_tome",
	["PRINCE'S KNIFE"] = "item_dc_princes_knife",
	["PRINCE'S KNIFE RECIPE"] = "item_recipe_dc_princes_knife",
	["PROXIMITY MINE TOME"] = "item_dc_proximity_mine_tome",
	["PUPIL'S GIFT"] = "item_pupils_gift",
	["PYREBRAND"] = "item_dc_pyrebrand",
	["QALDIN'S PINCER"] = "item_dark_carnival_relic_qaldins_pincer",
	["QUANTUM KNUCKLES"] = "item_dark_carnival_relic_quantum_knuckles",
	["QUARTERSTAFF"] = "item_quarterstaff",
	["QUELLING BLADE"] = "item_quelling_blade",
	["QUICKENING CHARM"] = "item_dc_quickening_charm",
	["QUICKENING CHARM RECIPE"] = "item_recipe_dc_quickening_charm",
	["QUICKSILVER AMULET"] = "item_quicksilver_amulet",
	["RADIANCE"] = "item_radiance",
	["RADIANCE RECIPE"] = "item_recipe_radiance",
	["RAGE BAND"] = "item_dark_carnival_relic_rage_band",
	["RAGING ROTOR"] = "item_dark_carnival_relic_raging_rotor",
	["RAMPAGE PAWS"] = "item_dark_carnival_relic_rampage_paws",
	["RAZZIL'S MIDAS TONIC"] = "item_dark_carnival_relic_goblins_greed",
	["REACTIVE TAZER TOME"] = "item_dc_reactive_tazer_tome",
	["REAVER"] = "item_reaver",
	["RECIPE: BOOK OF THE DEAD"] = "item_recipe_necronomicon_4",
	["RECIPE: FALLEN SKY"] = "item_recipe_fallen_sky",
	["RECIPE: SLIPPERS OF THE ABYSS"] = "item_recipe_slippers_of_the_abyss",
	["RECIPE: TREADS OF ERMACOR"] = "item_recipe_treads_of_ermacor",
	["RECIPE: VAMBRACE"] = "item_recipe_dc_vambrace",
	["RECIPE: WAND OF THE BRINE"] = "item_recipe_wand_of_the_brine",
	["RECIPE: WATCHER'S GAZE"] = "item_recipe_watchers_gaze",
	["REFRESHER ORB"] = "item_refresher",
	["REFRESHER ORB RECIPE"] = "item_recipe_refresher",
	["REFRESHER SHARD"] = "item_refresher_shard",
	["REPAIR KIT"] = "item_repair_kit",
	["RESONANT UCHIGATANA"] = "item_dark_carnival_relic_resonant_uchigatana",
	["RESTLESS STAGE"] = "item_dark_carnival_relic_restless_round",
	["REVENANT CHARM"] = "item_dark_carnival_relic_revenant_charm",
	["REVENANT'S TOME"] = "item_dc_revenants_tome",
	["REVERBERATING GLOVES"] = "item_dark_carnival_relic_reverberating_gloves",
	["RIFT AID KIT"] = "item_dark_carnival_relic_rift_aid_kit",
	["RIFTSHADOW CRYSTAL"] = "item_dark_carnival_relic_riftshadow_crystal",
	["RIGWARL'S BACKPLATE"] = "item_dark_carnival_relic_bristleback",
	["RING OF AQUILA"] = "item_ring_of_aquila",
	["RING OF BASILIUS"] = "item_ring_of_basilius",
	["RING OF BASILIUS RECIPE"] = "item_recipe_ring_of_basilius",
	["RING OF HEALTH"] = "item_ring_of_health",
	["RING OF PROTECTION"] = "item_ring_of_protection",
	["RING OF REGEN"] = "item_ring_of_regen",
	["RING OF TARRASQUE"] = "item_ring_of_tarrasque",
	["RISTUL'S DEVOTION"] = "item_ristuls_devotion",
	["RISTUL'S DEVOTION RECIPE"] = "item_recipe_ristuls_devotion",
	["RIZZRAK'S SAW"] = "item_dark_carnival_relic_whirling_death",
	["ROBE OF THE MAGI"] = "item_robe",
	["ROCKET RIG"] = "item_dark_carnival_relic_rocket_rig",
	["ROD OF ATOS"] = "item_rod_of_atos",
	["ROD OF ATOS RECIPE"] = "item_recipe_rod_of_atos",
	["ROSHAN'S BANNER"] = "item_roshans_banner",
	["ROYAL ESCORT SASH"] = "item_dark_carnival_relic_royal_escort_sash",
	["ROYAL JELLY"] = "item_royal_jelly",
	["RUNE CACHE"] = "item_dark_carnival_relic_runic_infusion",
	["SABATONS OF MORDIGGIAN"] = "item_berserkers_sabatons",
	["SACRED RELIC"] = "item_relic",
	["SADRON'S FOURFOLD SPLINTER"] = "item_dark_carnival_relic_frostbound_compass",
	["SAFETY BUBBLE"] = "item_safety_bubble",
	["SAGE'S MASK"] = "item_sobi_mask",
	["SANCTIFIED SHROUD"] = "item_dark_carnival_relic_sanctified_shroud",
	["SANGE"] = "item_sange",
	["SANGE AND YASHA"] = "item_sange_and_yasha",
	["SANGE RECIPE"] = "item_recipe_sange",
	["SATANIC"] = "item_satanic",
	["SATANIC RECIPE"] = "item_recipe_satanic",
	["SAWED-OFF BARREL"] = "item_dark_carnival_relic_sawed_off_barrel",
	["SCATTERING PRISM"] = "item_dark_carnival_relic_scattering_prism",
	["SCROLL OF AGHANIM"] = "item_dark_carnival_scroll_of_aghanim",
	["SCRYING SHOVEL"] = "item_ofrenda_shovel",
	["SCURRY TOME"] = "item_dc_scurry_tome",
	["SCYTHE OF VYSE"] = "item_sheepstick",
	["SCYTHE OF VYSE RECIPE"] = "item_recipe_sheepstick",
	["SEA LEGS"] = "item_dark_carnival_relic_sea_legs",
	["SEED REPEATER"] = "item_dark_carnival_relic_seed_repeater",
	["SEEDS OF SERENITY"] = "item_seeds_of_serenity",
	["SEER STONE"] = "item_seer_stone",
	["SENTRY WARD"] = "item_ward_sentry",
	["SERPENT LOCKET"] = "item_dark_carnival_relic_serpent_locket",
	["SHADOW AMULET"] = "item_shadow_amulet",
	["SHADOW BLADE"] = "item_invis_sword",
	["SHADOW PRIEST'S CHASUBLE"] = "item_dark_carnival_relic_shadow_wave",
	["SHADOWHAWK'S CHARM"] = "item_dark_carnival_relic_shadowhawks_charm",
	["SHARP SHREDDERS"] = "item_dark_carnival_relic_sharp_shredders",
	["SHARPSHOOTER TOME"] = "item_dc_sharpshooter_tome",
	["SHIVA'S GUARD"] = "item_shivas_guard",
	["SHIVA'S GUARD RECIPE"] = "item_recipe_shivas_guard",
	["SHODO TANTO"] = "item_dark_carnival_relic_mark",
	["SHOPKEEPER VOUCHER"] = "item_dark_carnival_relic_shopkeeper_voucher",
	["SHOPKEEPER'S FAVOR"] = "item_dark_carnival_relic_shopkeepers_favor",
	["SHRINK"] = "item_dark_carnival_affix_event_npc_tiny_shrink",
	["SIDE GUNNER"] = "item_dark_carnival_relic_side_gunner",
	["SILVER EDGE"] = "item_silver_edge",
	["SILVER EDGE RECIPE"] = "item_recipe_silver_edge",
	["SKELETAL GRIMOIRE"] = "item_dark_carnival_relic_bone_guard",
	["SKULL BASHER"] = "item_basher",
	["SKULL BASHER RECIPE"] = "item_recipe_basher",
	["SKYPIERCER"] = "item_skypiercer",
	["SKYPIERCER RECIPE"] = "item_recipe_skypiercer",
	["SLIPPERS OF AGILITY"] = "item_slippers",
	["SLIPPERS OF THE ABYSS"] = "item_slippers_of_the_abyss",
	["SLOM WHISTLE"] = "item_dark_carnival_relic_wild_raptors",
	["SLYRAK'S HEART"] = "item_dark_carnival_relic_eldwurms_heart",
	["SMOKE OF DECEIT"] = "item_smoke_of_deceit",
	["SMOLDERING SOUL"] = "item_dark_carnival_relic_smoldering_soul",
	["SNOWBALL FROM COBALT"] = "item_dark_carnival_relic_tag_team",
	["SOL APEX MIRROR"] = "item_dark_carnival_relic_solar_mirror",
	["SOLAR CREST"] = "item_solar_crest",
	["SOLAR CREST RECIPE"] = "item_recipe_solar_crest",
	["SOUL BOOSTER"] = "item_soul_booster",
	["SOUL RING"] = "item_soul_ring",
	["SOUL RING RECIPE"] = "item_recipe_soul_ring",
	["SOUVENIR BAG"] = "item_dark_carnival_relic_satchel",
	["SOUVENIRS"] = "item_dark_carnival_souvenir_activator",
	["SPARE COIL"] = "item_dark_carnival_relic_spare_coil",
	["SPECIALIST'S ARRAY"] = "item_specialists_array",
	["SPECIALIST'S ARRAY RECIPE"] = "item_recipe_specialists_array",
	["SPECTRAL PROWLERS"] = "item_dark_carnival_relic_spectral_prowlers",
	["SPELL PRISM"] = "item_dc_spell_prism",
	["SPELL PRISM RECIPE"] = "item_recipe_dc_spell_prism",
	["SPELLSLINGER"] = "item_dark_carnival_relic_spellslinger",
	["SPIRIT VESSEL"] = "item_spirit_vessel",
	["SPIRIT VESSEL RECIPE"] = "item_recipe_spirit_vessel",
	["SPITEBLOOD GLAND"] = "item_dark_carnival_relic_spiteblood_gland",
	["SPLASH"] = "item_dark_carnival_affix_event_npc_splashy_splash_str_agi",
	["SPLINTERED BOLT"] = "item_dark_carnival_relic_splintered_bolt",
	["SPREAD SHOOTER"] = "item_dark_carnival_relic_spread_shooter",
	["SPRINGSTEP BOOTS"] = "item_dark_carnival_relic_springstep_boots",
	["SQUIRREL SCOPE"] = "item_dark_carnival_relic_squirrel_scope",
	["STAFF OF THE SCION"] = "item_dark_carnival_relic_arcane_bolt",
	["STAFF OF WIZARDRY"] = "item_staff_of_wizardry",
	["STARCALLER'S SIGHT"] = "item_dark_carnival_relic_starcallers_sight",
	["STARFORGE"] = "item_starforge",
	["STARFORGE RECIPE"] = "item_recipe_starforge",
	["STASIS TRAP"] = "item_dc_tesla_coil",
	["STICKY BOMB TOME"] = "item_dc_sticky_bomb_tome",
	["STOMPING METRONOME"] = "item_dark_carnival_relic_stomping_metronome",
	["STONE OF RECALL"] = "item_stone_of_recall",
	["STONEHALL GAUNTLET"] = "item_dark_carnival_relic_stonehall_gauntlet",
	["STORMCRAFTER"] = "item_stormcrafter",
	["STORMCRAFTER'S ARMOR"] = "item_dark_carnival_relic_stormcrafters_armor",
	["STOUT SHIELD"] = "item_stout_shield",
	["STRYGWYR'S TOOTH"] = "item_dark_carnival_relic_strygwyrs_tooth",
	["STYGIAN DESOLATOR"] = "item_dc_stygian_desolator",
	["SUGARSNAPS"] = "item_dark_carnival_relic_sugarsnaps",
	["SUNBREEZE TWINE"] = "item_dark_carnival_relic_sunbreeze_twine",
	["SUNBURST QUIVER"] = "item_dark_carnival_relic_sunburst_quiver",
	["SWAN SONG SCORE"] = "item_dark_carnival_relic_swan_song_score",
	["SWIFT BLINK"] = "item_swift_blink",
	["SWIFT BLINK RECIPE"] = "item_recipe_swift_blink",
	["TALISMAN OF EVASION"] = "item_talisman_of_evasion",
	["TANGO"] = "item_tango",
	["TANGO (SHARED)"] = "item_tango_single",
	["TANGO (НЕ СВОЙ)"] = "item_tango_single",
	["TARAK'S TRIUNE ORB"] = "item_dark_carnival_relic_meteoric_lodestone",
	["TAURHORN HOOVES"] = "item_dark_carnival_relic_charge_of_darkness",
	["TELESCOPE"] = "item_spy_gadget",
	["TELESCOPE RECIPE"] = "item_recipe_dc_telescope",
	["TEMPEST WRAPS"] = "item_dark_carnival_relic_tempest_wraps",
	["TESLA COIL RECIPE"] = "item_recipe_dc_tesla_coil",
	["THE LEVELLER"] = "item_the_leveller",
	["THIRD EYE"] = "item_third_eye",
	["TIARA OF SELEMENE"] = "item_tiara_of_selemene",
	["TIER 1 TOKEN"] = "item_tier1_token",
	["TIER 2 TOKEN"] = "item_tier2_token",
	["TIER 3 TOKEN"] = "item_tier3_token",
	["TIER 4 TOKEN"] = "item_tier4_token",
	["TIER 5 TOKEN"] = "item_tier5_token",
	["TIMELESS RELIC"] = "item_dc_timeless_relic",
	["TIMELESS RELIC RECIPE"] = "item_recipe_dc_timeless_relic",
	["TINY BOAT"] = "item_dark_carnival_relic_tiny_boat",
	["TITAN SLIVER"] = "item_titan_sliver",
	["TOME OF AGHANIM"] = "item_tome_of_aghanim",
	["TOME OF KNOWLEDGE"] = "item_tome_of_knowledge",
	["TOMO'KAN BALLISTA"] = "item_dc_tomokan_ballista",
	["TOMO'KAN RINGCAP"] = "item_foragers_mana",
	["TONKO'S AREA OF EFFECT"] = "item_dark_carnival_affix_event_npc_tonko_aoe_bonus",
	["TONKO'S COOLDOWN REDUCTION"] = "item_dark_carnival_affix_event_npc_tonko_cooldown_reduction",
	["TOTAL REBUKE"] = "item_dark_carnival_relic_total_rebuke",
	["TOWN PORTAL SCROLL"] = "item_tpscroll",
	["TRAINING SCOPE"] = "item_dark_carnival_relic_training_scope",
	["TRAMPLE CLAWS"] = "item_dark_carnival_relic_trample_hooves",
	["TRANQUIL BOOTS"] = "item_tranquil_boots",
	["TRANQUIL BOOTS RECIPE"] = "item_recipe_tranquil_boots",
	["TREADS OF ERMACOR"] = "item_treads_of_ermacor",
	["TRICK HATCHETS"] = "item_dark_carnival_relic_trick_hatchets",
	["TRICKSTER CLOAK"] = "item_dc_trickster_cloak",
	["TRICKSTER CLOAK RECIPE"] = "item_recipe_dc_trickster_cloak",
	["TRIDENT"] = "item_trident",
	["TRIDENT RECIPE"] = "item_recipe_trident",
	["ULTIMATE ORB"] = "item_ultimate_orb",
	["ULTIMYR HELLCHAINS"] = "item_dark_carnival_relic_fatal_bonds",
	["UNICYCLE"] = "item_dark_carnival_relic_unicycle",
	["UNWAVERING CONDITION"] = "item_unwavering_condition",
	["URN OF SHADOWS"] = "item_urn_of_shadows",
	["URN OF SHADOWS RECIPE"] = "item_recipe_urn_of_shadows",
	["VAMBRACE"] = "item_dc_vambrace",
	["VAMPIRE FANGS RECIPE"] = "item_recipe_vampire_fangs",
	["VANGUARD"] = "item_vanguard",
	["VEIL OF AVERNUS"] = "item_dark_carnival_relic_veil_of_avernus",
	["VEIL OF DISCORD"] = "item_veil_of_discord",
	["VEIL OF DISCORD RECIPE"] = "item_recipe_veil_of_discord",
	["VEILWALKER'S SHROUD"] = "item_dark_carnival_relic_veilwalkers_shroud",
	["VINDICATOR'S AXE"] = "item_vindicators_axe",
	["VITAL TOADSTOOL"] = "item_foragers_health",
	["VITALITY BOOSTER"] = "item_vitality_booster",
	["VLADMIR'S OFFERING"] = "item_vladmir",
	["VLADMIR'S OFFERING RECIPE"] = "item_recipe_vladmir",
	["VOID STONE"] = "item_void_stone",
	["VOODOO MASK"] = "item_voodoo_mask",
	["VOODOO STAFF"] = "item_dark_carnival_relic_death_ward",
	["WAND OF THE BRINE"] = "item_wand_of_the_brine",
	["WARPED SAW"] = "item_dark_carnival_relic_warped_saw",
	["WATCHER'S GAZE"] = "item_watchers_gaze",
	["WHEEL OF FORTUNE"] = "item_dark_carnival_relic_wheel_of_fortune",
	["WHIRLWIND RIG"] = "item_dark_carnival_relic_whirlwind_rig",
	["WIND LACE"] = "item_wind_lace",
	["WIND WAKER"] = "item_wind_waker",
	["WIND WAKER RECIPE"] = "item_recipe_wind_waker",
	["WINGMAN'S BADGE"] = "item_dark_carnival_relic_wingmans_badge",
	["WITCH BLADE"] = "item_witch_blade",
	["WITCH BLADE RECIPE"] = "item_recipe_witch_blade",
	["WITCHBANE"] = "item_heavy_blade",
	["WITLESS SHAKO"] = "item_witless_shako",
	["WIZARD'S STAFF"] = "item_dark_carnival_relic_wizards_staff",
	["WOODLAND STRIDERS"] = "item_woodland_striders",
	["WRAITH BAND"] = "item_wraith_band",
	["WRAITH BAND RECIPE"] = "item_recipe_wraith_band",
	["WRAITH PACT"] = "item_wraith_pact",
	["WRAITH PACT RECIPE"] = "item_recipe_wraith_pact",
	["XIN'S FLAME"] = "item_dark_carnival_relic_fire_remnant",
	["YASHA"] = "item_yasha",
	["YASHA AND KAYA"] = "item_yasha_and_kaya",
	["YASHA AND KAYA RECIPE"] = "item_recipe_yasha_and_kaya",
	["YASHA RECIPE"] = "item_recipe_yasha",
	["YURNERO'S KATANA"] = "item_dark_carnival_relic_blade_dance",
	["ZAPPY'S MAGIC RESISTANCE"] = "item_dark_carnival_affix_event_npc_zappy_magic_resistance",
	["ZAPPY'S SPELL AMPLIFICATION"] = "item_dark_carnival_affix_event_npc_zappy_spell_amp",
	["ZARU'KINA CAPE"] = "item_dark_carnival_relic_tailwind",
	["ВАРДЫ"] = "item_ward_dispenser",
	["ВСПЛЕСК"] = "item_dark_carnival_affix_event_npc_splashy_splash_str_agi",
	["ГРУДА БЕЗУМРУДОВ"] = "item_madstone_bundle",
	["ГРЯВОЛЬСКАЯ ТЯНУЧКА"] = "item_halloween_candy_corn",
	["ЖЕТОН 1 РАЗРЯДА"] = "item_tier1_token",
	["ЖЕТОН 2 РАЗРЯДА"] = "item_tier2_token",
	["ЖЕТОН 3 РАЗРЯДА"] = "item_tier3_token",
	["ЖЕТОН 4 РАЗРЯДА"] = "item_tier4_token",
	["ЖЕТОН 5 РАЗРЯДА"] = "item_tier5_token",
	["МЕШОЧЕК С ЗОЛОТОМ"] = "item_furion_gold_bag",
	["ПОГРУЖЕНИЕ"] = "item_dark_carnival_affix_event_npc_splashy_plunge_str_agi",
	["РЕЦЕПТ: ABYSSAL BLADE"] = "item_recipe_abyssal_blade",
	["РЕЦЕПТ: AEON DISK"] = "item_recipe_aeon_disk",
	["РЕЦЕПТ: AETHER LENS"] = "item_recipe_aether_lens",
	["РЕЦЕПТ: AGHANIM'S BLESSING"] = "item_recipe_ultimate_scepter_2",
	["РЕЦЕПТ: AGHANIM'S SHARD"] = "item_recipe_aghanims_shard",
	["РЕЦЕПТ: AGHANIM'S SHARD (ПОГЛОЩЁННЫЙ)"] = "item_recipe_aghanims_shard_2",
	["РЕЦЕПТ: ARCANE BLINK"] = "item_recipe_arcane_blink",
	["РЕЦЕПТ: ARCANE BOOTS"] = "item_recipe_arcane_boots",
	["РЕЦЕПТ: ARMLET OF MORDIGGIAN"] = "item_recipe_armlet",
	["РЕЦЕПТ: ASSAULT CUIRASS"] = "item_recipe_assault",
	["РЕЦЕПТ: BATTLE FURY"] = "item_recipe_bfury",
	["РЕЦЕПТ: BLACK KING BAR"] = "item_recipe_black_king_bar",
	["РЕЦЕПТ: BLADE MAIL"] = "item_recipe_blade_mail",
	["РЕЦЕПТ: BLOODSTONE"] = "item_recipe_bloodstone",
	["РЕЦЕПТ: BLOODTHORN"] = "item_recipe_bloodthorn",
	["РЕЦЕПТ: BOOTS OF BEARING"] = "item_recipe_boots_of_bearing",
	["РЕЦЕПТ: BOOTS OF TRAVEL"] = "item_recipe_travel_boots",
	["РЕЦЕПТ: BRACER"] = "item_recipe_bracer",
	["РЕЦЕПТ: BUCKLER"] = "item_recipe_buckler",
	["РЕЦЕПТ: CADUCEUS"] = "item_recipe_caduceus",
	["РЕЦЕПТ: CONSECRATED WRAPS"] = "item_recipe_consecrated_wraps",
	["РЕЦЕПТ: CRELLA'S CROZIER"] = "item_recipe_crellas_crozier",
	["РЕЦЕПТ: CRIMSON GUARD"] = "item_recipe_crimson_guard",
	["РЕЦЕПТ: CRYSTALYS"] = "item_recipe_lesser_crit",
	["РЕЦЕПТ: DAEDALUS"] = "item_recipe_greater_crit",
	["РЕЦЕПТ: DAGON"] = "item_recipe_dagon",
	["РЕЦЕПТ: DIFFUSAL BLADE"] = "item_recipe_diffusal_blade",
	["РЕЦЕПТ: DISPERSER"] = "item_recipe_disperser",
	["РЕЦЕПТ: DIVINE RAPIER"] = "item_recipe_rapier",
	["РЕЦЕПТ: DRAGON LANCE"] = "item_recipe_dragon_lance",
	["РЕЦЕПТ: DRUM OF ENDURANCE"] = "item_recipe_ancient_janggo",
	["РЕЦЕПТ: ESSENCE DISTILLER"] = "item_recipe_essence_distiller",
	["РЕЦЕПТ: ETERNAL SHROUD"] = "item_recipe_eternal_shroud",
	["РЕЦЕПТ: ETHEREAL BLADE"] = "item_recipe_ethereal_blade",
	["РЕЦЕПТ: EUL'S SCEPTER OF DIVINITY"] = "item_recipe_cyclone",
	["РЕЦЕПТ: EYE OF SKADI"] = "item_recipe_skadi",
	["РЕЦЕПТ: FALCON BLADE"] = "item_recipe_falcon_blade",
	["РЕЦЕПТ: FALLEN SKY"] = "item_recipe_fallen_sky",
	["РЕЦЕПТ: FORCE STAFF"] = "item_recipe_force_staff",
	["РЕЦЕПТ: GLEIPNIR"] = "item_recipe_gungir",
	["РЕЦЕПТ: GLIMMER CAPE"] = "item_recipe_glimmer_cape",
	["РЕЦЕПТ: GUARDIAN GREAVES"] = "item_recipe_guardian_greaves",
	["РЕЦЕПТ: HAND OF MIDAS"] = "item_recipe_hand_of_midas",
	["РЕЦЕПТ: HARPOON"] = "item_recipe_harpoon",
	["РЕЦЕПТ: HEADDRESS"] = "item_recipe_headdress",
	["РЕЦЕПТ: HEART OF TARRASQUE"] = "item_recipe_heart",
	["РЕЦЕПТ: HEAVEN'S HALBERD"] = "item_recipe_heavens_halberd",
	["РЕЦЕПТ: HELM OF THE DOMINATOR"] = "item_recipe_helm_of_the_dominator",
	["РЕЦЕПТ: HELM OF THE OVERLORD"] = "item_recipe_helm_of_the_overlord",
	["РЕЦЕПТ: HOLY LOCKET"] = "item_recipe_holy_locket",
	["РЕЦЕПТ: HURRICANE PIKE"] = "item_recipe_hurricane_pike",
	["РЕЦЕПТ: HYDRA'S BREATH"] = "item_recipe_hydras_breath",
	["РЕЦЕПТ: IRON TALON"] = "item_recipe_iron_talon",
	["РЕЦЕПТ: KAYA"] = "item_recipe_kaya",
	["РЕЦЕПТ: KAYA AND SANGE"] = "item_recipe_kaya_and_sange",
	["РЕЦЕПТ: KHANDA"] = "item_recipe_dc_khanda",
	["РЕЦЕПТ: LINKEN'S SPHERE"] = "item_recipe_sphere",
	["РЕЦЕПТ: LOTUS ORB"] = "item_recipe_lotus_orb",
	["РЕЦЕПТ: MAELSTROM"] = "item_recipe_maelstrom",
	["РЕЦЕПТ: MAGE SLAYER"] = "item_recipe_mage_slayer",
	["РЕЦЕПТ: MAGIC WAND"] = "item_recipe_magic_wand",
	["РЕЦЕПТ: MANTA STYLE"] = "item_recipe_manta",
	["РЕЦЕПТ: MASK OF MADNESS"] = "item_recipe_mask_of_madness",
	["РЕЦЕПТ: MEKANSM"] = "item_recipe_mekansm",
	["РЕЦЕПТ: METEOR HAMMER"] = "item_recipe_meteor_hammer",
	["РЕЦЕПТ: MJOLLNIR"] = "item_recipe_mjollnir",
	["РЕЦЕПТ: MONKEY KING BAR"] = "item_recipe_monkey_king_bar",
	["РЕЦЕПТ: NECRONOMICON"] = "item_recipe_necronomicon",
	["РЕЦЕПТ: NULL TALISMAN"] = "item_recipe_null_talisman",
	["РЕЦЕПТ: NULLIFIER"] = "item_recipe_nullifier",
	["РЕЦЕПТ: OCTARINE CORE"] = "item_recipe_octarine_core",
	["РЕЦЕПТ: ORB OF CORROSION"] = "item_recipe_orb_of_corrosion",
	["РЕЦЕПТ: ORCHID MALEVOLENCE"] = "item_recipe_orchid",
	["РЕЦЕПТ: OVERWHELMING BLINK"] = "item_recipe_overwhelming_blink",
	["РЕЦЕПТ: PARASMA"] = "item_recipe_devastator",
	["РЕЦЕПТ: PAVISE"] = "item_recipe_pavise",
	["РЕЦЕПТ: PHYLACTERY"] = "item_recipe_phylactery",
	["РЕЦЕПТ: PIPE OF INSIGHT"] = "item_recipe_pipe",
	["РЕЦЕПТ: RADIANCE"] = "item_recipe_radiance",
	["РЕЦЕПТ: REFRESHER ORB"] = "item_recipe_refresher",
	["РЕЦЕПТ: RING OF BASILIUS"] = "item_recipe_ring_of_basilius",
	["РЕЦЕПТ: RISTUL'S DEVOTION"] = "item_recipe_ristuls_devotion",
	["РЕЦЕПТ: ROD OF ATOS"] = "item_recipe_rod_of_atos",
	["РЕЦЕПТ: SANGE"] = "item_recipe_sange",
	["РЕЦЕПТ: SATANIC"] = "item_recipe_satanic",
	["РЕЦЕПТ: SCYTHE OF VYSE"] = "item_recipe_sheepstick",
	["РЕЦЕПТ: SHIVA'S GUARD"] = "item_recipe_shivas_guard",
	["РЕЦЕПТ: SILVER EDGE"] = "item_recipe_silver_edge",
	["РЕЦЕПТ: SKULL BASHER"] = "item_recipe_basher",
	["РЕЦЕПТ: SKYPIERCER"] = "item_recipe_skypiercer",
	["РЕЦЕПТ: SOLAR CREST"] = "item_recipe_solar_crest",
	["РЕЦЕПТ: SOUL RING"] = "item_recipe_soul_ring",
	["РЕЦЕПТ: SPECIALIST'S ARRAY"] = "item_recipe_specialists_array",
	["РЕЦЕПТ: SPIRIT VESSEL"] = "item_recipe_spirit_vessel",
	["РЕЦЕПТ: STARFORGE"] = "item_recipe_starforge",
	["РЕЦЕПТ: SWIFT BLINK"] = "item_recipe_swift_blink",
	["РЕЦЕПТ: TRANQUIL BOOTS"] = "item_recipe_tranquil_boots",
	["РЕЦЕПТ: TRIDENT"] = "item_recipe_trident",
	["РЕЦЕПТ: URN OF SHADOWS"] = "item_recipe_urn_of_shadows",
	["РЕЦЕПТ: VEIL OF DISCORD"] = "item_recipe_veil_of_discord",
	["РЕЦЕПТ: VLADMIR'S OFFERING"] = "item_recipe_vladmir",
	["РЕЦЕПТ: WIND WAKER"] = "item_recipe_wind_waker",
	["РЕЦЕПТ: WITCH BLADE"] = "item_recipe_witch_blade",
	["РЕЦЕПТ: WRAITH BAND"] = "item_recipe_wraith_band",
	["РЕЦЕПТ: WRAITH PACT"] = "item_recipe_wraith_pact",
	["РЕЦЕПТ: YASHA"] = "item_recipe_yasha",
	["РЕЦЕПТ: YASHA AND KAYA"] = "item_recipe_yasha_and_kaya",
	["РОСТ"] = "item_dark_carnival_affix_event_npc_tiny_grow",
	["РЫБА ЛЕВИАФАНА"] = "item_tidehunter_fish",
	["СОПРОТИВЛЕНИЕ МАГИИ ОТ ЭЛЕКТРИКА"] = "item_dark_carnival_affix_event_npc_zappy_magic_resistance",
	["СТЕКЛЯННАЯ ПУШКА"] = "item_dark_carnival_affix_event_npc_glass_cannon",
	["СУШКА"] = "item_dark_carnival_affix_event_npc_tiny_shrink",
	["УСИЛЕНИЕ ЗАКЛИНАНИЙ ОТ ЭЛЕКТРИКА"] = "item_dark_carnival_affix_event_npc_zappy_spell_amp",
	["ХРУПКОЕ ЯЙЦО"] = "item_dark_carnival_fragile_egg",
}
-- item values: gold per stat point, item stats, shard targets
local GOLD_PER = {agi = 75, all = 112.5, armor = 125, attack_range = 8, attack_speed = 22.5, cast_range = 5, cdr = 120, damage = 50, evasion = 86.67, hp = 4, hp_regen = 140, int = 75, lifesteal = 50, magic_res = 50, mana = 3.2, mana_regen = 250, ms = 15, spell_amp = 70, spell_lifesteal = 45, status_res = 50, str = 75}
local ITEM_DATA = {
	item_abyssal_blade = {c = 6150, s = {agi = 15, damage = 35, str = 30}, e = "a", act = true, parts = {"item_basher", "item_dragon_lance", "item_recipe_abyssal_blade"}},
	item_aeon_disk = {c = 3000, s = {hp = 250, mana = 300, status_res = 75}, parts = {"item_vitality_booster", "item_energy_booster", "item_recipe_aeon_disk"}},
	item_aether_lens = {c = 2100, s = {cast_range = 200, mana = 300, mana_regen = 2.5}, parts = {"item_energy_booster", "item_void_stone", "item_recipe_aether_lens"}},
	item_aghanims_shard = {c = 1400},
	item_aghanims_shard_roshan = {c = 1400, act = true},
	item_ambient_sorcery = {c = 1500, s = {int = 10}},
	item_ancient_janggo = {c = 1625, s = {int = 0, str = 8}, e = "a", act = true, parts = {"item_headdress", "item_belt_of_strength", "item_wind_lace", "item_recipe_ancient_janggo"}},
	item_angels_demise = {c = 5600, s = {all = 8, hp = 450, hp_regen = 7, mana = 450, mana_regen = 3}, e = "a", parts = {"item_phylactery", "item_soul_booster"}},
	item_arcane_blink = {c = 6800, s = {int = 25}, act = true, mob = true, parts = {"item_blink", "item_mystic_staff", "item_recipe_arcane_blink"}},
	item_arcane_boots = {c = 1500, s = {mana = 150, mana_regen = 0.25, ms = 50}, act = true, boots = true, parts = {"item_boots", "item_ring_of_basilius", "item_wizard_hat", "item_recipe_arcane_boots"}},
	item_armlet = {c = 2500, s = {armor = 6, attack_speed = 25, damage = 15, hp_regen = 5}, act = true, parts = {"item_helm_of_iron_will", "item_gloves", "item_blades_of_attack", "item_recipe_armlet"}},
	item_assault = {c = 5125, s = {armor = 10, attack_speed = 30}, e = "a", parts = {"item_buckler", "item_hyperstone", "item_platemail", "item_recipe_assault"}},
	item_basher = {c = 2875, s = {damage = 30, str = 10}, e = "a", parts = {"item_mithril_hammer", "item_belt_of_strength", "item_recipe_basher"}},
	item_bear_cloak = {c = 750, s = {magic_res = 15}},
	item_belt_of_strength = {c = 450, s = {str = 6}},
	item_berserkers_sabatons = {c = 5950, s = {armor = 10, attack_speed = 30, damage = 40, hp_regen = 5}, act = true, boots = true, parts = {"item_phase_boots", "item_armlet", "item_recipe_berserkers_sabatons"}},
	item_bfury = {c = 3900, s = {damage = 50, hp_regen = 7.5, mana_regen = 2.75}, e = "a", act = true, parts = {"item_pers", "item_broadsword", "item_broadsword", "item_quelling_blade", "item_recipe_bfury"}},
	item_black_king_bar = {c = 4050, s = {damage = 24, str = 10}, act = true, parts = {"item_mithril_hammer", "item_ogre_axe", "item_recipe_black_king_bar"}},
	item_blade_mail = {c = 2350, s = {armor = 7, damage = 15, int = 0}, act = true, parts = {"item_broadsword", "item_splintmail", "item_recipe_blade_mail"}},
	item_blade_of_alacrity = {c = 1000, s = {agi = 10}},
	item_blades_of_attack = {c = 450, s = {damage = 9}},
	item_blight_stone = {c = 300, e = "a"},
	item_blink = {c = 2250, act = true, mob = true},
	item_blitz_knuckles = {c = 1000, s = {attack_speed = 35}},
	item_blood_grenade = {c = 50, s = {hp = 50}, act = true},
	item_bloodslinger = {c = 925, s = {hp = 100, int = 8, mana_regen = 1.25}, act = true, parts = {"item_sobi_mask", "item_mantle", "item_mantle", "item_blood_grenade", "item_recipe_bloodslinger"}},
	item_bloodstone = {c = 4700, s = {hp = 625, hp_regen = 0, int = 15, mana = 450, spell_lifesteal = 20}, e = "s", act = true, parts = {"item_veil_of_discord", "item_soul_booster"}},
	item_bloodthorn = {c = 6250, s = {attack_speed = 70, damage = 20, int = 25, mana_regen = 4}, e = "a", act = true, parts = {"item_orchid", "item_oblivion_staff", "item_recipe_bloodthorn"}},
	item_bogduggs_baldric = {c = 1250, s = {armor = 10}},
	item_bogduggs_cudgel = {c = 3000, s = {damage = 20, str = 20}, e = "a"},
	item_bogduggs_lucky_femur = {c = 3250},
	item_boots = {c = 500, s = {ms = 45}, boots = true},
	item_boots_of_bearing = {c = 4225, s = {hp_regen = 18, int = 0, ms = 65, str = 8}, e = "a", act = true, boots = true, parts = {"item_tranquil_boots", "item_ancient_janggo", "item_ring_of_tarrasque"}},
	item_boots_of_elves = {c = 450, s = {agi = 6}},
	item_bottle = {c = 675, act = true},
	item_bracer = {c = 505, s = {agi = 2, damage = 0, hp = 50, hp_regen = 0.75, int = 2, str = 5}, parts = {"item_circlet", "item_gauntlets", "item_recipe_bracer"}},
	item_branches = {c = 55, s = {all = 1}, act = true},
	item_broadsword = {c = 1000, s = {damage = 15}},
	item_broom_handle = {c = 0, s = {armor = 4, damage = 8}, e = "a", parts = {"item_ring_of_protection", "item_quelling_blade", "item_recipe_broom_handle"}},
	item_buckler = {c = 425},
	item_butterfly = {c = 5000, s = {agi = 30, attack_speed = 30, damage = 30, evasion = 30}, parts = {"item_eagle", "item_talisman_of_evasion", "item_quarterstaff"}},
	item_caduceus = {c = 5400, s = {agi = 8, hp = 175, hp_regen = 6, int = 20, mana_regen = 3, str = 8}, e = "a", act = true, mob = true, parts = {"item_force_staff", "item_phylactery", "item_recipe_caduceus"}},
	item_carapace_of_qaldin = {c = 6000, s = {mana = 500}},
	item_caster_rapier = {c = 5600, s = {spell_amp = 50}, e = "s"},
	item_chainmail = {c = 500, s = {armor = 4}},
	item_chasm_stone = {c = 900, s = {hp = 0}},
	item_cheese = {c = 1000, act = true},
	item_circlet = {c = 155, s = {all = 2}},
	item_clarity = {c = 60, s = {mana_regen = 6}, act = true},
	item_claymore = {c = 1350, s = {damage = 20}},
	item_cloak = {c = 900, s = {magic_res = 18}},
	item_consecrated_wraps = {c = 2600, s = {all = 5, hp = 250, magic_res = 12}, parts = {"item_vitality_booster", "item_shawl", "item_crown", "item_recipe_consecrated_wraps"}},
	item_cornucopia = {c = 1200, s = {damage = 7, hp_regen = 5, mana_regen = 2}},
	item_courier = {c = 50, act = true},
	item_creed_of_omniscience = {c = 750},
	item_crellas_crozier = {c = 4800, s = {all = 6, hp = 450, mana = 450}, act = true, parts = {"item_ghost", "item_soul_booster", "item_recipe_crellas_crozier"}},
	item_crimson_guard = {c = 3725, s = {armor = 5, hp = 250, hp_regen = 9}, act = true, parts = {"item_vanguard", "item_buckler", "item_helm_of_iron_will", "item_recipe_crimson_guard"}},
	item_crown = {c = 450, s = {all = 4}},
	item_cyclone = {c = 2600, s = {int = 10, mana_regen = 2.5, ms = 20}, act = true, parts = {"item_staff_of_wizardry", "item_void_stone", "item_wind_lace", "item_recipe_cyclone"}},
	item_dagon = {c = 3000, s = {all = 6, cast_range = 60, hp = 200, mana = 350}, e = "s", act = true, parts = {"item_point_booster", "item_crown", "item_wizard_hat", "item_recipe_dagon"}},
	item_dagon_2 = {c = 4100, s = {all = 6, cast_range = 60, hp = 200, mana = 350}, e = "s", act = true},
	item_dagon_3 = {c = 5200, s = {all = 6, cast_range = 60, hp = 200, mana = 350}, e = "s", act = true},
	item_dagon_4 = {c = 6300, s = {all = 6, cast_range = 60, hp = 200, mana = 350}, e = "s", act = true},
	item_dagon_5 = {c = 7400, s = {all = 6, cast_range = 60, hp = 200, mana = 350}, e = "s", act = true},
	item_dark_carnival_fragile_egg = {c = 0},
	item_dark_carnival_goblins_greed_bag_of_gold = {c = 99999, act = true},
	item_dark_carnival_health_potion = {c = 0, act = true, tex = "dark_carnival_game_mode/dark_carnival_health_potion"},
	item_dark_carnival_huge_stuffed_animal = {c = 500, s = {ms = -20}, tex = "dark_carnival_game_mode/dark_carnival_huge_stuffed_animal"},
	item_dark_carnival_mana_potion = {c = 0, act = true, tex = "dark_carnival_game_mode/dark_carnival_mana_potion"},
	item_dark_carnival_socket_tool_duplicate = {c = 3125, tex = "dark_carnival_game_mode/dark_carnival_socket_tool_duplicate"},
	item_dark_carnival_socket_tool_extract = {c = 500, tex = "dark_carnival_game_mode/dark_carnival_socket_tool_extract"},
	item_dark_carnival_socket_tool_upgrade = {c = 1500, tex = "dark_carnival_game_mode/dark_carnival_socket_tool_upgrade"},
	item_dc_acorn_shot_tome = {c = 1000},
	item_dc_ballista = {c = 6500, s = {agi = 15, damage = 80, int = 10, str = 10}, e = "a", parts = {"item_dc_enchanted_quiver", "item_dragon_lance", "item_recipe_dc_ballista"}},
	item_dc_boots_of_bearing = {c = 4225, s = {hp_regen = 18, int = 0, ms = 65, str = 8}, e = "a", act = true, tex = "boots_of_bearing", boots = true, parts = {"item_dc_tranquil_boots", "item_ancient_janggo", "item_ring_of_tarrasque"}},
	item_dc_bushwhack_tome = {c = 800, act = true},
	item_dc_conjurers_catalyst = {c = 3100, s = {int = 16, spell_amp = 10}, tex = "dark_carnival_game_mode/dc_conjurers_catalyst", parts = {"item_kaya", "item_chasm_stone", "item_recipe_dc_conjurers_catalyst"}},
	item_dc_devils_will = {c = 8500, s = {all = 11, cast_range = 210, hp = 250, mana = 475}, e = "s", act = true, tex = "dark_carnival_game_mode/devils_will", parts = {"item_dagon_5", "item_recipe_dc_devils_will"}},
	item_dc_divine_regalia = {c = 5000, s = {all = 10, damage = 60}, tex = "dark_carnival_game_mode/dc_divine_regalia", parts = {"item_relic", "item_diadem", "item_recipe_dc_divine_regalia"}},
	item_dc_elven_tunic = {c = 5500, s = {armor = 6, attack_speed = 60, evasion = 30}, tex = "dark_carnival_game_mode/dc_elven_tunic", parts = {"item_pelt_of_the_old_wolf", "item_hyperstone", "item_talisman_of_evasion", "item_recipe_dc_elven_tunic"}},
	item_dc_enchanted_quiver = {c = 2700, s = {attack_range = 85, damage = 291, int = 12}, e = "a", tex = "dark_carnival_game_mode/dc_enchanted_quiver", parts = {"item_broadsword", "item_staff_of_wizardry", "item_recipe_dc_enchanted_quiver"}},
	item_dc_fairy_trinket = {c = 850, s = {hp = 175, int = 5, spell_amp = 5}, e = "s", tex = "dark_carnival_game_mode/dc_fairy_trinket", parts = {"item_fluffy_hat", "item_mantle", "item_recipe_dc_fairy_trinket"}},
	item_dc_force_boots = {c = 4800, s = {cast_range = 200, hp = 175, int = 10, mana = 300, mana_regen = 2.5, ms = 115}, act = true, mob = true, boots = true, parts = {"item_boots", "item_force_staff", "item_aether_lens"}},
	item_dc_giants_ring = {c = 5700, s = {hp_regen = 5, str = 40}, tex = "dark_carnival_game_mode/dc_giants_ring", parts = {"item_ring_of_health", "item_reaver", "item_ogre_axe", "item_recipe_dc_giants_ring"}},
	item_dc_grove_bow = {c = 2000, s = {agi = 6, mana_regen = 0.7}, e = "a", parts = {"item_blitz_knuckles", "item_boots_of_elves", "item_sobi_mask", "item_recipe_dc_grove_bow"}},
	item_dc_havoc_hammer = {c = 5300, s = {damage = 35, str = 35}, e = "a", act = true, parts = {"item_reaver", "item_chasm_stone", "item_mithril_hammer"}},
	item_dc_imp_claw = {c = 2300, s = {damage = 45}, e = "a", parts = {"item_claymore", "item_blades_of_attack", "item_recipe_dc_imp_claw"}},
	item_dc_keen_optic = {c = 600, s = {cast_range = 85, int = 5, mana_regen = 1.4}, parts = {"item_sobi_mask", "item_mantle", "item_recipe_dc_keen_optic"}},
	item_dc_khanda = {c = 4600, s = {all = 6, damage = 32, hp_regen = 5.5, mana_regen = 2.25}, e = "a", parts = {"item_phylactery", "item_lesser_crit"}},
	item_dc_minotaur_horn = {c = 3925, s = {hp = 350, hp_regen = 6, ms = 925, str = 20}, e = "a", act = true, parts = {"item_sange", "item_vanguard", "item_wind_lace"}},
	item_dc_moment_of_courage_tome = {c = 800},
	item_dc_ofrenda = {c = 6800, s = {hp = 625, hp_regen = 0, int = 15, mana = 450, spell_lifesteal = 20}, e = "s", act = true, tex = "dark_carnival_game_mode/dc_ofrenda", parts = {"item_bloodstone", "item_chasm_stone", "item_dc_revenants_tome", "item_recipe_dc_ofrenda"}},
	item_dc_ogre_seal_totem = {c = 1250, s = {str = 8}, act = true},
	item_dc_overwhelming_odds_tome = {c = 800},
	item_dc_paladin_sword = {c = 4950, s = {damage = 45, spell_lifesteal = 10, str = 20}, e = "a", tex = "dark_carnival_game_mode/dc_paladin_sword", parts = {"item_sange", "item_vampire_fangs", "item_recipe_dc_paladin_sword"}},
	item_dc_penta_edged_sword = {c = 6500, s = {armor = 7}, e = "a", parts = {"item_broom_handle", "item_broadsword", "item_relic", "item_recipe_dc_penta_edged_sword"}},
	item_dc_press_the_attack_tome = {c = 1000},
	item_dc_princes_knife = {c = 4700, s = {damage = 26, hp = 200, hp_regen = 5.5, magic_res = 18, mana_regen = 4.3}, parts = {"item_falcon_blade", "item_mage_slayer", "item_recipe_dc_princes_knife"}},
	item_dc_proximity_mine_tome = {c = 850},
	item_dc_quickening_charm = {c = 2000, s = {cdr = 12, hp_regen = 7.5, mana_regen = 2.75}, tex = "dark_carnival_game_mode/dc_quickening_charm", parts = {"item_pers", "item_recipe_dc_quickening_charm"}},
	item_dc_reactive_tazer_tome = {c = 700, e = "a", act = true},
	item_dc_revenants_tome = {c = 1000},
	item_dc_scurry_tome = {c = 400},
	item_dc_sharpshooter_tome = {c = 400},
	item_dc_spell_prism = {c = 5400, s = {all = 15, cdr = 20, hp_regen = 8, mana_regen = 4}, tex = "dark_carnival_game_mode/dc_spell_prism", parts = {"item_dc_quickening_charm", "item_ultimate_orb", "item_recipe_dc_spell_prism"}},
	item_dc_sticky_bomb_tome = {c = 750},
	item_dc_stygian_desolator = {c = 5700, s = {damage = 100}, e = "a", tex = "dark_carnival_game_mode/dc_stygian_desolator", parts = {"item_desolator", "item_demon_edge"}},
	item_dc_telescope = {c = 5675, s = {agi = 15, int = 20, mana = 325, mana_regen = 4, str = 15}, e = "s", parts = {"item_dc_keen_optic", "item_aether_lens", "item_ultimate_orb"}},
	item_dc_timeless_relic = {c = 4650, s = {hp = 225, int = 35, spell_amp = 15}, e = "s", tex = "dark_carnival_game_mode/dc_timeless_relic", parts = {"item_dc_fairy_trinket", "item_mystic_staff", "item_recipe_dc_timeless_relic"}},
	item_dc_tranquil_boots = {c = 900, s = {hp_regen = 6, ms = 65}, act = true, tex = "tranquil_boots", boots = true, parts = {"item_boots", "item_wind_lace", "item_ring_of_regen"}},
	item_dc_trickster_cloak = {c = 5925, s = {armor = 10, hp = 225, magic_res = 25, mana = 225}, e = "a", act = true, parts = {"item_solar_crest", "item_glimmer_cape", "item_recipe_dc_trickster_cloak"}},
	item_dc_trident = {c = 7000, s = {agi = 30, attack_speed = 30, damage = 30, int = 30, spell_amp = 15, status_res = 30, str = 30}, e = "s", tex = "dark_carnival_game_mode/dc_trident", parts = {"item_kaya", "item_sange", "item_yasha", "item_recipe_dc_trident"}},
	item_dc_vambrace = {c = 2000, s = {armor = 6, attack_speed = 20, hp = 175, hp_regen = 3, mana_regen = 3}, act = true, parts = {"item_bracer", "item_bracer", "item_recipe_dc_vambrace"}},
	item_demon_edge = {c = 2200, s = {damage = 40}},
	item_desolator = {c = 3500, s = {damage = 55}, e = "a", parts = {"item_mithril_hammer", "item_mithril_hammer", "item_blight_stone"}},
	item_devastator = {c = 5975, s = {armor = 7, attack_speed = 40, int = 40, mana_regen = 1.5}, e = "a", parts = {"item_witch_blade", "item_mystic_staff", "item_recipe_devastator"}},
	item_diadem = {c = 1000, s = {all = 6}},
	item_diffusal_blade = {c = 2500, s = {agi = 15, int = 10}, e = "a", act = true, parts = {"item_blade_of_alacrity", "item_robe", "item_recipe_diffusal_blade"}},
	item_disperser = {c = 6100, s = {agi = 40, int = 10}, act = true, parts = {"item_diffusal_blade", "item_eagle", "item_recipe_disperser"}},
	item_dragon_lance = {c = 2000, s = {agi = 15, attack_range = 130, str = 10}, e = "a", parts = {"item_blade_of_alacrity", "item_belt_of_strength", "item_recipe_dragon_lance"}},
	item_dust = {c = 80, act = true},
	item_eagle = {c = 2800, s = {agi = 25}},
	item_echo_sabre = {c = 2700, s = {damage = 20, mana_regen = 1.75, str = 15}, e = "a", parts = {"item_ogre_axe", "item_broadsword", "item_void_stone"}},
	item_enchanted_mango = {c = 65, act = true},
	item_energy_booster = {c = 800, s = {mana = 250}},
	item_essence_distiller = {c = 1775, s = {all = 3, armor = 6, mana = 150, mana_regen = 1.5}, act = true, parts = {"item_urn_of_shadows", "item_chainmail", "item_wizard_hat", "item_recipe_essence_distiller"}},
	item_eternal_shroud = {c = 3900, s = {hp = 250, magic_res = 20, str = 10}, parts = {"item_cloak", "item_ogre_axe", "item_vitality_booster", "item_recipe_eternal_shroud"}},
	item_ethereal_blade = {c = 5200, s = {agi = 25, int = 25, str = 25}, act = true, parts = {"item_ultimate_orb", "item_ghost", "item_recipe_ethereal_blade"}},
	item_faerie_fire = {c = 65, s = {damage = 2}, act = true},
	item_falcon_blade = {c = 1125, s = {damage = 14, hp = 200, mana_regen = 1.8}, parts = {"item_blades_of_attack", "item_fluffy_hat", "item_sobi_mask", "item_recipe_falcon_blade"}},
	item_flask = {c = 100, s = {hp_regen = 30}, act = true},
	item_fluffy_hat = {c = 250, s = {hp = 125}},
	item_flying_courier = {c = 100, act = true},
	item_force_staff = {c = 2200, s = {hp = 175, int = 10}, e = "s", act = true, mob = true, parts = {"item_staff_of_wizardry", "item_fluffy_hat", "item_recipe_force_staff"}},
	item_gauntlets = {c = 140, s = {str = 3}},
	item_gem = {c = 900, act = true},
	item_ghost = {c = 1500, s = {all = 5}, act = true},
	item_glimmer_cape = {c = 2150, s = {magic_res = 20}, act = true, parts = {"item_shadow_amulet", "item_shawl", "item_recipe_glimmer_cape"}},
	item_glimmerdark_shield = {c = 5500, s = {agi = 15, armor = 20, hp_regen = 40, int = 15, str = 15}, act = true},
	item_gloves = {c = 450, s = {attack_speed = 20}},
	item_gravel_foot = {c = 3000, s = {all = 8, hp_regen = 8, ms = 50}},
	item_greater_crit = {c = 5200, s = {damage = 88}, e = "a", parts = {"item_lesser_crit", "item_demon_edge", "item_recipe_greater_crit"}},
	item_guardian_greaves = {c = 4350, s = {armor = 5, mana = 150, mana_regen = 1, ms = 55}, act = true, boots = true, parts = {"item_arcane_boots", "item_mekansm", "item_recipe_guardian_greaves"}},
	item_guardian_shell = {c = 4250, s = {armor = 10, magic_res = 25}},
	item_gungir = {c = 4650, s = {int = 20, mana = 200}, act = true, parts = {"item_rod_of_atos", "item_point_booster", "item_chasm_stone", "item_recipe_gungir"}},
	item_hand_of_midas = {c = 2200, s = {attack_speed = 40}, act = true, parts = {"item_gloves", "item_recipe_hand_of_midas"}},
	item_harpoon = {c = 4700, s = {agi = 15, damage = 25, mana_regen = 2.5, str = 30}, e = "a", act = true, mob = true, parts = {"item_echo_sabre", "item_dragon_lance"}},
	item_headdress = {c = 425, s = {hp_regen = 0.5}},
	item_heart = {c = 5300, s = {str = 40}, parts = {"item_reaver", "item_ring_of_tarrasque", "item_recipe_heart"}},
	item_heavens_halberd = {c = 2400, s = {armor = 4.5, hp_regen = 4.5, str = 12}, act = true, parts = {"item_ogre_axe", "item_helm_of_iron_will", "item_recipe_heavens_halberd"}},
	item_helm_of_iron_will = {c = 975, s = {armor = 4, hp_regen = 4}},
	item_helm_of_the_dominator = {c = 2550, s = {all = 6, armor = 6, hp_regen = 6}, act = true, parts = {"item_helm_of_iron_will", "item_crown", "item_recipe_helm_of_the_dominator"}},
	item_helm_of_the_overlord = {c = 5650, s = {all = 21, armor = 7, hp_regen = 7}, act = true, parts = {"item_helm_of_the_dominator", "item_ultimate_orb", "item_recipe_helm_of_the_overlord"}},
	item_holy_locket = {c = 2250, s = {all = 7, hp = 0, mana = 0}, act = true, parts = {"item_magic_wand", "item_crown", "item_recipe_holy_locket"}},
	item_hurricane_pike = {c = 4550, s = {agi = 20, attack_range = 130, attack_speed = 100, hp = 200, int = 15, str = 15}, act = true, mob = true, parts = {"item_force_staff", "item_dragon_lance", "item_recipe_hurricane_pike"}},
	item_hydras_breath = {c = 5900, s = {attack_range = 150}, e = "a", parts = {"item_specialists_array", "item_dragon_lance", "item_orb_of_venom", "item_recipe_hydras_breath"}},
	item_hyperstone = {c = 2000, s = {attack_speed = 60}},
	item_ice_dragon_maw = {c = 1500, s = {attack_range = 100, damage = 12}},
	item_infused_raindrop = {c = 225, s = {mana_regen = 0.6}},
	item_invis_sword = {c = 3250, s = {attack_speed = 35, damage = 25}, act = true, parts = {"item_claymore", "item_blitz_knuckles", "item_shadow_amulet"}},
	item_javelin = {c = 900, e = "a"},
	item_kaya = {c = 2000, s = {int = 16, spell_amp = 6}, parts = {"item_staff_of_wizardry", "item_robe", "item_recipe_kaya"}},
	item_kaya_and_sange = {c = 4000, s = {int = 16, spell_amp = 10, str = 16}, e = "s", parts = {"item_kaya", "item_sange"}},
	item_lesser_crit = {c = 2000, s = {damage = 32}, e = "a", parts = {"item_claymore", "item_blades_of_attack", "item_recipe_lesser_crit"}},
	item_lifesteal = {c = 900, s = {lifesteal = 18}},
	item_longclaws_amulet = {c = 750, e = "s"},
	item_lotus_orb = {c = 3850, s = {armor = 10, hp_regen = 6.5, mana = 250, mana_regen = 4}, act = true, parts = {"item_pers", "item_platemail", "item_energy_booster", "item_recipe_lotus_orb"}},
	item_maelstrom = {c = 2950, s = {attack_speed = 25, damage = 25}, e = "a", parts = {"item_mithril_hammer", "item_gloves", "item_recipe_maelstrom"}},
	item_mage_slayer = {c = 3100, s = {damage = 12, hp_regen = 5.5, magic_res = 18, mana_regen = 2.5}, e = "s", parts = {"item_pers", "item_cloak", "item_blades_of_attack", "item_orb_of_venom"}},
	item_magic_stick = {c = 200, act = true},
	item_magic_wand = {c = 460, s = {all = 3}, act = true, parts = {"item_magic_stick", "item_branches", "item_branches", "item_recipe_magic_wand"}},
	item_manta = {c = 4550, s = {agi = 26, attack_speed = 15, int = 10, ms = 6, str = 10}, act = true, parts = {"item_yasha", "item_diadem", "item_recipe_manta"}},
	item_mantle = {c = 140, s = {int = 3}},
	item_mask_of_madness = {c = 1800, s = {attack_speed = 10, damage = 15, lifesteal = 22}, e = "a", act = true, parts = {"item_lifesteal", "item_quarterstaff"}},
	item_mekansm = {c = 1775, s = {armor = 5}, act = true, parts = {"item_headdress", "item_chainmail", "item_recipe_mekansm"}},
	item_meteor_hammer = {c = 2750, s = {agi = 6, int = 22, spell_amp = 6, str = 6}, act = true, parts = {"item_kaya", "item_crown", "item_recipe_meteor_hammer"}},
	item_mithril_hammer = {c = 1600, s = {damage = 24}},
	item_mjollnir = {c = 5500, s = {attack_speed = 90, damage = 25}, e = "a", act = true, parts = {"item_maelstrom", "item_hyperstone", "item_recipe_mjollnir"}},
	item_monkey_king_bar = {c = 5000, s = {attack_speed = 50, damage = 55}, e = "a", parts = {"item_demon_edge", "item_blitz_knuckles", "item_quarterstaff", "item_recipe_monkey_king_bar"}},
	item_moon_shard = {c = 4000, s = {attack_speed = 140}, act = true, parts = {"item_hyperstone", "item_hyperstone"}},
	item_mystic_staff = {c = 2800, s = {int = 25}},
	item_necronomicon = {c = 2700, s = {int = 15, str = 6}, act = true, parts = {"item_staff_of_wizardry", "item_belt_of_strength", "item_recipe_necronomicon"}},
	item_necronomicon_2 = {c = 3950, s = {int = 15, str = 6}, act = true, parts = {"item_necronomicon", "item_recipe_necronomicon"}},
	item_necronomicon_3 = {c = 5200, s = {int = 15, str = 6}, act = true, parts = {"item_necronomicon_2", "item_recipe_necronomicon"}},
	item_necronomicon_4 = {c = 6450, s = {int = 45, str = 35}, act = true, parts = {"item_necronomicon_3", "item_recipe_necronomicon_4"}},
	item_null_talisman = {c = 505, s = {agi = 2, int = 5, mana = 60, mana_regen = 1, str = 2}, parts = {"item_circlet", "item_mantle", "item_recipe_null_talisman"}},
	item_nullifier = {c = 4350, s = {armor = 10, damage = 75, hp_regen = 0}, act = true, parts = {"item_relic", "item_splintmail"}},
	item_oblivion_staff = {c = 1625, s = {attack_speed = 35, int = 10, mana_regen = 1.25}, parts = {"item_blitz_knuckles", "item_robe", "item_sobi_mask"}},
	item_oblivions_locket = {c = 600, s = {all = 5}, act = true},
	item_octarine_core = {c = 5100, s = {cdr = 20, hp = 450, mana = 450, mana_regen = 6}, parts = {"item_soul_booster", "item_tiara_of_selemene", "item_recipe_octarine_core"}},
	item_ogre_axe = {c = 1000, s = {str = 10}},
	item_orb_of_corrosion = {c = 880, s = {agi = 7}, e = "a", parts = {"item_orb_of_frost", "item_blight_stone", "item_slippers", "item_slippers"}},
	item_orb_of_frost = {c = 300},
	item_orb_of_venom = {c = 350},
	item_orchid = {c = 3275, s = {attack_speed = 35, damage = 20, int = 12, mana_regen = 2.5}, act = true, parts = {"item_oblivion_staff", "item_claymore", "item_recipe_orchid"}},
	item_overwhelming_blink = {c = 6800, s = {str = 25}, e = "a", act = true, mob = true, parts = {"item_blink", "item_reaver", "item_recipe_overwhelming_blink"}},
	item_pavise = {c = 1250, s = {armor = 3, hp = 175, mana = 175}, act = true, parts = {"item_wizard_hat", "item_fluffy_hat", "item_ring_of_protection", "item_recipe_pavise"}},
	item_paw_of_lucius = {c = 1250, s = {attack_speed = 15, str = 8}},
	item_pelt_of_the_old_wolf = {c = 1700, s = {armor = 4, evasion = 16}, parts = {"item_wind_lace", "item_ring_of_protection", "item_talisman_of_evasion"}},
	item_pers = {c = 1400, s = {hp_regen = 5.5, mana_regen = 2.25}, parts = {"item_ring_of_health", "item_void_stone"}},
	item_phase_boots = {c = 1450, s = {armor = 4, attack_speed = 0, damage = 15}, act = true, boots = true, parts = {"item_boots", "item_chainmail", "item_blades_of_attack"}},
	item_phylactery = {c = 2600, s = {all = 6, hp_regen = 5.5, mana_regen = 2.25}, e = "a", parts = {"item_pers", "item_diadem", "item_recipe_phylactery"}},
	item_pipe = {c = 3725, s = {all = 0, hp_regen = 14, magic_res = 20}, act = true, parts = {"item_ring_of_tarrasque", "item_cloak", "item_shawl", "item_recipe_pipe"}},
	item_platemail = {c = 1400, s = {armor = 10}},
	item_pocket_roshan = {c = 1000, act = true},
	item_point_booster = {c = 1200, s = {hp = 175, mana = 175}},
	item_power_treads = {c = 1400, s = {attack_speed = 25, damage = 0}, act = true, boots = true, parts = {"item_boots", "item_gloves", "item_belt_of_strength"}},
	item_precious_egg = {c = 600, s = {all = 6}},
	item_preserved_skull = {c = 3000, s = {int = 15}, e = "s"},
	item_quarterstaff = {c = 900, s = {damage = 10}},
	item_quelling_blade = {c = 100, act = true},
	item_radiance = {c = 4700, s = {damage = 55}, act = true, parts = {"item_relic", "item_talisman_of_evasion"}},
	item_rapier = {c = 5600, s = {damage = 250, spell_amp = 25}, act = true, parts = {"item_relic", "item_demon_edge"}},
	item_reaver = {c = 2800, s = {str = 25}},
	item_recipe_abyssal_blade = {c = 1275},
	item_recipe_aeon_disk = {c = 1200},
	item_recipe_aether_lens = {c = 600},
	item_recipe_ancient_janggo = {c = 525},
	item_recipe_arcane_blink = {c = 1750},
	item_recipe_arcane_boots = {c = 325},
	item_recipe_armlet = {c = 625},
	item_recipe_assault = {c = 1300},
	item_recipe_basher = {c = 825},
	item_recipe_berserkers_sabatons = {c = 2000},
	item_recipe_bfury = {c = 400},
	item_recipe_black_king_bar = {c = 1450},
	item_recipe_blade_mail = {c = 400},
	item_recipe_bloodslinger = {c = 420},
	item_recipe_bloodthorn = {c = 1350},
	item_recipe_bracer = {c = 210},
	item_recipe_broom_handle = {c = 325},
	item_recipe_caduceus = {c = 600},
	item_recipe_consecrated_wraps = {c = 700},
	item_recipe_crellas_crozier = {c = 300},
	item_recipe_crimson_guard = {c = 625},
	item_recipe_cyclone = {c = 675},
	item_recipe_dagon = {c = 1100},
	item_recipe_dc_ballista = {c = 1800},
	item_recipe_dc_conjurers_catalyst = {c = 200},
	item_recipe_dc_devils_will = {c = 1100},
	item_recipe_dc_divine_regalia = {c = 600},
	item_recipe_dc_elven_tunic = {c = 500},
	item_recipe_dc_enchanted_quiver = {c = 700},
	item_recipe_dc_fairy_trinket = {c = 460},
	item_recipe_dc_giants_ring = {c = 1200},
	item_recipe_dc_grove_bow = {c = 375},
	item_recipe_dc_imp_claw = {c = 500},
	item_recipe_dc_keen_optic = {c = 200},
	item_recipe_dc_ofrenda = {c = 200},
	item_recipe_dc_paladin_sword = {c = 1000},
	item_recipe_dc_penta_edged_sword = {c = 1500},
	item_recipe_dc_princes_knife = {c = 750},
	item_recipe_dc_quickening_charm = {c = 600},
	item_recipe_dc_spell_prism = {c = 600},
	item_recipe_dc_timeless_relic = {c = 1000},
	item_recipe_dc_trickster_cloak = {c = 1200},
	item_recipe_dc_trident = {c = 1000},
	item_recipe_dc_vambrace = {c = 990},
	item_recipe_devastator = {c = 400},
	item_recipe_diffusal_blade = {c = 1050},
	item_recipe_disperser = {c = 800},
	item_recipe_dragon_lance = {c = 550},
	item_recipe_essence_distiller = {c = 150},
	item_recipe_eternal_shroud = {c = 900},
	item_recipe_ethereal_blade = {c = 900},
	item_recipe_falcon_blade = {c = 250},
	item_recipe_force_staff = {c = 950},
	item_recipe_glimmer_cape = {c = 800},
	item_recipe_greater_crit = {c = 1000},
	item_recipe_guardian_greaves = {c = 1075},
	item_recipe_gungir = {c = 300},
	item_recipe_hand_of_midas = {c = 1750},
	item_recipe_heart = {c = 800},
	item_recipe_heavens_halberd = {c = 425},
	item_recipe_helm_of_the_dominator = {c = 1125},
	item_recipe_helm_of_the_overlord = {c = 300},
	item_recipe_holy_locket = {c = 1340},
	item_recipe_hurricane_pike = {c = 350},
	item_recipe_hydras_breath = {c = 1000},
	item_recipe_kaya = {c = 550},
	item_recipe_lesser_crit = {c = 200},
	item_recipe_lotus_orb = {c = 250},
	item_recipe_maelstrom = {c = 900},
	item_recipe_magic_wand = {c = 150},
	item_recipe_manta = {c = 1550},
	item_recipe_mekansm = {c = 850},
	item_recipe_meteor_hammer = {c = 300},
	item_recipe_mjollnir = {c = 550},
	item_recipe_monkey_king_bar = {c = 900},
	item_recipe_necronomicon = {c = 1250},
	item_recipe_necronomicon_4 = {c = 1250},
	item_recipe_null_talisman = {c = 210},
	item_recipe_octarine_core = {c = 400},
	item_recipe_orchid = {c = 300},
	item_recipe_overwhelming_blink = {c = 1750},
	item_recipe_pavise = {c = 575},
	item_recipe_phylactery = {c = 200},
	item_recipe_pipe = {c = 675},
	item_recipe_refresher = {c = 1600},
	item_recipe_rod_of_atos = {c = 250},
	item_recipe_sange = {c = 550},
	item_recipe_sheepstick = {c = 700},
	item_recipe_shivas_guard = {c = 1250},
	item_recipe_silver_edge = {c = 250},
	item_recipe_skypiercer = {c = 300},
	item_recipe_slippers_of_the_abyss = {c = 1150},
	item_recipe_solar_crest = {c = 600},
	item_recipe_soul_ring = {c = 350},
	item_recipe_specialists_array = {c = 550},
	item_recipe_sphere = {c = 600},
	item_recipe_spirit_vessel = {c = 850},
	item_recipe_starforge = {c = 450},
	item_recipe_swift_blink = {c = 1750},
	item_recipe_travel_boots = {c = 2000},
	item_recipe_treads_of_ermacor = {c = 2000},
	item_recipe_trident = {c = 1},
	item_recipe_ultimate_scepter_2 = {c = 1600},
	item_recipe_urn_of_shadows = {c = 370},
	item_recipe_vampire_fangs = {c = 300},
	item_recipe_veil_of_discord = {c = 350},
	item_recipe_wand_of_the_brine = {c = 600},
	item_recipe_watchers_gaze = {c = 1500},
	item_recipe_wind_waker = {c = 1400},
	item_recipe_witch_blade = {c = 650},
	item_recipe_wraith_band = {c = 210},
	item_recipe_wraith_pact = {c = 400},
	item_recipe_yasha = {c = 550},
	item_refresher = {c = 5000, s = {damage = 0, hp_regen = 14, mana_regen = 7}, act = true, parts = {"item_ring_of_tarrasque", "item_tiara_of_selemene", "item_recipe_refresher"}},
	item_refresher_shard = {c = 1000, s = {damage = 0, hp_regen = 0, mana_regen = 0}, act = true},
	item_relic = {c = 3400, s = {damage = 55}},
	item_ring_of_basilius = {c = 425, s = {mana_regen = 0.25}},
	item_ring_of_health = {c = 700, s = {hp_regen = 4.5}},
	item_ring_of_protection = {c = 175, s = {armor = 2}},
	item_ring_of_regen = {c = 175, s = {hp_regen = 1.25}},
	item_ring_of_tarrasque = {c = 1700, s = {hp_regen = 12}},
	item_ristuls_devotion = {c = 3800, s = {mana_regen = 1}, e = "s", parts = {"item_vladmir", "item_splintmail", "item_voodoo_mask"}},
	item_robe = {c = 450, s = {int = 6}},
	item_rod_of_atos = {c = 2250, s = {int = 15}, act = true, parts = {"item_staff_of_wizardry", "item_vitality_booster", "item_recipe_rod_of_atos"}},
	item_royale_with_cheese = {c = 2, act = true},
	item_sange = {c = 2000, s = {str = 16}, parts = {"item_ogre_axe", "item_belt_of_strength", "item_recipe_sange"}},
	item_sange_and_yasha = {c = 4000, s = {agi = 16, attack_speed = 20, status_res = 16, str = 16}, parts = {"item_sange", "item_yasha"}},
	item_satanic = {c = 5050, s = {damage = 25, lifesteal = 25, str = 25}, act = true, parts = {"item_reaver", "item_claymore", "item_lifesteal"}},
	item_shadow_amulet = {c = 900, act = true},
	item_shawl = {c = 450, s = {magic_res = 10}},
	item_sheepstick = {c = 5200, s = {int = 30, mana_regen = 8.5}, act = true, parts = {"item_mystic_staff", "item_tiara_of_selemene", "item_recipe_sheepstick"}},
	item_shivas_guard = {c = 4500, s = {armor = 17, hp_regen = 0}, e = "a", act = true, parts = {"item_platemail", "item_splintmail", "item_chasm_stone", "item_recipe_shivas_guard"}},
	item_sign_of_the_arachnid = {c = 2500, s = {agi = 15, attack_speed = 20}},
	item_silver_edge = {c = 5700, s = {attack_speed = 35, damage = 70, int = 0, mana_regen = 0, str = 0}, act = true, parts = {"item_invis_sword", "item_demon_edge", "item_recipe_silver_edge"}},
	item_skadi = {c = 5900, s = {all = 32, hp = 0, mana = 0}, e = "a", parts = {"item_ultimate_orb", "item_ultimate_orb", "item_orb_of_frost"}},
	item_skypiercer = {c = 6000, s = {armor = 5, evasion = 25, hp_regen = 5, str = 35}, act = true, parts = {"item_heavens_halberd", "item_sange", "item_talisman_of_evasion", "item_recipe_skypiercer"}},
	item_slippers = {c = 140, s = {agi = 3}},
	item_slippers_of_the_abyss = {c = 5800, s = {armor = 6, evasion = 20, lifesteal = 25, ms = 65}, e = "a", act = true, boots = true, parts = {"item_phase_boots", "item_mask_of_madness", "item_talisman_of_evasion", "item_recipe_slippers_of_the_abyss"}},
	item_smoke_of_deceit = {c = 50, s = {ms = 25}, act = true},
	item_sobi_mask = {c = 175, s = {mana_regen = 0.7}},
	item_solar_crest = {c = 2575, s = {all = 0, armor = 7, hp = 200, mana = 200}, e = "a", act = true, parts = {"item_pavise", "item_chainmail", "item_wind_lace", "item_recipe_solar_crest"}},
	item_soul_booster = {c = 3000, s = {hp = 425, mana = 425}, parts = {"item_point_booster", "item_vitality_booster", "item_energy_booster"}},
	item_soul_ring = {c = 805, s = {armor = 2, str = 6}, act = true, parts = {"item_ring_of_protection", "item_gauntlets", "item_gauntlets", "item_recipe_soul_ring"}},
	item_specialists_array = {c = 2550, e = "a", parts = {"item_blade_of_alacrity", "item_broadsword", "item_recipe_specialists_array"}},
	item_sphere = {c = 4800, s = {all = 17, hp_regen = 6.5, mana_regen = 4.25}, act = true, parts = {"item_pers", "item_ultimate_orb", "item_recipe_sphere"}},
	item_spirit_vessel = {c = 2725, s = {all = 10, armor = 2, hp = 0, mana_regen = 1.75}, act = true, parts = {"item_urn_of_shadows", "item_diadem", "item_recipe_spirit_vessel"}},
	item_splintmail = {c = 950, s = {armor = 7}},
	item_staff_of_wizardry = {c = 1000, s = {int = 10}},
	item_starforge = {c = 6000, s = {agi = 24, int = 40, spell_amp = 6, str = 24}, act = true, parts = {"item_meteor_hammer", "item_ultimate_orb", "item_recipe_starforge"}},
	item_stonework_pendant = {c = 3750, s = {spell_lifesteal = 10}},
	item_stony_coat = {c = 3250, s = {armor = 8, str = 16}},
	item_stout_shield = {c = 100},
	item_swift_blink = {c = 6800, s = {agi = 25, ms = 40}, act = true, mob = true, parts = {"item_blink", "item_eagle", "item_recipe_swift_blink"}},
	item_talisman_of_evasion = {c = 1300, s = {evasion = 15}},
	item_tango = {c = 90, s = {hp_regen = 7}, act = true},
	item_tango_single = {c = 30, s = {hp_regen = 3.5}, act = true},
	item_tiara_of_selemene = {c = 1700, s = {mana_regen = 5}},
	item_tome_of_knowledge = {c = 75, act = true},
	item_tpscroll = {c = 100, act = true},
	item_tranquil_boots = {c = 900, s = {armor = 0, hp_regen = 14, ms = 65}, boots = true, parts = {"item_boots", "item_wind_lace", "item_ring_of_regen"}},
	item_travel_boots = {c = 2500, s = {ms = 90}, boots = true, parts = {"item_boots", "item_recipe_travel_boots"}},
	item_travel_boots_2 = {c = 4500, s = {ms = 110}, boots = true, parts = {"item_travel_boots", "item_recipe_travel_boots"}},
	item_treads_of_ermacor = {c = 5400, s = {all = 12, attack_speed = 30, ms = 70}, e = "a", act = true, boots = true, parts = {"item_power_treads", "item_dc_vambrace", "item_recipe_treads_of_ermacor"}},
	item_trident = {c = 6001, s = {agi = 30, attack_speed = 30, int = 30, spell_amp = 30, status_res = 30, str = 30}, e = "a", parts = {"item_kaya", "item_sange", "item_yasha", "item_recipe_trident"}},
	item_ultimate_orb = {c = 2800, s = {all = 15}},
	item_ultimate_scepter = {c = 4200, s = {all = 10, hp = 175, mana = 175}, parts = {"item_point_booster", "item_staff_of_wizardry", "item_ogre_axe", "item_blade_of_alacrity"}},
	item_ultimate_scepter_2 = {c = 5800, parts = {"item_ultimate_scepter", "item_recipe_ultimate_scepter_2"}},
	item_ultimate_scepter_roshan = {c = 5800, act = true},
	item_urn_of_shadows = {c = 875, s = {all = 2, armor = 2, mana_regen = 1}, act = true, parts = {"item_sobi_mask", "item_ring_of_protection", "item_circlet", "item_recipe_urn_of_shadows"}},
	item_vampire_fangs = {c = 0, s = {spell_lifesteal = 8}, e = "a", parts = {"item_lifesteal", "item_voodoo_mask", "item_recipe_vampire_fangs"}},
	item_vanguard = {c = 1700, s = {hp = 250, hp_regen = 4.5}, parts = {"item_vitality_booster", "item_ring_of_health"}},
	item_veil_of_discord = {c = 1700, s = {hp = 175, int = 10, spell_amp = 8, spell_lifesteal = 18}, act = true, parts = {"item_voodoo_mask", "item_robe", "item_fluffy_hat", "item_recipe_veil_of_discord"}},
	item_vitality_booster = {c = 1000, s = {hp = 250}},
	item_vladmir = {c = 2200, s = {mana_regen = 0.75}, parts = {"item_buckler", "item_ring_of_basilius", "item_lifesteal", "item_blades_of_attack"}},
	item_void_stone = {c = 700, s = {mana_regen = 1.75}},
	item_voodoo_mask = {c = 650, s = {spell_lifesteal = 15}},
	item_wand_of_the_brine = {c = 5500, s = {int = 50, spell_amp = 10}, act = true, parts = {"item_mystic_staff", "item_kaya", "item_recipe_wand_of_the_brine"}},
	item_ward_dispenser = {c = 50, s = {hp = 75}, e = "s", act = true, parts = {"item_ward_sentry", "item_ward_observer"}},
	item_ward_observer = {c = 0, act = true},
	item_ward_sentry = {c = 50, act = true},
	item_watchers_gaze = {c = 5975, s = {armor = 8, damage = 80, hp_regen = 8}, e = "a", act = true, parts = {"item_desolator", "item_helm_of_iron_will", "item_recipe_watchers_gaze"}},
	item_wind_lace = {c = 225, s = {ms = 15}},
	item_wind_waker = {c = 6800, s = {int = 35, mana_regen = 3, ms = 25}, act = true, parts = {"item_cyclone", "item_mystic_staff", "item_recipe_wind_waker"}},
	item_winter_embrace = {c = 750, s = {armor = 3, int = 9}, e = "a"},
	item_witch_blade = {c = 2775, s = {armor = 5, attack_speed = 40, int = 12, mana_regen = 1.5}, e = "a", parts = {"item_oblivion_staff", "item_chainmail", "item_recipe_witch_blade"}},
	item_wizard_hat = {c = 250, s = {mana = 125}},
	item_wraith_band = {c = 505, s = {agi = 5, armor = 1.75, attack_speed = 10, int = 2, str = 2}, parts = {"item_circlet", "item_slippers", "item_recipe_wraith_band"}},
	item_wraith_pact = {c = 3800, s = {hp = 250, mana = 250}, act = true, parts = {"item_vladmir", "item_point_booster", "item_recipe_wraith_pact"}},
	item_yasha = {c = 2000, s = {agi = 16, attack_speed = 15}, parts = {"item_blade_of_alacrity", "item_boots_of_elves", "item_recipe_yasha"}},
	item_yasha_and_kaya = {c = 4000, s = {agi = 16, attack_speed = 20, int = 16, spell_amp = 10}, parts = {"item_yasha", "item_kaya"}},
}
local SHARD_OF = {
	arc_warden = {"tempest_double"},
	axe = {"culling_blade"},
	dark_seer = {"surge"},
	dazzle = {"nothl_projection"},
	gyrocopter = {"homing_missile"},
	invoker = {"emp", "sun_strike"},
	keeper_of_the_light = {"radiant_bind"},
	legion_commander = {"overwhelming_odds"},
	mars = {"spear"},
	void_spirit = {"aether_remnant"},
}
-- @generated end

-- rarity words as the shop prints them, in both languages
local RARITY = {
	COMMON = 1, UNCOMMON = 2, RARE = 3, EPIC = 4, MYTHICAL = 4, LEGENDARY = 5, ANCIENT = 6, DIVINE = 7, IMMORTAL = 8,
	ELDRITCH = -3, CURSED = -3, CURSE = -3,
	["ОБЫЧНАЯ"] = 1, ["ОБЫЧНЫЙ"] = 1, ["ОБЫЧНОЕ"] = 1,
	["НЕОБЫЧНАЯ"] = 2, ["НЕОБЫЧНЫЙ"] = 2, ["НЕОБЫЧНОЕ"] = 2,
	["РЕДКАЯ"] = 3, ["РЕДКИЙ"] = 3, ["РЕДКОЕ"] = 3,
	["ЭПИЧЕСКАЯ"] = 4, ["ЭПИЧЕСКИЙ"] = 4, ["ЭПИЧЕСКОЕ"] = 4,
	["МИФИЧЕСКАЯ"] = 4, ["МИФИЧЕСКИЙ"] = 4, ["МИФИЧЕСКОЕ"] = 4,
	["ЛЕГЕНДАРНАЯ"] = 5, ["ЛЕГЕНДАРНЫЙ"] = 5, ["ЛЕГЕНДАРНОЕ"] = 5,
	["ДРЕВНЯЯ"] = 6, ["ДРЕВНИЙ"] = 6, ["ДРЕВНЕЕ"] = 6,
	["БОЖЕСТВЕННАЯ"] = 7, ["БОЖЕСТВЕННЫЙ"] = 7, ["БОЖЕСТВЕННОЕ"] = 7,
	["БЕССМЕРТНАЯ"] = 8, ["БЕССМЕРТНЫЙ"] = 8, ["БЕССМЕРТНОЕ"] = 8,
	["ЖУТКАЯ"] = -3, ["ЖУТКИЙ"] = -3, ["ЖУТКОЕ"] = -3,
	["ПОТУСТОРОННЯЯ"] = -3, ["ПОТУСТОРОННИЙ"] = -3, ["ПОТУСТОРОННЕЕ"] = -3,
	["ПРОКЛЯТАЯ"] = -3, ["ПРОКЛЯТЫЙ"] = -3, ["ПРОКЛЯТОЕ"] = -3,
	["НЕВЕДОМАЯ"] = -3, ["НЕВЕДОМЫЙ"] = -3, ["НЕВЕДОМОЕ"] = -3,
	["КОШМАРНАЯ"] = -3, ["КОШМАРНЫЙ"] = -3, ["КОШМАРНОЕ"] = -3,
	-- title-case aliases in case a caller bypasses upper()
	["Обычная"] = 1, ["Обычный"] = 1, ["Обычное"] = 1,
	["Необычная"] = 2, ["Необычный"] = 2, ["Необычное"] = 2,
	["Редкая"] = 3, ["Редкий"] = 3, ["Редкое"] = 3,
	["Эпическая"] = 4, ["Эпический"] = 4, ["Эпическое"] = 4,
	["Мифическая"] = 4, ["Мифический"] = 4, ["Мифическое"] = 4,
	["Легендарная"] = 5, ["Легендарный"] = 5, ["Легендарное"] = 5,
	["Древняя"] = 6, ["Древний"] = 6, ["Древнее"] = 6,
	["Божественная"] = 7, ["Божественный"] = 7, ["Божественное"] = 7,
	["Бессмертная"] = 8, ["Бессмертный"] = 8, ["Бессмертное"] = 8,
	["Жуткая"] = -3, ["Жуткий"] = -3, ["Жуткое"] = -3,
	["Потусторонняя"] = -3, ["Потусторонний"] = -3, ["Потустороннее"] = -3,
	["Проклятая"] = -3, ["Проклятый"] = -3, ["Проклятое"] = -3,
}
local TIER_POINTS = {S = 5, A = 4, B = 3, C = 2, D = 1}
local SHOPKEEPER = "npc_dota_dark_carnival_funhouse_event_npc_funhouse_shopkeeper"
--#endregion

--#region Events
-- shop and dialog open/close arrive as CUserMsg_CustomGameEvent (148): event name + base64 KV blob
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local b64_index = {}
for i = 1, #B64 do b64_index[B64:sub(i, i)] = i - 1 end

local function from_base64(text)
	local out, bits, count = {}, 0, 0
	for ch in text:gmatch("[%w%+/]") do
		bits = bits * 64 + b64_index[ch]
		count = count + 6
		if count >= 8 then
			count = count - 8
			local byte = math.floor(bits / 2 ^ count) % 256
			out[#out + 1] = string.char(byte)
			-- keep only the bits not used yet, or the number grows past float precision
			bits = bits % 2 ^ count
		end
	end
	return table.concat(out)
end

-- "VBKV" | crc32 | body; body = 0x00 name 0x00 | (type, key, value)... | 0x0B
local function read_kv(blob)
	if blob:sub(1, 4) ~= "VBKV" then return nil end
	local pos = 9
	local function cstring()
		local stop = blob:find("\0", pos, true)
		if not stop then return nil end
		local s = blob:sub(pos, stop - 1)
		pos = stop + 1
		return s
	end
	if blob:byte(pos) ~= 0 then return nil end
	pos = pos + 1
	cstring()
	local out = {}
	while pos <= #blob do
		local kind = blob:byte(pos)
		pos = pos + 1
		if kind == 8 or kind == 11 then break end
		local key = cstring()
		if not key then break end
		if kind == 1 then
			out[key] = cstring()
		elseif kind == 2 or kind == 3 then
			local fmt = kind == 2 and "<i4" or "<f"
			out[key] = string.unpack(fmt, blob, pos)
			pos = pos + 4
		else
			break
		end
	end
	return out
end

local B = {} -- forward declaration so net handlers, read_craftable_specials & refresh_shop can access B at runtime
local dialog = nil -- {npc = unit name, entindex, opened}

local function on_custom_event(name, data)
	local hero = Heroes.GetLocal()
	local lp = Players and Players.GetLocal and Players.GetLocal() or nil
	local my_pid = lp and Player and Player.GetPlayerID and Player.GetPlayerID(lp) or nil
	if my_pid ~= nil and data.player_id ~= nil and data.player_id ~= my_pid then return end
	if hero and data.entindex_hero ~= nil and data.entindex_hero ~= Entity.GetIndex(hero) then return end
	if name == "interact_event_npc" then
		local npc_nm = data.event_npc_name or ""
		if npc_nm == SHOPKEEPER and dialog and dialog.npc == SHOPKEEPER and B and B.shop_panel_visible and B.shop_panel_visible() then
			-- Teammate opened shop while OUR shop is already open: keep our visit timestamp so buyer state doesn't reset!
			return
		end
		dialog = {npc = npc_nm, entindex = data.entindex_event_npc, opened = os.clock()}
	elseif name == "interact_event_npc_response" then
		local dismissed = (data.dismiss or 0) == 1 or (data.event_npc_response or 0) == 0
		local non_shop_pick = dialog and dialog.npc ~= SHOPKEEPER and (data.event_npc_response or 0) > 0
		if dismissed or non_shop_pick then
			-- Ignore teammate shop close broadcast while OUR ShopIsOpen panel is still actively visible!
			if dialog and dialog.npc == SHOPKEEPER and B and B.shop_panel_visible and B.shop_panel_visible() then
				return
			end
			-- Clear immediately so souvenir/NPC hints vanish right after clicking an option;
			-- multi-step NPCs re-attach automatically via recover_dialog() if EventDialogActive stays set.
			dialog = nil
			Config.WriteString("dc_shared", "npc_pick", "")
		end
	end
end

function build.OnPostReceivedNetMessage(msg)
	if not msg or msg.message_id ~= 148 or not msg.msg_object then return end
	local ok, js = pcall(protobuf.decodeToJSONfromObject, msg.msg_object)
	if not (ok and type(js) == "string") then return end
	local name = js:match('"event_name":%s*"([^"]*)"')
	if name == "on_affix_socket_changed" then
		if B then
			local now = os.clock()
			B.socket_changed_at = now
			B.sockets_full_sig = nil
			if B.pending_loose_move then
				B.pending_loose_move.acked = true
				B.loose_next = math.min(B.loose_next or (now + 0.18), now + 0.18)
			end
		end
		return
	end
	if name ~= "interact_event_npc" and name ~= "interact_event_npc_response" then return end
	local data64 = js:match('"data":%s*"([^"]*)"')
	local kv = data64 and read_kv(from_base64(data64)) or {}
	on_custom_event(name, kv)
end
--#endregion

--#region Hero
local function title_case(text)
	return (text:lower():gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end

local function hero_key()
	local hero = Heroes.GetLocal()
	return hero and NPC.GetUnitName(hero):gsub("^npc_dota_hero_", "") or ""
end

local function plan()
	return HERO_PLAN[hero_key()] or {items = {}, abilities = {}}
end

local function is_caster()
	return not plan().attacker
end

local ATTRIBUTE = {[0] = "str", [1] = "agi", [2] = "int"}

-- per-stat multiplier on gold value for this hero; primary attribute counts extra since it adds damage
local function hero_profile(v)
	local hero = Heroes.GetLocal()
	local is_att = plan().attacker
	-- if replay data clearly builds right-click core (e.g. Act 2 Lina), adapt weights automatically
	if v and v.path then
		local att_c, spl_c = 0, 0
		for name in pairs(v.path) do
			local d = ITEM_DATA[name]
			if d and d.e == "a" then att_c = att_c + 1
			elseif d and d.e == "s" then spl_c = spl_c + 1 end
		end
		if att_c >= 3 and att_c > spl_c then is_att = true
		elseif spl_c >= 3 and spl_c > att_c then is_att = false end
	end
	local attack = is_att and 0.78 or 0.25
	local spell = 1 - attack
	local ranged = hero and NPC.IsRanged(hero)
	local surv = ui.survivability ~= nil and ui.survivability:Get() == true
	local w = {
		damage = 0.35 + 1.15 * attack, attack_speed = 0.35 + 1.15 * attack,
		lifesteal = (surv and 0.45 or 0.30) + attack * 0.95,
		attack_range = ranged and 0.35 + 1.1 * attack or 0,
		spell_amp = 0.35 + 1.18 * spell, cdr = 0.45 + 1.05 * spell, cast_range = 0.28 + 0.78 * spell,
		spell_lifesteal = (surv and 0.45 or 0.30) + spell * 0.95,
		mana = 0.40 + 0.50 * spell, mana_regen = 0.40 + 0.50 * spell,
		hp = surv and 1.08 or 0.80, armor = surv and 0.98 or 0.80, magic_res = surv and 0.98 or 0.78,
		hp_regen = surv and 0.85 or 0.60, evasion = 0.85, status_res = 0.82, ms = 0.65,
		str = surv and 0.88 or 0.72, agi = 0.78, int = 0.76,
	}
	local primary = hero and ATTRIBUTE[Hero.GetPrimaryAttribute(hero)]
	if primary then w[primary] = math.max(w[primary], 1.2) else w.str, w.agi, w.int = 1, 1, 1 end
	w.all = (w.str + w.agi + w.int) / 3
	return {w = w, effect = {a = 0.4 + attack, s = 0.4 + spell, n = 1}, surv = surv, attacker = is_att}
end

local function strip_dc(name)
	return (name:gsub("_dc$", ""))
end

-- Training Scope makes Assassinate our main scaling spell: when it is owned, its
-- affixes (and the relic's own affixes) are worth far more than usual.
local scope_cache = {at = -10, ok = false}
local function training_scope_owned()
	local t = os.clock()
	if t - scope_cache.at < 2 then return scope_cache.ok end
	scope_cache.at = t
	local hero = Heroes.GetLocal()
	local ok = false
	if hero and NPC.GetUnitName(hero) == "npc_dota_hero_sniper" then
		ok = fight.has_relic(hero, "item_dark_carnival_relic_training_scope")
	end
	scope_cache.ok = ok
	return ok
end

-- weight of an augment on this ability; nil when it isn't one of ours
local function ability_factor(ability)
	local hero = Heroes.GetLocal()
	if not hero then return nil end
	local key = hero_key()
	local short = strip_dc(ability)
	if training_scope_owned() then
		if short:find("assassinate", 1, true) then return 1.8, true end
		if short:find("relic_training_scope", 1, true) then return 1.7, true end
	end
	if short:sub(1, #key + 1) ~= key .. "_" then return nil end
	for i, stem in ipairs(plan().abilities) do
		if short:find(stem, 1, true) then return i == 1 and 1.6 or 1.2, i == 1 end
	end
	for i = 0, 23 do
		local a = NPC.GetAbilityByIndex(hero, i)
		if a and strip_dc(Ability.GetName(a)) == short then
			if Ability.IsUltimate(a) then return 1.1, false end
			-- the game rolls innate augments at half weight
			if Ability.IsInnate(a) then return 0.5, false end
			return Ability.GetLevel(a) > 0 and 0.9 or 0.6, false
		end
	end
	return 0.6, false
end
--#endregion

--#region Panels
local cached = {}
-- Craft-container cache for read_craftable_specials. Must be declared before that function:
-- the `shop` state table is declared later in this module and would be a nil global here.
local craft_cache = {box = nil, scan_at = nil}
local function find(id, prefer_custom)
	local panel = cached[id]
	local t_now = os.clock()
	B._find_next = B._find_next or {}
	if panel then
		local ok_v, valid = pcall(B._pvalid, panel)
		if ok_v and valid then
			if not prefer_custom then return panel end
			local ok_vis, vis = pcall(B._pvis, panel)
			-- Panorama can keep stale hidden panels alive with IsValid()==true after reloads/respawns:
			-- re-resolve if a cached CustomUI/shop panel is hidden (throttled to 0.25s so combat never hammers DOM).
			if (ok_vis and vis) or t_now < (B._find_next[id] or 0) then return panel end
		else
			cached[id] = nil
			panel = nil
		end
	elseif t_now < (B._find_next[id] or 0) then
		return nil
	end
	B._find_next[id] = t_now + 0.25
	local hud = Panorama.GetPanelByName("DotaHud", false)
	if not hud then return nil end
	local found
	if prefer_custom then
		local ok_cr, croot = pcall(B._pfind, hud, "CustomUIRoot")
		if ok_cr and croot then
			local ok_cf, cf = pcall(B._pfind, croot, id)
			if ok_cf and cf then found = cf end
		end
	end
	if not found then
		local ok_f, hf = pcall(B._pfind, hud, id)
		if ok_f and hf then found = hf end
	end
	cached[id] = found or panel
	return cached[id]
end

local diag_nodes = 0
-- Callback errors are already caught by pcall(fn, child), so an extra pcall(IsValid) for every
-- child was pure overhead: a card tree has hundreds of nodes and the shop reader runs at 1 Hz.
-- An invalid child simply fails fn and its own GetChildCount below, so the walk stays safe.
local function each_child(panel, fn, depth)
	if not panel then return end
	depth = depth or 0
	if depth > 14 then return end
	local ok_n, count = pcall(B._pchild_cnt, panel)
	if not (ok_n and type(count) == "number") then return end
	for i = 0, count - 1 do
		local ok_c, child = pcall(B._pchild_at, panel, i)
		if ok_c and child then
			diag_nodes = diag_nodes + 1
			local ok_f, res = pcall(fn, child)
			if ok_f and res ~= false then each_child(child, fn, depth + 1) end
		end
	end
end

local function text_of(panel)
	if not panel then return nil end
	local ok_t, txt = pcall(B._ptext, panel)
	return ok_t and txt or nil
end

local function bounds(panel)
	if not panel then return nil end
	local ok_b, b = pcall(B._pbounds, panel)
	if not (ok_b and b) then return nil end
	return b
end

local function item_from_src(src)
	if not src then return nil end
	local name = src:match("items/dark_carnival_game_mode/([%w_]+)%.png") or src:match("items/([%w_]+)%.png")
	return name and ("item_" .. name) or nil
end

-- GetImageSrc logs an engine error on anything but plain Image panels (item pictures are DOTAItemImage)
local function image_src(panel)
	if not panel then return nil end
	local ok_t, pt = pcall(panel.GetPanelType, panel)
	if ok_t and pt == "Image" then
		local ok_s, src = pcall(panel.GetImageSrc, panel)
		return ok_s and src or nil
	end
end

-- string.upper leaves Cyrillic alone; the RU shop may print names in either case
local function upper(text)
	text = text:upper()
	text = text:gsub("\xD0([\xB0-\xBF])", function(c) return "\xD0" .. string.char(c:byte() - 0x20) end)
	text = text:gsub("\xD1([\x80-\x8F])", function(c) return "\xD0" .. string.char(c:byte() + 0x20) end)
	return (text:gsub("\xD1\x91", "\xD0\x81"))
end

local ITEM_IDS = __require("assets.item_ids")

local function item_by_title(text)
	if not text or text == "" then return nil end
	return ITEM_BY_TITLE[text] or ITEM_BY_TITLE[upper(text)]
end

local function number_of(text)
	if not text then return nil end
	local digits = text:gsub("[^%d]", "")
	return tonumber(digits)
end

local function is_number(text)
	if not text then return false end
	-- Strip NBSP (U+00A0), narrow NBSP (U+202F), and Unicode spaces (U+2000..U+200B) used by RU/ICU locale
	local clean = text:gsub("\194\160", " "):gsub("\226\128\175", " "):gsub("\226\128[\128-\139]", " ")
	return clean:find("%d") ~= nil and clean:match("^%s*[%d%., ]+%s*$") ~= nil
end

local function gold()
	-- Fast path: reuse last confirmed visible Currency panel (1 C++ call instead of 5-10 FindChildTraverse walks!)
	local gp = B._gold_panel
	if gp then
		local ok_v, valid = pcall(B._pvalid, gp)
		if ok_v and valid then
			local ok_vis, vis = pcall(B._pvis, gp)
			if ok_vis and vis then
				local gt = text_of(gp)
				if gt and gt:match("%d") then
					local gn = number_of(gt)
					if gn and gn >= 0 then
						B.last_gold_src = "cached_gold"
						return gn
					end
				end
			end
		end
		B._gold_panel = nil
	end
	local best_pos, best_panel, saw_zero, zero_panel, src_tag = nil, nil, false, nil, "none"
	local function scan_panel(panel, tag)
		if not panel then return end
		local ok_vis, pvis = pcall(B._pvis, panel)
		local is_vis = ok_vis and pvis and true or false
		local own_t = text_of(panel)
		if own_t and own_t:match("%d") then
			local n = number_of(own_t)
			if n then
				if n > 0 and (is_vis or best_pos == nil) and (best_pos == nil or n > best_pos) then
					best_pos, best_panel, src_tag = n, (is_vis and panel or best_panel), tag
				elseif n == 0 and is_vis then
					saw_zero, zero_panel = true, zero_panel or panel
				end
			end
		end
		each_child(panel, function(p)
			local t = text_of(p)
			if t and t:match("%d") then
				local n = number_of(t)
				if n then
					local ok_cv, cvis = pcall(B._pvis, p)
					local vis = is_vis and (not ok_cv or cvis)
					if n > 0 and (vis or best_pos == nil) and (best_pos == nil or n > best_pos) then
						best_pos, best_panel, src_tag = n, (vis and p or best_panel), tag
					elseif n == 0 and vis then
						saw_zero, zero_panel = true, zero_panel or p
					end
				end
			end
		end)
	end
	local ids = {"Currency", "ShopCurrency", "GoldLabel", "CurrencyLabel", "PlayerGold"}
	-- 1) Prefer ShopFrame & CustomUIRoot; break immediately once found (never hammer 5x FindChildTraverse!)
	local frame = find("ShopFrame", true)
	if frame then
		for _, pid in ipairs(ids) do
			local ok_f, sp = pcall(B._pfind, frame, pid)
			if ok_f and sp then
				scan_panel(sp, "shop:" .. pid)
				if best_pos or saw_zero then break end
			end
		end
	end
	if not best_pos and not saw_zero then
		for _, pid in ipairs(ids) do
			local cp = find(pid, true)
			if cp then
				scan_panel(cp, "ui:" .. pid)
				if best_pos or saw_zero then break end
			end
		end
	end
	-- 2) If still 0/nil (and not confirmed visible 0), search visible ShopFrame header labels (throttled 0.8s)
	local t_g = os.clock()
	if not best_pos and not saw_zero and frame and t_g >= (B._gold_hdr_next or 0) then
		B._gold_hdr_next = t_g + 0.80
		local skip_sub = {
			BasicItemsContainer = true, EnchantmentScrollsContainer = true,
			LimitedTimeOffersContainer = true, LifeItem = true, RerollItem = true,
		}
		each_child(frame, function(p)
			local ok_id, pid = pcall(B._pid, p)
			if ok_id and pid then
				if skip_sub[pid] then return false end
				local lp = pid:lower()
				if lp:find("currency", 1, true) or lp == "gold" or lp:find("goldlabel", 1, true)
					or lp:find("goldamount", 1, true) or lp:find("playergold", 1, true) then
					local t = text_of(p)
					if t and t:match("%d") and is_number(t) then
						local n = number_of(t)
						if n and n > 0 and (best_pos == nil or n > best_pos) then
							best_pos, best_panel, src_tag = n, p, "hdr:" .. pid
						end
					end
				end
			end
		end)
	end
	-- 3) Last-resort Dota engine Player API (guarded with pcall)
	if not best_pos and Players and Players.GetLocal and Player and Player.GetTotalGold then
		local ok_g, pg = pcall(function()
			local lp = Players.GetLocal()
			return lp and Player.GetTotalGold(lp) or nil
		end)
		if ok_g and type(pg) == "number" and pg > 0 then
			best_pos, src_tag = math.floor(pg), "player_api"
		end
	end
	if best_panel then B._gold_panel = best_panel
	elseif zero_panel then B._gold_panel = zero_panel end
	if not best_pos then
		B.last_gold_src = saw_zero and "zero_vis" or src_tag
		return 0
	end
	B.last_gold_src = src_tag
	return best_pos
end

---@return table? augment {ability, title, rarity, lines}
local function read_augment(details)
	local aug = {lines = {}}
	local ok_cl, det_eld = pcall(function()
		return details:HasClass("Eldritch") or details:HasClass("IsEldritch") or details:HasClass("Cursed") or details:HasClass("IsCurse") or details:HasClass("Negative")
	end)
	if ok_cl and det_eld then aug.rarity = -3 end
	each_child(details, function(q)
		if not q:IsVisible() then return false end
		local id = q:GetID() or ""
		if id == "AugmentDetailsEldritch" or id:lower():find("eldritch", 1, true) or id:lower():find("curse", 1, true) then
			-- eldritch / negative stage-3 augments list their penalties in their own block
			aug.rarity = -3
			each_child(q, function(r)
				local t = text_of(r)
				if t and t ~= "" then aug.lines[#aug.lines + 1] = t end
			end)
			return false
		end
		if q:HasClass("Eldritch") or q:HasClass("IsEldritch") or q:HasClass("Cursed") or q:HasClass("AffixEldritch") then
			aug.rarity = -3
		end
		local parent = q:GetParent()
		if parent and parent:GetID() == "AugmentDetailsSocket" and id ~= "" then aug.ability = id end
		if id == "AugmentAbilityImage" and not aug.icon then aug.icon = image_src(q) end
		if id == "AugmentDetailsRarityLabel" then
			local word = q:GetText() or ""
			local trimmed = word:match("^%s*(.-)%s*$") or word
			local rval = RARITY[trimmed] or RARITY[upper(trimmed)]
			if not rval then
				local uw = upper(trimmed)
				if uw:find("ELDRITCH", 1, true) or uw:find("CURS", 1, true)
					or trimmed:find("Жутк", 1, true) or trimmed:find("ЖУТК", 1, true)
					or trimmed:find("Проклят", 1, true) or trimmed:find("ПРОКЛЯТ", 1, true)
					or trimmed:find("Потусторон", 1, true) or trimmed:find("ПОТУСТОРОН", 1, true) then
					rval = -3
				elseif uw:find("IMMORTAL", 1, true) or trimmed:find("Бессмерт", 1, true) or trimmed:find("БЕССМЕРТ", 1, true) then
					rval = 8
				elseif uw:find("DIVINE", 1, true) or trimmed:find("Божеств", 1, true) or trimmed:find("БОЖЕСТВ", 1, true) then
					rval = 7
				elseif uw:find("ANCIENT", 1, true) or trimmed:find("Древн", 1, true) or trimmed:find("ДРЕВН", 1, true) then
					rval = 6
				elseif uw:find("LEGEND", 1, true) or trimmed:find("Легенд", 1, true) or trimmed:find("ЛЕГЕНД", 1, true) then
					rval = 5
				elseif uw:find("EPIC", 1, true) or uw:find("MYTH", 1, true)
					or trimmed:find("Эпичес", 1, true) or trimmed:find("ЭПИЧЕС", 1, true)
					or trimmed:find("Мифичес", 1, true) or trimmed:find("МИФИЧЕС", 1, true) then
					rval = 4
				elseif uw:find("RARE", 1, true) or trimmed:find("Редк", 1, true) or trimmed:find("РЕДК", 1, true) then
					rval = 3
				elseif uw:find("UNCOMMON", 1, true) or trimmed:find("Необыч", 1, true) or trimmed:find("НЕОБЫЧ", 1, true) then
					rval = 2
				end
			end
			if rval and rval < 0 then
				aug.rarity = rval
			else
				aug.rarity = aug.rarity or rval or 1
			end
		elseif q:HasClass("AffixName") then
			aug.title = q:GetText()
		elseif q:HasClass("AffixBodyLine") then
			aug.lines[#aug.lines + 1] = q:GetText() or ""
		end
	end)
	-- Catch Stage 3+ negative curse augments whose rarity label didn't carry the Eldritch word
	if (aug.rarity or 1) > 0 and #aug.lines > 0 then
		local neg_lines, pos_lines = 0, 0
		for _, ln in ipairs(aug.lines) do
			local ul = upper(ln)
			local is_cd = ul:find("COOLDOWN", 1, true) or ul:find("ПЕРЕЗАР", 1, true)
				or ul:find("MANA COST", 1, true) or ul:find("РАСХОД МАН", 1, true)
				or ul:find("INTERVAL", 1, true) or ul:find("ИНТЕРВАЛ", 1, true)
				or ul:find("DELAY", 1, true) or ul:find("ЗАДЕРЖ", 1, true)
			local is_dmg_taken = ul:find("DAMAGE TAKEN", 1, true) or ul:find("INCOMING DAMAGE", 1, true)
				or ul:find("ПОЛУЧАЕМ", 1, true) or ul:find("SHOP COST", 1, true) or ul:find("GOLD COST", 1, true)
				or ul:find("СТОИМОСТ", 1, true)
			if ln:find("^%s*%-") or ln:find("%s%-%d") then
				if is_cd or is_dmg_taken then pos_lines = pos_lines + 1 else neg_lines = neg_lines + 1 end
			elseif ln:find("^%s*%+") or ln:find("%s%+%d") then
				if is_dmg_taken or ul:find("COOLDOWN", 1, true) or ul:find("ПЕРЕЗАР", 1, true) then
					neg_lines = neg_lines + 1
				else
					pos_lines = pos_lines + 1
				end
			end
		end
		if neg_lines > 0 and pos_lines == 0 then
			aug.rarity = -3
		end
	end
	if not aug.ability and aug.icon then
		local stem = aug.icon:match("([^/\\]+)_png")
		if stem and stem ~= "" then aug.ability = stem end
	end
	if not aug.ability and aug.title and aug.title ~= "" then
		local up_t = upper(aug.title)
		if up_t:find("BASE STATS", 1, true) or up_t:find("БАЗОВЫЕ ХАРАКТЕР", 1, true) or up_t:find("ХАРАКТЕРИСТИКИ ПРЕДМЕТА", 1, true) then
			aug.ability = "item_stat_bonus"
		elseif up_t:find("EXTRA CHARGE", 1, true) or up_t:find("ДОП. ЗАРЯД", 1, true) or up_t:find("ЗАРЯД", 1, true) then
			aug.ability = "item_extra_charge"
		elseif up_t:find("ACTIVE", 1, true) or up_t:find("АКТИВН", 1, true) then
			aug.ability = "item_active_bonus"
		else
			-- Match title words against current hero's ability stems (handles localized & iconless item augments)
			local key = hero_key()
			local norm = up_t:gsub("[^%w%s]", " "):gsub("%s+", "_")
			for _, ab in ipairs(plan().abilities or {}) do
				if norm:find(ab:upper(), 1, true) then
					aug.ability = key .. "_" .. ab
					break
				end
			end
			if not aug.ability then
				local hero = Heroes.GetLocal()
				if hero then
					for i = 0, 15 do
						local a = NPC.GetAbilityByIndex(hero, i)
						if a then
							local an = strip_dc(Ability.GetName(a) or "")
							if an:sub(1, #key + 1) == key .. "_" then
								local suffix = an:sub(#key + 2):upper()
								if #suffix >= 4 and norm:find(suffix, 1, true) then
									aug.ability = an
									break
								end
							end
						end
					end
				end
			end
		end
	end
	if aug.ability or (aug.rarity or 1) < 0 or (aug.title and aug.title ~= "") or #aug.lines > 0 then
		return aug
	end
end

-- Hidden copies of "OWNED", rarity and old prices sit in every card, so only visible panels count.
---@return table offer {item, price, discount, augments, parts = {{item, price, old, owned, recipe}}, rect}
local function read_offer(card)
	local offer = {augments = {}, parts = {}, discount = 0, pinned = false, rect = bounds(card)}
	local after_total = false
	local rows
	local card_ok, card_pin = pcall(function()
		return card:HasClass("Pinned") or card:HasClass("IsPinned") or card:HasClass("Locked") or card:HasClass("IsLocked")
			or card:HasClass("is_locked") or card:HasClass("ItemLocked") or card:HasClass("CardLocked") or card:HasClass("ShopItemLocked")
			or card:HasClass("ShopItemPinned") or card:HasClass("PinActive") or card:HasClass("Frozen")
	end)
	if card_ok and card_pin then offer.pinned = true end

	-- header: item name, TOTAL: price, and round Pin/Lock toggle button above ItemComponentContainer
	local fallback_hdr_btn
	local card_r = offer.rect
	local function check_pin_active(p)
		if p:HasClass("Pinned") or p:HasClass("IsPinned") or p:HasClass("Locked") or p:HasClass("IsLocked")
			or p:HasClass("is_locked") or p:HasClass("ItemLocked") or p:HasClass("CardLocked") or p:HasClass("ShopItemLocked")
			or p:HasClass("Selected") or p:HasClass("Active") or p:HasClass("Checked") or p:HasClass("Toggled")
			or p:HasClass("ShopItemPinned") or p:HasClass("PinActive") or p:HasClass("Frozen") then
			return true
		end
		if p.IsSelected then
			local ok_sel, sel = pcall(p.IsSelected, p)
			if ok_sel and sel == true then return true end
		end
		if (p:GetPanelType() or "") == "Image" then
			local isrc = image_src(p)
			if isrc then
				local lsrc = isrc:lower()
				if (lsrc:find("locked", 1, true) and not lsrc:find("unlocked", 1, true))
					or (lsrc:find("pinned", 1, true) and not lsrc:find("unpinned", 1, true)) then
					return true
				end
			end
		end
		return false
	end
	each_child(card, function(p)
		if not p:IsVisible() then return false end
		local pid = p:GetID() or ""
		if pid == "ItemComponentContainer" then rows = p return false end
		local lpid = pid:lower()
		local pt = p:GetPanelType() or ""
		local is_pin_img = false
		if pt == "Image" then
			local src_i = image_src(p)
			if src_i and (src_i:lower():find("pin", 1, true) or src_i:lower():find("lock", 1, true)) then
				is_pin_img = true
			end
		end
		if lpid:find("pin", 1, true) or lpid:find("lock", 1, true)
			or lpid:find("freeze", 1, true) or lpid:find("keep", 1, true)
			or p:HasClass("PinButton") or p:HasClass("LockButton") or p:HasClass("PinIcon")
			or p:HasClass("PinToggle") or p:HasClass("FreezeButton") or is_pin_img then
			local tgt = p
			if is_pin_img or pt == "Image" then
				local par = p:GetParent()
				if par and par ~= card then
					local ppt = par:GetPanelType() or ""
					local plid = (par:GetID() or ""):lower()
					if ppt == "Button" or ppt == "ToggleButton" or plid:find("pin", 1, true) or plid:find("lock", 1, true) then
						tgt = par
					end
				end
			end
			offer.pin_panel = tgt
			if check_pin_active(tgt) or check_pin_active(p) then
				offer.pinned = true
			end
		elseif not offer.pin_panel and pt ~= "DOTAItemImage" and pt ~= "Label" then
			local pr = bounds(p)
			local near_top = (not card_r) or (pr and pr.y <= card_r.y + 165)
			local is_btn = (pt == "Button" or pt == "ToggleButton" or pt == "TextButton")
			local is_centered_round = card_r and pr and pr.w >= 18 and pr.w <= 48 and pr.h >= 18 and pr.h <= 48
				and math.abs(pr.w - pr.h) <= 10
				and math.abs((pr.x + pr.w * 0.5) - (card_r.x + card_r.w * 0.5)) <= card_r.w * 0.25
				and pr.y >= card_r.y + 18 and pr.y <= card_r.y + 115
			if pr and near_top and ((is_btn and pr.w >= 14 and pr.w <= 68 and pr.h >= 14 and pr.h <= 68) or is_centered_round) then
				local lbl = text_of(p)
				if not lbl or lbl == "" then
					if is_btn or not fallback_hdr_btn then
						fallback_hdr_btn = p
					end
					if check_pin_active(p) then offer.pinned = true end
				end
			end
		end
		if not offer.item and (p:GetPanelType() or "") == "Image" then
			local itn = item_from_src(image_src(p))
			if itn and not itn:find("pin", 1, true) and not itn:find("lock", 1, true) then
				offer.item = itn
			end
		end
		local t = text_of(p)
		if t and t ~= "" then
			if not offer.item and item_by_title(t) then
				offer.item = item_by_title(t)
			elseif t:find(":") then
				local tail = t:match(":%s*(.+)$")
				if tail and not offer.price and is_number(tail) then
					offer.price = number_of(tail)
				elseif not t:find("%d") then
					after_total = true
				end
			elseif after_total and not offer.price and is_number(t) then
				offer.price = number_of(t)
			end
		end
	end)
	if not offer.pin_panel and fallback_hdr_btn then
		offer.pin_panel = fallback_hdr_btn
	end

	-- one row per part; the row's classes say whether we own it and whether it is the recipe
	local vis_i = 0
	for i = 0, rows and rows:GetChildCount() - 1 or -1 do
		local row = rows:GetChild(i)
		if row and row:IsVisible() then
			-- recipe rows carry OwnedItem as styling even when not owned
			local recipe = row:HasClass("IsRecipe")
			local disabled = row:HasClass("Disabled") or row:HasClass("RecipeLocked") or row:HasClass("Locked")
			local part = {owned = row:HasClass("OwnedItem") and not recipe, recipe = recipe, disabled = disabled, augments = {}, index = i, vis_index = vis_i, panel = row, rect = bounds(row)}
			vis_i = vis_i + 1
			local numbers, saw_recipe_lbl = {}, false
			each_child(row, function(p)
				if not p:IsVisible() then return false end
				local pt = p:GetPanelType()
				if pt == "DOTADarkCarnivalAugmentDetails" then
					local aug = read_augment(p)
					if aug then part.augments[#part.augments + 1] = aug end
					return false
				end
				if not part.item and pt == "Image" then
					local itn = item_from_src(image_src(p))
					if itn then part.item = itn end
				end
				local t = pt == "Label" and p:GetText() or nil
				if not t or t == "" then return end
				if t:find("%%") and t:find("-") then
					offer.discount = math.max(offer.discount, number_of(t) or 0)
				elseif is_number(t) then
					numbers[#numbers + 1] = number_of(t)
				else
					local up_t = upper(t)
					if up_t:find("RECIPE", 1, true) or up_t:find("РЕЦЕПТ", 1, true) then
						saw_recipe_lbl = true
					elseif not part.recipe and (up_t == "OWNED" or up_t == "ЕСТЬ"
						or up_t:find("ЕСТЬ У ВАС", 1, true) or up_t:find("ИМЕЕТСЯ", 1, true)
						or up_t:find("В НАЛИЧИИ", 1, true) or up_t:find("КУПЛЕНО", 1, true)
						or up_t:find("ПРИОБРЕТЕНО", 1, true)) then
						part.owned = true
					end
					if not part.item then
						part.item = item_by_title(t)
					end
				end
			end)
			-- a changed price prints the old one first
			part.price = numbers[#numbers]
			part.old = numbers[1]
			if not part.recipe and not part.item and part.price and rows and i == rows:GetChildCount() - 1 then
				local od = offer.item and ITEM_DATA[offer.item]
				local expects_recipe = not (od and od.parts)
				if od and od.parts then
					for _, cp in ipairs(od.parts) do
						if cp:find("^item_recipe_") then expects_recipe = true break end
					end
				end
				if expects_recipe then saw_recipe_lbl = true end
			end
			if saw_recipe_lbl and not part.recipe then
				part.recipe = true
				part.owned = false
			end
			if part.recipe and not part.item and offer.item then
				local base = offer.item:gsub("^item_", "")
				local rname = "item_recipe_" .. base
				if not ITEM_IDS[rname] then
					local dcr = "item_recipe_dc_" .. base:gsub("^dc_", "")
					if ITEM_IDS[dcr] then rname = dcr end
				end
				part.item = rname
			end
			if not part.owned then
				local row_disc = (part.price and part.old and part.price < part.old) or (offer.discount or 0) > 0
				for _, aug in ipairs(part.augments) do
					-- what the augment added to this part's price (if any surcharge over base price)
					if #part.augments == 1 and part.price and part.old and part.price > part.old then
						aug.premium = part.price - part.old
					end
					if row_disc then aug.discounted = true end
					offer.augments[#offer.augments + 1] = aug
				end
			end
			offer.parts[#offer.parts + 1] = part
		end
	end

	-- Fallback component resolver: if a row's title wasn't in ITEM_BY_TITLE (e.g. new patch/RU string),
	-- match it against remaining non-recipe entries of ITEM_DATA[offer.item].parts by base price or position.
	local odata = offer.item and ITEM_DATA[offer.item]
	if odata and odata.parts then
		local unresolved = {}
		for _, p in ipairs(offer.parts) do
			if not p.item and not p.recipe then unresolved[#unresolved + 1] = p end
		end
		if #unresolved > 0 then
			local rem = {}
			for _, cname in ipairs(odata.parts) do
				if not cname:find("^item_recipe_") then rem[#rem + 1] = cname end
			end
			for _, p in ipairs(offer.parts) do
				if p.item and not p.recipe then
					local pbase = p.item:gsub("^item_dc_", "item_")
					for ri, cname in ipairs(rem) do
						if cname == p.item or cname:gsub("^item_dc_", "item_") == pbase then
							table.remove(rem, ri)
							break
						end
					end
				end
			end
			-- Pass 1: exact base-cost match
			local left = {}
			for _, p in ipairs(unresolved) do
				local ref = p.old or p.price
				local hit_i
				if ref and ref > 0 then
					for ri, cname in ipairs(rem) do
						local cd = ITEM_DATA[cname]
						if cd and cd.c == ref then
							if hit_i then hit_i = nil break end
							hit_i = ri
						end
					end
				end
				if hit_i then
					p.item = table.remove(rem, hit_i)
				else
					left[#left + 1] = p
				end
			end
			-- Pass 2: 1-to-1 remaining parts
			if #left > 0 and #left == #rem then
				for i, p in ipairs(left) do p.item = rem[i] end
			end
		end
	end

	offer.rect = bounds(card)
	offer.panel = card
	return offer
end

local function visible_labels(panel)
	local out = {}
	each_child(panel, function(p)
		if not p:IsVisible() then return false end
		local t = text_of(p)
		if t and t ~= "" then out[#out + 1] = t end
	end)
	return out
end

-- B is forward-declared above build.OnPostReceivedNetMessage so helpers can access it at runtime

-- Match a "CRAFTABLE FROM INVENTORY" recipe button (price only, DOTAItemImage can't expose GetImageSrc in Lua)
-- against ITEM_DATA recipes whose non-recipe components are ALL currently owned in slots 0..8.
local function match_craftable_from_inv(price, counts, used_names)
	if not (counts and price and price >= 0) then return nil, {} end
	local best_name, best_parts, best_err = nil, nil, math.huge
	for cname, d in pairs(ITEM_DATA) do
		if d and d.parts and #d.parts >= 1 and not (used_names and used_names[cname])
			and B.same_count(counts, cname) == 0 then
			local need = {}
			local non_rec = 0
			local parts_cost = 0
			local has_recipe = false
			for _, p in ipairs(d.parts) do
				if p:find("^item_recipe_") then
					has_recipe = true
				else
					non_rec = non_rec + 1
					need[p] = (need[p] or 0) + 1
					parts_cost = parts_cost + B.item_cost(p, 0)
				end
			end
			if non_rec >= 1 and (has_recipe or non_rec >= 2) then
				local ok_all = true
				local consumed = {}
				for pn, q in pairs(need) do
					if B.same_count(counts, pn) < q then ok_all = false break end
					for _ = 1, q do consumed[#consumed + 1] = pn end
				end
				if ok_all then
					local full_c = B.item_cost(cname, 0)
					local rec_c = math.max(0, full_c - parts_cost)
					if price == 0 then
						-- Free 0g recipe-less combines (e.g. Bloodstone = Veil + Soul Booster, Kaya & Sange, S&Y, Y&K, Octarine)
						if not has_recipe and non_rec >= 2 then
							local score_err = rec_c - non_rec * 100 - full_c * 0.001
							if score_err < best_err then
								best_name, best_parts, best_err = cname, consumed, score_err
							end
						end
					else
						-- Check both full recipe cost and -20% discounted / scaled DC recipe cost
						local err = math.min(
							math.abs(rec_c - price),
							math.abs(rec_c * 0.80 - price),
							math.abs(rec_c * 1.15 - price)
						)
						local tol = math.max(450, price * 0.45)
						if rec_c > 0 and err <= tol then
							-- Prefer exact cost match, breaking ties toward multi-slot combines
							local score_err = err - (non_rec >= 2 and 60 or 0)
							if score_err < best_err then
								best_name, best_parts, best_err = cname, consumed, score_err
							end
						elseif rec_c == 0 and non_rec >= 2 and price <= 2500 and best_err > 1200 then
							-- Custom Dark Carnival recipe cost (not listed in vanilla full_c - parts_cost)
							best_name, best_parts, best_err = cname, consumed, 1200 - non_rec * 80
						end
					end
				end
			end
		end
	end
	return best_name, best_parts or {}
end

-- Read "CRAFTABLE FROM INVENTORY:" recipe upgrade buttons beneath BasicItemsContainer (e.g. Wind Waker 1400g, Greaves 1075g)
local function read_craftable_specials(specials, counts)
	specials.crafts = {}
	local basic = find("BasicItemsContainer")
	if not basic then return end
	local shop_root = basic
	for _ = 1, 5 do
		local par = shop_root:GetParent()
		if not par then break end
		local pid = (par:GetID() or ""):lower()
		shop_root = par
		if pid:find("shop", 1, true) and not pid:find("container", 1, true) then break end
	end

	local skip_ids = {
		BasicItemsContainer = true,
		EnchantmentScrollsContainer = true,
		LimitedTimeOffersContainer = true,
		LifeItem = true,
		RerollItem = true,
	}
	local function is_non_craft_str(s)
		if not s or s == "" then return false end
		local us = upper(s)
		return us:find("LIFE", 1, true) ~= nil or us:find("REROLL", 1, true) ~= nil
			or us:find("REFRESH", 1, true) ~= nil or us:find("TOME", 1, true) ~= nil
			or us:find("SOCKET", 1, true) ~= nil or us:find("SCROLL", 1, true) ~= nil
			or us:find("ENCHANT", 1, true) ~= nil or us:find("LOCK", 1, true) ~= nil
			or us:find("PIN", 1, true) ~= nil or us:find("TOOL", 1, true) ~= nil
			or us:find("ЖИЗН", 1, true) ~= nil or us:find("ОБНОВ", 1, true) ~= nil
			or us:find("СВИТОК", 1, true) ~= nil or us:find("СВИТК", 1, true) ~= nil
			or us:find("СОКЕТ", 1, true) ~= nil or us:find("ЯЧЕЙК", 1, true) ~= nil
			or us:find("РЕРОЛЛ", 1, true) ~= nil or us:find("КНИГ", 1, true) ~= nil
			or us:find("ФОЛИАНТ", 1, true) ~= nil or us:find("ПРИМОЧК", 1, true) ~= nil
			or us:find("ЗАКРЕП", 1, true) ~= nil or us:find("ЗАМЕНИТ", 1, true) ~= nil
			or us:find("ПЕРЕБРОС", 1, true) ~= nil or us:find("СМЕНИТ", 1, true) ~= nil
			or us:find("REPLACE", 1, true) ~= nil
	end
	local cand_btns, seen_p = {}, {}
	local function extract_craft_btn(btn)
		if not btn or seen_p[btn] or not btn:IsVisible() then return end
		if btn == specials.reroll_panel or (specials.life and btn == specials.life.panel) then return end
		local bid = btn:GetID() or ""
		if skip_ids[bid] or is_non_craft_str(bid) then return end
		if btn:HasClass("Purchased") or btn:HasClass("Hidden") or btn:HasClass("Empty") then return end
		local has_icon, price, title_item, rejected = false, nil, nil, false
		local icon_item = nil
		each_child(btn, function(p)
			if rejected or not p:IsVisible() then return false end
			if p == specials.reroll_panel or (specials.life and p == specials.life.panel) then rejected = true return false end
			local pid = p:GetID() or ""
			if skip_ids[pid] or is_non_craft_str(pid) then rejected = true return false end
			local pt = p:GetPanelType() or ""
			if pt == "DOTAItemImage" then
				has_icon = true
			elseif pt == "Image" then
				local src = image_src(p)
				local itn = item_from_src(src)
				if itn then has_icon = true; icon_item = icon_item or itn end
			elseif pt == "Label" then
				local txt = p:GetText()
				if txt and txt ~= "" then
					if is_non_craft_str(txt) then rejected = true return false end
					if is_number(txt) then
						local n = number_of(txt)
						if n and ((n == 0 and txt:match("^%s*0%s*$")) or (n >= 50 and n <= 15000)) then price = n end
					elseif not title_item then
						title_item = item_by_title(txt)
					end
				end
			end
		end)
		if not rejected and has_icon and price then
			seen_p[btn] = true
			cand_btns[#cand_btns + 1] = {
				panel = btn,
				rect = bounds(btn),
				price = price,
				hint_item = title_item or icon_item,
			}
		end
	end

	-- Single-pass Craftable container lookup (replaces 42x FindChildTraverse DOM walks that caused severe shop FPS drops!)
	local CRAFT_BOX_IDS = {
		CraftableItemsContainer = true, CraftableFromInventory = true, CraftableContainer = true,
		InventoryCraftContainer = true, CraftableRecipesContainer = true, CraftableItems = true,
		RecipeUpgradesContainer = true, UpgradeItemsContainer = true, InventoryUpgradesContainer = true,
		AvailableUpgradesContainer = true, AvailableRecipesContainer = true, CombineItemsContainer = true,
		QuickCraftContainer = true, QuickUpgradeContainer = true, OwnedRecipesContainer = true,
		ShopCraftableContainer = true, BottomCraftContainer = true, CraftableRow = true, CraftableRecipes = true,
		RecipeBar = true, CraftableBar = true,
	}
	local craft_box, craft_lbl = nil, nil
	local cb_c = B._craft_box_c
	if cb_c then
		local ok_cv, cval = pcall(B._pvalid, cb_c)
		local ok_cs, cvis = false, false
		if ok_cv and cval then ok_cs, cvis = pcall(B._pvis, cb_c) end
		if ok_cv and cval and ok_cs and cvis then
			craft_box = cb_c
		else
			B._craft_box_c = nil
		end
	end
	local t_cb = os.clock()
	if not craft_box and t_cb >= (B._craft_scan_next or 0) then
		B._craft_scan_next = t_cb + 0.85
		each_child(shop_root, function(p)
			if craft_box or not p:IsVisible() then return false end
			local pid = p:GetID() or ""
			if skip_ids[pid] then return false end
			if CRAFT_BOX_IDS[pid] then
				craft_box = p
				return false
			end
			if not craft_lbl and (p:GetPanelType() or "") == "Label" then
				local u = upper(p:GetText() or "")
				if u:find("CRAFTABLE", 1, true) or u:find("FROM INVENTORY", 1, true)
					or u:find("READY TO CRAFT", 1, true) or u:find("CAN BE CRAFTED", 1, true)
					or u:find("AVAILABLE RECIPE", 1, true) or u:find("AVAILABLE UPGRADE", 1, true)
					or u:find("МОЖНО СОБРАТ", 1, true) or u:find("МОЖНО СКРАФТ", 1, true)
					or u:find("МОЖНО СОЗДАТ", 1, true) or u:find("МОЖНО УЛУЧШ", 1, true)
					or u:find("ИЗ ИНВЕНТАР", 1, true) or u:find("ИЗ ПРЕДМЕТОВ", 1, true)
					or u:find("ДОСТУПНЫЕ РЕЦЕПТ", 1, true) or u:find("ДОСТУПНЫЕ УЛУЧШ", 1, true)
					or u:find("ДОСТУПНО ДЛЯ СБОРК", 1, true) or u:find("ГОТОВО К СБОРК", 1, true)
					or u:find("СОБРАТЬ ИЗ", 1, true) or u:find("СБОРКА ИЗ", 1, true)
					or u:find("КРАФТ ИЗ", 1, true) or u:find("РЕЦЕПТЫ ИЗ", 1, true) then
					craft_lbl = p
					return false
				end
			end
		end, 0)
		if not craft_box and craft_lbl then
			craft_box = craft_lbl:GetParent()
		end
		if craft_box then B._craft_box_c = craft_box end
	end
	craft_cache.box = craft_box

	if craft_box then
		-- Scale max button dimensions with shop_root width so 1440p and 4K displays are never clipped!
		local sr = bounds(shop_root)
		local max_w = (sr and sr.w and sr.w > 400) and math.max(460, sr.w * 0.44) or 760
		local max_h = (sr and sr.h and sr.h > 300) and math.max(150, sr.h * 0.24) or 260
		local function scan_box(box, depth)
			if not box or depth > 4 or not box:IsVisible() then return end
			local bxid = box:GetID() or ""
			if skip_ids[bxid] then return end
			for i = 0, box:GetChildCount() - 1 do
				local ch = box:GetChild(i)
				if ch and ch:IsVisible() then
					local cid = ch:GetID() or ""
					if not skip_ids[cid] then
						local before = #cand_btns
						local pt = ch:GetPanelType() or ""
						local cr = bounds(ch)
						if cr and cr.w >= 55 and cr.w <= max_w and cr.h >= 22 and cr.h <= max_h then
							if pt == "Button" or pt == "TextButton" or pt == "ToggleButton" or ch:GetChildCount() >= 2 then
								extract_craft_btn(ch)
							end
						end
						if #cand_btns == before then
							scan_box(ch, depth + 1)
						end
					end
				end
			end
		end
		scan_box(craft_box, 0)
		-- If header label lives inside its own small wrapper panel, also check sibling row inside grandparent (still skipping main shop containers!)
		if #cand_btns == 0 and craft_lbl and craft_box ~= shop_root then
			local gp = craft_box:GetParent()
			if gp and gp ~= shop_root and not skip_ids[gp:GetID() or ""] then
				local gpr = bounds(gp)
				local ok_gp = not (sr and gpr and sr.h > 300 and gpr.h > sr.h * 0.55)
				if ok_gp then scan_box(gp, 0) end
			end
		end
	end

	-- Note: intentionally NO blind geometric fallback band (Method 3 removed in v24):
	-- without an explicit Craftable container or "CRAFTABLE FROM INVENTORY" header,
	-- a geometric band could match escalating buttons (Life/Tome/Socket/Reroll) and drain gold.

	-- Sort left-to-right for stable indexing and match item names against owned inventory components
	table.sort(cand_btns, function(a, b)
		local ax = a.rect and a.rect.x or 0
		local bx = b.rect and b.rect.x or 0
		return ax < bx
	end)
	local used_names = {}
	for idx, cb in ipairs(cand_btns) do
		local item_name, consumed = cb.hint_item, {}
		if item_name and ITEM_DATA[item_name] and ITEM_DATA[item_name].parts then
			for _, pp in ipairs(ITEM_DATA[item_name].parts) do
				if not pp:find("^item_recipe_") and B.same_count(counts or {}, pp) > 0 then
					consumed[#consumed + 1] = pp
				end
			end
		elseif not item_name then
			item_name, consumed = match_craftable_from_inv(cb.price, counts, used_names)
		end
		local unknown_craft = false
		if item_name then
			used_names[item_name] = true
		else
			item_name = "item_dc_craft_" .. tostring(idx - 1)
			unknown_craft = true
		end
		specials.crafts[#specials.crafts + 1] = {
			kind = "craft",
			index = idx - 1,
			item = item_name,
			consumed = consumed,
			unknown_craft = unknown_craft,
			price = cb.price,
			cost = cb.price,
			panel = cb.panel,
			rect = cb.rect,
		}
	end
	-- Synthesize net-only recipe crafts when hero ALREADY owns EVERY non-recipe component
	-- (e.g. Dragon Lance + Force Staff -> Hurricane Pike 350g, Arcane + Mekansm -> Greaves, etc.)
	-- so we never get stuck at 6/6 even if the bottom Panorama row didn't list or match the craft!
	if counts and next(counts) and type(ITEM_DATA) == "table" and type(ITEM_IDS) == "table" then
		local have_craft = {}
		for _, cr in ipairs(specials.crafts) do
			if cr.item then have_craft[cr.item] = true end
		end
		local boot_br = B.owned_boot_branch and B.owned_boot_branch(counts) or nil
		for cname, d in pairs(ITEM_DATA) do
			if d and d.parts and #d.parts >= 2 and not have_craft[cname]
				and not (B.NEVER_BUY and B.NEVER_BUY[cname])
				and not (B.EARLY_JUNK and B.EARLY_JUNK[cname])
				and not (B.same_count and B.same_count(counts, cname) > 0)
				and not (boot_br and B.is_wrong_boot_sibling and B.is_wrong_boot_sibling(cname, boot_br, counts)) then
				local rec_p, need_ok, non_rec_n, parts_sum = nil, true, 0, 0
				local rem = {}
				for ok, oc in pairs(counts) do rem[ok] = oc end
				for _, p in ipairs(d.parts) do
					if p:find("^item_recipe_") then
						if rec_p then need_ok = false; break end
						rec_p = p
					else
						non_rec_n = non_rec_n + 1
						local fk = nil
						for ok, oc in pairs(rem) do
							if oc > 0 and (ok == p or (B.same_item and B.same_item(ok, p))) then
								fk = ok; break
							end
						end
						if fk then
							rem[fk] = rem[fk] - 1
							parts_sum = parts_sum + ((ITEM_DATA[p] and ITEM_DATA[p].c) or 0)
						else
							need_ok = false; break
						end
					end
				end
				if need_ok and non_rec_n >= 2 then
					local rid, rprice, no_rec = nil, nil, false
					if rec_p then
						rid = ITEM_IDS[rec_p]
						if not rid then
							local sh = cname:gsub("^item_", "")
							rid = ITEM_IDS["item_recipe_" .. sh]
								or (sh:find("^dc_") and ITEM_IDS["item_recipe_" .. sh:gsub("^dc_", "")])
								or ITEM_IDS["item_recipe_dc_" .. sh]
						end
						rprice = math.max(50, (d.c or 0) - parts_sum)
					else
						-- Free 0g recipe-less combines (e.g. Bloodstone = Veil + Soul Booster, Kaya & Sange, S&Y, Y&K, Octarine Core!)
						rid = ITEM_IDS[cname]
						rprice = 0
						no_rec = true
					end
					if rid then
						local cons = {}
						for _, p in ipairs(d.parts) do
							if not p:find("^item_recipe_") then cons[#cons + 1] = p end
						end
						have_craft[cname] = true
						specials.crafts[#specials.crafts + 1] = {
							kind = "craft",
							index = #specials.crafts,
							item = cname,
							consumed = cons,
							unknown_craft = false,
							synthetic = true,
							no_recipe = no_rec,
							price = rprice,
							cost = rprice,
						}
					end
				end
			end
		end
	end
end

-- The right column: augment scrolls, the limited-time offer, lives; the re-roll price; and craftable inventory recipes.
local function read_specials(counts)
	local specials = {scrolls = {}, offers = {}, crafts = {}}
	local scrolls = find("EnchantmentScrollsContainer")
	-- Detect the Pin button beside the AUGMENTS header (sibling/parent of EnchantmentScrollsContainer)
	if scrolls then
		local sp_parent = scrolls:GetParent()
		if sp_parent then
			each_child(sp_parent, function(p)
				if p == scrolls or not p:IsVisible() then return false end
				local lpid = (p:GetID() or ""):lower()
				local pt = p:GetPanelType() or ""
				if lpid:find("pin", 1, true) or lpid:find("lock", 1, true) or p:HasClass("PinButton") or p:HasClass("LockButton")
					or ((pt == "Button" or pt == "ToggleButton") and not specials.aug_pin_panel and (function()
						local pr = bounds(p)
						local lt = text_of(p)
						return pr and pr.w >= 14 and pr.w <= 60 and pr.h >= 14 and pr.h <= 60 and (not lt or lt == "")
					end)()) then
					specials.aug_pin_panel = p
					specials.aug_pinned = p:HasClass("Pinned") or p:HasClass("IsPinned") or p:HasClass("Locked")
						or p:HasClass("Selected") or p:HasClass("Active") or p:HasClass("Checked")
						or sp_parent:HasClass("Pinned") or sp_parent:HasClass("IsPinned") or sp_parent:HasClass("Locked")
				end
			end)
		end
	end
	for i = 0, scrolls and scrolls:GetChildCount() - 1 or -1 do
		local card = scrolls:GetChild(i)
		if card and card:IsVisible()
			and not card:HasClass("Purchased") and not card:HasClass("SoldOut") and not card:HasClass("Disabled") then
			local entry = {rect = bounds(card), panel = card, kind = "scroll", index = i}
			each_child(card, function(p)
				if not p:IsVisible() then return false end
				local kind = p:GetPanelType()
				if kind == "DOTADarkCarnivalAugmentDetails" then entry.aug = read_augment(p) return false end
				local t = kind == "Label" and p:GetText()
				if t and is_number(t) then entry.price = number_of(t) end
			end)
			if entry.aug and entry.price then
				entry.aug.scroll_price = entry.price
				specials.scrolls[#specials.scrolls + 1] = entry
			end
		end
	end

	local offers = find("LimitedTimeOffersContainer")
	for i = 0, offers and offers:GetChildCount() - 1 or -1 do
		local card = offers:GetChild(i)
		if card and card:IsVisible()
			and not card:HasClass("Purchased") and not card:HasClass("SoldOut")
			and not card:HasClass("Disabled") and not card:HasClass("Owned") then
			local entry = {rect = bounds(card), panel = card, kind = "offer", index = i, augments = {}, discount = 0}
			local numbers = {}
			each_child(card, function(p)
				if not p:IsVisible() then return false end
				local kind = p:GetPanelType()
				if kind == "DOTADarkCarnivalAugmentDetails" then
					local aug = read_augment(p)
					if aug then
						aug.discounted = true
						entry.augments[#entry.augments + 1] = aug
					end
					return false
				end
				if kind == "Label" then
					local t = p:GetText()
					if t and t ~= "" then
						if t:find("%%") and t:find("-") then
							entry.discount = math.max(entry.discount, number_of(t) or 0)
						elseif is_number(t) then
							numbers[#numbers + 1] = number_of(t)
						elseif not entry.item then
							entry.item = item_by_title(t)
						end
					end
				end
			end)
			entry.price, entry.old = numbers[#numbers], numbers[1]
			if entry.item and entry.price then specials.offers[#specials.offers + 1] = entry end
		end
	end

	local life = find("LifeItem")
	if life and life:IsVisible() and not life:HasClass("AtMaxLives") and not life:HasClass("MaxLives") and not life:HasClass("Purchased") then
		-- Empty hearts often stay visible=true and are hidden with opacity:0, so IsVisible alone
		-- overcounts. Probe actualopacity in Panorama and cross-check the entity field.
		local filled, total = 0, 0
		local js_filled, js_total = nil, nil
		if Engine and Engine.RunScript and Panorama and Panorama.CreatePanel then
			local lbr = life:FindChildTraverse("__dc_life_probe")
			if not lbr then
				local ok_c, created = pcall(Panorama.CreatePanel, "Label", "__dc_life_probe", life, "", "visibility: collapse;")
				if ok_c and created then lbr = created end
			end
			if lbr and lbr:IsValid() then
				pcall(Engine.RunScript, [[
try {
  var root = $.GetContextPanel();
  var out = root && root.FindChildTraverse ? root.FindChildTraverse('__dc_life_probe') : null;
  if (root && out) {
    var tot = 0, fil = 0;
    var walk = function(p, d) {
      if (!p || d > 5) return;
      if (p.BHasClass && p.BHasClass('ShopLifeHeart')) {
        tot++;
        var isFull = false;
        var emptyCls = p.BHasClass('Empty') || p.BHasClass('Lost') || p.BHasClass('Unfilled') || p.BHasClass('Missing') || p.BHasClass('Broken') || p.BHasClass('NextLife');
        var fullCls = p.BHasClass('Filled') || p.BHasClass('Full') || p.BHasClass('HasLife') || p.BHasClass('Active');
        var n = p.GetChildCount ? p.GetChildCount() : 0;
        var foundInner = false;
        for (var i = 0; i < n; i++) {
          var ch = p.GetChild(i);
          if (ch && ch.BHasClass && ch.BHasClass('ShopLifeHeartFilled')) {
            foundInner = true;
            var op = (ch.actualopacity !== undefined) ? ch.actualopacity : 1;
            var chEmpty = ch.BHasClass('Empty') || ch.BHasClass('Hidden') || ch.BHasClass('Lost');
            if (ch.visible !== false && !chEmpty && op > 0.25) isFull = true;
          }
        }
        if (!foundInner) isFull = fullCls && !emptyCls;
        else if (emptyCls) isFull = false;
        if (isFull) fil++;
        return;
      }
      var cn = p.GetChildCount ? p.GetChildCount() : 0;
      for (var k = 0; k < cn; k++) walk(p.GetChild(k), d + 1);
    };
    walk(root, 0);
    out.text = fil + '/' + tot;
  }
} catch (e) {}
]], life)
				local ok_t, ptxt = pcall(B._ptext, lbr)
				if ok_t and type(ptxt) == "string" then
					local jf, jt = ptxt:match("^(%d+)/(%d+)$")
					if jf and jt then js_filled, js_total = tonumber(jf), tonumber(jt) end
				end
			end
		end
		if js_filled ~= nil and js_total ~= nil and js_total > 0 then
			filled, total = js_filled, js_total
		else
			each_child(life, function(p)
				if p:HasClass("ShopLifeHeart") then
					total = total + 1
					local empty_p = p:HasClass("Empty") or p:HasClass("Lost") or p:HasClass("Unfilled") or p:HasClass("NextLife")
					local full
					for j = 0, p:GetChildCount() - 1 do
						local c = p:GetChild(j)
						if c and c:HasClass("ShopLifeHeartFilled") then full = c end
					end
					if not empty_p and full and full:IsVisible() and not full:HasClass("Empty") and not full:HasClass("Hidden") then
						filled = filled + 1
					end
					return false
				end
			end)
		end
		-- Cross-check the real entity lives field when exposed.
		local lh = Heroes.GetLocal()
		if lh and Entity.GetField then
			for _, fld in ipairs({"m_nLivesRemaining", "m_nLives", "m_iLives"}) do
				local ok_l, lv = pcall(Entity.GetField, lh, fld, false)
				if ok_l and type(lv) == "number" and lv >= 0 and lv <= 6 then
					filled = math.floor(lv)
					break
				end
			end
		end
		local price, fallback_price, saw_max_lbl = nil, nil, false
		for _, t in ipairs(visible_labels(life)) do
			local up_l = upper(t)
			if up_l == "MAX" or up_l:find("MAX ", 1, true) or up_l:find("FULL", 1, true)
				or up_l:find("МАКС", 1, true) or up_l:find("ПОЛН", 1, true) then
				saw_max_lbl = true
			elseif is_number(t) then
				local n = number_of(t)
				if n and n >= 50 then price = n elseif n and n > 0 then fallback_price = n end
			end
		end
		price = price or fallback_price
		local at_max = saw_max_lbl or life:HasClass("FullLives")
		if total > 0 and filled >= total then
			local dis_only = life:HasClass("Disabled") and not life:HasClass("CannotAfford")
			if at_max or dis_only then
				at_max = true
			elseif total >= 4 then
				-- 4/4 filled but the button is not marked MAX: one heart is still buyable.
				filled = 3
			end
		end
		if price and not at_max then specials.life = {price = price, filled = filled, total = math.max(total, 4), rect = bounds(life), panel = life, kind = "life"} end
	end

	local reroll = find("RerollItem")
	if reroll and reroll:IsVisible() then
		local blocked = reroll:HasClass("Disabled") or reroll:HasClass("OutOfRerolls")
			or reroll:HasClass("NoRerolls") or reroll:HasClass("MaxRerolls")
			or reroll:HasClass("Locked") or reroll:HasClass("CannotAfford")
			or reroll:HasClass("Purchased")
		local ok_en, is_en = pcall(function() return reroll.IsEnabled and reroll:IsEnabled() end)
		if ok_en and is_en == false then blocked = true end
		local is_free, cost_num = false, nil
		for _, t in ipairs(visible_labels(reroll)) do
			local up_t = upper(t)
			if up_t:find("FREE", 1, true) or up_t:find("БЕСПЛАТ", 1, true) then
				is_free = true
			elseif is_number(t) then
				local n = number_of(t)
				if n and n >= 0 then cost_num = n end
			end
		end
		if is_free then
			specials.reroll = 0
		elseif cost_num ~= nil then
			specials.reroll = cost_num
		end
		specials.reroll_panel = reroll
		specials.reroll_ready = (not blocked) and (specials.reroll ~= nil)
	end
	read_craftable_specials(specials, counts)
	return specials
end
--#endregion

--#region Value
-- the shop's default augment price per level, for augments that come without a visible premium
local LEVEL_GOLD = {[1] = 260, [2] = 500, [3] = 820, [4] = 1180, [5] = 1600, [6] = 2100, [7] = 2650, [8] = 3300}
-- Permanent slotless LTO souvenirs scale across the entire run without using an inventory slot!
local TIER_GOLD = {S = 4400, A = 3400, B = 2500, C = 1900, D = 750}
local TOOL_GOLD = {
	item_dark_carnival_socket_tool_upgrade = 700, item_dark_carnival_socket_tool_duplicate = 900,
	item_dark_carnival_socket_tool_extract = 150,
}

-- what an augment line changes, as a multiplier: extra levels, damage and hits beat mana and range
local LINE_KINDS = {
	{0.45, {"PROJECTILE SPEED", "MISSILE SPEED", "СКОРОСТЬ СНАРЯД", "СКОРОСТИ СНАРЯД"}},
	{0.45, {"MOVESPEED", "MOVE SPEED", "MOVEMENT SPEED", "СКОРОСТЬ ПЕРЕДВ", "СКОРОСТИ ПЕРЕДВ"}},
	{1.5, {"LEVEL", "УРОВ"}},
	{1.35, {"WARD DAMAGE", "TOTEM DAMAGE", "УРОН ТОТЕМ", "УРОН ВАРД", "DPS", "DAMAGE PER SECOND", "УРОН В СЕК", "ПЕРИОДИЧЕСК"}},
	{1.3, {"DAMAGE", "УРОН", "CRIT", "КРИТ", "SPELL AMP", "УСИЛЕН"}},
	{1.25, {"COOLDOWN", "ПЕРЕЗАР", "TICK", "ИНТЕРВАЛ"}},
	{1.15, {"LIFESTEAL", "ВАМП", "HEAL", "ЛЕЧЕН", "HEALTH", "ЗДОРОВ", "ARMOR", "БРОН", "SHIELD", "БАРЬЕР", "ЩИТ"}},
	{1.1, {"ATTACK SPEED", "СКОРОСТЬ АТАК"}},
	{0.85, {"SLOW", "STUN", "ROOT", "ЗАМЕДЛ", "ОГЛУШ", "ОЦЕПЕН"}},
	-- more hits: plural words only, so "MISSILE SLOW" doesn't read as extra missiles
	{1.35, {"TARGETS", "STRIKES", "ROCKETS", "MISSILES", "PROJECTILES", "CHARGES", "COUNT", "ADDITIONAL", "EXTRA", "BOUNCES", "SPLITS",
		"ЦЕЛЕЙ", "УДАРОВ", "РАКЕТ", "СНАРЯДОВ", "ЗАРЯДОВ", "ДОПОЛНИТ", "ОТСКОК"}},
	{1.05, {"RADIUS", "AREA", "AOE", "РАДИУС", "ОБЛАСТ"}},
	{0.92, {"DURATION", "ДЛИТ"}},
	{0.65, {"CAST RANGE", "RANGE", "ДАЛЬН"}},
	{0.45, {"MANA", "МАН"}},
}

-- stat lines, for eldritch penalties: priced like the shop prices that stat
local LINE_STATS = {
	{"attack_speed", {"ATTACK SPEED", "СКОРОСТЬ АТАК"}},
	{"damage", {"DAMAGE", "УРОН"}},
	{"ms", {"MOVE", "ПЕРЕДВИЖ"}},
	{"hp", {"HEALTH", "ЗДОРОВ"}},
	{"mana", {"MANA", "МАН"}},
	{"spell_amp", {"SPELL AMP", "УСИЛЕН"}},
	{"str", {"STRENGTH", "СИЛ"}},
	{"agi", {"AGILITY", "ЛОВК"}},
	{"int", {"INTELL", "ИНТЕЛЛ"}},
	{"all", {"ALL", "ВСЕ"}},
	{"gold_cost", {"COST", "СТОИМ", "ЦЕН"}},
}

local function round(x)
	return math.floor(x + 0.5)
end

local function line_factor(line)
	local up = upper(line)
	for _, entry in ipairs(LINE_KINDS) do
		for _, word in ipairs(entry[2]) do
			if up:find(word, 1, true) then return entry[1] end
		end
	end
	return 0.9
end

local function line_gold(line, prof)
	local up = upper(line)
	local n = tonumber(up:match("(%d+%.?%d*)")) or 0
	for _, entry in ipairs(LINE_STATS) do
		for _, word in ipairs(entry[2]) do
			if up:find(word, 1, true) then
				-- a percent on shop prices, roughly what it costs over the rest of a run
				if entry[1] == "gold_cost" then return n * 60 end
				return n * (GOLD_PER[entry[1]] or 50) * (prof.w[entry[1]] or 0.8)
			end
		end
	end
	return n * 20
end

-- Smart build evaluation namespace (single local forward-declared above to stay well under Lua 5.4's 200-local cap)
B = {
	_pvalid = function(p) return p ~= nil and (p:IsValid() and true or false) end,
	_pbounds = function(p)
		if not p or not p:IsValid() then return nil end
		return p:GetBounds()
	end,
	_pfind = function(root, id) return root:FindChildTraverse(id) end,
	_ptext = function(p)
		if p:GetPanelType() == "Label" then return p:GetText() end
		return nil
	end,
	_pchild_cnt = function(p) return p:GetChildCount() end,
	_pchild_at = function(p, i) return p:GetChild(i) end,
	_pvis = function(p) return p:IsVisible() end,
	_pclass = function(p, cls) return p:HasClass(cls) end,
	_pid = function(p) return p:GetID() end,
	_pparent = function(p) return p:GetParent() end,
	NEVER_BUY = {
		item_flask = true, item_clarity = true, item_tango = true, item_tango_single = true,
		item_enchanted_mango = true, item_faerie_fire = true, item_blood_grenade = true,
		item_smoke_of_deceit = true, item_dust = true, item_ward_observer = true,
		item_ward_sentry = true, item_ward_dispenser = true, item_branches = true,
		item_tpscroll = true, item_famango = true, item_great_famango = true,
		item_greater_famango = true, item_bottle = true,
		item_rapier = true, item_caster_rapier = true,
		-- Eul's / Wind Waker are dodge-only items disabled in Self-Play/Combo (never pressed without an external dodger)
		item_cyclone = true, item_wind_waker = true,
		item_recipe_cyclone = true, item_recipe_wind_waker = true,
		-- Blink Dagger + upgrades: face-blinking into crowds killed the hero (user report 2026-12-10);
		-- blinking is ESCAPE-ONLY in combat below, and never bought in the build planner at all.
		item_blink = true, item_arcane_blink = true, item_swift_blink = true, item_overwhelming_blink = true,
		item_recipe_arcane_blink = true, item_recipe_swift_blink = true, item_recipe_overwhelming_blink = true,
	},
	EARLY_JUNK = {
		item_null_talisman = true, item_wraith_band = true, item_bracer = true, item_soul_ring = true,
		item_orb_of_corrosion = true, item_magic_wand = true, item_magic_stick = true,
		item_urn_of_shadows = true, item_falcon_blade = true, item_blight_stone = true,
		item_buckler = true, item_headdress = true, item_ring_of_basilius = true,
		item_dc_fairy_trinket = true, item_dc_keen_optic = true, item_quelling_blade = true,
		item_wind_lace = true, item_infused_raindrop = true, item_fluffy_hat = true,
		item_crown = true, item_diadem = true, item_cloak = true, item_ring_of_protection = true,
		item_gauntlets = true, item_slippers = true, item_mantle = true, item_circlet = true,
		item_sobi_mask = true, item_ring_of_regen = true, item_orb_of_venom = true,
		item_orb_of_frost = true, item_pers = true,
	},
	STANDALONE_NO_PARTS = {
		item_blink = true, item_ghost = true, item_glimmerdark_shield = true,
		item_guardian_shell = true, item_stonework_pendant = true, item_stony_coat = true,
		item_gravel_foot = true, item_carapace_of_qaldin = true, item_preserved_skull = true,
		item_sign_of_the_arachnid = true, item_ice_dragon_maw = true, item_ambient_sorcery = true,
		item_bogduggs_cudgel = true, item_bogduggs_lucky_femur = true,
		item_dagon_2 = true, item_dagon_3 = true, item_dagon_4 = true, item_dagon_5 = true,
	},
	-- High-WR core sustain/tank items ONLY (pure support auras moved to SUPPORT_AURA so builder stops forcing support gear)
	-- Completed items whose unique effect/identity must never be bought twice.
	-- (Stats can stack on paper, but a second Yasha & Kaya / Trident is a wasted slot.)
	NO_DUPLICATE = {
		item_yasha_and_kaya = true, item_kaya_and_sange = true, item_sange_and_yasha = true,
		item_trident = true, item_dc_trident = true,
	},
	SURVIVAL = {
		item_satanic = true, item_heart = true, item_skadi = true, item_black_king_bar = true,
		item_shivas_guard = true, item_octarine_core = true, item_bloodstone = true,
		item_assault = true, item_sange_and_yasha = true, item_kaya_and_sange = true,
		item_ristuls_devotion = true, item_consecrated_wraps = true, item_dc_giants_ring = true,
		item_eternal_shroud = true, item_berserkers_sabatons = true,
		item_slippers_of_the_abyss = true, item_treads_of_ermacor = true,
		item_dc_boots_of_bearing = true, item_dc_paladin_sword = true,
		item_vampire_fangs = true, item_lifesteal = true,
		item_sange = true, item_soul_booster = true,
	},
	-- Pure support / defensive aura items penalized unless explicitly in this hero's dc-build-brain core build_path (>=30% winners)
	SUPPORT_AURA = {
		item_mekansm = true, item_pavise = true, item_solar_crest = true, item_vladmir = true,
		item_glimmer_cape = true, item_pipe = true, item_crimson_guard = true,
		item_holy_locket = true, item_urn_of_shadows = true, item_spirit_vessel = true,
		item_medallion_of_courage = true, item_headdress = true, item_buckler = true,
		item_ring_of_basilius = true, item_force_staff = true, item_aeon_disk = true,
		item_lotus_orb = true, item_sphere = true, item_blade_mail = true,
		item_rod_of_atos = true, item_vanguard = true, item_dc_trickster_cloak = true,
		item_guardian_greaves = true, item_ancient_janggo = true, item_shadow_amulet = true,
	},
	swap_tried = {},
	swap_disabled = false,
	swap_next = 0,
	sockets_full_sig = nil,
}

-- Components that combine into the Kaya-family pairs. The game auto-assembles recipe-less pairs,
-- so we cannot "lock" an owned Yasha against combining. Instead we block the purchase that would
-- COMPLETE a duplicate pair (e.g. Yasha while Kaya + another pair are owned), while still allowing
-- a lone component for another recipe (Trident/Conjurer's Catalyst/etc.).
local KAYA_PAIR_PARTNERS = {
	item_yasha = {"item_kaya", "item_sange"},
	item_kaya = {"item_yasha", "item_sange"},
	item_sange = {"item_yasha", "item_kaya"},
}

local function kaya_family_owned(counts)
	for n in pairs(B.NO_DUPLICATE) do
		if (counts[n] or 0) > 0 then return true end
	end
	return false
end

-- Strict check: used for achievement-relic tagging and pins. While any pair/Trident is owned we
-- do not chase its family members at all (that is what silently built extra pairs).
function B.pair_family_blocked(name, counts)
	if not (name and counts) then return false end
	if not (B.NO_DUPLICATE[name] or KAYA_PAIR_PARTNERS[name]) then return false end
	return kaya_family_owned(counts)
end

-- Purchase check: only block the actual assembly step. A lone Yasha/Kaya/Sange next to an owned
-- pair does not combine until its partner appears, so it is allowed; the partner purchase is blocked.
function B.pair_assembly_blocked(name, counts)
	if not (name and counts) then return false end
	if not kaya_family_owned(counts) then return false end -- building the FIRST pair is fine
	if B.NO_DUPLICATE[name] then return true end           -- any second pair / Trident
	local partners = KAYA_PAIR_PARTNERS[name]
	if not partners then return false end
	for _, p in ipairs(partners) do
		if (counts[p] or 0) > 0 then return true end
	end
	return false
end

--#region Combine lock
-- The engine auto-assembles recipe-less pairs. DOTA_UNIT_ORDER_SET_ITEM_COMBINE_LOCK (the same
-- order the inventory right-click "Lock item" uses) lets us lock the owned partner, buy the
-- component for ANOTHER item, then unlock once that item is assembled.
local combine_locks = {}

local function owned_item(name)
	local hero = Heroes.GetLocal()
	if not hero or not name then return nil end
	for slot = 0, 8 do
		local it = NPC.GetItemByIndex(hero, slot)
		if it and Ability.GetName(it) == name then return it end
	end
	return nil
end

local function pair_name(a, b)
	if not (a and b) then return nil end
	if (a == "item_yasha" and b == "item_kaya") or (a == "item_kaya" and b == "item_yasha") then
		return "item_yasha_and_kaya"
	end
	if (a == "item_kaya" and b == "item_sange") or (a == "item_sange" and b == "item_kaya") then
		return "item_kaya_and_sange"
	end
	if (a == "item_sange" and b == "item_yasha") or (a == "item_yasha" and b == "item_sange") then
		return "item_sange_and_yasha"
	end
	return nil
end

function B.set_combine_lock(item, locked)
	if not item then return false end
	local hero = Heroes.GetLocal()
	local player = Players.GetLocal()
	if not (hero and player) then return false end
	local order = Enum and Enum.UnitOrder and Enum.UnitOrder.DOTA_UNIT_ORDER_SET_ITEM_COMBINE_LOCK
	local issuer = Enum and Enum.PlayerOrderIssuer and Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY
	local ok = false
	if order and issuer then
		-- Target index is a boolean: 1 = lock, 0 = unlock (same encoding as the game UI).
		ok = pcall(Player.PrepareUnitOrders, player, order, locked and 1 or 0, Vector(0, 0, 0),
			item, issuer, hero)
	end
	if not ok and Entity.SetField then
		-- Fallback: the client item schema field.
		ok = pcall(Entity.SetField, item, "m_bCombineLocked", locked == true)
	end
	return ok
end

function B.combine_lock(name, target)
	if not name then return false end
	local it = owned_item(name)
	if not it then return false end
	combine_locks[name] = {target = target, until_t = os.clock() + 900}
	if Item.IsCombineLocked then
		local ok, is_locked = pcall(Item.IsCombineLocked, it)
		if ok and is_locked then return true end
	end
	return B.set_combine_lock(it, true)
end

function B.combine_unlock(name)
	combine_locks[name] = nil
	local it = owned_item(name)
	if not it then return true end
	if Item.IsCombineLocked then
		local ok, is_locked = pcall(Item.IsCombineLocked, it)
		if ok and not is_locked then return true end
	end
	return B.set_combine_lock(it, false)
end

function B.release_locks_for_target(target)
	if not target then return false end
	local any = false
	for name, rec in pairs(combine_locks) do
		if rec.target == target then
			B.combine_unlock(name)
			any = true
		end
	end
	return any
end

-- Unlock every owned component of an explicit recipe/craft job (Y&K, K&S, Trident), so the
-- final purchase can consume them even if they were locked for another target earlier.
function B.release_locks_for_item_parts(item)
	local d = ITEM_DATA[item]
	local any = false
	for _, p in ipairs((d and d.parts) or {}) do
		if combine_locks[p] then
			B.combine_unlock(p)
			any = true
		end
	end
	return any
end

function B.clear_combine_locks()
	combine_locks = {}
end

function B.update_combine_locks()
	if next(combine_locks) == nil then return end
	local now = os.clock()
	for name, rec in pairs(combine_locks) do
		local it = owned_item(name)
		local done = (not it) or (rec.target and B.count_owned(rec.target) > 0)
			or (rec.target and ACH and ACH.is_relic and ACH.is_relic(rec.target)
				and ACH.has_relic and ACH.has_relic(rec.target))
			or now > (rec.until_t or 0)
		if done then B.combine_unlock(name) end
	end
end

-- Decide which owned Kaya-family partners must be locked/unlocked for this purchase.
-- Pure decision table (no orders sent) so the shop plan can be reasoned about and tested.
function B.combine_lock_plan(pick_item, part_item, purpose, counts)
	local part_name = part_item
	if pick_item and KAYA_PAIR_PARTNERS[pick_item] then part_name = pick_item end
	local plan = {part = part_name, lock = {}, unlock = {}}
	if not (purpose and part_name and KAYA_PAIR_PARTNERS[part_name]) then return plan end
	for _, other in ipairs(KAYA_PAIR_PARTNERS[part_name]) do
		if (counts and (counts[other] or 0) > 0) then
			local pair = pair_name(part_name, other)
			if pair == purpose then
				-- We want this pair now: clear a stale lock from an earlier other target.
				if combine_locks[other] and combine_locks[other].target ~= purpose then
					plan.unlock[#plan.unlock + 1] = other
				end
			elseif pair then
				plan.lock[#plan.lock + 1] = other
			end
		end
	end
	return plan
end

-- Lock every owned Kaya-family partner that would auto-assemble a pair other than the target.
-- Returns true when at least one lock order was sent.
function B.ensure_combine_lock(pick, part, counts)
	local purpose = pick and pick.purpose_item
	if not purpose then return false end
	local plan = B.combine_lock_plan(pick.item, part and part.item, purpose, counts)
	for _, name in ipairs(plan.unlock) do B.combine_unlock(name) end
	local locked = false
	for _, name in ipairs(plan.lock) do
		if B.combine_lock(name, purpose) then locked = true end
	end
	return locked
end
--#endregion

function B.clamp(x, lo, hi)
	if x < lo then return lo end
	if x > hi then return hi end
	return x
end

function B.stats_view()
	local hero = Heroes.GetLocal()
	return hero and STATS.view(NPC.GetUnitName(hero)) or nil
end

function B.item_cost(name, fallback)
	local d = name and ITEM_DATA[name]
	if not d then return fallback or 0 end
	if d.c and d.c > 0 then return d.c end
	local sum = 0
	for _, p in ipairs(d.parts or {}) do
		local pd = ITEM_DATA[p]
		if pd and pd.c and pd.c > 0 then sum = sum + pd.c end
	end
	return sum > 0 and sum or (fallback or 0)
end

B.SEMI_COMPONENTS = {
	item_soul_booster = true, item_pers = true, item_oblivion_staff = true,
	item_cornucopia = true, item_headdress = true, item_buckler = true,
	item_ring_of_basilius = true, item_voodoo_mask = true, item_pavise = true,
}

B.KEY_RAW_COMPONENTS = {
	item_point_booster = true, item_vitality_booster = true, item_energy_booster = true,
	item_tiara_of_selemene = true, item_relic = true, item_mystic_staff = true,
	item_reaver = true, item_eagle = true, item_hyperstone = true,
	item_platemail = true, item_talisman_of_evasion = true, item_demon_edge = true,
	item_mithril_hammer = true, item_ultimate_orb = true, item_lifesteal = true,
	item_ogre_axe = true, item_blade_of_alacrity = true, item_staff_of_wizardry = true,
	item_diadem = true, item_claymore = true, item_broadsword = true,
	item_javelin = true, item_blitz_knuckles = true, item_helm_of_iron_will = true,
}

function B.is_raw_component(name)
	local d = name and ITEM_DATA[name]
	if not d then return false end
	return (not d.parts or #d.parts == 0) and not B.STANDALONE_NO_PARTS[name] and not d.boots
end

function B.is_semi_component(name)
	return B.is_raw_component(name) or (name ~= nil and B.SEMI_COMPONENTS[name] == true)
end

function B.same_item(a, b)
	if not a or not b then return false end
	if a == b then return true end
	return a:gsub("^item_dc_", "item_") == b:gsub("^item_dc_", "item_")
end

function B.same_count(counts, name)
	if not (counts and name) then return 0 end
	local n = counts[name] or 0
	if n > 0 then return n end
	for k, cnt in pairs(counts) do
		if cnt > 0 and B.same_item(k, name) then return cnt end
	end
	return 0
end

function B.is_part_of(part, parent, depth)
	depth = depth or 1
	if depth > 4 or not (part and parent) then return false, nil end
	local d = ITEM_DATA[parent]
	if not (d and d.parts) then return false, nil end
	for _, p in ipairs(d.parts) do
		if B.same_item(p, part) then return true, depth end
	end
	if depth < 4 then
		for _, p in ipairs(d.parts) do
			if not p:find("^item_recipe_") then
				local ok, found_d = B.is_part_of(part, p, depth + 1)
				if ok then return true, found_d end
			end
		end
	end
	return false, nil
end

function B.plan_index(name)
	local list = plan().items or {}
	for i, it in ipairs(list) do
		if B.same_item(it, name) then return i end
	end
	return nil
end

function B.path_step(v, name)
	if not (v and v.path and name) then return nil end
	if v.path[name] then return v.path[name] end
	for k, step in pairs(v.path) do
		if B.same_item(k, name) then return step end
	end
	return nil
end

function B.smart_step(v, name)
	if not (v and v.smart_core and name) then return nil end
	if v.smart_core[name] then return v.smart_core[name] end
	for k, st in pairs(v.smart_core) do
		if B.same_item(k, name) then return st end
	end
	return nil
end

function B.item_stat(v, name)
	if not (v and v.items and name) then return nil end
	if v.items[name] then return v.items[name] end
	for k, it in pairs(v.items) do
		if B.same_item(k, name) then return it end
	end
	return nil
end

function B.best_t3_boot_wr(v)
	if not (v and v.items) then return nil, nil end
	local games = (v.data and v.data.games) or 0
	local bwr = (v.data and v.data.wr) or 0.5
	local min_n = math.max(25, math.floor(games * 0.05))
	local best_sc, best_wr, best_nm = nil, nil, nil
	for nm, it in pairs(v.items) do
		local id = ITEM_DATA[nm]
		local n = it.n or 0
		local rate = it.rate or 0
		if id and id.boots and B.item_cost(nm, 0) >= 2400 and n >= min_n and rate >= 0.08 and it.wr then
			local post_wr = (it.wr * n + bwr * 80.0) / (n + 80.0)
			-- Winrate:pickrate ≈ 60:40 (user: choose by pickrate too, not only winrate)
			local pr = math.min(rate, 0.60) / 0.60
			local wr_norm = math.max(-1, math.min(1, (post_wr - 0.5) / 0.20))
			local sc = wr_norm * 0.60 + pr * 0.40
			if (not best_sc) or sc > best_sc then
				best_sc, best_wr, best_nm = sc, post_wr, nm
			end
		end
	end
	return best_wr, best_nm
end

function B.core_part_of(name, v, counts)
	local best_parent, best_share, best_depth, best_boot = nil, 0, 99, false
	-- Track best owned T2/T3 boots so we NEVER chase a second competing boot branch!
	local owned_boot_name, owned_boot_c = nil, 0
	for on, cnt in pairs(counts or {}) do
		if cnt > 0 then
			local od = ITEM_DATA[on]
			if od and od.boots then
				local oc = B.item_cost(on, 0)
				if oc > owned_boot_c then owned_boot_name, owned_boot_c = on, oc end
			end
		end
	end
	local function consider(cname, sh)
		if B.same_count(counts, cname) > 0 then return end
		local ok, depth = B.is_part_of(name, cname, 1)
		if not ok then return end
		local cd = ITEM_DATA[cname]
		local is_boot = cd and cd.boots == true or false
		-- If we already own T2/T3 boots (>= 900g, e.g. Arcane Boots), ONLY treat a boot parent as a core upgrade
		-- if it actually upgrades OUR current boots (e.g. Arcane Boots -> Guardian Greaves), NOT Tranquils -> Bearing!
		if is_boot and owned_boot_c >= 900 and owned_boot_name and not B.is_part_of(owned_boot_name, cname, 1) then
			return
		end
		-- Prefer direct (depth 1) components over nested (depth 2-3), and T3 boot upgrades slightly on tie
		local eff = sh * (depth == 1 and 1.0 or (depth == 2 and 0.62 or 0.40)) + (is_boot and 0.08 or 0)
		local cur_eff = best_share * (best_depth == 1 and 1.0 or (best_depth == 2 and 0.62 or 0.40)) + (best_boot and 0.08 or 0)
		if not best_parent or eff > cur_eff then
			best_parent, best_share, best_depth, best_boot = cname, sh, depth, is_boot
		end
	end
	local has_brain = v and v.data and (v.data.games or 0) >= 20
	local bwr = (v and v.data and v.data.wr) or 0.5
	if v and v.path then
		for cname, step in pairs(v.path) do
			consider(cname, step.share or 0.35)
		end
	end
	if v and v.smart_core then
		for cname, sc in pairs(v.smart_core) do
			if (sc.rank or 99) <= 9 and (sc.rate or 0) >= 0.08 and B.item_cost(cname, 0) >= 2200 then
				local supp_skip = B.SUPPORT_AURA[cname]
					and not (v.path and B.path_step(v, cname))
					and not ((sc.rank or 99) <= 3 and (sc.rate or 0) >= 0.16 and (sc.delta or 0) >= 0.07)
				if not supp_skip then
					-- Weight heavily by real pickrate so high-usage core items dominate over niche win-more items
					local eff_sh = math.max(0.20, (sc.rate or 0) * 1.10 + B.clamp((sc.safe_delta or sc.delta or 0) * 1.10, 0.02, 0.22) - ((sc.rank or 1) - 1) * 0.018)
					consider(cname, eff_sh)
				end
			end
		end
	end
	if v and v.items then
		local games_v = (v.data and v.data.games) or 0
		local min_inum = math.max(22, math.floor(games_v * 0.05))
		for cname, it in pairs(v.items) do
			local irate = it.rate or 0
			local inum = it.n or 0
			local iwr = it.wr
			local delta = iwr and ((iwr - bwr) * (inum / (inum + 80.0))) or 0
			-- Ignore low-WR trap items & tiny-sample / low-pickrate outliers
			local supp_skip = B.SUPPORT_AURA[cname] and not (v.path and B.path_step(v, cname))
			if not supp_skip and B.item_cost(cname, 0) >= 2200 and inum >= min_inum
				and irate >= 0.10 and delta >= 0.015 then
				local eff_sh = irate + B.clamp(delta * 0.95, 0, 0.22)
				consider(cname, eff_sh)
			end
		end
	end
	-- When live dc-build-brain stats exist, HERO_PLAN acts as a light tie-breaker/fallback (never overriding real replay cores!).
	-- When offline / thin sample, HERO_PLAN carries full weight.
	for i, cname in ipairs(plan().items or {}) do
		local supp_skip = has_brain and B.SUPPORT_AURA[cname] and not (v and v.path and B.path_step(v, cname))
		if not supp_skip then
			local sh = has_brain
				and math.max(0.14, 0.28 - (i - 1) * 0.025)
				or math.max(0.28, 0.52 - (i - 1) * 0.04)
			consider(cname, sh)
		end
	end
	return best_parent, best_share, best_depth, best_boot
end

-- True when we already own a sibling component of `name` that builds into an unowned target item
-- (e.g. own Tranquil Boots + offered Drum of Endurance -> Boots of Bearing, or Arcane Boots + Mekansm -> Greaves).
-- Removed in Dota 2 Patch 7.42 (kept in ITEM_DATA only for safe reference, never suggested as upgrades)
B.REMOVED_742 = {
	item_javelin = true,
	item_helm_of_the_overlord = true,
}

-- Detailed sibling/pair upgrade analyzer for 2+ component recipes (including Patch 7.42 recipes such as
-- Veil of Discord + Soul Booster -> Bloodstone, Phylactery + Force Staff -> Caduceus,
-- Vladmir + Splintmail + Voodoo Mask -> Ristul's Devotion, Meteor Hammer + Ultimate Orb -> Starforge,
-- Kaya/Sange/Yasha combos, Soul Booster + Tiara -> Octarine Core, Arcane Boots + Mekansm -> Greaves, etc.).
-- Returns: parent_name, auto_completes (true = 0 recipe & all other parts owned -> instant combine, 0 extra slots!),
--          owned_sibling_name, missing_non_recipe_after_buy
-- Identify the hero's committed T2/T3 boot branch so pure boot-upgrade siblings never mix across branches
-- (e.g. Arcane Boots + Drums of Endurance, where Drums only upgrades with Tranquil Boots into Boots of Bearing).
B.BOOT_SIBLING_BRANCH = {
	item_ancient_janggo = "tranquil",
	item_mekansm = "arcane",
	item_dc_vambrace = "treads",
}
function B.owned_boot_branch(counts)
	if not counts then return nil, false end
	for on, cnt in pairs(counts) do
		if cnt > 0 then
			if on == "item_guardian_greaves" or on == "item_boots_of_bearing" or on == "item_dc_boots_of_bearing"
				or on == "item_berserkers_sabatons" or on == "item_slippers_of_the_abyss"
				or on == "item_treads_of_ermacor" or on == "item_dc_force_boots" or on == "item_travel_boots_2" then
				return "t3_done", true
			end
		end
	end
	for on, cnt in pairs(counts) do
		if cnt > 0 then
			if on == "item_arcane_boots" then return "arcane", false end
			if on == "item_tranquil_boots" or on == "item_dc_tranquil_boots" then return "tranquil", false end
			if on == "item_phase_boots" then return "phase", false end
			if on == "item_power_treads" then return "treads", false end
			if on == "item_travel_boots" then return "travel", false end
		end
	end
	return nil, false
end
function B.is_wrong_boot_sibling(name, branch, counts)
	if not branch or not name then return false end
	local req = B.BOOT_SIBLING_BRANCH[name]
	if req then
		return branch == "t3_done" or branch ~= req
	end
	if branch == "t3_done" and (name == "item_mask_of_madness" or name == "item_armlet") then
		return true
	end
	if name == "item_mask_of_madness" then
		if branch == "arcane" or branch == "tranquil" or branch == "treads" then return true end
		if counts and B.phase_sub_branch(counts) == "sabatons" then return true end
	elseif name == "item_armlet" then
		if branch == "arcane" or branch == "tranquil" or branch == "treads" then return true end
		if counts and B.phase_sub_branch(counts) == "slippers" then return true end
	elseif name == "item_berserkers_sabatons" and counts and B.phase_sub_branch(counts) == "slippers" then
		return true
	elseif name == "item_slippers_of_the_abyss" and counts and B.phase_sub_branch(counts) == "sabatons" then
		return true
	end
	return false
end

-- Non-stacking base components: never buy a second bare copy once its finished parent is owned.
B.NON_STACK_BASE = {
	item_dragon_lance      = {"item_hydras_breath", "item_hurricane_pike", "item_dc_ballista", "item_abyssal_blade"},
	item_specialists_array = {"item_hydras_breath"},
	item_lesser_crit       = {"item_greater_crit", "item_bloodthorn"},
	item_maelstrom         = {"item_mjollnir", "item_gungir"},
	item_basher            = {"item_abyssal_blade"},
	item_echo_sabre        = {"item_harpoon"},
	item_sange             = {"item_sange_and_yasha", "item_kaya_and_sange", "item_dc_trident"},
	item_yasha             = {"item_sange_and_yasha", "item_yasha_and_kaya", "item_dc_trident"},
	item_kaya              = {"item_kaya_and_sange", "item_yasha_and_kaya", "item_dc_trident"},
}

function B.has_finished_parent_of(name, counts)
	if not (name and counts) then return nil end
	local list = B.NON_STACK_BASE[name]
	if not list then return nil end
	for _, p in ipairs(list) do
		if B.same_count(counts, p) > 0 then return p end
	end
	return nil
end

-- Once Phase + MoM is started, commit to Slippers of the Abyss; with Armlet commit to Sabatons.
function B.phase_sub_branch(counts)
	if not counts then return nil end
	local br = B.owned_boot_branch(counts)
	if br == "t3_done" then return nil end
	local has_mom = B.same_count(counts, "item_mask_of_madness") > 0
	local has_arm = B.same_count(counts, "item_armlet") > 0
	if has_mom and not has_arm then return "slippers" end
	if has_arm and not has_mom then return "sabatons" end
	return nil
end

function B.pair_upgrade_info(name, counts, v)
	if not (name and counts) then return nil, false, nil, 0 end
	local is_raw = B.is_raw_component(name)
	-- Allow raw components ONLY when they are significant (>= 650g / KEY_RAW_COMPONENTS, e.g. Tiara, Mystic Staff,
	-- Demon Edge, Ultimate Orb, Splintmail, Voodoo Mask, Quarterstaff) pairing with a real non-raw owned item!
	local self_c = B.item_cost(name, 0)
	if is_raw and not (B.KEY_RAW_COMPONENTS and B.KEY_RAW_COMPONENTS[name]) and self_c < 650 then
		return nil, false, nil, 0
	end
	-- Track best owned T2/T3 boots so we never pair into a competing boot branch
	local owned_boot, owned_boot_c = nil, 0
	for on, cnt in pairs(counts) do
		if cnt > 0 then
			local od = ITEM_DATA[on]
			if od and od.boots then
				local oc = B.item_cost(on, 0)
				if oc > owned_boot_c then owned_boot, owned_boot_c = on, oc end
			end
		end
	end
	local function eval_parent(cname)
		if not cname or B.NEVER_BUY[cname] or B.EARLY_JUNK[cname] or B.REMOVED_742[cname] then return false end
		if cname == "item_trident" and ITEM_DATA.item_dc_trident then return false end
		if B.same_count(counts, cname) > 0 then return false end
		local d = ITEM_DATA[cname]
		if not (d and d.parts and #d.parts >= 2) then return false end
		if d.boots and owned_boot_c >= 900 and owned_boot and not B.is_part_of(owned_boot, cname, 1) then
			return false
		end
		-- Copy counts so duplicate parts (e.g. 2x Ultimate Orb in Skadi) are matched accurately
		local rem = {}
		for k, cnt in pairs(counts) do if cnt > 0 then rem[k] = cnt end end
		local matched_self = false
		local has_real_sib, best_sib, best_sib_c = false, nil, 0
		local missing_other, has_recipe, recipe_owned = 0, false, true
		for _, p in ipairs(d.parts) do
			if p:find("^item_recipe_") then
				has_recipe = true
				local rk = nil
				for ok, ocnt in pairs(rem) do
					if ocnt > 0 and B.same_item(ok, p) then rk = ok; break end
				end
				if rk then rem[rk] = rem[rk] - 1 else recipe_owned = false end
			elseif not matched_self and B.same_item(p, name) then
				matched_self = true
			else
				local found_k = nil
				for ok, ocnt in pairs(rem) do
					if ocnt > 0 and B.same_item(ok, p) then found_k = ok; break end
				end
				if found_k then
					rem[found_k] = rem[found_k] - 1
					local pc = B.item_cost(p, 0)
					if not B.is_raw_component(p) and pc >= 900 then
						has_real_sib = true
						if pc > best_sib_c then best_sib, best_sib_c = p, pc end
					end
				else
					missing_other = missing_other + 1
				end
			end
		end
		if not (matched_self and has_real_sib) then return false end
		-- For raw sibling components, require it to be the FINAL missing non-recipe piece (no hoarding raw parts!)
		if is_raw and missing_other > 0 then return false end
		-- A recipe already owned means the last missing part combines instantly (0 extra slots).
		local auto_comb = (missing_other == 0) and ((not has_recipe) or recipe_owned)
		return true, auto_comb, best_sib, missing_other, (d.c or B.item_cost(cname, 0)), best_sib_c
	end
	local has_brain = v and v.data and (v.data.games or 0) >= 20
	local bwr = (v and v.data and v.data.wr) or 0.5
	local best_p, best_auto, best_sib, best_miss, best_rank = nil, false, nil, 99, -1
	local function consider(cname, tier_score)
		local ok, auto_comb, sib, miss, pc = eval_parent(cname)
		if not ok then return end
		-- Strongly prefer instant auto-combining upgrades (e.g. Veil + Soul Booster -> Bloodstone)
		local rk = tier_score + (auto_comb and 4000 or 0) - miss * 600 + (pc or 0) * 0.05
		if rk > best_rank then
			best_p, best_auto, best_sib, best_miss, best_rank = cname, auto_comb, sib, miss, rk
		end
	end
	if v and v.path then
		for cname in pairs(v.path) do consider(cname, 3000) end
	end
	if v and v.smart_core then
		for cname, sc in pairs(v.smart_core) do
			local supp_skip = B.SUPPORT_AURA[cname] and not (v.path and B.path_step(v, cname))
			if not supp_skip and (sc.rank or 99) <= 10 then
				consider(cname, 2600 - (sc.rank or 1) * 40)
			end
		end
	end
	if v and v.items then
		for cname, it in pairs(v.items) do
			local supp_skip = B.SUPPORT_AURA[cname] and not (v.path and B.path_step(v, cname))
			local delta = it.wr and (it.wr - bwr) * ((it.n or 0) / ((it.n or 0) + 30)) or 0
			if not supp_skip and (it.n or 0) >= 8 and (it.rate or 0) >= 0.05 and delta >= -0.04 then
				consider(cname, 2000 + (it.rate or 0) * 400)
			end
		end
	end
	for _, cname in ipairs(plan().items or {}) do
		local supp_skip = has_brain and B.SUPPORT_AURA[cname] and not (v and v.path and B.path_step(v, cname))
		if not supp_skip then consider(cname, 1800) end
	end
	-- Universal Patch 7.42 recipe fallback: if we ALREADY bought a mid-tier item (e.g. Veil of Discord 1700g),
	-- ALWAYS recognize its real endgame upgrade (e.g. Bloodstone 4700g = Veil + Soul Booster, Caduceus, Ristul's,
	-- Starforge, Skypiercer, K&S/S&Y/Y&K) even when old replay stats predate the 7.42 recipe rework!
	if not best_p then
		local is_final_fb = B.is_final_shop and B.is_final_shop() or false
		for cname, pd in pairs(ITEM_DATA) do
			local pc = (pd and pd.c) or 0
			if pd and pd.parts and pc >= 3400 and not (B.SUPPORT_AURA[cname] and not (v and v.path and B.path_step(v, cname))) then
				local ok, auto_comb, sib, miss, _, sib_c = eval_parent(cname)
				-- One-piece-away recipe pairs must also be recognized without replay stats:
				-- Dragon Lance + Specialists Array -> Hydra's Breath (only Orb of Venom + recipe left).
				if ok and (auto_comb
					or (miss == 0 and (sib_c or 0) >= 1200 and pc >= (sib_c or 0) + 1200)
					or (miss == 1 and (sib_c or 0) >= 1800 and pc >= (sib_c or 0) + 2500)) then
					-- Do not hijack a sibling whose own planned parent is different (Dragon Lance ->
					-- Hurricane Pike while the plan says Hydra's Breath) unless it is the final shop.
					local hijacks_plan = false
					if sib and not is_final_fb then
						local intended_p = B.core_part_of(sib, v, counts)
						if intended_p and intended_p ~= cname then hijacks_plan = true end
					end
					local brain_veto = false
					if has_brain and v and v.items and not is_final_fb then
						local it_f = v.items[cname]
						if it_f and (it_f.n or 0) >= 8 then
							local d_f = it_f.wr and (it_f.wr - bwr) or 0
							if d_f < -0.02 or (it_f.rate or 0) < 0.03 then brain_veto = true end
						elseif not auto_comb then
							brain_veto = true
						end
					end
					if not hijacks_plan and not brain_veto then consider(cname, 1000) end
				end
			end
		end
	end
	return best_p, best_auto, best_sib, best_miss
end

function B.owned_pair_upgrade(name, counts, v)
	local p, auto_comb, sib, miss = B.pair_upgrade_info(name, counts, v)
	return p, auto_comb, sib, miss
end

-- A standalone recipe may be bought only when every non-recipe component of its parent is
-- already owned; otherwise the bot would hoard recipes and never finish the item.
function B.recipe_ready(recipe_item, counts)
	if not (recipe_item and counts) then return false end
	if B.same_count(counts, recipe_item) > 0 then return false end
	for _, d in pairs(ITEM_DATA) do
		if d and type(d.parts) == "table" then
			local uses_recipe = false
			for _, p in ipairs(d.parts) do
				if B.same_item(p, recipe_item) then uses_recipe = true; break end
			end
			if uses_recipe then
				local ready = true
				for _, p in ipairs(d.parts) do
					if not p:find("^item_recipe_") and B.same_count(counts, p) == 0 then
						ready = false
						break
					end
				end
				if ready then return true end
			end
		end
	end
	return false
end

-- Replay-driven multiplier aligning auto-buy with dc-build-brain advice + HERO_PLAN + survivability
function B.build_mult(name, v, counts, free_slots, surv_owned, prof, fallback_cost, is_upgrade, consumed_max_c, base_worth, allow_assembly)
	if not name or B.NEVER_BUY[name] then return 0, "banned", false end
	if prof and not prof.attacker and (name == "item_mask_of_madness" or name == "item_morbid_mask") then
		return 0, "banned_caster", false end
	if B.same_count(counts, name) > 0 then
		if B.NO_DUPLICATE[name] then return 0, "copy", false end
		return 0.25, "copy", false
	end
	-- A completed Kaya-family pair already consumed its Yasha/Kaya/Sange. Never buy the same pair
	-- again; for base components block only the purchase that would assemble a duplicate pair,
	-- unless the card is bought for another item (we lock the partner for that purchase instead).
	if B.pair_assembly_blocked(name, counts) and not allow_assembly then
		return 0, "kaya_family", false
	end
	-- Training Scope (Sniper only): Aghanim's Scepter is a core Assassinate upgrade even
	-- though replay stats usually don't list it for Sniper.
	if training_scope_owned() then
		local scepter = name == "item_ultimate_scepter" or name == "item_ultimate_scepter_2"
			or name == "item_ultimate_scepter_roshan"
		if scepter then
			local owned = (B.same_count(counts, "item_ultimate_scepter") or 0)
				+ (B.same_count(counts, "item_ultimate_scepter_2") or 0)
				+ (B.same_count(counts, "item_ultimate_scepter_roshan") or 0)
			if owned > 0 then return 0.25, "copy", false end
			return 1.50, "training_scope", true
		end
	end
	local d = ITEM_DATA[name]
	local c = B.item_cost(name, fallback_cost)
	local raw_comp = B.is_raw_component(name)
	local parent, pshare, pdepth, is_boot_parent = B.core_part_of(name, v, counts)
	local pair_parent, pair_auto_bm, pair_sib_bm = B.owned_pair_upgrade(name, counts, v)
	local dup_fin = B.has_finished_parent_of(name, counts)
	if dup_fin and not is_upgrade then
		local has_other_sib = (pair_parent ~= nil and pair_sib_bm ~= nil and not B.same_item(pair_parent, dup_fin))
		if not has_other_sib then
			return 0.30, "dup_base", false
		end
	end
	if pair_parent and not parent then
		parent, pshare, pdepth = pair_parent, pair_auto_bm and 0.55 or 0.45, 1
		is_boot_parent = ITEM_DATA[pair_parent] and ITEM_DATA[pair_parent].boots == true or false
	end
	if pair_auto_bm then is_upgrade = true end
	local pidx = B.plan_index(name)
	local is_core = false
	local best_boot_c = 0

	-- Track best owned boots; allow a boot that directly builds into a much stronger guided T3 boot
	if counts then
		for owned_name, cnt in pairs(counts) do
			if cnt > 0 then
				local od = ITEM_DATA[owned_name]
				if od and od.boots then
					best_boot_c = math.max(best_boot_c, B.item_cost(owned_name, 0))
				end
			end
		end
	end
	-- Hard-reject a second pair of T2/T3 boots when we already own T2/T3 boots (>= 900g) unless directly upgrading OUR boots!
	if d and d.boots and best_boot_c >= 900 and not is_upgrade then
		return 0.25, "dup_boots", false
	end
	if d and d.boots and best_boot_c >= 1300 and c <= best_boot_c + 800 then
		local builds_t3_boot = is_boot_parent and pdepth == 1 and parent and B.item_cost(parent, 0) >= best_boot_c + 1200
		if not builds_t3_boot then
			return 0.30, "sidegrade_boots", false
		end
	end
	-- Boot-branch coherence (Drums -> Boots of Bearing, Mekansm -> Guardian Greaves, Vambrace -> Treads of Ermacor):
	-- Reject dead-end boot-only siblings that belong to a DIFFERENT boot branch than the T2/T3 boots we already own,
	-- and avoid buying conflicting T2 boots when we already bought Drums/Mekansm/Vambrace first!
	local boot_branch = B.owned_boot_branch(counts)
	if B.is_wrong_boot_sibling(name, boot_branch, counts) then
		return 0.34, "wrong_boot_part", false
	end
	if d and d.boots and best_boot_c <= 550 and c >= 900 and counts then
		local has_drums = B.same_count(counts, "item_ancient_janggo") > 0
		local has_mek = B.same_count(counts, "item_mekansm") > 0
		local has_vam = B.same_count(counts, "item_dc_vambrace") > 0
		if has_drums and name ~= "item_tranquil_boots" and name ~= "item_dc_tranquil_boots"
			and name ~= "item_boots_of_bearing" and name ~= "item_dc_boots_of_bearing" then
			return 0.45, "boot_vs_drums", false
		elseif has_mek and name ~= "item_arcane_boots" and name ~= "item_guardian_greaves" then
			return 0.48, "boot_vs_mek", false
		elseif has_vam and name ~= "item_power_treads" and name ~= "item_treads_of_ermacor" then
			return 0.48, "boot_vs_vam", false
		end
	end
	local no_boots_yet = d and d.boots == true and best_boot_c == 0
	local upgrades_brown_boots = d and d.boots == true and best_boot_c > 0 and best_boot_c <= 550 and c >= 900
	local no_new_slot = is_upgrade == true or upgrades_brown_boots

	local mult, tag = 0.85, "neutral"
	local games = v and v.data and v.data.games or 0
	if v and games >= 12 then
		local bwr = v.data.wr or 0.5
		local pstep = B.path_step(v, name)
		local sstep = B.smart_step(v, name)
		local sstep_ok = sstep ~= nil and c >= 2200 and (sstep.rank or 99) <= 12
			and (not B.SUPPORT_AURA[name] or ((sstep.rank or 99) <= 3 and (sstep.delta or 0) >= 0.08))
		if pstep then
			local sh = pstep.share or 0.3
			mult = 1.44 + 0.32 * math.min(sh, 0.85)
			tag = string.format("core %d%%", math.floor(sh * 100 + 0.5))
			is_core = true
		elseif sstep_ok then
			local wd = sstep.safe_delta or sstep.delta or 0
			local sr = sstep.rate or 0
			local rk = sstep.rank or 10
			local proven = (sstep.proven_core == true or (rk <= 7 and sr >= 0.14)) and (sstep.n or 0) >= 18
			mult = B.clamp((proven and 1.32 or 1.22) + math.min(sr, 0.60) * 0.34 + math.max(0, wd) * 1.15 - (rk - 1) * 0.016, 1.18, 1.62)
			tag = string.format("%s#%d %d%%p", proven and "core" or "meta", math.floor(rk), math.floor(sr * 100 + 0.5))
			is_core = proven
		elseif parent then
			if not raw_comp then
				local semi = B.SEMI_COMPONENTS[name] == true
				local attacker_sb = (name == "item_soul_booster") and prof and prof.attacker
					and not B.plan_index("item_octarine_core") and not B.plan_index("item_bloodstone")
					and not (v and v.path and (B.path_step(v, "item_octarine_core") or B.path_step(v, "item_bloodstone")))
				if attacker_sb then
					mult = (free_slots or 0) >= 3 and 0.90 or 0.72
					tag = "part_sb"
				elseif (is_boot_parent or pair_parent) and pdepth == 1 and (no_new_slot or (free_slots or 0) >= 1) then
					-- Direct component of guided T3 boots (e.g. Drums -> Boots of Bearing, Mek -> Greaves,
					-- Tranquils -> Boots of Bearing, Force Staff -> Force Boots) or sibling to an owned part!
					mult = 1.34 + 0.18 * math.min(pshare, 0.85)
					tag = (is_boot_parent and "boot_part->" or "pair->") .. parent:gsub("^item_", "")
					is_core = true
				elseif (not no_new_slot) and (free_slots or 0) <= 1 and c < 2800 then
					-- Only 1 slot left: still allow high-tier intermediate like Soul Booster (3000g) for Octarine/Bloodstone!
					mult = semi and 0.86 or 0.96
					tag = "late_part->" .. parent:gsub("^item_", "")
				elseif (not no_new_slot) and (free_slots or 0) == 2 and pdepth and pdepth >= 3 and c < 2200 then
					mult = 0.90
					tag = "deep_part->" .. parent:gsub("^item_", "")
				else
					local depth_scale = (pdepth == 1) and 1.0 or (pdepth == 2 and 0.95 or 0.88)
					local early_trident_sword = (parent == "item_dc_trident")
						and (name == "item_yasha" or name == "item_sange")
						and not (prof and prof.attacker)
						and B.count_owned("item_kaya") == 0
						and B.count_owned("item_kaya_and_sange") == 0
						and B.count_owned("item_yasha_and_kaya") == 0
						and (free_slots or 0) >= 4
					if early_trident_sword then
						-- Trident (89.9% WR on Venomancer) is a genuine late-game powerhouse, but don't rush bare Yasha/Sange
						-- on a caster before Aghanim's / Octarine / T3 boots / Kaya!
						mult = 0.92
						tag = "late_part->dc_trident"
						is_core = false
					else
						mult = ((semi and 1.16 or 1.24) + 0.22 * math.min(pshare, 0.85)) * depth_scale
						tag = "part->" .. parent:gsub("^item_", "")
						is_core = pdepth == 1 and (pshare >= 0.22 or c >= 2200)
					end
				end
			elseif (name == "item_lifesteal" and prof and prof.attacker and (free_slots or 0) >= 2)
				or (d and d.boots and no_boots_yet)
				or (B.KEY_RAW_COMPONENTS[name] and (pdepth or 99) <= 2 and (free_slots or 0) >= 2 and (c >= 800 or pshare >= 0.25))
				or (c >= 1600 and (free_slots or 0) >= 2) then
				-- Key raw components of core build items (Point/Vitality/Energy Booster -> Soul Booster -> Octarine,
				-- Tiara of Selemene, Sacred Relic, Mystic Staff, Reaver, Eaglesong, Hyperstone, etc.)
				if d and d.boots and no_boots_yet then
					mult, tag = 1.26, "first_boots"
				else
					mult = (c >= 1600 and 1.14 or 1.06) + 0.08 * math.min(pshare, 0.6)
					tag = "raw->" .. parent:gsub("^item_", "")
				end
			else
				mult = (free_slots or 0) >= 4 and (pdepth == 1) and 0.88 or 0.56
				tag = "small_raw"
			end
		else
			local s = v.shop and v.shop[name]
			local it = B.item_stat(v, name)
			local has_data = false
			if s and (s.offered or 0) >= 40 and (s.bought or 0) >= 15 then
				has_data = true
				local tr = s.take_rate or 0
				if tr >= 0.28 then
					mult = 1.14 + math.min(0.16, (tr - 0.28) * 0.60)
				elseif tr >= 0.15 then
					mult = 0.95 + (tr - 0.15) * 1.40
				elseif tr >= 0.08 then
					mult = 0.78 + (tr - 0.08) * 2.4
				else
					mult = 0.52
				end
				if s.wr then
					local delta = (s.wr - bwr) * (s.bought / (s.bought + 80.0))
					mult = mult + B.clamp(delta * 1.9, -0.22, 0.20)
				end
				tag = string.format("shop %d%%", math.floor(tr * 100 + 0.5))
			end
			local min_end_n = math.max(18, math.floor(games * 0.03))
			if it and (it.n or 0) >= min_end_n and c >= 2200 then
				local irate = it.rate or 0
				local delta = it.wr and ((it.wr - bwr) * (it.n / (it.n + 80.0))) or 0
				if delta < 0.008 and (it.n or 0) >= 25 then
					-- High-sample low-WR endgame trap (e.g. Radiance on Venomancer): never let shop take_rate boost it!
					mult = math.min(mult, B.clamp(0.70 + delta * 1.8, 0.44, 0.70))
					tag = string.format("trap %+d%%", math.floor(delta * 100 + 0.5))
					is_core = false
				elseif irate >= 0.06 then
					local end_m = 0.94 + math.min(0.32, irate * 0.85) + B.clamp(delta * 1.85, -0.24, 0.28)
					if not has_data or end_m > mult or delta < 0.020 then
						mult = end_m
						tag = string.format("end %d%%", math.floor(irate * 100 + 0.5))
						if delta >= 0.035 and irate >= 0.16 then
							is_core = true
						end
					end
				end
				has_data = true
			elseif (not it) and c >= 2400 and games >= 50 and not pidx and not (d and d.boots) then
				-- Completed expensive item completely absent from dc-build-brain endgame items (e.g. Gleipnir on Venomancer)
				mult = math.min(mult, 0.56)
				tag = "offmeta_end"
				is_core = false
				has_data = true
			end
			if not has_data and games >= 40 then
				if pidx then
					mult, tag = 1.12, "plan_nodata"
				else
					mult, tag = 0.42, "offmeta"
				end
			end
			-- Never let cheap off-build junk (<1500g, not a build part, not first boots) sneak in over build items
			if not pidx and not (d and d.boots and no_boots_yet) and c < 1500 and (B.EARLY_JUNK[name] or raw_comp) then
				mult = math.min(mult, 0.40)
				tag = "offbuild_junk"
			end
		end
	else
		if pidx then
			mult = math.max(1.34, 1.56 - (pidx - 1) * 0.04)
			tag = "plan#" .. tostring(pidx)
			is_core = true
		elseif parent then
			if not raw_comp then
				if (is_boot_parent or pair_parent) and pdepth == 1 and (no_new_slot or (free_slots or 0) >= 1) then
					mult, tag, is_core = 1.36, "boot_part->" .. parent:gsub("^item_", ""), true
				elseif (not no_new_slot) and (free_slots or 0) <= 1 and c < 2800 then
					mult, tag = B.SEMI_COMPONENTS[name] and 0.86 or 0.96, "plan_part_late"
				else
					mult, tag, is_core = (B.SEMI_COMPONENTS[name] and 1.18 or 1.28), "plan_part->" .. parent:gsub("^item_", ""), (pdepth == 1)
				end
			elseif (name == "item_lifesteal" and prof and prof.attacker and (free_slots or 0) >= 2)
				or (d and d.boots and no_boots_yet)
				or (B.KEY_RAW_COMPONENTS[name] and (pdepth or 99) <= 2 and (free_slots or 0) >= 2 and c >= 800) then
				mult = (d and d.boots and no_boots_yet) and 1.26 or (c >= 1600 and 1.14 or 1.06)
				tag = (d and d.boots and no_boots_yet) and "first_boots" or ("plan_raw->" .. parent:gsub("^item_", ""))
			else
				mult, tag = 0.56, "plan_raw"
			end
		elseif d and d.boots and (no_boots_yet or c >= 900) then
			mult, tag, is_core = c >= 900 and 1.32 or 1.24, no_boots_yet and "first_boots" or "boots", c >= 900
		elseif c < 1500 then
			mult, tag = 0.40, "offbuild_junk"
		elseif c < 2200 then
			mult, tag = 0.54, "cheap"
		end
	end

	-- Always ensure the hero buys boots when barefoot, and actively upgrades brown/T2 boots into T3 boots!
	-- Note: Guardian Greaves is ONLY favored for casters whose dc-build-brain path or HERO_PLAN explicitly runs it.
	local greaves_planned = (v and v.path and B.path_step(v, "item_guardian_greaves") ~= nil) or B.plan_index("item_guardian_greaves") ~= nil
	if no_boots_yet then
		local is_atk = prof and prof.attacker == true
		local fav = parent ~= nil
			or name == "item_travel_boots"
			or ((not is_atk) and (name == "item_dc_boots_of_bearing" or name == "item_boots_of_bearing"
				or name == "item_dc_tranquil_boots" or name == "item_tranquil_boots"
				or name == "item_dc_force_boots" or name == "item_arcane_boots"
				or (greaves_planned and name == "item_guardian_greaves")))
			or (is_atk and (name == "item_power_treads" or name == "item_phase_boots" or name == "item_berserkers_sabatons" or name == "item_treads_of_ermacor" or name == "item_slippers_of_the_abyss"))
		local floor_m = c >= 900 and (fav and 1.34 or 1.14) or 1.22
		if mult < floor_m then
			mult = floor_m
			tag = "first_boots"
		end
		if c >= 900 and fav then is_core = true end
	elseif upgrades_brown_boots then
		local is_atk = prof and prof.attacker == true
		local fav_caster = name == "item_dc_boots_of_bearing" or name == "item_boots_of_bearing"
			or name == "item_dc_tranquil_boots" or name == "item_tranquil_boots"
			or name == "item_dc_force_boots" or name == "item_arcane_boots"
			or (greaves_planned and name == "item_guardian_greaves")
		local fav_atk = name == "item_power_treads" or name == "item_phase_boots" or name == "item_berserkers_sabatons" or name == "item_treads_of_ermacor" or name == "item_slippers_of_the_abyss"
		if parent ~= nil or name == "item_travel_boots" or (is_atk and fav_atk) or ((not is_atk) and fav_caster) then
			if mult < 1.36 then
				mult = 1.36
				if tag == "neutral" or tag == "offmeta" or tag == "cheap" or tag:find("^shop") then tag = "boot_upg" end
			end
			is_core = true
		elseif not (B.SUPPORT_AURA[name] and not greaves_planned) then
			-- Dead-end wrong-archetype T2 boots (e.g. Phase Boots 67.5% WR on caster Venomancer instead of Tranquils -> Boots of Bearing 85.4% WR):
			-- penalize instead of forcing mult=1.12 so we keep brown Boots for our actual T3 boot line!
			local has_t3_boot_plan = (v and games >= 40 and B.best_t3_boot_wr(v) ~= nil)
				or B.plan_index("item_dc_boots_of_bearing") ~= nil
				or B.plan_index("item_treads_of_ermacor") ~= nil
				or B.plan_index("item_dc_force_boots") ~= nil
				or B.plan_index("item_berserkers_sabatons") ~= nil
				or B.plan_index("item_slippers_of_the_abyss") ~= nil
			if parent == nil and has_t3_boot_plan then
				mult = math.min(mult, 0.62)
				tag = "wrong_boot"
				is_core = false
			elseif mult < 1.12 then
				mult = 1.12
				if tag == "offmeta" or tag == "cheap" or tag == "neutral" then tag = "boot_upg" end
			end
		end
	elseif d and d.boots and (is_upgrade or (is_boot_parent and pdepth == 1)) and best_boot_c >= 900 and c >= best_boot_c + 1000 then
		local ok_t3 = not (name == "item_guardian_greaves" and ((prof and prof.attacker) or not greaves_planned))
		if ok_t3 and mult < 1.32 then
			mult = 1.32
			tag = "boot_t3"
			is_core = true
		end
	elseif pair_parent and not raw_comp and (free_slots or 0) >= 1 and mult < 1.26 then
		mult = 1.26
		tag = "pair->" .. pair_parent:gsub("^item_", "")
		is_core = true
	end

	-- Compare T3 boot candidates by real replay WR (e.g. Boots of Bearing 85.4% vs Guardian Greaves 73.5% on Venomancer)
	if d and d.boots and c >= 2400 and v and games >= 40 then
		local top_bwr, top_bnm = B.best_t3_boot_wr(v)
		local my_bit = B.item_stat(v, name)
		if top_bwr and top_bnm and not B.same_item(name, top_bnm) and my_bit and (my_bit.n or 0) >= 20 and my_bit.wr then
			local gap = top_bwr - my_bit.wr
			if gap >= 0.05 then
				mult = mult * (gap >= 0.10 and 0.72 or 0.80)
				tag = tag .. "+weak_boot"
				is_core = false
			end
		end
	end

	-- Encourage completing already-owned substantial components (e.g. Soul Booster -> Octarine Core,
	-- Sange -> Kaya & Sange, Aether Lens -> Ethereal Blade / Force Boots) when stats fit the hero.
	-- Skip low-WR trap / absent offmeta endgame items so we never finish Gleipnir/Radiance traps!
	if is_upgrade and (consumed_max_c or 0) >= 1000 and not raw_comp and not B.EARLY_JUNK[name] and c >= 2200
		and not tag:find("^trap") and tag ~= "offmeta_end" then
		local fit = (not base_worth) or c <= 0 or (base_worth >= c * 0.68)
		if fit then
			local floor_m = (c >= 4000 and (consumed_max_c or 0) >= 2000) and 1.10 or 1.00
			if mult < floor_m then
				mult = floor_m
				if tag == "offmeta" or tag == "neutral" or tag:find("^shop") then
					tag = floor_m >= 1.10 and "upg_finish" or "upg_part"
				end
			end
		end
	end

	-- Hard cap dead-end early junk unless it directly builds into a core item
	if B.EARLY_JUNK[name] and not parent and not (v and v.path and v.path[name]) then
		mult = math.min(mult, 0.45)
		tag = tag .. "+junk"
		is_core = false
	end
	-- Never clog inventory with lone non-core raw components
	if raw_comp and not parent then
		mult = math.min(mult, 0.45)
		tag = tag .. "+raw"
		is_core = false
	end
	-- Keep BKB viable on heroes whose plan lists it
	if name == "item_black_king_bar" and pidx then
		mult = math.max(mult, 1.05)
	end
	-- Penalize pure support / aura items (Mekansm, Pavise, Solar Crest, Vladmir, Pipe, Glimmer,
	-- Crimson Guard, Vanguard, Force Staff, Buckler, Headdress, Atos, Guardian Greaves, etc.)
	-- unless explicitly core in this hero's dc-build-brain build_path (>=30% winners) or a direct
	-- component of a NON-support target item (e.g. Drum -> Boots of Bearing on casters).
	if B.SUPPORT_AURA[name] then
		local in_replay_core = v and v.path and B.path_step(v, name) ~= nil
		local is_part_of_core = parent ~= nil and pdepth == 1 and (
			(v and v.path and B.path_step(v, parent) ~= nil)
			or (not B.SUPPORT_AURA[parent] and not (prof and prof.attacker))
		)
		local greaves_upg_ok = (name == "item_guardian_greaves") and is_upgrade and greaves_planned and not (prof and prof.attacker)
		if not in_replay_core and not is_part_of_core and not greaves_upg_ok then
			local pen = (prof and prof.attacker) and 0.45 or 0.62
			mult = mult * pen
			is_core = false
			tag = tag .. "+supp"
		end
	end
	-- Survivability / HP preference (opt-in via menu; never pushes pure support auras)
	local favor_surv = ui.survivability ~= nil and ui.survivability:Get() == true
	if favor_surv and B.SURVIVAL[name] and mult >= 0.90 then
		local owned_n = 0
		for _, cnt in pairs(counts or {}) do owned_n = owned_n + cnt end
		if (surv_owned or 0) == 0 and owned_n >= 1 then
			mult = mult * 1.09
		elseif (surv_owned or 0) == 1 then
			mult = mult * 1.04
		end
	end
	-- Team synergy (co-op only; no-op in solo): dedup non-stacking auras, boost a missing
	-- high-impact aura on Diff 3+, EHP checkpoint and run-souvenir synergy.
	if B.team_aura_adjust then mult, tag, is_core = B.team_aura_adjust(name, mult, tag, is_core, parent, prof, counts) end
	if B.ehp_survival_boost then mult, tag = B.ehp_survival_boost(name, mult, tag, surv_owned) end
	if B.run_synergy_mult then mult = B.run_synergy_mult(name, mult) end
	return mult, tag, is_core
end

---@return number? worth, number? stats, number? effect  clamped base gold value this hero gets out of the item
--#region Team synergy
B.TEAM = __require("assets.team")

B.TEAM_AURAS = {
	item_pipe = {dup = 0.55, need_role = "SUPPORT_HEAL", also_role = "TANK_AURA", core_diff3 = true},
	item_crimson_guard = {dup = 0.55, need_role = "TANK_AURA", also_role = "SUPPORT_HEAL", core_diff3 = true},
	item_vladmir = {dup = 0.56, need_role = "SUPPORT_HEAL", also_role = "TANK_AURA", core_diff3 = true},
	item_guardian_greaves = {dup = 0.58, need_role = "SUPPORT_HEAL", core_diff3 = true, boots = true},
	item_assault = {dup = 0.62, need_role = "TANK_AURA", core_diff3 = true},
	item_shivas_guard = {dup = 0.66},
	item_veil_of_discord = {dup = 0.60, part_exempt = "item_bloodstone"},
	item_desolator = {dup = 0.64},
	item_ristuls_devotion = {dup = 0.64},
	item_boots_of_bearing = {dup = 0.62, family = "bearing"},
	item_dc_boots_of_bearing = {dup = 0.62, family = "bearing"},
	item_wraith_pact = {dup = 0.56, need_role = "SUPPORT_HEAL"},
}

B.SYNERGY_ITEMS = {
	spell = {
		item_octarine_core = true, item_kaya_and_sange = true, item_yasha_and_kaya = true,
		item_dc_trident = true, item_bloodstone = true, item_shivas_guard = true,
		item_ethereal_blade = true, item_refresher = true, item_ultimate_scepter = true,
		item_crellas_crozier = true, item_parasma = true, item_dagon_5 = true,
		item_dagon_4 = true, item_dagon_3 = true, item_veil_of_discord = true,
	},
	phys = {
		item_greater_crit = true, item_satanic = true, item_butterfly = true,
		item_mjollnir = true, item_bloodthorn = true, item_monkey_king_bar = true,
		item_skadi = true, item_assault = true, item_desolator = true,
		item_nullifier = true, item_silver_edge = true, item_berserkers_sabatons = true,
		item_treads_of_ermacor = true, item_slippers_of_the_abyss = true, item_swift_blink = true,
	},
	tank = {
		item_heart = true, item_shivas_guard = true, item_crimson_guard = true,
		item_pipe = true, item_eternal_shroud = true, item_blade_mail = true,
		item_assault = true, item_satanic = true, item_bloodstone = true,
		item_dc_giants_ring = true, item_ristuls_devotion = true, item_black_king_bar = true,
	},
	summon = {
		item_vladmir = true, item_assault = true, item_boots_of_bearing = true,
		item_dc_boots_of_bearing = true, item_octarine_core = true, item_refresher = true,
		item_conjurers_catalyst = true, item_dc_conjurers_catalyst = true,
		item_necronomicon_4 = true, item_necronomicon_3 = true, item_dc_ofrenda = true,
	},
}

function B.match_difficulty()
	return tonumber(STATS and STATS.read_difficulty and STATS.read_difficulty()) or 1
end

-- Scan teammates' inventories (0..8) for non-stacking auras (cached 1.0s).
function B.scan_ally_auras()
	local t = os.clock()
	local c = B._ally_aura_c
	if c and t < c.until_t then return c.has, c.team_size end
	local hero = Heroes.GetLocal()
	local has_map, team_sz = {}, 1
	if hero and Entity.IsEntity(hero) then
		local my_team = Entity.GetTeamNum(hero)
		local ok_h, all_h = pcall(Heroes.GetAll)
		if ok_h and type(all_h) == "table" then
			for hi = 1, #all_h do
				local h = all_h[hi]
				if h and h ~= hero and Entity.IsEntity(h) and not NPC.IsIllusion(h) and Entity.GetTeamNum(h) == my_team then
					team_sz = team_sz + 1
					for slot = 0, 8 do
						local it = NPC.GetItemByIndex(h, slot)
						if it and (not Entity.IsAbility or (pcall(Entity.IsAbility, it) and Entity.IsAbility(it))) then
							local ok_n, inm = pcall(Ability.GetName, it)
							if ok_n and type(inm) == "string" and inm ~= "" then
								has_map[inm] = (has_map[inm] or 0) + 1
								local spec = B.TEAM_AURAS[inm]
								if spec and spec.family == "bearing" then
									has_map["item_boots_of_bearing"] = (has_map["item_boots_of_bearing"] or 0) + 1
									has_map["item_dc_boots_of_bearing"] = (has_map["item_dc_boots_of_bearing"] or 0) + 1
								elseif inm == "item_mekansm" then
									has_map["item_guardian_greaves"] = (has_map["item_guardian_greaves"] or 0) + 1
								end
							end
						end
					end
				end
			end
		end
	end
	B._ally_aura_c = {until_t = t + 1.0, has = has_map, team_size = team_sz}
	return has_map, team_sz
end

-- True when THIS hero is the designated Diff 3+ carrier for a missing team aura.
function B.team_aura_wanted(name, prof, counts)
	local spec = B.TEAM_AURAS[name]
	if not (spec and spec.core_diff3) then return false end
	if B.match_difficulty() < 3 then return false end
	local hero = Heroes.GetLocal()
	if not hero then return false end
	local ally_has, team_sz = B.scan_ally_auras()
	if team_sz < 2 or ally_has[name] or B.same_count(counts, name) > 0 then return false end
	if spec.boots then
		if prof and prof.attacker then return false end
		local branch = B.owned_boot_branch(counts)
		if branch and branch ~= "greaves" then return false end
	end
	if name == "item_assault" and prof and not prof.attacker and NPC.IsRanged(hero) then return false end
	local my_role, _, by_role = B.TEAM.roles(hero)
	if my_role == spec.need_role then return true end
	if spec.also_role and my_role == spec.also_role and not by_role[spec.need_role] then return true end
	return false
end

function B.team_aura_adjust(name, mult, tag, is_core, parent, prof, counts)
	local spec = B.TEAM_AURAS[name]
	if not spec then return mult, tag, is_core end
	local ally_has, team_sz = B.scan_ally_auras()
	if team_sz < 2 then return mult, tag, is_core end
	if ally_has[name] then
		if spec.part_exempt and parent == spec.part_exempt then return mult, tag, is_core end
		return mult * spec.dup, tag .. "+ally_dup", false
	end
	if B.team_aura_wanted(name, prof, counts) then
		local boosted = math.min(1.75, math.max(mult, 1.04) + 0.40)
		return boosted, tag .. "+team_aura", true
	end
	return mult, tag, is_core
end

-- Dynamic run vector from collected souvenirs (hero modifiers) + inserted augments (cached 1.5s).
function B.run_vector()
	local t = os.clock()
	local c = B._run_vec_c
	if c and t < c.until_t then return c.vec end
	local vec = {spell = 0, phys = 0, tank = 0, summon = 0}
	local hero = Heroes.GetLocal()
	if hero and Entity.IsEntity(hero) then
		local function classify_text(s)
			if not s or s == "" then return end
			local ls = s:lower()
			if ls:find("spell", 1, true) or ls:find("magic", 1, true) or ls:find("cooldown", 1, true)
				or ls:find("cdr", 1, true) or ls:find("cast_range", 1, true) or ls:find("aoe", 1, true)
				or ls:find("mana", 1, true) or ls:find("arcane", 1, true) or ls:find("octarine", 1, true)
				or ls:find("kaya", 1, true) or ls:find("int", 1, true) then
				vec.spell = vec.spell + 1
			end
			if ls:find("attack", 1, true) or ls:find("crit", 1, true) or ls:find("cleave", 1, true)
				or ls:find("damage", 1, true) or ls:find("lifesteal", 1, true) or ls:find("agi", 1, true)
				or ls:find("physical", 1, true) or ls:find("flak", 1, true) or ls:find("marksman", 1, true) then
				vec.phys = vec.phys + 1
			end
			if ls:find("armor", 1, true) or ls:find("health", 1, true) or ls:find("hp_", 1, true)
				or ls:find("reflect", 1, true) or ls:find("shield", 1, true) or ls:find("resist", 1, true)
				or ls:find("regen", 1, true) or ls:find("tank", 1, true) or ls:find("block", 1, true)
				or ls:find("counter_helix", 1, true) or ls:find("berserkers_call", 1, true) then
				vec.tank = vec.tank + 1
			end
			if ls:find("ward", 1, true) or ls:find("summon", 1, true) or ls:find("totem", 1, true)
				or ls:find("illusion", 1, true) or ls:find("clone", 1, true) or ls:find("golem", 1, true)
				or ls:find("forge_spirit", 1, true) or ls:find("plague_ward", 1, true) or ls:find("eidolon", 1, true) then
				vec.summon = vec.summon + 1
			end
		end
		local mods = NPC.GetModifiers(hero)
		if type(mods) == "table" then
			for mi = 1, #mods do
				local m = mods[mi]
				local mn = (Modifier.GetName(m) or ""):lower()
				if mn:find("relic", 1, true) or mn:find("souvenir", 1, true) or mn:find("dark_carnival_buff", 1, true) then
					classify_text(mn)
				end
			end
		end
		local hk = hero_key():lower()
		local hp_pref = hk ~= "" and ("item_dark_carnival_affix_" .. hk .. "_") or nil
		for _, nm in pairs(affix_set()) do
			if (hp_pref and nm:sub(1, #hp_pref) == hp_pref) or nm:find("^item_dark_carnival_affix_item_") then
				classify_text(nm)
			end
		end
	end
	B._run_vec_c = {until_t = t + 1.5, vec = vec}
	return vec
end

function B.run_synergy_mult(name, mult)
	if not name or mult < 0.90 then return mult end
	local vec = B.run_vector()
	local best_k, best_v = nil, 1
	for k, v in pairs(vec) do
		if v > best_v then best_k, best_v = k, v end
	end
	if not best_k or best_v < 2 then return mult end
	local tbl = B.SYNERGY_ITEMS[best_k]
	if tbl and tbl[name] then
		local bonus = math.min(0.14, 0.04 + (best_v - 2) * 0.025)
		return mult * (1 + bonus)
	end
	return mult
end

-- Diff 3+ EHP checkpoint: require at least one real survival/sustain slot by round 4-5.
function B.ehp_survival_boost(name, mult, tag, surv_owned)
	if not name or not B.SURVIVAL[name] or mult < 0.85 then return mult, tag end
	if (surv_owned or 0) > 0 then return mult, tag end
	if B.match_difficulty() < 3 then return mult, tag end
	local rnd = B.current_round and B.current_round() or 0
	if rnd >= 4 then return mult + 0.30, tag .. "+ehp_chk" end
	return mult, tag
end
--#endregion

local function item_worth(item, prof, copies, fallback_cost)
	if not item or B.NEVER_BUY[item] then return 0, 0, 0 end
	local data = ITEM_DATA[item]
	if not data then return nil end
	local c = B.item_cost(item, fallback_cost)
	if c <= 0 then return 0, 0, 0 end
	local stats, raw = 0, 0
	for kind, n in pairs(data.s or {}) do
		local g = (GOLD_PER[kind] or 0) * n
		raw = raw + g
		stats = stats + g * (prof.w[kind] or 0.8)
	end
	-- Clamp auto-parsed stat spikes (e.g. minotaur horn ms=925, quiver dmg=291, null=2.21x, tranquil=3.26x)
	local max_raw = c * 1.20
	if raw > max_raw and raw > 0 then
		stats = stats * (max_raw / raw)
		raw = max_raw
	end
	-- what the item charges beyond its stats pays for its active or passive
	local effect = math.max(0, c - raw) * (prof.effect[data.e or "n"] or 1)
	if data.mob then effect = effect * 1.15 end
	-- a second copy keeps its stats, but unique passives and actives don't stack
	if copies and copies > 0 then effect = effect * 0.15 end
	local total = B.clamp(stats + effect, c * 0.50, c * 1.15)
	-- Training Scope (Sniper only): Aghanim's Scepter also upgrades Assassinate, so it is
	-- worth much more than its raw stats for this build.
	if training_scope_owned() then
		if item == "item_ultimate_scepter" then
			total = total * 1.35 + 900
		elseif item == "item_ultimate_scepter_2" then
			total = total * 1.18 + 500
		elseif item == "item_ultimate_scepter_roshan" then
			total = total * 1.12 + 350
		end
	end
	return total, stats, effect
end

-- Long-term value of keeping an equipped item (for augment socketing & backpack swaps)
function B.keep_score(name, prof, v, aug)
	if not name or B.NEVER_BUY[name] then return 0 end
	local c = B.item_cost(name, 1500)
	local bw, st, ef = item_worth(name, prof, 0, c)
	local score = bw or c
	local parent = B.core_part_of(name, v, nil)
	if v and v.path and v.path[name] then
		score = score * (1.45 + 0.3 * math.min(v.path[name].share or 0.3, 0.85))
	elseif B.EARLY_JUNK[name] or B.is_raw_component(name) then
		score = score * 0.35
	elseif B.SEMI_COMPONENTS[name] then
		score = score * 0.55
	elseif parent then
		-- intermediate item that upgrades into core keeps its sockets
		score = score * 1.15
	elseif name == "item_boots" then
		-- every hero starts with brown boots, and upgrading them (Arcane/Tranquil/Phase/Treads/Bearing) preserves sockets
		score = score * 1.08
	elseif B.plan_index(name) then
		score = score * 1.38
	end
	if aug then
		local id = aug.ability or ""
		if id:find("stat_bonus", 1, true) then
			score = score + (st or 0) * 0.8
		elseif id:find("active_bonus", 1, true) or id:find("extra_charge", 1, true) then
			local d = ITEM_DATA[name]
			if d and d.act then score = score + (ef or 0) * 0.7 + 1200 else score = score * 0.25 end
		elseif v and v.augments then
			local matched = STATS.match_augment(v, aug.ability, aug.lines or {})
			local arow = matched and v.augments[matched]
			if arow and arow.hosts then
				for hi, hname in ipairs(arow.hosts) do
					if hname == name then score = score + (4 - math.min(hi, 3)) * 900 break end
				end
			end
		end
	end
	-- Win-rate aware valuation (user report: "норм оценивание предметов" — the bot kept drafting Kaya/Phase-class
	-- mid winners off raw component cost while the cards it sees say otherwise). Blend toward live card WR:
	-- a +9 winrate card beats an equal-cost 60% one, mirrored/penalised on the downside. Bounded, no hard bans.
	local wr_row = v and v.shop and v.shop[name]
	if wr_row and type(wr_row.wr) == "number" and (wr_row.bought or 0) >= 50 then
		local wr = wr_row.wr
		score = score * math.max(0.78, math.min(1.45, 1 + (wr - 0.5) * 1.6))
	end
	-- Pick-rate blend (≈ 60:40 WR:PR): rows carry take_rate (bought/offered). Broadly-picked core outranks
	-- niche high-WR traps. Bounded 0.80..1.28; ignored on low sample.
	if wr_row and type(wr_row.take_rate) == "number" and (wr_row.offered or 0) >= 40 then
		local tr = math.max(0.0, math.min(0.95, wr_row.take_rate))
		score = score * (0.80 + math.min(tr / 0.35, 1.6) * 0.30)
	end
	return score
end

---@return number worth, boolean? main, boolean? top_scroll
function B.is_other_hero_ability(id)
	if not id or id == "" then return false end
	local short = strip_dc(id)
	if short:find("^item_") or short:find("^relic_") or short:find("^support") or short:find("^dark_carnival_") or short:find("^special_") then
		return false
	end
	local key = hero_key()
	if key and key ~= "" and short:sub(1, #key + 1) == key .. "_" then return false end
	for hk in pairs(HERO_PLAN) do
		if short:sub(1, #hk + 1) == hk .. "_" then return true end
	end
	return false
end

local function augment_worth(aug, host, prof, v, state)
	local rarity = aug.rarity or 1
	if rarity < 0 then
		local loss = 0
		for _, line in ipairs(aug.lines) do loss = loss + line_gold(line, prof) end
		aug.fit = "curse"
		return -math.max(loss, 240), false, false
	end
	local is_scroll = (host == nil and aug.scroll_price ~= nil and aug.scroll_price > 0)
	local tier_g = LEVEL_GOLD[rarity] or (rarity >= 8 and 2500 or 280)
	-- Never use shop surcharge (aug.premium) as intrinsic worth for item-attached augments:
	-- otherwise overpriced junk looks "valuable"! Compare real tier worth against offer price instead.
	local base = is_scroll and math.max(aug.scroll_price * 0.72, tier_g) or tier_g
	local id = aug.ability or ""
	local pct = 0
	for _, line in ipairs(aug.lines) do pct = math.max(pct, tonumber(line:match("(%d+)%%")) or 0) end

	-- Replay stats boost/penalty when dc-build-brain knows this augment (for BOTH scrolls AND item-attached augments!)
	local stat_mult, has_stat, top_scroll = 1.0, false, false
	if v and (v.scrolls or v.augments) and (aug.ability or #(aug.lines or {}) > 0) then
		local matched = STATS.match_augment(v, aug.ability, aug.lines or {})
		if not matched and id ~= "" then
			if id:find("stat_bonus", 1, true) and v.scrolls and v.scrolls.item_stat_bonus then matched = "item_stat_bonus"
			elseif id:find("active_bonus", 1, true) and v.scrolls and v.scrolls.item_active_bonus then matched = "item_active_bonus"
			elseif id:find("extra_charge", 1, true) and v.scrolls and v.scrolls.item_extra_charge then matched = "item_extra_charge"
			elseif id:find("support", 1, true) and v.scrolls and v.scrolls.support_all then matched = "support_all" end
		end
		local row = matched and v.scrolls and v.scrolls[matched]
		if row and (row.offered or 0) >= 12 and (row.bought or 0) >= 3 then
			has_stat = true
			local tr = row.take_rate or 0
			stat_mult = 0.62 + B.clamp(tr * 2.25, 0, 0.92)
			if row.wr and v.data and v.data.wr then
				local delta = (row.wr - v.data.wr) * (row.bought / (row.bought + 25))
				stat_mult = stat_mult + B.clamp(delta * 1.8, -0.18, 0.25)
			end
			if tr >= 0.30 and (not row.wr or row.wr >= (v.data.wr or 0.5) - 0.01) then top_scroll = true end
		elseif matched and v.augments and v.augments[matched] then
			local arow = v.augments[matched]
			if (arow.n or 0) >= 10 and arow.wr and v.data and v.data.wr then
				has_stat = true
				local delta = (arow.wr - v.data.wr) * (arow.n / (arow.n + 30))
				local rate = arow.rate or 0.15
				stat_mult = B.clamp(0.82 + rate * 1.15 + delta * 2.4, 0.58, 1.55)
				if rate >= 0.22 and arow.wr >= v.data.wr then top_scroll = true end
			end
		end
	end

	-- Item augments: evaluate against host, or for scrolls against our best equipped target
	if id:find("stat_bonus", 1, true) then
		local best_st = 0
		if host then
			local _, stats = item_worth(host, prof)
			best_st = stats or 0
		elseif state and state.equipped then
			for _, e in ipairs(state.equipped) do
				local _, st = item_worth(e.name, prof, 0, e.cost)
				if (st or 0) > best_st then best_st = st end
			end
			best_st = math.max(best_st, 1200)
		end
		local w = best_st * math.max(pct, 10) / 100
		if has_stat then
			w = is_scroll and math.max(w, base * stat_mult * 0.95) or (w * B.clamp(0.75 + 0.25 * stat_mult, 0.65, 1.30))
		end
		aug.fit = (pct >= 20 and best_st >= 1800) and "great" or (w >= 260 and "good" or "weak")
		return w, false, top_scroll and best_st >= 2400
	elseif id:find("active_bonus", 1, true) or id:find("extra_charge", 1, true) then
		local host_data = host and ITEM_DATA[host]
		local best_ef, has_act = 0, false
		if host then
			if not (host_data and host_data.act) then aug.fit = "bad"; return 0, false, false end
			local _, _, effect = item_worth(host, prof)
			best_ef, has_act = effect or 0, true
		elseif state and state.equipped then
			for _, e in ipairs(state.equipped) do
				local ed = ITEM_DATA[e.name]
				if ed and ed.act and e.cost >= 1800 then
					local _, _, ef = item_worth(e.name, prof, 0, e.cost)
					if (ef or 0) > best_ef then best_ef, has_act = ef, true end
				end
			end
		end
		if not has_act then aug.fit = "bad"; return is_scroll and base * 0.30 or 0, false, false end
		local share = id:find("extra_charge", 1, true) and 0.4 or (math.max(pct, 10) / 100)
		local w = best_ef * share
		if has_stat then
			w = is_scroll and math.max(w, base * stat_mult * 0.90) or (w * B.clamp(0.75 + 0.25 * stat_mult, 0.65, 1.30))
		end
		aug.fit = w >= 420 and "great" or (w >= 220 and "good" or "weak")
		return w, false, false
	elseif id:find("support", 1, true) then
		aug.fit = (has_stat and stat_mult >= 1.1) and "good" or "weak"
		return base * (has_stat and stat_mult * 0.78 or 0.48), false, false
	end

	-- Reject augments belonging to a different hero's ability
	if B.is_other_hero_ability(id) then
		aug.fit = "bad"
		return 0, false, false
	end

	local factor, main = ability_factor(id)
	-- With Training Scope, always treat its Assassinate affixes as top picks.
	local scope_affix = training_scope_owned()
		and (id:find("assassinate", 1, true) ~= nil or id:find("relic_training_scope", 1, true) ~= nil)
	local kinds = 0
	for _, line in ipairs(aug.lines) do
		local lf = line_factor(line)
		local up = upper(line)
		if prof and prof.attacker then
			if up:find("SPELL AMP", 1, true) or up:find("УСИЛЕН", 1, true) then lf = lf * 0.78 end
		elseif prof then
			if up:find("ATTACK SPEED", 1, true) or up:find("СКОРОСТЬ АТАК", 1, true) or up:find("CRIT", 1, true) or up:find("КРИТ", 1, true) then
				lf = lf * 0.72
			end
		end
		kinds = kinds + lf
	end
	kinds = #aug.lines > 0 and kinds / #aug.lines or 1

	local f = factor or (id:find("relic_", 1, true) and 1.05 or 0.78)
	local is_great = scope_affix or top_scroll or (main and kinds >= 1.12) or (has_stat and stat_mult >= 1.24 and kinds >= 0.90)
		or (factor ~= nil and factor >= 1.2 and kinds >= 1.25) or (rarity >= 4 and f >= 1.0 and kinds >= 1.05)
	if is_great then
		aug.fit = "great"
	elseif f >= 0.85 and kinds >= 0.82 and (not has_stat or stat_mult >= 0.85) then
		aug.fit = "good"
	else
		aug.fit = "weak"
	end

	if has_stat and is_scroll then
		local heur = B.clamp((factor or 0.95) * kinds, 0.72, 1.38)
		return base * stat_mult * (0.76 + 0.24 * heur), main, top_scroll or scope_affix
	end
	if is_scroll then
		local sc_base = math.max(aug.scroll_price * 0.64, tier_g)
		return sc_base * f * kinds, main, (main and kinds >= 1.25) or scope_affix
	end
	-- Item-attached augment: apply both ability/line fit AND dc-build-brain stat_mult!
	local fit_val = base * f * kinds
	if has_stat then
		local heur = B.clamp(f * kinds, 0.65, 1.45)
		fit_val = base * stat_mult * (0.68 + 0.32 * heur)
	end
	-- Slight bonus when attached free/discounted (-20% OFF) and fits our build well
	if (not aug.premium or aug.discounted) and is_great then
		fit_val = fit_val * 1.12
	end
	return fit_val, main, is_great
end

local function shard_worth()
	local hero = Heroes.GetLocal()
	if hero and NPC.HasModifier(hero, "modifier_item_aghanims_shard") then return 0, S.why_have_shard end
	local targets = SHARD_OF[hero_key()]
	if not targets then return 1400, nil end
	local factor, best = 0.8, targets[1]
	for _, ability in ipairs(targets) do
		local f = ability_factor(hero_key() .. "_" .. ability)
		if f and f > factor then factor, best = f, ability end
	end
	return 1400 * factor, title_case((best:gsub("_", " "))), hero_key() .. "_" .. best
end

-- Equipped (0..5) and backpack (6..8) slots and their build-adjusted worth
-- Consumables / non-equipment items excluded from the max-items cap (default 7 across slots 0..8)
B.CAP_EXEMPT = {
	item_dark_carnival_health_potion = true,
	item_dark_carnival_mana_potion = true,
	item_dark_carnival_goblins_greed_bag_of_gold = true,
	item_dark_carnival_fragile_egg = true,
	item_dark_carnival_socket_tool_upgrade = true,
	item_dark_carnival_socket_tool_duplicate = true,
	item_dark_carnival_socket_tool_extract = true,
	item_dark_carnival_aghanims_tome = true,
	item_dark_carnival_tome_of_aghanim = true,
	item_aghanims_shard = true,
	item_tango = true,
	item_tango_single = true,
	item_flask = true,
	item_clarity = true,
	item_enchanted_mango = true,
	item_faerie_fire = true,
	item_greater_faerie_fire = true,
	item_cheese = true,
	item_block_of_cheese = true,
	item_royale_with_cheese = true,
	item_aegis = true,
	item_refresher_shard = true,
	item_tpscroll = true,
	item_bottle = true,
	item_blood_grenade = true,
	item_dust = true,
	item_smoke_of_deceit = true,
	item_ward_observer = true,
	item_ward_sentry = true,
	item_ward_dispenser = true,
	item_famango = true,
	item_great_famango = true,
	item_greater_famango = true,
	item_madstone_bundle = true,
	item_furion_gold_bag = true,
	item_halloween_candy_corn = true,
}

function B.current_round()
	local sh = __require("assets.shared")
	if sh and type(sh.round_num) == "number" and sh.round_num > 0 then
		return sh.round_num
	end
	local t = os.clock()
	if not (B._gm and Entities.Contains(B._gm)) and t >= (B._gm_scan or 0) then
		B._gm_scan = t + 4
		B._gm, B._plan_pref_hk, B._plan_prefs = nil, nil, nil
		for _, e in pairs(__require("assets.fight").entities()) do
			if Entity.GetClassName(e) == "CDOTA_DarkCarnival_GameMode" then B._gm = e break end
		end
	end
	local r = (B._gm and Entities.Contains(B._gm)) and Entity.GetField(B._gm, "m_nCurrentRoundNumber") or nil
	return type(r) == "number" and r or 0
end

-- Round 13+ backstage is the final shop before Cogliacci (rounds 14-15): NEVER hoard gold for a next shop!
function B.is_final_shop()
	return B.current_round() >= 13
end

function B.is_late_shop()
	return B.current_round() >= 10
end

function B.max_items_cap()
	-- Fixed 6-item build cap: collect 6 active items -> upgrade all 6 -> buy affixes/scrolls when nothing left to upgrade.
	return 6
end

function B.is_cap_item(name, item_ent)
	if not name or name == "" then return false end
	if B.CAP_EXEMPT[name] then return false end
	if name:find("^item_dark_carnival_relic_")
		or name:find("^item_dark_carnival_affix_")
		or name:find("^item_dark_carnival_souvenir_")
		or name:find("^item_dark_carnival_enchantment")
		or name:find("^item_dark_carnival_.*scroll")
		or name:find("^item_dc_.*scroll")
		or name:find("^item_dark_carnival_.*potion")
		or name:find("^item_dark_carnival_.*socket_tool")
		or name:find("^item_dark_carnival_.*tome")
		or name:find("^item_dc_.*tome")
		or name:find("^item_tome_")
		or name:find("^item_tier%d+_token")
		or name:find("^item_recipe_") then
		return false
	end
	if item_ent then
		local ok_r, is_rec = pcall(Item.IsRecipe, item_ent)
		if ok_r and is_rec then return false end
	end
	return true
end

function B.owned_cap_count(state)
	if state and state.cap_items ~= nil then return state.cap_items end
	local hero = Heroes.GetLocal()
	if not hero then return 0 end
	local n = 0
	-- Build cap = the 6 ACTIVE (equipped) slots only; backpack/stash never counts toward it
	-- (user report: 5 main items + backpack clutter showed as 6/6 and the 6th slot never got bought).
	for slot = 0, 5 do
		local it = NPC.GetItemByIndex(hero, slot)
		if it and B.is_cap_item(Ability.GetName(it), it) then
			n = n + 1
		end
	end
	return n
end

-- Check whether any currently owned cap item still has a worthwhile direct upgrade in ITEM_DATA.
-- Returns (has_upgrade: boolean, count: integer).
function B.has_pending_upgrades(state, v)
	local counts = state and state.counts
	if not counts then return false, 0 end
	local bwr = (v and v.data and v.data.wr) or 0.5
	local upg_cnt = 0
	local owned_any_parent = false
	for owned, cnt in pairs(counts) do
		if cnt > 0 and B.is_cap_item(owned) then
			local oc = B.item_cost(owned, 0)
			local od = ITEM_DATA[owned]
			local is_boot = od and od.boots == true
			local is_raw_or_semi = B.is_raw_component(owned) or (B.SEMI_COMPONENTS and B.SEMI_COMPONENTS[owned] == true)
			local found_upg = false
			for parent, pd in pairs(ITEM_DATA) do
				if parent ~= owned and pd and pd.parts and #pd.parts > 0
					and not B.NEVER_BUY[parent] and not B.EARLY_JUNK[parent]
					and not (B.REMOVED_742 and B.REMOVED_742[parent])
					and not (parent == "item_trident" and ITEM_DATA.item_dc_trident) then
					local pc = B.item_cost(parent, 0)
					if pc > oc + 250 then
						local boot_br = B.owned_boot_branch(counts)
						local boot_conflict = pd.boots == true and boot_br ~= nil and B.is_wrong_boot_sibling(owned, boot_br, counts)
						local uses_owned = false
						if not boot_conflict then
							for _, part in ipairs(pd.parts) do
								if B.same_item(part, owned) then uses_owned = true; break end
							end
						end
						if uses_owned then
							owned_any_parent = true
							local in_path = v and v.path and B.path_step(v, parent) ~= nil
							local in_smart = v and v.smart_core and B.smart_step(v, parent) ~= nil
							local in_plan = B.plan_index(parent) ~= nil
							local it = v and B.item_stat(v, parent)
							local solid_stat = it and (it.n or 0) >= 20 and (it.rate or 0) >= 0.08
								and (it.wr or 0) >= bwr - 0.025
							local boot_upg = is_boot and pd.boots == true and pc >= 2400
							-- Raw/semi parts or mid-tier items (<2600g) always count as upgradeable if a real parent exists
							if in_path or in_smart or in_plan or solid_stat or boot_upg or (is_raw_or_semi and pc >= 2000) or (oc < 2400 and pc >= 3400) then
								found_upg = true
								break
							end
						end
					end
				end
			end
			if found_upg then upg_cnt = upg_cnt + 1 end
		end
	end
	-- Fallback: replay stats miss many custom-mode items, which dumped a perfectly upgradeable
	-- loadout straight into "affixes" phase and the item line froze (user report: items never upgraded).
	-- Any owned item that feeds ANY sane parent recipe still counts as "upgrades pending".
	if upg_cnt == 0 and owned_any_parent then return true, 1 end
	return upg_cnt > 0, upg_cnt
end

-- 3-phase shopping progression with fixed 6-item limit:
--   "build"   : < 6 items  -> fill 6 strong core slots first
--   "upgrade" : >= 6 items and upgrades remain -> upgrade/combine the 6 owned items (hold back scrolls unless rich)
--   "affixes" : >= 6 items and all 6 are maxed -> spend gold freely on affixes/scrolls, lives, and rerolls for affixes
function B.build_phase(state, v)
	local cur = B.owned_cap_count(state)
	if cur < B.max_items_cap() then return "build", 0 end
	local has_upg, upg_cnt = B.has_pending_upgrades(state, v)
	if has_upg then return "upgrade", upg_cnt end
	return "affixes", 0
end

-- Match owned inventory/backpack components against an offer even if Panorama didn't style a backpack row as OwnedItem
function B.effective_owned_parts(offer, counts)
	local row_n = 0
	local inv_n = 0
	local rem = {}
	if counts then
		for k, v in pairs(counts) do if v > 0 then rem[k] = v end end
	end
	for _, pt in ipairs((offer and offer.parts) or {}) do
		if pt.owned then row_n = row_n + 1 end
		if pt.item and not pt.recipe and counts then
			for oname, cnt in pairs(rem) do
				if cnt > 0 and B.same_item(oname, pt.item) then
					rem[oname] = cnt - 1
					inv_n = inv_n + 1
					break
				end
			end
		end
	end
	return math.max(row_n, inv_n)
end

-- Enforce 6-item limit while NEVER blocking upgrades of already-owned items:
--   * Direct upgrades consuming >= 1 owned item are ALWAYS permitted (count stays <= 6 or shrinks).
--   * Instant auto-combining sibling components (0 recipe, e.g. Soul Booster when holding Veil of Discord -> Bloodstone,
--     or Sange when holding Kaya -> Kaya & Sange) are ALWAYS permitted even at 6/6 (item count does NOT grow!).
--   * Final sibling component of a recipe-gated upgrade (e.g. Mekansm when holding Arcane Boots -> Greaves,
--     Tiara when holding Soul Booster -> Octarine Core) may temporarily stage in 1 free backpack slot at 6/6 (`cur == cap`).
--   * All brand-new unrelated standalone items remain STRICTLY forbidden at >= 6 items!
--   * Filling the 6th slot (5 -> 6) allows any solid full item (core, pair component, boots, pinned card, or full cost >= 1800g).
-- Reverse lookup: component item -> list of uncollected target relics it directly crafts into.
-- Used when "Farm Relics" is enabled so crafting ingredients of missing relics are also prioritized!
-- Pre-built reverse index: component item -> list of Dark Carnival relics that use it.
-- Avoids scanning all 47 relics + calling NPC.GetItemByIndex 9x per relic inside plan_shop() (which caused 0-2 FPS spikes!).
local function get_relic_part_map()
	local n = 0
	for _ in pairs(ACH.RELIC_ITEMS or {}) do n = n + 1 end
	if B._relic_part_map and B._relic_part_map_n == n then return B._relic_part_map end
	local map = {}
	for relic in pairs(ACH.RELIC_ITEMS or {}) do
		local rd = ITEM_DATA[relic]
		if rd and type(rd.parts) == "table" then
			local seen_p = {}
			for _, p in ipairs(rd.parts) do
				if not p:find("^item_recipe_") and not seen_p[p] then
					seen_p[p] = true
					local lst = map[p]
					if not lst then lst = {}; map[p] = lst end
					lst[#lst + 1] = relic
				end
			end
		end
	end
	B._relic_part_map = map
	B._relic_part_map_n = n
	return map
end

function B.target_relic_part(item, counts)
	if not (ACH and ACH.relic_mode and ACH.relic_mode() and item) then return nil, 0, 0 end
	if item:find("^item_recipe_") or B.NEVER_BUY[item] then return nil, 0, 0 end
	local rmap = get_relic_part_map()
	local rel_list = rmap[item]
	if not rel_list then
		-- Also check canonical equivalent if item is a DC variant (e.g. item_dc_tranquil_boots)
		local alt = item:find("^item_dc_") and ("item_" .. item:sub(9)) or nil
		rel_list = alt and rmap[alt] or nil
		if not rel_list then return nil, 0, 0 end
	end
	local best_relic, best_sib, best_tot = nil, -1, 99
	for _, relic in ipairs(rel_list) do
		local owned_rel = counts and (B.same_count(counts, relic) > 0) or (B.count_owned(relic) > 0)
		if ACH.is_target_relic(relic) and not owned_rel then
			local rd = ITEM_DATA[relic]
			if rd and type(rd.parts) == "table" then
				local need_this, sib_owned, non_rec = 0, 0, 0
				for _, p in ipairs(rd.parts) do
					if not p:find("^item_recipe_") then
						non_rec = non_rec + 1
						if B.same_item(p, item) then
							need_this = need_this + 1
						elseif counts and B.same_count(counts, p) > 0 then
							sib_owned = sib_owned + 1
						end
					end
				end
				if need_this > 0 then
					local have_this = counts and B.same_count(counts, item) or B.count_owned(item)
					if have_this < need_this then
						local ic = B.item_cost(item, 0)
						if ic >= 600 or item:find("^item_dc_") or sib_owned > 0 then
							if sib_owned > best_sib or (sib_owned == best_sib and non_rec < best_tot) then
								best_relic, best_sib, best_tot = relic, sib_owned, non_rec
							end
						end
					end
				end
			end
		end
	end
	return best_relic, math.max(0, best_sib), best_tot
end

function B.cap_allows(item, consumed_n, state, is_core, cost, has_pair, is_pinned, view)
	if not B.is_cap_item(item) then return true end
	local bp_free = (state and state.bp_free) or 0
	-- Achievement Relic / Relic-component bypass: allow owning uncollected relics (even in backpack!)
	if ACH.is_target_relic(item) and B.count_owned(item) == 0 then
		if (state and (state.free or 0) > 0) or bp_free >= 1 or (B.is_final_shop and B.is_final_shop()) then
			return true
		end
	end
	local cap = B.max_items_cap()
	local cur = B.owned_cap_count(state)
	local cn = consumed_n or 0
	if cn >= 1 then return true end
	local rp_relic, rp_sib = B.target_relic_part(item, state and state.counts)
	if rp_relic and (cur < cap or (bp_free >= 1 and (rp_sib > 0 or item:find("^item_dc_") ~= nil))) then
		return true
	end
	if cur >= cap then
		local pair_p, auto_comb, _, miss_other = B.pair_upgrade_info(item, state and state.counts, view)
		-- Instant auto-combine (0 extra slots after purchase, e.g. Yasha + Kaya -> Y&K, Veil + Soul Booster -> Bloodstone!)
		if auto_comb then return true end
		-- At 6/6 (or transient 7/6 while staging a pair) with a free backpack slot, permit 1 final sibling component.
		-- A guided build component that is ONE piece away from combining (e.g. Dragon Lance -> Hydra's Breath with
		-- Specialists Array already owned) earns a backpack slot too: it progresses a guided recipe rather than hoarding.
		if cur <= cap and bp_free >= 1 and ((pair_p ~= nil and (miss_other or 0) <= 1) or has_pair) then
			return true
		end
		return false
	end
	if cur == cap - 1 then
		local d = ITEM_DATA[item]
		local full_c = B.item_cost(item, cost)
		if is_core or has_pair or is_pinned or (full_c or 0) >= 1800 or (cost or 0) >= 1800 or (d and d.boots) then
			return true
		end
		return false
	end
	return true
end

local function inventory_state(prof, v)
	local hero = Heroes.GetLocal()
	local state = {equipped = {}, backpack = {}, counts = {}, free = 6, bp_free = 3, surv_owned = 0, real_items = 0, cap_items = 0, empty_sockets = 0}
	if not hero then return state end
	-- Pass 1: count all owned items in 0..8 first
	local raw_slots = {}
	for slot = 0, 8 do
		local item = NPC.GetItemByIndex(hero, slot)
		if item then
			local name = Ability.GetName(item)
			local ok_c, ic = pcall(Item.GetCost, item)
			local c = B.item_cost(name, (ok_c and tonumber(ic)) or 1500)
			raw_slots[#raw_slots + 1] = {slot = slot, name = name, cost = c, item = item}
			state.counts[name] = (state.counts[name] or 0) + 1
			if B.is_cap_item(name, item) and slot <= 5 then
				state.cap_items = state.cap_items + 1
			end
			if slot <= 5 and B.SURVIVAL[name] and c >= 1400 then
				state.surv_owned = state.surv_owned + 1
			end
			if slot <= 5 and c >= 1200 and not B.EARLY_JUNK[name] and not B.is_raw_component(name) then
				state.real_items = state.real_items + 1
			end
		end
	end
	-- Count free augment sockets on active equipped items (slots 0..5) so late-game scrolls are scored properly
	local gview = B.read_grid and B.read_grid(true) or nil
	if gview and gview.cells then
		for _, cell in ipairs(gview.cells) do
			if (cell.slot or 9) <= 5 then
				for _, sock in ipairs(cell.sockets or {}) do
					if sock.empty then state.empty_sockets = state.empty_sockets + 1 end
				end
			end
		end
	end
	-- Pass 2: compute worth on the same scale as shop offers
	local seen = {}
	for _, r in ipairs(raw_slots) do
		local name = r.name
		local copies = seen[name] or 0
		seen[name] = copies + 1
		local bw = item_worth(name, prof, copies, r.cost) or math.max(r.cost, 1500)
		-- pass counts minus this slot so our own item isn't scored as a "copy"
		local tmp_cnt = state.counts[name]
		state.counts[name] = copies
		local mult = B.build_mult(name, v, state.counts, 6, state.surv_owned, prof, r.cost)
		state.counts[name] = tmp_cnt
		local d = ITEM_DATA[name]
		local entry = {
			slot = r.slot,
			name = name,
			cost = r.cost,
			base = bw,
			mult = mult,
			value = bw * math.max(mult, 0.35),
			boots = d and d.boots == true or false,
			survival = B.SURVIVAL[name] == true,
			raw = B.is_semi_component(name),
		}
		if r.slot <= 5 then
			state.equipped[#state.equipped + 1] = entry
		else
			state.backpack[#state.backpack + 1] = entry
		end
	end
	state.free = 6 - #state.equipped
	state.bp_free = 3 - #state.backpack
	return state
end

-- plan_shop simulates purchases by mutating the state it is given. Always hand it a copy so
-- the live inventory snapshot (auto_buy/manage_pins/can_reroll) is not corrupted by items
-- that were only planned but not bought yet (otherwise the inventory reads as a fake 6/6).
function B.sim_state_copy(state, money)
	state = state or {}
	local copy = {
		equipped = {}, backpack = {}, counts = {},
		free = state.free, bp_free = state.bp_free,
		surv_owned = state.surv_owned, real_items = state.real_items,
		cap_items = state.cap_items, empty_sockets = state.empty_sockets,
		money = money or state.money, moon_bought = state.moon_bought,
	}
	for i, e in ipairs(state.equipped or {}) do copy.equipped[i] = e end
	for i, e in ipairs(state.backpack or {}) do copy.backpack[i] = e end
	for k, n in pairs(state.counts or {}) do copy.counts[k] = n end
	return copy
end

local function slot_tax(free_after)
	if free_after >= 4 then return 120 end
	if free_after == 3 then return 260 end
	if free_after == 2 then return 440 end
	return 620
end

-- Build-aware gain of `item` minus consumed parts, slot tax, and replaced weak slot
local function slot_change(item, consumed, state, prof, v, fallback_cost, is_pinned, allow_assembly)
	local c = B.item_cost(item, fallback_cost)
	local bw = item_worth(item, prof, state.counts[item], c)
	-- Moon Shard is a slotless permanent buff: buy it into a free slot/backpack and consume it
	-- for the permanent attack speed. It must not be scored as a 7th equipped item, and it is
	-- allowed at any build stage (also from the Limited Time Offers panel).
	local moon_eat = item == "item_moon_shard" and prof and prof.attacker == true
		and (state.free + state.bp_free) > 0 and not state.moon_bought
	if moon_eat and not bw then bw = c * 0.90 end
	if not bw then
		-- Unknown custom mode item: only consider if replay stats show players buy it
		if v and ((v.path and v.path[item]) or (v.items and v.items[item])) and c > 0 then
			bw = c * 0.95
		else
			return -9999, 0, nil, {}, {}, nil, 0, "unknown", false
		end
	end
	-- Match consumed inventory items FIRST so build_mult sees true post-combine free slots
	-- and we don't double-count the inflated part-> upgrade potential we are realizing right now.
	local used_eq, used_bp, lost, main_freed, bp_freed, used_n = {}, {}, 0, 0, 0, 0
	local consumed_max_c, consumed_boot_c = 0, 0
	local function consumed_loss(e)
		local cur_val = math.min(e.value, e.base or e.value)
		if e.boots and e.cost <= 550 then return cur_val * 0.85 end
		if e.raw then return cur_val * 0.78 end
		return cur_val * 0.90
	end
	for _, part in ipairs(consumed or {}) do
		local matched = false
		for i, e in ipairs(state.equipped) do
			if not used_eq[i] and B.same_item(e.name, part) then
				used_eq[i], lost, main_freed, used_n, matched = true, lost + consumed_loss(e), main_freed + 1, used_n + 1, true
				if e.cost > consumed_max_c then consumed_max_c = e.cost end
				if e.boots and e.cost > consumed_boot_c then consumed_boot_c = e.cost end
				break
			end
		end
		if not matched then
			for i, e in ipairs(state.backpack) do
				if not used_bp[i] and B.same_item(e.name, part) then
					used_bp[i], lost, bp_freed, used_n = true, lost + consumed_loss(e), bp_freed + 1, used_n + 1
					if e.cost > consumed_max_c then consumed_max_c = e.cost end
					if e.boots and e.cost > consumed_boot_c then consumed_boot_c = e.cost end
					break
				end
			end
		end
	end

	local eff_free = state.free + main_freed
	local mult, tag, is_core = B.build_mult(item, v, state.counts, eff_free, state.surv_owned, prof, c, main_freed > 0 or bp_freed > 0, consumed_max_c, bw, allow_assembly)

	-- Hard bans (banned/copy/duplicate Kaya family) must never be resurrected by the
	-- achievement-part bonuses further down: that is exactly how a second Yasha & Kaya got built.
	if (mult or 0) <= 0 and not moon_eat then
		return -9999, 0, nil, {}, {}, nil, 0, tag or "banned", false, used_n
	end

	-- Enforce MAX ITEMS CAP (6 core slots): once capped, allow direct upgrades AND sibling components
	-- that auto-combine (e.g. Soul Booster + owned Veil -> Bloodstone) or stage in 1 free backpack slot!
	local c_parent, _, c_depth, c_boot_parent = B.core_part_of(item, v, state.counts)
	local c_pair, pair_auto, pair_sib, pair_miss = B.pair_upgrade_info(item, state.counts, v)
	local is_instant_combine = (used_n == 0 and pair_auto == true and c_pair ~= nil)
	local is_stage_sibling = (used_n == 0 and not is_instant_combine and c_pair ~= nil and (pair_miss or 0) <= 1)
	-- Guided step (tight): feeds a guided parent at depth 1, or pairs with owned parts into a guided
	-- parent with at most ONE missing piece (e.g. Dragon Lance -> Hydra's Breath: Specialists Array owned,
	-- only Orb of Venom + recipe missing). These are bought to PROGRESS the build, not for raw stats.
	local guided_tight = (c_parent ~= nil and c_depth == 1) or (c_pair ~= nil and (pair_miss or 99) <= 1)
	-- Multi-piece plan guard: if this purchase starts a recipe that still needs N more pieces,
	-- the backpack must have room for all of them. Otherwise the later pieces do not fit, the
	-- engine dumps them/stash-swaps, and the bot keeps re-buying the same components forever.
	-- Recipe items are only allowed once every non-recipe component is already owned.
	if used_n == 0 and not moon_eat then
		local is_recipe_item = item:find("^item_recipe_") ~= nil
		local slots_needed = 0
		if is_recipe_item then
			if not B.recipe_ready(item, state.counts) then
				return -9999, 0, nil, {}, {}, nil, 0, "recipe_wait", false, 0
			end
		elseif not is_instant_combine then
			local parent = c_pair or (c_depth == 1 and c_parent or nil)
			if parent then
				local pd = ITEM_DATA[parent]
				local missing, matched_self = 0, false
				for _, p in ipairs((pd and pd.parts) or {}) do
					if p:find("^item_recipe_") then
						if B.same_count(state.counts, p) == 0 then missing = missing + 1 end
					elseif not matched_self and B.same_item(p, item) then
						matched_self = true
					elseif B.same_count(state.counts, p) == 0 then
						missing = missing + 1
					end
				end
				slots_needed = 1 + missing
			end
		end
		if slots_needed > 0 and (state.bp_free or 0) < slots_needed then
			return -9999, 0, nil, {}, {}, nil, 0, (tag or "") .. "+slots", false, 0
		end
	end
	-- A one-piece-away recipe sibling is build progress, not a random 7th item. Keep its
	-- multiplier at the stage-sibling floor even when replay stats/HERO_PLAN do not list the
	-- parent (e.g. Dragon Lance + Specialists Array -> Hydra's Breath).
	if is_stage_sibling and (mult or 0) < 0.74 and not B.EARLY_JUNK[item] and not B.NEVER_BUY[item] then
		mult = 0.74
	end
	if moon_eat then
		-- Bypass the duplicate/copy penalty: the copy is eaten immediately, not equipped.
		mult = math.max(mult or 0, 1.0)
		tag = "moon_eat"
	end
	local is_ach_r = ACH.is_target_relic(item) and B.count_owned(item) == 0
	local ach_rp, ach_rp_sib = B.target_relic_part(item, state.counts)
	if not is_ach_r and not moon_eat and not B.cap_allows(item, used_n, state, is_core, c, c_pair ~= nil, is_pinned) then
		return -9999, bw * mult, nil, used_eq, used_bp, nil, mult, tag .. "+cap", is_core, used_n
	end

	-- Allow direct upgrades & instant auto-combines down to mult 0.68 (unless banned/early junk).
	-- Achievement target relics and their crafting parts bypass EARLY_JUNK and low-mult rejection!
	local min_mult = ((used_n > 0 or is_instant_combine) and not B.EARLY_JUNK[item] and not B.NEVER_BUY[item]) and 0.68
		or (is_stage_sibling and not B.EARLY_JUNK[item] and not B.NEVER_BUY[item] and 0.74 or 0.78)
	if moon_eat then min_mult = 0.0 end
	if is_ach_r then
		min_mult = 0.0
		if mult < 0.85 then mult = 0.85 end
	elseif ach_rp then
		min_mult = 0.35
		if mult < 0.76 then mult = 0.76 end
	end
	if mult < min_mult and (used_n or 0) >= 2 and consumed_max_c >= 1200 and not B.EARLY_JUNK[item] and not B.NEVER_BUY[item] then
		-- Combining 2+ owned parts always frees slots and is worth doing even when replay stats
		-- are silent on this custom-mode item (never hoard gold while ignoring a ready combine)
		mult = min_mult
	end
	if mult < min_mult then
		return -c - 500, bw * mult, nil, {}, {}, nil, mult, tag, false, used_n
	end
	-- Direct non-raw intermediate components of guided items & instant-combine siblings keep fair upgrade value
	local is_guided_step = (not B.is_raw_component(item)) and ((c_parent ~= nil and c_depth == 1) or c_pair ~= nil)
	local eff_bw = is_guided_step and math.max(bw, c * 0.92) or bw
	if is_instant_combine then
		local pc = B.item_cost(c_pair, 0)
		local pw = item_worth(c_pair, prof, 0, pc) or pc
		local sc_sib = pair_sib and B.item_cost(pair_sib, 0) or 0
		eff_bw = math.max(eff_bw, pw - sc_sib * 0.88, c * 0.96)
	elseif is_stage_sibling then
		-- A real recipe sibling (not just a free backpack stat stick) is one purchase away from
		-- consuming the owned component; value it close to its own price.
		eff_bw = math.max(eff_bw, c * 0.98)
	end
	local worth = eff_bw * mult

	local data = ITEM_DATA[item]
	local is_boots = data and data.boots == true
	local boots_left = 0
	for i, e in ipairs(state.equipped) do
		if not used_eq[i] and e.boots then boots_left = boots_left + 1 end
	end

	local out
	if is_boots then
		for i, e in ipairs(state.equipped) do
			if not used_eq[i] and e.boots and (not out or e.value < state.equipped[out].value) then out = i end
		end
	end
	-- Instant auto-combine (e.g. Soul Booster merging into Veil of Discord -> Bloodstone) keeps 6/6 slots;
	-- staging 1 final recipe sibling or a guided component (Dragon Lance -> Hydra's Breath) in a free
	-- backpack slot doesn't evict an equipped endgame item!
	local bypass_full = moon_eat or is_instant_combine
		or (is_stage_sibling and (state.bp_free + bp_freed) >= 1 and (state.cap_items or 0) <= B.max_items_cap())
		or (guided_tight and (state.bp_free + bp_freed) >= 1)
		or ((is_ach_r or (ach_rp ~= nil and (ach_rp_sib or 0) > 0)) and (state.bp_free + bp_freed) >= 1)
	if not out and state.free + main_freed <= 0 and not bypass_full then
		-- Find weakest replaceable equipped slot, protecting our only pair of boots
		for i, e in ipairs(state.equipped) do
			if not used_eq[i] and not (e.boots and boots_left <= 1) then
				if not out or e.value < state.equipped[out].value then out = i end
			end
		end
		local rep = out and state.equipped[out]
		if not rep then
			return -9999, worth, nil, used_eq, used_bp, nil, mult, tag .. "+full", is_core
		end
		-- At 6/6 slots with no consumed main slot: allow swapping mid-tier/semi items (e.g. Dragon Lance,
		-- Crystalys, Soul Booster) into backpack for true late-game items (Satanic, BKB, Butterfly, etc.),
		-- while protecting finished endgame slots (>= 4200g non-semi with good mult).
		local cur_money = state.money or gold() or 0
		local rich = cur_money >= 6000
		local rep_is_endgame = (not rep.raw) and rep.cost >= 4200 and (rep.mult or 1) >= 0.90
		local rep_too_high = rep_is_endgame
			or (not rich and (not rep.raw) and rep.cost >= 3200 and (rep.mult or 1) >= 0.78)
		local min_diff = rich and (((not rep.raw) and rep.cost >= 3200) and 1500 or 900) or 1350
		local strong_new = is_boots or is_core or guided_tight or (rich and mult >= 0.92 and c >= 2800) or (mult >= 0.95 and c >= 3200)
		local mid_core_ok = (not ((not rep.raw) and rep.cost >= 3200)) or is_core or is_boots or guided_tight
		-- Non-build junk in an active slot (potion/token/scroll/snack) is never worth protecting:
		-- always allow the swap for a real item (this is the "inventory looks full but isn't" case).
		local rep_junk = not B.is_cap_item(rep.name)
		if not rep_junk and ((state.bp_free + bp_freed <= 0) or (rep_too_high and not is_boots)
			or not strong_new or not mid_core_ok or (worth - rep.value < min_diff)) then
			return -9999, worth, rep, used_eq, used_bp, out, mult, tag .. "+full", is_core
		end
	end

	local replaced = out and state.equipped[out]
	local upg_bonus = 0
	local late_maxing = (state.cap_items or 0) >= 5 or (state.real_items or 0) >= 4
	if used_n > 0 then
		if is_boots then
			upg_bonus = consumed_boot_c >= 900 and 1200 or 900
		else
			if main_freed > 0 then
				upg_bonus = upg_bonus + (mult >= 0.95 and (late_maxing and 1250 or 950) or 700) * main_freed
			end
			if bp_freed > 0 then
				upg_bonus = upg_bonus + (mult >= 0.90 and (late_maxing and 900 or 550) or 350) * bp_freed
			end
			if consumed_max_c >= 1800 and c >= 3500 then
				upg_bonus = upg_bonus + (late_maxing and 600 or 400)
			end
			-- Combining 2+ owned items frees an inventory/backpack slot — massive value!
			if used_n >= 2 then
				upg_bonus = upg_bonus + 750 * (used_n - 1)
			end
		end
	end
	if c_pair and used_n == 0 then
		if is_instant_combine then
			-- Immediately merges with owned sibling into finished upgrade (e.g. Veil + Soul Booster -> Bloodstone!)
			upg_bonus = upg_bonus + (late_maxing and 1300 or 920)
		elseif is_stage_sibling then
			-- Final sibling component waiting only on the recipe bar (e.g. Arcane Boots + Mek -> Greaves)
			upg_bonus = upg_bonus + (late_maxing and 900 or 650)
		else
			upg_bonus = upg_bonus + (late_maxing and 460 or 340)
		end
	end
	local tax = (main_freed == 0 and not replaced and not bypass_full) and slot_tax(state.free) or 0
	if tax > 0 then
		if is_boots and boots_left == 0 then
			tax = tax * 0.20 -- never penalize buying our first pair of boots
		elseif is_guided_step then
			tax = tax * ((c_boot_parent or c_pair) and 0.12 or 0.35)
		end
	end
	-- Replaced item moves to backpack (still combinable if it's a core component)
	local rep_loss = 0
	if replaced then
		local keep_part = not is_boots and B.core_part_of(replaced.name, v, state.counts) ~= nil
		rep_loss = keep_part and (replaced.value * 0.78) or replaced.value
	end
	-- Slight bias toward true CORE picks (user request: auto-buy should prefer core items a bit harder)
	local core_bonus = is_core and 430 or 0
	local gain = worth - lost - rep_loss + upg_bonus - tax + core_bonus
	return gain, worth, replaced, used_eq, used_bp, out, mult, tag, is_core, used_n
end

local function apply_purchase(item, consumed, state, prof, v, fallback_cost, allow_assembly)
	local _, worth, _, used_eq, used_bp, out, mult = slot_change(item, consumed, state, prof, v, fallback_cost, nil, allow_assembly)
	local kept_eq, kept_bp = {}, {}
	for i, e in ipairs(state.equipped) do
		if used_eq[i] then
			state.counts[e.name] = math.max(0, (state.counts[e.name] or 1) - 1)
		elseif out == i then
			-- displaced item moves to backpack in simulation (never sold blindly)
			kept_bp[#kept_bp + 1] = e
		else
			kept_eq[#kept_eq + 1] = e
		end
	end
	for i, e in ipairs(state.backpack) do
		if used_bp[i] then
			state.counts[e.name] = math.max(0, (state.counts[e.name] or 1) - 1)
		else
			kept_bp[#kept_bp + 1] = e
		end
	end
	local c = B.item_cost(item, fallback_cost)
	local d = ITEM_DATA[item]
	local moon_eat = item == "item_moon_shard" and prof and prof.attacker == true
		and (state.free + state.bp_free) > 0
	if not moon_eat then
		local into_bp = #kept_eq >= 6
		local entry = {
			slot = into_bp and (6 + #kept_bp) or #kept_eq,
			name = item,
			cost = c,
			base = worth / math.max(mult or 1, 0.35),
			mult = mult or 1,
			value = worth,
			boots = d and d.boots == true or false,
			survival = B.SURVIVAL[item] == true,
			raw = B.is_semi_component(item),
		}
		if into_bp then
			-- 6/6 active: the engine puts a staged sibling into the backpack (inactive).
			kept_bp[#kept_bp + 1] = entry
		else
			kept_eq[#kept_eq + 1] = entry
		end
		state.counts[item] = (state.counts[item] or 0) + 1
	else
		state.moon_bought = true
	end
	state.equipped, state.backpack = kept_eq, kept_bp
	state.free = math.max(0, 6 - #kept_eq)
	state.bp_free = math.max(0, 3 - #kept_bp)
	local cap_n = 0
	for _, e in ipairs(kept_eq) do if B.is_cap_item(e.name) then cap_n = cap_n + 1 end end
	state.cap_items = cap_n
	if not moon_eat then
		if B.SURVIVAL[item] and c >= 1400 then state.surv_owned = (state.surv_owned or 0) + 1 end
		if c >= 1200 and not B.EARLY_JUNK[item] and not B.is_raw_component(item) then
			state.real_items = (state.real_items or 0) + 1
		end
	end
end

-- the English shop name, from the same table the cards are read with
local TITLE_OF_ITEM = {}
for title, item in pairs(ITEM_BY_TITLE) do
	if not title:find("[\128-\255]") then TITLE_OF_ITEM[item] = title_case(title) end
end

local function item_title(item)
	if not item then return "?" end
	if TITLE_OF_ITEM[item] then return TITLE_OF_ITEM[item] end
	local text = item:gsub("^item_", ""):gsub("^dc_", ""):gsub("^dark_carnival_relic_", ""):gsub("_", " ")
	return title_case(text)
end

--#endregion

--#region Shop
-- Diagnostics follow the project rule: only under Developer Mode.
local dev_mode = DEV.on

local shop = {offers = {}, specials = {scrolls = {}, offers = {}}, next = 0, money = 0, lines = {}, profile_enabled = false,
	profile = {report_at = 0, read_total = 0, read_peak = 0, read_count = 0, draw_total = 0, draw_peak = 0, draw_count = 0}}

do
	local function profile_start()
		if not shop.profile_enabled then return nil end
		if shop.profile.report_at == 0 then shop.profile.report_at = os.clock() + 5 end
		return os.clock()
	end

	local function profile_finish(kind, started)
		if not started then return end
		local profile = shop.profile
		local elapsed = os.clock() - started
		local total_key, peak_key, count_key = kind .. "_total", kind .. "_peak", kind .. "_count"
		profile[total_key] = profile[total_key] + elapsed
		profile[peak_key] = math.max(profile[peak_key], elapsed)
		profile[count_key] = profile[count_key] + 1
		local now = os.clock()
		if now >= profile.report_at then
			local reads, draws = math.max(profile.read_count, 1), math.max(profile.draw_count, 1)
			if dev_mode() then
				print(string.format("[Build Helper Perf] read avg %.2f max %.2f ms (%d), draw avg %.2f max %.2f ms (%d)",
					profile.read_total / reads * 1000, profile.read_peak * 1000, profile.read_count,
					profile.draw_total / draws * 1000, profile.draw_peak * 1000, profile.draw_count))
			end
			profile.report_at = now + 5
			profile.read_total, profile.read_peak, profile.read_count = 0, 0, 0
			profile.draw_total, profile.draw_peak, profile.draw_count = 0, 0, 0
		end
	end

	shop.profile_start, shop.profile_finish = profile_start, profile_finish
end

-- Fixed 6/6 cap: the only item plays that still matter are real upgrades (cards consuming parts we
-- already own) and achievement relics. When this shop has no affordable upgrade, gold belongs in
-- affixes/scrolls instead of sitting in the purse.
function B.cap_affix_fallback(state, money)
	local st = state or shop.state
	if not st or B.owned_cap_count(st) < B.max_items_cap() then return false end
	local counts = st.counts or shop.counts or {}
	local cash = money or shop.money or 0
	for _, o in ipairs(shop.offers or {}) do
		if o.item and o.slot ~= nil and not B.NEVER_BUY[o.item] and o.aug_fit ~= "curse" then
			local owned_n = math.max(B.card_part_counts(o), B.effective_owned_parts(o, counts))
			local real_upg = (o.is_upgrade == true) or owned_n > 0
			local ach = ACH.is_target_relic(o.item) or (B.target_relic_part(o.item, counts) ~= nil)
			if (real_upg or ach) and (o.cost or 0) <= cash then return false end
		end
	end
	for _, cr in ipairs((shop.specials and shop.specials.crafts) or {}) do
		if (cr.cost or 0) <= cash then return false end
	end
	return true
end

-- Live Panorama visibility guards (cached 0.14s when closed / 0.06s when open so 120-240 FPS OnDraw never hammers Panorama)
function B.shop_panel_visible(force)
	local tc = os.clock()
	if not force and B._shop_vis_t and tc < B._shop_vis_t then return B._shop_vis_v end
	local root = find("CustomUIRoot")
	local vis = false
	if root then
		local ok_sh, shop_is_open = pcall(B._pclass, root, "ShopIsOpen")
		if ok_sh and shop_is_open then
			vis = true
			local frame = find("ShopFrame", true)
			if frame then
				local ok_v, fv = pcall(B._pvis, frame)
				if ok_v and not fv then vis = false end
			end
		end
	end
	B._shop_vis_v = vis
	B._shop_vis_t = tc + ((vis or dialog ~= nil) and 0.06 or 0.14)
	return vis
end

function B.npc_panel_visible(panel, force)
	local tc = os.clock()
	if not force and B._npc_vis_t and tc < B._npc_vis_t and (panel == nil or panel == B._npc_vis_p) then
		return B._npc_vis_v
	end
	panel = panel or find("EventNPCDialog")
	local vis = false
	if type(panel) == "userdata" or type(panel) == "table" then
		local ok_val, val = pcall(B._pvalid, panel)
		if ok_val and val then
			local ok_v, pvis = pcall(B._pvis, panel)
			local ok_a, act = pcall(B._pclass, panel, "EventDialogActive")
			if ok_v and pvis and ok_a and act then
				local pr = bounds(panel)
				if not pr or (pr.w > 4 and pr.h > 4) then vis = true end
			end
		end
	end
	B._npc_vis_p = panel
	B._npc_vis_v = vis
	B._npc_vis_t = tc + ((vis or dialog ~= nil) and 0.06 or 0.14)
	return vis
end

-- after a reload mid-visit the NPC event is gone; ShopIsOpen on the UI root, or EventDialogActive
-- plus the NPC's unit name as classes, still mark an open dialog
local function recover_dialog()
	local t_now = os.clock()
	if t_now < (B._recover_next or 0) then return end
	B._recover_next = t_now + (dialog and 0.10 or 0.14)
	local shop_vis = B.shop_panel_visible()
	-- Drop stale shop dialog promptly once Panorama confirms the shop is no longer open
	if dialog and dialog.npc == SHOPKEEPER then
		if not shop_vis and t_now - (dialog.opened or 0) > 0.35 then
			dialog = nil
			shop.offers, shop.specials, shop.picked = {}, {scrolls = {}, offers = {}}, {}
			craft_cache.box, craft_cache.scan_at = nil, nil
		end
		return
	end
	-- Also drop stale Event NPC / souvenir dialog immediately once EventDialogActive clears!
	local panel = find("EventNPCDialog")
	local npc_vis = B.npc_panel_visible(panel)
	if dialog then
		if not npc_vis and t_now - (dialog.opened or 0) > 0.35 then
			dialog = nil
			Config.WriteString("dc_shared", "npc_pick", "")
		end
		return
	end
	if shop_vis then
		-- Avoid re-triggering a second auto_buy pass during the closing animation after finish_shopping()
		if B.shop_done_at and t_now - B.shop_done_at < 3.8 then return end
		local sh = __require("assets.shared")
		dialog = {npc = SHOPKEEPER, entindex = sh and sh.shop_entindex or nil, opened = t_now}
		return
	end
	if not npc_vis then return end
	local ok_c, classes = pcall(panel.GetClassList, panel)
	for _, class in ipairs(ok_c and classes or {}) do
		if class:find("^npc_dota_dark_carnival_") then dialog = {npc = class, opened = t_now} end
	end
end

local function shop_open()
	recover_dialog()
	return dialog ~= nil and dialog.npc == SHOPKEEPER and B.shop_panel_visible()
end

-- option: cost, worth(state) in gold, apply(state) after buying
local function card_option(offer, prof, v, init_state)
	local consumed, parts_sum, unowned_all_priced = {}, 0, true
	local rem_inv = {}
	if init_state and init_state.counts then
		for k, cnt in pairs(init_state.counts) do if cnt > 0 then rem_inv[k] = cnt end end
	end
	for _, part in ipairs(offer.parts) do
		if part.owned then
			if part.item then
				consumed[#consumed + 1] = part.item
				for ok, ocnt in pairs(rem_inv) do
					if ocnt > 0 and B.same_item(ok, part.item) then rem_inv[ok] = ocnt - 1; break end
				end
			end
		else
			-- Also detect owned components in backpack or with socketed affixes even if Panorama omitted OwnedItem class
			local inv_match = nil
			if part.item and not part.recipe then
				for ok, ocnt in pairs(rem_inv) do
					if ocnt > 0 and B.same_item(ok, part.item) then inv_match = ok; break end
				end
			end
			if inv_match then
				rem_inv[inv_match] = rem_inv[inv_match] - 1
				consumed[#consumed + 1] = part.item
				-- flag the row as owned so the buyer never re-buys a part we already carry (bug #14).
				part.owned = true
			end
			if part.price and part.price > 0 then
				parts_sum = parts_sum + part.price
			else
				unowned_all_priced = false
			end
		end
	end
	-- the card's TOTAL is what the shop charges; guard against under-read TOTAL vs sum of missing rows
	local cost = parts_sum
	if offer.price and offer.price > 0 then
		cost = offer.price
		if unowned_all_priced and parts_sum > cost then cost = parts_sum end
	end
	offer.parts_sum = unowned_all_priced and parts_sum or cost

	local aug_pos, aug_neg, has_great_aug, best_fit = 0, 0, false, nil
	local fit_rank = {curse = 4, great = 3, good = 2, weak = 1, bad = 0}
	for _, aug in ipairs(offer.augments) do
		local aw, _, is_great = augment_worth(aug, offer.item, prof, v, init_state)
		aug.worth = aw
		if aw >= 0 then
			aug_pos = aug_pos + aw
			if is_great or aug.fit == "great" then has_great_aug = true end
		else
			aug_neg = aug_neg + aw
		end
		if aug.fit and (not best_fit or (fit_rank[aug.fit] or 0) > (fit_rank[best_fit] or 0)) then
			best_fit = aug.fit
		end
	end
	offer.cost, offer.aug_total, offer.aug_fit = cost, aug_pos + aug_neg, best_fit
	offer.worth = function(state)
		local counts_now = state and state.counts
		-- Purpose of this card: an achievement relic target first (standalone Kaya bought for
		-- Trident/Catalyst), otherwise the pair/guided parent it feeds. It drives both the value
		-- and the combine-lock: the component is allowed while its owned partner is locked.
		local ach_relic = ACH.is_target_relic(offer.item) and offer.aug_fit ~= "curse" and B.count_owned(offer.item) == 0
		local ach_rp, ach_rp_sib = nil, 0
		if not ach_relic and offer.aug_fit ~= "curse" then
			ach_rp, ach_rp_sib = B.target_relic_part(offer.item, counts_now)
		end
		local pair_p_co, pair_auto_co, pair_sib_co, pair_miss_co = B.pair_upgrade_info(offer.item, counts_now, v)
		local purpose = (ach_relic and offer.item) or ach_rp or pair_p_co or offer.item
		local allow_assembly = (ach_relic or ach_rp ~= nil)
			or (purpose ~= offer.item and not B.NO_DUPLICATE[purpose])
		offer.purpose_item, offer.allow_assembly = purpose, allow_assembly
		local gain, _, replaced, _, _, _, mult, tag, is_core, used_n = slot_change(offer.item, consumed, state, prof, v, cost, offer.pinned, allow_assembly)
		offer.tag, offer.mult, offer.is_core = tag, mult, is_core
		offer.pair_target = pair_p_co
		-- A one-piece-away sibling (Dragon Lance -> Hydra with Specialists Array owned) is an
		-- upgrade step too: without this it was valued as a brand-new 7th item and skipped at 6/6.
		offer.is_upgrade = (used_n or 0) > 0 or pair_auto_co == true
			or (pair_p_co ~= nil and pair_sib_co ~= nil and (pair_miss_co or 99) <= 1)
		offer.is_boots_upgrade = offer.is_upgrade and ((ITEM_DATA[offer.item] and ITEM_DATA[offer.item].boots == true) or (pair_p_co ~= nil and ITEM_DATA[pair_p_co] and ITEM_DATA[pair_p_co].boots == true) or false)
		local min_m = offer.is_upgrade and 0.68 or (has_great_aug and 0.74 or 0.78)
		offer.is_ach_relic = ach_relic
		offer.is_ach_relic_part = ach_rp ~= nil
		if ach_relic then
			min_m = 0.0
			offer.tag = "ach_relic"
		elseif ach_rp then
			min_m = 0.35
			offer.tag = "ach_part->" .. tostring(ach_rp):gsub("^item_dc_", ""):gsub("^item_", "")
		end
		if mult < min_m then return gain + aug_neg * 1.65, replaced end
		-- Strongly reject cursed (Eldritch / Stage 3 negative) items unless the host is an essential core item
		if aug_neg < 0 and not is_core and mult < 1.15 then
			return gain + aug_pos * 0.45 + aug_neg * 1.95 - 450, replaced
		end
		-- Honor our own pinned / started-craft commitment (especially when filling the 6th slot at 5/6)
		-- so slot_tax never rejects a card we deliberately pinned and triggers endless rerolls!
		local commit_bonus = 0
		if gain > -5000 and (mult or 0) >= 0.82 then
			local _, owned_real_c = B.card_part_counts(offer)
			local is_started = (owned_real_c or 0) > 0 or (B.crafted_items and B.crafted_items[offer.item] == true)
			if is_started then commit_bonus = commit_bonus + 420 end
			if offer.pinned then
				commit_bonus = commit_bonus + 360
				if state and (state.free or 0) == 1 then commit_bonus = commit_bonus + 280 end
			end
		end
		if ach_relic then
			local rnd = B.current_round and B.current_round() or 0
			local real_n = state and (state.real_items or 0) or 0
			if B.is_final_shop and B.is_final_shop() then
				commit_bonus = commit_bonus + 4200
			elseif not replaced then
				commit_bonus = commit_bonus + ((rnd >= 3 or real_n >= 1 or offer.is_upgrade or offer.pinned) and 3200 or 1650)
			elseif rnd >= 5 then
				commit_bonus = commit_bonus + 2400
			end
		elseif ach_rp then
			commit_bonus = commit_bonus + (ach_rp_sib > 0 and 2100 or 1250)
		end
		-- Scale positive item-attached augments by how well the host item fits our build:
		-- full value (1.0-1.20x) on core/guided items, strong (0.82x) on solid items, blocked on junk (<0.74).
		local aug_scale
		if mult >= 1.05 then
			aug_scale = has_great_aug and 1.20 or 1.02
		elseif mult >= 0.85 then
			aug_scale = has_great_aug and 0.88 or 0.78
		elseif has_great_aug or offer.is_upgrade then
			aug_scale = 0.55
		else
			aug_scale = 0.15
		end
		return gain + commit_bonus + aug_pos * aug_scale + aug_neg * 1.45, replaced
	end
	offer.apply = function(state) apply_purchase(offer.item, consumed, state, prof, v, cost, offer.allow_assembly) end
	return offer
end

local function scroll_option(entry, prof, v, init_state)
	entry.cost = entry.price
	local is_curse = entry.aug and (entry.aug.rarity or 1) < 0
	-- Normal shops: common/uncommon/rare affixes are not worth gold. Buy strictly above Rare.
	-- The final backstage shop before Cogliacci is the last chance - take any rarity there.
	local rarity = (entry.aug and entry.aug.rarity) or 1
	local low_rarity = (not B.is_final_shop()) and rarity > 0 and rarity <= 3
	if low_rarity then
		entry.low_rarity = true
		entry.tag = "affix_common"
		if entry.aug then entry.aug.worth = -9999 end
		entry.worth = function() return -9999 end
		entry.apply = function() end
		return entry
	end
	local w, _, top_scroll = augment_worth(entry.aug, nil, prof, v, init_state)
	if is_curse then w = math.min(w or -1500, -1500); top_scroll = false end
	entry.aug.worth = w
	entry.top_scroll = top_scroll
	entry.is_curse = is_curse
	entry.tag = is_curse and "curse_scroll" or (top_scroll and "top_scroll" or "scroll")
	entry.worth = function(state)
		if is_curse then return -9999 end
		if state and #state.equipped == 0 then return 0 end
		local emp = state and (state.empty_sockets or 0) or 0
		local phase = B.build_phase(state, v)
		local rem_gold = (state and state.money) or 0
		local final_s = B.is_final_shop()
		local cap_affix = B.cap_affix_fallback(state, rem_gold)
		-- Phase 3 ("affixes"): all 6 items are built AND nothing left to upgrade -> aggressively buy affixes/scrolls!
		-- Same treatment at 6/6 when this shop simply has no affordable upgrade card: don't hoard, improve sockets.
		if phase == "affixes" or cap_affix then
			local mult_s = emp >= 6 and 1.72 or (emp >= 2 and 1.58 or 1.42)
			return w * mult_s
		end
		-- Pre-Cogliacci final shop: if we're STILL in "upgrade" phase with enough gold & rerolls left,
		-- hunt item upgrades first instead of blowing 3000g on average scrolls before rerolling!
		-- Once gold is below 2600g or after 4+ rerolls (or in "affixes" phase), dump leftover gold into scrolls.
		local rerolls_done = B.shop_rerolls_done or 0
		if final_s and emp > 0 then
			if phase == "upgrade" and rem_gold >= 2600 and rerolls_done < 4 then
				if rem_gold >= 8500 then return w * (top_scroll and 1.24 or 0.92) end
				return w * (top_scroll and 0.88 or 0.48)
			end
			return w * (top_scroll and 1.48 or 1.26)
		end
		-- Phase 2 ("upgrade"): 6 items held with upgrades still pending -> save gold for item upgrades first!
		-- Only buy scrolls alongside upgrades when sitting on a huge gold surplus (>= 6000g) or it's an ultra-top scroll at >= 4200g.
		if phase == "upgrade" then
			if rem_gold >= 10000 then return w * 1.20 end
			if rem_gold >= 6000 then return w * (top_scroll and 1.08 or 0.86) end
			if top_scroll and rem_gold >= 4200 then return w * 0.88 end
			return w * 0.46
		end
		-- Phase 1 ("build", < 6 items): prioritize filling ALL 6 real slots BEFORE scrolls —
		-- user report: at 4/6 items the hero bought only augments and stopped itemizing. Throttle
		-- scrolls hard while any build slot is still empty (top scrolls survive, junk doesn't).
		local cap_n1 = B.owned_cap_count(state)
		if cap_n1 < B.max_items_cap() then
			local missing = B.max_items_cap() - cap_n1
			if missing >= 2 then return w * (top_scroll and 0.58 or 0.38) end
			return w * (top_scroll and 0.72 or 0.52)
		end
		return w * (top_scroll and 0.85 or 0.62)
	end
	-- augments only work in equipped items; pick the highest keep-score item
	entry.apply = function(state)
		if state and (state.empty_sockets or 0) > 0 then
			state.empty_sockets = state.empty_sockets - 1
		end
		local best, best_k
		for _, e in ipairs(state.equipped) do
			local k = B.keep_score(e.name, prof, v, entry.aug)
			if not best or k > best_k then best, best_k = e, k end
		end
		entry.host = best and best.name
	end
	return entry
end

local function lto_option(entry, prof, v, is_bot)
	entry.cost = entry.price
	local item = entry.item
	if item == "item_aghanims_shard" then
		local worth, note, ability = shard_worth()
		if worth > 0 and B.plan_index(item) then worth = math.max(worth, 1750) end
		entry.note, entry.shard_ability, entry.tag = note, ability, "shard"
		entry.worth = function() return worth end
		entry.apply = function() end
	elseif item:find("^item_dark_carnival_relic_") then
		local relic = item:gsub("^item_dark_carnival_relic_", "")
		local tier = SOUVENIR_TIER[relic] or "C"
		local val = TIER_GOLD[tier] or 1900
		local wr_good = false
		if v and v.souvenirs and v.souvenirs[relic] and (v.souvenirs[relic].n or 0) >= 6 and v.souvenirs[relic].wr then
			local sv = v.souvenirs[relic]
			local base_wr = v.data.wr or 0.5
			local delta = (sv.wr - base_wr) * (sv.n / (sv.n + 20))
			val = val * B.clamp(1 + delta * 3.4, 0.50, 1.65)
			if sv.wr >= base_wr - 0.015 then
				wr_good = true
				val = math.max(val, (entry.price or 0) * 1.18)
			end
		elseif tier == "S" or tier == "A" or tier == "B" then
			val = math.max(val, (entry.price or 0) * (tier == "S" and 1.45 or (tier == "A" and 1.28 or 1.12)))
		end
		entry.note, entry.tag = string.format(S.why_tier, tier), "relic_" .. tier
		entry.is_good_souvenir = (tier == "S" or tier == "A" or tier == "B" or wr_good)
		if ACH.souvenir_mode() and not ACH.has_souvenir(relic) then
			local rnd = B.current_round and B.current_round() or 0
			val = val + (rnd >= 4 and 4600 or 2800)
			entry.tag = "ach_souvenir"
			entry.is_good_souvenir = true
		end
		entry.worth = function() return val end
		entry.apply = function() end
	elseif TOOL_GOLD[item] then
		-- Socket tools are now evaluated and auto-applied by B.tool_step after the purchase.
		entry.tag = "tool"
		entry.worth = function(state)
			if is_bot and B.eval_socket_tool then
				local tv = B.eval_socket_tool(item, entry.price, prof, v, state)
				if tv and tv > 0 then return tv end
				return 0
			end
			return TOOL_GOLD[item]
		end
		entry.apply = function() end
	else
		local aug_pos, aug_neg, has_great_aug = 0, 0, false
		for _, aug in ipairs(entry.augments or {}) do
			local aw, _, is_great = augment_worth(aug, item, prof, v, nil)
			aug.worth = aw
			if aw >= 0 then
				aug_pos = aug_pos + aw
				if is_great or aug.fit == "great" then has_great_aug = true end
			else
				aug_neg = aug_neg + aw
			end
		end
		entry.worth = function(state)
			local gain, _, replaced, _, _, _, mult, tag, is_core = slot_change(item, {}, state, prof, v, entry.price)
			local lto_ach_r = ACH.is_target_relic(item) and B.count_owned(item) == 0 and aug_neg >= 0
				and not B.pair_family_blocked(item, state and state.counts)
			local lto_ach_p, lto_ach_sib = nil, 0
			if not lto_ach_r and aug_neg >= 0 and not B.pair_family_blocked(item, state and state.counts) then
				lto_ach_p, lto_ach_sib = B.target_relic_part(item, state and state.counts)
			end
			entry.is_ach_relic = lto_ach_r
			entry.is_ach_relic_part = lto_ach_p ~= nil
			entry.tag, entry.mult, entry.is_core = lto_ach_r and "lto:ach_relic" or ("lto:" .. (tag or "")), mult, is_core
			-- A Moon Shard from the Limited Time Offers panel is wanted for the permanent
			-- attack-speed buff, even mid-build, not for a temporary 7th slot.
			local moon_b = (item == "item_moon_shard" and prof and prof.attacker) and 900 or 0
			local min_lm = lto_ach_r and 0.0 or (lto_ach_p and 0.35 or 0.76)
			if mult < min_lm then return gain + moon_b + aug_neg * 1.65, replaced end
			if aug_neg < 0 and not is_core and mult < 1.15 then
				return gain + moon_b + aug_pos * 0.45 + aug_neg * 1.95 - 450, replaced
			end
			local ach_b = lto_ach_r and 3400 or (lto_ach_p and (lto_ach_sib > 0 and 1900 or 1150) or 0)
			local aug_scale = mult >= 1.05 and (has_great_aug and 1.18 or 1.00) or (mult >= 0.85 and 0.74 or 0.35)
			return gain + ach_b + moon_b + aug_pos * aug_scale + aug_neg * 1.45, replaced
		end
		entry.apply = function(state) apply_purchase(item, {}, state, prof, v, entry.price) end
	end
	return entry
end

-- Shops right before a boss stage (Act bosses, minibosses, Cogliacci final shop).
function B.is_pre_boss_shop()
	if B.is_final_shop and B.is_final_shop() then return true end
	local rnd = B.current_round and B.current_round() or 0
	local sh = __require("assets.shared")
	local stg = (sh and type(sh.run_stage) == "string" and sh.run_stage or ""):lower()
	local sn = tonumber(stg:match("^combat_(%d+)"))
	if sn then
		return sn == 3 or sn == 8 or sn == 10 or sn == 11 or sn >= 12
	end
	if rnd == 3 or rnd == 4 or rnd == 8 or rnd == 9 or rnd >= 10 then return true end
	return false
end

-- Smart lives decision:
--  1) Before any boss stage: buy up to Hearts Before Boss when either switch is on.
--  2) Regular stages with Keep Target Lives: buy up to Hearts Regular.
--  3) Keep Target Lives off: skip hearts (Lives Only Before Boss can still buy pre-boss).
function B.want_life_priority(life)
	if not (life and life.price and life.price > 0) then return false, "no_offer" end
	local filled = life.filled or 0
	local keep_on = ui.max_lives and ui.max_lives:Get() == true
	local boss_on = ui.boss_lives and ui.boss_lives:Get() == true
	local rnd = B.current_round and B.current_round() or 0
	local pre_boss = B.is_pre_boss_shop()
	local function slider(w, d)
		local v = w and tonumber(w:Get()) or d
		return math.max(0, math.min(4, math.floor(v or d)))
	end
	local tgt, why
	if pre_boss and (keep_on or boss_on) then
		tgt, why = slider(ui.target_lives_boss, 4), "boss"
	elseif keep_on then
		tgt, why = slider(ui.target_lives, 2), "regular"
	else
		return false, string.format("lives_off_r%d", rnd)
	end
	-- The offer only exists while a heart is still buyable, so never cap by the parsed total.
	local want = filled < tgt
	local reason = string.format("%s_r%d(%d/%d)", why, rnd, filled, tgt)
	local now = os.clock()
	if dev_mode() and now - (B._life_log_t or 0) > 15 then
		B._life_log_t = now
		Log.Write(string.format("[Build] Жизни: %s -> %s (цена=%d)", reason, want and "ПОКУПАТЬ" or "хватает", math.floor(life.price)))
	end
	return want, reason
end

local function life_option(life)
	life.cost = life.price
	life.note = string.format(S.why_life, life.filled, life.total)
	life.tag = string.format("life %d/%d", life.filled or 0, life.total or 0)
	life.worth = function()
		local want = B.want_life_priority(life)
		if want then
			return math.max(50000, (life.price or 0) * 10)
		end
		return 0
	end
	life.apply = function() end
	return life
end

-- Option builder for "CRAFTABLE FROM INVENTORY:" recipe buttons beneath the 3 shop cards
-- (e.g. Arcane Boots + Mekansm -> Guardian Greaves 1075g, Eul's + Mystic Staff -> Wind Waker 1400g).
-- Combining owned items frees 1-2 inventory/backpack slots immediately -> top priority!
function B.craft_option(entry, prof, v, init_state)
	entry.cost = entry.price
	entry.is_craft = true
	entry.is_upgrade = true
	local item = entry.item
	local consumed = entry.consumed or {}
	if entry.unknown_craft then
		entry.tag = "craft_recipe"
		entry.mult = 1.15
		entry.is_core = true
		entry.worth = function(state)
			local cap_n = B.owned_cap_count(state)
			local bonus = cap_n >= 6 and 2200 or 1400
			return (entry.price or 0) * 1.45 + bonus
		end
		entry.apply = function(state)
			if state and (state.cap_items or 0) > 1 then
				state.cap_items = state.cap_items - 1
			end
			if state and (state.bp_free or 0) < 3 then
				state.bp_free = state.bp_free + 1
			end
		end
		return entry
	end
	local is_banned = B.NEVER_BUY[item] == true or B.EARLY_JUNK[item] == true
	entry.worth = function(state)
		if is_banned then return -9999 end
		local gain, _, replaced, _, _, _, mult, tag, is_core, used_n = slot_change(item, consumed, state, prof, v, entry.price)
		entry.tag = "craft:" .. (tag or "upg")
		entry.mult = mult or 1.0
		local un = math.max(used_n or 0, #consumed)
		local cap_n = B.owned_cap_count(state)
		-- Huge bonus: we already own ALL components, buying just the recipe finishes a T3-T5 item AND frees slots!
		local slot_relief = (un >= 2 and (cap_n >= 6 and 2400 or 1650) or (cap_n >= 6 and 1100 or 750))
		entry.is_core = is_core or ((mult or 0) >= 0.80) or (un >= 2 and (mult or 0) >= 0.68)
		local floor_val = ((mult or 0) >= 0.72) and ((entry.price or 0) * 1.38 + slot_relief) or (gain + slot_relief)
		local ach_c = (ACH.is_target_relic(item) and B.count_owned(item) == 0) and 2400 or 0
		return math.max(gain + slot_relief, floor_val) + ach_c, replaced
	end
	entry.apply = function(state) apply_purchase(item, consumed, state, prof, v, entry.price) end
	return entry
end

-- Realistic gold valuation: save early for real items, relax when gold piles up on a full 6/6 inventory
-- so late-game slot upgrades actually happen instead of hoarding 9k+
local function plan_shop(options, money, state, prof)
	local final_s = B.is_final_shop()
	local late_s = final_s or B.is_late_shop()
	local function eff_lambda(rem, st)
		if final_s then
			-- Final backstage shop before Cogliacci: gold left unspent is wasted!
			return rem >= 2200 and 0.44 or 0.56
		end
		local ph = B.build_phase(st, shop.view)
		if B.cap_affix_fallback(st, rem) then
			-- 6/6 with no affordable upgrade in this shop: treat it like the affixes phase so gold converts.
			if rem >= 3000 then return 0.52 end
			return (st.empty_sockets or 0) > 0 and 0.68 or 0.78
		end
		if ph == "affixes" then
			-- All 6 items are fully upgraded: lower threshold so gold gets converted into affixes/scrolls & lives
			if rem >= 3000 then return 0.52 end
			return (st.empty_sockets or 0) > 0 and 0.68 or 0.78
		end
		if (st.free or 0) == 0 then
			if rem <= 3000 then return late_s and 0.78 or 0.88 end
			return math.max(0.46, 0.88 - (rem - 3000) / 10000)
		end
		if (st.free or 0) == 1 and rem >= 2600 then
			-- Filling the 6th slot (5/6): relax smoothly as gold grows so we buy the 6th item instead of hoarding/rerolling
			local base_l = late_s and 0.78 or 0.86
			return math.max(0.56, base_l - (rem - 2600) / 12500)
		end
		if (st.real_items or 0) <= 1 and rem >= 1500 then
			return 0.86
		elseif rem >= 3600 then
			return math.max(late_s and 0.60 or 0.68, 0.92 - (rem - 3600) / 14500)
		end
		return late_s and 0.84 or 0.92
	end

	-- Archetype synergy filter: stops casters (Invoker/KotL/Bex/Oracle/CM/etc.) from buying physical
	-- right-click items like Sange & Yasha / Daedalus, and boosts core HERO_PLAN items!
	local CASTER_CORE = {
		item_octarine_core = true, item_ultimate_scepter = true, item_kaya_and_sange = true,
		item_yasha_and_kaya = true, item_bloodstone = true, item_shivas_guard = true,
		item_refresher = true, item_dc_spell_prism = true, item_dc_timeless_relic = true,
		item_aghanims_shard = true, item_veil_of_discord = true, item_dc_boots_of_bearing = true,
		item_guardian_greaves = true,
	}
	local PHYS_ONLY = {
		item_sange_and_yasha = true, item_greater_crit = true, item_lesser_crit = true,
		item_desolator = true, item_bfury = true, item_monkey_king_bar = true,
		item_butterfly = true, item_mjollnir = true, item_maelstrom = true,
		item_echo_sabre = true, item_harpoon = true, item_mask_of_madness = true,
		item_armlet = true, item_basher = true, item_abyssal_blade = true,
		item_dc_ballista = true, item_hydras_breath = true,
	}
	local CASTER_ONLY = {
		item_octarine_core = true, item_kaya_and_sange = true, item_veil_of_discord = true,
		item_aether_lens = true, item_dc_timeless_relic = true, item_wand_of_the_brine = true,
	}
	local hplan = HERO_PLAN and HERO_PLAN[hero_key()] or nil
	local is_attacker = (hplan and hplan.attacker == true) or (prof and prof.attacker == true)
	local plan_set = {}
	if hplan and hplan.items then
		for _, itn in ipairs(hplan.items) do plan_set[itn] = true end
	end

	state.money = money
	for _, o in ipairs(options) do
		local g, rep = o.worth(state)
		if g and g > 0 and o.item and o.kind ~= "affix" and not o.is_ach_relic and not o.is_ach_relic_part then
			local iname = o.item
			if plan_set[iname] then
				g = g * 1.18
			elseif not is_attacker then
				if CASTER_CORE[iname] then g = g * 1.22
				elseif PHYS_ONLY[iname] and not o.is_core then g = g * 0.55 end
			else
				if CASTER_ONLY[iname] and not o.is_core then g = g * 0.62 end
			end
		end
		o.order, o.gain, o.replaced = nil, g, rep
	end
	-- Staged parts: a wanted-but-unaffordable card (e.g. Shiva's Guard at 5000g on a 1721g final
	-- shop) may STILL make progress this visit. Synthesize one "buy next missing part" option per
	-- wanted card: the part lands in inventory, marks itself owned for the next pass, and costs
	-- only its own row price. (User report: Veomancer shopped 1266g of leftover gold, wanted
	-- Shiva's, yet never bought a single Platemail.)
	local synth = {}
	local part_slots_free = ((state and state.free) or 0) + ((state and state.bp_free) or 0)
	for _, o in ipairs(options) do
		if o.kind == nil and o.parts and o.slot ~= nil and (o.cost or 0) > money and part_slots_free > 0 then
			local want = o.pinned or o.is_core or o.is_ach_relic or o.is_ach_relic_part
				or (o.is_upgrade and (o.mult or 0) >= 0.85)
				or (o.mult or 0) >= 0.90
				or (final_s and (o.mult or 0) >= 0.78 and (o.gain or 0) > 0)
			if want then
				local part = B.next_unowned_part and B.next_unowned_part(o, nil, money) or nil
				if part and (part.price or 0) > 0 and (part.price or 0) <= money then
					local unowned_non_recipe = 0
					for _, p in ipairs(o.parts) do
						if not p.owned and not p.recipe then unowned_non_recipe = unowned_non_recipe + 1 end
					end
					local recipe_missing = 0
					for _, p in ipairs(o.parts) do
						if p.recipe and not p.owned then recipe_missing = 1; break end
					end
					-- Do not start a staged recipe unless the backpack can hold EVERY remaining piece.
					-- Otherwise the later rows cannot be bought and the bot re-buys the same part.
					local need_slots = part.recipe and 0 or (unowned_non_recipe + recipe_missing)
					if need_slots == 0 or ((state and state.bp_free) or 0) >= need_slots then
						local base_w = item_worth(part.item, prof or {}, 0, part.price or 0)
							if not base_w then base_w = (part.price or 0) * 0.94 end
						local pw = base_w * 0.92 + ((unowned_non_recipe <= 1) and 650 or 0)
						pw = pw + (o.pinned and 140 or 0) + (o.is_ach_relic and 1400 or (o.is_ach_relic_part and 750 or 0))
						local pin = part.item or ("row:" .. tostring(part.index))
						local ptag = string.format("шаг->%s:%s",
							tostring(o.item):gsub("^item_", ""), tostring(pin):gsub("^item_", ""))
						local popt = { kind = "part", item = o.item, slot = o.slot, parts = o.parts,
							cost = part.price, tag = ptag, mult = o.mult, is_core = o.is_core,
							is_ach_relic = o.is_ach_relic, is_ach_relic_part = o.is_ach_relic_part,
							is_upgrade = true, is_save_step = true, pinned = o.pinned,
							parent_cost = o.cost, parent_item = o.item, part_item = part.item }
						popt.worth = function() return pw end
						popt.apply = function(st)
							st.counts = st.counts or {}
							st.counts[pin] = (st.counts[pin] or 0) + 1
							-- Keep the simulated backpack in sync: the next staged part must still
							-- see enough free slots (prevents buying a 3-piece plan into 1 slot).
							if not part.recipe then
								if (st.free or 0) > 0 then
									st.free = st.free - 1
								elseif (st.bp_free or 0) > 0 then
									st.bp_free = st.bp_free - 1
								end
							end
						end
						synth[#synth + 1] = popt
					end
				end
			end
		end
	end
	for _, p in ipairs(synth) do options[#options + 1] = p end
	local lambda = eff_lambda(money, state)

	-- Priority #1 save_target: any ready "CRAFTABLE FROM INVENTORY" recipe we can't quite afford yet!
	-- In the final shop before Cogliacci (round >= 13), never hold back gold for a future shop that won't happen.
	local save_target, save_net
	if not final_s then
		local best_craft_save, best_craft_cost
		for _, o in ipairs(options) do
			if o.kind == "craft" and o.cost and o.cost > money and (o.gain or 0) > lambda * o.cost then
				-- Prefer cheapest ready recipe first so we free a backpack slot fastest!
				if not best_craft_save or o.cost < best_craft_cost then
					best_craft_save, best_craft_cost = o, o.cost
				end
			end
		end
		if best_craft_save then
			save_target, save_net = best_craft_save, 1e9
		end
	end

	-- Otherwise, if a core/upgrade card in this shop is unaffordable, save/pin/partial-craft it instead of blowing gold on junk!
	-- At the fixed 6-item cap, NEVER set save_target to a brand-new 7th separate item (it would block buying affixes & rerolls!).
	-- Final lap exception: a PINNED (locked) core/upgrade card still sets the save target - the lock was put there
	-- on purpose (wanted for the final boss), so its gold reserve must not be eaten by affix scrolls either.
	if not save_target then
		local cur_cap_sv = B.owned_cap_count(state)
		local cap_sv = B.max_items_cap()
		for _, o in ipairs(options) do
			local ach_r_sv = ACH.is_target_relic(o.item) and o.aug_fit ~= "curse" and B.count_owned(o.item) == 0
			local high_prio = o.is_core or (o.is_upgrade and (o.mult or 0) >= 0.95) or ((o.mult or 0) >= 1.15 and o.parts) or ach_r_sv
			if final_s then high_prio = (o.pinned == true) end  -- in the final lap ONLY a locked card may hold the reserve
			local allowed_sv = ((cur_cap_sv < cap_sv) or o.is_upgrade or (not B.is_cap_item(o.item))) or (final_s and o.pinned) or ach_r_sv
			if allowed_sv and high_prio and o.kind ~= "craft" and o.item and o.cost and o.cost > money and o.gain and o.gain > lambda * o.cost and o.aug_fit ~= "curse" then
				local min_frac = o.parts and 0.30 or 0.58
				if money >= o.cost * min_frac or (o.cost - money) <= 2000 or o.pinned then
					local sn = (o.gain - lambda * o.cost) + (o.pinned and 300 or 0) + (o.is_core and 430 or 0) + (o.is_upgrade and 350 or 0)
					if not save_target or sn > save_net then save_target, save_net = o, sn end
				end
			end
		end
	end
	shop.save_target = save_target

	local picked = {}
	for _ = 1, 10 do
		state.money = money
		local lam = eff_lambda(money, state)
		local best, best_net
		for _, o in ipairs(options) do
			if not o.order and o.cost and (o.cost > 0 or (o.kind == "craft" and o.cost == 0)) and o.cost <= money then
				local blocked_by_save = false
				local same_save_step = o.is_save_step and save_target and o.parent_item == save_target.item
				if save_target and o.kind ~= "life" and o.kind ~= "craft" and not same_save_step then
					if save_target.kind == "craft" then
						-- Protect gold for pending inventory recipe combine (only allow cheap critical scrolls/shard if rich)
						local keep_need = save_target.cost * 0.85
						if (money - o.cost) < keep_need and not (o.item == "item_aghanims_shard" and money >= o.cost + save_target.cost * 0.5) then
							blocked_by_save = true
						end
					elseif o.kind == "part" and not final_s then
						-- Never spend gold reserved for save_target on an unrelated card's partial component
						if not (o.is_ach_relic and not save_target.is_ach_relic) then
							if (money - o.cost) < save_target.cost * 0.65 then
								blocked_by_save = true
							end
						end
					elseif not o.is_core
						and not o.is_ach_relic
						and not o.is_ach_relic_part
						and not o.is_good_souvenir
						and not o.is_boots_upgrade
						and not (o.is_upgrade and (o.mult or 0) >= 0.96)
						and not (o.item and B.is_part_of(o.item, save_target.item)) then
						if (money - o.cost) < save_target.cost * 0.62 then
							blocked_by_save = true
						end
					end
				end
				if not blocked_by_save then
					local gain, replaced = o.worth(state)
					-- Guard low late-game lambda: slot replacements still require strong items
					local quality_ok = (not replaced) or o.kind == "craft" or o.is_core or (o.mult or 0) >= 0.92 or ACH.is_target_relic(o.item)
					local net = quality_ok and (gain - lam * o.cost) or -9999
					if net > 0 and (not best or net > best_net) then best, best_net = o, net end
					o.net, o.replaced_now = net, replaced
				end
			end
		end
		if not best then break end
		best.order, best.replaced_then = #picked + 1, best.replaced_now
		picked[#picked + 1] = best
		money = money - best.cost
		state.money = money
		best.apply(state)
	end
	if final_s then
		-- Last chance before Cogliacci: leftover gold evaporates after the final boss, so keep
		-- buying ANY affordable positive-value option until the purse is empty (up to 8 extra
		-- purchases). Previously this ran only when the greedy pass bought nothing at all.
		for _ = 1, 8 do
			local best_left, best_gain
			for _, o in ipairs(options) do
				if o.kind ~= "life" and not o.order and o.cost and o.cost > 0 and o.cost <= money then
					local g = o.gain or (o.worth and o.worth(state)) or 0
					if g > 0 and (not best_gain or g > best_gain) then best_left, best_gain = o, g end
				end
			end
			if not best_left then break end
			Log.Write(string.format("[Build] Финальная лавка: тратим остаток золота на %s (+%d)",
				tostring(best_left.item or best_left.tag or "?"):gsub("^item_", ""), math.floor(best_gain or 0)))
			best_left.order = #picked + 1
			picked[#picked + 1] = best_left
			money = money - best_left.cost
			state.money = money
			best_left.apply(state)
		end
	end
	return picked, money, lambda
end

local function read_shop()
	local p0 = os.clock()
	shop.last_read_at = p0
	local container = find("BasicItemsContainer", true)
	if not container then return end
	local v = B.stats_view()
	local prof = hero_profile(v)
	shop.prof, shop.view = prof, v
	shop.money = gold()
	local state = inventory_state(prof, v)
	shop.state = state
	shop.counts = {}
	for name, n in pairs(state.counts) do shop.counts[name] = n end
	local t_stats = os.clock() - p0

	local autoplay = PAGES.find(PAGES.autoplay, "Self-Play", "Enable")
	local is_bot = autoplay ~= nil and autoplay:Get()

	local options = {}
	local offers = {}
	for i = 0, container:GetChildCount() - 1 do
		local card = container:GetChild(i)
		if card and card:IsVisible() then
			local offer = read_offer(card)
			offer.slot = i
			-- Sync with direct dark_carnival_lock_item toggle memory (never double-toggle a pinned card!)
			B.locked_slots = B.locked_slots or {}
			B.lock_pending = B.lock_pending or {}
			local tracked = B.locked_slots[i]
			local pend = B.lock_pending[i]
			local now_rs = os.clock()
			if pend and now_rs >= (pend.until_t or 0) then
				B.lock_pending[i] = nil
				pend = nil
			end
			if offer.item then
				if pend and pend.item == offer.item then
					-- Trust our just-sent lock/unlock until server round-trip updates Panorama classes
					offer.pinned = pend.want
					if pend.want then B.locked_slots[i] = offer.item else B.locked_slots[i] = nil end
				elseif offer.pinned then
					B.locked_slots[i] = offer.item
				elseif tracked == offer.item then
					offer.pinned = true
				elseif tracked ~= nil and tracked ~= offer.item then
					B.locked_slots[i] = nil
				end
				offers[#offers + 1] = card_option(offer, prof, v, state)
				options[#options + 1] = offer
			elseif tracked ~= nil then
				B.locked_slots[i] = nil
			end
		end
	end
	local specials = read_specials(state.counts)
	local t_cards = os.clock() - p0 - t_stats
	for _, entry in ipairs(specials.crafts or {}) do options[#options + 1] = B.craft_option(entry, prof, v, state) end
	for _, entry in ipairs(specials.scrolls) do options[#options + 1] = scroll_option(entry, prof, v, state) end
	for _, entry in ipairs(specials.offers) do options[#options + 1] = lto_option(entry, prof, v, is_bot) end
	if specials.life and is_bot then options[#options + 1] = life_option(specials.life) end
	local t_specials = os.clock() - p0 - t_stats - t_cards

	-- Plan-time helpers (cap fallback, rarity gate) must see THIS shop's cards, not the previous read.
	shop.offers, shop.specials = offers, specials
	-- plan_shop simulates purchases by mutating the state it is given. Pass a clone so the real
	-- inventory snapshot stays intact for auto_buy/manage_pins/can_reroll; otherwise the planned
	-- items already look bought and the inventory reads as a fake 6/6 right after the first read.
	local picked, left, lam = plan_shop(options, shop.money, B.sim_state_copy(state, shop.money), prof)
	local t_plan = os.clock() - p0 - t_stats - t_cards - t_specials
	shop.offers, shop.specials, shop.picked, shop.left, shop.lambda = offers, specials, picked, left, lam
	shop.read_split = {
		stats = t_stats * 1000,
		cards = t_cards * 1000,
		specials = t_specials * 1000,
		plan = t_plan * 1000,
	}
	B.update_combine_locks()
end
--#endregion

--#region Drawing
local GOOD, BAD, GOLD = Color(110, 210, 110, 255), Color(230, 85, 80, 255), Color(255, 200, 90, 255)
local images = {}

local function image(path)
	local handle = images[path]
	if handle == nil then
		-- a missing file comes back as handle 0
		local h = Render.LoadImage(path)
		handle = h ~= 0 and h or false
		images[path] = handle
	end
	return handle or nil
end

local function item_icon(item)
	if not item then return nil end
	if item:find("^item_recipe_") then return image("panorama/images/items/recipe_png.vtex_c") end
	local relic = item:match("^item_dark_carnival_relic_(.+)$")
	if relic then
		-- hero souvenirs without a picture of their own get the generic relic icon
		return image("panorama/images/items/dark_carnival_game_mode/dark_carnival_relic_" .. relic .. "_png.vtex_c")
			or image("panorama/images/dota_plus/relic_icon_png.vtex_c")
	end
	local data = ITEM_DATA[item]
	if data and data.tex then
		return image("panorama/images/items/" .. data.tex .. "_png.vtex_c")
	end
	-- Unknown/modded items have no vanilla texture path: do not make the engine log
	-- "FileSystem File Not found" for every guessed name.
	if not data then return nil end
	return image("panorama/images/items/" .. item:sub(6):gsub("^dc_", "") .. "_png.vtex_c")
end

local function draw_image(handle, x, y, w, h, alpha, gray)
	if not handle then return end
	-- the grayscale flag draws nothing for these textures, so "gray" only fades the icon
	Render.Image(handle, Vec2(x, y), Vec2(w, h), Color(255, 255, 255, alpha or (gray and 215) or 255), 4,
		Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), false)
end

local function fmt(n)
	local s = tostring(round(n))
	local sign, digits = s:match("^(-?)(%d+)$")
	if not digits then return s end
	return sign .. digits:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", "")
end

local function fill(x, y, w, h, color, r)
	Render.FilledRect(Vec2(x, y), Vec2(x + w, y + h), color, r or 6, Enum.DrawFlags.RoundCornersAll)
end

-- soft glow from fading outlines
local function glow(x, y, w, h, color, radius)
	for i = 1, 3 do
		local d = i * 2
		Render.Rect(Vec2(x - d, y - d), Vec2(x + w + d, y + h + d), Color(color.r, color.g, color.b, 70 - i * 20), radius + d,
			Enum.DrawFlags.RoundCornersAll, 2)
	end
end

local function frame_rect(x, y, w, h, color, r, thick)
	Render.Rect(Vec2(x, y), Vec2(x + w, y + h), color, r or 6, Enum.DrawFlags.RoundCornersAll, thick or 1)
end

-- {"63.0%", "win", color, note = "13 runs"} -> "63.0% win · 13 runs"
local TAG_H = 20

local function tag_tail(tag)
	if tag[2] and tag.note then return tag[2] .. " · " .. tag.note end
	return tag[2] or tag.note
end

local function tag_width(tag)
	local w = 16 + measure(12, tag[1]).x
	local tail = tag_tail(tag)
	if tail then w = w + 5 + measure(11, tail).x end
	return w
end

-- past max_w tags wrap upwards, since rows sit on a card's bottom edge
local function tag_row(x, y, tags, bg, right, max_w)
	local lines, line, used = {}, {}, 0
	for _, tag in ipairs(tags) do
		local w = tag_width(tag)
		if #line > 0 and max_w and used + w > max_w then
			lines[#lines + 1], line, used = line, {}, 0
		end
		line[#line + 1] = tag
		used = used + w + 4
	end
	if #line > 0 then lines[#lines + 1] = line end
	for i, row in ipairs(lines) do
		local ly = y - (#lines - i) * (TAG_H + 4)
		local total = 0
		for _, tag in ipairs(row) do total = total + tag_width(tag) + 4 end
		local lx = right and (x - total + 4) or x
		for _, tag in ipairs(row) do
			local w = tag_width(tag)
			local color = tag[3] or GOLD
			fill(lx, ly, w, TAG_H, Color(bg.r, bg.g, bg.b, 235), 5)
			frame_rect(lx, ly, w, TAG_H, Color(color.r, color.g, color.b, 60), 5, 1)
			local vs = measure(12, tag[1])
			Render.Text(font, 12, tag[1], Vec2(lx + 8, ly + TAG_H / 2 - vs.y / 2), color)
			local tail = tag_tail(tag)
			if tail then
				local ts = measure(11, tail)
				Render.Text(font, 11, tail, Vec2(lx + 13 + vs.x, ly + TAG_H / 2 - ts.y / 2), Color(165, 165, 175, 255))
			end
			lx = lx + w + 4
		end
	end
end

-- a gold label sitting on the card's top edge, clear of the title
local function ribbon(r, label)
	local s = measure(12, label)
	local w, h = s.x + 20, s.y + 8
	local x, y = r.x + r.w / 2 - w / 2, r.y - h + 3
	fill(x, y, w, h, GOLD, h / 2)
	Render.Text(font, 12, label, Vec2(x + 10, y + 4), Color(30, 22, 10, 255))
end

-- replay numbers for the local hero
local function stats_view()
	local hero = Heroes.GetLocal()
	return hero and STATS.view(NPC.GetUnitName(hero)) or nil
end

-- green is good, red is bad, white is about average
local SCALE = {
	Color(95, 215, 105, 255), Color(170, 225, 120, 255), Color(235, 235, 240, 255), Color(240, 170, 90, 255), Color(235, 95, 90, 255),
}

-- win rate against the hero's own average, in points
local function wr_color(wr, base)
	local d = (wr - (base or 0.5)) * 100
	if d >= 5 then return SCALE[1] end
	if d >= 2 then return SCALE[2] end
	if d > -2 then return SCALE[3] end
	if d > -5 then return SCALE[4] end
	return SCALE[5]
end

-- how often players take it when it's offered
local function pick_color(rate)
	if rate >= 0.4 then return SCALE[1] end
	if rate >= 0.2 then return SCALE[2] end
	if rate >= 0.1 then return SCALE[3] end
	if rate >= 0.05 then return SCALE[4] end
	return SCALE[5]
end

local function offer_tags(v, row, tags)
	if row and row.wr and row.bought >= 2 then
		tags[#tags + 1] = {STATS.pct(row.wr), S.win_word, wr_color(row.wr, v.data.wr), note = string.format(S.runs, row.bought)}
	end
	if row and row.take_rate and row.offered >= 5 then
		tags[#tags + 1] = {STATS.pct(row.take_rate), S.picked_word, pick_color(row.take_rate)}
	end
	return tags
end

-- the core item a card counts toward: itself, or a core item it's a part of
---@return table? step build path entry
---@return boolean? part true when the card is only a part
local function core_of(v, item)
	if not item then return nil end
	local direct = B.path_step(v, item)
	if direct then return direct, false end
	local parent, pshare, pdepth = B.core_part_of(item, v, shop.counts)
	if parent and (pdepth or 99) <= 2 then
		local step = B.path_step(v, parent) or {item = parent, share = pshare or 0.35}
		return step, true
	end
	return nil
end

local function item_tags(v, item, row)
	local tags = {}
	if not (v and item) then return tags end
	offer_tags(v, row or v.shop[item], tags)
	return tags
end

local function special_row(v, e)
	if not v then return nil end
	if e.aug then
		local name = STATS.match_augment(v, e.aug.ability, e.aug.lines or {})
		return name and v.scrolls[name]
	end
	return v.lto[e.item] or v.shop[e.item]
end

local function draw_card(offer, c, v)
	local r = offer.rect
	if not (r and r.w > 0) then return end
	local visual = offer.visual
	if not visual or visual.view ~= v or visual.aug_fit ~= offer.aug_fit then
		local core, part = core_of(v, offer.item)
		local label = core and (part and S.core_part .. " " .. upper(item_title(core.item))
			or string.format(S.core_share, math.floor(core.share * 100 + 0.5)))
		local tags = item_tags(v, offer.item)
		if offer.aug_fit == "great" then
			tags[#tags + 1] = {"+", S.aug_great, Color(120, 225, 120, 255)}
		elseif offer.aug_fit == "good" then
			tags[#tags + 1] = {"+", S.aug_good, GOLD}
		elseif offer.aug_fit == "curse" then
			tags[#tags + 1] = {"!", S.aug_curse, Color(235, 105, 100, 255)}
		elseif offer.aug_fit == "weak" and (offer.augments and #offer.augments > 0) then
			tags[#tags + 1] = {"·", S.aug_weak, Color(165, 165, 178, 255)}
		end
		visual = {view = v, aug_fit = offer.aug_fit, core = core, part = part, label = label, tags = tags}
		offer.visual = visual
	end
	-- owned items get no frame (cache per shop.counts table reference instead of rescanning every render frame)
	local core, part = visual.core, visual.part
	if core then
		if visual.counts_ref ~= shop.counts then
			visual.counts_ref = shop.counts
			visual.owned_zero = (B.same_count(shop.counts, offer.item) == 0)
		end
		if visual.owned_zero then
			if part then
				frame_rect(r.x + 1, r.y + 1, r.w - 2, r.h - 2, Color(GOLD.r, GOLD.g, GOLD.b, 130), 8, 1.5)
				ribbon(r, visual.label)
			else
				glow(r.x, r.y, r.w, r.h, GOLD, 8)
				frame_rect(r.x + 1, r.y + 1, r.w - 2, r.h - 2, GOLD, 8, 2.5)
				ribbon(r, visual.label)
			end
		end
	end
	local tags = visual.tags
	if #tags > 0 then tag_row(r.x + 12, r.y + r.h - 32, tags, c.bg, false, r.w - 24) end
	if offer.pinned and S.pinned_badge then
		local ps = measure(10, S.pinned_badge)
		local pw, ph = ps.x + 12, ps.y + 4
		local px, py = r.x + r.w - pw - 8, r.y + 8
		local pin_col = Color(115, 210, 255, 255)
		fill(px, py, pw, ph, Color(c.bg.r, c.bg.g, c.bg.b, 230), 4)
		frame_rect(px, py, pw, ph, pin_col, 4, 1)
		Render.Text(font, 10, S.pinned_badge, Vec2(px + 6, py + 2), pin_col)
	end
end

-- scroll and offer cards keep their price mid bottom edge, so numbers go in the corners
local function corner_cell(x, y, big, small, color, right)
	local bs = measure(12, big)
	local ss = measure(10, small)
	local w = math.max(bs.x, ss.x) + 12
	local cx = right and (x - w) or x
	fill(cx, y, w, 30, Color(14, 12, 18, 215), 5)
	Render.Text(font, 12, big, Vec2(cx + 6, y + 2), color)
	Render.Text(font, 10, small, Vec2(cx + 6, y + 16), Color(160, 160, 170, 255))
end

local function draw_special(e, c, v)
	local r = e.rect
	if not (r and r.w > 0) then return end
	local visual = e.visual
	if not visual or visual.view ~= v then
		local row = special_row(v, e)
		visual = {view = v, row = row}
		if row then
			if row.wr and row.bought >= 2 then
				visual.wr_pct = STATS.pct(row.wr)
				visual.wr_sub = S.win_word .. " · " .. string.format(S.runs, row.bought)
				visual.wr_col = wr_color(row.wr, v.data.wr)
			end
			if row.take_rate and row.offered >= 5 then
				visual.pk_pct = STATS.pct(row.take_rate)
				visual.pk_col = pick_color(row.take_rate)
			end
		end
		e.visual = visual
	end
	if not visual.row then return end
	local y = r.y + r.h - 36
	if visual.wr_pct then
		corner_cell(r.x + 8, y, visual.wr_pct, visual.wr_sub, visual.wr_col)
	end
	if visual.pk_pct then
		corner_cell(r.x + r.w - 8, y, visual.pk_pct, S.picked_word, visual.pk_col, true)
	end
end

--#region Build guide
local GUIDE_W, GUIDE_PAD = 300, 12

local function spell_icon(ability)
	if not ability or ability == "" then return nil end
	local base = ability:gsub("_dc$", "")
	-- Talents, seasonal stubs and augment ids never have real spell icons: skip them
	-- instead of letting Render.LoadImage spam engine FileSystem errors.
	if base:find("^special_bonus") or base:find("^seasonal_") or base:find("affix")
		or base:find("_dc_", 1, true) or base:find("abilitycooldown", 1, true)
		or base:find("abilitycastrange", 1, true) or base:find("abilitymanacost", 1, true) then
		return nil
	end
	return image("panorama/images/spellicons/" .. base .. "_png.vtex_c")
end

-- section title: small caps, centred, a line on each side
local function guide_title(x, y, w, text, caption)
	local s = measure(12, text)
	local cs = caption and measure(11, " · " .. caption) or Vec2(0, 0)
	local total = s.x + cs.x
	local left = x + w / 2 - total / 2
	Render.Text(font, 12, text, Vec2(left, y), Color(205, 205, 215, 255))
	if caption then Render.Text(font, 11, " · " .. caption, Vec2(left + s.x, y + 1), Color(140, 140, 150, 255)) end
	local ly = y + s.y / 2
	Render.Line(Vec2(x, ly), Vec2(left - 8, ly), Color(255, 255, 255, 30), 1)
	Render.Line(Vec2(left + total + 8, ly), Vec2(x + w, ly), Color(255, 255, 255, 30), 1)
	return 22
end

-- item pictures in rows, a small number under each; owned ones fade with a green edge
local function guide_items(x, y, w, list, draw, clip_bottom)
	local iw, ih, gap, row_h = 44, 32, 5, 50
	local per = math.max(1, math.floor((w + gap) / (iw + gap)))
	for i, e in ipairs(list) do
		local col, row = (i - 1) % per, math.floor((i - 1) / per)
		local ix, iy = x + col * (iw + gap), y + row * row_h
		if draw and (not clip_bottom or iy < clip_bottom) then
			local owned = (shop.counts[e.item] or 0) > 0
			-- souvenir pictures are square
			local dx, dw = e.square and (iw - ih) / 2 or 0, e.square and ih or iw
			draw_image(item_icon(e.item), ix + dx, iy, dw, ih, owned and 110 or 255)
			if owned then frame_rect(ix, iy, iw, ih, GOOD, 4, 1.5) end
			if e.note then
				local ns = measure(11, e.note)
				Render.Text(font, 11, e.note, Vec2(ix + iw / 2 - ns.x / 2, iy + ih + 2), e.color or Color(175, 175, 185, 255))
			end
		end
	end
	return math.ceil(#list / per) * row_h
end

local function guide_lists(v)
	local d = v.data
	local core = {}
	for _, step in pairs(v.path) do core[#core + 1] = step end
	table.sort(core, function(a, b) return a.round < b.round end)
	local core_items = {}
	for i = 1, math.min(#core, 12) do
		core_items[i] = {item = core[i].item, note = string.format("%d%%", math.floor(core[i].share * 100 + 0.5)), color = GOLD}
	end
	-- situational: other items held at the end, best win rate first, seen at least twice
	local extra = {}
	for _, it in ipairs(d.items or {}) do
		if not v.path[it.item] and it.n >= 2 and not it.item:find("^item_dark_carnival_") then extra[#extra + 1] = it end
	end
	table.sort(extra, function(a, b) return a.wr > b.wr end)
	local situational = {}
	for i = 1, math.min(#extra, 6) do
		local it = extra[i]
		situational[i] = {item = it.item, note = STATS.pct(it.wr), color = STATS.tone(it.wr, d.wr)}
	end
	local souvenirs = {}
	for _, sv in ipairs(d.souvenirs or {}) do
		if #souvenirs < 6 and sv.n >= 2 then
			souvenirs[#souvenirs + 1] = {item = "item_dark_carnival_relic_" .. sv.souvenir, note = STATS.pct(sv.wr), color = STATS.tone(sv.wr, d.wr),
				square = true}
		end
	end
	local augments = {}
	for _, a in ipairs(d.augments or {}) do
		if #augments < 4 and a.ability and a.n >= 2 then augments[#augments + 1] = a end
	end
	return core_items, situational, souvenirs, augments
end

-- the winners' first 20 points on abilities that are on the bar
local function guide_skills(hero, v)
	local steps, seen, spent = {}, {}, 0
	for _, name in ipairs(v.data.skill_order or {}) do
		local base = name:gsub("_dc$", "")
		local ability = STATS.bar[base] and NPC.GetAbility(hero, name)
		if ability and #steps < 20 then
			steps[#steps + 1] = name
			if not seen[name] then
				seen[name] = true
				spent = spent + Ability.GetLevel(ability)
			end
		end
	end
	return steps, spent
end

local guide_cache = {at = 0}

local function draw_guide(fr, c, v)
	local hero = Heroes.GetLocal()
	if not (v and hero) then return end
	local screen = Render.ScreenSize()
	local x = fr.x + fr.w + 14
	local w = math.min(GUIDE_W, screen.x - x - 10)
	if w < 220 then return end
	local inner = w - GUIDE_PAD * 2
	local now = os.clock()
	local g = guide_cache
	if now >= g.at or g.v ~= v or g.x ~= x or g.inner ~= inner then
		g = {at = now + 0.5, v = v, x = x, inner = inner}
		g.core, g.situational, g.souvenirs, g.augments = guide_lists(v)
		g.steps, g.spent = guide_skills(hero, v)
		local diff = v.key == "all" and S.all_diff or STATS.difficulty_name(v.key, S == TEXT.ru)
		g.sub = string.format("%s · %s %s · " .. S.games_n, diff, STATS.pct(v.data.wr), S.win_word, v.data.games)
		g.aug_rows = {}
		for _, a in ipairs(g.augments) do
			local host = a.hosts and a.hosts[1]
			local text_w = inner - 34 - (host and 40 or 0)
			local label = a.label or a.augment
			while #label > 1 and measure(12, label).x > text_w do label = label:sub(1, -2) end
			g.aug_rows[#g.aug_rows + 1] = {
				ability = a.ability, host = host, label = label,
				wr_text = STATS.pct(a.wr) .. " " .. S.win_word,
				wr_col = STATS.tone(a.wr, v.data.wr),
			}
		end
		guide_cache = g
	end
	local core, situational, souvenirs, aug_rows, steps, spent = g.core, g.situational, g.souvenirs, g.aug_rows or {}, g.steps, g.spent

	local function layout(draw, clip_bottom)
		local y = fr.y + GUIDE_PAD
		local ix = x + GUIDE_PAD
		if draw and y < clip_bottom then
			Render.Text(font, 15, S.guide, Vec2(ix, y), GOLD)
			Render.Text(font, 11, g.sub, Vec2(ix, y + 20), Color(165, 165, 175, 255))
		end
		y = y + 42
		if #core > 0 then
			if draw and y < clip_bottom then guide_title(ix, y, inner, S.core_items, S.of_winners) end
			y = y + 22
			y = y + guide_items(ix, y, inner, core, draw, clip_bottom) + 4
		end
		if #situational > 0 then
			if draw and y < clip_bottom then guide_title(ix, y, inner, S.situational, S.wr_caption) end
			y = y + 22
			y = y + guide_items(ix, y, inner, situational, draw, clip_bottom) + 4
		end
		if #aug_rows > 0 then
			if draw and y < clip_bottom then guide_title(ix, y, inner, S.augments_title) end
			y = y + 22
			for _, a in ipairs(aug_rows) do
				if draw and y < clip_bottom then
					draw_image(spell_icon(a.ability), ix, y, 26, 26)
					Render.Text(font, 12, a.label, Vec2(ix + 34, y + 1), Color(225, 225, 230, 255))
					Render.Text(font, 11, a.wr_text, Vec2(ix + 34, y + 15), a.wr_col)
					if a.host then draw_image(item_icon(a.host), ix + inner - 36, y + 1, 36, 26) end
				end
				y = y + 32
			end
			y = y + 4
		end
		if #souvenirs > 0 then
			if draw and y < clip_bottom then guide_title(ix, y, inner, S.souvenirs_title, S.wr_caption) end
			y = y + 22
			y = y + guide_items(ix, y, inner, souvenirs, draw, clip_bottom) + 4
		end
		if #steps > 0 then
			if draw and y < clip_bottom then guide_title(ix, y, inner, S.skills_title) end
			y = y + 22
			local size, gap = 24, 3
			local per = math.min(10, math.floor((inner + gap) / (size + gap)))
			for i, name in ipairs(steps) do
				local col, row = (i - 1) % per, math.floor((i - 1) / per)
				local sx, sy = ix + col * (size + gap), y + row * (size + 16)
				if draw and sy < clip_bottom then
					local done = i <= spent
					draw_image(spell_icon(name), sx, sy, size, size, done and 90 or 255)
					if i == spent + 1 then frame_rect(sx - 1, sy - 1, size + 2, size + 2, GOLD, 4, 2) end
					local n = tostring(i)
					local ns = measure(10, n)
					Render.Text(font, 10, n, Vec2(sx + size / 2 - ns.x / 2, sy + size + 1), Color(150, 150, 160, 255))
				end
			end
			y = y + math.ceil(#steps / per) * (size + 16)
		end
		return y + GUIDE_PAD - fr.y
	end

	-- stop above the stash, which sits under the shop's right edge
	if not g.h then g.h = math.min(layout(false), fr.h - 70) end
	local h = g.h
	if h <= 0 then return end
	fill(x, fr.y, w, h, Color(18, 16, 24, 242), 10)
	frame_rect(x, fr.y, w, h, Color(255, 255, 255, 22), 10, 1)
	Render.PushClip(Vec2(x, fr.y), Vec2(x + w, fr.y + h), true)
	layout(true, fr.y + h)
	Render.PopClip()
end
--#endregion

--#region Sockets
-- the socket grid only fills while it is open
local GEAR_RARITY = {Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Mythical = 4, Legendary = 5, Ancient = 6, Divine = 7, Immortal = 8, Eldritch = -3}
local sockets = {next = 0, view = nil}

-- a closed grid only fades and keeps its cells, classes and bounds; ShowGrid + IsVisible are both checked
local function grid_open()
	local grid = find("InventoryAugmentGrid")
	if not grid then return false end
	local ok_val, val = pcall(grid.IsValid, grid)
	if not (ok_val and val) then return false end
	local ok_v, vis = pcall(grid.IsVisible, grid)
	local ok_s, shown = pcall(grid.HasClass, grid, "ShowGrid")
	return ok_v and vis and ok_s and shown
end

---@param force boolean? read it even though we can't tell it's open (right after a scroll buy, it is)
local function read_grid(force)
	local grid = find("InventoryAugmentGrid")
	if not grid or not (force or grid_open()) then return nil end
	local rows = grid:FindChildTraverse("InventoryGrid")
	if not rows or rows:GetChildCount() == 0 then return nil end
	local cells, slot = {}, 0
	for r = 0, rows:GetChildCount() - 1 do
		local row = rows:GetChild(r)
		for c = 0, row and row:GetChildCount() - 1 or -1 do
			local cell = row:GetChild(c)
			if cell then
				local entry = {slot = slot, rect = bounds(cell), sockets = {}}
				local holder = cell:FindChildTraverse("CellSockets")
				for s = 0, holder and holder:GetChildCount() - 1 or -1 do
					local gear = holder:GetChild(s)
					if gear and gear:IsVisible() then
						local sock = {index = s, rect = bounds(gear), empty = gear:HasClass("EmptySocket"), panel = gear}
						each_child(gear, function(p)
							if p:GetID() == "AugmentGear" then
								for name, level in pairs(GEAR_RARITY) do
									if p:HasClass(name) then sock.rarity = level end
								end
							elseif p:GetID() == "AugmentAbilityImage" and not sock.ability then
								local src = image_src(p)
								sock.ability = src and src:match("spellicons/([%w_]+)%.png")
							end
						end)
						entry.sockets[#entry.sockets + 1] = sock
					end
				end
				cells[#cells + 1] = entry
				slot = slot + 1
			end
		end
	end
	local title = grid:FindChildTraverse("TitleAugmentDetails")
	local placing = title and title:IsVisible() and read_augment(title) or nil
	return {cells = cells, placing = placing, rect = bounds(grid)}
end
B.read_grid = read_grid

-- empty socket on the best long-term equipped item, else swap out a weaker augment, else park in the backpack
local function socket_advice(view, prof)
	local hero = Heroes.GetLocal()
	local v = B.stats_view()
	local new = view.placing and augment_worth(view.placing, nil, prof, v, inventory_state(prof, v)) or nil
	local place, place_keep, park, park_keep, swap
	for _, cell in ipairs(view.cells) do
		local item = hero and NPC.GetItemByIndex(hero, cell.slot)
		local name = item and Ability.GetName(item)
		local keep = name and B.keep_score(name, prof, v, view.placing) or 0
		local equipped = cell.slot <= 5
		cell.inactive = false
		for _, sock in ipairs(cell.sockets) do
			if sock.empty then
				if equipped and (not place or keep > place_keep) then place, place_keep = {cell = cell, sock = sock}, keep end
				if not equipped and (not park or keep > park_keep) then park, park_keep = {cell = cell, sock = sock}, keep end
			else
				if not equipped then cell.inactive = true end
				if equipped and new then
					sock.worth = augment_worth({ability = sock.ability or "", rarity = sock.rarity or 1, lines = {}}, name, prof, v)
					if sock.worth < new and (not swap or sock.worth < swap.sock.worth) then swap = {cell = cell, sock = sock} end
				end
			end
		end
	end
	if not new then return nil end
	if place then return {kind = "place", target = place} end
	if swap then return {kind = "swap", target = swap} end
	if park then return {kind = "park", target = park} end
	return {kind = "keep"}
end

local function update_sockets()
	local now = os.clock()
	if now < sockets.next then return end
	sockets.next = now + 0.25
	local view = read_grid()
	if view then view.advice = socket_advice(view, hero_profile(B.stats_view())) end
	sockets.view = view
end

local function pill(x, y, text, color, bg)
	local s = measure(12, text)
	local w, h = s.x + 14, s.y + 6
	fill(x - w / 2, y, w, h, Color(bg.r, bg.g, bg.b, 245), h / 2)
	frame_rect(x - w / 2, y, w, h, color, h / 2, 1.5)
	Render.Text(font, 12, text, Vec2(x - s.x / 2, y + 3), color)
end

local function draw_sockets()
	local view = sockets.view
	if not view then return end
	if not grid_open() then sockets.view = nil; return end
	local tc = os.clock()
	if not sockets._style or tc >= (sockets._style_t or 0) then
		sockets._style = {accent = Menu.Style("primary"), bg = Menu.Style("additional_background")}
		sockets._style_t = tc + 0.50
	end
	local c = sockets._style
	-- augments in backpack items do nothing until the item is equipped
	for _, cell in ipairs(view.cells) do
		local r = cell.rect
		if cell.inactive and r then pill(r.x + r.w / 2, r.y + r.h - 22, S.sock_inactive, BAD, c.bg) end
	end
	local stats = view.placing and stats_view()
	local usual = stats and STATS.augments_for(stats, view.placing.ability or "")[1]
	local host = usual and usual.hosts and usual.hosts[1]
	local hero = host and Heroes.GetLocal()
	for _, cell in ipairs(hero and view.cells or {}) do
		local item = cell.slot <= 5 and NPC.GetItemByIndex(hero, cell.slot)
		local r = cell.rect
		if r and item and Ability.GetName(item) == host then
			glow(r.x, r.y, r.w, r.h, GOLD, 8)
			Render.Rect(Vec2(r.x - 3, r.y - 3), Vec2(r.x + r.w + 3, r.y + r.h + 3), GOLD, 8, Enum.DrawFlags.RoundCornersAll, 2)
			for _, sock in ipairs(cell.sockets) do
				local sr = sock.empty and sock.rect
				if sr then
					Render.Circle(Vec2(sr.x + sr.w / 2, sr.y + sr.h / 2), sr.w / 2 + 3, GOOD, 2.5)
					break
				end
			end
			pill(r.x + r.w / 2, r.y - 26, S.usually_on .. " · W " .. STATS.pct(usual.wr), GOLD, c.bg)
			return
		end
	end
	local advice = view.advice
	if not advice then return end
	if advice.kind == "keep" then
		local r = view.rect
		if r then pill(r.x + r.w / 2, r.y + r.h + 8, S.sock_keep, GOLD, c.bg) end
		return
	end
	local sock = advice.target.sock
	local r = sock.rect
	if not r then return end
	local color = advice.kind == "place" and GOOD or advice.kind == "swap" and GOLD or c.accent
	local cx, cy = r.x + r.w / 2, r.y + r.h / 2
	Render.Shadow(Vec2(r.x, r.y), Vec2(r.x + r.w, r.y + r.h), Color(color.r, color.g, color.b, 220), 18, r.w / 2,
		Enum.DrawFlags.ShadowCutOutShapeBackground)
	Render.Circle(Vec2(cx, cy), r.w / 2 + 3, color, 2.5)
	local label = advice.kind == "place" and S.sock_place or advice.kind == "swap" and S.sock_swap or S.sock_park
	pill(cx, r.y - 26, label, color, c.bg)
end
--#endregion

local function draw_shop()
	if not B.shop_panel_visible() then return end
	local profile_started = shop.profile_start()
	local tc = os.clock()
	local dc = shop._draw_c
	if not dc or tc >= dc.at then
		local frame = find("ShopFrame", true)
		dc = {
			at = tc + 0.20,
			c = {accent = Menu.Style("primary"), bg = Menu.Style("additional_background"), shadow = Menu.Style("shadow")},
			v = stats_view(),
			fr = frame and bounds(frame) or nil,
			show_guide = (ui.custom_guide and ui.custom_guide:Get()) == true,
		}
		shop._draw_c = dc
	end
	local c, v = dc.c, dc.v
	for _, offer in ipairs(shop.offers) do draw_card(offer, c, v) end
	for _, e in ipairs(shop.specials.scrolls or {}) do draw_special(e, c, v) end
	for _, e in ipairs(shop.specials.offers or {}) do draw_special(e, c, v) end
	if dc.fr and dc.show_guide then draw_guide(dc.fr, c, v) end
	shop.profile_finish("draw", profile_started)
end
--#endregion

--#region Event NPCs
local function npc_choice(npc)
	local short = npc:gsub("^npc_dota_dark_carnival_funhouse_event_npc_", "")
	local hero = Heroes.GetLocal()
	local ranged = hero and NPC.IsRanged(hero)
	local hints = S.npc_hint
	if short == "tubby" then return ranged and hints.tubby_ranged or hints.tubby_melee, ranged and "tubby_gold" or "tubby_grow" end
	if short == "tonko" then
		return is_caster() and hints.tonko_caster or hints.tonko_other, is_caster() and "tonko_aoe_bonus" or "tonko_cooldown_reduction"
	end
	if short == "zappy" then
		return is_caster() and hints.zappy_caster or hints.zappy_other, is_caster() and "zappy_spell_amp" or "zappy_magic_resistance"
	end
	local keys = {
		scroll_dealer = "scroll_dealer_random_affix", ogre_magi = "ogre_magi_random_gold", bashy = "bashy_gold",
		splashy = "splashy_gold", augment_smith = "augment_smith_fill", augment_tuner = "augment_tuner_reroll",
		ditto = "ditto_duplicate", doozy = "doozy_universal_amplifier", egg_keeper = "egg_keeper_take_egg",
		rubick = "rubick_buy_item_dark_carnival_tome_of_aghanim",
	}
	return hints[short], keys[short]
end

-- souvenirs whose title is also a shop item's; the title table keeps the shop item
local SOUVENIR_BY_TITLE = {
	["BLOCK OF CHEESE"] = "block_of_cheese",
	["БЛОК СЫРА"] = "block_of_cheese",
	["СЫРНЫЙ БЛОК"] = "block_of_cheese",
	["FLIGHTLESS TACHI"] = "kazurai_katana",
	["PHOENIX ASH"] = "supernova",
	["ПЕПЕЛ ФЕНИКСА"] = "supernova",
	["PYREBRAND"] = "pyrebrand",
}

-- read from the title label; the picture is a DOTAItemImage and won't give up its item
local function card_souvenir(card)
	local has_picture, relic = false, nil
	each_child(card, function(p)
		if not p:IsVisible() then return false end
		if p:GetID() == "EventOptionSouvenirImage" then has_picture = true end
		if relic then return end
		local text = text_of(p)
		relic = text and SOUVENIR_BY_TITLE[upper(text)]
		local item = not relic and item_by_title(text)
		if item and item:find("^item_dark_carnival_relic_") then relic = item:gsub("^item_dark_carnival_relic_", "") end
	end)
	return has_picture and relic or nil
end

local function souvenir_stats(v, relic)
	if not v then return nil end
	local kind = dialog and STATS.npc_kind(dialog.npc)
	local o = (kind and v.dialogs[kind] or {})[relic] or (v.dialogs.DoorPrize or {})[relic]
	local held = v.souvenirs[relic]
	local st = {wr = held and held.wr, runs = held and held.n or 0, pick = o and o.offered >= 3 and o.pick_rate or nil}
	if st.runs < 2 and not st.pick then return nil end
	return st
end

-- replay data beats the tier list; the tier list only decides when no card has data.
-- When Achievement Souvenir mode is on, uncollected souvenirs always take priority over already collected ones.
local function best_souvenir(dialog_panel)
	local best, best_points, best_panel
	local best_new, best_new_points, best_new_panel
	local v = stats_view()
	local ach_sv = ACH.souvenir_mode()
	each_child(dialog_panel, function(p)
		if not (p:GetID() or ""):match("^EventOption%d+$") then return end
		local relic = card_souvenir(p)
		local tier = relic and SOUVENIR_TIER[relic]
		local points = tier and TIER_POINTS[tier] or (relic and 1) or 0
		local st = relic and souvenir_stats(v, relic)
		if st then
			points = 10 + (st.pick or 0) * 5
			-- a handful of runs barely counts: 4 runs once beat 70 just by luck
			if st.wr and st.runs >= 2 then points = points + (st.wr - v.data.wr) * 100 * st.runs / (st.runs + 25) end
		end
		if relic then
			if not best_points or points > best_points then best, best_points, best_panel = relic, points, p end
			if ach_sv and not ACH.has_souvenir(relic) then
				if not best_new_points or points > best_new_points then best_new, best_new_points, best_new_panel = relic, points, p end
			end
		end
		return false
	end)
	if ach_sv and best_new then
		return best_new, best_new_points, best_new_panel
	end
	return best, best_points, best_panel
end

local function option_class(panel, cls)
	local ok, val = pcall(B._pclass, panel, cls)
	return ok and val == true
end

local function card_text(card)
	local parts = {}
	each_child(card, function(p)
		if not p:IsVisible() then return false end
		local t = text_of(p)
		if t and t ~= "" then parts[#parts + 1] = upper(t) end
	end)
	return table.concat(parts, " ")
end

local function card_is_souvenir(card)
	local pic = false
	each_child(card, function(p)
		local id = p:GetID() or ""
		if id == "EventOptionSouvenirImage" or id == "EventOptionSouvenir" then pic = true end
	end)
	return pic or option_class(card, "SouvenirVisible") or card_souvenir(card) ~= nil
end

local function card_has_augment(card)
	local img = false
	each_child(card, function(p)
		if (p:GetID() or "") == "EventOptionAugmentImage" and p:IsVisible() then img = true end
	end)
	return img or option_class(card, "AugmentVisible")
end

local function card_rarity(card)
	local best = 0
	each_child(card, function(p)
		for name, level in pairs(GEAR_RARITY) do
			if level > 0 and level > best and option_class(p, name) then best = level end
		end
	end)
	return best
end

-- Door Prize / Crumpy: with Training Scope an augment upgrades what we already built,
-- while one more souvenir is usually a downgrade. Pick the best augment card.
local function augment_prize_card(dialog_panel)
	local best, best_score = nil, -1
	each_child(dialog_panel, function(p)
		if not (p:GetID() or ""):match("^EventOption%d+$") then return end
		if card_is_souvenir(p) then return false end
		local txt = card_text(p)
		local is_aug = card_has_augment(p)
		-- A "random souvenir" card may mention rare/legendary in its own rarity text;
		-- never mistake it for the augment option.
		if not is_aug and (txt:find("SOUVENIR", 1, true) or txt:find("СУВЕНИР", 1, true)) then
			return false
		end
		if not is_aug then
			-- Fallback for localized/renamed cards: any non-souvenir option that talks
			-- about an augment or a rare/legendary prize.
			is_aug = txt:find("AUGMENT", 1, true) or txt:find("ПРИМОЧ", 1, true) or txt:find("АФФИКС", 1, true)
				or txt:find("RARE", 1, true) or txt:find("LEGEND", 1, true)
				or txt:find("РЕДК", 1, true) or txt:find("ЛЕГЕНД", 1, true)
		end
		if is_aug then
			local score = card_rarity(p) * 10
			if txt:find("LEGEND", 1, true) or txt:find("ЛЕГЕНД", 1, true) then score = score + 3 end
			if txt:find("RARE", 1, true) or txt:find("РЕДК", 1, true) then score = score + 2 end
			if score > best_score then best, best_score = p, score end
		end
		return false
	end)
	return best
end

local function option_panel(dialog_panel, key)
	local titles = key and OPTION_TITLES[key]
	if not titles then return nil end
	local exact, partial
	each_child(dialog_panel, function(p)
		local t = text_of(p)
		if not t or t == "" then return end
		local ut = upper(t)
		for _, want in ipairs(titles) do
			if want and want ~= "" then
				if t == want or ut == upper(want) then
					exact = p
					return false
				elseif not partial and #want >= 4 and ut:find(upper(want), 1, true) then
					partial = p
				end
			end
		end
	end)
	local found = exact or partial
	-- walk up to the option card so the frame goes around the whole thing
	for _ = 1, 16 do
		if not found then break end
		local ok_v, val = pcall(B._pvalid, found)
		if not (ok_v and val) then found = nil; break end
		local ok_id, fid = pcall(B._pid, found)
		if ok_id and type(fid) == "string" and fid:match("^EventOption%d+$") then break end
		local ok_p, par = pcall(B._pparent, found)
		found = ok_p and par or nil
	end
	if found then
		local ok_id, fid = pcall(B._pid, found)
		if not (ok_id and type(fid) == "string" and fid:match("^EventOption%d+$")) then found = nil end
	end
	return found
end

-- the option card advice points at; shared with draw_npc and self-play
local function npc_target(panel)
	local dnpc = (dialog and type(dialog.npc) == "string") and dialog.npc or ""
	if dnpc == "" then return nil, nil end
	local hint, key = npc_choice(dnpc)
	local relic, points, souvenir_panel
	-- souvenir pictures linger in the dialog panel; Crumpy's event calls him souvenir_dealer
	if dnpc:find("door_prize", 1, true) or dnpc:find("crumpy", 1, true) or dnpc:find("souvenir_dealer", 1, true) then
		-- Training Scope is already the win condition: an offered rare/legendary augment
		-- upgrades it / Assassinate, while another souvenir just dilutes the build.
		if training_scope_owned() then
			local aug_card = augment_prize_card(panel)
			if aug_card then return aug_card, S.npc_hint.scope_augment end
		end
		relic, points, souvenir_panel = best_souvenir(panel)
	end
	if relic and points and points > 0 then
		local tier
		for letter, value in pairs(TIER_POINTS) do if value == points then tier = letter end end
		hint = string.format(S.npc_hint.souvenir, item_title(relic), tier or "?")
		local target = souvenir_panel
		for _ = 1, 16 do
			if not target then break end
			local ok_v, val = pcall(B._pvalid, target)
			if not (ok_v and val) then target = nil; break end
			local ok_id, tid = pcall(B._pid, target)
			if ok_id and type(tid) == "string" and tid:match("^EventOption%d+$") then break end
			local ok_p, par = pcall(B._pparent, target)
			target = ok_p and par or nil
		end
		if target then
			local ok_id, tid = pcall(B._pid, target)
			if not (ok_id and type(tid) == "string" and tid:match("^EventOption%d+$")) then target = nil end
		end
		return target, hint
	end
	if dnpc:find("egg_keeper", 1, true) or dnpc:find("egg", 1, true) then
		local egg_opt = option_panel(panel, "egg_keeper_turn_in_egg") or option_panel(panel, "egg_keeper_take_egg")
		if egg_opt then return egg_opt, hint end
		-- Fallback: pick the first visible non-leave option card in Egg Keeper's dialog
		local leave_re = {"LEAVE", "DECLINE", "NO THANKS", "NEVERMIND", "CANCEL", "CLOSE", "REFUSE", "PASS",
			"УЙТИ", "ОТКАЗ", "НЕ НАДО", "ОТМЕНА", "ЗАКРЫТЬ", "ПОКИНУТЬ", "ОСТАВИТЬ", "НЕТ"}
		local fallback_opt
		each_child(panel, function(p)
			if fallback_opt or not p:IsVisible() then return false end
			local id = p:GetID() or ""
			if not id:match("^EventOption%d+$") then return end
			local is_leave = false
			each_child(p, function(c)
				if is_leave or not c:IsVisible() then return false end
				local t = text_of(c)
				if t and t ~= "" then
					local ut = upper(t)
					for _, w in ipairs(leave_re) do
						if ut:find(w, 1, true) then is_leave = true break end
					end
				end
			end)
			if not is_leave then fallback_opt = p end
			return false
		end)
		if fallback_opt then return fallback_opt, hint end
	end
	return option_panel(panel, key), hint
end

-- self-play reads "entindex:option" from dc_shared/npc_pick
local published = nil
local publish_next = 0
-- Safe dismiss finder for destructive NPCs (Scrappy / Life Broker):
-- returns Leave/Decline option index, 0 when option 0 is clearly not an item/trade card,
-- or -1 when EventOption0 looks destructive so self-play walks away without breaking gear/lives.
function B.safe_dismiss_index(panel)
	local leave_words = {"LEAVE", "DECLINE", "WALK AWAY", "NO THANKS", "NEVERMIND", "NEVER MIND",
		"NOTHING", "CANCEL", "SKIP", "CLOSE", "PASS", "BACK", "GOODBYE", "KEEP",
		"УЙТИ", "ОТКАЗА", "НИЧЕГО", "НЕ НАДО", "ОТМЕНА", "ПРОПУСТ", "ЗАКРЫТЬ", "НАЗАД",
		"ПОКИНУТЬ", "НЕ ТРОГАТЬ", "ОСТАВИТЬ", "ДО СВИД"}
	local danger_words = {"SCRAP", "DISMANTLE", "DESTROY", "SALVAGE", "TRADE", "SACRIFICE", "SELL",
		"РАЗОБРА", "СЛОМА", "УНИЧТОЖ", "УТИЛИЗ", "ОБМЕН", "ПРОДА", "ОТДАТЬ ЖИЗН", "ПОЖЕРТВ"}
	local opt0_danger = false
	local leave_idx
	each_child(panel, function(p)
		if not p:IsVisible() then return false end
		local id = p:GetID() or ""
		local idx = tonumber(id:match("^EventOption(%d+)$"))
		if not idx then return end
		local has_leave, has_danger = false, false
		each_child(p, function(c)
			if not c:IsVisible() then return false end
			local t = text_of(c)
			if not t or t == "" then return end
			local ut = upper(t)
			if item_by_title(t) then has_danger = true end
			for _, w in ipairs(danger_words) do
				if ut:find(w, 1, true) then has_danger = true break end
			end
			for _, w in ipairs(leave_words) do
				if ut:find(w, 1, true) then has_leave = true break end
			end
		end)
		if idx == 0 and has_danger and not has_leave then opt0_danger = true end
		if has_leave and not has_danger and not leave_idx then leave_idx = idx end
		return false
	end)
	if leave_idx ~= nil then return leave_idx end
	return opt0_danger and -1 or 0
end

local function publish_npc_pick()
	local now = os.clock()
	if now < publish_next then return end
	publish_next = now + 0.25
	local panel = find("EventNPCDialog")
	local text = ""
	if dialog and B.npc_panel_visible(panel) then
		local npc_name = dialog.npc or ""
		if npc_name:find("scrappy", 1, true) or npc_name:find("life_broker", 1, true) then
			text = string.format("%d:%d", dialog.entindex or -1, B.safe_dismiss_index(panel))
		else
			local target = npc_target(panel)
			local index = target and tonumber((target:GetID() or ""):match("^EventOption(%d+)$"))
			if index then
				text = string.format("%d:%d", dialog.entindex or -1, index)
			elseif npc_name:find("augment_tuner", 1, true) and (now - (dialog.opened or now)) >= 0.65 then
				-- Avoid stalling AFK on unrecognized localized augment_tuner options: pick safe dismiss right away
				text = string.format("%d:%d", dialog.entindex or -1, B.safe_dismiss_index(panel))
			end
		end
	end
	if text ~= published then
		published = text
		Config.WriteString("dc_shared", "npc_pick", text)
	end
end

local function souvenir_npc()
	local npc = dialog.npc
	return npc:find("door_prize", 1, true) or npc:find("crumpy", 1, true) or npc:find("souvenir_dealer", 1, true)
end

-- per card id: win rate, runs, pick rate
local function option_stats(panel)
	local v = stats_view()
	local kind, short = STATS.npc_kind(dialog.npc)
	local options = v and v.dialogs[kind] or {}
	local out = {}
	if short and short ~= "" then
		for key in pairs(OPTION_TITLES) do
			if key:sub(1, #short + 1) == short .. "_" then
				local card = option_panel(panel, key)
				local o = card and options[key:sub(#short + 2)]
				if o then
					out[card:GetID()] = {wr = o.wr, runs = o.picked or 0, pick = o.offered >= 3 and o.pick_rate or nil}
				end
			end
		end
	end
	if souvenir_npc() then
		each_child(panel, function(p)
			if not (p:GetID() or ""):match("^EventOption%d+$") then return end
			local relic = card_souvenir(p)
			if relic then out[p:GetID()] = souvenir_stats(v, relic) or {none = true} end
			return false
		end)
	end
	return out, v
end

-- a strip along the bottom of an option card: big numbers, small words under them
local function option_strip(r, st, v, bg)
	if st.none then
		local text = S.no_data
		local ts = measure(12, text)
		local x, y = r.x + r.w / 2 - ts.x / 2 - 10, r.y + r.h - ts.y - 26
		fill(x, y, ts.x + 20, ts.y + 10, Color(bg.r, bg.g, bg.b, 200), 6)
		Render.Text(font, 12, text, Vec2(x + 10, y + 5), Color(150, 150, 160, 255))
		return
	end
	local cells = {}
	if st.wr and st.runs >= 2 then
		local sure = st.runs >= STATS.MIN_BUYS
		cells[#cells + 1] = {big = STATS.pct(st.wr), small = string.format(S.win_runs, st.runs),
			color = sure and v and STATS.tone(st.wr, v.data.wr) or STATS.PLAIN}
	end
	if st.pick then cells[#cells + 1] = {big = STATS.pct(st.pick), small = S.picked_word, color = GOLD} end
	if #cells == 0 then return end
	local h = 44
	local x, y, w = r.x + 10, r.y + r.h - h - 14, r.w - 20
	fill(x, y, w, h, Color(bg.r, bg.g, bg.b, 235), 8)
	local cw = w / #cells
	for i, cell in ipairs(cells) do
		local cx = x + (i - 0.5) * cw
		local bs = measure(17, cell.big)
		Render.Text(font, 17, cell.big, Vec2(cx - bs.x / 2, y + 5), cell.color)
		local ss = measure(11, cell.small)
		Render.Text(font, 11, cell.small, Vec2(cx - ss.x / 2, y + 27), Color(165, 165, 175, 255))
		if i > 1 then Render.Line(Vec2(x + (i - 1) * cw, y + 9), Vec2(x + (i - 1) * cw, y + h - 9), Color(255, 255, 255, 25), 1) end
	end
end

-- the pick glows gold with a ribbon on top; the rest step back
local function mark_best(r)
	glow(r.x, r.y, r.w, r.h, GOLD, 10)
	frame_rect(r.x - 2, r.y - 2, r.w + 4, r.h + 4, GOLD, 10, 2.5)
	local s = measure(13, S.best_pick)
	local w, h = s.x + 26, s.y + 10
	local x, y = r.x + r.w / 2 - w / 2, r.y - h / 2
	fill(x, y, w, h, GOLD, h / 2)
	Render.Text(font, 13, S.best_pick, Vec2(x + 13, y + 5), Color(30, 22, 10, 255))
end

local npc_view = {at = 0, cards = {}}

local function read_npc_view(panel)
	local now = os.clock()
	if now < npc_view.at and npc_view.panel == panel then
		local all_ok = true
		for _, c in ipairs(npc_view.cards or {}) do
			local ok_v, valid = pcall(B._pvalid, c.panel)
			if not (ok_v and valid) then all_ok = false; break end
		end
		if all_ok and npc_view.target then
			local ok_t, tvalid = pcall(B._pvalid, npc_view.target)
			if not (ok_t and tvalid) then all_ok = false end
		end
		if all_ok then return npc_view end
	end
	local target, hint = npc_target(panel)
	local stats, v = option_stats(panel)
	local cards = {}
	each_child(panel, function(p)
		local id = p:GetID() or ""
		if not id:match("^EventOption%d+$") then return end
		if p:IsVisible() then cards[#cards + 1] = {id = id, panel = p} end
		return false
	end)
	local ok_tid, tid = false, nil
	if target then ok_tid, tid = pcall(B._pid, target) end
	npc_view = {at = now + 0.25, panel = panel, target = target, target_id = ok_tid and tid or nil, hint = hint, stats = stats, v = v, cards = cards}
	return npc_view
end

local function draw_npc()
	local panel = find("EventNPCDialog")
	if not B.npc_panel_visible(panel) then npc_view = {at = 0, cards = {}}; return end
	local tc = os.clock()
	if not npc_view._bg or tc >= (npc_view._bg_t or 0) then
		npc_view._bg = Menu.Style("additional_background")
		npc_view._bg_t = tc + 0.50
	end
	local bg = npc_view._bg
	local view = read_npc_view(panel)
	local target_id, hint = view.target_id, view.hint
	for _, card in ipairs(view.cards) do
		local r = bounds(card.panel)
		if r and r.w > 0 then
			if target_id and card.id ~= target_id then fill(r.x, r.y, r.w, r.h, Color(0, 0, 0, 110), 8) end
			if view.stats[card.id] then option_strip(r, view.stats[card.id], view.v, bg) end
		end
	end
	local r = view.target and bounds(view.target)
	if r and r.w > 0 then mark_best(r) end
	-- souvenir cards say it all; other NPCs get the reason in a line under the dialog
	if hint and not souvenir_npc() then
		local pr = bounds(panel)
		if pr then
			local line = S.advice .. ": " .. hint
			local s = measure(14, line)
			local x, y = pr.x + pr.w / 2 - s.x / 2, pr.y + pr.h + 8
			fill(x - 10, y - 5, s.x + 20, s.y + 10, Color(bg.r, bg.g, bg.b, 235), 6)
			Render.Text(font, 14, line, Vec2(x, y), GOLD)
		end
	end
end
--#endregion

--#region Self-play buying
-- one purchase per step; one that doesn't move the gold gets one retry another way, then is skipped
local net = __require("assets.net")

local buyer = {next = 0, gold = nil, key = nil, misses = 0, way = 1, done = false, visit = nil, skip = {}, bought_at = {}}

local function selfplay_on()
	local w = PAGES.find(PAGES.autoplay, "Self-Play", "Enable")
	return w ~= nil and w:Get()
end

-- the augment riding on a part row, as the shop event wants it: id and level, or -1 for none
local function row_affix(part, way)
	local aug = part.augments and part.augments[1]
	if not aug or way > 1 then return -1, 0 end
	local name = aug.title and ITEM_BY_TITLE[upper(aug.title)]
	local id = name and ITEM_IDS[name]
	if not id then return -1, 0 end
	local lvl = (aug.rarity and aug.rarity > 0) and math.floor(aug.rarity) or 1
	return id, lvl
end

B.BUY_ROW_JS = [[
try {
  var root = $.GetContextPanel();
  if (root && root.IsValid && root.IsValid()) {
    var target = null;
    var walk = function(p, depth) {
      if (!p || depth > 5 || target) return;
      if (p.visible === false) return;
      var pt = p.paneltype || '';
      var pid = (p.id || '').toLowerCase();
      if (p !== root && (pt === 'Button' || pt === 'TextButton' || pid.indexOf('buy') !== -1 || pid.indexOf('purchase') !== -1 || pid.indexOf('button') !== -1)) {
        if (p.enabled !== false && (!p.BHasClass || !p.BHasClass('Disabled'))) {
          target = p;
          return;
        }
      }
      var n = p.GetChildCount ? p.GetChildCount() : 0;
      for (var i = 0; i < n; i++) walk(p.GetChild(i), depth + 1);
    };
    walk(root, 0);
    $.DispatchEvent('Activated', target || root, 'mouse');
  }
} catch (e) {}
]]

-- a bought scroll's augment is whichever index wasn't there before
-- Stores lowercased affix name as value (truthy for all set checks) so callers don't re-scan Abilities.GetAll().
function affix_set()
	local set = {}
	local list = Abilities.GetAll() or {}
	for i = 1, #list do
		local ab = list[i]
		local name = Ability.GetName(ab) or ""
		if name:find("^item_dark_carnival_affix_") then set[Entity.GetIndex(ab)] = name:lower() end
	end
	return set
end

function B.inv_signature()
	local hero = Heroes.GetLocal()
	if not hero then return "" end
	local parts = {}
	for slot = 0, 8 do
		local it = NPC.GetItemByIndex(hero, slot)
		parts[#parts + 1] = it and (slot .. ":" .. Ability.GetName(it)) or ""
	end
	return table.concat(parts, "|")
end

function B.count_owned(item_name)
	local hero = Heroes.GetLocal()
	if not (hero and item_name) then return 0 end
	local n = 0
	for slot = 0, 8 do
		local it = NPC.GetItemByIndex(hero, slot)
		if it and Ability.GetName(it) == item_name then n = n + 1 end
	end
	return n
end

function B.part_panel_valid(part)
	if not (part and part.panel) then return false end
	local ok_v, val = pcall(part.panel.IsValid, part.panel)
	return ok_v and val == true
end

function B.all_parts_buyable(offer)
	if not (offer and offer.parts and #offer.parts > 0 and offer.slot ~= nil) then
		return false, "нет списка частей"
	end
	local missing = 0
	for _, part in ipairs(offer.parts) do
		if not part.owned then
			missing = missing + 1
			local has_id = part.item ~= nil and ITEM_IDS[part.item] ~= nil
			local has_panel = B.part_panel_valid(part)
			if not has_id and not has_panel then
				if not part.item then
					return false, "не распознана часть #" .. tostring(part.index)
				end
				return false, "нет ITEM_ID для " .. tostring(part.item)
			end
			if part.index == nil then
				return false, "нет индекса части " .. tostring(part.item or "?")
			end
		end
	end
	if missing == 0 then return false, "все части уже есть" end
	return true, nil
end

function B.slots_can_fit(offer)
	local hero = Heroes.GetLocal()
	if not hero then return false, 0 end
	local main_free, bp_free, counts_now = 0, 0, {}
	for slot = 0, 5 do
		local it = NPC.GetItemByIndex(hero, slot)
		if not it then main_free = main_free + 1
		else local nm = Ability.GetName(it); if nm then counts_now[nm] = (counts_now[nm] or 0) + 1 end end
	end
	for slot = 6, 8 do
		local it = NPC.GetItemByIndex(hero, slot)
		if not it then bp_free = bp_free + 1
		else local nm = Ability.GetName(it); if nm then counts_now[nm] = (counts_now[nm] or 0) + 1 end end
	end
	local total_free = main_free + bp_free
	local non_recipe_missing, owned_parts, has_recipe_missing = 0, 0, false
	for _, part in ipairs(offer.parts or {}) do
		if part.owned then
			owned_parts = owned_parts + 1
		elseif part.recipe then
			has_recipe_missing = true
		else
			non_recipe_missing = non_recipe_missing + 1
		end
	end
	if non_recipe_missing == 0 then return true, total_free end
	-- Single final piece of an owned upgrade combines directly into the existing slot
	if non_recipe_missing == 1 and owned_parts > 0 then return true, total_free end
	-- Single item that immediately auto-combines with an already-owned sibling (e.g. Veil + Soul Booster -> Bloodstone)
	if non_recipe_missing == 1 and offer.item then
		local _, auto_comb = B.pair_upgrade_info(offer.item, counts_now, nil)
		if auto_comb then return true, total_free end
	end
	-- Without a separate recipe, buying the last component auto-combines all parts immediately (needs 1 fewer free slot!)
	local need_free = (not has_recipe_missing and non_recipe_missing >= 2) and (non_recipe_missing - 1) or non_recipe_missing
	return total_free >= need_free, total_free
end

function B.part_priority(part)
	local sc = part.price or 0
	for _, aug in ipairs(part.augments or {}) do
		if aug.fit == "great" then sc = sc + 5000
		elseif aug.fit == "good" then sc = sc + 1800
		elseif (aug.rarity or 1) < 0 then sc = sc - 2500 end
	end
	if part.price and part.old and part.price < part.old then sc = sc + 900 end
	return sc
end

-- Non-recipe parts first (great augment -> discounted -> most expensive); recipe strictly last & never while disabled
function B.next_unowned_part(offer, skip_idx, max_price)
	local best, best_sc
	local any_non_recipe = false
	local bought_at = (buyer and buyer.bought_at) or nil
	for _, part in ipairs(offer.parts or {}) do
		local bought_recently = bought_at and part.item and bought_at[part.item] and (os.clock() - bought_at[part.item]) < 2.6
		if not bought_recently and not part.owned and part.index ~= nil then
			local can_buy = (part.item and ITEM_IDS[part.item]) or B.part_panel_valid(part)
			if not part.recipe then
				any_non_recipe = true
				local p = part.price or 0
				if can_buy and part.index ~= skip_idx and not part.disabled and (not max_price or (p > 0 and p <= max_price)) then
					local sc = B.part_priority(part)
					if not best or sc > best_sc then best, best_sc = part, sc end
				end
			end
		end
	end
	if best then return best end
	-- Only allow buying the recipe once ALL non-recipe components are owned
	if any_non_recipe then return nil end
	for _, part in ipairs(offer.parts or {}) do
		if not part.owned and part.index ~= nil and part.index ~= skip_idx and not part.disabled then
			local can_buy = (part.item and ITEM_IDS[part.item]) or B.part_panel_valid(part)
			local p = part.price or 0
			if can_buy and (not max_price or (p > 0 and p <= max_price)) then
				return part
			end
		end
	end
	return nil
end

function B.find_offer(slot, item_name)
	for _, o in ipairs(shop.offers or {}) do
		if o.slot == slot and o.item == item_name then return o end
	end
	for _, o in ipairs(shop.offers or {}) do
		if o.item == item_name then return o end
	end
	return nil
end

-- Safe non-destructive swap if a strong completed item landed in backpack (6..8) while junk sits in main (0..5)
function B.try_swap_backpack()
	if B.swap_disabled or not selfplay_on() or shop_open() then return end
	local t = os.clock()
	if t < (B.swap_next or 0) then return end
	B.swap_next = t + 2.0
	local hero = Heroes.GetLocal()
	if not hero then return end

	-- Verify previous attempt once before trying anything else
	if B.pending_swap then
		local ps = B.pending_swap
		B.pending_swap = nil
		local cur = NPC.GetItemByIndex(hero, ps.dst)
		if cur and Entity.GetIndex(cur) == ps.idx then
			B.swap_fails = 0
			Log.Write(string.format("[Build] Переложил %s из рюкзака в слот %d вместо %s", ps.bp_name, ps.dst, ps.old_name))
		else
			B.swap_fails = (B.swap_fails or 0) + 1
			if B.swap_fails >= 3 then B.swap_disabled = true end
			return
		end
	end

	-- Check backpack slots 6..8 BEFORE reading Panorama grid so empty backpacks cost 0ms!
	local bp_cands = nil
	for slot = 6, 8 do
		local it = NPC.GetItemByIndex(hero, slot)
		if it then
			local name = Ability.GetName(it)
			local ok_r, is_rec = pcall(Item.IsRecipe, it)
			if not (ok_r and is_rec) and not B.is_raw_component(name) and not B.EARLY_JUNK[name] then
				bp_cands = bp_cands or {}
				bp_cands[#bp_cands + 1] = {slot = slot, item = it, name = name}
			end
		end
	end
	if not bp_cands then return end

	local v = B.stats_view()
	local prof = hero_profile(v)
	-- A Moon Shard sitting in the backpack is waiting to be consumed: pull it into an active
	-- slot in a safe moment, then B.consume_moon_shard() eats it and frees the slot.
	local moon_wanted = false
	if prof and prof.attacker then
		local pos_m = Entity.GetAbsOrigin(hero)
		if not pos_m or #fight.enemies(hero, pos_m, 900) == 0 then
			moon_wanted = true
		end
	end

	local boots_main = 0
	for slot = 0, 5 do
		local it = NPC.GetItemByIndex(hero, slot)
		local d = it and ITEM_DATA[Ability.GetName(it)]
		if d and d.boots then boots_main = boots_main + 1 end
	end

	-- Bonus value for already-socketed augments so augmented items (e.g. Mekansm w/ 2 gems) move out of backpack into 0..5!
	local sock_bonus = {}
	local gv = read_grid(true)
	if gv and gv.cells then
		for _, cell in ipairs(gv.cells) do
			local filled = 0
			for _, sk in ipairs(cell.sockets or {}) do
				if not sk.empty then
					filled = filled + ((sk.rarity or 1) >= 3 and 2 or 1)
				end
			end
			if filled > 0 then sock_bonus[cell.slot] = filled * 340 end
		end
	end

	local best_bp
	for _, bc in ipairs(bp_cands) do
		local k = B.keep_score(bc.name, prof, v, nil) + (sock_bonus[bc.slot] or 0)
		if moon_wanted and bc.name == "item_moon_shard" then k = k + 100000 end
		if not best_bp or k > best_bp.keep then
			best_bp = {slot = bc.slot, item = bc.item, name = bc.name, keep = k, boots = ITEM_DATA[bc.name] and ITEM_DATA[bc.name].boots == true}
		end
	end
	if not best_bp then return end

	local worst_main
	for slot = 0, 5 do
		local it = NPC.GetItemByIndex(hero, slot)
		if not it then
			worst_main = {slot = slot, name = "<empty>", keep = 0}
			break
		end
		local name = Ability.GetName(it)
		local is_b = ITEM_DATA[name] and ITEM_DATA[name].boots == true
		local k = B.keep_score(name, prof, v, nil) + (sock_bonus[slot] or 0)
		if best_bp.boots then
			if is_b and (not worst_main or k < worst_main.keep) then
				worst_main = {slot = slot, name = name, keep = k}
			end
		elseif not (is_b and boots_main <= 1) then
			if not worst_main or k < worst_main.keep then
				worst_main = {slot = slot, name = name, keep = k}
			end
		end
	end
	if not worst_main then return end
	if worst_main.name ~= "<empty>" and best_bp.keep < worst_main.keep + 350 then return end

	local item_idx = Entity.GetIndex(best_bp.item)
	local hero_idx = Entity.GetIndex(hero)
	local s_key = tostring(item_idx) .. ":" .. tostring(worst_main.slot)
	if B.swap_tried[s_key] then return end
	B.swap_tried[s_key] = true

	local hud = Panorama.GetPanelByName("DotaHud", false)
	if not (hud and hud:IsValid()) then return end
	local js = string.format(
		"try{var ot=(typeof dotaunitorder_t!=='undefined'&&dotaunitorder_t.DOTA_UNIT_ORDER_MOVE_ITEM)||19;var oi=(typeof PlayerOrderIssuer_t!=='undefined'&&PlayerOrderIssuer_t.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY)||3;if(typeof Game!=='undefined'&&Game.PrepareUnitOrders){Game.PrepareUnitOrders({OrderType:ot,TargetIndex:%d,AbilityIndex:%d,UnitIndex:%d,OrderIssuer:oi,Queue:false,ShowEffects:false});}}catch(e){}",
		math.floor(worst_main.slot), math.floor(item_idx), math.floor(hero_idx)
	)
	local ok_js = pcall(Engine.RunScript, js, hud)
	if ok_js then
		B.pending_swap = {dst = worst_main.slot, idx = item_idx, bp_name = best_bp.name, old_name = worst_main.name}
	end
end

-- Moon Shard is slotless value after the 6-item build is finished: hold it only long enough to
-- consume it for the permanent attack-speed bonus, freeing the slot for the next purchase/affix.
function B.consume_moon_shard()
	if not selfplay_on() then return false end
	local hero = Heroes.GetLocal()
	if not (hero and Entity.IsAlive(hero)) then return false end
	local t = os.clock()
	if t < (B.moon_next or 0) then return false end
	B.moon_next = t + 2.0
	local item = NPC.GetItem(hero, "item_moon_shard", true)
	if not item then return false end
	-- Only an active (0..5) Moon Shard can be cast; backpack actives are disabled.
	local active = false
	for slot = 0, 5 do
		local it = NPC.GetItemByIndex(hero, slot)
		if it and Entity.GetIndex(it) == Entity.GetIndex(item) then active = true break end
	end
	if not active then return false end
	local v = B.stats_view()
	local prof = hero_profile(v)
	if not (prof and prof.attacker) then return false end
	-- Don't burn the consume while a pack is already on top of us; between waves/shops is enough.
	local pos = Entity.GetAbsOrigin(hero)
	if pos and #fight.enemies(hero, pos, 700) > 0 then return false end
	local ok, castable = pcall(Ability.IsCastable, item, NPC.GetMana(hero))
	if ok and castable == false then return false end
	Ability.CastNoTarget(item, false, false, true, "dc_build")
	return true
end

B.REROLL_JS_1 = [[
try {
  var root = $.GetContextPanel();
  if (root && root.id !== 'RerollItem' && root.FindChildTraverse) {
    var found = root.FindChildTraverse('RerollItem');
    if (found) root = found;
  }
  if (root && root.IsValid && root.IsValid()) {
    var target = null;
    var walk = function(p, depth) {
      if (!p || depth > 5 || target) return;
      if (p.visible === false) return;
      var pt = p.paneltype || '';
      var pid = (p.id || '').toLowerCase();
      if (p !== root && (pt === 'Button' || pt === 'TextButton' || pid.indexOf('button') !== -1 || pid.indexOf('btn') !== -1)) {
        if (p.enabled !== false && (!p.BHasClass || !p.BHasClass('Disabled'))) {
          target = p;
          return;
        }
      }
      var n = p.GetChildCount ? p.GetChildCount() : 0;
      for (var i = 0; i < n; i++) walk(p.GetChild(i), depth + 1);
    };
    walk(root, 0);
    $.DispatchEvent('Activated', target || root, 'mouse');
  }
} catch (e) {}
]]

B.REROLL_JS_2 = [[
try {
  var root = $.GetContextPanel();
  if (root && root.id !== 'RerollItem' && root.FindChildTraverse) {
    var found = root.FindChildTraverse('RerollItem');
    if (found) root = found;
  }
  if (root && root.IsValid && root.IsValid()) {
    $.DispatchEvent('Activated', root, 'mouse');
    var n = root.GetChildCount ? root.GetChildCount() : 0;
    for (var i = 0; i < n; i++) {
      var ch = root.GetChild(i);
      if (ch && ch.visible !== false && ch.enabled !== false) {
        var pt = ch.paneltype || '';
        if (pt === 'Button' || pt === 'TextButton') {
          $.DispatchEvent('Activated', ch, 'keyboard');
          break;
        }
      }
    }
  }
} catch (e) {}
]]

function B.shop_signature()
	local parts = {}
	for _, o in ipairs(shop.offers or {}) do
		parts[#parts + 1] = tostring(o.item or "?") .. ":" .. tostring(o.cost or o.price or 0)
	end
	for _, e in ipairs((shop.specials and shop.specials.scrolls) or {}) do
		parts[#parts + 1] = "s:" .. tostring(e.aug and e.aug.ability or "?") .. ":" .. tostring(e.price or 0)
	end
	for _, e in ipairs((shop.specials and shop.specials.offers) or {}) do
		parts[#parts + 1] = "o:" .. tostring(e.item or "?") .. ":" .. tostring(e.price or 0)
	end
	parts[#parts + 1] = "r:" .. tostring(shop.specials and shop.specials.reroll or -1)
	return table.concat(parts, "|")
end

function B.free_total_slots()
	local hero = Heroes.GetLocal()
	if not hero then return 0 end
	local free = 0
	for slot = 0, 8 do
		if not NPC.GetItemByIndex(hero, slot) then free = free + 1 end
	end
	return free
end

-- NOTE: dispatch Activated ONCE only (double-dispatching on child + parent toggles pin ON then OFF!).
B.TOGGLE_PIN_JS = [[
try {
  var p = $.GetContextPanel();
  if (p && p.IsValid && p.IsValid()) {
    var target = p;
    var pt = p.paneltype || '';
    if (pt !== 'Button' && pt !== 'ToggleButton' && p.GetChildCount) {
      var n = p.GetChildCount();
      for (var i = 0; i < n; i++) {
        var ch = p.GetChild(i);
        if (ch && ch.visible !== false) {
          var ct = ch.paneltype || '';
          if (ct === 'Button' || ct === 'ToggleButton') { target = ch; break; }
        }
      }
    }
    $.DispatchEvent('Activated', target, 'mouse');
  }
} catch (e) {}
]]

-- Auto-click helper for "CRAFTABLE FROM INVENTORY:" recipe buttons (fallback when recipe ID is unknown)
B.BUY_CRAFT_JS = [[
(function() {
try {
  var root = $.GetContextPanel();
  var badRe = /(life|reroll|refresh|replace|tome|socket|scroll|enchant|lock|pin|tool|жизн|обнов|переброс|заменит|сменит|свиток|свитк|сокет|ячейк|реролл|книг|фолиант|примочк|закреп)/i;
  var isBad = function(p) {
    if (!p) return false;
    var s = String(p.id || '') + ' ' + String(p.className || '');
    if (badRe.test(s)) return true;
    if (p.paneltype === 'Label' && p.text && badRe.test(String(p.text))) return true;
    return false;
  };
  var hasBadTree = function(p, d) {
    if (!p || d > 4) return false;
    if (isBad(p)) return true;
    var n = p.GetChildCount ? p.GetChildCount() : 0;
    for (var i = 0; i < n; i++) {
      if (hasBadTree(p.GetChild(i), d + 1)) return true;
    }
    return false;
  };
  if (root && root.IsValid && root.IsValid() && root.visible !== false) {
    var anc = root;
    for (var k = 0; k < 3 && anc; k++) {
      if (isBad(anc)) return;
      anc = anc.GetParent ? anc.GetParent() : null;
    }
    var tgt = root;
    var pt = root.paneltype || '';
    if (pt !== 'Button' && pt !== 'TextButton' && pt !== 'ToggleButton' && root.GetChildCount) {
      var walk = function(p, d) {
        if (!p || d > 3 || tgt !== root || p.visible === false || isBad(p)) return;
        var ct = p.paneltype || '';
        if ((ct === 'Button' || ct === 'TextButton' || ct === 'ToggleButton') && p.enabled !== false && !hasBadTree(p, 0)) {
          tgt = p; return;
        }
        var n = p.GetChildCount ? p.GetChildCount() : 0;
        for (var i = 0; i < n; i++) walk(p.GetChild(i), d + 1);
      };
      walk(root, 0);
    }
    if (hasBadTree(tgt, 0)) return;
    $.DispatchEvent('Activated', tgt, 'mouse');
  }
} catch (e) {}
})();
]]

-- Auto-click helper for "CRAFTABLE FROM INVENTORY:" recipe buttons (Way 2: root search by itemname / price / index)
function B.buy_craft_by_root_js(craft_idx, item_name, price)
	local hud = Panorama.GetPanelByName("DotaHud", false)
	if not (hud and hud:IsValid()) then return false end
	local safe_name = tostring(item_name or ""):gsub("[^%w_]", "")
	local js = string.format([[
(function() {
try {
  var hud = $.GetContextPanel();
  var basic = hud && hud.FindChildTraverse ? hud.FindChildTraverse('BasicItemsContainer') : null;
  if (!basic) return;
  var root = basic;
  for (var k = 0; k < 5; k++) {
    if (!root.GetParent || !root.GetParent()) break;
    root = root.GetParent();
    var rid = (root.id || '').toLowerCase();
    if (rid.indexOf('shop') !== -1 && rid.indexOf('container') === -1) break;
  }
  var skip = {'BasicItemsContainer':1,'EnchantmentScrollsContainer':1,'LimitedTimeOffersContainer':1,'LifeItem':1,'RerollItem':1};
  var badRe = /(life|reroll|refresh|replace|tome|socket|scroll|enchant|lock|pin|tool|жизн|обнов|переброс|заменит|сменит|свиток|свитк|сокет|ячейк|реролл|книг|фолиант|примочк|закреп)/i;
  var box = null, foundHdr = false;
  var cids = [
    'CraftableItemsContainer','CraftableFromInventory','CraftableContainer','InventoryCraftContainer',
    'CraftableRecipesContainer','CraftableItems','RecipeUpgradesContainer','UpgradeItemsContainer',
    'InventoryUpgradesContainer','AvailableUpgradesContainer','AvailableRecipesContainer',
    'CombineItemsContainer','QuickCraftContainer','QuickUpgradeContainer','OwnedRecipesContainer',
    'ShopCraftableContainer','BottomCraftContainer','CraftableRow','CraftableRecipes','RecipeBar','CraftableBar'
  ];
  for (var ci = 0; ci < cids.length; ci++) {
    var cp = root.FindChildTraverse ? root.FindChildTraverse(cids[ci]) : null;
    if (cp && cp.visible !== false) { box = cp; break; }
  }
  if (!box) {
    var hdrRe = /(CRAFTABLE|FROM INVENTORY|READY TO CRAFT|CAN BE CRAFTED|AVAILABLE RECIPE|AVAILABLE UPGRADE|МОЖНО СОБРАТ|МОЖНО СКРАФТ|МОЖНО СОЗДАТ|МОЖНО УЛУЧШ|ИЗ ИНВЕНТАР|ИЗ ПРЕДМЕТОВ|ДОСТУПНЫЕ РЕЦЕПТ|ДОСТУПНЫЕ УЛУЧШ|ДОСТУПНО ДЛЯ СБОРК|ГОТОВО К СБОРК|СОБРАТЬ ИЗ|СБОРКА ИЗ|КРАФТ ИЗ|РЕЦЕПТЫ ИЗ)/i;
    var findHdr = function(p, d) {
      if (!p || box || d > 8 || p.visible === false || skip[p.id || '']) return;
      if (p.paneltype === 'Label' && p.text) {
        if (hdrRe.test(String(p.text))) {
          box = p.GetParent ? p.GetParent() : null;
          foundHdr = true;
          return;
        }
      }
      var n = p.GetChildCount ? p.GetChildCount() : 0;
      for (var i = 0; i < n; i++) findHdr(p.GetChild(i), d + 1);
    };
    findHdr(root, 0);
  }
  if (!box) return;
  var scale = Math.max(1.0, (hud.actuallayoutwidth || 1920) / 1920);
  var maxW = Math.max(460, 420 * scale);
  var maxH = Math.max(150, 140 * scale);
  var wantName = '%s';
  var wantPrice = %d;
  var wantIdx = %d;
  var btns = [];
  var walk = function(p, d) {
    if (!p || d > 5 || p.visible === false) return;
    var pid = p.id || '';
    if (skip[pid] || badRe.test(pid)) return;
    var w = p.actuallayoutwidth || 0, h = p.actuallayoutheight || 0;
    var pp = p.GetPositionWithinWindow ? p.GetPositionWithinWindow() : {x:0,y:0};
    if (w >= 55 && w <= maxW && h >= 22 && h <= maxH) {
      var hasImg = false, bad = false, iname = '', pnum = -1;
      var scan = function(q, qd) {
        if (!q || bad || qd > 4 || q.visible === false) return;
        if (skip[q.id || ''] || badRe.test(q.id || '')) { bad = true; return; }
        if (q.paneltype === 'DOTAItemImage') { hasImg = true; if (q.itemname) iname = String(q.itemname); }
        else if (q.paneltype === 'Label' && q.text) {
          if (badRe.test(String(q.text))) { bad = true; return; }
          var dig = String(q.text).replace(/[^\d]/g, '');
          if (dig === '0' || (dig.length >= 2 && dig.length <= 5)) pnum = parseInt(dig, 10);
        }
        var cn = q.GetChildCount ? q.GetChildCount() : 0;
        for (var j = 0; j < cn; j++) scan(q.GetChild(j), qd + 1);
      };
      scan(p, 0);
      if (!bad && hasImg && pnum >= 0) {
        btns.push({p: p, x: pp.x, name: iname, price: pnum});
        return;
      }
    }
    var n = p.GetChildCount ? p.GetChildCount() : 0;
    for (var i = 0; i < n; i++) walk(p.GetChild(i), d + 1);
  };
  walk(box, 0);
  if (btns.length === 0 && foundHdr && box !== root && box.GetParent) {
    var gp = box.GetParent();
    if (gp && gp !== root && !skip[gp.id || '']) {
      var rh = root.actuallayoutheight || 1080;
      if ((gp.actuallayoutheight || 0) <= rh * 0.55) walk(gp, 0);
    }
  }
  btns.sort(function(a, b) { return a.x - b.x; });
  var pick = null;
  for (var i = 0; i < btns.length; i++) {
    if (wantName && btns[i].name && btns[i].name === wantName) { pick = btns[i].p; break; }
  }
  if (!pick && wantPrice >= 0) {
    for (var i = 0; i < btns.length; i++) {
      if (btns[i].price === wantPrice && (!wantName || !btns[i].name)) { pick = btns[i].p; break; }
    }
  }
  if (pick && wantIdx >= -1) $.DispatchEvent('Activated', pick, 'mouse');
} catch (e) {}
})();
]], safe_name, math.floor(price or 0), math.floor(craft_idx or 0))
	local ok = pcall(Engine.RunScript, js, hud)
	return ok == true
end

B.BUY_PANEL_JS = [[
try {
  var root = $.GetContextPanel();
  if (root && root.IsValid && root.IsValid()) {
    var target = null;
    var walk = function(p, depth) {
      if (!p || depth > 5 || target) return;
      if (p.visible === false) return;
      var pid = (p.id || '').toLowerCase();
      if (pid.indexOf('pin') !== -1 || pid.indexOf('lock') !== -1) return;
      var pt = p.paneltype || '';
      if (pt === 'Button' || pt === 'TextButton' || pid.indexOf('buy') !== -1 || pid.indexOf('purchase') !== -1) {
        if (p.enabled !== false && (!p.BHasClass || !p.BHasClass('Disabled'))) {
          target = p;
          return;
        }
      }
      var n = p.GetChildCount ? p.GetChildCount() : 0;
      for (var i = 0; i < n; i++) walk(p.GetChild(i), depth + 1);
    };
    walk(root, 0);
    $.DispatchEvent('Activated', target || root, 'mouse');
  }
} catch (e) {}
]]

function B.buy_row_by_root_js(slot_idx, row_idx, vis_idx)
	local hud = Panorama.GetPanelByName("DotaHud", false)
	if not (hud and hud:IsValid()) then return false end
	local js = string.format(
		"try{var hud=$.GetContextPanel();var c=hud&&hud.FindChildTraverse?hud.FindChildTraverse('BasicItemsContainer'):null;if(c){var card=c.GetChild(%d);var rows=card&&card.FindChildTraverse?card.FindChildTraverse('ItemComponentContainer'):null;if(rows){var row=rows.GetChild(%d);if(!row||row.visible===false){var vi=0;var n=rows.GetChildCount();for(var i=0;i<n;i++){var r=rows.GetChild(i);if(r&&r.visible!==false){if(vi===%d){row=r;break;}vi++;}}}if(row&&row.visible!==false){var btn=null;var walk=function(p,d){if(!p||d>4||btn||p.visible===false)return;var pt=p.paneltype||'';if((pt==='Button'||pt==='TextButton')&&p.enabled!==false&&(!p.BHasClass||!p.BHasClass('Disabled'))){btn=p;return;}var m=p.GetChildCount?p.GetChildCount():0;for(var j=0;j<m;j++)walk(p.GetChild(j),d+1);};walk(row,0);$.DispatchEvent('Activated',btn||row,'mouse');}}}}catch(e){}",
		math.floor(slot_idx or 0), math.floor(row_idx or 0), math.floor(vis_idx or 0)
	)
	local ok = pcall(Engine.RunScript, js, hud)
	return ok == true
end

function B.toggle_pin_panel(panel)
	if not panel then return false end
	local ok_v, val = pcall(panel.IsValid, panel)
	if not (ok_v and val) then return false end
	local ok_js = pcall(Engine.RunScript, B.TOGGLE_PIN_JS, panel)
	return ok_js == true
end

-- Count owned parts on a card, separating real bought components from the free default starting item_boots.
function B.card_part_counts(offer)
	local owned_all, owned_real, missing_n, non_rec_miss = 0, 0, 0, 0
	for _, pt in ipairs(offer.parts or {}) do
		if pt.owned then
			owned_all = owned_all + 1
			if pt.item ~= "item_boots" then
				owned_real = owned_real + 1
			end
		else
			missing_n = missing_n + 1
			if not pt.recipe then non_rec_miss = non_rec_miss + 1 end
		end
	end
	return owned_all, owned_real, missing_n, non_rec_miss
end

-- Auto-pin/unpin needed build cards (partially crafted, core targets, direct upgrade steps) and strong augments
-- Direct Valve server net-event for toggling shop card pin/lock (verified via dc_action_dumper):
-- CClientMsg_CustomGameEvent (280) "dark_carnival_lock_item" { item_index = <0-based slot> }
function B.send_lock_item(slot_idx, item_name, want_lock)
	if slot_idx == nil then return false end
	local idx = math.floor(slot_idx)
	if idx < 0 then return false end
	B.locked_slots = B.locked_slots or {}
	B.lock_pending = B.lock_pending or {}
	local ok = pcall(net.send, "dark_carnival_lock_item", {{"item_index", idx}})
	if not ok then return false end
	local wl = want_lock == true
	B.lock_pending[idx] = {item = item_name, want = wl, until_t = os.clock() + 1.4}
	if wl then
		B.locked_slots[idx] = item_name or true
	else
		B.locked_slots[idx] = nil
	end
	return true
end

-- Score every shop card to choose up to 2 best unaffordable wanted cards (plus any actively started crafts!)
-- Works at ANY gold level (even 249g!) while respecting the max-items cap (default 7) and capping to top 2 pins.
function B.manage_pins(money)
	if not (ui.auto_pin and ui.auto_pin:Get()) then return false end
	local t = os.clock()
	if t < (buyer.pin_next or 0) then return false end
	buyer.pin_tries = buyer.pin_tries or {}
	buyer.crafted_items = buyer.crafted_items or {}
	local save_it = shop.save_target and shop.save_target.kind ~= "craft" and shop.save_target.item or nil
	local counts = shop.counts or {}
	local v = shop.view
	local st = shop.state
	local at_cap = B.owned_cap_count(st) >= B.max_items_cap()

	-- Score every shop card once and cache per-offer metadata so Pass 1 & Pass 2 NEVER disagree.
	local want_map, cands, meta = {}, {}, {}
	for _, o in ipairs(shop.offers or {}) do
		if o.item and o.slot ~= nil then
			local owned_all, owned_real, missing_n = B.card_part_counts(o)
			local eff_owned = math.max(owned_all, B.effective_owned_parts(o, counts))
			local already_have = B.count_owned(o.item) > 0
			-- A card without component rows (standalone specials like Moon Shard, Blink, Dagon 2-5)
			-- always has missing_n == 0. That is NOT "assembled": the final item is not owned yet.
			-- Treat it as a normal single purchase that can/should be pinned.
			local has_parts = (o.parts ~= nil and #o.parts > 0)
			local ready_combine = has_parts and missing_n == 0 and not already_have
			local is_banned = B.NEVER_BUY[o.item] == true
			local is_curse_noncore = (o.aug_fit == "curse") and not o.is_core
			local c_parent, _, c_depth, c_boot_p = B.core_part_of(o.item, v, counts)
			local c_pair = B.owned_pair_upgrade(o.item, counts, v)
			local is_guided_boot = o.is_boots_upgrade and (o.is_core or c_boot_p or (o.mult or 0) >= 1.0)
			local started_craft = owned_real > 0 or buyer.crafted_items[o.item] == true
			local is_ach_relic = ACH.is_target_relic(o.item) and (o.aug_fit ~= "curse") and (not already_have)
				and not B.pair_family_blocked(o.item, counts)
			local ach_rp_pin, ach_rp_sib_pin = nil, 0
			if not is_ach_relic and o.aug_fit ~= "curse" and not B.pair_family_blocked(o.item, counts) then
				ach_rp_pin, ach_rp_sib_pin = B.target_relic_part(o.item, counts)
			end
			local is_ach_part = ach_rp_pin ~= nil
			local cap_ok = B.cap_allows(o.item, eff_owned, st, o.is_core, o.cost, c_pair ~= nil, o.pinned)
			-- At 6/6 only pin what the bot can/will actually buy: an affordable real upgrade
			-- (consumes owned parts), an achievement relic/part, or the current save target.
			-- Otherwise the pin just blocks rerolls and affix spending while gold piles up.
			local cap_item_ok = true
			if at_cap then
				local affordable = (o.cost or 0) <= money
				cap_item_ok = is_ach_relic or is_ach_part
					or (save_it ~= nil and o.item == save_it)
					or (affordable and ((o.is_upgrade == true) or owned_all > 0 or eff_owned > 0))
			end
			local started_ok = started_craft and cap_item_ok
			local why_pin = started_ok and "начатый крафт"
				or (is_ach_relic and "реликвия")
				or (is_ach_part and "часть реликвии")
				or ((save_it ~= nil and o.item == save_it) and "копим")
				or (o.is_core and "кор")
				or "билд"
			meta[o] = {
				missing_n = missing_n, already_have = already_have, is_banned = is_banned,
				has_parts = has_parts, ready_combine = ready_combine,
				is_curse_noncore = is_curse_noncore, started_craft = started_craft,
				started_ok = started_ok, at_cap = at_cap, cap_item_ok = cap_item_ok,
				is_ach_relic = is_ach_relic, is_ach_part = is_ach_part, cap_ok = cap_ok,
				why_pin = why_pin,
			}
			-- Preserve an already-pinned wanted card even once affordable (don't unpin it right before buying it!)
			-- missing_n == 0 alone must not exclude a card: part-less specials (Moon Shard) and
			-- fully-componented cards whose final item is still unowned are valid pin targets.
			if (not already_have) and (not is_banned) and (not is_curse_noncore)
				and cap_item_ok
				and (started_ok or cap_ok or is_ach_relic or is_ach_part) and ((o.cost or 0) > money or o.pinned) then
				local gain_ok = started_ok or (o.gain == nil) or (o.gain > 0)
				local is_good_part = c_parent ~= nil and c_depth == 1 and (o.mult or 0) >= 0.90 and not B.is_raw_component(o.item)
				local is_good_upg = (o.is_upgrade and owned_real > 0 and (o.mult or 0) >= 0.85) or is_guided_boot
				local is_wanted = started_ok
					or is_ach_relic
					or is_ach_part
					or (gain_ok and (
						(save_it ~= nil and o.item == save_it)
						or (o.is_core and (o.mult or 0) >= 0.88)
						or (c_pair ~= nil and (o.mult or 0) >= 0.85)
						or is_good_part
						or is_good_upg
						or (o.pinned and (o.mult or 0) >= 0.84)
					))
				if is_wanted then
					local pri = (started_ok and 5000 or 0)
						+ (is_ach_relic and 4200 or 0)
						+ (is_ach_part and (ach_rp_sib_pin > 0 and 2700 or 1900) or 0)
						+ (o.is_core and 2900 or 0)
						+ (c_pair and 1800 or 0)
						+ (is_good_upg and 1400 or 0)
						+ (is_guided_boot and 1200 or 0)
						+ (is_good_part and 950 or 0)
						+ ((save_it and o.item == save_it) and 1100 or 0)
						+ ((o.mult or 0) * 500)
					-- Only off-build pure relics count against the 1-relic pin quota; core/started crafts keep normal build slots!
					local offbuild_relic = is_ach_relic and not o.is_core and not started_ok
					cands[#cands + 1] = {o = o, pri = pri, force = started_ok, offbuild_relic = offbuild_relic}
				end
			end
		end
	end
	-- Pin contest with INERTIA: an already-pinned card gets +1500 so evaluation noise never churns pins.
	local cand_score = {}
	for _, c in ipairs(cands) do
		local sc = c.pri + (c.o.pinned and 1500 or 0)
		if save_it and c.o.item == save_it then sc = sc + 2600 end
		c.score = sc
		cand_score[c.o] = sc
	end
	table.sort(cands, function(a, b) return (a.score or 0) > (b.score or 0) end)
	-- Hard cap at 2 pinned shop cards (and at most 1 off-build achievement relic pin so 1 slot stays for core build!).
	local max_pins = 2
	local kept_pins, kept_relic_pins = 0, 0
	for _, c in ipairs(cands) do
		if kept_pins < max_pins then
			if not c.offbuild_relic or kept_relic_pins < 1 then
				want_map[c.o] = true
				kept_pins = kept_pins + 1
				if c.offbuild_relic then kept_relic_pins = kept_relic_pins + 1 end
			end
		end
	end
	-- Deterministic excess eviction: if more than max_pins are currently pinned, evict the lowest-scored unwanted card first.
	local pinned_list = {}
	for _, o in ipairs(shop.offers or {}) do
		if o.pinned then
			pinned_list[#pinned_list + 1] = {o = o, score = cand_score[o] or -math.huge}
		end
	end
	table.sort(pinned_list, function(a, b) return a.score < b.score end)
	local excess = #pinned_list - max_pins
	local forced_unpin = {}
	for _, pl in ipairs(pinned_list) do
		if excess <= 0 then break end
		if not want_map[pl.o] then
			forced_unpin[pl.o] = true
			excess = excess - 1
		end
	end

	for _, o in ipairs(shop.offers or {}) do
		local m = meta[o]
		if m and o.item and o.slot ~= nil then
			local want_pin = want_map[o] == true
			local hard_invalid = m.already_have or m.is_banned or m.is_curse_noncore
				or (m.at_cap and not m.cap_item_ok)
			local ach_exempt = m.is_ach_relic or m.is_ach_part
			local do_pin = want_pin and (not o.pinned)
			local unpin_why = nil
			if (not want_pin) and o.pinned then
				if m.already_have then unpin_why = "уже куплен"
				elseif m.is_banned then unpin_why = "в бане"
				elseif m.is_curse_noncore then unpin_why = "проклятье"
				elseif m.at_cap and (not m.cap_item_ok) then unpin_why = "6/6: не покупаем"
				elseif forced_unpin[o] then unpin_why = "лимит пинов"
				elseif (not m.cap_ok) and (not m.started_ok) and (not ach_exempt) then unpin_why = "лимит слотов"
				elseif (o.mult or 0) < 0.82 and (not m.started_ok) and (not ach_exempt) then
					unpin_why = (ACH.is_relic(o.item) and ACH.has_relic(o.item)) and "реликвия уже в ачивке" or "слабый предмет"
				end
			end
			local do_unpin = unpin_why ~= nil
			-- Never unpin a card we JUST pinned in this exact shop visit unless it became hard-invalid!
			local pin_k = string.format("slot:%d:%s:1", math.floor(o.slot), o.item)
			if do_unpin and (not hard_invalid) and (buyer.pin_tries[pin_k] or 0) > 0 then
				do_unpin = false
			end
			if do_pin or do_unpin then
				local target_state = do_pin
				local pk = string.format("slot:%d:%s:%s", math.floor(o.slot), o.item, target_state and "1" or "0")
				-- dark_carnival_lock_item is a SERVER TOGGLE: send strictly ONCE per (slot, item, state)!
				local tries = buyer.pin_tries[pk] or 0
				if tries < 1 then
					buyer.pin_tries[pk] = 1
					if hard_invalid and do_unpin then
						buyer.pin_tries[pin_k] = nil
					end
					if B.send_lock_item(o.slot, o.item, target_state) then
						o.pinned = target_state
						shop.next = 0
						buyer.pin_next = t + 0.45
						local pmsg = string.format("[Build] %s %s (слот %d, %s)",
							target_state and "Закрепили" or "Открепили",
							(o.item or "?"):gsub("^item_", ""), math.floor(o.slot + 1),
							target_state and m.why_pin or tostring(unpin_why))
						Log.Write(pmsg)
						local sh_p = __require("assets.shared")
						if sh_p and sh_p.push_log then sh_p.push_log(pmsg) end
						return true
					end
				end
			end
		end
	end
	-- Pin AUGMENTS header if a strong (non-curse) scroll is offered and we have empty sockets & lack gold right now
	local sp = shop.specials
	if sp and sp.aug_pin_panel then
		local emp = st and (st.empty_sockets or 0) or 1
		local want_aug_pin, all_weak_or_curse = false, true
		for _, sc in ipairs(sp.scrolls or {}) do
			if not sc.is_curse and not sc.low_rarity and sc.price and sc.price > 0 then
				local strong = sc.top_scroll or (sc.aug and (sc.aug.worth or 0) >= sc.price * 1.05)
				if strong and emp > 0 and sc.price > money then
					want_aug_pin = true
					all_weak_or_curse = false
				elseif strong then
					all_weak_or_curse = false
				end
			end
		end
		local apk = "aug:" .. (want_aug_pin and "1" or "0")
		if (want_aug_pin and not sp.aug_pinned) or (sp.aug_pinned and all_weak_or_curse and not want_aug_pin) then
			local tries = buyer.pin_tries[apk] or 0
			if tries < 2 then
				buyer.pin_tries[apk] = tries + 1
				if B.toggle_pin_panel(sp.aug_pin_panel) then
					shop.next = 0
					buyer.pin_next = t + 0.45
					Log.Write(string.format("[Build] %s слот примочек", want_aug_pin and "Закреплён" or "Откреплён"))
					return true
				end
			end
		end
	end
	return false
end

-- Recursive / step-by-step partial crafting:
-- Respects the max-items cap (default 7) and saves gold when a "CRAFTABLE FROM INVENTORY" recipe is ready!
function B.pick_partial_craft(money)
	local free_tot = B.free_total_slots()
	if free_tot <= 0 then return nil, nil end
	local cap = B.max_items_cap()
	local cur_cap = B.owned_cap_count(shop.state)
	-- Never nibble on small parts like Fluffy Hat (250g) if a ready "CRAFTABLE FROM INVENTORY" recipe is waiting for gold!
	local crafts = shop.specials and shop.specials.crafts or {}
	if #crafts > 0 and not buyer.craft_disabled then
		for _, cr in ipairs(crafts) do
			local ck = (cr.item or cr.kind or "?") .. ":" .. tostring(cr.slot or cr.index or 0)
			if not buyer.skip[ck] and cr.cost and cr.cost >= 0 and (cur_cap >= cap - 1 or money < cr.cost + 1200) then
				return nil, nil
			end
		end
	end
	local lam = shop.lambda or 0.90
	local final_s = B.is_final_shop and B.is_final_shop() or false
	local st_item = shop.save_target and shop.save_target.kind ~= "craft" and shop.save_target.item or nil
	local st_cost = shop.save_target and shop.save_target.cost or 0
	-- Find any card we ALREADY started crafting (or pinned/core/relic save target) so we don't fragment saved gold
	-- onto a brand-new unrelated partial craft (e.g. buying Boots of Elves for Yasha right after pinning Consecrated Wraps!).
	local active_started, active_next_need = nil, 0
	if not final_s then
		for _, o in ipairs(shop.offers or {}) do
			if o.item and o.parts and B.count_owned(o.item) == 0 then
				local _, or_n, miss_n = B.card_part_counts(o)
				local is_st = (or_n > 0) or (buyer.crafted_items and buyer.crafted_items[o.item] == true)
				if miss_n > 0 and (is_st or o.pinned or (st_item ~= nil and o.item == st_item)) then
					local np = B.next_unowned_part(o, nil, nil)
					local need_p = (np and np.price) or o.cost or 0
					if is_st or (st_item ~= nil and o.item == st_item and (o.pinned or o.is_core or o.is_ach_relic or B.plan_index(o.item) ~= nil)) then
						if not active_started or is_st then
							active_started = o
							active_next_need = need_p
						end
					end
				end
			end
		end
	end
	local protect_save = (not final_s) and (
		(active_started ~= nil and (active_next_need <= 0 or money >= active_next_need * 0.45))
		or (st_item ~= nil and st_cost > 0 and money >= st_cost * 0.40
			and (shop.save_target.pinned == true or shop.save_target.is_core == true or shop.save_target.is_ach_relic == true or B.plan_index(st_item) ~= nil))
	)
	local best_offer, best_part, best_score
	for _, o in ipairs(shop.offers or {}) do
		local k = (o.item or "?") .. ":" .. tostring(o.slot or 0)
		if o.parts and #o.parts >= 2 and o.slot ~= nil and not buyer.skip[k] and B.count_owned(o.item) == 0 then
			local owned_n, owned_real, _, non_rec_miss = B.card_part_counts(o)
			local is_curse_noncore = (o.aug_fit == "curse") and not o.is_core
			local is_save_card = (st_item ~= nil and o.item == st_item) or (active_started ~= nil and o.item == active_started.item)
			local is_ach_r_pc = ACH.is_target_relic(o.item) and (o.aug_fit ~= "curse")
			local save_is_ach = active_started and active_started.is_ach_relic == true
			-- Don't blow saved gold on a brand-new unrelated partial craft when an active started/pinned/save card is waiting!
			if protect_save and not is_save_card and owned_real == 0 and not (is_ach_r_pc and not save_is_ach) then
				-- skip
			else
			local full_item_c = B.item_cost(o.item, o.cost or 0)
			-- Avoid accumulating orphaned raw components at 5/6: only start a fresh partial craft at 5/6
			-- for a real core/save T3+ item (>= 3200g) when not already holding an un-upgraded raw part.
			local raw_held = 0
			if cur_cap >= cap - 1 and owned_real == 0 and shop.counts then
				for on, cnt in pairs(shop.counts) do
					if cnt > 0 and B.is_cap_item(on) and B.is_raw_component(on) and not (ITEM_DATA[on] and ITEM_DATA[on].boots) then
						raw_held = raw_held + cnt
					end
				end
			end
			local fresh_5_ok = (cur_cap < cap - 1) or (owned_real > 0) or (raw_held == 0 and full_item_c >= 3200 and (o.is_core or is_save_card))
			-- Fixed 6-item cap: at 6+ items ONLY partial-craft cards that DIRECTLY upgrade an item we ALREADY own!
			local allowed_by_cap = ((cur_cap < cap) and fresh_5_ok)
				or (owned_real > 0)
				or (o.is_boots_upgrade and owned_n > 0)
			local worth_craft = allowed_by_cap and (not is_curse_noncore) and (
				(owned_real > 0 and (o.mult or 0) >= 0.82)
				or (cur_cap < cap and o.is_core)
				or (cur_cap < cap - 1 and (o.mult or 0) >= 1.15 and (o.gain or 0) > lam * (o.cost or 0) * 0.95)
				or (cur_cap < cap and is_save_card)
			)
			local need_all = math.max(o.cost or 0, o.parts_sum or 0)
			if worth_craft and non_rec_miss > 0 and need_all > money then
				-- Keep >= 2 free backpack craft buffer slots when starting a fresh card; >= 1 when finishing an upgrade
				local slot_ok = (non_rec_miss == 1 and owned_n > 0) or (free_tot >= 2)
				if slot_ok then
					local pt = B.next_unowned_part(o, nil, money)
					if pt and not pt.recipe and (pt.price or 0) > 0 and (pt.price or 0) <= money then
						local pk = k .. ":p" .. tostring(pt.index)
						if not buyer.skip[pk] then
							local sc = (is_save_card and 2600 or 0)
								+ (o.is_core and 2600 or 0)
								+ (o.pinned and 1200 or 0)
								+ owned_real * 1100 + owned_n * 400
								+ (o.mult or 0) * 800
								+ B.part_priority(pt) * 0.15
								- (need_all - money) * 0.10
							if not best_score or sc > best_score then
								best_offer, best_part, best_score = o, pt, sc
							end
						end
					end
				end
			end
			end
		end
	end
	return best_offer, best_part
end

-- Late-game 6/6 weak-slot swap: when sitting on large excess gold (e.g. 6.5k-27k+) with no direct upgrade available,
-- safely replace 1 dead orphaned raw component (e.g. Blade of Alacrity / Talisman of Evasion) or wrong-boot-branch
-- item (e.g. Drums alongside Arcane Boots) ONLY when a strong finished T3/T4 card (>= 3800g) is affordable right now.
function B.try_swap_weak_slot(money, final_s, t)
	local min_gold = final_s and 4500 or 6500
	if (money or 0) < min_gold then return false end
	if (buyer.swaps or 0) >= 2 or t < (buyer.next_swap_t or 0) then return false end
	local st = shop.state
	local cap = B.max_items_cap()
	if not st or B.owned_cap_count(st) < cap then return false end
	-- Never swap while a ready, unskipped craftable recipe exists
	for _, cr in ipairs((shop.specials and shop.specials.crafts) or {}) do
		local ck = (cr.item or cr.kind or "?") .. ":" .. tostring(cr.slot or cr.index or 0)
			if not buyer.skip[ck] and cr.cost and cr.cost >= 0 and money >= cr.cost and not buyer.craft_disabled then
			return false
		end
	end
	local hero = Heroes.GetLocal()
	local player = Players and Players.GetLocal and Players.GetLocal() or nil
	if not (hero and player and Entity.IsAlive(hero)) then return false end

	-- 1) Confirm a strong, affordable T3/T4 replacement card is actually on screen and buyable after freeing 1 slot
	local best_card, best_cs = nil, -math.huge
	local free_now = B.free_total_slots()
	for _, o in ipairs(shop.offers or {}) do
		local k = (o.item or "?") .. ":" .. tostring(o.slot or 0)
		if o.item and o.parts and o.slot ~= nil and not buyer.skip[k]
			and not B.NEVER_BUY[o.item] and not B.EARLY_JUNK[o.item]
			and not (B.REMOVED_742 and B.REMOVED_742[o.item])
			and B.count_owned(o.item) == 0 then
			local od = ITEM_DATA[o.item]
			local is_dup_boot = od and od.boots == true and B.owned_boot_branch(shop.counts) ~= nil
			local need_g = math.max(o.cost or 0, o.parts_sum or 0)
			local full_c = B.item_cost(o.item, need_g)
			local mult = o.mult or 0
			local curse_bad = (o.aug_fit == "curse") and not o.is_core
			if (not is_dup_boot) and (not curse_bad) and full_c >= 3800 and need_g > 0 and money >= need_g
				and mult >= 1.05 and B.all_parts_buyable(o) then
				local _, _, _, non_rec_miss = B.card_part_counts(o)
				local req_slots = math.max(1, non_rec_miss or 1)
				if (free_now + 1) >= req_slots then
					local sc = full_c * mult + (o.is_core and 1800 or 0)
					if sc > best_cs then best_card, best_cs = o, sc end
				end
			end
		end
	end
	if not best_card then return false end
	local new_c = B.item_cost(best_card.item, best_card.cost or 0)

	-- 2) Count filled sockets per slot from affix grid (never throw away heavily-socketed core items!)
	local filled_by_slot = {}
	local gview = B.read_grid and B.read_grid(true) or nil
	if gview and gview.cells then
		for _, cell in ipairs(gview.cells) do
			if cell.slot ~= nil then
				local f = 0
				for _, sock in ipairs(cell.sockets or {}) do
					if not sock.empty then f = f + 1 end
				end
				filled_by_slot[cell.slot] = f
			end
		end
	end

	-- 3) Pick the weakest replaceable victim slot (0..8)
	local boot_br = B.owned_boot_branch(shop.counts)
	local victim, victim_nm, victim_c, victim_pri = nil, nil, 0, -math.huge
	for slot = 0, 8 do
		local it = NPC.GetItemByIndex(hero, slot)
		if it then
			local nm = Ability.GetName(it)
			if nm and B.is_cap_item(nm, it) then
				local d = ITEM_DATA[nm]
				local is_boot = d and d.boots == true
				local ok_c, ic = pcall(Item.GetCost, it)
				local oc = B.item_cost(nm, (ok_c and tonumber(ic)) or 1500)
				local used_by_card = B.is_part_of and B.is_part_of(nm, best_card.item, 1)
				local filled = filled_by_slot[slot] or 0
				if (not is_boot) and (not used_by_card) and oc < 2400 and filled <= 1 then
					local wrong_boot = B.is_wrong_boot_sibling(nm, boot_br)
					local is_raw = B.is_raw_component(nm)
					local is_junk = B.EARLY_JUNK[nm] == true
					local pri = nil
					if wrong_boot and new_c >= 3800 then
						pri = 5000 - filled * 800 - oc
					elseif (is_raw or is_junk) and oc <= 1500 and filled == 0 then
						pri = 4200 - oc
					elseif (is_raw or is_junk) and oc <= 1400 and filled == 1 and money >= 9000 and new_c >= oc + 3000 then
						pri = 3000 - oc
					elseif filled == 0 and oc <= 1950 and (best_card.mult or 0) >= 1.15 and new_c >= 4400
						and ((final_s and money >= 7500) or money >= 11000) then
						pri = 2200 - oc
					end
					if pri and pri > victim_pri then
						victim, victim_nm, victim_c, victim_pri = it, nm, oc, pri
					end
				end
			end
		end
	end
	if not victim then return false end

	-- Pin the replacement card first so nothing can lose it across the brief sell beat
	if ui.auto_pin and ui.auto_pin:Get() and not best_card.pinned and best_card.slot ~= nil then
		pcall(B.send_lock_item, best_card.slot, best_card.item, true)
		best_card.pinned = true
	end
	local sell_ord = Enum.UnitOrder and Enum.UnitOrder.DOTA_UNIT_ORDER_SELL_ITEM or 17
	local issuer = Enum.PlayerOrderIssuer and Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY or 3
	local ok_sell = pcall(Player.PrepareUnitOrders, player, sell_ord, nil, Vector(0, 0, 0), victim, issuer, hero, false, false, false, true, "dc_build")
	if ok_sell then
		buyer.swaps = (buyer.swaps or 0) + 1
		buyer.next_swap_t = t + 3.0
		buyer.skip[(best_card.item or "?") .. ":" .. tostring(best_card.slot or 0)] = nil
		buyer.plan_logged = false
		Log.Write(string.format("[Build] Замена слабого слота: продаём %s (%dg) ради %s (%dg, gold=%d)",
			victim_nm:gsub("^item_", ""), math.floor(victim_c),
			best_card.item:gsub("^item_", ""), math.floor(new_c), math.floor(money)))
		return true
	end
	return false
end

function B.can_reroll(money, life, want_max_life)
	if not (ui.auto_reroll and ui.auto_reroll:Get()) then return false, nil end
	if buyer.reroll_blocked then return false, nil end
	-- A reroll replaces the current cards: never roll away a card we actually want to
	-- build (on-build core, strong build fit, achievement relic/part). Rerolling is for
	-- shops where there is nothing worth buying.
	local at_cap_r = B.owned_cap_count(shop.state) >= B.max_items_cap()
	for _, o in ipairs(shop.offers or {}) do
		if o.item and not B.NEVER_BUY[o.item] then
			-- At 6/6 a fresh 7th item is unbuyable: it must not block rerolling for affixes/upgrades.
			local relevant = (not at_cap_r) or o.is_upgrade == true or o.is_ach_relic or o.is_ach_relic_part
			if relevant and (o.is_core or (o.mult or 0) >= 0.93 or o.is_ach_relic or o.is_ach_relic_part) then
				return false, nil
			end
		end
	end
	local final_s = B.is_final_shop()
	local counts = shop.counts or {}
	-- NEVER reroll past an affordable, buyable pinned card (prevents rolling around the 6th pinned item!)
	for _, o in ipairs(shop.offers or {}) do
		if o.pinned and o.item and o.parts and o.slot ~= nil and not B.NEVER_BUY[o.item] then
			local k = (o.item or "?") .. ":" .. tostring(o.slot or 0)
			if not buyer.skip[k] and B.count_owned(o.item) == 0 then
				local need_g = math.max(o.cost or 0, o.parts_sum or 0)
				local owned_all = math.max(B.card_part_counts(o), B.effective_owned_parts(o, counts))
				local has_pair = B.owned_pair_upgrade(o.item, counts, shop.view) ~= nil
				if need_g > 0 and money >= need_g and ((o.mult or 0) >= 0.80 or o.is_ach_relic or o.is_ach_relic_part)
					and B.cap_allows(o.item, owned_all, shop.state, o.is_core, o.cost, has_pair, true)
					and B.all_parts_buyable(o) and B.slots_can_fit(o) then
					return false, nil
				end
			end
		end
	end
	-- Only block reroll for save_target when it is an unpinned card (and never in the final pre-boss shop)
	if not final_s and shop.save_target and shop.save_target.kind ~= "craft" and not shop.save_target.pinned then
		return false, nil
	end
	local sp = shop.specials
	if not (sp and sp.reroll_ready and sp.reroll ~= nil and sp.reroll_panel and sp.reroll_panel:IsValid()) then
		return false, nil
	end
	local cost = sp.reroll
	if cost < 0 or cost > money then return false, nil end
	local st = shop.state
	local cap_n = B.owned_cap_count(st)
	local phase = B.build_phase(st, shop.view)
	local cap_affix = B.cap_affix_fallback(st, money)
	local paid = buyer.rerolls or 0
	local has_open_sockets = st and (st.empty_sockets or 0) > 0 and not (B.sockets_full_sig and B.sockets_full_sig == B.inv_signature())
	-- Count pinned vs unpinned item offers so we never waste gold rerolling only 0-1 card!
	local pinned_offers, unpinned_offers = 0, 0
	for _, o in ipairs(shop.offers or {}) do
		if o.item then
			if o.pinned then pinned_offers = pinned_offers + 1 else unpinned_offers = unpinned_offers + 1 end
		end
	end
	local aug_pinned = sp.aug_pinned == true
	if cost == 0 then
		if (buyer.free_rerolls or 0) >= 6 then return false, nil end
		-- Skip even a free reroll if literally every item slot AND augments are pinned (or no open sockets)
		if unpinned_offers == 0 and (aug_pinned or not has_open_sockets) then return false, nil end
		-- User report: 2 pins spent, ONE leftover slot - rolling it is pointless for us. Also refuse a
		-- free reroll when we cannot afford ANY unpinned offer right now: the refresh replaces cards
		-- we are saving up for, and a cheaper roll-in is not a plan. (a paid reroll never happens at this gold)
		local any_buyable_now = false
		for _, o in ipairs(shop.offers or {}) do
			if o.item and not o.pinned then
				local need = math.max(o.cost or 0, o.parts_sum or 0)
				if need > 0 and money >= need then any_buyable_now = true break end
			end
		end
		local aug_use = has_open_sockets and not aug_pinned
		if not any_buyable_now and not aug_use then return false, nil end
		if pinned_offers >= 2 and unpinned_offers <= 1 and not aug_use then return false, nil end
		return true, 0
	end
	-- Hard low-gold floor: NEVER blow last gold (e.g. 200-900g) on a paid reroll when we can't afford anything after!
	if (not final_s and (money < 1200 or (money - cost) < 750))
		or (final_s and (money < 1000 or (money - cost) < 600)) then
		return false, nil
	end
	-- If 2+ item cards are pinned (only 0-1 slot would actually refresh), refuse paid rerolls unless truly rich
	-- or specifically hunting affix scrolls with open sockets!
	if unpinned_offers == 0 then
		if not (has_open_sockets and not aug_pinned and money >= (final_s and 1800 or 3200)) then
			return false, nil
		end
	elseif pinned_offers >= 2 and unpinned_offers <= 1 then
		local hunting_scroll = phase == "affixes" and has_open_sockets and not aug_pinned and money >= 2600
		local rich_single = (final_s and money >= 2600) or (money >= 5500 and (money - cost) >= 3200)
		if not hunting_scroll and not rich_single then
			return false, nil
		end
	end
	-- NEVER waste paid reroll gold while a ready "CRAFTABLE FROM INVENTORY" recipe is waiting to be combined!
	if not final_s then
		for _, cr in ipairs(sp.crafts or {}) do
			if cr.cost and cr.cost > 0 and money < cr.cost + 900 then
				return false, nil
			end
		end
		-- If we have a pinned save_target, don't spend paid reroll gold when close to affording it
		if shop.save_target and shop.save_target.cost and (shop.save_target.cost - money) <= 850 then
			return false, nil
		end
		-- Only protect gold for a LAST missing life (filled <= 1) when actually close to affording it!
		local last_life = life and (life.filled or 0) <= 1
		if last_life and life.price and money < life.price
			and money >= life.price * 0.72 and (life.price - money) <= 1100 then
			return false, nil
		end
	end
	-- Phase-aware paid reroll thresholds (scales up cleanly when sitting on 11k-27k+ late-game gold!)
	if final_s then
		local max_f = money >= 6000 and 12 or 6
		local max_fc = money >= 6000 and 2000 or 1200
		if money >= 1200 and paid < max_f and cost <= math.min(max_fc, money * 0.24) and (money - cost) >= 700 then
			return true, cost
		end
		return false, nil
	end
	if (phase == "affixes" or cap_affix) and has_open_sockets then
		local max_ap = money >= 9000 and 8 or 4
		if money >= 1600 and paid < max_ap and cost <= math.min(900, money * 0.16) and (money - cost) >= 900 then
			return true, cost
		end
		if money < 2400 then return false, nil end
	elseif cap_n >= B.max_items_cap() and money < 2400 then
		return false, nil
	end
	if st and (st.free or 0) <= 0 and (st.bp_free or 0) <= 0 and phase ~= "affixes" and (not cap_affix) and money < 4200 then
		return false, nil
	end
	-- Detect completely weak / off-build / cursed shop (worth an affordable early reroll!)
	local all_weak = unpinned_offers >= 2
	for _, o in ipairs(shop.offers or {}) do
		if not o.pinned and (o.is_core or (o.mult or 0) >= 0.96) and o.aug_fit ~= "curse" then
			all_weak = false
			break
		end
	end
	if money >= 18000 then
		if paid < 12 and cost <= math.min(2400, money * 0.12) and (money - cost) >= 6500 then return true, cost end
	elseif money >= 11000 then
		if paid < 8 and cost <= math.min(1600, money * 0.14) and (money - cost) >= 4800 then return true, cost end
	elseif money >= 7000 then
		if paid < 6 and cost <= math.min(1200, money * 0.16) and (money - cost) >= 3400 then return true, cost end
	elseif money >= 4500 then
		if paid < 4 and cost <= math.min(800, money * 0.14) and (money - cost) >= 2600 then return true, cost end
	elseif money >= 2800 then
		if paid < 3 and cost <= math.min(500, money * 0.13) and (money - cost) >= 1700 then return true, cost end
	elseif money >= 1400 and unpinned_offers >= 2 and (all_weak or (st and (st.real_items or 0) <= 2)) then
		local max_p = all_weak and 2 or 1
		if paid < max_p and cost <= math.min(220, money * 0.12) and (money - cost) >= 1000 then return true, cost end
	end
	return false, nil
end

function B.trigger_reroll(way)
	local panel = shop.specials and shop.specials.reroll_panel
	if not (panel and panel:IsValid()) then
		panel = Panorama.GetPanelByName("DotaHud", false)
	end
	if not (panel and panel:IsValid()) then return false end
	local js = (way == 2) and B.REROLL_JS_2 or B.REROLL_JS_1
	local ok = pcall(Engine.RunScript, js, panel)
	return ok == true
end

-- JS helpers for socket picker (InventoryAugmentGrid):
-- 1) Click the exact socket panel directly (works for starting augments even without affix diff!)
B.CLICK_SOCKET_JS = [[
try {
  var p = $.GetContextPanel();
  if (p && p.IsValid && p.IsValid() && p.visible !== false) {
    var target = p;
    var pt = p.paneltype || '';
    if (pt !== 'Button' && pt !== 'TextButton' && p.GetChildCount) {
      var n = p.GetChildCount();
      for (var i = 0; i < n; i++) {
        var ch = p.GetChild(i);
        if (ch && ch.visible !== false && (ch.paneltype === 'Button' || ch.paneltype === 'TextButton')) {
          target = ch; break;
        }
      }
    }
    $.DispatchEvent('Activated', target, 'mouse');
  }
} catch (e) {}
]]

-- 2) Close the InventoryAugmentGrid prompt ("Choose a socket to apply this augment to") after placing an augment
B.CLOSE_GRID_JS = [[
try {
  var grid = $.GetContextPanel();
  if (grid && grid.IsValid && grid.IsValid()) {
    var closed = false;
    var ids = ['CloseButton', 'CancelButton', 'ExitButton', 'DismissButton', 'Close'];
    for (var i = 0; i < ids.length; i++) {
      var b = grid.FindChildTraverse ? grid.FindChildTraverse(ids[i]) : null;
      if (b && b.IsValid && b.IsValid() && b.visible !== false && b.enabled !== false) {
        $.DispatchEvent('Activated', b, 'mouse');
        closed = true;
        break;
      }
    }
    if (!closed) {
      var gp = grid.GetParent ? grid.GetParent() : null;
      var searchRoot = gp || grid;
      var gr = grid.GetPositionWithinWindow ? grid.GetPositionWithinWindow() : {x: 0, y: 0};
      var gw = grid.actuallayoutwidth || 0;
      var bestBtn = null, bestScore = -1e9;
      var walk = function(p, d) {
        if (!p || d > 4 || p.visible === false) return;
        var pid = (p.id || '').toLowerCase();
        var pt = p.paneltype || '';
        if (pid === 'inventorygrid') return;
        if ((pt === 'Button' || pt === 'TextButton') || pid.indexOf('close') !== -1 || pid.indexOf('cancel') !== -1) {
          var pw = p.actuallayoutwidth || 0, ph = p.actuallayoutheight || 0;
          if (pw >= 16 && pw <= 88 && ph >= 16 && ph <= 88 && p.enabled !== false) {
            var pos = p.GetPositionWithinWindow ? p.GetPositionWithinWindow() : {x: 0, y: 0};
            var isClose = (pid.indexOf('close') !== -1 || pid.indexOf('cancel') !== -1) ? 5000 : 0;
            var sc = isClose + (pos.x - gr.x) - (pos.y - gr.y) * 2;
            if (isClose > 0 || (gw > 200 && pos.x >= gr.x + gw * 0.72 && pos.y <= gr.y + 120)) {
              if (sc > bestScore) { bestScore = sc; bestBtn = p; }
            }
          }
        }
        var n = p.GetChildCount ? p.GetChildCount() : 0;
        for (var i = 0; i < n; i++) walk(p.GetChild(i), d + 1);
      };
      walk(grid, 0);
      if (!bestBtn && searchRoot !== grid) walk(searchRoot, 0);
      if (bestBtn) {
        $.DispatchEvent('Activated', bestBtn, 'mouse');
        closed = true;
      }
    }
    if (!closed) {
      try { $.DispatchEvent('Cancel', grid); } catch (e2) {}
      try { $.DispatchEvent('UIPopupButtonClicked', grid); } catch (e3) {}
    }
  }
} catch (e) {}
]]

B.HIDE_GRID_JS = [[
try {
  var grid = $.GetContextPanel();
  if (grid && grid.IsValid && grid.IsValid() && grid.BHasClass && grid.BHasClass('ShowGrid')) {
    grid.RemoveClass('ShowGrid');
  }
} catch (e) {}
]]

function B.schedule_close_grid(t, delay)
	B.close_grid_plan = {at = (t or os.clock()) + (delay or 0.35), tries = 0}
end

function B.close_socket_grid(force_hide)
	local grid = find("InventoryAugmentGrid")
	if not grid then return false end
	local ok_v, val = pcall(grid.IsValid, grid)
	if not (ok_v and val) then return false end
	if not grid_open() then return true end
	pcall(Engine.RunScript, B.CLOSE_GRID_JS, grid)
	if force_hide then
		pcall(Engine.RunScript, B.HIDE_GRID_JS, grid)
	end
	sockets.next = 0
	return true
end

function B.tick_close_grid()
	local plan = B.close_grid_plan
	if not plan then return end
	local t = os.clock()
	if not grid_open() then
		B.close_grid_plan = nil
		sockets.view = nil
		return
	end
	if t < plan.at then return end
	plan.tries = (plan.tries or 0) + 1
	B.close_socket_grid(plan.tries >= 3)
	if plan.tries >= 4 then
		B.close_grid_plan = nil
	else
		plan.at = t + 0.45
	end
end

-- Scan equipped sockets (0..5) via read_grid(true) and pick the best augment target for a tool.
function B.best_tool_target(tool_name, prof, v, state)
	local hero = Heroes.GetLocal()
	if not hero then return nil, 0 end
	local is_dup = (tool_name == "item_dark_carnival_socket_tool_duplicate")
	local is_upg = (tool_name == "item_dark_carnival_socket_tool_upgrade")
	if not is_dup and not is_upg then return nil, 0 end

	local view = B.read_grid and B.read_grid(true) or nil
	if view and view.cells then
		B._last_grid_snap = view
	else
		view = B._last_grid_snap
	end
	if not (view and view.cells) then return nil, 0 end

	local empty_eq = 0
	local best, best_sc = nil, -1
	for _, cell in ipairs(view.cells) do
		if cell.slot <= 5 then
			local item = NPC.GetItemByIndex(hero, cell.slot)
			local iname = item and Ability.GetName(item) or nil
			if iname then
				local keep = B.keep_score(iname, prof, v, nil)
				for _, sock in ipairs(cell.sockets or {}) do
					if sock.empty then
						empty_eq = empty_eq + 1
					else
						local rar = sock.rarity or 1
						local ab = sock.ability or ""
						local valid = rar > 0 and (not is_upg or rar < 8) and not B.is_other_hero_ability(ab)
						if valid then
							local fake_aug = {ability = ab, rarity = rar, lines = {}}
							local aw, is_main, is_top = augment_worth(fake_aug, iname, prof, v, state)
							local great = is_top or fake_aug.fit == "great" or is_main or (rar >= 4 and aw >= 900)
							if great and aw and aw > 0 then
								local sc = aw * (is_top and 1.35 or (is_main and 1.20 or 1.0)) + keep * 0.08
								if is_dup then sc = sc * (1 + math.min(rar, 6) * 0.06) end
								if sc > best_sc then
									best_sc = sc
									best = {
										cell = cell, sock = sock, item = item, iname = iname,
										ability = ab, rarity = rar, worth = aw, score = sc,
										is_top = is_top, is_main = is_main,
									}
								end
							end
						end
					end
				end
			end
		end
	end
	if is_dup and empty_eq < 1 then return nil, empty_eq end
	return best, empty_eq
end

-- Gold value of a Socket Tool (Upgrade / Duplicate) for the bot.
function B.eval_socket_tool(tool_name, price, prof, v, state)
	if tool_name ~= "item_dark_carnival_socket_tool_upgrade"
		and tool_name ~= "item_dark_carnival_socket_tool_duplicate" then
		return 0
	end
	local best, empty_eq = B.best_tool_target(tool_name, prof, v, state)
	if not best then return 0 end
	local cap_n = B.owned_cap_count(state)
	local early_scale = cap_n < 3 and 0.50 or (cap_n < 5 and 0.85 or 1.10)
	local val
	if tool_name == "item_dark_carnival_socket_tool_duplicate" then
		if empty_eq < 1 then return 0 end
		val = math.max(1500, (best.worth or 1000) * 1.20) * early_scale
	else
		val = math.max(1150, (best.worth or 900) * 0.88 + 380) * early_scale
	end
	return val
end

-- Auto-apply a just-purchased Socket Tool onto the best inserted augment.
function B.tool_step()
	local job = buyer.tool_job
	if not job then return end
	local t = os.clock()
	if t > job.until_t then
		Log.Write("[Build] Таймаут применения инструмента " .. tostring(job.tool or "?") .. " — закрываем сетку")
		if grid_open() then B.schedule_close_grid(t, 0.10) end
		buyer.tool_job = nil
		return
	end
	if t < (job.next or 0) then return end
	job.next = t + 0.25

	if job.clicked then
		if job.tool == "item_dark_carnival_socket_tool_duplicate" then
			local cur_aff = affix_set()
			local spawned = false
			for idx in pairs(cur_aff) do
				if not job.before_aff[idx] then spawned = true break end
			end
			local view2 = grid_open() and read_grid(true) or nil
			if spawned or (view2 and view2.placing) then
				buyer.socket = {
					before = job.before_aff,
					started = t,
					until_t = t + 3.0,
					aug = (view2 and view2.placing) or {ability = job.target_ab or "", rarity = job.target_rar or 3, lines = {}},
				}
				buyer.tool_job = nil
				return
			end
			if not grid_open() and (t - (job.clicked_at or t)) >= 0.70 then
				buyer.tool_job = nil
				return
			end
		else
			if not grid_open() or (t - (job.clicked_at or t)) >= 0.65 then
				if grid_open() then B.schedule_close_grid(t, 0.15) end
				buyer.tool_job = nil
			end
		end
		return
	end

	if not grid_open() then return end
	if (t - job.started) < 0.35 then return end
	local v = B.stats_view()
	local prof = hero_profile(v)
	local state = inventory_state(prof, v)
	local target = B.best_tool_target(job.tool, prof, v, state)
	if not (target and target.sock and target.sock.panel) then
		Log.Write("[Build] Не найден подходящий слот для " .. tostring(job.tool or "?") .. " — закрываем сетку")
		B.schedule_close_grid(t, 0.10)
		buyer.tool_job = nil
		return
	end
	local ok_v, val = pcall(target.sock.panel.IsValid, target.sock.panel)
	if ok_v and val then
		pcall(Engine.RunScript, B.CLICK_SOCKET_JS, target.sock.panel)
		job.clicked = true
		job.clicked_at = t
		job.target_ab = target.ability
		job.target_rar = target.rarity
		B.socket_changed_at = t
		B.sockets_full_sig = nil
		Log.Write(string.format("[Build] Применил %s на %s (слот %d, сокет %d, %s, r=%d)",
			tostring(job.tool):gsub("^item_dark_carnival_socket_tool_", ""),
			tostring(target.iname or "?"):gsub("^item_", ""),
			math.floor(target.cell.slot or 0), math.floor(target.sock.index or 0),
			tostring(target.ability or "?"), math.floor(target.rarity or 1)))
	end
end

-- a bought scroll waits on the socket prompt; dark_carnival_move_affix answers it (slot -1)
local function socket_step()
	local job = buyer.socket
	if not job then return end
	local t = os.clock()
	-- If loose auto-socketing already moved the just-bought affix into a socket, clear silently without a 2.8s timeout!
	if job.started and B.socket_changed_at and B.socket_changed_at > job.started + 0.05 and (t - job.started) >= 0.45 then
		local has_new = false
		for idx in pairs(affix_set()) do
			if not job.before[idx] then has_new = true break end
		end
		if not has_new then
			buyer.socket = nil
			return
		end
	end
	if t > job.until_t then
		local why = job.why or "it never showed up"
		Log.Write("[Build] Примочка не вставлена: " .. why)
		if why:find("no empty socket", 1, true) then
			B.sockets_full_sig = B.inv_signature()
		end
		if grid_open() then B.schedule_close_grid(t, 0.15) end
		buyer.socket = nil
		return
	end
	if t < (job.next or 0) then return end
	job.next = t + 0.3
	local new
	for idx in pairs(affix_set()) do
		if not job.before[idx] then new = idx break end
	end
	if not new then return end
	local view = read_grid(true)
	if not view then job.why = "no socket grid" return end
	local hero = Heroes.GetLocal()
	local v = B.stats_view()
	local prof = hero_profile(v)
	local aug_hint = job.aug or view.placing
	local best, best_keep
	local seen = {}
	for _, cell in ipairs(view.cells) do
		local item = hero and NPC.GetItemByIndex(hero, cell.slot)
		local free = 0
		for _, sock in ipairs(cell.sockets) do
			if sock.empty then
				free = free + 1
				if item and cell.slot <= 5 then
					local keep = B.keep_score(Ability.GetName(item), prof, v, aug_hint)
					if not best or keep > best_keep then best, best_keep = {item = item, sock = sock}, keep end
				end
			end
		end
		if item then seen[#seen + 1] = string.format("%d:%d/%d", math.floor(cell.slot or 0), math.floor(free), #cell.sockets) end
	end
	if not best then
		job.why = "no empty socket (" .. table.concat(seen, " ") .. ")"
		return
	end
	B.sockets_full_sig = nil
	net.send("dark_carnival_move_affix", {{"affix", new}, {"dest_item", Entity.GetIndex(best.item)},
		{"dest_slot", -1}, {"dest_socket", best.sock.index}})
	Log.Write(string.format("[Build] Вставил примочку %d в %s (сокет %d | %s)",
		math.floor(new), Ability.GetName(best.item), math.floor(best.sock.index), table.concat(seen, " ")))
	if B.seen_affixes then B.seen_affixes[new] = true end
	B.slotted_affixes = B.slotted_affixes or {}
	B.slotted_affixes[new] = true
	-- Close the InventoryAugmentGrid prompt right after sending move_affix so it doesn't stay stuck open
	B.schedule_close_grid(t, 0.35)
	buyer.socket = nil
end

-- Auto-socket loose augments obtained outside the shop:
--   * starting augments from the Strange Exchange upgrade tree (starting_augment_1/2/3 -> goes into starting item_boots!)
--   * augments dropped from NPC dialogs, chests, floor pickups
-- Closes InventoryAugmentGrid cleanly once applied or if nothing valid can be placed.
function B.try_auto_socket_loose(sync_only)
	local t = os.clock()
	if t < (B.loose_next or 0) then return end
	local gopen = grid_open()
	local active_ui = gopen or shop_open() or B.pending_loose_move ~= nil
	local has_q = (B.loose_queue and #B.loose_queue > 0) and not (B.sockets_full_sig and B.sockets_full_sig == B.last_inv_sig)
	-- Only scan Abilities.GetAll() rapidly while the socket grid is open or a move is in-flight;
	-- when sync_only (shop open, grid closed), 0.90s is plenty and avoids hammering Abilities.GetAll() during shopping!
	B.loose_next = t + ((gopen or B.pending_loose_move ~= nil) and 0.30 or (sync_only and 0.90 or (has_q and 1.1 or 2.5)))
	if not sync_only and not active_ui and B.seen_affixes ~= nil then
		local sh_al = __require("assets.shared")
		local in_al = sh_al and sh_al.in_airlock
		if in_al == nil then
			local gh = find("DarkCarnivalGameHUD")
			if gh then
				local ok_al, v_al = pcall(B._pclass, gh, "Airlock")
				in_al = ok_al and v_al == true
			end
		end
		if not in_al then
			local sig_now = B.inv_signature()
			if sig_now ~= "" and sig_now == B.last_inv_sig and not has_q then
				return
			end
		end
	end
	local cur = affix_set()
	local tick_new = {}
	if not B.seen_affixes then
		-- Do NOT silently swallow starting augments that already exist on match start!
		-- Keep seen_affixes populated AND queue any unslotted starting affixes belonging to our hero.
		-- (Note: Entity.GetOwner is always nil on item_dark_carnival_affix_* entities in Dark Carnival.)
		B.seen_affixes = {}
		B.loose_queue = {}
		B.shop_new_affixes = {}
		local hk0 = hero_key():lower()
		local hp0 = hk0 ~= "" and ("item_dark_carnival_affix_" .. hk0 .. "_") or nil
		for idx, nm in pairs(cur) do
			B.seen_affixes[idx] = true
			local is_hero_aff = (not hp0) or (nm:sub(1, #hp0) == hp0)
			local is_gen_aff = nm:find("^item_dark_carnival_affix_item_") ~= nil
				or nm:find("^item_dark_carnival_affix_support_") ~= nil
				or nm:find("^item_dark_carnival_affix_event_npc_") ~= nil
				or nm:find("^item_dark_carnival_affix_relic_") ~= nil
			if (is_hero_aff or is_gen_aff)
				and not nm:find("eldritch", 1, true)
				and not nm:find("glass_cannon", 1, true)
				and not nm:find("tiny_shrink", 1, true) then
				B.loose_queue[#B.loose_queue + 1] = idx
			end
		end
	else
		B.loose_queue = B.loose_queue or {}
		B.shop_new_affixes = B.shop_new_affixes or {}
		for idx in pairs(cur) do
			if not B.seen_affixes[idx] then
				B.seen_affixes[idx] = true
				tick_new[#tick_new + 1] = idx
				if sync_only then
					B.shop_new_affixes[#B.shop_new_affixes + 1] = idx
				else
					B.loose_queue[#B.loose_queue + 1] = idx
				end
			end
		end
	end
	if sync_only then return end

	-- Prune affixes that no longer exist
	local kept = {}
	for _, idx in ipairs(B.loose_queue) do
		if cur[idx] then kept[#kept + 1] = idx end
	end
	B.loose_queue = kept

	local open = grid_open()
	local view = open and (sockets.view or read_grid()) or nil
	if open then
		if not view then return end
		if not view.advice and view.placing then
			view.advice = socket_advice(view, hero_profile(B.stats_view()))
		end
		B.loose_grid_since = B.loose_grid_since or t
		local age = t - B.loose_grid_since
		-- If the socket menu is open with NO augment being placed (leftover after insertion), close it!
		if not view.placing then
			if age >= 0.80 then
				B.loose_grid_since = nil
				B.schedule_close_grid(t, 0.05)
			end
			return
		end
		-- Never auto-socket cursed Eldritch augments into our equipped items; close the menu instead
		if view.placing.eldritch or (view.placing.rarity and view.placing.rarity < 0) then
			if age >= 1.2 then
				Log.Write("[Build] Пропускаем проклятую (Eldritch) примочку — закрываем окно сокетов")
				B.loose_grid_since = nil
				B.loose_next = t + 2.5
				B.schedule_close_grid(t, 0.05)
			end
			return
		end
		if age < 0.45 then return end
		local adv = view.advice
		if not (adv and adv.kind == "place" and adv.target and adv.target.cell and adv.target.sock) then
			-- No empty socket available (full inventory): remember signature and close the lingering window
			if age >= 2.2 then
				B.sockets_full_sig = B.inv_signature()
				B.loose_grid_since = nil
				B.loose_next = t + 2.0
				B.schedule_close_grid(t, 0.05)
			end
			return
		end
		local hero = Heroes.GetLocal()
		local item = hero and NPC.GetItemByIndex(hero, adv.target.cell.slot)
		if not item then return end
		local sock = adv.target.sock
		local psig = string.format("%s:%d:%d", tostring(view.placing.ability or ""), math.floor(adv.target.cell.slot or 0), math.floor(sock.index or 0))

		-- Method 1: click the empty socket gear panel directly in Panorama!
		-- Works cleanly for starting augments AND lets Dota close the window natively.
		if B.loose_click_sig ~= psig and sock.panel then
			local ok_v, val = pcall(sock.panel.IsValid, sock.panel)
			if ok_v and val then
				B.loose_click_sig = psig
				B.loose_next = t + 0.75
				B.socket_changed_at = t
				pcall(Engine.RunScript, B.CLICK_SOCKET_JS, sock.panel)
				Log.Write(string.format("[Build] Клик по сокету %d предмета %s для примочки (%s)",
					math.floor(sock.index), Ability.GetName(item), tostring(view.placing.ability or "?")))
				if buyer.socket then
					buyer.socket = nil
				end
				B.schedule_close_grid(t, 0.45)
				return
			end
		end

		-- Method 2: fallback via dark_carnival_move_affix net event
		local want_ab = view.placing.ability and view.placing.ability:lower() or nil
		local pick_pos, aff_idx = nil, nil
		if want_ab and want_ab ~= "" then
			for i = #B.loose_queue, 1, -1 do
				if (cur[B.loose_queue[i]] or ""):find(want_ab, 1, true) then pick_pos = i break end
			end
		end
		pick_pos = pick_pos or (#B.loose_queue > 0 and #B.loose_queue or nil)
		if pick_pos then
			aff_idx = table.remove(B.loose_queue, pick_pos)
		elseif want_ab and want_ab ~= "" then
			-- Fallback for starting augment: find matching affix in already-scanned cur map
			for idx, nm in pairs(cur) do
				if nm:find(want_ab, 1, true) then
					aff_idx = idx
					break
				end
			end
		end
		B.loose_click_sig = nil
		B.loose_grid_since = nil
		B.loose_next = t + 1.2
		if aff_idx then
			B.sockets_full_sig = nil
			net.send("dark_carnival_move_affix", {{"affix", aff_idx}, {"dest_item", Entity.GetIndex(item)},
				{"dest_socket", sock.index}, {"dest_slot", -1}})
			Log.Write(string.format("[Build] Авто-вставка свободной примочки %d (%s) в %s (сокет %d)",
				math.floor(aff_idx), tostring(view.placing.ability or "?"), Ability.GetName(item), math.floor(sock.index)))
			if buyer.socket and (not buyer.socket.before or not buyer.socket.before[aff_idx]) then
				buyer.socket = nil
			end
		end
		B.schedule_close_grid(t, 0.35)
		return
	end

	-- Grid is currently CLOSED: send direct Valve net-event "dark_carnival_move_affix"
	-- {affix=<idx>, dest_item=<item_idx>, dest_slot=-1, dest_socket=<sock_idx>} (verified via dc_action_dumper).
	-- IMPORTANT (verified in dump): Entity.GetOwner(affix) is ALWAYS nil in Dark Carnival!
	-- We identify our own hero's augments via prefix "item_dark_carnival_affix_<hero_key>_" (coop enforces unique heroes),
	-- exclude teammates' hero prefixes, track confirmed slotted affixes + filled socket counts, and verify each move
	-- via the server's incoming "on_affix_socket_changed" (msg 148) acknowledgement.
	B.loose_grid_since = nil
	B.loose_click_sig = nil
	B.slotted_affixes = B.slotted_affixes or {}
	B.bad_affixes = B.bad_affixes or {}

	local hero = Heroes.GetLocal()
	if not (hero and Entity.IsAlive(hero)) then return end
	local hk = hero_key():lower()
	local hero_pref = hk ~= "" and ("item_dark_carnival_affix_" .. hk .. "_") or nil

	-- Read current socket state from InventoryAugmentGrid (works even when closed)
	local gview = read_grid(true)
	local best_sock, best_keep, filled_total, filled_hero_total = nil, -1e9, 0, 0
	local filled_by_ab = {}
	if gview and gview.cells then
		local v_s = B.stats_view()
		local prof_s = hero_profile(v_s)
		for _, cell in ipairs(gview.cells) do
			local it_c = NPC.GetItemByIndex(hero, cell.slot)
			for _, sk in ipairs(cell.sockets or {}) do
				if sk.empty then
					if it_c and cell.slot <= 5 then
						local ks = B.keep_score(Ability.GetName(it_c), prof_s, v_s, nil)
						if ks > best_keep then
							best_keep = ks
							best_sock = {item = it_c, slot = cell.slot, sock = sk}
						end
					end
				else
					filled_total = filled_total + 1
					if sk.ability and sk.ability ~= "" then
						local la = sk.ability:lower():gsub("_dc$", "")
						filled_by_ab[la] = (filled_by_ab[la] or 0) + 1
						if hk ~= "" and la:find("^" .. hk .. "_") then
							filled_hero_total = filled_hero_total + 1
						end
					end
				end
			end
		end
	end

	-- Finalize any in-flight direct dark_carnival_move_affix using on_affix_socket_changed + filled_total delta
	local pm = B.pending_loose_move
	if pm then
		local elapsed = t - (pm.sent_at or t)
		if pm.acked and elapsed >= 0.16 then
			B.pending_loose_move = nil
			B.slotted_affixes[pm.affix] = true
			if gview and filled_total > (pm.filled_before or 0) then
				Log.Write(string.format("[Build] Подтверждена авто-вставка примочки #%d (%s) — занятых сокетов: %d -> %d",
					math.floor(pm.affix), tostring(pm.short or "?"), math.floor(pm.filled_before or 0), math.floor(filled_total)))
				B.no_grid_sock_try = nil
			elseif not gview then
				Log.Write(string.format("[Build] Подтверждена авто-вставка примочки #%d (%s) (on_affix_socket_changed)",
					math.floor(pm.affix), tostring(pm.short or "?")))
				B.no_grid_sock_try = nil
			else
				-- Already-socketed gem simply relocated to our best item socket; mark slotted so we never touch it again
				B.loose_open_next = t + 0.30
			end
		elseif elapsed >= 0.80 then
			B.pending_loose_move = nil
			B.bad_affix_fails = B.bad_affix_fails or {}
			B.perm_bad_affixes = B.perm_bad_affixes or {}
			local fc = (B.bad_affix_fails[pm.affix] or 0) + 1
			B.bad_affix_fails[pm.affix] = fc
			if fc >= 2 then
				B.perm_bad_affixes[pm.affix] = t
				B.bad_affixes[pm.affix] = t
				B.no_grid_sock_try = nil
				if B.deferred_loose then B.deferred_loose[pm.affix] = nil end
			elseif pm.guessed_sock then
				B.no_grid_sock_try = B.no_grid_sock_try or {}
				local nxt = (B.no_grid_sock_try[pm.affix] or 0) + 1
				if nxt <= 1 then
					B.no_grid_sock_try[pm.affix] = nxt
				else
					B.bad_affixes[pm.affix] = t
					B.no_grid_sock_try[pm.affix] = nil
				end
			else
				B.bad_affixes[pm.affix] = t
				B.deferred_loose = B.deferred_loose or {}
				if cur[pm.affix] and not B.slotted_affixes[pm.affix] then
					B.deferred_loose[pm.affix] = true
				end
			end
		else
			return
		end
	end

	-- Prune dead entries ONLY when the affix entity disappeared. Expiring them on a 120/360s
	-- timer made the bot retry already-slotted augments (move_affix -> moon_shard) forever.
	for idx in pairs(B.slotted_affixes) do if not cur[idx] then B.slotted_affixes[idx] = nil end end
	for idx in pairs(B.bad_affixes) do if not cur[idx] then B.bad_affixes[idx] = nil end end
	if B.perm_bad_affixes then
		for idx in pairs(B.perm_bad_affixes) do
			if not cur[idx] then
				B.perm_bad_affixes[idx] = nil
				if B.bad_affix_fails then B.bad_affix_fails[idx] = nil end
			end
		end
	end

	-- When filled_total grows right after new affixes appeared (e.g. bought an item carrying an augment in the shop),
	-- mark ONLY those newly spawned affixes (never older starting augments already waiting in B.loose_queue!)
	local fresh_batch = {}
	for _, sidx in ipairs(B.shop_new_affixes or {}) do
		if cur[sidx] then fresh_batch[#fresh_batch + 1] = sidx end
	end
	for _, nidx in ipairs(tick_new) do
		if cur[nidx] then fresh_batch[#fresh_batch + 1] = nidx end
	end
	B.shop_new_affixes = {}
	if gview and B.last_filled_total ~= nil and filled_total > B.last_filled_total then
		local gained = filled_total - B.last_filled_total
		if #fresh_batch > 0 and #fresh_batch <= gained then
			local fset = {}
			for _, fidx in ipairs(fresh_batch) do
				B.slotted_affixes[fidx] = true
				fset[fidx] = true
			end
			local nq = {}
			for _, qidx in ipairs(B.loose_queue or {}) do
				if not fset[qidx] then nq[#nq + 1] = qidx end
			end
			B.loose_queue = nq
		end
	end
	if gview then B.last_filled_total = filled_total end

	if shop_open() or dialog ~= nil then return end
	local cur_sig = B.inv_signature()
	if cur_sig == "" then return end
	B.deferred_loose = B.deferred_loose or {}
	for didx in pairs(B.deferred_loose) do
		if not cur[didx] or B.slotted_affixes[didx] then B.deferred_loose[didx] = nil end
	end
	-- Whenever inventory changes (new item/upgrade bought -> new empty socket!), reset sockets_full & bad_affixes
	-- and re-queue any loose/NPC augments that were deferred earlier while sockets were full!
	if B.last_inv_sig == nil then
		B.inv_sig_changed_at = t
	elseif B.last_inv_sig ~= cur_sig then
		B.sockets_full_sig = nil
		B.bad_affixes = {}
		B.inv_sig_changed_at = t
		local qset = {}
		for _, qidx in ipairs(B.loose_queue or {}) do qset[qidx] = true end
		for didx in pairs(B.deferred_loose) do
			if cur[didx] and not B.slotted_affixes[didx] and not (B.perm_bad_affixes and B.perm_bad_affixes[didx]) and not qset[didx] then
				B.loose_queue[#B.loose_queue + 1] = didx
				qset[didx] = true
			end
		end
	end
	B.last_inv_sig = cur_sig
	if B.sockets_full_sig and B.sockets_full_sig == cur_sig then return end
	if gview and not best_sock then
		-- All sockets are currently full: remember queued augments in B.deferred_loose so we auto-socket them
		-- immediately as soon as a new item with an empty socket enters the inventory!
		for _, qidx in ipairs(B.loose_queue or {}) do
			if cur[qidx] and not B.slotted_affixes[qidx] then B.deferred_loose[qidx] = true end
		end
		B.sockets_full_sig = cur_sig
		return
	end
	if t < (B.loose_open_next or 0) then return end

	-- Fallback item target when InventoryAugmentGrid hasn't initialized yet (very start of match)
	local guessed_sock = false
	if not best_sock then
		local v_s = B.stats_view()
		local prof_s = hero_profile(v_s)
		for sl = 0, 5 do
			local it_c = NPC.GetItemByIndex(hero, sl)
			if it_c then
				local ks = B.keep_score(Ability.GetName(it_c), prof_s, v_s, nil)
				if ks > best_keep then
					best_keep = ks
					best_sock = {item = it_c, slot = sl, sock = {index = 0}}
				end
			end
		end
		if not best_sock then return end
		guessed_sock = true
	end

	-- Collect teammate hero prefixes so we NEVER try to move a teammate's augment in 4-player co-op
	local ally_prefs = {}
	local ok_hl, all_heroes = pcall(Heroes.GetAll)
	if ok_hl and type(all_heroes) == "table" then
		for _, h in ipairs(all_heroes) do
			if h and h ~= hero then
				local un = (NPC.GetUnitName(h) or ""):gsub("^npc_dota_hero_", ""):lower()
				if un ~= "" and un ~= hk then
					ally_prefs[#ally_prefs + 1] = "item_dark_carnival_affix_" .. un .. "_"
				end
			end
		end
	end

	-- Collect exact slotted entity indices from cached CDOTA_DarkCarnival_GameMode -> m_hAffixManager
	local mgr_slotted = {}
	if Entity.GetField then
		if not (B._gm and Entities.Contains(B._gm)) then B.current_round() end
		local gm_ent = (B._gm and Entities.Contains(B._gm)) and B._gm or nil
		if gm_ent then
			pcall(function()
				local mgr = Entity.GetField(gm_ent, "m_hAffixManager")
				if type(mgr) == "userdata" then
					local n_it = tonumber(Entity.GetField(mgr, "m_vecItemState")) or 0
					for ii = 0, math.min(n_it - 1, 64) do
						local base = string.format("m_vecItemState.%04d.m_vecSocketState", ii)
						local n_sk = tonumber(Entity.GetField(mgr, base)) or 0
						for jj = 0, math.min(n_sk - 1, 6) do
							local ah = Entity.GetField(mgr, string.format("%s.%04d.m_hAffix", base, jj))
							if type(ah) == "userdata" then
								local ai = Entity.GetIndex(ah)
								if ai and ai > 0 then mgr_slotted[ai] = true end
							elseif type(ah) == "number" and ah > 0 and ah ~= 16777215 then
								mgr_slotted[ah & 0x3fff] = true
							end
						end
					end
				end
			end)
		end
	end

	local in_queue = {}
	for _, qidx in ipairs(B.loose_queue or {}) do in_queue[qidx] = true end

	-- Precompute HERO_PLAN affix prefixes once per hero instead of rebuilding strings in the inner loop
	if type(HERO_PLAN) == "table" and B._plan_pref_hk ~= hk then
		B._plan_pref_hk = hk
		local pp = {}
		for ohk in pairs(HERO_PLAN) do
			if ohk ~= hk and type(ohk) == "string" then
				pp[#pp + 1] = "item_dark_carnival_affix_" .. ohk:lower() .. "_"
			end
		end
		B._plan_prefs = pp
	end

	-- Reuse already-scanned cur affix map (no second Abilities.GetAll()!)
	local mgr_has_data = next(mgr_slotted) ~= nil
	local filled_generic = math.max(0, filled_total - filled_hero_total)
	local recent_inv_chg = B.inv_sig_changed_at ~= nil and (t - B.inv_sig_changed_at) < 45.0
	local has_deferred = next(B.deferred_loose or {}) ~= nil
	-- Also check once whenever inventory changed and we have a verified empty socket (covers NPC augments
	-- received earlier when sockets were full, or augments sitting in the backpack badge after hot-reload!).
	local allow_unqueued_gen = mgr_has_data
		or (gview and filled_generic == 0)
		or (gview and best_sock ~= nil and (recent_inv_chg or has_deferred))
		or (not gview and (next(B.slotted_affixes) == nil or has_deferred))
	-- Stop hammering an augment the server refuses to socket (duplicate copies, teammate-only
	-- sockets, unreadable grid). Cap attempts independently of short-lived bad_affixes resets.
	B.affix_attempts = B.affix_attempts or {}
	B.affix_logged = B.affix_logged or {}
	for idx in pairs(B.affix_attempts) do
		if not cur[idx] or B.slotted_affixes[idx] then
			B.affix_attempts[idx] = nil
			B.affix_logged[idx] = nil
		end
	end
	local function affix_exhausted(idx)
		return (B.affix_attempts[idx] or 0) >= 3
	end
	local hero_affs, generic_affs = {}, {}
	for idx, nm in pairs(cur) do
		if not nm:find("eldritch", 1, true)
			and not nm:find("glass_cannon", 1, true) and not nm:find("tiny_shrink", 1, true)
			and not nm:find("^item_dark_carnival_affix_relic_") then
			if idx and not mgr_slotted[idx] and not affix_exhausted(idx)
				and not (B.perm_bad_affixes and B.perm_bad_affixes[idx]) then
				if hero_pref and nm:sub(1, #hero_pref) == hero_pref then
					hero_affs[#hero_affs + 1] = {idx = idx, name = nm, queued = in_queue[idx] == true}
				elseif (in_queue[idx] or (B.deferred_loose and B.deferred_loose[idx]) or allow_unqueued_gen)
					and (not B.slotted_affixes[idx]) and (not B.bad_affixes[idx]) then
					local is_ally = false
					for _, ap in ipairs(ally_prefs) do
						if nm:sub(1, #ap) == ap then is_ally = true break end
					end
					if not is_ally and B._plan_prefs then
						for _, op in ipairs(B._plan_prefs) do
							if nm:sub(1, #op) == op then is_ally = true break end
						end
					end
					if not is_ally then
						generic_affs[#generic_affs + 1] = {idx = idx, name = nm, queued = in_queue[idx] == true or (B.deferred_loose and B.deferred_loose[idx] == true)}
					end
				end
			end
		end
	end
	if #generic_affs > 1 then
		table.sort(generic_affs, function(a, b)
			if a.queued ~= b.queued then return a.queued end
			return a.idx < b.idx
		end)
	end

	-- Pick a verified unslotted hero augment whenever total hero augments exceed hero sockets filled in grid
	local target_aff = nil
	local hero_excess = mgr_has_data or (not gview) or (#hero_affs > filled_hero_total)
	if #hero_affs > 0 and hero_excess then
		local ab_left = {}
		for k, cnt in pairs(filled_by_ab) do ab_left[k] = cnt end
		-- Pass 1: deduct already-confirmed slotted affixes first so same-ability loose augments stay unmatched!
		for _, af in ipairs(hero_affs) do
			if B.slotted_affixes[af.idx] then
				local norm = af.name:gsub("_dc_", "_")
				for ab_k, rem in pairs(ab_left) do
					if rem > 0 and norm:find(ab_k, 1, true) then
						ab_left[ab_k] = rem - 1
						break
					end
				end
			end
		end
		-- Pass 2: collect non-slotted candidates; prefer ones NOT covered by remaining filled_by_ab (and queued ones)
		local unmatched, fallback = {}, {}
		for _, af in ipairs(hero_affs) do
			if (not B.slotted_affixes[af.idx]) and (not B.bad_affixes[af.idx]) then
				local norm = af.name:gsub("_dc_", "_")
				local cov = nil
				if not mgr_has_data then
					for ab_k, rem in pairs(ab_left) do
						if rem > 0 and norm:find(ab_k, 1, true) then cov = ab_k break end
					end
				end
				if cov then
					ab_left[cov] = ab_left[cov] - 1
					fallback[#fallback + 1] = af
				else
					unmatched[#unmatched + 1] = af
				end
			end
		end
		table.sort(unmatched, function(a, b)
			if a.queued ~= b.queued then return a.queued end
			return a.idx < b.idx
		end)
		target_aff = unmatched[1]
		-- Hot-reload case: #hero_affs > filled_hero_total and same-ability gem matched wrong idx -> try remaining candidate
		if (not target_aff) and gview and (#hero_affs > filled_hero_total) then
			target_aff = fallback[1]
		end
	end
	if not target_aff and #generic_affs > 0 then
		target_aff = generic_affs[1]
	end

	if target_aff then
		local sock_idx = best_sock.sock.index
		if guessed_sock and B.no_grid_sock_try and B.no_grid_sock_try[target_aff.idx] then
			sock_idx = B.no_grid_sock_try[target_aff.idx]
		end
		local short_nm = target_aff.name:gsub("^item_dark_carnival_affix_", "")
		B.pending_loose_move = {
			affix = target_aff.idx,
			short = short_nm,
			filled_before = filled_total,
			sent_at = t,
			acked = false,
			guessed_sock = guessed_sock,
		}
		B.loose_open_next = t + 0.55
		B.loose_next = t + 0.25
		B.sockets_full_sig = nil
		-- Remove from loose_queue immediately
		local nq = {}
		for _, qidx in ipairs(B.loose_queue or {}) do
			if qidx ~= target_aff.idx then nq[#nq + 1] = qidx end
		end
		B.loose_queue = nq
		net.send("dark_carnival_move_affix", {
			{"affix", target_aff.idx},
			{"dest_item", Entity.GetIndex(best_sock.item)},
			{"dest_slot", -1},
			{"dest_socket", sock_idx},
		})
		B.affix_attempts[target_aff.idx] = (B.affix_attempts[target_aff.idx] or 0) + 1
		-- One line per augment is enough: failed retries are silent.
		if not B.affix_logged[target_aff.idx] then
			B.affix_logged[target_aff.idx] = true
			Log.Write(string.format("[Build] Авто-вставка свободной примочки #%d (%s) -> %s (сокет %d%s)",
				math.floor(target_aff.idx), short_nm,
				Ability.GetName(best_sock.item):gsub("^item_", ""), math.floor(sock_idx),
				guessed_sock and ", без грида" or ""))
		end
		if buyer.socket and (not buyer.socket.before or not buyer.socket.before[target_aff.idx]) then
			buyer.socket = nil
		end
		return
	end
	B.loose_open_next = t + 1.5
end

local function send_purchase(pick, way, forced_part)
	if pick.kind == "craft" then
		-- Explicit final combine: unlock components so the recipe can consume them.
		if B.release_locks_for_target(pick.item) and dev_mode() then
			Log.Write("[Build] Combine unlock под цель " .. tostring(pick.item):gsub("^item_", ""))
		end
		B.release_locks_for_item_parts(pick.item)
		-- "CRAFTABLE FROM INVENTORY:" recipe upgrade
		-- Way 1 (exact client protocol from dc_action_dumper): dark_carnival_buy_item with recipe item_id, affix_id=-1, shop_item_index=-1, shop_component_index=-1.
		-- Never touches Panorama DOM so it can NEVER accidentally click RerollButton!
		local rid, rec_name, item_id = nil, nil, nil
		local is_free_craft = (pick.no_recipe == true) or ((pick.cost or pick.price or 0) == 0)
		if pick.item and not pick.unknown_craft then
			item_id = ITEM_IDS[pick.item]
			local short = pick.item:gsub("^item_", "")
			rec_name = "item_recipe_" .. short
			rid = ITEM_IDS[rec_name]
			if not rid and short:find("^dc_") then
				local alt = "item_recipe_" .. short:gsub("^dc_", "")
				if ITEM_IDS[alt] then rec_name, rid = alt, ITEM_IDS[alt] end
			elseif not rid then
				local alt = "item_recipe_dc_" .. short
				if ITEM_IDS[alt] then rec_name, rid = alt, ITEM_IDS[alt] end
			end
		end
		if is_free_craft then
			-- 0g recipe-less combines (e.g. Bloodstone = Veil + Soul Booster, Kaya & Sange, S&Y, Y&K):
			-- way 1: direct net packet with final item_id (safe, never touches Panorama);
			-- way 2: click the exact bottom "CRAFTABLE FROM INVENTORY" button panel;
			-- way 3: root JS lookup inside Craftable container (strictly excludes RerollButton);
			-- way 4: fallback net packet with item_recipe_* id (in case server expects 0g recipe id).
			if way == 1 and item_id then
				net.send("dark_carnival_buy_item", {
					{"item_id", item_id},
					{"affix_id", -1},
					{"affix_level", 0},
					{"shop_item_index", -1},
					{"shop_component_index", -1},
				})
				Log.Write(string.format("[Build] Бесплатный крафт 0g (net #%d): %s (way=1)",
					math.floor(item_id), tostring(pick.item):gsub("^item_", "")))
				return true, nil
			end
			if way <= 2 and pick.panel and pick.panel ~= (shop.specials and shop.specials.reroll_panel) then
				local ok_v, val = pcall(pick.panel.IsValid, pick.panel)
				if ok_v and val and pcall(Engine.RunScript, B.BUY_CRAFT_JS, pick.panel) then
					Log.Write(string.format("[Build] Бесплатный крафт 0g (кнопка): %s (way=2)",
						tostring(pick.item or "?"):gsub("^item_", "")))
					return true, nil
				end
			end
			if way <= 3 and B.buy_craft_by_root_js(pick.index or 0, pick.unknown_craft and "" or pick.item, 0) then
				Log.Write(string.format("[Build] Бесплатный крафт 0g (JS): %s (way=3)",
					tostring(pick.item or "?"):gsub("^item_", "")))
				return true, nil
			end
			if rid then
				net.send("dark_carnival_buy_item", {
					{"item_id", rid},
					{"affix_id", -1},
					{"affix_level", 0},
					{"shop_item_index", -1},
					{"shop_component_index", -1},
				})
				Log.Write(string.format("[Build] Бесплатный крафт 0g (net recipe #%d): %s (way=4)",
					math.floor(rid), rec_name:gsub("^item_recipe_", "")))
				return true, nil
			end
			return false, "free craft failed"
		end
		if way == 1 and rid then
			net.send("dark_carnival_buy_item", {
				{"item_id", rid},
				{"affix_id", -1},
				{"affix_level", 0},
				{"shop_item_index", -1},
				{"shop_component_index", -1},
			})
			Log.Write(string.format("[Build] Крафт рецепта (net #%d): %s (%dg, way=1)",
				math.floor(rid), rec_name:gsub("^item_recipe_", ""), math.floor(pick.cost or 0)))
			return true, nil
		end
		if pick.synthetic then return false, "synthetic net recipe failed" end
		if way <= 2 and pick.panel and pick.panel ~= (shop.specials and shop.specials.reroll_panel) then
			local ok_v, val = pcall(pick.panel.IsValid, pick.panel)
			if ok_v and val and pcall(Engine.RunScript, B.BUY_CRAFT_JS, pick.panel) then
				Log.Write(string.format("[Build] Крафт из инвентаря: %s (%dg, way=2)",
					tostring(pick.item or "?"):gsub("^item_", ""), math.floor(pick.cost or 0)))
				return true, nil
			end
		end
		if way <= 3 and B.buy_craft_by_root_js(pick.index or 0, pick.unknown_craft and "" or pick.item, pick.cost or 0) then
			Log.Write(string.format("[Build] Крафт из инвентаря: %s (%dg, way=3)",
				tostring(pick.item or "?"):gsub("^item_", ""), math.floor(pick.cost or 0)))
			return true, nil
		end
		if rid then
			net.send("dark_carnival_buy_item", {
				{"item_id", rid},
				{"affix_id", -1},
				{"affix_level", 0},
				{"shop_item_index", -1},
				{"shop_component_index", -1},
			})
			return true, nil
		end
		return false, nil
	elseif pick.kind == "life" then
		if way == 2 and pick.panel then
			local ok_v, val = pcall(pick.panel.IsValid, pick.panel)
			if ok_v and val and pcall(Engine.RunScript, B.BUY_PANEL_JS, pick.panel) then return true, nil end
		end
		net.send("dark_carnival_purchase_life", {})
		return true, nil
	elseif pick.kind == "scroll" and pick.index ~= nil then
		-- the scroll lands as a loose augment; socket_step puts it in the best long-term item
		buyer.socket = {before = affix_set(), started = os.clock(), until_t = os.clock() + 2.8, aug = pick.aug}
		if way == 2 and pick.panel then
			local ok_v, val = pcall(pick.panel.IsValid, pick.panel)
			if ok_v and val and pcall(Engine.RunScript, B.BUY_PANEL_JS, pick.panel) then return true, nil end
		end
		net.send("dark_carnival_purchase_enchantment_scroll", {{"purchase_index", pick.index}})
		return true, nil
	elseif pick.kind == "offer" and pick.index ~= nil then
		if pick.item and TOOL_GOLD[pick.item] then buyer.pending_tool = pick.item end
		if way == 2 and pick.panel then
			local ok_v, val = pcall(pick.panel.IsValid, pick.panel)
			if ok_v and val and pcall(Engine.RunScript, B.BUY_PANEL_JS, pick.panel) then return true, nil end
		end
		net.send("dark_carnival_purchase_limited_time_offer", {{"purchase_index", pick.index}})
		return true, nil
	elseif pick.parts and pick.slot ~= nil then
		local part = forced_part or B.next_unowned_part(pick)
		local id = part and part.item and ITEM_IDS[part.item]
		if part and part.index ~= nil then
			-- If this component would auto-assemble a pair the target doesn't want, lock the owned
			-- partner first (e.g. Yasha for Conjurer's Catalyst). It is unlocked when the target is built.
			local locked = B.ensure_combine_lock(pick, part, shop.counts)
			if locked and dev_mode() then
				Log.Write(string.format("[Build] Combine lock: %s под цель %s",
					tostring(part.item or pick.item):gsub("^item_", ""),
					tostring(pick.purpose_item or "?"):gsub("^item_", "")))
			end
			-- Explicit recipe row is the final combine: release so it can consume locked parts.
			if part.item and part.item:find("^item_recipe_") then
				if B.release_locks_for_target(pick.item) and dev_mode() then
					Log.Write("[Build] Combine unlock под цель " .. tostring(pick.item):gsub("^item_", ""))
				end
				B.release_locks_for_item_parts(pick.item)
			end
			-- Rotate through 4 distinct delivery methods starting from the cached working one (`B.preferred_buy_way`):
			-- 1 = net event + affix_id, 2 = native Panorama row button JS, 3 = net event without affix_id, 4 = DotaHud root JS by slot+vis_index
			local pref = B.preferred_buy_way or 1
			local mode = ((pref - 1 + (way - 1)) % 4) + 1
			-- If ITEM_IDS lacks this component name (e.g. brand-new patch item), jump straight to JS click
			if not id and (mode == 1 or mode == 3) then mode = (way % 2 == 1) and 2 or 4 end
			if mode == 2 and B.part_panel_valid(part) then
				if pcall(Engine.RunScript, B.BUY_ROW_JS, part.panel) then return true, part, mode end
			elseif mode == 4 then
				if B.buy_row_by_root_js(pick.slot, part.index, part.vis_index or part.index) then return true, part, mode end
			end
			if id then
				local affix, level = row_affix(part, mode == 3 and 2 or 1)
				net.send("dark_carnival_buy_item", {{"item_id", id}, {"affix_id", affix}, {"affix_level", level},
					{"shop_item_index", pick.slot}, {"shop_component_index", part.index}})
				buyer.bought_at[part.item or ("slot:" .. tostring(part.index))] = os.clock()
				return true, part, mode
			end
			if B.part_panel_valid(part) and pcall(Engine.RunScript, B.BUY_ROW_JS, part.panel) then
				return true, part, 2
			end
			if B.buy_row_by_root_js(pick.slot, part.index, part.vis_index or part.index) then
				return true, part, 4
			end
		end
	end
	return false, nil, nil
end

local function pick_key(pick)
	return (pick.item or (pick.aug and pick.aug.ability) or pick.kind or "?") .. ":" .. tostring(pick.slot or pick.index or 0)
end

local function finish_shopping(reason)
	buyer.done = true
	buyer.active = nil
	B.shop_done_at = os.clock()
	local sh = __require("assets.shared")
	local eid = (dialog and dialog.entindex) or (sh and sh.shop_entindex) or -1
	Config.WriteString("dc_shared", "shop_done", tostring(eid))
	local extra = reason and (" (" .. reason .. ")") or ""
	local done_msg = "[Build] Лавка завершена, золото: " .. tostring(gold()) .. extra
	Log.Write(done_msg)
	if sh and sh.push_log then sh.push_log(done_msg) end
end

local function force_read_shop(t)
	-- Buying/rerolling/affix actions can fire several times in a row; each forced read is a full
	-- DOM parse. Never run two of them back to back within 0.35s.
	local c = os.clock()
	if c - (shop.last_read_at or 0) < 0.35 then return end
	shop.next = t + 1.0
	local profile_started = shop.profile_start()
	read_shop()
	shop.profile_finish("read", profile_started)
end

local function log_shop_plan(money)
	if buyer.plan_logged then return end
	buyer.plan_logged = true
	local v = shop.view
	local src = (v and v.data and (v.data.games or 0) >= 12)
		and string.format("stats:%dg", math.floor(v.data.games)) or "offline_plan"
	local items = {}
	for i, p in ipairs(shop.picked or {}) do
		local nm = p.item or (p.aug and p.aug.ability) or p.kind or "?"
		items[#items + 1] = string.format("%d)%s[%s,c=%d,net=%+d]", i, nm:gsub("^item_", ""), tostring(p.tag or ""), math.floor(p.cost or 0), math.floor(p.net or 0))
	end
	local save_txt = ""
	if shop.save_target then
		local st_tag = shop.save_target.kind == "craft" and "рецепт " or ""
		save_txt = string.format(" | копим на %s%s (%d/%d)", st_tag, (shop.save_target.item or "?"):gsub("^item_", ""), math.floor(money), math.floor(shop.save_target.cost or 0))
	end
	local craft_txt = ""
	local crs = shop.specials and shop.specials.crafts or {}
	if #crs > 0 then
		local cn = {}
		for _, cr in ipairs(crs) do
			cn[#cn + 1] = string.format("%s(%dg)", (cr.item or "recipe"):gsub("^item_", ""), math.floor(cr.cost or 0))
		end
		craft_txt = " | craft: " .. table.concat(cn, ",")
	end
	local cap_n = B.owned_cap_count(shop.state)
	local off_n = #(shop.offers or {})
	local gnote = money == 0 and ("/" .. tostring(B.last_gold_src or "?")) or ""
	local ph = B.build_phase(shop.state, shop.view)
	local ph_ru = ph == "affixes" and "примочки" or (ph == "upgrade" and "апгрейд" or "сбор")
	local plan_msg = string.format("[Build] План (%s, gold=%d%s, offers=%d, items=%d/%d [%s], lam=%.2f): %s%s%s",
		src, math.floor(money), gnote, math.floor(off_n), math.floor(cap_n), math.floor(B.max_items_cap()), ph_ru, shop.lambda or 0.95,
		#items > 0 and table.concat(items, " ") or "копить", save_txt, craft_txt)
	Log.Write(plan_msg)
	local sh_bp = __require("assets.shared")
	if sh_bp and sh_bp.push_log then sh_bp.push_log(plan_msg) end
end

local function auto_buy()
	local t = os.clock()
	-- a bought augment gets its socket before the next purchase
	if buyer.socket then
		local sh_s = __require("assets.shared")
		if sh_s then sh_s.shop_active_at = t end
		socket_step()
		return
	end
	if buyer.done or t < buyer.next then return end

	local money = gold()

	-- Evaluate pending shop reroll click
	if buyer.reroll_wait then
		local rw = buyer.reroll_wait
		force_read_shop(t)
		local cur_sig_shop = B.shop_signature()
		local sig_changed = cur_sig_shop ~= rw.sig
		local gold_dropped = money < rw.gold
		local paid_synced = (rw.cost or 0) <= 0 or gold_dropped or t >= rw.until_t
		if (sig_changed and paid_synced) or gold_dropped then
			local spent = math.max(0, rw.gold - money)
			if (rw.cost or 0) == 0 and spent == 0 then
				buyer.free_rerolls = (buyer.free_rerolls or 0) + 1
				Log.Write(string.format("[Build] Бесплатный реролл лавки #%d (осталось %d)", buyer.free_rerolls, math.floor(money)))
			else
				buyer.rerolls = (buyer.rerolls or 0) + 1
				B.shop_rerolls_done = buyer.rerolls
				Log.Write(string.format("[Build] Реролл лавки #%d за %d (осталось %d)", buyer.rerolls, math.floor(spent), math.floor(money)))
			end
			buyer.reroll_wait = nil
			buyer.gold, buyer.expect_cost, buyer.shop_sig = nil, nil, nil
			buyer.skip = {}
			buyer.pin_tries = {}
			buyer.misses = 0
			buyer.plan_logged = false
			buyer.next = t + 0.35
			return
		elseif t < rw.until_t then
			buyer.next = t + 0.30
			return
		elseif rw.way == 1 then
			rw.way = 2
			rw.until_t = t + 1.15
			B.trigger_reroll(2)
			buyer.next = t + 0.65
			return
		else
			buyer.reroll_wait = nil
			buyer.reroll_blocked = true
			Log.Write("[Build] Реролл лавки не обновил товары — завершаем визит")
		end
	end

	-- Evaluate outcome of previous purchase packet (including 0g free inventory combines where gold doesn't drop!)
	if buyer.gold ~= nil then
		local free_craft_ok = false
		if buyer.craft_expect and (buyer.craft_expect.price or 0) == 0 then
			local ce0 = buyer.craft_expect
			local got0 = (not ce0.unknown) and ce0.item and (B.count_owned(ce0.item) > (ce0.before or 0))
			local sig0 = ce0.unknown and (B.inv_signature() ~= ce0.sig)
			if got0 or sig0 then free_craft_ok = true end
		end
		if money < buyer.gold or free_craft_ok then
			local spent = math.max(0, buyer.gold - money)
			local bought_life = buyer.key == "life:0"
			local ce = buyer.craft_expect
			buyer.craft_expect = nil
			if ce then
				local got_item = (not ce.unknown) and ce.item and (B.count_owned(ce.item) > (ce.before or 0))
				local sig_changed = B.inv_signature() ~= ce.sig
				local price_ok = ((ce.price or 0) == 0 and spent == 0)
					or ((ce.price or 0) > 0 and math.abs(spent - ce.price) <= math.max(80, ce.price * 0.25))
				if (not ce.unknown and not got_item) or (ce.unknown and (not sig_changed or not price_ok)) then
					Log.Write(string.format("[Build] СТОП craft: списано %dg (ожидалось %dg), но %s не появился в инвентаре — отключаем craft в этой лавке!",
						math.floor(spent), math.floor(ce.price or 0), tostring(ce.item or "?")))
					buyer.skip[ce.key or buyer.key or "?"] = true
					buyer.craft_disabled = true
					buyer.misses, buyer.way, buyer.gold = 0, 1, nil
					force_read_shop(t)
					buyer.next = t + 0.50
					return
				end
			end
			local rr_c = shop.specials and shop.specials.reroll_cost
			local exp_c = buyer.expect_cost or (buyer.active and (buyer.active.cost or buyer.active.price))
			local shop_rerolled = false
			if rr_c and rr_c > 0 and math.abs(spent - rr_c) <= 2 then
				if not exp_c or math.abs(spent - exp_c) >= 20 then
					shop_rerolled = true
				elseif buyer.shop_sig then
					force_read_shop(t)
					if B.shop_signature() ~= buyer.shop_sig then shop_rerolled = true end
				end
			end
			if shop_rerolled then
				Log.Write(string.format("[Build] Списано %dg (= цена реролла %dg вместо %s) — обновляем витрину лавки",
					math.floor(spent), math.floor(rr_c), tostring(buyer.last_part_name or buyer.key or "?")))
				if buyer.last_kind == "scroll" or (buyer.active and buyer.active.kind == "scroll") then buyer.socket = nil end
				buyer.misses, buyer.way, buyer.gold, buyer.expect_cost, buyer.shop_sig = 0, 1, nil, nil, nil
				force_read_shop(t)
				buyer.next = t + 0.45
				return
			end
			if buyer.last_mode then B.preferred_buy_way = buyer.last_mode end
			local buy_msg = string.format("[Build] Куплено %s за %d (осталось %d%s)",
				buyer.last_part_name or buyer.key or "?", math.floor(spent), math.floor(money),
				buyer.active and buyer.active.partial and ", часть" or "")
			Log.Write(buy_msg)
			local sh_bb = __require("assets.shared")
			if sh_bb and sh_bb.push_log then sh_bb.push_log(buy_msg) end
			buyer.misses, buyer.way = 0, 1
			buyer.gold, buyer.expect_cost, buyer.shop_sig = nil, nil, nil
			if buyer.pending_tool then
				local tool = buyer.pending_tool
				buyer.pending_tool = nil
				buyer.tool_job = {tool = tool, started = t, until_t = t + 4.8, before_aff = affix_set()}
			end
			if bought_life then
				buyer.skip["life:0"] = nil
				buyer.plan_logged = false
			end
			if buyer.active then
				buyer.active.wait_ui_until = t + 1.8
				buyer.active.last_spent_at = t
				buyer.active.sig_after = B.inv_signature()
				if buyer.active.partial then
					-- Single step of a partial craft succeeded: clear active so we re-evaluate, buy another affordable
					-- component if possible, and pin the card if we're out of gold!
					buyer.active = nil
				end
			end
			-- Immediately refresh Panorama state instead of waiting for the 1s timer;
			-- give LifeItem a tiny extra beat to flip AtMaxLives / update next life's price
			force_read_shop(t)
			buyer.next = t + (bought_life and 0.55 or 0.30)
			return
		else
			buyer.misses = buyer.misses + 1
			buyer.way = buyer.way + 1
			buyer.gold = nil
			buyer.craft_expect = nil
			local max_way = buyer.active and 4 or (buyer.last_kind == "craft" and 4 or 2)
			if buyer.way > max_way then
				local pinfo = buyer.last_part_name and string.format(" (id=%s, free=%d)", tostring(ITEM_IDS[buyer.last_part_name]), B.free_total_slots()) or ""
				Log.Write("[Build] Не удалось купить " .. tostring(buyer.last_part_name or buyer.key) .. pinfo .. ", пропуск")
				if buyer.active and buyer.active.partial and buyer.active.last_part_idx ~= nil then
					buyer.skip[(buyer.key or "?") .. ":p" .. tostring(buyer.active.last_part_idx)] = true
				else
					buyer.skip[buyer.key or "?"] = true
				end
				-- Don't let an already-maxed life rejection burn the item retry budget
				if buyer.key == "life:0" then buyer.misses = math.max(0, buyer.misses - 2) end
				buyer.way = 1
				buyer.active = nil
			elseif buyer.active then
				-- Retry the exact same component using the next delivery method (net+affix / row JS / net no-affix / root JS)
				buyer.active.last_part_idx = nil
				buyer.active.wait_ui_until = 0
			end
		end
	end

	buyer.next = t + 0.70
	if buyer.misses >= 11 then
		finish_shopping("слишком много отказов")
		return
	end

	-- Atomic completion of a started multi-part card (never leave orphaned Staff/Helm behind!)
	if buyer.active then
		local act = buyer.active
		force_read_shop(t)
		-- Done if owned count of finished item increased
		if B.count_owned(act.item) > act.before_count then
			Log.Write("[Build] Собрано полностью: " .. tostring(act.item))
			buyer.active = nil
			B.sockets_full_sig = nil
			buyer.next = t + 0.35
			return
		end
		local offer = B.find_offer(act.slot, act.item)
		if not offer then
			Log.Write("[Build] Карточка завершена/закрыта: " .. tostring(act.item))
			buyer.active = nil
			buyer.next = t + 0.35
			return
		end
		-- Wait briefly for UI to flip the just-bought row to OwnedItem so we never double-buy it
		if act.last_part_idx ~= nil and t < (act.wait_ui_until or 0) then
			for _, pt in ipairs(offer.parts or {}) do
				if pt.index == act.last_part_idx and not pt.owned then
					buyer.next = t + 0.25
					return
				end
			end
			act.last_part_idx = nil
		end
		local next_part = B.next_unowned_part(offer, act.last_part_idx, act.partial and money or nil)
		if not next_part then
			local still_missing = act.partial and B.next_unowned_part(offer, nil, nil) or nil
			if still_missing then
				-- Finished buying all affordable components of a partial craft (e.g. bought Ogre Axe for Sange):
				-- remember & pin the card immediately so it stays for the next backstage shop!
				buyer.crafted_items = buyer.crafted_items or {}
				buyer.crafted_items[act.item] = true
				if ui.auto_pin and ui.auto_pin:Get() and not offer.pinned and offer.slot ~= nil then
					if B.send_lock_item(offer.slot, offer.item, true) then
						offer.pinned = true
						buyer.pin_tries = buyer.pin_tries or {}
						buyer.pin_tries[string.format("slot:%d:%s:1", math.floor(offer.slot), offer.item)] = 1
						shop.next = 0
						buyer.pin_next = t + 0.45
						Log.Write(string.format("[Build] Куплена часть %s — закрепили карточку для докрафта (осталось %d)",
							(act.item or "?"):gsub("^item_", ""), math.floor(money)))
					end
				end
			elseif not act.partial then
				Log.Write("[Build] Все части куплены: " .. tostring(act.item))
			end
			buyer.active = nil
			buyer.next = t + 0.50
			return
		end
		if next_part.price and next_part.price > money then
			Log.Write(string.format("[Build] Не хватило золота дособрать %s (%s стоит %d, есть %d) — закрепляем",
				tostring(act.item), tostring(next_part.item), math.floor(next_part.price), math.floor(money)))
			buyer.crafted_items = buyer.crafted_items or {}
			buyer.crafted_items[act.item] = true
			if ui.auto_pin and ui.auto_pin:Get() and not offer.pinned and offer.slot ~= nil then
				if B.send_lock_item(offer.slot, offer.item, true) then
					offer.pinned = true
					buyer.pin_tries = buyer.pin_tries or {}
					buyer.pin_tries[string.format("slot:%d:%s:1", math.floor(offer.slot), offer.item)] = 1
					shop.next = 0
					buyer.pin_next = t + 0.45
				end
			end
			buyer.skip[pick_key(offer)] = true
			buyer.active = nil
			return
		end
		if t - act.started > 18 then
			Log.Write("[Build] Таймаут сборки карточки " .. tostring(act.item))
			buyer.skip[pick_key(offer)] = true
			buyer.active = nil
			return
		end
		buyer.key = pick_key(offer)
		buyer.last_part_name = next_part.item or ("part#" .. tostring(next_part.index))
		local ok_s, sent, mode = send_purchase(offer, buyer.way, next_part)
		if ok_s and sent then
			act.last_part_idx = sent.index
			buyer.last_mode = mode
			buyer.gold = money
			buyer.expect_cost = next_part.price or 0
			buyer.shop_sig = B.shop_signature()
		else
			buyer.skip[buyer.key] = true
			buyer.active = nil
		end
		return
	end

	-- Fresh visit / next item from plan: wait up to 2 short beats if Panorama hasn't populated gold or shop cards yet
	if not buyer.plan_logged then
		local tries = buyer.zero_gold_tries or 0
		if tries < 2 and (money == 0 or #(shop.offers or {}) == 0) then
			cached["Currency"], cached["ShopFrame"], cached["BasicItemsContainer"] = nil, nil, nil
			force_read_shop(t)
			money = gold()
			if money == 0 or #(shop.offers or {}) == 0 then
				buyer.zero_gold_tries = tries + 1
				buyer.next = t + 0.55
				return
			end
		end
	end
	force_read_shop(t)
	money = shop.money or gold()
	log_shop_plan(money)

	local cur_sig = B.inv_signature()
	local final_s = B.is_final_shop()
	local sh_act = __require("assets.shared")
	local life = shop.specials and shop.specials.life
	local life_key = life and pick_key(life) or "life:0"
	local want_max_life = life and life.price and life.price > 0 and not buyer.skip[life_key]
		and B.want_life_priority(life) or false
	local pick
	-- Buy missing life immediately when affordable (never freezes the shop when unaffordable!)
	if want_max_life and money >= life.price then
		pick = life
	end
	if not pick then
		for _, p in ipairs(shop.picked or {}) do
			local k = pick_key(p)
			if not buyer.skip[k] then
				if p.kind == "craft" and (p.cost or 0) <= money then
					if buyer.craft_disabled then
						buyer.skip[k] = true
					else
						-- Ready "CRAFTABLE FROM INVENTORY" recipe combines owned components and FREES slots (works even at 9/9!)
						pick = p
						break
					end
				elseif p.kind == "scroll" and B.sockets_full_sig and B.sockets_full_sig == cur_sig then
					buyer.skip[k] = true
					Log.Write("[Build] Пропуск свитка (нет пустых сокетов)")
				elseif p.parts and p.slot ~= nil then
					local need_gold = math.max(p.cost or 0, p.parts_sum or 0)
					local buyable, why_no = B.all_parts_buyable(p)
					local fits, free_tot = B.slots_can_fit(p)
					local owned_all = math.max(B.card_part_counts(p), B.effective_owned_parts(p, shop.counts))
					local has_pair = B.owned_pair_upgrade(p.item, shop.counts or {}, shop.view) ~= nil
					if not B.cap_allows(p.item, owned_all, shop.state, p.is_core, p.cost, has_pair, p.pinned, shop.view) then
						buyer.skip[k] = true
						Log.Write(string.format("[Build] Пропуск %s: лимит предметов (%d/%d, только апгрейды)",
							tostring(p.item):gsub("^item_", ""), math.floor(B.owned_cap_count(shop.state)), math.floor(B.max_items_cap())))
					elseif not buyable then
						buyer.skip[k] = true
						Log.Write("[Build] Пропуск " .. tostring(p.item) .. ": " .. tostring(why_no))
					elseif money < need_gold then
						buyer.skip[k] = true
					elseif not fits then
						buyer.skip[k] = true
						Log.Write(string.format("[Build] Пропуск %s: мало слотов (свободно %d)", tostring(p.item), math.floor(free_tot or 0)))
					else
						pick = p
						break
					end
				elseif (p.cost or 0) <= money then
					local is_equip_lto = p.kind == "offer" and p.item
						and p.item ~= "item_aghanims_shard"
						and not p.item:find("^item_dark_carnival_relic_")
						and not TOOL_GOLD[p.item]
					local lto_pair = is_equip_lto and B.owned_pair_upgrade(p.item, shop.counts or {}, shop.view) ~= nil
					if is_equip_lto and not B.cap_allows(p.item, 0, shop.state, p.is_core, p.cost, lto_pair, false, shop.view) then
						buyer.skip[k] = true
						Log.Write(string.format("[Build] Пропуск LTO %s: лимит предметов (%d/%d, только апгрейды)",
							tostring(p.item):gsub("^item_", ""), math.floor(B.owned_cap_count(shop.state)), math.floor(B.max_items_cap())))
					elseif is_equip_lto and B.free_total_slots() < 1 then
						buyer.skip[k] = true
						Log.Write("[Build] Пропуск LTO " .. tostring(p.item) .. ": нет свободных слотов (9/9)")
					else
						pick = p
						break
					end
				end
			end
		end
	end

	-- Fallback: if plan_shop skipped a card we explicitly pinned or already started crafting (e.g. tight 5/6 slot_tax),
	-- buy it directly once we have the gold instead of rerolling around our own pinned item!
	if not pick then
		local best_pin, best_pm
		for _, o in ipairs(shop.offers or {}) do
			local k = pick_key(o)
			if o.item and o.parts and o.slot ~= nil and not buyer.skip[k] and not B.NEVER_BUY[o.item] and B.count_owned(o.item) == 0 then
				local owned_all, owned_real = B.card_part_counts(o)
				local eff_owned = math.max(owned_all, B.effective_owned_parts(o, shop.counts))
				local started = owned_real > 0 or (buyer.crafted_items and buyer.crafted_items[o.item] == true)
				local curse_bad = (o.aug_fit == "curse") and not o.is_core
				if (o.pinned or started) and not curse_bad and ((o.mult or 0) >= 0.80 or o.is_ach_relic or o.is_ach_relic_part) then
					local need_gold = math.max(o.cost or 0, o.parts_sum or 0)
					local has_pair = B.owned_pair_upgrade(o.item, shop.counts or {}, shop.view) ~= nil
					if need_gold > 0 and money >= need_gold
						and B.cap_allows(o.item, eff_owned, shop.state, o.is_core, o.cost, has_pair, o.pinned)
						and B.all_parts_buyable(o) and B.slots_can_fit(o) then
						local pm = (started and 2.0 or 0) + (o.is_core and 1.0 or 0) + (o.mult or 0)
						if not best_pin or pm > best_pm then best_pin, best_pm = o, pm end
					end
				end
			end
		end
		if best_pin then
			pick = best_pin
			Log.Write(string.format("[Build] Покупаем закреплённый/начатый %s за %dg (items=%d/%d)",
				(pick.item or "?"):gsub("^item_", ""), math.floor(pick.cost or 0),
				math.floor(B.owned_cap_count(shop.state)), math.floor(B.max_items_cap())))
		end
	end

	-- Save for an unaffordable life ONLY when truly on our last life (0-1 hearts), NOT in the final pre-boss shop,
	-- and within <=1000g (>=75% already in hand) — never hoard gold when we already have 2+ lives or before Cogliacci!
	local last_life = life and (life.filled or 0) <= 1
	local saving_last_life = (not final_s) and last_life and life.price and money < life.price
		and money >= life.price * 0.75 and (life.price - money) <= 1000
	if pick and saving_last_life and pick.kind ~= "life" and pick.kind ~= "craft" then
		if B.manage_pins(money) then
			if sh_act then sh_act.shop_active_at = t end
			buyer.next = t + 0.45
			return
		end
		finish_shopping(string.format("копим %d/%d на последнюю жизнь", math.floor(money), math.floor(life.price)))
		return
	end

	if not pick then
		-- Late-game 6/6 weak-slot swap (e.g. 27k gold stuck with orphaned raw components like Blade of Alacrity / Talisman of Evasion)
		if not saving_last_life and B.try_swap_weak_slot and B.try_swap_weak_slot(money, final_s, t) then
			if sh_act then sh_act.shop_active_at = t end
			buyer.next = t + 0.65
			return
		end
		-- Try step-by-step partial crafting of an unaffordable core/build card BEFORE rerolling or leaving!
		if not saving_last_life then
			local p_offer, p_part = B.pick_partial_craft(money)
			if p_offer and p_part then
				local pk = pick_key(p_offer)
				if pk ~= buyer.key then buyer.way = 1 end
				buyer.key = pk
				buyer.active = {
					item = p_offer.item,
					slot = p_offer.slot,
					started = t,
					before_count = B.count_owned(p_offer.item),
					last_part_idx = nil,
					wait_ui_until = 0,
					partial = true,
				}
				buyer.last_part_name = p_part.item or ("part#" .. tostring(p_part.index))
				Log.Write(string.format("[Build] Пошаговый крафт %s: берём %s (%d/%d)",
					(p_offer.item or "?"):gsub("^item_", ""),
					(buyer.last_part_name):gsub("^item_", ""),
					math.floor(p_part.price or 0), math.floor(money)))
				local ok_s, sent, mode = send_purchase(p_offer, buyer.way, p_part)
				if ok_s and sent then
					if sh_act then sh_act.shop_active_at = t end
					buyer.active.last_part_idx = sent.index
					buyer.crafted_items = buyer.crafted_items or {}
					buyer.crafted_items[p_offer.item] = true
					B.crafted_items = buyer.crafted_items
					buyer.last_mode = mode
					buyer.gold = money
					buyer.expect_cost = p_part.price or 0
					buyer.shop_sig = B.shop_signature()
					return
				else
					buyer.skip[pk .. ":p" .. tostring(p_part.index)] = true
					buyer.active = nil
				end
			end
		end

		-- Manage Pin/Lock toggles BEFORE rerolling or exiting so partially crafted / save_target cards survive!
		if B.manage_pins(money) then
			if sh_act then sh_act.shop_active_at = t end
			buyer.next = t + 0.45
			return
		end

		local do_reroll, rcost = B.can_reroll(money, life, want_max_life)
		if do_reroll then
			local sig_before = B.shop_signature()
			if B.trigger_reroll(1) then
				if sh_act then sh_act.shop_active_at = t end
				buyer.gold, buyer.expect_cost, buyer.shop_sig = nil, nil, nil
				buyer.reroll_wait = {
					sig = sig_before,
					gold = money,
					cost = rcost,
					way = 1,
					until_t = t + 1.15,
				}
				buyer.next = t + 0.70
				return
			else
				buyer.reroll_blocked = true
			end
		end
		local why = shop.save_target
			and string.format("копим на %s (%d%s)", (shop.save_target.item or "?"):gsub("^item_", ""),
				math.floor(shop.save_target.cost or 0), shop.save_target.pinned and ", закреплён" or "")
			or (final_s and "финальный закуп завершён" or "нет выгодных покупок")
		finish_shopping(why)
		return
	end

	if sh_act then sh_act.shop_active_at = t end

	local key = pick_key(pick)
	if key ~= buyer.key then buyer.way = 1 end
	buyer.key = key
	if pick.parts and pick.slot ~= nil then
		local is_part_step = (pick.kind == "part")
		buyer.active = {
			item = pick.item,
			slot = pick.slot,
			started = t,
			before_count = B.count_owned(pick.item),
			last_part_idx = nil,
			wait_ui_until = 0,
			partial = is_part_step,
		}
		local first_part = B.next_unowned_part(pick, nil, is_part_step and money or nil)
		buyer.last_part_name = first_part and (first_part.item or ("part#" .. tostring(first_part.index))) or pick.item
		local ok_s, sent, mode = send_purchase(pick, buyer.way, first_part)
		if ok_s and sent then
			buyer.active.last_part_idx = sent.index
			if is_part_step then
				buyer.crafted_items = buyer.crafted_items or {}
				buyer.crafted_items[pick.item] = true
				B.crafted_items = buyer.crafted_items
			end
			buyer.last_mode = mode
			buyer.gold = money
			buyer.expect_cost = first_part and first_part.price or pick.cost or pick.price or 0
			buyer.shop_sig = B.shop_signature()
		else
			Log.Write("[Build] Невозможно купить " .. key)
			buyer.skip[key] = true
			buyer.active = nil
		end
	else
		buyer.last_kind = pick.kind
		buyer.last_part_name = (pick.kind == "life" and (pick.tag or "life")) or pick.item or (pick.aug and pick.aug.ability) or pick.kind
		if pick.kind == "craft" then
			buyer.craft_expect = {
				key = key,
				item = pick.item,
				unknown = pick.unknown_craft == true,
				before = pick.item and B.count_owned(pick.item) or 0,
				sig = B.inv_signature(),
				price = pick.cost or pick.price or 0,
			}
		else
			buyer.craft_expect = nil
		end
		local ok_s = send_purchase(pick, buyer.way)
		if ok_s then
			buyer.gold = money
			buyer.expect_cost = pick.cost or pick.price or 0
			buyer.shop_sig = B.shop_signature()
		else
			Log.Write("[Build] Невозможно купить " .. key)
			buyer.skip[key] = true
			buyer.craft_expect = nil
		end
	end
end

local function in_mode()
	local tc = os.clock()
	if B._in_mode_t and tc < B._in_mode_t then return B._in_mode_v end
	local v = Engine.IsInGame() and Engine.GetLevelNameShort() == "camp"
	B._in_mode_v = v
	B._in_mode_t = tc + 0.25
	return v
end

local function keys_n(t)
	local n = 0
	for _ in pairs(t or {}) do n = n + 1 end
	return n
end

-- also called from OnDraw, since OnUpdate stops while paused
local function refresh_shop()
	local now = os.clock()
	local visit = dialog and dialog.opened
	local opened = visit ~= nil and visit ~= shop.visit
	if visit ~= shop.visit then
		shop.visit, shop.next = visit, 0
		if opened then
			-- new shop session: the craft container belongs to the previous frame
			craft_cache.box, craft_cache.scan_at = nil, nil
		end
	end
	if now < shop.next then return end
	shop.next = now + 1.0
	local nodes0 = diag_nodes
	local t0 = os.clock()
	local profile_started = shop.profile_start()
	read_shop()
	shop.profile_finish("read", profile_started)
	if opened and shop.profile_enabled and dev_mode() then
		shop.opens = (shop.opens or 0) + 1
		local mem = select(2, pcall(collectgarbage, "count"))
		local rs = shop.read_split or {}
		Log.Write(string.format(
			"[ShopDiag] open#%d read=%.0fms [stats %.1f cards %.1f spec %.1f plan %.1f] nodes=%d offers=%d picked=%d crafts=%d scrolls=%d lto=%d cache=%d imgs=%d sizes=%d loose=%d seen=%d def=%d mem=%sKB",
			shop.opens, (os.clock() - t0) * 1000,
			rs.stats or 0, rs.cards or 0, rs.specials or 0, rs.plan or 0, diag_nodes - nodes0,
			#(shop.offers or {}), #(shop.picked or {}),
			#((shop.specials or {}).crafts or {}), #((shop.specials or {}).scrolls or {}),
			#((shop.specials or {}).offers or {}),
			keys_n(cached), keys_n(images), sizes_n,
			#(B.loose_queue or {}), keys_n(B.seen_affixes), keys_n(B.deferred_loose),
			mem and string.format("%.0f", mem) or "?"))
	end
end

function build.OnUpdate()
	if not ui.enable:Get() or not in_mode() then return end
	local t_upd = os.clock()
	B._last_upd_t = t_upd
	local active_b = dialog ~= nil or buyer.socket ~= nil or buyer.tool_job ~= nil or B.close_grid_plan ~= nil
	if t_upd < (B._upd_next or 0) then return end
	B._upd_next = t_upd + (active_b and 0.08 or 0.14)
	shop.profile_enabled = ui.profile:Get()
	B.update_combine_locks()
	recover_dialog()
	B.consume_moon_shard()
	update_sockets()
	local is_shop = shop_open()
	if not (dialog and is_shop) then publish_npc_pick() end
	-- the socket prompt may replace the shop view, so this runs whether or not the shop reads open
	B.tick_close_grid()
	if buyer.socket then socket_step() end
	if buyer.tool_job and B.tool_step then B.tool_step() end
	local buying = is_shop and selfplay_on()
	if is_shop then refresh_shop() end
	if buying then
		if buyer.visit ~= dialog.opened then
			buyer.visit, buyer.done, buyer.gold, buyer.key, buyer.misses, buyer.way, buyer.skip = dialog.opened, false, nil, nil, 0, 1, {}
			buyer.bought_at = {}
			buyer.active, buyer.last_part_name, buyer.plan_logged, buyer.zero_gold_tries = nil, nil, false, 0
			buyer.craft_expect, buyer.craft_disabled = nil, false
			buyer.tool_job, buyer.pending_tool = nil, nil
		buyer.swaps, buyer.next_swap_t = 0, 0
			buyer.rerolls, buyer.free_rerolls, buyer.reroll_wait, buyer.reroll_blocked = 0, 0, nil, false
			B.shop_rerolls_done = 0
			buyer.pin_tries, buyer.pin_next, buyer.last_mode = {}, 0, nil
			buyer.next = os.clock() + 0.65
			Config.WriteString("dc_shared", "shop_done", "")
		end
		auto_buy()
		-- If a loose augment grid happened to open while shop was visible, handle it; otherwise sync only
		B.try_auto_socket_loose(not grid_open())
	elseif selfplay_on() and not buyer.socket then
		B.try_auto_socket_loose(false)
		B.try_swap_backpack()
	end
end

function build.OnDraw()
	if not ui.enable:Get() or not in_mode() then return end
	draw_sockets()
	-- OnUpdate stops while the game is paused, so the draw side recovers the dialog too
	recover_dialog()
	if not dialog then return end
	if shop_open() then
		-- Only run DOM read_shop() inside OnDraw when game is paused (OnUpdate isn't ticking)
		if os.clock() - (B._last_upd_t or 0) > 0.35 then
			refresh_shop()
		end
		draw_shop()
	else
		draw_npc()
	end
end

function build.OnGameEnd()
	dialog, shop.offers, shop.picked, shop.save_target, shop.state, shop.view = nil, {}, nil, nil, nil, nil
	B.clear_combine_locks()
	craft_cache.box, craft_cache.scan_at, shop.opens = nil, nil, nil
	buyer.active, buyer.socket, buyer.done, buyer.gold, buyer.plan_logged = nil, nil, false, nil, false
	buyer.tool_job, buyer.pending_tool = nil, nil
	buyer.rerolls, buyer.free_rerolls, buyer.reroll_wait, buyer.reroll_blocked = 0, 0, nil, false
	B.shop_rerolls_done = 0
	B.swap_tried, B.swap_disabled, B.swap_fails, B.pending_swap, B.sockets_full_sig = {}, false, 0, nil, nil
	B.deferred_loose, B.last_inv_sig, B.inv_sig_changed_at = {}, nil, nil
	B.bad_affix_fails, B.perm_bad_affixes = {}, {}
	B.shop_done_at = nil
	B._in_mode_t, B._recover_next, B._upd_next, B._find_next = nil, nil, nil, nil
	B._shop_vis_t, B._shop_vis_v, B._npc_vis_t, B._npc_vis_v, B._npc_vis_p, shop._draw_c = nil, nil, nil, nil, nil, nil
	B._gold_panel, B._gold_hdr_next, B._craft_box_c, B._craft_scan_next, B._last_upd_t = nil, nil, nil, nil, nil
	guide_cache = {at = 0}
	npc_view = {at = 0, cards = {}}
	B.seen_affixes, B.loose_queue, B.loose_grid_since, B.loose_next = nil, nil, nil, 0
	B.loose_click_sig, B.loose_open_tries, B.loose_open_next, B.close_grid_plan, B.match_seen_at = nil, {}, 0, nil, nil
	B.slotted_affixes, B.bad_affixes, B.shop_new_affixes, B.pending_loose_move, B.last_filled_total, B.socket_changed_at, B.no_grid_sock_try = {}, {}, {}, nil, nil, nil, nil
	B.affix_attempts, B.affix_logged = {}, {}
	B.locked_slots = {}
	B.lock_pending = {}
	buyer.crafted_items = {}
	B.crafted_items = {}
	B._gm, B._plan_pref_hk, B._plan_prefs = nil, nil, nil
	Config.WriteString("dc_shared", "shop_done", "")
end
return build
end
