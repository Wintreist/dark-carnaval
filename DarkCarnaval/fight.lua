-- Extracted from dark_carnival.lua: assets.fight
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version
-- shared Act 2 fight logic: who to hit, where to aim, which item to press
local fight = {}
local shared = __require("assets.shared")

local function log(...) end

--#region Items
-- usable items and what each is for; anything missing is passive, a stat switch or a dodger escape
--   role: blink    jump into the fight
--         buff     no-target self buff
--         self     cast on ourselves
--         toggle   switch on while fighting
--         aoe      no-target blast around us (radius from `key`)
--         ground   point AoE (radius from `key`)
--         disable  single-target lockdown
--         nuke     single-target damage
--         pull     drag a target that is out of reach
--         refresh  Refresher, once the big cooldowns are spent
--         heal     sustain between and during fights (self-play only)
--   when: big    only with a hero, boss or 4+ creeps around
--         hurt   only under 55% health
--         mana   only under 45% mana
--         chase  only while the target is out of attack range
--         hero   only on heroes
--   dodge: the dodger saves it for dodging, so nothing else presses it unless the user says so
---@type table<string, {role: string, when?: string, key?: string, dodge?: boolean}>
fight.ITEMS = {
	item_blink = {role = "blink"},
	item_arcane_blink = {role = "blink"},
	item_swift_blink = {role = "blink"},
	item_overwhelming_blink = {role = "blink", key = "radius"},

	item_black_king_bar = {role = "buff", when = "big", dodge = true},
	item_manta = {role = "buff", when = "big", dodge = true},
	item_ghost = {role = "buff", when = "hurt", dodge = true},
	item_book_of_shadows = {role = "self", when = "hurt", dodge = true},
	item_dc_force_boots = {role = "buff", when = "chase", dodge = true},
	item_force_boots = {role = "buff", when = "chase", dodge = true},

	item_crimson_guard = {role = "buff", when = "danger"},
	item_pipe = {role = "buff", when = "danger"},
	item_blade_mail = {role = "buff", when = "close_danger"},
	item_glimmerdark_shield = {role = "buff", when = "danger"},
	item_eternal_shroud = {role = "buff", when = "danger"},
	item_oblivions_locket = {role = "buff", when = "hurt"},
	item_disperser = {role = "self", when = "danger"},
	item_lotus_orb = {role = "self", when = "danger"},
	item_pavise = {role = "self", when = "danger"},
	item_medallion_of_courage = {role = "self", when = "danger"},
	item_glimmer_cape = {role = "self", when = "hurt"},
	item_dc_trickster_cloak = {role = "buff", when = "hurt"},
	item_trickster_cloak = {role = "buff", when = "hurt"},
	item_flicker = {role = "buff", when = "hurt"},
	item_mask_of_madness = {role = "buff"},
	item_satanic = {role = "buff", when = "hurt"},
	item_necronomicon = {role = "buff", when = "big"},
	item_necronomicon_2 = {role = "buff", when = "big"},
	item_necronomicon_3 = {role = "buff", when = "big"},
	item_necronomicon_4 = {role = "buff", when = "big"},
	item_pocket_roshan = {role = "buff", when = "big"},
	item_ancient_janggo = {role = "buff", when = "danger"},
	item_boots_of_bearing = {role = "buff", when = "danger"},
	item_dc_boots_of_bearing = {role = "buff", when = "danger"},
	item_phase_boots = {role = "buff", when = "chase"},
	item_spider_legs = {role = "buff", when = "chase"},
	item_dc_mistwoods_striders = {role = "buff", when = "chase"},
	item_slippers_of_the_abyss = {role = "buff", when = "danger"},
	item_silver_edge = {role = "buff", when = "big"},
	item_invis_sword = {role = "buff", when = "big"},
	item_bloodstone = {role = "buff", when = "danger"},
	item_minotaur_horn = {role = "buff", when = "danger"},
	item_conjurers_catalyst = {role = "buff", when = "big"},
	item_dc_conjurers_catalyst = {role = "buff", when = "big"},
	item_dc_bronze_legion_gauntlets = {role = "buff", when = "danger"},
	item_dc_crusaders_sabatons = {role = "buff", when = "danger"},
	item_dc_demolitionists_boots = {role = "buff", when = "danger"},
	item_dc_tesla_coil = {role = "buff", when = "danger"},
	item_dc_explosive_spring = {role = "buff", when = "danger"},
	item_dc_ofrenda = {role = "buff", when = "big"},
	item_caduceus = {role = "buff", when = "team_hurt"},
	item_bloodslinger = {role = "buff", when = "danger"},
	item_treads_of_ermacor = {role = "buff", when = "danger", min_cd = 3},
	item_wraith_pact = {role = "self", when = "danger"},
	item_mjollnir = {role = "self", when = "danger"},
	item_solar_crest = {role = "self", when = "danger"},

	item_armlet = {role = "toggle"},
	item_berserkers_sabatons = {role = "toggle"},
	item_revenants_brooch = {role = "toggle"},

	item_shivas_guard = {role = "aoe", key = "blast_radius"},
	item_crellas_crozier = {role = "aoe", key = "active_radius"},
	item_veil_of_discord = {role = "aoe", key = "debuff_radius"},
	item_dc_havoc_hammer = {role = "aoe", key = "range"},
	item_havoc_hammer = {role = "aoe", key = "range"},
	item_dc_ogre_seal_totem = {role = "aoe", key = "radius"},
	item_ogre_seal_totem = {role = "aoe", key = "radius"},
	item_dc_pyrebrand = {role = "aoe", key = "radius"},
	item_watchers_gaze = {role = "aoe", key = "radius"},
	item_gungir = {role = "ground", key = "radius"},
	item_dc_cluster_bomb = {role = "ground", key = "radius"},
	item_blood_grenade = {role = "ground", key = "radius"},
	item_fallen_sky = {role = "ground", key = "impact_radius"},
	item_starforge = {role = "ground", key = "area_of_effect"},

	item_rod_of_atos = {role = "disable", when = "big"},
	item_orchid = {role = "disable", when = "big"},
	item_bloodthorn = {role = "disable", when = "big"},
	item_sheepstick = {role = "disable", when = "big"},
	item_abyssal_blade = {role = "disable", when = "big"},
	item_heavens_halberd = {role = "disable", when = "big"},
	item_skypiercer = {role = "disable", when = "big"},
	item_nullifier = {role = "disable", when = "big"},
	item_diffusal_blade = {role = "disable", when = "big"},
	item_dc_minotaur_horn = {role = "disable", when = "danger"},
	item_cyclone = {role = "disable", when = "hero", dodge = true},
	item_wind_waker = {role = "disable", when = "hero", dodge = true},
	item_harpoon = {role = "pull", when = "big"},

	item_dagon = {role = "nuke"},
	item_dagon_2 = {role = "nuke"},
	item_dagon_3 = {role = "nuke"},
	item_dagon_4 = {role = "nuke"},
	item_dagon_5 = {role = "nuke"},
	item_dc_devils_will = {role = "nuke"},
	item_dc_bandits_arbalest = {role = "nuke"},
	item_ethereal_blade = {role = "nuke", when = "big"},
	item_hand_of_midas = {role = "midas"},

	item_refresher = {role = "refresh"},
	item_refresher_shard = {role = "refresh"},
	item_ex_machina = {role = "refresh"},

	-- sustain: self-play only, the combo leaves these to the player
	item_mekansm = {role = "heal", when = "team_hurt"},
	item_guardian_greaves = {role = "heal", when = "team_hurt"},
	item_dc_tranquil_boots = {role = "heal", when = "sustain_hp"},
	item_tranquil_boots = {role = "heal", when = "sustain_hp"},
	item_dark_carnival_health_potion = {role = "heal", when = "hurt"},
	item_magic_wand = {role = "heal", when = "wand", charges = 6},
	item_magic_stick = {role = "heal", when = "wand", charges = 4},
	item_holy_locket = {role = "heal", when = "wand", charges = 5},
	item_faerie_fire = {role = "heal", when = "low_hp"},
	item_greater_faerie_fire = {role = "heal", when = "low_hp"},
	item_cheese = {role = "heal", when = "low_hp"},
	item_royale_with_cheese = {role = "heal", when = "low_hp"},
	item_bottle = {role = "heal", when = "hurt", charges = 1, skip_mod = "modifier_bottle_regeneration"},
	item_flask = {role = "heal", when = "ooc_hurt", skip_mod = "modifier_flask_healing"},
	item_clarity = {role = "heal", when = "ooc_mana", skip_mod = "modifier_clarity_potion"},
	item_enchanted_mango = {role = "heal", when = "mana"},
	item_dark_carnival_goblins_greed_bag_of_gold = {role = "heal", when = "always"},
	item_wand_of_the_brine = {role = "self", when = "hurt"},
	item_urn_of_shadows = {role = "heal", when = "hurt", charges = 1, skip_mod = "modifier_item_urn_heal"},
	item_spirit_vessel = {role = "heal", when = "hurt", charges = 1, skip_mod = "modifier_item_spirit_vessel_heal"},
	item_essence_distiller = {role = "heal", when = "hurt", charges = 1},
	item_soul_ring = {role = "heal", when = "soul_mana"},
	item_arcane_boots = {role = "heal", when = "team_mana"},
	item_dark_carnival_mana_potion = {role = "heal", when = "mana"},
}

-- The combo's item list, in menu order: openers, lockdown, damage, then buffs. Off by default:
-- what the dodger keeps for dodging.
fight.COMBO_ITEMS = {
	"item_sheepstick", "item_abyssal_blade", "item_rod_of_atos", "item_orchid", "item_bloodthorn",
	"item_heavens_halberd", "item_skypiercer", "item_nullifier", "item_diffusal_blade", "item_dc_minotaur_horn", "item_harpoon",
	"item_dagon_5", "item_dagon_4", "item_dagon_3", "item_dagon_2", "item_dagon",
	"item_dc_devils_will", "item_ethereal_blade", "item_gungir", "item_starforge", "item_shivas_guard",
	"item_crellas_crozier", "item_veil_of_discord", "item_dc_havoc_hammer", "item_dc_ogre_seal_totem", "item_watchers_gaze",
	"item_refresher", "item_refresher_shard", "item_hand_of_midas",
	"item_crimson_guard", "item_pipe", "item_blade_mail", "item_lotus_orb", "item_pavise", "item_glimmer_cape",
	"item_dc_trickster_cloak", "item_disperser", "item_wraith_pact", "item_caduceus", "item_bloodslinger", "item_dc_ofrenda",
	"item_mask_of_madness", "item_armlet", "item_berserkers_sabatons", "item_revenants_brooch", "item_satanic", "item_mjollnir", "item_solar_crest",
	"item_bloodstone", "item_silver_edge", "item_invis_sword", "item_necronomicon", "item_necronomicon_2", "item_necronomicon_3", "item_necronomicon_4",
	"item_ancient_janggo", "item_boots_of_bearing", "item_dc_boots_of_bearing", "item_phase_boots", "item_slippers_of_the_abyss",
	"item_black_king_bar", "item_manta", "item_ghost", "item_dc_force_boots", "item_cyclone", "item_wind_waker",
}

-- the order items are tried in during a fight: get there, lock them down, then everything else
local ROLE_RANK = {heal = 0, blink = 1, toggle = 2, buff = 3, self = 3, disable = 4, pull = 4, ground = 5, aoe = 5, nuke = 6, midas = 7, refresh = 9}

-- items whose picture isn't named after the item
local ITEM_TEXTURE = {
	item_dc_boots_of_bearing = "boots_of_bearing", item_dc_tranquil_boots = "tranquil_boots", item_dc_force_boots = "force_boots",
	item_dc_minotaur_horn = "minotaur_horn", item_dc_havoc_hammer = "havoc_hammer", item_necronomicon_4 = "demonicon",
	item_dc_trickster_cloak = "trickster_cloak", item_dc_ogre_seal_totem = "ogre_seal_totem", item_dc_ofrenda = "ofrenda",
	item_dc_devils_will = "dark_carnival_game_mode/devils_will",
	item_dark_carnival_health_potion = "dark_carnival_game_mode/dark_carnival_health_potion",
	item_dark_carnival_mana_potion = "dark_carnival_game_mode/dark_carnival_mana_potion",
}

---@param name string
---@return string
function fight.item_icon_path(name)
	return "panorama/images/items/" .. (ITEM_TEXTURE[name] or name:sub(6)) .. "_png.vtex_c"
end

---@param name string
---@return string
function fight.spell_icon_path(name)
	return "panorama/images/spellicons/" .. name:gsub("_dc$", "") .. "_png.vtex_c"
end
--#endregion

--#region Units
local INVULNERABLE = Enum.ModifierState.MODIFIER_STATE_INVULNERABLE
local UNTARGETABLE = Enum.ModifierState.MODIFIER_STATE_UNTARGETABLE
local OUT_OF_GAME = Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME
local MAGIC_IMMUNE = Enum.ModifierState.MODIFIER_STATE_MAGIC_IMMUNE
local SILENCED = Enum.ModifierState.MODIFIER_STATE_SILENCED
local MUTED = Enum.ModifierState.MODIFIER_STATE_MUTED
local HEXED = Enum.ModifierState.MODIFIER_STATE_HEXED

local function disabled(npc)
	return NPC.IsStunned(npc) or NPC.HasState(npc, HEXED)
end

-- Sniper's Shrapnel has several charges. Remember where the last zones landed so the bot
-- spreads them over separate monster clumps instead of dumping every charge on one spot.
local shrapnel_mem = {next_at = 0, zones = {}}

-- last two sightings of each unit, to lead moving targets
local seen = {}
local seen_n = 0
local _wc = {}

local function cur_frame()
	return GlobalVars.GetFrameCount()
end

function fight.invalidate_world(entity)
	if entity ~= nil then
		_wc.ef = nil
		if not Entity.IsNPC(entity) then return end
	end
	_wc.wf, _wc.ef, _wc.hf, _wc.pf, _wc.enemy_f = nil, nil, nil, nil, nil
end

function fight.world()
	local f = cur_frame()
	if _wc.wf ~= f or not _wc.w then
		_wc.wf = f
		_wc.w = NPCs.GetAll() or {}
	end
	return _wc.w
end

function fight.entities()
	local f = cur_frame()
	if _wc.ef ~= f or not _wc.e then
		_wc.ef = f
		_wc.e = Entities.GetAll() or {}
	end
	return _wc.e
end

function fight.heroes()
	local f = cur_frame()
	if _wc.hf ~= f or not _wc.h then
		_wc.hf = f
		_wc.h = Heroes.GetAll() or {}
	end
	return _wc.h
end

function fight.physical_items()
	local f = cur_frame()
	if _wc.pf ~= f or not _wc.p then
		_wc.pf = f
		_wc.p = (PhysicalItems and PhysicalItems.GetAll and PhysicalItems.GetAll()) or {}
	end
	return _wc.p
end

---@param npc userdata
---@param pos Vector?
---@param now_t number?
---@return number x, number y, number vx, number vy, number z
local function motion(npc, pos, now_t)
	pos = pos or Entity.GetAbsOrigin(npc)
	local now = now_t or GameRules.GetGameTime()
	local key = Entity.GetIndex(npc)
	local s = seen[key]
	if not s then
		if seen_n > 320 then
			local kept = 0
			for k, v in pairs(seen) do
				if now - v.t > 8.0 then
					seen[k] = nil
				else
					kept = kept + 1
				end
			end
			seen_n = kept
		end
		seen[key] = {x = pos.x, y = pos.y, t = now, vx = 0, vy = 0}
		seen_n = seen_n + 1
		return pos.x, pos.y, 0, 0, pos.z
	end
	local dt = now - s.t
	if dt > 0.05 then
		if dt < 0.6 then
			-- smoothed, so one stutter step doesn't throw the aim
			s.vx = s.vx * 0.4 + (pos.x - s.x) / dt * 0.6
			s.vy = s.vy * 0.4 + (pos.y - s.y) / dt * 0.6
		else
			s.vx, s.vy = 0, 0
		end
		s.x, s.y, s.t = pos.x, pos.y, now
	end
	return pos.x, pos.y, s.vx, s.vy, pos.z
end

function fight.forget()
	seen, seen_n = {}, 0
	fight.invalidate_world()
	fight._ecache = nil
	fight._sinfo = nil
	fight._ispec = nil
	fight._skip_cache = nil
	fight._hspells = nil
	fight._combo_order = nil
	if fight._reset_brains then fight._reset_brains() end
	-- Shrapnel charges are spread over separate clumps: forget the old zones on reset.
	if shrapnel_mem then
		shrapnel_mem.zones, shrapnel_mem.next_at = {}, 0
	end
end

---@param npc userdata
---@return boolean
local function hittable(npc)
	return Entity.IsAlive(npc) and not Entity.IsDormant(npc) and not NPC.IsWaitingToSpawn(npc)
		and not NPC.HasState(npc, INVULNERABLE) and not NPC.HasState(npc, UNTARGETABLE) and not NPC.HasState(npc, OUT_OF_GAME)
end

-- Every enemy worth hitting near `center`, with how much each one matters. Heroes count most so
-- that in the FFA arena a hero standing in a creep pack still decides the aim.
---@param hero userdata
---@param center Vector
---@param radius number
---@return table[]
-- Big Top Brawl: the other players stay on our team but are the ones to fight
fight.brawl = false

-- Destructible boss summons that must be killed before they snowball the fight.
local PRIO_DESTROY_SPECS = {
	{"ice_spire",               1400, true},
	{"homing_missile",          1390, true},
	{"nether_ward",             1380, true},
	{"tidehunter_anchor",       1370, true},
	{"weak_man_tonic_vessel",   1360, false},
	{"boss_aghanim_crystal",    1350, true},
	{"undying_clown_tombstone", 1340, true},
	{"broodmother_egg",         1280, false},
	{"plague_ward",             1260, false},
	{"jester_jack_in_the_box",  1220, false},
	{"warcry_orbit_shield",     1180, true},
	{"zealot_mound",            1150, false},
}
local function match_prio_destroy(lname)
	for i = 1, #PRIO_DESTROY_SPECS do
		local sp = PRIO_DESTROY_SPECS[i]
		if lname:find(sp[1], 1, true) then return sp[2], sp[3] end
	end
	return nil, false
end

function fight.enemies(hero, center, radius)
	local f = cur_frame()
	local cx, cy = center.x, center.y
	local all = _wc.enemy_all
	if _wc.enemy_f ~= f or _wc.enemy_hero ~= hero or _wc.enemy_brawl ~= fight.brawl or not all then
		all = {}
		local team = Entity.GetTeamNum(hero)
		local brawl = fight.brawl
		local now_t = GameRules.GetGameTime()
		local world = fight.world()
		for i = 1, #world do
			local npc = world[i]
			if npc ~= hero then
				local nteam = Entity.GetTeamNum(npc)
				local is_foe = nteam ~= team
				local is_hero = false
				if not is_foe and brawl then
					is_hero = NPC.IsHero(npc)
					if is_hero and not NPC.IsIllusion(npc) then is_foe = true end
				end
				if is_foe and hittable(npc) then
					local name = NPC.GetUnitName(npc)
					-- crates/vases are loot; Cogliacci daggers and bounce balls are hazard movers, not attack targets
					-- R'shan is never a target: his grab one-shots, so the bot must not chase him.
					if name ~= "npc_dota_thinker" and name ~= "npc_dota_crate" and name ~= "npc_dota_vase"
						and name ~= "npc_dota_cogliacci_impalement_dagger" and name ~= "npc_dota_cogliacci_bounce_ball"
						and name ~= "npc_dota_cosmic_roshan" then
						local x, y, vx, vy, oz = motion(npc, nil, now_t)
						if not is_hero then is_hero = NPC.IsHero(npc) end
						local prio_d, atk_only = match_prio_destroy(name:lower())
						-- finale bosses (the automatons, Cogliacci) by name too, in case the flags don't say so
						local big = (not prio_d) and (is_hero or NPC.IsBoss(npc) or NPC.IsAncient(npc) or name:find("_automaton$") ~= nil
							or name:find("cogliacci", 1, true) ~= nil)
						local hp, max = Entity.GetHealth(npc), math.max(1, Entity.GetMaxHealth(npc))
						local weight = is_hero and 4 or big and 3 or (prio_d and not atk_only and 2.6 or 1)
						-- finish off what is already low
						weight = weight + (1 - hp / max) * 0.5
						-- a local server shows units in the dark too, but only visible ones can be targeted
						all[#all + 1] = {npc = npc, name = name, x = x, y = y, z = oz, vx = vx, vy = vy, hero = is_hero, big = big, hp = hp,
							weight = weight, hull = NPC.GetHullRadius(npc) or 24, immune = NPC.HasState(npc, MAGIC_IMMUNE) or atk_only,
							visible = NPC.IsVisible(npc), prio_destroy = prio_d, attack_only = atk_only}
					end
				end
			end
		end
		_wc.enemy_f, _wc.enemy_hero, _wc.enemy_brawl, _wc.enemy_all = f, hero, brawl, all
	end
	local out = {}
	local r2 = radius * radius
	for i = 1, #all do
		local u = all[i]
		local ux, uy = u.x - cx, u.y - cy
		if ux * ux + uy * uy <= r2 then out[#out + 1] = u end
	end
	return out
end

---@param hero userdata
---@return number, number
local function origin(hero)
	local p = Entity.GetAbsOrigin(hero)
	return p.x, p.y
end

local function dist(ax, ay, bx, by)
	local dx, dy = ax - bx, ay - by
	return math.sqrt(dx * dx + dy * dy)
end
--#endregion

--#region Aiming
local RADIUS_KEYS = {"radius", "aoe_radius", "area_of_effect", "impact_radius", "blast_radius", "explosion_radius",
	"damage_radius", "active_radius", "debuff_radius", "light_strike_array_aoe", "hit_radius", "trap_radius",
	"whirling_radius", "starfall_radius", "shock_radius", "torrent_radius", "slow_radius", "burn_radius", "aoe", "radius_tooltip",
	"leap_radius", "freezing_field_radius", "freezing_field_aoe", "freezing_field_damage_radius", "freezing_field_radius_slows"}
local WIDTH_KEYS = {"width", "end_radius", "collision_radius", "start_radius", "arrow_width", "wave_width", "dragon_slave_width_end",
	"spear_width", "blast_width_end", "ghostship_width", "radius_end", "width_end", "hook_width"}
local LENGTH_KEYS = {"distance", "length", "range", "dash_range", "arrow_range", "dragon_slave_distance", "spear_range",
	"travel_distance", "ghostship_distance", "blast_range", "max_distance"}
local SPEED_KEYS = {"speed", "projectile_speed", "arrow_speed", "wave_speed", "dragon_slave_speed", "spear_speed", "travel_speed"}

-- never pressed on their own: second halves of two-part spells, Invoker orbs, invis, swaps,
-- tree and clone spells, the revive-spot picker. Largo abilities: the Rhapsody/ult + song
-- inputs are Rhapsody inputs; his Frogstomp/Lick/Croak go through largo_step's util block
local SKIP = {"_stop$", "_release$", "_end$", "_cancel$", "^kunkka_return", "return_chakram", "^invoker_quas", "^invoker_wex",
	"^invoker_exort", "^invoker_invoke", "ghost_walk", "^mirana_invis", "switch_weapons", "timber_chain", "minefield_sign",
	"companion_run", "crystal_clone", "^hoodwink_sharpshooter", "switch_stance", "^mirana_leap", "^dark_carnival_respawn$",
	"keeper_of_the_light_recall", "largo_song", "amphibian_rhapsody", "bullbelly", "hotfeet", "island_elixir", "good_vibrations"}
-- spells that save a life: only on ourselves, only when it is about to end
local SAVES = {shallow_grave = true, false_promise = true}

---@param name string
---@return boolean
function fight.skipped(name)
	local cache = fight._skip_cache
	if not cache then cache = {}; fight._skip_cache = cache end
	local hit = cache[name]
	if hit ~= nil then return hit end
	local base = name:gsub("_dc$", "")
	for _, pattern in ipairs(SKIP) do
		if base:find(pattern) then
			cache[name] = true
			return true
		end
	end
	cache[name] = false
	return false
end

-- Boss detection, shared with the generic spell caster and the spotlight/boss logic.
-- (Declared here because cast_spell is defined before the `spot` table.)
-- True while a finale boss can be present: DefeatBoss objective pending, boss room, or a boss
-- objective already seen this stage.
local function boss_context()
	local obj = shared and shared.cur_objectives
	if obj and obj.DefeatBoss == false then return true end
	local run = DCSP and DCSP.run
	return run ~= nil and (run.had_boss_obj == true or run.boss_room == true)
end

---@param name string|nil
---@param npc userdata|nil
---@return boolean
function fight.is_boss_unit(name, npc)
	if name and name ~= "" then
		local ln = name:lower()
		if ln:find("dagger", 1, true) or ln:find("bounce_ball", 1, true) or ln:find("thinker", 1, true)
			or ln:find("crate", 1, true) or ln:find("vase", 1, true) or ln:find("chest", 1, true)
			or ln:find("crowd", 1, true) or ln:find("minion", 1, true) then
			return false
		end
		if ln == "npc_dota_boss_cogliacci" or ln == "npc_dota_practice_cogliacci"
			or ln:find("cogliacci", 1, true)
			or ln:find("_automaton$")
			or ln:find("^npc_dota_boss_")
			or ln:find("dark_carnival_boss", 1, true)
			or ln:find("puppet_king", 1, true)
			or ln:find("showstopper", 1, true) then
			return true
		end
		-- Finale bosses can be plain units with a hero name (Morphling/Tidehunter
		-- automatons) and neither hero nor "boss" flags. Only treat them as bosses while a
		-- boss objective is active, and never in the player-vs-player brawl.
		if not fight.brawl and boss_context()
			and (ln:find("morphling", 1, true) or ln:find("tidehunter", 1, true)) then
			return true
		end
	end
	if npc and Entity.IsEntity(npc) and not NPC.IsHero(npc) then
		if NPC.IsBoss and NPC.IsBoss(npc) then return true end
	end
	return false
end
-- Local alias for the hot paths inside this module (cast_spell etc.).
local is_boss_unit = fight.is_boss_unit

-- "Captain and above": a captain is a hero-like elite (NPC.IsHero is true for captains),
-- bosses/ancients are big. Plain monsters are neither, so spells that should never hit
-- trash can test this.
---@param u table unit entry built by fight.enemies
---@return boolean
function fight.is_captain_or_above(u)
	if not u or u.decoy then return false end
	if u.hero == true or u.big == true then return true end
	-- Captains are often flagged as "considered hero" rather than NPC.IsHero.
	if u.npc and Entity.IsEntity(u.npc) and NPC.IsConsideredHero and NPC.IsConsideredHero(u.npc) then
		return true
	end
	return is_boss_unit(u.name, u.npc)
end

---@param u table unit entry built by fight.enemies
---@return boolean
function fight.is_monster(u)
	if not u or u.decoy then return false end
	if u.hero == true or u.big == true then return false end
	if u.npc and Entity.IsEntity(u.npc) and NPC.IsConsideredHero and NPC.IsConsideredHero(u.npc) then
		return false
	end
	return not is_boss_unit(u.name, u.npc)
end

-- "Монстры+": any real enemy that is a monster, captain or boss. One shared
-- definition for hero modules so the classification never drifts.
---@param u table unit entry built by fight.enemies
---@return boolean
function fight.is_monster_plus(u)
	return u ~= nil and not u.decoy and (fight.is_monster(u) or fight.is_captain_or_above(u))
end

-- Boss target, including hero-form finale bosses (Tide/Morph), which are flagged as
-- heroes and therefore missed by the name-based `is_boss_unit` alone.
---@param u table unit entry built by fight.enemies
---@return boolean
function fight.is_boss_target(u)
	if not u then return false end
	if u.npc and Entity.IsEntity(u.npc) and NPC.IsBoss and NPC.IsBoss(u.npc) then return true end
	if fight.is_boss_unit(u.name, u.npc) then return true end
	if u.big and not u.hero then return true end
	-- Pending "DefeatBoss" objective: an actual hero unit in the room is the boss.
	-- Captains are NPC.IsConsideredHero, not NPC.IsHero, so they are not caught here.
	local objectives = shared and shared.cur_objectives
	if objectives and objectives.DefeatBoss == false and u.hero == true then
		return true
	end
	return false
end

-- Hero modules (DarkCarnaval/modules/heroes/*) register exact per-ability casting rules here.
-- A hook returns true/false when it handled the spell, or nil to fall back to generic aiming.
fight.hero_ability_hooks = fight.hero_ability_hooks or {}

---@param pattern string lower-case fragment of the ability name
---@param cast fun(ability: userdata, ctx: FightCtx, info: table, api: table): boolean|nil
---@param phase number|nil optional combo phase override (lower = tried earlier)
function fight.register_ability_hook(pattern, cast, phase)
	if type(pattern) ~= "string" or pattern == "" or type(cast) ~= "function" then return end
	fight.hero_ability_hooks[#fight.hero_ability_hooks + 1] = {pattern = pattern:lower(), cast = cast, phase = phase}
end

-- Hero behavior registry ("base class" instances). A behavior overrides general combat
-- decisions (kiting threshold, crowd aggression, attack positioning) for one hero.
fight.hero_behaviors = fight.hero_behaviors or {}

---@param behavior table
function fight.register_hero_behavior(behavior)
	if type(behavior) ~= "table" then return end
	fight.hero_behaviors[#fight.hero_behaviors + 1] = behavior
end

---@param hero userdata
---@return table|nil
function fight.hero_behavior(hero)
	if not hero then return nil end
	for i = 1, #fight.hero_behaviors do
		local b = fight.hero_behaviors[i]
		if b.match and b:match(hero) then return b end
	end
	return nil
end

local function ability_hook(name)
	local list = fight.hero_ability_hooks
	for i = 1, #list do
		local h = list[i]
		if name:find(h.pattern, 1, true) then return h end
	end
end

-- Assassinate pressed by the generic autoplay caster is allowed only on bosses:
-- captains belong to the Sniper module (which owns the augment gate), creeps never eat the ult.
local function boss_only_spell(ability)
	local nm = (Ability.GetName(ability) or ""):lower()
	return nm:find("sniper_assassinate", 1, true) ~= nil
end

local function is_save(name)
	local base = name:gsub("_dc$", "")
	for key in pairs(SAVES) do
		if base:find(key, 1, true) then return true end
	end
	return false
end

local B_HIDDEN, B_PASSIVE, B_NO_TARGET, B_UNIT, B_POINT, B_AOE = 1, 2, 4, 8, 16, 32
-- only the low bits; the high ones moved between patches and don't match the docs
local B_TOGGLE, B_DIRECTIONAL, B_ATTACK = 512, 1024, 131072
local TEAM_ENEMY_BIT = 2

local function has(flags, bit)
	return flags % (bit * 2) >= bit
end

---@param ability userdata
---@param keys string[]
---@return number
local function special(ability, keys)
	local level = math.max(1, Ability.GetLevel(ability))
	for _, key in ipairs(keys) do
		local v = Ability.GetLevelSpecialValueFor(ability, key, level)
		if v and v > 0 then return v end
	end
	return 0
end

-- How to aim a spell, read from its own flags and values so any hero works.
-- Cached 0.45s per (ability index, level, flags) to avoid ~50 GetLevelSpecialValueFor calls per spell per tick.
---@param ability userdata
---@return {kind: string, radius: number, width: number, length: number, speed: number, delay: number, range: number}|nil
function fight.spell_info(ability)
	local flags = Ability.GetBehavior(ability, false) or Ability.GetBehavior(ability) or 0
	local idx = Entity.GetIndex(ability)
	local lvl = Ability.GetLevel(ability) or 0
	local now_c = os.clock()
	local sc = fight._sinfo
	if sc then
		local hit = sc[idx]
		if hit and hit.lvl == lvl and hit.flags == flags and now_c < hit.until_t then
			return hit.info or nil
		end
	else
		sc = {}
		fight._sinfo = sc
	end
	local ability_name = (Ability.GetName(ability) or ""):lower()
	local has_active = has(flags, B_NO_TARGET) or has(flags, B_POINT) or has(flags, B_UNIT) or has(flags, B_TOGGLE)
	if (has(flags, B_PASSIVE) or has(flags, B_ATTACK)) and not has_active then
		sc[idx] = {lvl = lvl, flags = flags, until_t = now_c + 0.45, info = false}
		return nil
	end
	local info = {
		radius = special(ability, RADIUS_KEYS),
		width = 0, length = 0,
		speed = special(ability, SPEED_KEYS),
		delay = Ability.GetCastPoint(ability, false) or Ability.GetCastPoint(ability, true) or 0,
		range = Ability.GetCastRange(ability) or 0,
	}
	-- A hero module owns this exact ability: keep its shape available and let the
	-- module's cast hook decide when/where to press it (never generic aiming).
	local hook = ability_hook(ability_name)
	if hook then
		info.kind = "hook"
		sc[idx] = {lvl = lvl, flags = flags, until_t = now_c + 0.45, info = info}
		return info
	end
	if ability_name:find("counter_helix", 1, true) and info.radius <= 0 then
		info.radius = 275
	end
	-- Self-transformation / self-buff ultimates have radius == 0 by design: never treat them as melee AoEs
	local is_self_transform_ult = ability_name:find("spirit_form", 1, true)
		or ability_name:find("ursa_enrage", 1, true)
		or ability_name:find("gods_strength", 1, true)
		or ability_name:find("chemical_rage", 1, true)
		or ability_name:find("howling_mass", 1, true)
		or ability_name:find("battle_trance", 1, true)
		or ability_name:find("stone_gaze", 1, true)
		or ability_name:find("flak_cannon", 1, true)
	if is_self_transform_ult and has(flags, B_NO_TARGET) then
		info.kind = "buff"
		info.range = ability_name:find("spirit_form", 1, true) and 1150 or 750
		sc[idx] = {lvl = lvl, flags = flags, until_t = now_c + 0.45, info = info}
		return info
	end
	-- Wave 2 & custom hero overrides (KotL, Bex & Bogg, Oracle)
	if ability_name:find("chakra_magic", 1, true) then
		info.kind = "chakra"
		if info.range <= 0 then info.range = 900 end
		sc[idx] = {lvl = lvl, flags = flags, until_t = now_c + 0.45, info = info}
		return info
	elseif ability_name:find("illuminate", 1, true) and not ability_name:find("_end$", 1) then
		info.kind = "line"
		info.width = math.max(info.width, 375)
		info.length = math.max(info.length, info.range, 1550)
		info.speed = math.max(info.speed, 900)
		info.delay = math.max(info.delay, 0.75)
		sc[idx] = {lvl = lvl, flags = flags, until_t = now_c + 0.45, info = info}
		return info
	elseif ability_name:find("blinding_light", 1, true) then
		info.kind = "ground"
		info.radius = math.max(info.radius, 600)
		if info.range <= 0 then info.range = 600 end
		sc[idx] = {lvl = lvl, flags = flags, until_t = now_c + 0.45, info = info}
		return info
	elseif ability_name:find("will_o_wisp", 1, true) then
		info.kind = "ground"
		info.radius = math.max(info.radius, 650)
		if info.range <= 0 then info.range = 900 end
		sc[idx] = {lvl = lvl, flags = flags, until_t = now_c + 0.45, info = info}
		return info
	elseif ability_name == "bex_shriek" or ability_name == "bex_shriek_dc" then
		if has(flags, B_NO_TARGET) and not has(flags, B_POINT) then
			info.kind = "around"
			info.radius = math.max(info.radius, 550)
		else
			info.kind = "line"
			info.width = math.max(info.width, 280)
			info.length = math.max(info.length, info.range, 800)
		end
		sc[idx] = {lvl = lvl, flags = flags, until_t = now_c + 0.45, info = info}
		return info
	elseif ability_name:find("fates_edict", 1, true) then
		info.kind = "edict"
		if info.range <= 0 then info.range = 850 end
		sc[idx] = {lvl = lvl, flags = flags, until_t = now_c + 0.45, info = info}
		return info
	elseif ability_name:find("purifying_flames", 1, true) then
		info.kind = "flames"
		if info.range <= 0 then info.range = 850 end
		sc[idx] = {lvl = lvl, flags = flags, until_t = now_c + 0.45, info = info}
		return info
	end
	if info.radius <= 0 and Ability.IsUltimate(ability) then
		-- An unreadable ultimate radius (Dark Carnival ability specials drift from vanilla) must NOT
		-- silently degrade into a "buff" that fires into empty air: assume the standard ~750u ult disc
		-- so the cast is hit-checked like any other AoE (user report: ult fired with no creeps around).
		info.radius = 750
		log("ult radius fallback:", ability_name, "=> 750")
	end
	local enemy_unit = has(flags, B_UNIT) and has(Ability.GetTargetTeam(ability) or 0, TEAM_ENEMY_BIT)
	if ability_name:find("ion_shell", 1, true) or ability_name:find("bristling_shield", 1, true)
		or ability_name:find("eldritch_grasp", 1, true) then
		-- Dark Seer's Ion Shell & Bex's Eldritch Grasp: carrier buffs that want the friendly hero
		-- currently surrounded by the most enemies (never creeps).
		info.kind = "shell"
		info.shell_cd = ability_name:find("eldritch_grasp", 1, true) and 9 or 18
		sc[idx] = {lvl = lvl, flags = flags, until_t = now_c + 0.45, info = info}
		return info
	end
	if is_save(ability_name) then
		info.kind = "save"
	elseif has(flags, B_TOGGLE) then
		info.kind = "toggle"
	elseif enemy_unit and has(flags, B_POINT) then
		-- unit-or-point spells (Dragon Slave, Venomous Gale...) hit more when aimed at the ground
		info.width = special(ability, WIDTH_KEYS)
		if info.width > 0 or (info.speed > 0 and info.radius > 0 and info.radius <= 200) then
			info.kind = "line"
			info.width = math.max(info.width, info.radius * 2)
			info.length = math.max(special(ability, LENGTH_KEYS), info.range)
		elseif info.radius > 0 then
			info.kind = "ground"
		else
			info.kind = "unit"
		end
	elseif enemy_unit then
		info.kind = "unit"
	elseif has(flags, B_UNIT) and not has(flags, B_POINT) then
		info.kind = "self"
	elseif has(flags, B_POINT) then
		info.width = special(ability, WIDTH_KEYS)
		-- a projectile with a small radius is a skillshot line, not a circle on the ground
		local projectile = info.speed > 0 and info.radius > 0 and info.radius <= 200
		if projectile then info.width = math.max(info.width, info.radius * 2) end
		if has(flags, B_DIRECTIONAL) or projectile or (info.width > 0 and not has(flags, B_AOE)) then
			info.kind = "line"
			info.length = math.max(special(ability, LENGTH_KEYS), info.range)
			if info.width <= 0 then info.width = 150 end
		else
			info.kind = "ground"
		end
	elseif has(flags, B_NO_TARGET) then
		info.kind = info.radius > 0 and "around" or "buff"
	else
		sc[idx] = {lvl = lvl, flags = flags, until_t = now_c + 0.45, info = false}
		return nil
	end
	sc[idx] = {lvl = lvl, flags = flags, until_t = now_c + 0.45, info = info}
	return info
end

-- where a unit will be after `delay` seconds plus the flight time from (fx, fy)
local function lead(u, fx, fy, delay, speed)
	local t = delay
	if speed and speed > 0 then t = t + dist(fx, fy, u.x, u.y) / speed end
	t = math.min(t, 1.2)
	return u.x + u.vx * t, u.y + u.vy * t
end

local function circle_score(units, cx, cy, radius, delay)
	local score, hits = 0, 0
	local t_lead = delay and (delay > 1.2 and 1.2 or delay) or 0
	for i = 1, #units do
		local u = units[i]
		local px = u.x + u.vx * t_lead
		local py = u.y + u.vy * t_lead
		local dx, dy = px - cx, py - cy
		local lim = radius + u.hull * 0.5
		if dx * dx + dy * dy <= lim * lim then
			score, hits = score + u.weight, hits + 1
		end
	end
	return score, hits
end

-- Best centre for a circle: precompute predicted positions once, filter to reachable targets,
-- cluster-dedupe candidates on huge waves (avoiding O(N^3) blowup with 50-100+ creeps), and score
-- with squared distances.
---@return number|nil x, number y, number score, number hits
function fight.best_circle(hx, hy, units, radius, range, delay, focus)
	local n_all = #units
	if n_all == 0 then return nil, nil, -1, 0 end
	local t_lead = delay and (delay > 1.2 and 1.2 or delay) or 0
	local reach_lim = range + radius + 64
	local reach_lim2 = reach_lim * reach_lim
	local pxs, pys, ws, lim2s = {}, {}, {}, {}
	local m = 0
	for i = 1, n_all do
		local u = units[i]
		local px = u.x + u.vx * t_lead
		local py = u.y + u.vy * t_lead
		local dx, dy = px - hx, py - hy
		if dx * dx + dy * dy <= reach_lim2 then
			m = m + 1
			pxs[m], pys[m], ws[m] = px, py, u.weight
			local lim = radius + u.hull * 0.5
			lim2s[m] = lim * lim
		end
	end
	if m == 0 then return nil, nil, -1, 0 end

	local cxs, cys = {}, {}
	local nc = 0
	local step = math.max(36, math.floor(radius * 0.22))
	local seen_c = {}
	local function add_cand(x, y)
		local k = math.floor(x / step) * 65536 + math.floor(y / step)
		if seen_c[k] then return end
		seen_c[k] = true
		nc = nc + 1
		cxs[nc], cys[nc] = x, y
	end

	local r2_pair = (radius * 2) * (radius * 2)
	if m <= 18 then
		for i = 1, m do
			local ax, ay = pxs[i], pys[i]
			add_cand(ax, ay)
			local sx, sy, cnt = 0, 0, 0
			for j = 1, m do
				local bx, by = pxs[j], pys[j]
				local dx, dy = ax - bx, ay - by
				if dx * dx + dy * dy <= r2_pair then
					sx, sy, cnt = sx + bx, sy + by, cnt + 1
					if j > i then add_cand((ax + bx) * 0.5, (ay + by) * 0.5) end
				end
			end
			if cnt > 1 then add_cand(sx / cnt, sy / cnt) end
		end
	else
		-- Large wave: bucket units into spatial cells to build representative cluster centers + pairs
		local cell = math.max(96, math.floor(radius * 0.55))
		local bmap = {}
		local bxs, bys, bws = {}, {}, {}
		local nb = 0
		for i = 1, m do
			local ax, ay, aw = pxs[i], pys[i], ws[i]
			local bk = math.floor(ax / cell) * 65536 + math.floor(ay / cell)
			local bi = bmap[bk]
			if not bi then
				nb = nb + 1
				bmap[bk] = nb
				bxs[nb], bys[nb], bws[nb] = ax * aw, ay * aw, aw
			else
				bxs[bi], bys[bi], bws[bi] = bxs[bi] + ax * aw, bys[bi] + ay * aw, bws[bi] + aw
			end
			if aw >= 2.5 then add_cand(ax, ay) end
		end
		for i = 1, nb do
			local inv = 1 / bws[i]
			bxs[i], bys[i] = bxs[i] * inv, bys[i] * inv
		end
		for i = 1, nb do
			local ax, ay = bxs[i], bys[i]
			add_cand(ax, ay)
			local sx, sy, sw = 0, 0, 0
			for j = 1, nb do
				local bx, by = bxs[j], bys[j]
				local dx, dy = ax - bx, ay - by
				if dx * dx + dy * dy <= r2_pair then
					local bw = bws[j]
					sx, sy, sw = sx + bx * bw, sy + by * bw, sw + bw
					if j > i then add_cand((ax + bx) * 0.5, (ay + by) * 0.5) end
				end
			end
			if sw > bws[i] then add_cand(sx / sw, sy / sw) end
		end
		if focus then add_cand(focus.x + focus.vx * t_lead, focus.y + focus.vy * t_lead) end
	end

	local best, bx, by, bhits = -1, nil, nil, 0
	local range2 = range * range
	local fr2 = radius * radius
	local fmul = focus and (focus.hero and 0.55 or (focus.big and 0.78 or 0.94)) or 1
	local fx, fy = focus and focus.x or 0, focus and focus.y or 0
	for k = 1, nc do
		local cx, cy = cxs[k], cys[k]
		local hdx, hdy = cx - hx, cy - hy
		local d2 = hdx * hdx + hdy * hdy
		local d = math.sqrt(d2)
		if d2 > range2 and d > 0 then
			-- pull it back into range along the same line; the far edge still reaches
			local inv = range / d
			cx, cy = hx + hdx * inv, hy + hdy * inv
		end
		local score, hits = 0, 0
		for i = 1, m do
			local dx, dy = pxs[i] - cx, pys[i] - cy
			if dx * dx + dy * dy <= lim2s[i] then
				score, hits = score + ws[i], hits + 1
			end
		end
		if focus then
			local fdx, fdy = fx - cx, fy - cy
			if fdx * fdx + fdy * fdy > fr2 then
				score = score * fmul
			end
		end
		-- a tie goes to the closer spot
		score = score - d * 0.0001
		if score > best then best, bx, by, bhits = score, cx, cy, hits end
	end
	return bx, by, best, bhits
end

-- Best direction for a line from the hero: precompute lead positions once and deduplicate
-- near-identical aim angles (~3.6 deg bins) so dense packs don't run redundant O(N^2) scans.
function fight.best_line(hx, hy, units, width, length, speed, delay, focus)
	local n_all = #units
	if n_all == 0 then return nil, nil, -1, 0 end
	local half_w = width * 0.5
	local max_u_r = length + half_w + 120
	local max_u_r2 = max_u_r * max_u_r
	local has_spd = speed and speed > 0
	local base_d = delay or 0
	local pxs, pys, ws, hws, is_f = {}, {}, {}, {}, {}
	local m = 0
	for i = 1, n_all do
		local u = units[i]
		local ux, uy = u.x - hx, u.y - hy
		local d2 = ux * ux + uy * uy
		if d2 <= max_u_r2 then
			local t = base_d
			if has_spd then t = t + math.sqrt(d2) / speed end
			if t > 1.2 then t = 1.2 end
			m = m + 1
			pxs[m] = u.x + u.vx * t
			pys[m] = u.y + u.vy * t
			ws[m] = u.weight
			hws[m] = half_w + u.hull * 0.5
			is_f[m] = (focus ~= nil and u.npc == focus.npc)
		end
	end
	if m == 0 then return nil, nil, -1, 0 end

	local best, tx, ty, bhits = -1, nil, nil, 0
	local aim_max = length + 100
	local fmul = focus and (focus.hero and 0.78 or (focus.big and 0.88 or 0.95)) or 1
	local seen_bin = {}
	for i = 1, m do
		local ax, ay = pxs[i], pys[i]
		local rdx, rdy = ax - hx, ay - hy
		local d = math.sqrt(rdx * rdx + rdy * rdy)
		if d > 1 and d <= aim_max then
			local bin = math.floor(math.atan(rdy, rdx) * 16)
			if is_f[i] or not seen_bin[bin] then
				seen_bin[bin] = true
				local dx, dy = rdx / d, rdy / d
				local score, hits, hit_focus = 0, 0, false
				for j = 1, m do
					local rx, ry = pxs[j] - hx, pys[j] - hy
					local along = rx * dx + ry * dy
					if along >= 0 and along <= length then
						local side = rx * dy - ry * dx
						if side < 0 then side = -side end
						if side <= hws[j] then
							score, hits = score + ws[j], hits + 1
							if is_f[j] then hit_focus = true end
						end
					end
				end
				if focus and not hit_focus then
					score = score * fmul
				end
				if score > best then best, tx, ty, bhits = score, ax, ay, hits end
			end
		end
	end
	return tx, ty, best, bhits
end

---@return table|nil
function fight.nearest(x, y, units)
	local best2, pick = math.huge, nil
	for i = 1, #units do
		local u = units[i]
		local dx, dy = x - u.x, y - u.y
		local d2 = dx * dx + dy * dy
		if d2 < best2 then best2, pick = d2, u end
	end
	return pick
end

-- Who a single-target spell should go on: the focus if it's in reach, otherwise whoever has
-- the most company (for bounces and splashes) or matters most.
function fight.best_unit(hx, hy, units, range, radius, focus, magic)
	local reach = range + 150
	local reach2 = reach * reach
	if focus and focus.visible ~= false and not (magic and focus.immune) then
		local fdx, fdy = hx - focus.x, hy - focus.y
		if fdx * fdx + fdy * fdy <= reach2 then return focus end
	end
	local best, pick = -1, nil
	local has_rad = radius and radius > 0
	for i = 1, #units do
		local u = units[i]
		if not (magic and u.immune) and u.visible ~= false then
			local dx, dy = hx - u.x, hy - u.y
			local d2 = dx * dx + dy * dy
			local d = math.sqrt(d2)
			local score = has_rad and circle_score(units, u.x, u.y, radius, 0) or u.weight
			if d2 > reach2 then score = score * 0.3 end
			-- Only pay C++ disabled() check when this candidate can still beat current best
			if score - d * 0.0002 > best then
				if disabled(u.npc) then score = score * 0.7 end
				score = score - d * 0.0002
				if score > best then best, pick = score, u end
			end
		end
	end
	return pick
end
--#endregion

--#region Casting
-- One fight snapshot, built once per tick by the caller.
---@class FightCtx
---@field hero userdata
---@field player userdata
---@field units table[]
---@field focus table|nil
---@field big boolean        a hero, a boss or a crowd is in the fight
---@field hp number          our health share, 0..1
---@field mana number        our mana share, 0..1
---@field tag string         order identifier, so the dodger and the other scripts can tell us apart
---@field push boolean|nil   when true, pushes orders to OnPrepareUnitOrders so external dodgers see them
---@field min_hits number    how many creeps an AoE has to catch when there is no hero in it

---@param hero userdata
---@param units table[]
---@param focus table|nil
---@param tag string
---@param push boolean|nil
---@return FightCtx
function fight.context(hero, units, focus, tag, push)
	local big, heroes = false, 0
	for _, u in ipairs(units) do
		if u.big then big = true end
		if u.hero then heroes = heroes + 1 end
	end
	if #units >= 4 then big = true end
	return {
		hero = hero, player = Players.GetLocal(), units = units, focus = focus, big = big, heroes = heroes,
		hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero)),
		mana = NPC.GetMana(hero) / math.max(1, NPC.GetMaxMana(hero)),
		tag = tag, push = push == true, min_hits = 2,
	}
end

-- an order just sent hasn't started the cooldown yet; don't send it twice
local sent = {}

local function mark(ability)
	sent[Entity.GetIndex(ability)] = GameRules.GetGameTime()
end

-- Spells that provide high value even on a single chasing target (wards, mines, persistent AoE zones, active Counter Helix)
local SINGLE_OK = {"plague_ward", "land_mines", "sticky_bomb", "the_calling", "frogstomp", "shrapnel", "ion_shell", "counter_helix"}

local function single_ok_spell(ability)
	local name = Ability.GetName(ability) or ""
	for _, kw in ipairs(SINGLE_OK) do
		if name:find(kw, 1, true) then return true end
	end
	return false
end

-- Training Scope makes Assassinate the win condition: keep enough mana for the ult so
-- smaller spells/items can never drink the last of the pool it needs.
local ASSASSINATE_ULT = "sniper_assassinate_dc"
local RESERVED_RELIC = "item_dark_carnival_relic_training_scope"
local ult_reserve_cache = {at = -10, ok = false}
local function assassinate_reserve(hero, casting)
	if not (hero and NPC.GetUnitName(hero) == "npc_dota_hero_sniper") then return 0 end
	local t = os.clock()
	if t - ult_reserve_cache.at >= 1.0 then
		ult_reserve_cache.at = t
		ult_reserve_cache.ok = fight.has_relic and fight.has_relic(hero, RESERVED_RELIC) or false
	end
	if not ult_reserve_cache.ok then return 0 end
	local ult = NPC.GetAbility(hero, ASSASSINATE_ULT)
	if not ult or ult == casting or Ability.GetLevel(ult) <= 0 then return 0 end
	local cost = Ability.GetManaCost(ult) or 0
	if cost <= 0 then return 0 end
	-- A pool below the cost can never fire the ult; don't starve everything else.
	if (NPC.GetMaxMana(hero) or 0) < cost then return 0 end
	return cost
end
fight.assassinate_reserve = assassinate_reserve

local function ready(hero, ability)
	if not ability or Ability.GetLevel(ability) <= 0 or Ability.IsHidden(ability) then return false end
	local idx = Entity.GetIndex(ability)
	local last = sent[idx]
	if last then
		local dt = GameRules.GetGameTime() - last
		if dt < 0 then
			sent[idx] = nil
		elseif dt < 0.32 + (Ability.GetCastPoint(ability, true) or 0) then
			return false
		end
	end
	if not Ability.IsCastable(ability, NPC.GetMana(hero)) then return false end
	local reserve = assassinate_reserve(hero, ability)
	local cost = Ability.GetManaCost(ability) or 0
	if reserve > 0 and cost > 0 and not is_save(Ability.GetName(ability) or "")
		and NPC.GetMana(hero) - cost < reserve then
		return false
	end
	return true
end

-- a chakram keeps burning mana until called back; where ours landed
local CHAKRAMS = {{"shredder_chakram", "shredder_return_chakram"}, {"shredder_chakram_2", "shredder_return_chakram_2"}}
local chakram_spot = {}

local function is_shrapnel_ability(ability)
	return ((Ability.GetName(ability) or ""):lower():find("shrapnel", 1, true) ~= nil)
end

local function shrapnel_duration(ability)
	local d = special(ability, {"duration", "shrapnel_duration", "linger_duration", "effect_duration"})
	return (d and d > 0) and math.min(d, 20) or 9
end

local function shrapnel_covered(x, y, t, pad)
	for _, z in ipairs(shrapnel_mem.zones) do
		if t < z.until_t and dist(x, y, z.x, z.y) <= z.r + (pad or 0) then return true end
	end
	return false
end

local function cast_point(ability, x, y, ctx)
	Ability.CastPosition(ability, Vector(x, y, Entity.GetAbsOrigin(ctx.hero).z), false, ctx.push == true, true, ctx.tag)
	mark(ability)
	local name = Ability.GetName(ability)
	if name:find("^shredder_chakram") then chakram_spot[name] = Vector(x, y, Entity.GetAbsOrigin(ctx.hero).z) end
	return true
end

local function attack_damage(hero)
	return (NPC.GetMinDamage(hero) or 0) + (NPC.GetBonusDamage(hero) or 0)
end

-- Clone/summon spells (Arc Warden Tempest Double, Chaos Knight Phantasm, golems, broodlings…):
-- they are never "precious" — the arena full of creeps is exactly when you want the double out.
local SUMMON_KEYS = {"tempest_double", "phantasm", "summon", "golem", "serpent_ward", "exorcism",
	"call_of_the_wild", "spirit_bear", "broodmother_spider", "familiar", "hound", "warlock_golem", "clone",
	"forge_spirit"}
local function clone_spell(ability)
	local n = ability and (Ability.GetName(ability) or ""):lower() or ""
	for _, k in ipairs(SUMMON_KEYS) do
		if n:find(k, 1, true) then return true end
	end
	return false
end

-- Hit points the spell would land on, minus one swing: when a single attack finishes everything
-- it hits, the spell is wasted.
local function hp_in(units, hits_of, hero)
	local total = 0
	for _, u in ipairs(units) do
		if hits_of(u) then total = total + (u.big and math.huge or u.hp) end
	end
	return total - attack_damage(hero) * 1.2
end

-- Unified balanced combat tuning (survival-first kiting + decisive ult usage on real packs/bosses).
local function precious(ability)
	if clone_spell(ability) then return false end
	if Ability.IsUltimate(ability) then return true end
	return (Ability.GetCooldownLength(ability) or 0) >= 30
end

local function precious_ok(ctx)
	local heavy = 0
	for _, u in ipairs(ctx.units or {}) do
		if u.big or u.hero then return true end
		if (u.hits_to_kill or 99) > 2.2 then heavy = heavy + 1 end
	end
	return heavy >= 4 or #(ctx.units or {}) >= 6
end

-- An AoE is worth it when it catches a hero or boss, enough creeps, or 1 meaningful target for short-CD spam.
-- Strong AoE ultimates / long-CD spells (precious) NEVER fire into 1 lone normal creep!
local function worth(score, hits, ctx, ability)
	if ability and clone_spell(ability) then return #ctx.units >= 1 end
	if hits <= 0 then return false end
	if ability and precious(ability) then
		if not precious_ok(ctx) then return false end
		-- 1 target inside AoE: ONLY if it's a boss or enemy hero (weight >= 3.0), never a single normal creep!
		if hits == 1 then
			return score >= 3.0
		end
		-- 2 targets inside AoE: only if a boss/hero is included (score >= 3.5)
		if hits == 2 then
			return score >= 3.5
		end
		return hits >= 3
	end
	local cd = (ability and Ability.GetCooldownLength(ability)) or 0
	if cd > 14 then
		-- Medium-CD AoE (15..29s): require 2+ targets or a boss/hero
		return hits >= 2 or score >= 2.8
	end
	if score >= 3 then return true end
	if hits >= ctx.min_hits then return true end
	if ability and not Ability.IsUltimate(ability) then
		if single_ok_spell(ability) and (ctx.mana >= 0.18 or (Ability.GetManaCost(ability) or 0) <= 0) then return true end
		if cd <= 14 and (ctx.mana >= 0.35 or (ctx.kiting and ctx.mana >= 0.25)) and score >= 1 then
			return true
		end
	end
	return false
end


-- In a big fight, don't spend the mana a ready ultimate needs on something smaller.
local function leaves_ult_mana(hero, ability, ctx)
	if not ctx.big then return true end
	for i = 0, 15 do
		local ult = NPC.GetAbilityByIndex(hero, i)
		if ult and ult ~= ability and (not Entity.IsAbility or (pcall(Entity.IsAbility, ult) and Entity.IsAbility(ult)))
			and Ability.IsUltimate(ult) and Ability.GetLevel(ult) > 0 and Ability.GetCooldown(ult) < 3 then
			if NPC.GetMana(hero) - (Ability.GetManaCost(ability) or 0) < (Ability.GetManaCost(ult) or 0) then return false end
		end
	end
	return true
end

local function fighting_range(ctx)
	return NPC.GetAttackRange(ctx.hero) + NPC.GetAttackRangeBonus(ctx.hero) + 250
end

-- Is this worth a spell at all, given who it lands on?
local function spell_worth(ability, ctx, score, burn)
	if clone_spell(ability) then return true end
	if precious(ability) and not precious_ok(ctx) then return false end
	if burn <= 0 then return false end
	return leaves_ult_mana(ctx.hero, ability, ctx)
end

-- Cast one hero spell the best way it can be used right now. True when an order went out.
---@param ability userdata
---@param ctx FightCtx
---@return boolean
local function ally_stats(ctx)
	if ctx._ally_done then return ctx._ally_hp, ctx._ally_mana, ctx._ally_unit end
	ctx._ally_done = true
	local hero = ctx.hero
	local hx, hy = origin(hero)
	local min_hp, min_mp, hurt_u = 1, 1, nil
	local team = Entity.GetTeamNum(hero)
	local near = Heroes.InRadius(Vector(hx, hy, 0), 1150, team, Enum.TeamType.TEAM_FRIEND, true, true)
	for _, u in ipairs(near or {}) do
		if u ~= hero and Entity.IsAlive(u) and not NPC.IsIllusion(u) then
			local uhp = Entity.GetHealth(u) / math.max(1, Entity.GetMaxHealth(u))
			if uhp < min_hp then min_hp, hurt_u = uhp, u end
			local mxm = NPC.GetMaxMana(u)
			if mxm and mxm > 0 then
				local ump = NPC.GetMana(u) / mxm
				if ump < min_mp then min_mp = ump end
			end
		end
	end
	ctx._ally_hp, ctx._ally_mana, ctx._ally_unit = min_hp, min_mp, hurt_u
	return min_hp, min_mp, hurt_u
end

-- Ion Shell («щиток») bookkeeping: never dump the carrier buff on creeps, and never
-- re-shell a friendly we covered in the last ~18s. Game time resets between matches, so the
-- table re-arms itself whenever the clock jumps backwards.
local shell_mem = {self_at = -99, ally = {}, last_seen = 0}

function fight.cast_spell(ability, ctx)
	local hero = ctx.hero
	if not ready(hero, ability) or NPC.HasState(hero, SILENCED) or #ctx.units == 0 then return false end
	local info = fight.spell_info(ability)
	if not info and Ability.IsUltimate(ability) then
		-- A unit/no-target ult whose behavior we cannot classify (e.g. Legion Commander's Duel,
		-- Venomancer's noxious_plague when the AoE radius special is unreadable) must still be
		-- castable — silently never firing is the reported bug. Rebuild a sane shape instead.
		local b = (Ability.GetBehavior and (Ability.GetBehavior(ability, true) or Ability.GetBehavior(ability, false))) or 0
		local team = (Ability.GetTargetTeam and Ability.GetTargetTeam(ability)) or 0
		local base = {radius = 300, width = 0, length = 0, speed = 0,
			delay = (Ability.GetCastPoint and Ability.GetCastPoint(ability, false)) or 0,
			range = (Ability.GetCastRange and Ability.GetCastRange(ability)) or 0}
		if has(b, B_UNIT) then
			base.kind = has(team, TEAM_ENEMY_BIT) and "unit" or "self"
		elseif has(b, B_NO_TARGET) then
			base.kind = "around"
		elseif has(b, B_POINT) then
			base.kind = "ground"
		end
		if base.kind then
			log("ult fallback:", Ability.GetName(ability), "=>", base.kind)
			info = base
		end
	end
	if not info then return false end
	if ctx.max_cast_point and (info.delay or 0) > ctx.max_cast_point then return false end
	local hx, hy = origin(hero)
	local range = info.range + NPC.GetCastRangeBonus(hero)
	local units = ctx.units

	-- Per-hero exact casting rules (Arc Warden's Flux/Magnetic Field/Spark Wraith/Runic Infusion,
	-- and any future hero module) run before the generic aiming heuristics.
	local nm = (Ability.GetName(ability) or ""):lower()
	local hook = ability_hook(nm)
	if hook then
		local api = {
			hx = hx, hy = hy, range = range, units = units, info = info,
			cast_point = function(ab, x, y) return cast_point(ab, x, y, ctx) end,
			cast_target = function(ab, npc)
				Ability.CastTarget(ab, npc, false, ctx.push == true, true, ctx.tag)
				mark(ab)
				-- Report success to the hook: a nil result means "not handled" and the combat
				-- loop would immediately issue a move/attack order that cancels the cast.
				return true
			end,
			cast_no_target = function(ab)
				Ability.CastNoTarget(ab, false, ctx.push == true, true, ctx.tag)
				mark(ab)
				return true
			end,
			cast_self = function(ab)
				local flags = Ability.GetBehavior(ab, false) or Ability.GetBehavior(ab) or 0
				if has(flags, B_POINT) then
					return cast_point(ab, hx, hy, ctx)
				elseif has(flags, B_NO_TARGET) then
					Ability.CastNoTarget(ab, false, ctx.push == true, true, ctx.tag)
					mark(ab)
				else
					Ability.CastTarget(ab, hero, false, ctx.push == true, true, ctx.tag)
					mark(ab)
				end
				return true
			end,
		}
		local handled = hook.cast(ability, ctx, info, api)
		if handled ~= nil then return handled == true end
	end

	-- Sniper's Take Aim DC applies a 65% slow for 4 seconds. With enemies in close range that
	-- means the hero cannot run away, so never press it while anyone is within ~700.
	if nm:find("take_aim", 1, true) then
		for _, u in ipairs(units) do
			if dist(hx, hy, u.x, u.y) <= 700 then return false end
		end
	end

	if info.kind == "save" then
		local near = fight.nearest(hx, hy, units)
		if ctx.hp <= 0.30 and near and dist(hx, hy, near.x, near.y) <= 950 then
			Ability.CastTarget(ability, hero, false, ctx.push == true, true, ctx.tag)
			mark(ability)
			return true
		end
		-- Also save a critically low ally in range (Shallow Grave / False Promise)
		local ahp, _, au = ally_stats(ctx)
		if au and ahp <= 0.28 then
			local ap = Entity.GetAbsOrigin(au)
			if range <= 0 or dist(hx, hy, ap.x, ap.y) <= range + 80 then
				Ability.CastTarget(ability, au, false, ctx.push == true, true, ctx.tag)
				mark(ability)
				return true
			end
		end
		return false
	elseif info.kind == "chakra" then
		-- KotL Chakra Magic: self-cast for cooldown reduction & mana battery, or top off a mana-starved ally
		local self_need = ctx.mana < 0.78
		if not self_need then
			for i = 0, 5 do
				local oab = NPC.GetAbilityByIndex(hero, i)
				if oab and oab ~= ability and Ability.GetLevel(oab) > 0 and not Ability.IsHidden(oab) then
					local ocd = Ability.GetCooldown(oab) or 0
					if ocd > 1.5 and not Ability.IsUltimate(oab) then self_need = true; break end
				end
			end
		end
		local tgt = self_need and hero or nil
		if not tgt then
			local team = Entity.GetTeamNum(hero)
			local ok_r, allies = pcall(Heroes.InRadius, Vector(hx, hy, 0), math.max(range, 900) + 60, team, Enum.TeamType.TEAM_FRIEND, true, true)
			local best_mp = 0.55
			if ok_r and type(allies) == "table" then
				for _, a in ipairs(allies) do
					if a ~= hero and Entity.IsAlive(a) and not NPC.IsIllusion(a) then
						local mx = NPC.GetMaxMana(a) or 0
						if mx > 0 then
							local mp = (NPC.GetMana(a) or 0) / mx
							if mp < best_mp then best_mp, tgt = mp, a end
						end
					end
				end
			end
		end
		if not tgt then return false end
		Ability.CastTarget(ability, tgt, false, ctx.push == true, true, ctx.tag)
		mark(ability)
		return true
	elseif info.kind == "edict" then
		-- Oracle Fate's Edict: disarm dangerous enemy boss/hero/heavy threat (never randomly disarm an ally)
		local u = fight.best_unit(hx, hy, units, math.max(range, 850), 0, ctx.focus, true)
		if not u or not (u.big or u.hero or u.hp > 600) then return false end
		Ability.CastTarget(ability, u.npc, false, ctx.push == true, true, ctx.tag)
		mark(ability)
		return true
	elseif info.kind == "flames" then
		-- Oracle Purifying Flames: heal False-Promised or hurt ally, else nuke focus/boss/killable enemy
		local team = Entity.GetTeamNum(hero)
		local ok_r, allies = pcall(Heroes.InRadius, Vector(hx, hy, 0), math.max(range, 850) + 60, team, Enum.TeamType.TEAM_FRIEND, true, true)
		local heal_t, heal_p = nil, 0.45
		if ok_r and type(allies) == "table" then
			for _, a in ipairs(allies) do
				if Entity.IsAlive(a) and not NPC.IsIllusion(a) then
					local ahp = Entity.GetHealth(a) / math.max(1, Entity.GetMaxHealth(a))
					if NPC.HasModifier(a, "modifier_oracle_false_promise") or NPC.HasModifier(a, "modifier_oracle_false_promise_timer") then
						heal_t = a; break
					elseif ahp < heal_p then
						heal_p, heal_t = ahp, a
					end
				end
			end
		end
		if heal_t then
			Ability.CastTarget(ability, heal_t, false, ctx.push == true, true, ctx.tag)
			mark(ability)
			return true
		end
		local u = fight.best_unit(hx, hy, units, math.max(range, 850), 0, ctx.focus, true)
		if not u then return false end
		Ability.CastTarget(ability, u.npc, false, ctx.push == true, true, ctx.tag)
		mark(ability)
		return true
	elseif info.kind == "shell" then
		-- Ion Shell & Bex Eldritch Grasp: never on creeps; ride whichever friendly hero has the most enemies nearby.
		local t = GameRules.GetGameTime()
		if (shell_mem.last_seen or 0) > t + 30 then shell_mem.self_at, shell_mem.ally = -99, {} end
		shell_mem.last_seen = t
		local shell_cd = info.shell_cd or 18
		local function enemies_around(px, py)
			local n = 0
			for _, u in ipairs(units) do
				if dist(px, py, u.x, u.y) <= 340 then n = n + 1 end
			end
			return n
		end
		local best, best_n = nil, -1
		if (t - (shell_mem.self_at or -99)) >= shell_cd then
			best, best_n = hero, enemies_around(hx, hy)
		end
		local team = Entity.GetTeamNum(hero)
		local ok_r, allies = pcall(Heroes.InRadius, Vector(hx, hy, 0), math.max(range, 820), team, Enum.TeamType.TEAM_FRIEND, true, true)
		if ok_r and type(allies) == "table" then
			for _, a in ipairs(allies) do
				if a ~= hero and Entity.IsAlive(a) and not NPC.IsIllusion(a) then
					local ai = Entity.GetIndex(a)
					if (t - (shell_mem.ally[ai] or -99)) >= shell_cd then
						local ap = Entity.GetAbsOrigin(a)
						local n = enemies_around(ap.x, ap.y)
						if n > best_n then best, best_n = a, n end
					end
				end
			end
		end
		if not best or (shell_cd <= 10 and best_n <= 0 and not ctx.big) then return false end
		Ability.CastTarget(ability, best, false, ctx.push == true, true, ctx.tag)
		mark(ability)
		if best == hero then
			shell_mem.self_at = t
		else
			shell_mem.ally[Entity.GetIndex(best)] = t
			for k, v in pairs(shell_mem.ally) do if t - v > 30 then shell_mem.ally[k] = nil end end
		end
		return true
	elseif info.kind == "toggle" then
		if Ability.GetToggleState(ability) then return false end
		Ability.Toggle(ability, false, ctx.push == true, true, ctx.tag)
		mark(ability)
		return true
	elseif info.kind == "buff" or info.kind == "self" then
		-- self buffs (Croak, Ion Shell, Surge, Press the Attack, Scurry...) fire while kiting/casting too, not only in melee range
		local near = fight.nearest(hx, hy, units)
		local reach = math.max(fighting_range(ctx), range, (ctx.kiting or ctx.caster) and 920 or 650)
		if not near or dist(hx, hy, near.x, near.y) > reach then return false end
		local burn = hp_in(units, function(u) return dist(hx, hy, u.x, u.y) <= math.max(920, reach) end, hero)
		local need_n = (clone_spell(ability) or ctx.kiting or ctx.hp < 0.65 or (ctx.caster and ctx.mana >= 0.4)) and 1 or 2
		if not (ctx.big or #units >= need_n) or not spell_worth(ability, ctx, near.weight, burn) then return false end
		if info.kind == "self" then
			-- unit-friendly spells go to the teammate in real trouble when we are clearly healthier
			-- (Surge on the fleeing ally, Press the Attack on the burning carry), else on us
			local tgt = hero
			local ahp, _, au = ally_stats(ctx)
			if au then
				local ap = Entity.GetAbsOrigin(au)
				local d = dist(hx, hy, ap.x, ap.y)
				if ahp < 0.60 and ctx.hp > ahp + 0.25 and (range <= 0 or d <= range + 80) then tgt = au end
			end
			Ability.CastTarget(ability, tgt, false, ctx.push == true, true, ctx.tag)
			mark(ability)
		else
			Ability.CastNoTarget(ability, false, ctx.push == true, true, ctx.tag)
			mark(ability)
		end
		return true
	elseif info.kind == "around" then
		local ab_nm = (Ability.GetName(ability) or ""):lower()
		-- Don't start channeling Freezing Field at critical HP without BKB
		if ab_nm:find("freezing_field", 1, true) and ctx.hp < 0.34 and not NPC.HasState(hero, MAGIC_IMMUNE) then
			return false
		end
		local score, hits = circle_score(units, hx, hy, info.radius, info.delay)
		local burn = hp_in(units, function(u) return dist(hx, hy, u.x, u.y) <= info.radius end, hero)
		if not worth(score, hits, ctx, ability) or not spell_worth(ability, ctx, score, burn) then return false end
		Ability.CastNoTarget(ability, false, ctx.push == true, true, ctx.tag)
		mark(ability)
		return true
	elseif info.kind == "unit" then
		local pool = units
		if boss_only_spell(ability) then
			pool = {}
			for _, u in ipairs(units) do
				if is_boss_unit(u.name, u.npc) then pool[#pool + 1] = u end
			end
			if #pool == 0 then return false end
		end
		local u = fight.best_unit(hx, hy, pool, math.max(range, 150), info.radius, ctx.focus, true)
		if not u then return false end
		-- Never waste a single-target ultimate (Laguna, Finger, Assassinate, Nether Strike, Omni Slash...) on a low-HP trash creep!
		if precious(ability) and not u.big and not u.hero and (u.hp or 0) < attack_damage(hero) * 2.5 then
			return false
		end
		local score, burn = u.weight, hp_in({u}, function() return true end, hero)
		if info.radius > 0 then
			score = circle_score(pool, u.x, u.y, info.radius, 0)
			burn = hp_in(pool, function(o) return dist(u.x, u.y, o.x, o.y) <= info.radius end, hero)
		end
		if not spell_worth(ability, ctx, score, burn) then return false end
		Ability.CastTarget(ability, u.npc, false, ctx.push == true, true, ctx.tag)
		mark(ability)
		return true
	elseif info.kind == "ground" then
		local radius = math.max(info.radius, 150)
		local cast_units = units
		local shrapnel = is_shrapnel_ability(ability)
		local sh_t = nil
		if shrapnel then
			sh_t = GameRules.GetGameTime()
			if sh_t < shrapnel_mem.next_at then return false end
			-- Drop from the candidate list everything already standing in one of our recent zones:
			-- a new charge must cover a different clump, not stack on top of the previous one.
			local fresh = {}
			for _, u in ipairs(units) do
				if not shrapnel_covered(u.x, u.y, sh_t, (u.hull or 24) * 0.5) then fresh[#fresh + 1] = u end
			end
			if #fresh == 0 then return false end
			cast_units = fresh
		end
		local x, y, score, hits = fight.best_circle(hx, hy, cast_units, radius, math.max(range, 200), info.delay, ctx.focus)
		if not x or not worth(score, hits, ctx, ability) then return false end
		if shrapnel and hits < 2 then
			local big = false
			for _, u in ipairs(cast_units) do
				if u.big or u.hero then big = true break end
			end
			if not big then return false end
		end
		local burn = hp_in(cast_units, function(u) return dist(x, y, u.x, u.y) <= radius end, hero)
		if not single_ok_spell(ability) and not spell_worth(ability, ctx, score, burn) then return false end
		if single_ok_spell(ability) and not leaves_ult_mana(hero, ability, ctx) then return false end
		if shrapnel then
			-- Never waste a charge on ground that is already covered by an active zone.
			local kept = {}
			for _, z in ipairs(shrapnel_mem.zones) do
				if sh_t < z.until_t then kept[#kept + 1] = z end
			end
			shrapnel_mem.zones = kept
			if shrapnel_covered(x, y, sh_t, radius * 0.15) then return false end
			shrapnel_mem.zones[#shrapnel_mem.zones + 1] = {x = x, y = y, r = radius, until_t = sh_t + shrapnel_duration(ability)}
			shrapnel_mem.next_at = sh_t + 0.85
		end
		return cast_point(ability, x, y, ctx)
	elseif info.kind == "line" then
		local x, y, score, hits = fight.best_line(hx, hy, units, info.width, info.length, info.speed, info.delay, ctx.focus)
		if not x or not worth(score, hits, ctx, ability) then return false end
		if not spell_worth(ability, ctx, score, math.huge) then return false end
		return cast_point(ability, x, y, ctx)
	end
	return false
end

-- Never auto-infer these utility/stat-switch/consumable/mobility items when absent from fight.ITEMS
local AUTO_ITEM_SKIP = {
	item_tpscroll = true, item_travel_boots = true, item_travel_boots_2 = true,
	item_power_treads = true, item_vambrace = true, item_dc_vambrace = true,
	item_quelling_blade = true, item_bfury = true, item_branches = true, item_ironwood_tree = true, item_dc_ironwood_tree = true,
	item_ward_observer = true, item_ward_sentry = true, item_ward_dispenser = true,
	item_smoke_of_deceit = true, item_dust = true, item_gem = true, item_rapier = true, item_aegis = true,
	item_tango = true, item_tango_single = true, item_shadow_amulet = true, item_radiance = true,
	item_force_staff = true, item_hurricane_pike = true, item_sphere = true,
	item_moon_shard = true, item_ultimate_scepter = true, item_ultimate_scepter_roshan = true, item_aghanims_shard_roshan = true,
	item_courier = true, item_flying_courier = true, item_tome_of_knowledge = true,
	item_helm_of_the_dominator = true, item_helm_of_the_overlord = true, item_meteor_hammer = true,
	item_ofrenda_shovel = true, item_ofrenda_pledge = true, item_dc_unknown_antique = true,
}

local function item_charges(item)
	local ok, v = pcall(Entity.GetField, item, "m_iCurrentCharges")
	if ok and type(v) == "number" then return v end
	return 0
end

local function item_cd_len(item)
	if Ability.GetCooldownLength then
		local ok, v = pcall(Ability.GetCooldownLength, item)
		if ok and type(v) == "number" and v > 0 then return v end
	end
	return Ability.GetLevelSpecialValueFor(item, "AbilityCooldown", 1) or 0
end

local function item_is_active(item)
	if not item then return false end
	if Ability.IsPassive and Ability.IsPassive(item) then return false end
	if Ability.IsHidden and Ability.IsHidden(item) then return false end
	if Ability.IsActivated and not Ability.IsActivated(item) then return false end
	local beh = Ability.GetBehavior(item, true) or 0
	if has(beh, B_PASSIVE) or has(beh, B_HIDDEN) then return false end
	return true, beh
end

-- Returns explicit spec from fight.ITEMS, or safely infers a buff/ground spec for unknown active mode items.
function fight.item_spec(item)
	if not item then return nil end
	local name = Ability.GetName(item)
	if not name or name == "" then return nil end
	local spec = fight.ITEMS[name]
	if spec then return spec, name end
	local idx = Entity.GetIndex(item)
	local now_c = os.clock()
	local ic = fight._ispec
	if ic then
		local hit = ic[idx]
		if hit and hit.name == name and now_c < hit.until_t then
			return hit.spec or nil, name
		end
	else
		ic = {}
		fight._ispec = ic
	end
	if AUTO_ITEM_SKIP[name] or name:find("^item_recipe_") or name:find("^item_dark_carnival_affix_")
		or name:find("^item_dark_carnival_relic_") or name:find("_tome$") then
		ic[idx] = {name = name, until_t = now_c + 2.0, spec = false}
		return nil, name
	end
	local active, beh = item_is_active(item)
	if not active or has(beh, B_TOGGLE) then
		ic[idx] = {name = name, until_t = now_c + 0.5, spec = false}
		return nil, name
	end
	-- Require a real cooldown (>= 3s) so stat-switches or zero-cd toys are never spammed
	if item_cd_len(item) < 3 then
		ic[idx] = {name = name, until_t = now_c + 0.5, spec = false}
		return nil, name
	end
	local res = false
	if has(beh, B_NO_TARGET) then
		res = {role = "buff", when = "danger", auto = true}
	elseif has(beh, B_POINT) and has(beh, B_AOE) then
		res = {role = "ground", when = "big", auto = true}
	end
	ic[idx] = {name = name, until_t = now_c + 0.5, spec = res}
	return res or nil, name
end

-- Lazily compute lowest living ally HP/mana within 1150u once per FightCtx (shared by heals/auras)
local function gate(spec, ctx, target, item)
	if spec.skip_mod and NPC.HasModifier(ctx.hero, spec.skip_mod) then return false end
	if spec.min_cd and item and item_cd_len(item) < spec.min_cd then return false end
	local ch = spec.charges and item and item_charges(item) or nil
	local when = spec.when
	if when == "always" then return true end
	if when == "wand" then
		if not ch or ch <= 0 then return false end
		if ctx.hp < 0.38 and ch >= 2 then return true end
		return ch >= spec.charges and (ctx.hp < 0.70 or ctx.mana < 0.38)
	end
	if ch ~= nil and ch < spec.charges then return false end
	if when == "big" then return ctx.big end
	if when == "danger" then
		if ctx.big or ctx.hp < 0.78 then return true end
		local ahp = ally_stats(ctx)
		if ahp < 0.74 then return true end
		local hx, hy = origin(ctx.hero)
		local cnt = 0
		for _, u in ipairs(ctx.units) do
			if dist(hx, hy, u.x, u.y) <= 880 then
				cnt = cnt + 1
				if cnt >= 2 then return true end
			end
		end
		return false
	end
	if when == "close_danger" then
		local hx, hy = origin(ctx.hero)
		local cnt = 0
		for _, u in ipairs(ctx.units) do
			local ud = dist(hx, hy, u.x, u.y)
			if ud <= 560 then
				if u.big or u.hero or ctx.hp < 0.78 then return true end
				cnt = cnt + 1
				if cnt >= 2 then return true end
			end
		end
		return false
	end
	if when == "sustain_hp" then
		if ctx.hp < ((#ctx.units > 0) and 0.85 or 0.80) then return true end
		local ahp = ally_stats(ctx)
		return ahp < 0.72
	end
	if when == "team_hurt" then
		if ctx.hp < 0.72 then return true end
		local ahp = ally_stats(ctx)
		return ahp < 0.68
	end
	if when == "team_mana" then
		if ctx.mana < 0.62 then return true end
		local _, amp = ally_stats(ctx)
		return amp < 0.50
	end
	if when == "soul_mana" then
		return ctx.mana < 0.52 and ctx.hp > 0.38
	end
	if when == "hurt" then return ctx.hp < 0.62 end
	if when == "low_hp" then return ctx.hp < 0.36 end
	if when == "ooc_hurt" then return ctx.hp < 0.60 and #ctx.units == 0 end
	if when == "ooc_mana" then return ctx.mana < 0.48 and #ctx.units == 0 end
	if when == "mana" then return ctx.mana < 0.48 end
	if when == "hero" then return target ~= nil and target.hero end
	if when == "chase" then
		local hx, hy = origin(ctx.hero)
		return target ~= nil and dist(hx, hy, target.x, target.y) > fighting_range(ctx)
	end
	return true
end

-- Cast a friendly/self item matching its actual engine behavior (NO_TARGET vs UNIT_TARGET vs POINT),
-- so mode-reworked items like item_dc_tranquil_boots / item_dc_ofrenda / item_wraith_pact always trigger.
local function cast_friendly_item(item, beh, ctx, prefer_ally)
	local hero = ctx.hero
	if has(beh, B_NO_TARGET) then
		Ability.CastNoTarget(item, false, ctx.push == true, true, ctx.tag)
		mark(item)
		return true
	elseif has(beh, B_UNIT) then
		local tgt = hero
		if prefer_ally then
			local ahp, _, au = ally_stats(ctx)
			if au and ahp < ctx.hp - 0.15 and ahp < 0.68 then
				local hx, hy = origin(hero)
				local ax, ay = origin(au)
				local rng = Ability.GetCastRange(item) + NPC.GetCastRangeBonus(hero)
				if rng <= 0 or dist(hx, hy, ax, ay) <= rng + 60 then tgt = au end
			end
		end
		Ability.CastTarget(item, tgt, false, ctx.push == true, true, ctx.tag)
		mark(item)
		return true
	elseif has(beh, B_POINT) then
		local hx, hy = origin(hero)
		return cast_point(item, hx, hy, ctx)
	end
	return false
end


--#region Largo: Amphibian Rhapsody brain
-- Largo's ultimate swaps his bar for three songs, and a song only WORKS when strummed on the
-- 1-second beat (0.4 s grace). The generic caster skips these abilities entirely; this brain
-- owns them. It keeps a simple 1 s metronome and picks the note by the moment:
--   1) Island Elixir (heal)   when our or an ally's HP is low
--   2) Hotfeet Hustle (speed) while we are kiting / fleeing
--   3) Bullbelly Blitz (dmg)  otherwise - it stacks Groovin' (armour + cheaper songs) and
--      turns on everyone's spell amplification
-- Entering the Rhapsody is gated like any ultimate: a boss or an enemy hero is in the fight,
-- or a crowd that is not already dying stands around us. Songs themselves are kept rolling on
-- the beat all fight long, creeps included - so the ability bar never sits idle - and Largo
-- steps out of song mode once there is nothing worth singing to, so he can attack again.
local largo_mem = {
	next_beat = 0, on = false, leave_at = nil, last_seen = 0,
	toggled_on_at = 0, last_toggle = 0, song_since = nil,
	ult_mode = nil, pending_toggle = nil,
	beat_t0 = nil, last_beat_idx = 0, last_prev_tick = 0, last_strum_at = 0, last_hit_fx_t = 0, using_pt = false,
	phase_off = -0.05, phase_locked = false, phase_seq_idx = 1,
	phase_seq = {-0.05, 0.00, -0.10, 0.05, -0.15, 0.11, -0.20, 0.18, 0.30, 0.44, 0.58, 0.72},
	last_groovin_stacks = 0, last_groovin_die = 0, check_hit_at = 0, miss_streak = 0,
}

local function largo_kit(hero)
	local ult, blitz, hustle, elixir, frog, lick, croak
	for i = 0, 25 do
		local ab = NPC.GetAbilityByIndex(hero, i)
		if ab then
			local n = (Ability.GetName(ab) or ""):lower()
			if n ~= "" and not n:find("^special_bonus") then
				if not ult and (n:find("amphibian", 1, true) or n:find("rhapsody", 1, true)) then
					ult = ab
				elseif not blitz and (n:find("bullbelly", 1, true) or n:find("blitz", 1, true) or n:find("fight_song", 1, true) or (n:find("largo", 1, true) and n:find("song_1", 1, true))) then
					blitz = ab
				elseif not hustle and (n:find("hotfeet", 1, true) or n:find("hustle", 1, true) or n:find("speed_song", 1, true) or n:find("double_time", 1, true) or (n:find("largo", 1, true) and n:find("song_2", 1, true))) then
					hustle = ab
				elseif not elixir and (n:find("island", 1, true) or n:find("elixir", 1, true) or n:find("good_vibrations", 1, true) or n:find("vibrat", 1, true) or n:find("healing_song", 1, true) or n:find("heal_song", 1, true) or (n:find("largo", 1, true) and n:find("song_3", 1, true))) then
					elixir = ab
				elseif not frog and n:find("frogstomp", 1, true) then
					frog = ab
				elseif not lick and (n:find("catchy_lick", 1, true) or (n:find("largo", 1, true) and n:find("lick", 1, true))) then
					lick = ab
				elseif not croak and (n:find("croak_of_genius", 1, true) or (n:find("largo", 1, true) and n:find("croak", 1, true))) then
					croak = ab
				end
			end
		end
	end
	-- Slot fallback while singing: Amphibian Rhapsody always swaps slots 0/1/2 (Q/W/E) to the 3 song buttons!
	if not blitz or not hustle or not elixir then
		local q, w, e = NPC.GetAbilityByIndex(hero, 0), NPC.GetAbilityByIndex(hero, 1), NPC.GetAbilityByIndex(hero, 2)
		local function is_song_slot(ab)
			if not ab or Ability.IsHidden(ab) then return false end
			local n = (Ability.GetName(ab) or ""):lower()
			return n:find("song", 1, true) ~= nil or (n:find("largo", 1, true) ~= nil
				and not n:find("frogstomp", 1, true) and not n:find("lick", 1, true)
				and not n:find("croak", 1, true) and not n:find("amphibian", 1, true) and not n:find("rhapsody", 1, true))
		end
		if not blitz and is_song_slot(q) then blitz = q end
		if not hustle and is_song_slot(w) then hustle = w end
		if not elixir and is_song_slot(e) then elixir = e end
	end
	if ult and not blitz and not hustle and not elixir and not largo_mem.diag and Log and Log.Write then
		largo_mem.diag = true
		for i = 0, 25 do
			local ab = NPC.GetAbilityByIndex(hero, i)
			if ab then
				local n = Ability.GetName(ab) or "?"
				if n:lower():find("largo", 1, true) then Log.Write("[DC-Largo] способность: " .. n) end
			end
		end
	end
	return ult, blitz, hustle, elixir, frog, lick, croak
end

local function largo_log(fmt, ...)
	if Log and Log.Write then Log.Write("[DC-Largo] " .. string.format(fmt, ...)) end
end

local function largo_rhapsody_mod(hero, since_t)
	local best, best_ct = nil, -1
	for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
		local mn = (Modifier.GetName(m) or ""):lower()
		if (mn:find("amphibian_rhapsody", 1, true) or mn:find("largo_rhapsody", 1, true))
			and not mn:find("cooldown", 1, true) and not mn:find("groovin", 1, true)
			and not mn:find("passive", 1, true)
			and not mn:find("intrinsic", 1, true) and not mn:find("aura", 1, true) then
			local ct = Modifier.GetCreationTime(m) or 0
			if (not since_t or since_t <= 0 or ct >= since_t - 2.0) and ct > best_ct then
				best, best_ct = m, ct
			end
		end
	end
	return best
end

local function largo_groovin_state(hero)
	local stacks, die, applied = 0, 0, 0
	for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
		local mn = (Modifier.GetName(m) or ""):lower()
		if mn:find("groovin", 1, true) or mn:find("fight_song", 1, true) or mn:find("bullbelly", 1, true)
			or mn:find("healing_song", 1, true) or mn:find("island_elixir", 1, true)
			or mn:find("good_vibrations", 1, true) or mn:find("vibrat", 1, true)
			or mn:find("double_time", 1, true) or mn:find("hotfeet", 1, true) then
			local sc = Modifier.GetStackCount(m) or 0
			local dt = Modifier.GetDieTime(m) or 0
			local ap = (Modifier.GetLastAppliedTime and Modifier.GetLastAppliedTime(m)) or 0
			if sc > stacks then stacks = sc end
			if dt > die then die = dt end
			if ap > applied then applied = ap end
		end
	end
	return stacks, die, applied
end

local function largo_is_singing(hero, ult, blitz, hustle, elixir, t, frog, lick, croak)
	-- 1) Authoritative check: when Amphibian Rhapsody is ON, song slots (Q/W/E) become unhidden!
	for _, s in ipairs({blitz, hustle, elixir}) do
		if s and not Ability.IsHidden(s) then
			return true
		end
	end
	-- 2) Authoritative check: if the ult toggle state itself is ON
	if ult then
		local ok_ts, tv = pcall(Ability.GetToggleState, ult)
		if ok_ts and tv == true then return true end
	end
	-- 3) Authoritative check: if any basic ability (Frogstomp/Lick/Croak) is visible, we are 100% NOT singing!
	--    (Never trust a passive/tracker modifier containing "amphibian_rhapsody" while basic spells are showing!)
	for _, b in ipairs({frog, lick, croak}) do
		if b and not Ability.IsHidden(b) then
			return false
		end
	end
	if largo_mem.toggled_on_at and (t - largo_mem.toggled_on_at) < 0.35 then
		return true
	end
	return false
end

local function largo_beat_interval(hero, ult, rmod)
	-- 1) If the active Rhapsody modifier has an explicit server ThinkInterval in [0.45..2.0], trust it!
	if rmod and Modifier.GetThinkInterval then
		local ok_ti, ti = pcall(Modifier.GetThinkInterval, rmod)
		if ok_ti and type(ti) == "number" and ti >= 0.45 and ti <= 2.0 then
			return ti
		end
	end
	if ult then
		local lvl = Ability.GetLevel(ult)
		if lvl and lvl > 0 then
			for _, k in ipairs({"rhythm_interval", "beat_interval", "song_interval", "beat_period", "rhythm_period", "interval", "tempo"}) do
				local ok, v = pcall(Ability.GetLevelSpecialValueFor, ult, k)
				if ok and type(v) == "number" and v >= 0.45 and v <= 2.0 then
					return v
				end
			end
		end
	end
	-- Standard Amphibian Rhapsody tempo is 1.00s (60 BPM); note that largo_song_double_time is the W move-speed song, NOT 2x tempo!
	return 1.00
end

-- Auto-adapt Toggle vs CastNoTarget for Amphibian Rhapsody; use push=false so external dodger scripts never block instant songs/toggle!
local function largo_switch_ult(hero, ult, push, tag, want_on, t)
	local target_ab = ult
	-- When turning OFF, check if a dedicated visible end/stop/cancel sub-ability appeared
	if not want_on then
		for i = 0, 25 do
			local ab = NPC.GetAbilityByIndex(hero, i)
			if ab and ab ~= ult and not Ability.IsHidden(ab) and Ability.IsActivated(ab) then
				local n = (Ability.GetName(ab) or ""):lower()
				if (n:find("rhapsody", 1, true) or n:find("amphibian", 1, true))
					and (n:find("end", 1, true) or n:find("stop", 1, true) or n:find("cancel", 1, true) or n:find("off", 1, true)) then
					target_ab = ab
					break
				end
			end
		end
	end
	local uflags = Ability.GetBehavior(target_ab, false) or Ability.GetBehavior(target_ab, true) or 0
	if not largo_mem.ult_mode then
		largo_mem.ult_mode = has(uflags, B_TOGGLE) and "toggle" or "cast"
	end
	local mode = (target_ab ~= ult) and "cast" or largo_mem.ult_mode
	local ok_c, err_c
	if mode == "toggle" then
		ok_c, err_c = pcall(Ability.Toggle, target_ab, false, false, true, tag)
	else
		ok_c, err_c = pcall(Ability.CastNoTarget, target_ab, false, false, true, tag)
	end
	if not ok_c then
		largo_log("ошибка переключения ульта (%s): %s", mode, tostring(err_c))
	end
	mark(target_ab)
	largo_mem.last_toggle = t
	largo_mem.pending_toggle = {want = want_on, at = t, mode = mode, uflags = uflags, name = Ability.GetName(target_ab) or "?"}
end

local function largo_note_ready(hero, s)
	if not s or Ability.IsHidden(s) then return false end
	local idx = Entity.GetIndex(s)
	local last = sent[idx]
	if last then
		local dt = GameRules.GetGameTime() - last
		if dt < 0 then sent[idx] = nil elseif dt < 0.22 then return false end
	end
	local mana = NPC.GetMana(hero) or 0
	if Ability.IsCastable(s, mana) then return true end
	-- Fallback for swapped Rhapsody sub-abilities whose static level may report 0 while activated!
	if Ability.IsActivated(s) and (Ability.GetCooldown(s) or 0) <= 0.05 and mana >= (Ability.GetManaCost(s) or 0) then
		return true
	end
	return false
end

local function largo_has_buff(hero, pats)
	for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
		local mn = (Modifier.GetName(m) or ""):lower()
		for _, p in ipairs(pats) do
			if mn:find(p, 1, true) then return true end
		end
	end
	return false
end

-- Capture rhythm beat particles on Largo if Dota 2 spawns one per beat
function fight.largo_on_particle(data)
	if not data or not data.name then return end
	local nm = data.name:lower()
	if not (nm:find("largo", 1, true) or nm:find("rhapsody", 1, true)) then return end
	local hero = Heroes.GetLocal()
	if not hero or not Entity.IsAlive(hero) then return end
	if data.entity and data.entity ~= hero and data.entityForModifiers and data.entityForModifiers ~= hero then return end
	if largo_mem.on then
		local t = GameRules.GetGameTime()
		-- Every successful on-beat note spawns song AoE/buff particles on Largo (authoritative HIT signal even at max stacks!)
		if nm:find("aoe", 1, true) or nm:find("buff_caster", 1, true) or nm:find("fightsong", 1, true)
			or nm:find("double_time", 1, true) or nm:find("good_vibrations", 1, true)
			or nm:find("vibrat", 1, true) or nm:find("heal", 1, true) or nm:find("speed", 1, true) then
			largo_mem.last_hit_fx_t = t
		end
		if nm:find("beat", 1, true) or nm:find("rhythm", 1, true) or nm:find("pulse", 1, true) or nm:find("tempo", 1, true) or nm:find("ring", 1, true) then
			if largo_mem.last_beat_fx and (t - largo_mem.last_beat_fx) >= 0.45 and (t - largo_mem.last_beat_fx) <= 2.0 then
				largo_mem.fx_beat_interval = t - largo_mem.last_beat_fx
			end
			largo_mem.last_beat_fx = t
		end
		largo_mem.fx_seen = largo_mem.fx_seen or {}
		if not largo_mem.fx_seen[nm] and (largo_mem.fx_seen_n or 0) < 4 then
			largo_mem.fx_seen[nm] = true
			largo_mem.fx_seen_n = (largo_mem.fx_seen_n or 0) + 1
			largo_log("fx: %s (dt=%.2f)", nm, t - (largo_mem.beat_t0 or t))
		end
	end
end

-- Phase-locked beat strummer (called at full OnUpdate frame rate AND inside fight.largo_step!)
local function largo_strum_on_beat(hero, ult, blitz, hustle, elixir, ctx, t)
	if NPC.IsStunned(hero) or NPC.HasState(hero, SILENCED) or NPC.HasState(hero, HEXED) then return false end
	local rmod = largo_rhapsody_mod(hero, largo_mem.song_since or t)
	local beat = largo_mem.fx_beat_interval or largo_beat_interval(hero, ult, rmod)

	-- Auto-calibrate phase offset after EVERY strum (recognizes Groovin' stack gain, buff refresh, AND LastAppliedTime!)
	if largo_mem.check_hit_at and largo_mem.check_hit_at > 0 and t >= largo_mem.check_hit_at then
		largo_mem.check_hit_at = 0
		local st_now, die_now, app_now = largo_groovin_state(hero)
		local prev_st = largo_mem.last_groovin_stacks or 0
		local prev_die = largo_mem.last_groovin_die or 0
		local prev_app = largo_mem.last_groovin_app or 0
		local lost_stack = prev_st > 0 and st_now < prev_st
		local fx_hit = (largo_mem.last_hit_fx_t or 0) >= (largo_mem.last_strum_at or 0) - 0.02
		-- Max Groovin' stacks can cap at 3/4/5 depending on ult level/talents: holding >=3 stacks without dropping a stack IS a HIT!
		local hit = (st_now > prev_st)
			or fx_hit
			or (die_now > prev_die + 0.10)
			or (app_now > prev_app + 0.10)
			or (not lost_stack and prev_st >= 3 and st_now >= prev_st)
		if (largo_mem.strum_logs or 0) < 8 then
			largo_mem.strum_logs = (largo_mem.strum_logs or 0) + 1
			largo_log("нота %s #%d -> %s (st=%d->%d die=%.2f->%.2f fx=%s off=%.2f)",
				tostring(largo_mem.last_note_name or "?"), largo_mem.last_beat_idx or 0,
				hit and "HIT" or "MISS", prev_st, st_now, prev_die, die_now, tostring(fx_hit), largo_mem.phase_off or 0)
		end
		if hit then
			largo_mem.phase_locked = true
			largo_mem.miss_streak = 0
		else
			largo_mem.miss_streak = (largo_mem.miss_streak or 0) + 1
			-- Once phase is locked, ONLY recalibrate when we truly lost Groovin' stacks or stayed at 0 stacks twice in a row!
			local real_miss = lost_stack or (st_now == 0)
			if (not largo_mem.phase_locked and largo_mem.miss_streak >= 1)
				or (real_miss and largo_mem.miss_streak >= 2) then
				largo_mem.miss_streak = 0
				largo_mem.phase_locked = false
				local seq = largo_mem.phase_seq
				largo_mem.phase_seq_idx = ((largo_mem.phase_seq_idx or 1) % #seq) + 1
				largo_mem.phase_off = seq[largo_mem.phase_seq_idx]
				largo_mem.last_beat_idx = math.max(0, math.floor(((t - (largo_mem.beat_t0 or t) - largo_mem.phase_off) - 0.12) / beat))
			end
		end
	end

	-- Prefer the server modifier's live interval-think clock (GetPreviousTick) ONLY when rmod actually ticks at beat cadence;
	-- once aligned to server_pt (`using_pt`), keep beat_t0 stable between ticks (never oscillate back to CreationTime!).
	local server_pt = 0
	if rmod and Modifier.GetPreviousTick and Modifier.GetThinkInterval then
		local ok_ti, ti = pcall(Modifier.GetThinkInterval, rmod)
		if ok_ti and type(ti) == "number" and ti >= 0.45 and ti <= 2.0 then
			local ok_pt, pt = pcall(Modifier.GetPreviousTick, rmod)
			if ok_pt and type(pt) == "number" and pt > 0 and (t - pt) >= -0.05 and (t - pt) <= beat * 1.5 then
				server_pt = pt
			end
		end
	end
	local fallback_t0 = (rmod and Modifier.GetCreationTime(rmod))
		or largo_mem.beat_t0
		or ((largo_mem.song_since and largo_mem.song_since > 0) and largo_mem.song_since or nil)
		or t
	local t0 = largo_mem.using_pt and (largo_mem.beat_t0 or fallback_t0) or fallback_t0
	if server_pt > 0 and math.abs(server_pt - (largo_mem.last_prev_tick or 0)) > 0.25 then
		-- Align beat_t0 phase directly to the server's live beat tick (zero drift across pauses/lag!)
		local cur_t0 = largo_mem.beat_t0 or fallback_t0
		local k = math.max(0, math.floor((server_pt - cur_t0) / beat + 0.5))
		t0 = server_pt - k * beat
		largo_mem.last_prev_tick = server_pt
		largo_mem.using_pt = true
	end
	local off = largo_mem.phase_off or -0.05
	if not largo_mem.beat_t0 or math.abs(t0 - largo_mem.beat_t0) > 0.02 then
		largo_mem.beat_t0 = t0
		largo_mem.last_beat_idx = math.max(0, math.floor((t - t0 - off - 0.14) / beat))
	end
	local elapsed = t - largo_mem.beat_t0 - off
	if elapsed < beat * 0.72 then return false end
	local beat_idx = math.floor((elapsed + 0.05) / beat)
	if beat_idx < 1 or beat_idx <= (largo_mem.last_beat_idx or 0) then return false end
	local beat_t = largo_mem.beat_t0 + off + beat_idx * beat
	-- Fire centered on the server beat (with ping lead in `phase_off`), never way late (+0.22s+) where it misses!
	if t < beat_t - 0.015 then return false end
	if t > beat_t + 0.22 then
		-- Missed this window while stunned/silenced: skip cleanly to the next beat without strumming off-beat!
		largo_mem.last_beat_idx = beat_idx
		return false
	end

	local ahp = ally_stats(ctx)
	local hurt_team = ctx.hp < 0.72 or ahp < 0.72
	local hx, hy = origin(hero)
	local close_press = largo_mem.last_close_press == true
	if ctx.units and #ctx.units > 0 then
		close_press = false
		for _, u in ipairs(ctx.units) do
			if dist(hx, hy, u.x, u.y) <= 360 then close_press = true; break end
		end
	end
	local want_kite = ctx.kiting == true or largo_mem.last_kiting == true
	local need_speed_buff = hustle ~= nil and not largo_has_buff(hero, {"hotfeet", "hustle", "speed_song", "double_time"})
	local pref
	if hurt_team then
		pref = {elixir, hustle, blitz}
	elseif want_kite or (ctx.hp < 0.66 and close_press) or (need_speed_buff and (beat_idx % 3 == 2)) then
		pref = {hustle, blitz, elixir}
	else
		pref = {blitz, hustle, elixir}
	end
	local note = nil
	for _, s in ipairs(pref) do
		if largo_note_ready(hero, s) then note = s; break end
	end
	if not note then
		return false
	end

	largo_mem.last_groovin_stacks, largo_mem.last_groovin_die, largo_mem.last_groovin_app = largo_groovin_state(hero)
	largo_mem.last_note_name = Ability.GetName(note) or "?"
	local function cast_song_ab(ab)
		local flags = Ability.GetBehavior(ab, false) or Ability.GetBehavior(ab, true) or 0
		-- Pass push=false for instant no-target songs so external dodger/OnPrepareUnitOrders hooks never drop beat inputs!
		-- Check B_NO_TARGET FIRST so AoE no-target songs like largo_song_good_vibrations always fire via CastNoTarget!
		if has(flags, B_NO_TARGET) then
			Ability.CastNoTarget(ab, false, false, true, ctx.tag)
		elseif has(flags, B_POINT) then
			Ability.CastPosition(ab, Vector(hx, hy, Entity.GetAbsOrigin(hero).z), false, false, true, ctx.tag)
		elseif has(flags, B_UNIT) then
			Ability.CastTarget(ab, hero, false, false, true, ctx.tag)
		else
			Ability.CastNoTarget(ab, false, false, true, ctx.tag)
		end
		mark(ab)
	end
	cast_song_ab(note)
	-- Aghanim's Scepter lets Largo strum TWO different songs on the exact same beat!
	local has_scepter = (NPC.HasScepter and NPC.HasScepter(hero))
		or NPC.HasModifier(hero, "modifier_item_ultimate_scepter_consumed")
	if has_scepter then
		for _, s2 in ipairs(pref) do
			if s2 and s2 ~= note and largo_note_ready(hero, s2) then
				cast_song_ab(s2)
				break
			end
		end
	end
	largo_mem.last_beat_idx = beat_idx
	largo_mem.last_strum_at = t
	largo_mem.check_hit_at = t + math.min(0.38, beat * 0.45)
	return true
end

---@return string|nil "song" when a song/ult/basic cast went out, "songmode" while inside the Rhapsody, nil for a normal kit
function fight.largo_step(hero, ctx)
	local ult, blitz, hustle, elixir, frog, lick, croak = largo_kit(hero)
	if not ult and not frog and not lick and not croak then return nil end
	local t = GameRules.GetGameTime()
	if (largo_mem.last_seen or 0) > t + 30 then
		largo_mem.next_beat, largo_mem.on, largo_mem.leave_at, largo_mem.diag = 0, false, nil, false
		largo_mem.toggled_on_at, largo_mem.last_toggle, largo_mem.song_since = 0, 0, nil
		largo_mem.ult_mode, largo_mem.pending_toggle = nil, nil
		largo_mem.beat_t0, largo_mem.last_beat_idx, largo_mem.last_prev_tick, largo_mem.last_strum_at, largo_mem.using_pt = nil, 0, 0, 0, false
		largo_mem.phase_off, largo_mem.phase_locked, largo_mem.phase_seq_idx = -0.05, false, 1
		largo_mem.check_hit_at, largo_mem.miss_streak = 0, 0
	end
	largo_mem.last_seen = t

	local in_song = largo_is_singing(hero, ult, blitz, hustle, elixir, t, frog, lick, croak)
	-- Verify whether our last ult toggle/cast actually switched Rhapsody; if not, flip mode (toggle <-> cast)!
	if largo_mem.pending_toggle and (t - largo_mem.pending_toggle.at) >= 0.45 then
		if in_song ~= largo_mem.pending_toggle.want then
			largo_mem.ult_mode = (largo_mem.pending_toggle.mode == "toggle") and "cast" or "toggle"
			local ok_ts, tv = pcall(Ability.GetToggleState, ult)
			largo_log("переключили режим ульта -> %s (ab=%s fl=%s ts=%s want=%s in=%s)",
				largo_mem.ult_mode, tostring(largo_mem.pending_toggle.name),
				tostring(largo_mem.pending_toggle.uflags), tostring(ok_ts and tv or "?"),
				tostring(largo_mem.pending_toggle.want), tostring(in_song))
		end
		largo_mem.pending_toggle = nil
	end
	local server_singing = false
	for _, s in ipairs({blitz, hustle, elixir}) do
		if s and not Ability.IsHidden(s) then server_singing = true; break end
	end
	if not server_singing and ult then
		local ok_ts, tv = pcall(Ability.GetToggleState, ult)
		if ok_ts and tv == true then server_singing = true end
	end
	if server_singing and not largo_mem.on then
		largo_mem.song_since = t
		local rmod = largo_rhapsody_mod(hero, t)
		largo_mem.beat_t0 = (rmod and Modifier.GetCreationTime(rmod)) or t
		largo_mem.last_beat_idx = 0
		largo_mem.last_prev_tick = 0
		largo_mem.using_pt = false
		largo_mem.check_hit_at = 0
		largo_mem.miss_streak = 0
	elseif not in_song then
		largo_mem.song_since = nil
		largo_mem.leave_at = nil
		largo_mem.beat_t0 = nil
		largo_mem.last_beat_idx = 0
		largo_mem.last_prev_tick = 0
		largo_mem.using_pt = false
		largo_mem.check_hit_at = 0
		largo_mem.miss_streak = 0
	end
	largo_mem.on = server_singing

	local bossish, heavy = false, 0
	local hx, hy = origin(hero)
	local close_p = false
	for _, u in ipairs(ctx.units) do
		if u.big or u.hero then
			bossish = true
		elseif (u.hits_to_kill or 99) > 1.4 then
			heavy = heavy + 1
		end
		if dist(hx, hy, u.x, u.y) <= 360 then close_p = true end
	end
	largo_mem.last_kiting = ctx.kiting == true
	largo_mem.last_close_press = close_p
	largo_mem.in_fight_until = (#ctx.units > 0) and (t + 2.0) or largo_mem.in_fight_until
	local ahp, _, low_ally = ally_stats(ctx)
	local hurt_team = ctx.hp < 0.72 or ahp < 0.72
	local urgent_heal = ctx.hp < 0.48 or ahp < 0.48
	local has_songs = (blitz or hustle or elixir) ~= nil
	local silenced = NPC.HasState(hero, SILENCED)
	local cr_bonus = NPC.GetCastRangeBonus(hero) or 0
	local TEAM_FRIEND = Enum.TargetTeam.DOTA_UNIT_TARGET_TEAM_FRIENDLY
	local TEAM_ENEMY = Enum.TargetTeam.DOTA_UNIT_TARGET_TEAM_ENEMY
	local TEAM_BOTH = Enum.TargetTeam.DOTA_UNIT_TARGET_TEAM_BOTH

	local function spell_range(ab, fallback)
		local r = (Ability.GetCastRange(ab) or 0)
		if r <= 0 then return fallback or 900 end
		return r + cr_bonus
	end

	local function best_enemy_for(ab, fallback_r)
		local rng = spell_range(ab, fallback_r)
		local best_u, best_w = nil, -1
		for _, u in ipairs(ctx.units) do
			if not u.immune and u.visible ~= false then
				local d = dist(hx, hy, u.x, u.y)
				if d <= rng + (u.hull or 24) + 25 then
					local w = (u.weight or 1) + (u.hero and 20 or u.big and 10 or 0) - d * 0.001
					if ctx.focus and u.npc == ctx.focus.npc then w = w + 1.5 end
					if w > best_w then best_u, best_w = u, w end
				end
			end
		end
		return best_u
	end

	local function has_croak_buff(unit)
		for _, m in ipairs(NPC.GetModifiers(unit) or {}) do
			local mn = (Modifier.GetName(m) or ""):lower()
			if mn:find("croak", 1, true) then return true end
		end
		return false
	end

	if not in_song then
		-- 1) ALWAYS unload basic skills (Croak of Genius -> Frogstomp -> Catchy Lick) BEFORE entering Rhapsody!
		--    Return "basic" + cast_point so fight_step holds long enough for the cast animation to finish!
		if not ctx.dodge_only and not silenced and #ctx.units > 0 and not (urgent_heal and has_songs and ult and ready(hero, ult)) then
			-- 1a) Croak of Genius: friendly buff (mana cost reduction + bonus spell echo damage) or enemy cast if reworked
			if croak and ready(hero, croak) then
				local cflags = Ability.GetBehavior(croak, false) or Ability.GetBehavior(croak, true) or 0
				local cteam = Ability.GetTargetTeam(croak, false) or Ability.GetTargetTeam(croak, true) or 0
				local cp = Ability.GetCastPoint(croak, false) or Ability.GetCastPoint(croak, true) or 0.2
				local c_enemy_only = has(cteam, TEAM_ENEMY_BIT) and not has(cteam, TEAM_FRIEND)
				if has(cflags, B_NO_TARGET) then
					Ability.CastNoTarget(croak, false, ctx.push == true, true, ctx.tag)
					mark(croak)
					return "basic", cp
				elseif has(cflags, B_UNIT) and not c_enemy_only then
					local rng = spell_range(croak, 800)
					local ally_tgt = nil
					if not has_croak_buff(hero) then
						ally_tgt = hero
					else
						local team = Entity.GetTeamNum(hero)
						local best_ad = math.huge
						for _, a in ipairs(Heroes.InRadius(Entity.GetAbsOrigin(hero), rng + 40, team, Enum.TeamType.TEAM_FRIEND, true, true) or {}) do
							if a ~= hero and Entity.IsAlive(a) and not NPC.IsIllusion(a) and not has_croak_buff(a) then
								local ax, ay = origin(a)
								local ad = dist(hx, hy, ax, ay)
								if ad < best_ad then ally_tgt, best_ad = a, ad end
							end
						end
					end
					if ally_tgt then
						Ability.CastTarget(croak, ally_tgt, false, ctx.push == true, true, ctx.tag)
						mark(croak)
						return "basic", cp
					end
				elseif has(cflags, B_UNIT) and c_enemy_only then
					local et = best_enemy_for(croak, 900)
					if et then
						Ability.CastTarget(croak, et.npc, false, ctx.push == true, true, ctx.tag)
						mark(croak)
						return "basic", cp
					end
				elseif has(cflags, B_POINT) then
					local et = best_enemy_for(croak, 900)
					if et then
						cast_point(croak, et.x, et.y, ctx)
						return "basic", cp
					end
				end
			end

			-- 1b) Frogstomp: primary AoE clear + mini-stun zone
			if frog and ready(hero, frog) then
				local fflags = Ability.GetBehavior(frog, false) or Ability.GetBehavior(frog, true) or 0
				local cp = Ability.GetCastPoint(frog, false) or Ability.GetCastPoint(frog, true) or 0.25
				local radius = special(frog, RADIUS_KEYS) or 0
				if radius <= 0 then radius = 260 end
				if has(fflags, B_POINT) then
					local range = spell_range(frog, 950)
					local bx, by, score, hits = fight.best_circle(hx, hy, ctx.units, radius, range, cp, ctx.focus)
					if bx and hits >= 1 then
						cast_point(frog, bx, by, ctx)
						return "basic", cp
					end
					local ft = best_enemy_for(frog, 950)
					if ft then
						cast_point(frog, ft.x, ft.y, ctx)
						return "basic", cp
					end
				elseif has(fflags, B_NO_TARGET) then
					local near_f = 0
					for _, u in ipairs(ctx.units) do
						if not u.immune and dist(hx, hy, u.x, u.y) <= radius + (u.hull or 24) + 80 then
							near_f = near_f + 1
						end
					end
					if near_f >= 1 then
						Ability.CastNoTarget(frog, false, ctx.push == true, true, ctx.tag)
						mark(frog)
						return "basic", cp
					end
				elseif has(fflags, B_UNIT) then
					local ft = best_enemy_for(frog, 950)
					if ft then
						Ability.CastTarget(frog, ft.npc, false, ctx.push == true, true, ctx.tag)
						mark(frog)
						return "basic", cp
					end
				end
			end

			-- 1c) Catchy Lick: pull + damage + dispel/heal on best in-range enemy
			if lick and ready(hero, lick) then
				local lflags = Ability.GetBehavior(lick, false) or Ability.GetBehavior(lick, true) or 0
				local cp = Ability.GetCastPoint(lick, false) or Ability.GetCastPoint(lick, true) or 0.25
				local lt = best_enemy_for(lick, 750)
				if lt then
					if has(lflags, B_UNIT) then
						Ability.CastTarget(lick, lt.npc, false, ctx.push == true, true, ctx.tag)
					elseif has(lflags, B_POINT) then
						cast_point(lick, lt.x, lt.y, ctx)
					else
						Ability.CastNoTarget(lick, false, ctx.push == true, true, ctx.tag)
					end
					mark(lick)
					return "basic", cp
				end
			end
		end

		-- 2) Enter Amphibian Rhapsody after basic skills are on cooldown (or immediately for urgent team healing!)
		local want_song = ((not ctx.dodge_only and (bossish or hurt_team or (#ctx.units >= 3 and heavy >= 2)))
			or (ctx.dodge_only and urgent_heal)) and ctx.mana >= 0.15
		if want_song and has_songs and ult and Ability.GetLevel(ult) > 0 and ready(hero, ult)
			and (t - (largo_mem.last_toggle or 0)) >= 1.8 then
			largo_switch_ult(hero, ult, ctx.push, ctx.tag, true, t)
			-- Do NOT prematurely lock largo_mem.on / beat_t0 before the server actually enters Rhapsody:
			-- let frame-accurate largo_beat_tick capture the exact server activation tick & modifier CreationTime!
			largo_mem.toggled_on_at = t
			largo_mem.leave_at = nil
			largo_log("врубили ноты [r5] (boss=%s hp=%.2f ahp=%.2f)", tostring(bossish), ctx.hp, ahp)
			return "song"
		end
		return nil
	end

	-- Inside Amphibian Rhapsody: check if we should exit song mode (turning a toggle OFF costs 0 mana!)
	local can_toggle_off = ult and Ability.GetLevel(ult) > 0 and not Ability.IsHidden(ult)
		and (Ability.GetCooldown(ult) or 0) <= 0 and (t - (largo_mem.last_toggle or 0)) >= 1.8
	if #ctx.units == 0 and ctx.hp > 0.78 and ahp > 0.78 then
		largo_mem.leave_at = largo_mem.leave_at or t
		if t - largo_mem.leave_at >= 1.2 and can_toggle_off then
			largo_switch_ult(hero, ult, ctx.push, ctx.tag, false, t)
			largo_mem.toggled_on_at = 0
			largo_mem.leave_at = nil
			largo_mem.check_hit_at = 0
			largo_mem.miss_streak = 0
			largo_log("ноты выключены (бой закончен)")
			return "song"
		end
		return "songmode"
	end
	largo_mem.leave_at = nil

	-- Wait for server confirmation if we just sent toggle-ON this tick (never strum while song slots are still hidden!)
	if not server_singing then
		return "songmode"
	end

	-- Strum on the exact phase-locked server beat FIRST so we never cut a beat short when cycling out!
	if largo_strum_on_beat(hero, ult, blitz, hustle, elixir, ctx, t) then
		return "song"
	end

	-- Exit Rhapsody if out of mana, or after >= 12.0s when team is healthy AND Frogstomp/Croak are back off cooldown
	-- AND we just played a beat (clean window > 0.25s before next beat, never right before a note!)
	local basic_back = ((frog and Ability.GetLevel(frog) > 0 and (Ability.GetCooldown(frog) or 99) <= 0.1)
		or (croak and Ability.GetLevel(croak) > 0 and (Ability.GetCooldown(croak) or 99) <= 0.1 and frog and (Ability.GetCooldown(frog) or 99) <= 1.5))
	local since_strum = t - (largo_mem.last_strum_at or 0)
	local clean_exit_win = (since_strum >= 0.08 and since_strum <= 0.45) or since_strum > 2.5
	local cycle_out = basic_back and #ctx.units > 0 and not hurt_team and clean_exit_win
		and (t - (largo_mem.song_since or t)) >= 12.0 and ctx.mana >= 0.22
	if can_toggle_off and (ctx.mana < 0.08 or cycle_out) then
		largo_switch_ult(hero, ult, ctx.push, ctx.tag, false, t)
		largo_mem.toggled_on_at = 0
		largo_mem.check_hit_at = 0
		largo_mem.miss_streak = 0
		largo_log(ctx.mana < 0.08 and "ноты выключены (мало маны)" or "выход из нот под Frogstomp/Croak")
		return "song"
	end
	return "songmode"
end

-- Frame-accurate rhythm beat strummer (called directly from OnUpdate before the 0.1s think throttle!)
function fight.largo_beat_tick(hero, tag, push)
	if not hero or not Entity.IsAlive(hero) then return false end
	local ult, blitz, hustle, elixir, frog, lick, croak = largo_kit(hero)
	if not ult or not (blitz or hustle or elixir) then return false end
	local t = GameRules.GetGameTime()
	if (largo_mem.last_seen or 0) > t + 30 then
		largo_mem.on, largo_mem.song_since, largo_mem.beat_t0, largo_mem.last_beat_idx = false, nil, nil, 0
		largo_mem.last_prev_tick, largo_mem.last_strum_at, largo_mem.check_hit_at, largo_mem.miss_streak, largo_mem.using_pt = 0, 0, 0, 0, false
		largo_mem.phase_off, largo_mem.phase_locked, largo_mem.phase_seq_idx, largo_mem.diag_song = -0.05, false, 1, false
	end
	-- Wait for REAL server Rhapsody activation (song slots unhidden or ult toggle ON) — never lock beat_t0 on optimistic toggled_on_at!
	local in_song = false
	for _, s in ipairs({blitz, hustle, elixir}) do
		if s and not Ability.IsHidden(s) then in_song = true; break end
	end
	if not in_song and ult then
		local ok_ts, tv = pcall(Ability.GetToggleState, ult)
		if ok_ts and tv == true then in_song = true end
	end
	if in_song and not largo_mem.on then
		-- Frame-accurate capture (±16ms) of the exact moment Amphibian Rhapsody activates (manual or auto!)
		largo_mem.on = true
		largo_mem.song_since = t
		local rmod = largo_rhapsody_mod(hero, t)
		largo_mem.beat_t0 = (rmod and Modifier.GetCreationTime(rmod)) or t
		largo_mem.last_beat_idx = 0
		largo_mem.last_prev_tick = 0
		largo_mem.using_pt = false
		largo_mem.check_hit_at = 0
		largo_mem.miss_streak = 0
	elseif not in_song then
		if largo_mem.on then
			largo_mem.on, largo_mem.song_since, largo_mem.beat_t0, largo_mem.last_beat_idx = false, nil, nil, 0
			largo_mem.last_prev_tick, largo_mem.check_hit_at, largo_mem.miss_streak, largo_mem.using_pt = 0, 0, 0, false
		end
		return false
	end
	local in_fight = largo_mem.in_fight_until and t <= largo_mem.in_fight_until
	local units = {}
	if not in_fight then
		units = fight.enemies(hero, Entity.GetAbsOrigin(hero), 1100)
		if #units > 0 then
			largo_mem.in_fight_until = t + 2.0
			in_fight = true
		end
	end
	local ctx = fight.context(hero, units, nil, tag, push)
	local ahp = ally_stats(ctx)
	if not in_fight and ctx.hp >= 0.78 and ahp >= 0.78 then return false end
	return largo_strum_on_beat(hero, ult, blitz, hustle, elixir, ctx, t)
end

-- Out-of-combat maintenance for Largo: heal injured team if already singing, or cleanly exit Rhapsody between waves
function fight.largo_idle(hero, tag, push)
	local ult, blitz, hustle, elixir, frog, lick, croak = largo_kit(hero)
	if not ult then return false end
	local t = GameRules.GetGameTime()
	if not largo_is_singing(hero, ult, blitz, hustle, elixir, t, frog, lick, croak) then
		largo_mem.on = false
		return false
	end
	-- NEVER treat Largo as idle/out-of-combat when called from sustain() inside combat_step or while enemies are nearby!
	if largo_mem.in_fight_until and t <= largo_mem.in_fight_until then
		return false
	end
	if #fight.enemies(hero, Entity.GetAbsOrigin(hero), 1200) > 0 then
		largo_mem.in_fight_until = t + 2.0
		return false
	end
	local ctx = fight.context(hero, {}, nil, tag, push)
	return fight.largo_step(hero, ctx) == "song"
end
--#endregion

--#region Invoker (Ultra-Imba 10-spell dynamic brain + minimal-orb burst invoke + auto-orbs)
-- Handles both vanilla and Dark Carnival `_dc` ability names (`invoker_sun_strike_dc`,
-- `invoker_tornado_dc`, `invoker_emp_dc`, `invoker_cold_snap_dc`). Works from level 1
-- (checks only the orbs needed by each spell's recipe), reuses matching suffix orbs on the
-- bar via compute_minimal_orbs, cycles ALL 10 spells on cooldown with Meteor->Blast and
-- Tornado->EMP->Meteor->SunStrike/Cataclysm synergies, aligns Ice Wall (plus Quas Scepter
-- vector targeting), micros Forged Spirits, panic Ghost Walks, and switches Auto-Orbs (E/Q/W).
local invoker_mem = {
	hero = 0, want = nil, presses = nil, idx = 1, next_at = 0, invoked_at = nil,
	orbs_done_at = nil, retries = 0, pending_since = 0, last_seen = 0,
	meteor_at = -99, tornado_at = -99, last_invoke_ok = -99, last_orb_at = -99,
	wex_burst_until = 0, wall_turn_until = 0, forge_micro_at = 0, dumped = false,
	scepter_next_t = 0, scepter_tries = 0, scepter_done = false,
	shard_next_t = 0, shard_tries = 0, shard_done = false,
	cast_at = {}, cd_until = {}, fail_until = {}, cast_broken = {}, ab_cache = nil, ab_cache_t = 0, ab_cache_h = 0,
}

local INVOKER_DEFAULT_CD = {
	invoker_chaos_meteor    = 45,
	invoker_deafening_blast = 36,
	invoker_tornado         = 27,
	invoker_emp             = 27,
	invoker_sun_strike      = 24,
	invoker_ice_wall        = 23,
	invoker_cold_snap       = 18,
	invoker_alacrity        = 15,
	invoker_forge_spirit    = 27,
	invoker_ghost_walk      = 32,
}

local INVOKER_ORBS = { Q = "invoker_quas", W = "invoker_wex", E = "invoker_exort" }
local INVOKER_ORB_MODS = {
	Q = "modifier_invoker_quas_instance",
	W = "modifier_invoker_wex_instance",
	E = "modifier_invoker_exort_instance",
}
local INVOKER_SPELLS = {
	invoker_chaos_meteor    = { "E", "E", "W" },
	invoker_deafening_blast = { "Q", "W", "E" },
	invoker_tornado         = { "W", "W", "Q" },
	invoker_emp             = { "W", "W", "W" },
	invoker_sun_strike      = { "E", "E", "E" },
	invoker_ice_wall        = { "Q", "Q", "E" },
	invoker_cold_snap       = { "Q", "Q", "Q" },
	invoker_alacrity        = { "W", "W", "E" },
	invoker_forge_spirit    = { "E", "E", "Q" },
	invoker_ghost_walk      = { "Q", "Q", "W" },
}
fight.INVOKER_ALL_SPELLS = {
	"invoker_chaos_meteor", "invoker_deafening_blast", "invoker_tornado", "invoker_emp",
	"invoker_sun_strike", "invoker_ice_wall", "invoker_cold_snap", "invoker_alacrity",
	"invoker_forge_spirit", "invoker_ghost_walk",
}

local function inv_reset_mem(hidx)
	invoker_mem.hero = hidx or 0
	invoker_mem.want, invoker_mem.presses, invoker_mem.idx = nil, nil, 1
	invoker_mem.next_at, invoker_mem.invoked_at, invoker_mem.orbs_done_at = 0, nil, nil
	invoker_mem.retries, invoker_mem.pending_since = 0, 0
	invoker_mem.meteor_at, invoker_mem.tornado_at = -99, -99
	invoker_mem.last_invoke_ok, invoker_mem.last_orb_at = -99, -99
	invoker_mem.wex_burst_until, invoker_mem.wall_turn_until, invoker_mem.forge_micro_at = 0, 0, 0
	invoker_mem.cast_at = {}
	invoker_mem.cd_until = {}
	invoker_mem.fail_until = {}
	invoker_mem.cast_broken = {}
	invoker_mem.dumped = false
	invoker_mem.scepter_next_t, invoker_mem.scepter_tries, invoker_mem.scepter_done = 0, 0, false
	invoker_mem.shard_next_t, invoker_mem.shard_tries, invoker_mem.shard_done = 0, 0, false
	invoker_mem.ab_cache, invoker_mem.ab_cache_t, invoker_mem.ab_cache_h = nil, 0, 0
end

-- Safe name reader that works even if Entity.IsAbility(ab) is false (e.g. Dark Carnival _dc Lua abilities)
local function inv_ab_name(ab)
	if not ab then return nil end
	local ok, nm = pcall(Ability.GetName, ab)
	if ok and type(nm) == "string" and nm ~= "" then return nm end
	if Entity.GetUnitName then
		local ok2, nm2 = pcall(Entity.GetUnitName, ab)
		if ok2 and type(nm2) == "string" and nm2 ~= "" then return nm2 end
	end
	if Entity.GetClassName then
		local ok3, nm3 = pcall(Entity.GetClassName, ab)
		if ok3 and type(nm3) == "string" and nm3 ~= "" then return nm3 end
	end
	return nil
end

-- Safe cast wrapper: tries Ability.Cast* first, falls back to Player.PrepareUnitOrders if _dc handle fails C++ Ability check
local function inv_safe_cast_pos(hero, ab, pos, push, tag)
	local ok = pcall(Ability.CastPosition, ab, pos, false, push, true, tag)
	if ok then return true end
	local player = Players.GetLocal()
	if not player then return false end
	return pcall(Player.PrepareUnitOrders, player, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION, nil, pos, ab,
		Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, hero, false, false, push, true, tag)
end

local function inv_safe_cast_target(hero, ab, target, push, tag)
	local ok = pcall(Ability.CastTarget, ab, target, false, push, true, tag)
	if ok then return true end
	local player = Players.GetLocal()
	if not player then return false end
	return pcall(Player.PrepareUnitOrders, player, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, target, Vector(0, 0, 0), ab,
		Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, hero, false, false, push, true, tag)
end

local function inv_safe_cast_nt(hero, ab, push, tag)
	local ok = pcall(Ability.CastNoTarget, ab, false, push, true, tag)
	if ok then return true end
	local player = Players.GetLocal()
	if not player then return false end
	return pcall(Player.PrepareUnitOrders, player, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_NO_TARGET, nil, Vector(0, 0, 0), ab,
		Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, hero, false, false, push, true, tag)
end

-- Critical UC Zone v2.0 guard: NPC.GetAbility on uninvoked Invoker spells (or stale cache)
-- can return a handle that fails C++ Entity.IsAbility check and throws in Ability.GetCooldown!
local function inv_valid_ab(ab)
	if not ab then return false end
	if Entity.IsAbility then
		local ok, res = pcall(Entity.IsAbility, ab)
		if not (ok and res) then return false end
	end
	local ok_c = pcall(Ability.GetCooldown, ab)
	return ok_c
end

local function inv_record_cast(canon, ab, t)
	invoker_mem.cast_at[canon] = t
	local cd_len = INVOKER_DEFAULT_CD[canon] or 20
	if inv_valid_ab(ab) then
		local ok, v = pcall(Ability.GetCooldownLength, ab)
		if ok and type(v) == "number" and v > 0 then cd_len = v end
	end
	-- Keep slight margin (0.80x) for Octarine / Spell Prism / Chakra CDR
	invoker_mem.cd_until[canon] = t + math.max(1.5, cd_len * 0.72)
end

local function inv_get_invoke(hero)
	local ab = NPC.GetAbility(hero, "invoker_invoke") or NPC.GetAbility(hero, "invoker_invoke_dc")
	if inv_valid_ab(ab) then return ab end
	ab = NPC.GetAbilityByIndex(hero, 5)
	if inv_valid_ab(ab) then
		local nm = (Ability.GetName(ab) or ""):lower()
		if nm:find("invoke", 1, true) then return ab end
	end
	return nil
end

local function inv_canon(name)
	if not name or name == "" then return nil end
	return name:lower():gsub("_dc$", "")
end

local function inv_latency()
	if NetChannel and NetChannel.GetAvgLatency then
		local ok, v = pcall(NetChannel.GetAvgLatency)
		if ok and type(v) == "number" and v >= 0 and v < 0.6 then return v end
	end
	return 0.045
end

local function invoker_bar(hero)
	local mods = NPC.GetModifiers(hero) or {}
	local entries = {}
	for i = 1, #mods do
		local m = mods[i]
		local mn = (Modifier.GetName(m) or ""):lower()
		local letter
		if mn == INVOKER_ORB_MODS.Q then letter = "Q"
		elseif mn == INVOKER_ORB_MODS.W then letter = "W"
		elseif mn == INVOKER_ORB_MODS.E then letter = "E" end
		if letter then
			local ok_ct, ct = pcall(Modifier.GetCreationTime, m)
			entries[#entries + 1] = { l = letter, ct = (ok_ct and type(ct) == "number") and ct or i, idx = i }
		end
	end
	if #entries > 1 then
		table.sort(entries, function(a, b)
			if a.ct ~= b.ct then return a.ct < b.ct end
			return a.idx < b.idx
		end)
	end
	local list = {}
	local start_i = math.max(1, #entries - 2)
	for i = start_i, #entries do
		list[#list + 1] = entries[i].l
	end
	return list
end

local function invoker_bar_matches(bar, recipe)
	if not bar or #bar < 3 or not recipe then return false end
	local c = { Q = 0, W = 0, E = 0 }
	for i = #bar - 2, #bar do
		local o = bar[i]
		if o and c[o] ~= nil then c[o] = c[o] + 1 end
	end
	local r = { Q = 0, W = 0, E = 0 }
	for i = 1, 3 do r[recipe[i]] = r[recipe[i]] + 1 end
	return c.Q == r.Q and c.W == r.W and c.E == r.E
end

-- Alternate duplicate orbs when pressing all 3 so back-to-back identical orb orders are never coalesced
local function invoker_presses_full(recipe)
	local a, b, c = recipe[1], recipe[2], recipe[3]
	if a == b and b ~= c then return { a, c, b } end
	if b == c and a ~= b then return { b, a, c } end
	return { a, b, c }
end

-- Reuse matching suffix orbs already on Invoker's bar (0..3 presses instead of always 3)
local function invoker_minimal_orbs(cur, recipe)
	local need = { Q = 0, W = 0, E = 0 }
	for i = 1, 3 do need[recipe[i]] = need[recipe[i]] + 1 end
	local match_tail = 0
	for k = 3, 1, -1 do
		if k <= #cur then
			local tc = { Q = 0, W = 0, E = 0 }
			local ok = true
			for i = #cur - k + 1, #cur do
				local o = cur[i]
				if not o or not tc[o] then ok = false; break end
				tc[o] = tc[o] + 1
				if tc[o] > need[o] then ok = false; break end
			end
			if ok then match_tail = k; break end
		end
	end
	if match_tail == 0 then return invoker_presses_full(recipe) end
	local rem = { Q = need.Q, W = need.W, E = need.E }
	for i = #cur - match_tail + 1, #cur do
		local o = cur[i]
		rem[o] = rem[o] - 1
	end
	local presses = {}
	for i = 1, 3 do
		local o = recipe[i]
		if rem[o] > 0 then
			presses[#presses + 1] = o
			rem[o] = rem[o] - 1
		end
	end
	return presses
end

local function inv_orb_info(hero)
	local orbs, lv = {}, { Q = 0, W = 0, E = 0 }
	for letter, aname in pairs(INVOKER_ORBS) do
		local ab = NPC.GetAbility(hero, aname) or NPC.GetAbility(hero, aname .. "_dc")
		if inv_valid_ab(ab) then
			orbs[letter] = ab
			lv[letter] = Ability.GetLevel(ab) or 0
		end
	end
	return orbs, lv
end

local function inv_recipe_learned(recipe, lv)
	for i = 1, 3 do
		if (lv[recipe[i]] or 0) <= 0 then return false end
	end
	return true
end

local function inv_slots(hero)
	local d_ab, f_ab = NPC.GetAbilityByIndex(hero, 3), NPC.GetAbilityByIndex(hero, 4)
	local d_c = d_ab and inv_canon(inv_ab_name(d_ab)) or nil
	local f_c = f_ab and inv_canon(inv_ab_name(f_ab)) or nil
	-- Fallback: if Dark Carnival places invoked spells outside indices 3/4, scan 0..23 for non-hidden invoked spells
	if not (d_c and INVOKER_SPELLS[d_c]) or not (f_c and INVOKER_SPELLS[f_c]) then
		for i = 0, 23 do
			if i ~= 3 and i ~= 4 then
				local a = NPC.GetAbilityByIndex(hero, i)
				if a then
					local ok_h, hid = pcall(Ability.IsHidden, a)
					if not (ok_h and hid) then
						local c = inv_canon(inv_ab_name(a))
						if c and INVOKER_SPELLS[c] and c ~= d_c and c ~= f_c then
							if not (d_c and INVOKER_SPELLS[d_c]) then
								d_c, d_ab = c, a
							elseif not (f_c and INVOKER_SPELLS[f_c]) then
								f_c, f_ab = c, a
							end
						end
					end
				end
			end
		end
	end
	return d_c, f_c, d_ab, f_ab
end

local function inv_find_ability(hero, canon)
	local d_c, f_c, d_ab, f_ab = inv_slots(hero)
	if d_c == canon and d_ab then return d_ab, true, 3 end
	if f_c == canon and f_ab then return f_ab, true, 4 end
	local ab = NPC.GetAbility(hero, canon) or NPC.GetAbility(hero, canon .. "_dc")
	if inv_valid_ab(ab) then return ab, false, nil end
	local hidx = Entity.GetIndex(hero)
	local tc = os.clock()
	if invoker_mem.ab_cache_h ~= hidx or tc >= invoker_mem.ab_cache_t then
		local map = {}
		for i = 0, 23 do
			local a = NPC.GetAbilityByIndex(hero, i)
			if inv_valid_ab(a) then
				local c = inv_canon(Ability.GetName(a))
				if c and INVOKER_SPELLS[c] then map[c] = a end
			end
		end
		-- Also scan Abilities.GetAll() owned by hero in case Dark Carnival _dc spells live outside NPC.GetAbilityByIndex(0..23)
		if Abilities and Abilities.GetAll then
			local ok_all, all_abs = pcall(Abilities.GetAll)
			if ok_all and type(all_abs) == "table" then
				for i = 1, #all_abs do
					local a = all_abs[i]
					if a and Entity.GetOwner(a) == hero and inv_valid_ab(a) then
						local c = inv_canon(inv_ab_name(a))
						if c and INVOKER_SPELLS[c] and not map[c] then
							map[c] = a
						end
					end
				end
			end
		end
		invoker_mem.ab_cache, invoker_mem.ab_cache_t, invoker_mem.ab_cache_h = map, tc + 1.5, hidx
	end
	local cached = invoker_mem.ab_cache and invoker_mem.ab_cache[canon] or nil
	if inv_valid_ab(cached) then return cached, false, nil end
	return nil, false, nil
end

-- Miracle-style live cooldown memory: reads engine CD when valid and syncs local cd_until tracker
local function inv_spell_cd(canon, ab, t)
	if ab and inv_valid_ab(ab) then
		local ok, cd = pcall(Ability.GetCooldown, ab)
		if ok and type(cd) == "number" then
			if cd > 0.15 then
				invoker_mem.cd_until[canon] = t + cd
			elseif cd <= 0.05 and t - (invoker_mem.cast_at[canon] or -99) > 1.0 then
				invoker_mem.cd_until[canon] = 0
			end
			return cd
		end
	end
	return math.max(0, (invoker_mem.cd_until[canon] or 0) - t)
end

local function inv_spell_allowed(canon, allow_fn)
	if allow_fn then
		if allow_fn(canon) == false then return false end
		return true
	end
	local ok1, v1 = pcall(Config.ReadInt, "dc_combo", "spell:" .. canon, 1)
	if ok1 and v1 == 0 then return false end
	local ok2, v2 = pcall(Config.ReadInt, "dc_combo", "spell:" .. canon .. "_dc", 1)
	if ok2 and v2 == 0 then return false end
	return true
end

local function inv_is_invis(hero)
	return NPC.HasModifier(hero, "modifier_invoker_ghost_walk_self")
		or NPC.HasState(hero, Enum.ModifierState.MODIFIER_STATE_INVISIBLE)
end

local function inv_has_quas_scepter(hero, iw_ab)
	if not hero or not NPC.HasScepter(hero) then return false end
	if iw_ab then
		local vcr = Ability.GetLevelSpecialValueFor(iw_ab, "vector_cast_range", 1) or 0
		if vcr > 0 then return true end
		local ok_b, beh = pcall(Ability.GetBehavior, iw_ab, false)
		local vb = Enum and Enum.AbilityBehavior and Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_VECTOR_TARGETING
		if ok_b and type(beh) == "number" and type(vb) == "number" and vb > 0 and has(beh, vb) then
			return true
		end
	end
	return false
end

local function inv_has_cataclysm(hero, ss_ab)
	if not hero or not NPC.HasScepter(hero) or not ss_ab then return false end
	if (Ability.GetLevelSpecialValueFor(ss_ab, "cataclysm_count", 1) or 0) > 0 then return true end
	local beh = Ability.GetBehavior(ss_ab, false) or Ability.GetBehavior(ss_ab) or 0
	return has(beh, B_UNIT)
end

local function inv_hero_forward(hero)
	local ok, rot = pcall(Entity.GetRotation, hero)
	if ok and rot and rot.GetForward then
		local ok_f, fwd = pcall(rot.GetForward, rot)
		if ok_f and fwd then
			local len = math.sqrt(fwd.x * fwd.x + fwd.y * fwd.y)
			if len > 0.001 then return fwd.x / len, fwd.y / len end
		end
	end
	return nil, nil
end

local function inv_clamp_pos(hx, hy, tx, ty, max_r, z)
	local dx, dy = tx - hx, ty - hy
	local d = math.sqrt(dx * dx + dy * dy)
	if max_r > 0 and d > max_r and d > 1 then
		return Vector(hx + dx / d * max_r, hy + dy / d * max_r, z)
	end
	return Vector(tx, ty, z)
end

local function inv_count_forged(hero)
	local team = Entity.GetTeamNum(hero)
	local list = {}
	for _, npc in ipairs(fight.world()) do
		if npc ~= hero and Entity.IsAlive(npc) and Entity.GetTeamNum(npc) == team then
			local nm = (NPC.GetUnitName(npc) or ""):lower()
			if nm:find("forged_spirit", 1, true) then
				list[#list + 1] = npc
			end
		end
	end
	return list
end

local function inv_micro_forges(hero, ctx, t)
	if not ctx.focus or t < (invoker_mem.forge_micro_at or 0) then return end
	invoker_mem.forge_micro_at = t + 0.55
	local forges = inv_count_forged(hero)
	if #forges == 0 then return end
	local player = ctx.player or Players.GetLocal()
	if not player then return end
	local tgt = ctx.focus.npc
	for i = 1, #forges do
		local f = forges[i]
		if not NPC.IsAttacking(f) then
			pcall(Player.AttackTarget, player, f, tgt, false, false, true, ctx.tag)
		end
	end
end

-- Check whether a canonical Invoker spell has a valid, high-value cast right now, and optionally execute it.
local function inv_eval_cast(hero, canon, ab, ctx, do_cast)
	local t = GameRules.GetGameTime()
	local hx, hy = origin(hero)
	local hz = Entity.GetAbsOrigin(hero).z
	local units = ctx.units or {}
	local bonus = NPC.GetCastRangeBonus(hero) or 0
	local push = ctx.push == true

	if canon == "invoker_ghost_walk" then
		if inv_is_invis(hero) then return false, 0 end
		local near = fight.nearest(hx, hy, units)
		if (ctx.hp or 1) > 0.30 or not near or dist(hx, hy, near.x, near.y) > 580 then return false, 0 end
		if do_cast and ab then
			Ability.CastNoTarget(ab, false, push, true, ctx.tag)
			mark(ab)
			inv_record_cast(canon, ab, t)
			invoker_mem.wex_burst_until = t + 0.95
			return true, 0.05
		end
		return true, 1000
	end

	if #units == 0 then return false, 0 end
	local near = fight.nearest(hx, hy, units)
	local near_d = near and dist(hx, hy, near.x, near.y) or 9999

	if canon == "invoker_forge_spirit" then
		if near_d > 1600 then return false, 0 end
		local forges = inv_count_forged(hero)
		local _, lv = inv_orb_info(hero)
		local cap = (lv.Q >= 4 and lv.E >= 4) and 2 or 1
		if #forges >= cap then return false, 0 end
		if do_cast and ab then
			Ability.CastNoTarget(ab, false, push, true, ctx.tag)
			mark(ab)
			inv_record_cast(canon, ab, t)
			return true, 0.05
		end
		return true, (#forges == 0 and 92 or 66)
	elseif canon == "invoker_alacrity" then
		if near_d > 1600 then return false, 0 end
		local tgt = nil
		if not NPC.HasModifier(hero, "modifier_invoker_alacrity") then
			tgt = hero
		else
			-- Already have Alacrity on self -> buff the nearest living ally hero in range!
			local team = Entity.GetTeamNum(hero)
			local ok_a, allies = pcall(Heroes.InRadius, Vector(hx, hy, hz), 650 + bonus, team, Enum.TeamType.TEAM_FRIEND, true, true)
			if ok_a and type(allies) == "table" then
				for i = 1, #allies do
					local a = allies[i]
					if a ~= hero and Entity.IsAlive(a) and not NPC.IsIllusion(a) and not NPC.HasModifier(a, "modifier_invoker_alacrity") then
						tgt = a; break
					end
				end
			end
		end
		if not tgt then return false, 0 end
		if do_cast and ab then
			Ability.CastTarget(ab, tgt, false, push, true, ctx.tag)
			mark(ab)
			inv_record_cast(canon, ab, t)
			return true, 0.05
		end
		return true, (tgt == hero and 94 or 74)
	elseif canon == "invoker_chaos_meteor" then
		local range = math.max(ab and Ability.GetCastRange(ab) or 700, 700) + bonus
		local x, y, score, hits = fight.best_line(hx, hy, units, 275, math.min(range + 500, 1250), 300, 1.15, ctx.focus)
		if not x or hits <= 0 then
			x, y, score, hits = fight.best_circle(hx, hy, units, 275, range, 1.15, ctx.focus)
		end
		if not x or hits <= 0 then return false, 0 end
		if hits < 2 and score < 2.0 and not ctx.big and (ctx.mana or 1) < 0.25 then return false, 0 end
		if do_cast and ab then
			local cp = inv_clamp_pos(hx, hy, x, y, math.max(300, range - 25), hz)
			Ability.CastPosition(ab, cp, false, push, true, ctx.tag)
			mark(ab)
			inv_record_cast(canon, ab, t)
			invoker_mem.meteor_at = t
			return true, 0.05
		end
		local prio = 88 + math.min(18, hits * 3) + ((t - (invoker_mem.tornado_at or -99) <= 2.3) and 14 or 0)
		return true, prio
	elseif canon == "invoker_deafening_blast" then
		local range = math.max(ab and Ability.GetCastRange(ab) or 1000, 950) + bonus
		local x, y, score, hits = fight.best_line(hx, hy, units, 250, math.min(range, 1100), 1100, 0.15, ctx.focus)
		if not x or hits <= 0 then return false, 0 end
		local post_meteor = (t - (invoker_mem.meteor_at or -99)) <= 2.4
		local close_n = 0
		for i = 1, #units do
			if dist(hx, hy, units[i].x, units[i].y) <= 460 then close_n = close_n + 1 end
		end
		local peel = close_n >= 2 or ((ctx.hp or 1) < 0.55 and close_n >= 1)
		if not post_meteor and not peel and hits < 2 and score < 2.0 and not ctx.big and (ctx.mana or 1) < 0.25 then return false, 0 end
		if do_cast and ab then
			local cp = inv_clamp_pos(hx, hy, x, y, math.max(300, range - 25), hz)
			Ability.CastPosition(ab, cp, false, push, true, ctx.tag)
			mark(ab)
			inv_record_cast(canon, ab, t)
			return true, 0.05
		end
		local prio = post_meteor and 112 or (peel and 85 or (70 + math.min(14, hits * 2)))
		return true, prio
	elseif canon == "invoker_emp" then
		local ok_r, cr = false, 0
		if ab then ok_r, cr = pcall(Ability.GetCastRange, ab) end
		local range = math.max((ok_r and cr) or 950, 950) + bonus
		local x, y, score, hits = fight.best_circle(hx, hy, units, 600, range, 1.35, ctx.focus)
		if not x or hits <= 0 then return false, 0 end
		local post_torn = (t - (invoker_mem.tornado_at or -99)) <= 2.2
		if not post_torn and hits < 2 and score < 2.2 and (ctx.mana or 1) > 0.72 and not ctx.big then return false, 0 end
		if do_cast and ab then
			local cp = inv_clamp_pos(hx, hy, x, y, math.max(400, range - 20), hz)
			if inv_safe_cast_pos(hero, ab, cp, push, ctx.tag) then
				pcall(mark, ab)
				inv_record_cast(canon, ab, t)
				return true, 0.05
			end
			invoker_mem.cast_broken[canon] = true
			return false, 0
		end
		local prio = post_torn and 98 or (74 + math.min(16, hits * 2) + ((ctx.mana or 1) < 0.55 and 12 or 0))
		return true, prio
	elseif canon == "invoker_tornado" then
		-- Smart Tornado Gate: don't lift enemies off our active rolling Meteor unless emergency peel!
		local meteor_hot = (t - (invoker_mem.meteor_at or -99)) < 2.2
		if meteor_hot and (ctx.hp or 1) > 0.38 then return false, 0 end
		local ok_r, cr = false, 0
		if ab then ok_r, cr = pcall(Ability.GetCastRange, ab) end
		local range = math.max((ok_r and cr) or 1400, 1200) + bonus
		local eff_len = math.min(2000, range)
		local x, y, score, hits = fight.best_line(hx, hy, units, 200, eff_len, 1000, 0.15, ctx.focus)
		if not x or (hits < 2 and score < 2.2 and not ctx.big and (ctx.hp or 1) > 0.45) then return false, 0 end
		if do_cast and ab then
			local cp = inv_clamp_pos(hx, hy, x, y, math.max(400, eff_len - 80), hz)
			if inv_safe_cast_pos(hero, ab, cp, push, ctx.tag) then
				pcall(mark, ab)
				inv_record_cast(canon, ab, t)
				invoker_mem.tornado_at = t
				return true, 0.05
			end
			invoker_mem.cast_broken[canon] = true
			return false, 0
		end
		local prio = ((ctx.hp or 1) < 0.45 and near_d < 420) and 92 or (72 + math.min(14, hits * 2))
		return true, prio
	elseif canon == "invoker_sun_strike" then
		local is_cata = ab and inv_has_cataclysm(hero, ab) and (ctx.heroes or 0) >= 1
		if is_cata then
			if do_cast and ab then
				Ability.CastTarget(ab, hero, false, push, true, ctx.tag)
				mark(ab)
				inv_record_cast(canon, ab, t)
				return true, 0.05
			end
			return true, 96
		end
		-- Ground Sun Strike: prefer stunned/slowed/boss/stationary high-HP target or densest cluster
		local best_u, best_sc = nil, -1
		for i = 1, #units do
			local u = units[i]
			local spd = math.sqrt((u.vx or 0) ^ 2 + (u.vy or 0) ^ 2)
			local sc = u.weight + (u.big and 3 or 0) + (spd < 85 and 2.2 or 0)
			if disabled(u.npc) or NPC.HasModifier(u.npc, "modifier_invoker_tornado") or NPC.HasModifier(u.npc, "modifier_invoker_ice_wall_slow_debuff") then
				sc = sc + 4.5
			end
			if sc > best_sc then best_sc, best_u = sc, u end
		end
		local x, y, score, hits = fight.best_circle(hx, hy, units, 180, 2000, 1.35, best_u or ctx.focus)
		if not x or hits <= 0 then return false, 0 end
		if not ctx.big and hits < 2 and score < 1.8 and (ctx.mana or 1) < 0.45 then return false, 0 end
		if do_cast and ab then
			if inv_safe_cast_pos(hero, ab, Vector(x, y, hz), push, ctx.tag) then
				pcall(mark, ab)
				inv_record_cast(canon, ab, t)
				return true, 0.05
			end
			invoker_mem.cast_broken[canon] = true
			return false, 0
		end
		local post_torn = (t - (invoker_mem.tornado_at or -99)) <= 2.3
		return true, (post_torn and 88 or (68 + (ctx.big and 10 or 0)))
	elseif canon == "invoker_ice_wall" then
		if ab and inv_has_quas_scepter(hero, ab) then
			local vcr = math.max(Ability.GetLevelSpecialValueFor(ab, "vector_cast_range", 1) or 900, 700) + bonus
			local x, y, score, hits = fight.best_circle(hx, hy, units, 260, vcr, 0.25, ctx.focus)
			if not x or (hits < 2 and score < 2.5 and not ctx.big) then return false, 0 end
			if do_cast then
				local player = ctx.player or Players.GetLocal()
				if not player then return false, 0 end
				local sp = inv_clamp_pos(hx, hy, x, y, vcr - 30, hz)
				local dx, dy = sp.x - hx, sp.y - hy
				local dl = math.sqrt(dx * dx + dy * dy)
				if dl < 1 then dx, dy, dl = 1, 0, 1 end
				local ep = Vector(sp.x + dx / dl * 550, sp.y + dy / dl * 550, hz)
				Player.PrepareUnitOrders(player, Enum.UnitOrder.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION, nil, ep, ab,
					Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, hero, false, false, push, true, ctx.tag)
				Player.PrepareUnitOrders(player, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION, nil, sp, ab,
					Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, hero, false, false, push, true, ctx.tag)
				mark(ab)
				inv_record_cast(canon, ab, t)
				return true, 0.05
			end
			return true, 76
		end
		-- Classic NO_TARGET Ice Wall (spawns ~200u in front of Invoker, perpendicular to facing)
		local close_n, cx, cy, tw = 0, 0, 0, 0
		for i = 1, #units do
			local u = units[i]
			local d = dist(hx, hy, u.x, u.y)
			if d <= 520 then
				close_n = close_n + 1
				cx, cy = cx + u.x * u.weight, cy + u.y * u.weight
				tw = tw + u.weight
			end
		end
		if close_n == 0 then return false, 0 end
		cx, cy = cx / math.max(0.01, tw), cy / math.max(0.01, tw)
		if not do_cast then
			return true, (84 + math.min(18, close_n * 3))
		end
		if not ab then return false, 0 end
		local fx, fy = inv_hero_forward(hero)
		local dx, dy = cx - hx, cy - hy
		local dl = math.sqrt(dx * dx + dy * dy)
		local facing_ok = true
		if fx and dl > 10 then
			facing_ok = (fx * (dx / dl) + fy * (dy / dl)) >= 0.45
		end
		if not facing_ok and not ctx.kiting and t >= (invoker_mem.wall_turn_until or 0) then
			-- Micro-step 55u toward cluster to face it before slamming Ice Wall on the next tick
			local player = ctx.player or Players.GetLocal()
			if player then
				local step_p = Vector(hx + dx / dl * 55, hy + dy / dl * 55, hz)
				Player.PrepareUnitOrders(player, Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, step_p, nil,
					Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, hero, false, false, push, true, ctx.tag)
				invoker_mem.wall_turn_until = t + 0.16
				return true, 0.09
			end
		end
		Ability.CastNoTarget(ab, false, push, true, ctx.tag)
		mark(ab)
		inv_record_cast(canon, ab, t)
		return true, 0.05
	elseif canon == "invoker_cold_snap" then
		local ok_r, cr = false, 0
		if ab then ok_r, cr = pcall(Ability.GetCastRange, ab) end
		local range = math.max((ok_r and cr) or 1000, 950) + bonus
		local u = fight.best_unit(hx, hy, units, range, 0, ctx.focus, true)
		if not u or (not u.big and not u.hero and u.hp < attack_damage(hero) * 1.2) then return false, 0 end
		if do_cast and ab then
			if inv_safe_cast_target(hero, ab, u.npc, push, ctx.tag) then
				pcall(mark, ab)
				inv_record_cast(canon, ab, t)
				return true, 0.05
			end
			invoker_mem.cast_broken[canon] = true
			return false, 0
		end
		return true, ((u.big or u.hero) and 90 or 76)
	end
	return false, 0
end

-- Auto-Orbs: triple Exort on attack, triple Quas on low HP, triple Wex when running or after Ghost Walk
function fight.invoker_auto_orbs(hero, tag, push)
	if not hero or not Entity.IsAlive(hero) then return false end
	local hname = (NPC.GetUnitName(hero) or ""):lower()
	if not hname:find("invoker", 1, true) then return false end
	if invoker_mem.want or __hero_channel_like(hero) or NPC.HasState(hero, SILENCED) then return false end
	local t = GameRules.GetGameTime()
	if t - (invoker_mem.last_invoke_ok or -99) < 0.45 then return false end
	local orbs, lv = inv_orb_info(hero)
	-- Miracle-style pre-invoke: whenever D or F is empty OR on cooldown (>2s), load the best ready spell!
	local d_c, f_c, d_ab, f_ab = inv_slots(hero)
	local d_need = (not d_c) or d_c:find("empty", 1, true) ~= nil or (d_ab and inv_spell_cd(d_c, d_ab, t) > 2.0)
	local f_need = (not f_c) or f_c:find("empty", 1, true) ~= nil or (f_ab and inv_spell_cd(f_c, f_ab, t) > 2.0)
	if (d_need or f_need) and not inv_is_invis(hero) then
		local invoke_ab = inv_get_invoke(hero)
		if invoke_ab then
			local ok_cd, icd = pcall(Ability.GetCooldown, invoke_ab)
			local ok_ca, ica = pcall(Ability.IsCastable, invoke_ab, NPC.GetMana(hero) or 0)
			if ok_cd and (icd or 0) <= 0.05 and ok_ca and ica and not Ability.IsHidden(invoke_ab) then
				local PRE_ORDER = { "invoker_chaos_meteor", "invoker_deafening_blast", "invoker_alacrity", "invoker_forge_spirit", "invoker_ice_wall", "invoker_cold_snap", "invoker_tornado", "invoker_emp", "invoker_sun_strike" }
				for i = 1, #PRE_ORDER do
					local cand = PRE_ORDER[i]
					local cand_ab = inv_find_ability(hero, cand)
					if cand ~= d_c and cand ~= f_c and cand_ab and not invoker_mem.cast_broken[cand]
						and inv_spell_cd(cand, cand_ab, t) <= 0.15
						and t >= (invoker_mem.fail_until[cand] or 0)
						and inv_recipe_learned(INVOKER_SPELLS[cand], lv) and inv_spell_allowed(cand, nil) then
						local cur = invoker_bar(hero)
						invoker_mem.want = cand
						invoker_mem.presses = invoker_minimal_orbs(cur, INVOKER_SPELLS[cand])
						invoker_mem.idx = 1
						invoker_mem.invoked_at = nil
						invoker_mem.orbs_done_at = nil
						invoker_mem.retries = 0
						invoker_mem.pending_since = t
						invoker_mem.next_at = t
						fight.invoker_fast_tick(hero, tag, false)
						return true
					end
				end
			end
		end
	end
	if t - (invoker_mem.last_orb_at or -99) < 0.07 then return false end
	local desired
	local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
	if t < (invoker_mem.wex_burst_until or 0) and lv.W > 0 then
		desired = "W"
	elseif inv_is_invis(hero) then
		if lv.W > 0 then desired = "W" end
	elseif NPC.IsAttacking(hero) and lv.E > 0 then
		desired = "E"
	elseif hp < 0.65 and lv.Q > 0 then
		desired = "Q"
	elseif NPC.IsRunning(hero) and lv.W > 0 then
		desired = "W"
	elseif lv.E > 0 then
		desired = "E"
	elseif lv.W > 0 then
		desired = "W"
	elseif lv.Q > 0 then
		desired = "Q"
	end
	if not desired or not orbs[desired] then return false end
	local cur = invoker_bar(hero)
	local same = 0
	for i = 1, #cur do if cur[i] == desired then same = same + 1 end end
	if same >= 3 then return false end
	if Ability.IsCastable(orbs[desired], NPC.GetMana(hero)) then
		Ability.CastNoTarget(orbs[desired], false, false, true, tag or "dc_inv_orb")
		invoker_mem.last_orb_at = t
		return true
	end
	return false
end

-- High-frequency tick (called before 0.1s think throttle in selfplay & every tick in combo)
-- so minimal-orb bursts + Invoke finish in ~100-160ms instead of 1.5s!
function fight.invoker_fast_tick(hero, tag, push)
	if not hero or not Entity.IsAlive(hero) then return false end
	local hname = (NPC.GetUnitName(hero) or ""):lower()
	if not hname:find("invoker", 1, true) then return false end
	local t = GameRules.GetGameTime()
	local hidx = Entity.GetIndex(hero)
	if invoker_mem.last_seen > t + 30 or invoker_mem.hero ~= hidx then
		inv_reset_mem(hidx)
	end
	invoker_mem.last_seen = t
	local want = invoker_mem.want
	if not want then return false end
	local function fail_want(reason)
		local d_c, f_c = inv_slots(hero)
		local iab = inv_get_invoke(hero)
		local inm = iab and Ability.GetName(iab) or "nil"
		local ok_cd, icd = false, -1
		local ok_ca, ica = false, false
		if iab then
			ok_cd, icd = pcall(Ability.GetCooldown, iab)
			ok_ca, ica = pcall(Ability.IsCastable, iab, NPC.GetMana(hero) or 0)
		end
		local bar_s = table.concat(invoker_bar(hero), "")
		log("invoker invoke FAIL:", want:gsub("^invoker_", ""), "why=" .. tostring(reason),
			"d=" .. tostring(d_c), "f=" .. tostring(f_c), "inv=" .. tostring(inm),
			"cd=" .. string.format("%.1f", ok_cd and (icd or 0) or -1), "cast=" .. tostring(ok_ca and ica), "bar=" .. bar_s)
		-- If Invoke went on CD (>0.5s) yet slot D is nil, Umbrella's C++ hides this custom _dc ability -> skip it for the match
		if reason == "slot_timeout" and ok_cd and (icd or 0) > 0.5 and d_c == nil then
			invoker_mem.cast_broken[want] = true
		end
		invoker_mem.fail_until[want] = t + 6.0
		invoker_mem.want, invoker_mem.presses, invoker_mem.idx, invoker_mem.invoked_at, invoker_mem.orbs_done_at = nil, nil, 1, nil, nil
		invoker_mem.retries = 0
		return false
	end
	if NPC.HasState(hero, SILENCED) or NPC.IsStunned(hero) or NPC.HasState(hero, HEXED) then
		invoker_mem.want = nil
		return false
	end
	local d_c, f_c = inv_slots(hero)
	if d_c == want or f_c == want then
		invoker_mem.want, invoker_mem.presses, invoker_mem.idx, invoker_mem.invoked_at, invoker_mem.orbs_done_at = nil, nil, 1, nil, nil
		invoker_mem.retries = 0
		invoker_mem.fail_until[want] = nil
		invoker_mem.last_invoke_ok = t
		return false
	end
	if t - (invoker_mem.pending_since or 0) > 1.45 then
		return fail_want("deadline")
	end
	if t < (invoker_mem.next_at or 0) then return true end
	local orbs, lv = inv_orb_info(hero)
	local recipe = INVOKER_SPELLS[want]
	if not recipe or not inv_recipe_learned(recipe, lv) then
		invoker_mem.want = nil
		return false
	end
	local lat = inv_latency()
	if not invoker_mem.invoked_at then
		if invoker_mem.presses and invoker_mem.idx <= #invoker_mem.presses then
			local letter = invoker_mem.presses[invoker_mem.idx]
			local orb = orbs[letter]
			if orb and Ability.IsCastable(orb, NPC.GetMana(hero)) then
				-- Orbs ALWAYS use push=false (like invoker_pro.txt) so Dodger / built-in scripts never block them
				Ability.CastNoTarget(orb, false, false, true, tag or "dc_inv_orb")
				invoker_mem.last_orb_at = t
				local is_last = (invoker_mem.idx == #invoker_mem.presses)
				local same_next = (not is_last) and (invoker_mem.presses[invoker_mem.idx + 1] == letter)
				invoker_mem.idx = invoker_mem.idx + 1
				invoker_mem.next_at = t + (is_last and 0.025 or (same_next and 0.036 or 0.018))
			else
				invoker_mem.next_at = t + 0.04
			end
			return true
		end
		if not invoker_bar_matches(invoker_bar(hero), recipe) then
			if not invoker_mem.orbs_done_at then
				invoker_mem.orbs_done_at = t
			end
			if t < invoker_mem.orbs_done_at + math.max(0.085, lat + 0.055) then
				return true
			end
			if (invoker_mem.retries or 0) < 2 then
				invoker_mem.retries = (invoker_mem.retries or 0) + 1
				invoker_mem.presses = invoker_presses_full(recipe)
				invoker_mem.idx = 1
				invoker_mem.orbs_done_at = nil
				invoker_mem.next_at = t
				return true
			end
			return fail_want("bar_mismatch")
		end
		local invoke_ab = inv_get_invoke(hero)
		local ok_cd, icd = false, 99
		local ok_ca, ica = false, false
		if invoke_ab then
			ok_cd, icd = pcall(Ability.GetCooldown, invoke_ab)
			ok_ca, ica = pcall(Ability.IsCastable, invoke_ab, NPC.GetMana(hero) or 0)
		end
		if not invoke_ab or not ok_cd or (icd or 0) > 0.05 or not (ok_ca and ica) then
			return fail_want("inv_uncastable")
		end
		-- Invoke ALWAYS uses push=false (like invoker_pro.txt) so Dodger / built-in scripts never block it
		Ability.CastNoTarget(invoke_ab, false, false, true, tag or "dc_inv")
		mark(invoke_ab)
		invoker_mem.invoked_at = t
		invoker_mem.next_at = t + math.max(0.08, lat + 0.05)
		return true
	end
	if t >= invoker_mem.invoked_at + math.max(0.32, lat * 2.5 + 0.18) then
		return fail_want("slot_timeout")
	end
	return true
end

-- Main Invoker combat decision brain. Returns:
--   "cast", cast_point   -> directly cast a spell this tick
--   "invoke", 0.03       -> orb/invoke sequence active in flight
--   false                -> nothing to invoke/cast (caller can attack / use items)
function fight.invoker_step(hero, ctx, allow_fn)
	local hname = (NPC.GetUnitName(hero) or ""):lower()
	if not hname:find("invoker", 1, true) then return false end
	if NPC.HasState(hero, SILENCED) or NPC.IsStunned(hero) or NPC.HasState(hero, HEXED) then return false end
	local t = GameRules.GetGameTime()
	local hidx = Entity.GetIndex(hero)
	if invoker_mem.last_seen > t + 30 or invoker_mem.hero ~= hidx then
		inv_reset_mem(hidx)
	end
	invoker_mem.last_seen = t

	-- Advance any in-flight invoke first
	if invoker_mem.want then
		if fight.invoker_fast_tick(hero, ctx.tag, ctx.push) then
			return "invoke", 0.03
		end
	end

	-- Micro idle Forged Spirits onto our focus
	if not ctx.dodge_only then
		inv_micro_forges(hero, ctx, t)
	end

	local _, lv = inv_orb_info(hero)
	local invoke_ab = inv_get_invoke(hero)
	local mana = NPC.GetMana(hero) or 0
	local inv_ready = false
	local inv_mana = 0
	if invoke_ab then
		local ok_cd, icd = pcall(Ability.GetCooldown, invoke_ab)
		local ok_mc, imc = pcall(Ability.GetManaCost, invoke_ab)
		local ok_ca, ica = pcall(Ability.IsCastable, invoke_ab, mana)
		inv_ready = ok_cd and (icd or 0) <= 0.05 and ok_ca and ica and not Ability.IsHidden(invoke_ab)
		inv_mana = (ok_mc and imc) or 0
	end

	local candidates = ctx.dodge_only and { "invoker_ghost_walk" } or fight.INVOKER_ALL_SPELLS
	local best_canon, best_ab, best_in_slot, best_score = nil, nil, false, -1

	for i = 1, #candidates do
		local canon = candidates[i]
		local recipe = INVOKER_SPELLS[canon]
		if recipe and not invoker_mem.cast_broken[canon] and inv_recipe_learned(recipe, lv) and inv_spell_allowed(canon, allow_fn) then
			if t - (invoker_mem.cast_at[canon] or -99) >= 0.45 then
				local ab, in_slot = inv_find_ability(hero, canon)
				local can_use = false
				if in_slot and ab then
					local ok_r, rdy = pcall(ready, hero, ab)
					if ok_r then
						can_use = rdy == true
					else
						can_use = t >= (invoker_mem.cd_until[canon] or 0) and mana >= 100
					end
				elseif inv_ready and t >= (invoker_mem.fail_until[canon] or 0) then
					if ab then
						local cd = inv_spell_cd(canon, ab, t)
						local ok_mc, mc = pcall(Ability.GetManaCost, ab)
						can_use = cd <= 0.15 and mana >= (((ok_mc and mc) or 0) + inv_mana)
					else
						-- Ability is nil in Umbrella's ability tables (hidden _dc Lua ability) -> cannot be cast via API
						can_use = false
					end
				end
				if can_use then
					local ok_eval, sc = inv_eval_cast(hero, canon, ab, ctx, false)
					if ok_eval and sc > 0 then
						-- Strongly prefer firing a ready spell already in D/F before invoking a new one!
						local total = sc + (in_slot and 38 or 0)
						if total > best_score then
							best_canon, best_ab, best_in_slot, best_score = canon, ab, in_slot, total
						end
					end
				end
			end
		end
	end

	if not best_canon then
		if not ctx.dodge_only then
			fight.invoker_auto_orbs(hero, ctx.tag, ctx.push)
		end
		return false
	end

	if best_in_slot and best_ab then
		local fired, cp = inv_eval_cast(hero, best_canon, best_ab, ctx, true)
		if fired then
			log("invoker cast:", best_canon:gsub("^invoker_", ""))
			return "cast", cp or 0.05
		end
		return false
	end

	-- Not currently in D/F -> queue minimal-orb burst invoke and fire first orb immediately!
	local recipe = INVOKER_SPELLS[best_canon]
	local cur = invoker_bar(hero)
	local presses = invoker_minimal_orbs(cur, recipe)
	invoker_mem.want = best_canon
	invoker_mem.presses = presses
	invoker_mem.idx = 1
	invoker_mem.invoked_at = nil
	invoker_mem.orbs_done_at = nil
	invoker_mem.retries = 0
	invoker_mem.pending_since = t
	invoker_mem.next_at = t
	log("invoker invoke:", best_canon:gsub("^invoker_", ""), "orbs=" .. tostring(#presses))
	fight.invoker_fast_tick(hero, ctx.tag, ctx.push)
	return "invoke", 0.03
end

-- Auto-select Invoker's Aghanim's Scepter (and Shard) upgrade ability once purchased (Dota 7.40+/7.41+):
-- reads C_DOTA_BaseNPC::m_nScepterUpgradeID / m_nShardUpgradeID and sends CDOTAClientMsg_ChooseAghanimUpgrade
-- (with Panorama DOTAAghanimUpgradePicker fallback). Picks ID 2 (Tornado Twisters for Scepter, EMP Pull for Shard).
function fight.invoker_pick_aghanim(hero)
	if not hero or not Entity.IsAlive(hero) then return false end
	local hname = (NPC.GetUnitName(hero) or ""):lower()
	if not hname:find("invoker", 1, true) then return false end
	local t = GameRules.GetGameTime()
	local hidx = Entity.GetIndex(hero)
	if invoker_mem.hero ~= hidx or invoker_mem.last_seen > t + 30 then
		inv_reset_mem(hidx)
	end
	invoker_mem.last_seen = t

	local function send_choice(is_scepter, want_id, attempt)
		local s_bool = is_scepter and "true" or "false"
		if attempt % 3 == 1 and NetChannel and NetChannel.SendNetMessage then
			local payload = string.format('{"aghanim_id":%d,"scepter":%s,"target_entindex":%d}', want_id, s_bool, hidx)
			local ok = pcall(NetChannel.SendNetMessage, "CDOTAClientMsg_ChooseAghanimUpgrade", payload)
			if ok then
				log("invoker: sent ChooseAghanimUpgrade", is_scepter and "scepter" or "shard", "id=" .. tostring(want_id), "ent=" .. tostring(hidx))
				return true
			end
		elseif attempt % 3 == 2 and NetChannel and NetChannel.SendNetMessage then
			local payload = string.format('{"aghanim_id":%d,"scepter":%s}', want_id, s_bool)
			local ok = pcall(NetChannel.SendNetMessage, "CDOTAClientMsg_ChooseAghanimUpgrade", payload)
			if ok then
				log("invoker: sent ChooseAghanimUpgrade (default ent)", is_scepter and "scepter" or "shard", "id=" .. tostring(want_id))
				return true
			end
		end
		if Panorama and Panorama.GetPanelByName and Engine and Engine.RunScript then
			local ok_h, hud = pcall(Panorama.GetPanelByName, "DotaHud", false)
			if ok_h and hud then
				local js = string.format([[
(function(){
	var hud = $.GetContextPanel();
	while (hud && hud.GetParent && hud.GetParent()) hud = hud.GetParent();
	if (!hud) return;
	function findByType(p, t, d) {
		if (!p || (d || 0) > 12) return null;
		if (p.paneltype === t) return p;
		var n = p.GetChildCount ? p.GetChildCount() : 0;
		for (var i = 0; i < n; i++) {
			var r = findByType(p.GetChild(i), t, (d || 0) + 1);
			if (r) return r;
		}
		return null;
	}
	var picker = findByType(hud, "DOTAAghanimUpgradePicker");
	if (!picker) return;
	if (!picker.BHasClass("ShowPicker")) {
		var aghs = findByType(hud, "DOTAAghsStatusDisplay");
		var btn = aghs && aghs.FindChildTraverse("%s");
		if (!btn && aghs) btn = aghs.FindChildTraverse("%s");
		if (btn) $.DispatchEvent("Activated", btn, "mouse");
		else $.DispatchEvent("DOTAAghanimShowUpgradePicker", picker, %d);
	}
	var list = picker.FindChildTraverse("UpgradeList");
	if (list && list.GetChildCount() > 0) {
		var idx = %d;
		if (idx >= list.GetChildCount()) idx = 0;
		var opt = list.GetChild(idx);
		if (opt) $.DispatchEvent("Activated", opt, "mouse");
	}
	var confirm = picker.FindChildTraverse("ConfirmButton");
	if (confirm && confirm.enabled) {
		$.DispatchEvent("Activated", confirm, "mouse");
	} else {
		$.DispatchEvent("DOTAAghanimConfirmUpgrade", picker);
	}
})();]],
					is_scepter and "AghsStatusScepterContainer" or "AghsStatusShardContainer",
					is_scepter and "ScepterContainer" or "ShardContainer",
					is_scepter and 1 or 0,
					want_id - 1
				)
				local ok_js = pcall(Engine.RunScript, js, hud)
				if ok_js then
					log("invoker: triggered DOTAAghanimUpgradePicker UI", is_scepter and "scepter" or "shard", "id=" .. tostring(want_id))
					return true
				end
			end
		end
		return false
	end

	local function ab_val_pos(ab, key)
		if not inv_valid_ab(ab) then return false end
		local ok_v, v = pcall(Ability.GetLevelSpecialValueFor, ab, key, 1)
		return ok_v and type(v) == "number" and v > 0
	end

	-- 1) Aghanim's Scepter (ID 2 = Tornado Twisters: highest AoE DPS in Dark Carnival PvE)
	if not invoker_mem.scepter_done then
		local has_scepter = NPC.HasScepter(hero)
			or NPC.GetItem(hero, "item_ultimate_scepter", true) ~= nil
			or NPC.GetItem(hero, "item_ultimate_scepter_2", true) ~= nil
			or NPC.HasModifier(hero, "modifier_item_ultimate_scepter")
			or NPC.HasModifier(hero, "modifier_item_ultimate_scepter_consumed")
		if has_scepter then
			local ok_f, uid = pcall(Entity.GetField, hero, "m_nScepterUpgradeID")
			local already = (ok_f and type(uid) == "number" and uid > 0)
			if not already then
				local torn = NPC.GetAbility(hero, "invoker_tornado_dc") or NPC.GetAbility(hero, "invoker_tornado")
				local ss = NPC.GetAbility(hero, "invoker_sun_strike_dc") or NPC.GetAbility(hero, "invoker_sun_strike")
				local iw = NPC.GetAbility(hero, "invoker_ice_wall")
				if ab_val_pos(torn, "twister_distance_interval")
					or ab_val_pos(ss, "cataclysm_count")
					or ab_val_pos(iw, "vector_cast_range") then
					already = true
				end
			end
			if already then
				invoker_mem.scepter_done = true
				if (invoker_mem.scepter_tries or 0) > 0 then
					log("invoker: scepter upgrade confirmed (id=" .. tostring(uid) .. ")")
				end
			elseif t >= (invoker_mem.scepter_next_t or 0) then
				invoker_mem.scepter_tries = (invoker_mem.scepter_tries or 0) + 1
				invoker_mem.scepter_next_t = t + (invoker_mem.scepter_tries <= 6 and 1.6 or 15.0)
				send_choice(true, 2, invoker_mem.scepter_tries)
				return true
			end
		end
	end

	-- 2) Aghanim's Shard (ID 2 = EMP Pull: groups creeps into EMP/Meteor)
	if not invoker_mem.shard_done then
		local has_shard = NPC.HasShard(hero) or NPC.HasModifier(hero, "modifier_item_aghanims_shard")
		if has_shard then
			local ok_f, uid = pcall(Entity.GetField, hero, "m_nShardUpgradeID")
			local already = (ok_f and type(uid) == "number" and uid > 0)
			if not already then
				local emp = NPC.GetAbility(hero, "invoker_emp_dc") or NPC.GetAbility(hero, "invoker_emp")
				local ss = NPC.GetAbility(hero, "invoker_sun_strike_dc") or NPC.GetAbility(hero, "invoker_sun_strike")
				if ab_val_pos(emp, "drag_speed")
					or ab_val_pos(ss, "create_forged_spirit_on_hero_damage") then
					already = true
				end
			end
			if already then
				invoker_mem.shard_done = true
				if (invoker_mem.shard_tries or 0) > 0 then
					log("invoker: shard upgrade confirmed (id=" .. tostring(uid) .. ")")
				end
			elseif t >= (invoker_mem.shard_next_t or 0) then
				invoker_mem.shard_tries = (invoker_mem.shard_tries or 0) + 1
				invoker_mem.shard_next_t = t + (invoker_mem.shard_tries <= 6 and 1.6 or 15.0)
				send_choice(false, 2, invoker_mem.shard_tries)
				return true
			end
		end
	end
	return false
end

-- KotL safety helper: if channeling regular Illuminate while swarmed at low HP or standing in danger,
-- release Illuminate early so it blasts the wave AND lets KotL dodge instead of dying mid-channel!
function fight.kotl_check_release(hero, units, tag, push, danger_fn)
	if not hero or not Entity.IsAlive(hero) then return false end
	local hname = (NPC.GetUnitName(hero) or ""):lower()
	if not hname:find("keeper_of_the_light", 1, true) then return false end
	if not NPC.IsChannellingAbility(hero) then return false end
	local rel = NPC.GetAbility(hero, "keeper_of_the_light_illuminate_end")
		or NPC.GetAbility(hero, "keeper_of_the_light_spirit_form_illuminate_end")
	if not rel or Ability.IsHidden(rel) or not ready(hero, rel) then return false end
	local hx, hy = origin(hero)
	local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
	local in_hazard = danger_fn and (danger_fn(hx, hy) or 0) > 0
	local swarmed = false
	if hp < 0.58 and units then
		for i = 1, #units do
			if dist(hx, hy, units[i].x, units[i].y) <= 270 then swarmed = true; break end
		end
	end
	if in_hazard or swarmed then
		Ability.CastNoTarget(rel, false, push == true, true, tag or "dc_kotl")
		mark(rel)
		return true
	end
	return false
end

--#region Bex & Bogg (Dark Carnival Act II hero brain)
-- Exact ability names: bex_cosmic_horrors, bex_eldritch_grasp, bex_shriek, bex_shriek_stop,
-- bex_tendril (Scepter), bex_howling_mass (Ult), bex_engorge (Ult sub-ability).
-- Combo flow: Eldritch Grasp (on self/ally with most enemies in grab radius 425..575) ->
-- Tendril (dynamic PT/UT/NT) -> Cosmic Horrors (275u cluster) -> Howling Mass (ult in 650u) ->
-- Shriek (NO_TARGET in Howling Mass, POINT outside) -> Engorge (in Howling Mass, skips solo <=20% HP).
-- Plus auto-cancel Shriek via bex_shriek_stop when no enemies remain in range, HP <= 26%, or in hazard!
local bex_mem = { last_seen = 0, engorge_spit_at = 0, shriek_t = 0, shriek_dx = 0, shriek_dy = 0, shriek_mass = false }

local function bex_is_boss(u)
	if not u then return false end
	if u.hero then return true end
	if NPC.IsBoss and NPC.IsBoss(u.npc) then return true end
	local un = u.name
	if un and (un:find("_automaton$") or un:find("cogliacci", 1, true) or un:find("_boss_", 1, true)) then
		return true
	end
	return false
end

local function bex_get_ab(hero, base)
	return NPC.GetAbility(hero, base) or NPC.GetAbility(hero, base .. "_dc")
end

local function bex_in_mass(hero)
	local eng = bex_get_ab(hero, "bex_engorge")
	if eng and (Ability.GetLevel(eng) or 0) > 0 and not Ability.IsHidden(eng) then
		return true
	end
	for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
		local mn = (Modifier.GetName(m) or ""):lower()
		if mn:find("howling", 1, true) then return true end
	end
	return false
end

local function bex_is_mad(npc)
	return NPC.HasModifier(npc, "modifier_bex_madness_mad")
		or NPC.HasModifier(npc, "modifier_bex_mad")
		or NPC.HasModifier(npc, "modifier_bex_mouth_of_madness_mad")
end

local function bex_allowed(ab, base, allow_fn)
	local nm = ab and Ability.GetName(ab) or base
	if allow_fn then
		if allow_fn(nm) == false or allow_fn(base) == false then return false end
		return true
	end
	local ok1, v1 = pcall(Config.ReadInt, "dc_combo", "spell:" .. nm, 1)
	if ok1 and v1 == 0 then return false end
	if nm ~= base then
		local ok2, v2 = pcall(Config.ReadInt, "dc_combo", "spell:" .. base, 1)
		if ok2 and v2 == 0 then return false end
	end
	return true
end

-- Auto-cancel Bex's Shriek channel if targets left range/cone, HP is critical, or standing inside a boss hazard
function fight.bex_check_shriek_stop(hero, units, tag, push, danger_fn)
	if not hero or not Entity.IsAlive(hero) then return false end
	local hname = (NPC.GetUnitName(hero) or ""):lower()
	if not hname:find("bex", 1, true) then return false end
	if not NPC.IsChannellingAbility(hero) then return false end
	local stop = bex_get_ab(hero, "bex_shriek_stop")
	if not stop or Ability.IsHidden(stop) or not ready(hero, stop) then return false end
	local hx, hy = origin(hero)
	local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
	local in_hazard = danger_fn and (danger_fn(hx, hy) or 0) > 0
	if hp <= 0.26 or in_hazard then
		Ability.CastNoTarget(stop, false, push == true, true, tag or "dc_bex")
		mark(stop)
		log("bex: shriek_stop (danger/low hp=" .. string.format("%.0f%%", hp * 100) .. ")")
		return true
	end
	local dt = GameRules.GetGameTime() - (bex_mem.shriek_t or 0)
	if dt >= 0 and dt < 0.35 then return false end
	local mass_now = bex_in_mass(hero) or bex_mem.shriek_mass
	local cnt = 0
	if units then
		if mass_now then
			for i = 1, #units do
				local u = units[i]
				if not u.immune and dist(hx, hy, u.x, u.y) <= 570 then cnt = cnt + 1 end
			end
		else
			local fdx, fdy = 0, 0
			local ok_r, rot = pcall(Entity.GetRotation, hero)
			if ok_r and rot and rot.GetForward then
				local ok_f, fwd = pcall(rot.GetForward, rot)
				if ok_f and fwd then
					local fl = math.sqrt((fwd.x or 0) * (fwd.x or 0) + (fwd.y or 0) * (fwd.y or 0))
					if fl > 0.01 then fdx, fdy = fwd.x / fl, fwd.y / fl end
				end
			end
			if fdx == 0 and fdy == 0 then
				fdx, fdy = bex_mem.shriek_dx or 0, bex_mem.shriek_dy or 0
			end
			local has_dir = (fdx ~= 0 or fdy ~= 0)
			for i = 1, #units do
				local u = units[i]
				if not u.immune then
					local rx, ry = u.x - hx, u.y - hy
					local d = math.sqrt(rx * rx + ry * ry)
					if d <= 880 then
						if not has_dir or d <= 220 then
							cnt = cnt + 1
						else
							local along = rx * fdx + ry * fdy
							local side = math.abs(rx * fdy - ry * fdx)
							if along >= -40 and along <= 880 and side <= 260 + (u.hull or 24) * 0.5 then
								cnt = cnt + 1
							end
						end
					end
				end
			end
		end
	end
	if cnt == 0 then
		Ability.CastNoTarget(stop, false, push == true, true, tag or "dc_bex")
		mark(stop)
		log("bex: shriek_stop (cnt=0 hp=" .. string.format("%.0f%%", hp * 100) .. ")")
		return true
	end
	return false
end

-- Dedicated Bex & Bogg combat step. Returns "cast", cast_point_delay OR false.
function fight.bex_step(hero, ctx, allow_fn)
	local hname = (NPC.GetUnitName(hero) or ""):lower()
	if not hname:find("bex", 1, true) then return false end
	if ctx.dodge_only or not ctx.units or #ctx.units == 0 then return false end
	if NPC.HasState(hero, SILENCED) or NPC.IsStunned(hero) or NPC.HasState(hero, HEXED) then return false end
	local t = GameRules.GetGameTime()
	if bex_mem.last_seen > t + 30 then
		bex_mem.engorge_spit_at, bex_mem.shriek_t, bex_mem.shriek_dx, bex_mem.shriek_dy, bex_mem.shriek_mass = 0, 0, 0, 0, false
	end
	bex_mem.last_seen = t

	local hx, hy = origin(hero)
	local hz = Entity.GetAbsOrigin(hero).z
	local units = ctx.units
	local bonus = NPC.GetCastRangeBonus(hero) or 0
	local push = ctx.push == true
	local mass = bex_in_mass(hero)

	local function count_in(px, py, rad)
		local n, score = 0, 0
		for i = 1, #units do
			if dist(px, py, units[i].x, units[i].y) <= rad then
				n = n + 1
				score = score + (units[i].weight or 1)
			end
		end
		return n, score
	end

	-- 1) Eldritch Grasp: anchor on self or ally surrounded by the most enemies (exact grab radius 425/475/525/575)
	local grasp = bex_get_ab(hero, "bex_eldritch_grasp")
	if grasp and bex_allowed(grasp, "bex_eldritch_grasp", allow_fn) and ready(hero, grasp) then
		local glvl = math.max(1, math.min(4, Ability.GetLevel(grasp) or 1))
		local grab_r = ({425, 475, 525, 575})[glvl] or 575
		local cr = math.max(Ability.GetCastRange(grasp) or 700, 700) + bonus
		local anchor, best_n, best_sc = hero, count_in(hx, hy, grab_r)
		local team = Entity.GetTeamNum(hero)
		local ok_r, allies = pcall(Heroes.InRadius, Vector(hx, hy, hz), cr + 25, team, Enum.TeamType.TEAM_FRIEND, true, true)
		if ok_r and type(allies) == "table" then
			for i = 1, #allies do
				local a = allies[i]
				if a ~= hero and Entity.IsAlive(a) and not NPC.IsIllusion(a) then
					local ap = Entity.GetAbsOrigin(a)
					if dist(hx, hy, ap.x, ap.y) <= cr + 25 then
						local n, sc = count_in(ap.x, ap.y, grab_r)
						if sc > best_sc then anchor, best_n, best_sc = a, n, sc end
					end
				end
			end
		end
		if best_n >= 2 or best_sc >= 2.5 or (best_n >= 1 and ctx.big) then
			Ability.CastTarget(grasp, anchor, false, push, true, ctx.tag)
			mark(grasp)
			return "cast", (Ability.GetCastPoint(grasp, true) or 0.2)
		end
	end

	-- 2) Tendril from Beyond (Aghanim's Scepter): dynamically handles POINT / UNIT / NO_TARGET
	local tendril = bex_get_ab(hero, "bex_tendril")
	if tendril and bex_allowed(tendril, "bex_tendril", allow_fn) and ready(hero, tendril) then
		local tr = math.max(Ability.GetCastRange(tendril) or 900, 900) + bonus
		local u = fight.best_unit(hx, hy, units, tr, 0, ctx.focus, true)
		if u and dist(hx, hy, u.x, u.y) <= tr + 40 then
			local b = Ability.GetBehavior(tendril, false) or Ability.GetBehavior(tendril) or 0
			if has(b, B_POINT) and not has(b, B_NO_TARGET) then
				Ability.CastPosition(tendril, Vector(u.x, u.y, u.z or hz), false, push, true, ctx.tag)
			elseif has(b, B_UNIT) and not has(b, B_NO_TARGET) then
				Ability.CastTarget(tendril, u.npc, false, push, true, ctx.tag)
			else
				Ability.CastNoTarget(tendril, false, push, true, ctx.tag)
			end
			mark(tendril)
			return "cast", (Ability.GetCastPoint(tendril, true) or 0.2)
		end
	end

	-- 3) Cosmic Horrors (275u cluster root + horror spawns)
	local horrors = bex_get_ab(hero, "bex_cosmic_horrors")
	if horrors and bex_allowed(horrors, "bex_cosmic_horrors", allow_fn) and ready(hero, horrors) then
		local hr = math.max(Ability.GetCastRange(horrors) or 800, 750) + bonus
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 275, hr, Ability.GetCastPoint(horrors, false) or 0.2, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2 or (hits >= 1 and (ctx.big or ctx.mana >= 0.35))) then
			Ability.CastPosition(horrors, Vector(x, y, hz), false, push, true, ctx.tag)
			mark(horrors)
			return "cast", (Ability.GetCastPoint(horrors, true) or 0.2)
		end
	end

	-- 4) The Howling Mass (Ultimate transformation — fires on bosses, enemy heroes, or 3+ mobs within 650u)
	if not mass then
		local ult = bex_get_ab(hero, "bex_howling_mass")
		if ult and bex_allowed(ult, "bex_howling_mass", allow_fn) and ready(hero, ult) then
			local n_ult, sc_ult = count_in(hx, hy, 650)
			if (n_ult >= 3 or (n_ult >= 1 and (ctx.heroes or 0) >= 1) or (n_ult >= 1 and sc_ult >= 3.0)) and precious_ok(ctx) then
				Ability.CastNoTarget(ult, false, push, true, ctx.tag)
				mark(ult)
				return "cast", (Ability.GetCastPoint(ult, true) or 0.2) + 0.45
			end
		end
	end

	-- 5) Shriek of Shuggoth: NO_TARGET inside Howling Mass (540u AoE), directional 4s channel POINT outside (~800u beam)
	-- Never waste Shriek on 1-2 lonely normal creeps or dying trash; require a real pack, elite+pack, or actual boss/hero IN the Shriek area.
	local shriek = bex_get_ab(hero, "bex_shriek")
	if shriek and bex_allowed(shriek, "bex_shriek", allow_fn) and ready(hero, shriek) then
		local b = Ability.GetBehavior(shriek, false) or Ability.GetBehavior(shriek) or 0
		if mass or (has(b, B_NO_TARGET) and not has(b, B_POINT)) then
			local cnt, solid, bosses, elites, max_elite_hp = 0, 0, 0, 0, 0
			for i = 1, #units do
				local u = units[i]
				if not u.immune and dist(hx, hy, u.x, u.y) <= 540 then
					local uhp = u.hp or 0
					local umax = math.max(1, Entity.GetMaxHealth(u.npc) or 1)
					local upct = uhp / umax
					local is_b = bex_is_boss(u)
					cnt = cnt + 1
					if is_b or uhp >= 220 or upct >= 0.35 then solid = solid + 1 end
					if is_b and (uhp >= 350 or upct >= 0.15) then
						bosses = bosses + 1
					elseif u.big and not is_b and (uhp >= 450 or upct >= 0.25) then
						elites = elites + 1
						if uhp > max_elite_hp then max_elite_hp = uhp end
					end
				end
			end
			local ok_mass = bosses >= 1
				or (cnt >= 3 and solid >= 2)
				or (elites >= 1 and (cnt >= 2 or max_elite_hp >= 1200))
			if ok_mass then
				bex_mem.shriek_t = t
				bex_mem.shriek_dx, bex_mem.shriek_dy = 0, 0
				bex_mem.shriek_mass = true
				Ability.CastNoTarget(shriek, false, push, true, ctx.tag)
				mark(shriek)
				return "cast", (Ability.GetCastPoint(shriek, true) or 0.2)
			end
		else
			-- Don't root ourselves in a 4s channel if HP is low or critically low while kiting
			local my_hp = ctx.hp or 1
			if my_hp > 0.28 and (my_hp > 0.36 or not ctx.kiting) then
				local sr = math.min(math.max(Ability.GetCastRange(shriek) or 800, 750) + bonus, 860)
				local eff_len = sr - 60
				local half_w = 140
				local lead = 0.35
				local max_r2 = (eff_len + 100) * (eff_len + 100)
				local pxs, pys, hws, u_solid, u_boss, u_elite, u_locked = {}, {}, {}, {}, {}, {}, {}
				local m, cx, cy = 0, 0, 0
				for i = 1, #units do
					local u = units[i]
					if not u.immune then
						local ux, uy = u.x - hx, u.y - hy
						if (ux * ux + uy * uy) <= max_r2 then
							local px = u.x + (u.vx or 0) * lead
							local py = u.y + (u.vy or 0) * lead
							local uhp = u.hp or 0
							local umax = math.max(1, Entity.GetMaxHealth(u.npc) or 1)
							local upct = uhp / umax
							local is_b = bex_is_boss(u)
							m = m + 1
							pxs[m], pys[m] = px, py
							hws[m] = half_w + (u.hull or 24) * 0.5
							u_solid[m] = is_b or uhp >= 220 or upct >= 0.35
							u_boss[m] = is_b and (uhp >= 350 or upct >= 0.15)
							u_elite[m] = (not is_b) and u.big and (uhp >= 450 or upct >= 0.25)
							u_locked[m] = disabled(u.npc) or bex_is_mad(u.npc)
							cx, cy = cx + px, cy + py
						end
					end
				end
				if m > 0 then
					-- Test each candidate enemy direction plus the pack centroid direction
					local cands = m
					if m >= 2 then
						cands = m + 1
						pxs[cands], pys[cands] = cx / m, cy / m
					end
					local best_sc, best_dx, best_dy = -1, 0, 0
					local best_hits, best_solid, best_bosses, best_elites = 0, 0, 0, 0
					local seen_bin = {}
					for i = 1, cands do
						local rdx, rdy = pxs[i] - hx, pys[i] - hy
						local d = math.sqrt(rdx * rdx + rdy * rdy)
						if d > 1 and d <= sr then
							local bin = math.floor(math.atan(rdy, rdx) * 18)
							if i == cands or not seen_bin[bin] then
								seen_bin[bin] = true
								local dx, dy = rdx / d, rdy / d
								local sc, hits, solid, bosses, elites = 0, 0, 0, 0, 0
								for j = 1, m do
									local rx, ry = pxs[j] - hx, pys[j] - hy
									local along = rx * dx + ry * dy
									if along >= 0 and along <= eff_len then
										local side = math.abs(rx * dy - ry * dx)
										local hw = hws[j]
										if side <= hw then
											hits = hits + 1
											local w = u_solid[j] and 2.0 or 0.4
											if u_solid[j] then solid = solid + 1 end
											if u_boss[j] then
												bosses = bosses + 1
												w = w + 5.0
											elseif u_elite[j] then
												elites = elites + 1
												w = w + 2.0
											end
											w = w + (1 - side / hw) * 0.45
											if along <= eff_len * 0.82 then w = w + 0.35 end
											if u_locked[j] then w = w + 0.6 end
											sc = sc + w
										end
									end
								end
								if sc > best_sc then
									best_sc, best_dx, best_dy = sc, dx, dy
									best_hits, best_solid, best_bosses, best_elites = hits, solid, bosses, elites
								end
							end
						end
					end
					local ok_beam = best_bosses >= 1
						or (best_hits >= 4 and best_solid >= 2)
						or (best_hits >= 3 and best_solid >= 3)
						or (best_elites >= 1 and best_hits >= 2 and best_solid >= 2)
					if ok_beam and best_sc > 0 then
						local aim_d = math.min(500, eff_len)
						bex_mem.shriek_t = t
						bex_mem.shriek_dx, bex_mem.shriek_dy = best_dx, best_dy
						bex_mem.shriek_mass = false
						Ability.CastPosition(shriek, Vector(hx + best_dx * aim_d, hy + best_dy * aim_d, hz), false, push, true, ctx.tag)
						mark(shriek)
						return "cast", (Ability.GetCastPoint(shriek, true) or 0.2)
					end
				end
			end
		end
	end

	-- 6) Engorge (only inside Howling Mass, 360u radius; never swallow a solo low-HP <= 20% target since it turns invulnerable!)
	if mass then
		local eng = bex_get_ab(hero, "bex_engorge")
		if eng and bex_allowed(eng, "bex_engorge", allow_fn) and ready(hero, eng) then
			local near_e = {}
			for i = 1, #units do
				if dist(hx, hy, units[i].x, units[i].y) <= 360 then
					near_e[#near_e + 1] = units[i]
				end
			end
			local ok_eat = #near_e >= 2
			if #near_e == 1 then
				local u = near_e[1]
				local uhp_pct = (u.hp or 0) / math.max(1, Entity.GetMaxHealth(u.npc) or 1)
				ok_eat = (u.hero or u.big) and uhp_pct > 0.22
			end
			if ok_eat then
				Ability.CastNoTarget(eng, false, push, true, ctx.tag)
				mark(eng)
				return "cast", (Ability.GetCastPoint(eng, true) or 0.15)
			end
		end
	end

	return false
end

fight.bex_is_mad = bex_is_mad
--#endregion

fight._reset_brains = function()
	sent = {}
	inv_reset_mem(0)
	bex_mem.last_seen, bex_mem.engorge_spit_at, bex_mem.shriek_t, bex_mem.shriek_dx, bex_mem.shriek_dy, bex_mem.shriek_mass = 0, 0, 0, 0, 0, false
	shell_mem.self_at, shell_mem.ally, shell_mem.last_seen = -99, {}, 0
end
--#endregion

-- the ultimate (or any long cooldown) is down, so Refresher gets it back
local function refresh_worth(hero)
	for i = 0, 5 do
		local ab = NPC.GetAbilityByIndex(hero, i)
		if ab and Ability.IsUltimate(ab) and Ability.GetLevel(ab) > 0 and Ability.GetCooldown(ab) > 10 then return true end
	end
	return false
end

-- Use one item from the shared table (or an auto-inferred active mode item). True when an order went out.
---@param item userdata
---@param ctx FightCtx
---@return boolean
-- Out-of-combat cleanup for drain toggles (Armlet / Berserker's Sabatons / Revenant's Brooch).
-- use_item() only ever turns them ON during a fight; without this they keep draining HP/mana
-- between waves and after the room is cleared.
function fight.toggle_off_idle(hero)
	if not hero then return false end
	local t = GameRules.GetGameTime()
	local hx, hy = origin(hero)
	for slot = 0, 5 do
		local item = NPC.GetItemByIndex(hero, slot)
		if item then
			local spec, name = fight.item_spec(item)
			if spec and spec.role == "toggle" then
				local ok_ts, on = pcall(Ability.GetToggleState, item)
				if ok_ts and on then
					local idx = Entity.GetIndex(item)
					local last = sent[idx]
					if not last or t - last >= 0.6 then
						local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
						local mana = NPC.GetMana(hero) / math.max(1, NPC.GetMaxMana(hero))
						local drain = name == "item_armlet" or name == "item_berserkers_sabatons"
						local brooch = name == "item_revenants_brooch"
						local calm = #fight.enemies(hero, Vector(hx, hy, 0), 900) == 0
						if calm and ((drain and hp < 0.85) or (brooch and mana < 0.12)) then
							Ability.Toggle(item, false, false, true, "dc_selfplay")
							mark(item)
							return true
						end
					end
				end
			end
		end
	end
	return false
end

function fight.use_item(item, ctx)
	local hero = ctx.hero
	local spec = fight.item_spec(item)
	if not spec or NPC.HasState(hero, MUTED) or not Ability.IsCastable(item, NPC.GetMana(hero)) then return false end
	local item_cost = Ability.GetManaCost(item) or 0
	local reserve = assassinate_reserve(hero, item)
	local defensive = spec.role == "heal"
		or ((spec.role == "self" or spec.role == "buff")
			and (spec.when == "hurt" or spec.when == "danger" or spec.when == "close_danger"))
	if reserve > 0 and item_cost > 0 and not defensive and NPC.GetMana(hero) - item_cost < reserve then return false end
	local active, beh = item_is_active(item)
	if not active then return false end
	local idx = Entity.GetIndex(item)
	local last = sent[idx]
	if last then
		local dt = GameRules.GetGameTime() - last
		if dt < 0 then sent[idx] = nil elseif dt < 0.5 then return false end
	end
	if spec.role == "heal" then
		if not gate(spec, ctx, nil, item) then return false end
		return cast_friendly_item(item, beh, ctx, spec.when == "sustain_hp" or spec.when == "team_hurt")
	end
	if #ctx.units == 0 then return false end
	local hx, hy = origin(hero)
	local target = ctx.focus or fight.best_unit(hx, hy, ctx.units, 99999, 0, nil, false)
	if not gate(spec, ctx, target, item) then return false end
	local role = spec.role
	local range = Ability.GetCastRange(item) + NPC.GetCastRangeBonus(hero)

	if role == "blink" then
		-- ESCAPE-ONLY (user: blinking face-first into the pack got the hero killed).
		-- Only while fleeing/kiting or on the brink of death; land on the far side of the enemy crowd,
		-- never toward it, and never on a contested landing zone. No forward-aggressive blinks, ever.
		local escape_mode = (ctx.kiting == true) or (ctx.hp or 1) <= 0.30
		if not escape_mode then return false end
		local sx, sy, sc = 0, 0, 0
		for _, u in ipairs(ctx.units) do
			local d2 = dist(hx, hy, u.x, u.y)
			if d2 < 950 then sx, sy, sc = sx + u.x, sy + u.y, sc + 1 end
		end
		if sc == 0 then return false end
		local cx, cy = sx / sc, sy / sc
		local away = math.atan(hy - cy, hx - cx)
		local blink_range = math.max(Ability.GetLevelSpecialValueFor(item, "blink_range", 1), 1200)
		local hop = math.min(blink_range, 1150)
		local x, y = hx + math.cos(away) * hop, hy + math.sin(away) * hop
		local contested = 0
		for _, u in ipairs(ctx.units) do
			if dist(x, y, u.x, u.y) < 550 then contested = contested + 1 end
		end
		if contested >= 2 then return false end
		return cast_point(item, x, y, ctx)
	elseif role == "toggle" then
		if Ability.GetToggleState(item) then return false end
		Ability.Toggle(item, false, ctx.push == true, true, ctx.tag)
		mark(item)
		return true
	elseif role == "buff" or role == "self" then
		local max_d = (spec.when == "hurt" or ctx.hp < 0.65) and 1200 or math.max(fighting_range(ctx), 950)
		if not target or dist(hx, hy, target.x, target.y) > max_d then return false end
		return cast_friendly_item(item, beh, ctx, role == "self" and (spec.when == "hurt" or spec.when == "danger"))
	elseif role == "aoe" then
		local radius = spec.key and Ability.GetLevelSpecialValueFor(item, spec.key, 1) or 0
		if radius <= 0 then radius = 500 end
		local score, hits = circle_score(ctx.units, hx, hy, radius, 0)
		if not worth(score, hits, ctx) then return false end
		if has(beh, B_POINT) and not has(beh, B_NO_TARGET) then
			local x, y = fight.best_circle(hx, hy, ctx.units, math.max(radius, 180), math.max(range, 250), 0, ctx.focus)
			return x ~= nil and cast_point(item, x, y, ctx)
		end
		Ability.CastNoTarget(item, false, ctx.push == true, true, ctx.tag)
		mark(item)
		return true
	elseif role == "ground" then
		local radius = math.max((spec.key and Ability.GetLevelSpecialValueFor(item, spec.key, 1)) or special(item, {"radius", "area_of_effect", "impact_radius"}), 180)
		local x, y, score, hits = fight.best_circle(hx, hy, ctx.units, radius, math.max(range, 250), 0, ctx.focus)
		if not x or not worth(score, hits, ctx) then return false end
		return cast_point(item, x, y, ctx)
	elseif role == "midas" then
		local best_u, best_hp = nil, -1
		local lim = math.max(range, 550) + 120
		for _, c in ipairs(ctx.units) do
			if not c.big and not c.hero and not c.immune and dist(hx, hy, c.x, c.y) <= lim and (c.hp or 0) > best_hp then
				best_u, best_hp = c, c.hp or 0
			end
		end
		if not best_u then return false end
		Ability.CastTarget(item, best_u.npc, false, ctx.push == true, true, ctx.tag)
		mark(item)
		return true
	elseif role == "disable" or role == "nuke" or role == "pull" then
		-- Mode-reworked items like item_dc_minotaur_horn may be NO_TARGET self-buffs instead of unit disables
		if has(beh, B_NO_TARGET) and not has(beh, B_UNIT) then
			if not target or dist(hx, hy, target.x, target.y) > math.max(fighting_range(ctx), 950) then return false end
			Ability.CastNoTarget(item, false, ctx.push == true, true, ctx.tag)
			mark(item)
			return true
		end
		local u = target
		if role ~= "nuke" and not (u and (u.big or u.hero)) then
			-- lockdown items are for the dangerous ones; find one in reach
			u = nil
			for _, c in ipairs(ctx.units) do
				if c.big and (not u or c.weight > u.weight) then u = c end
			end
		end
		if not u or u.immune or dist(hx, hy, u.x, u.y) > range + 150 then return false end
		-- don't stack a lockdown on one that is already locked down or Mad (hitting their own team)
		if role == "disable" and (disabled(u.npc) or (u.hero and bex_is_mad(u.npc))) then return false end
		if role == "nuke" and not u.big and u.hp <= attack_damage(hero) * 1.2 then return false end
		if role == "pull" and dist(hx, hy, u.x, u.y) <= fighting_range(ctx) then return false end
		Ability.CastTarget(item, u.npc, false, ctx.push == true, true, ctx.tag)
		mark(item)
		return true
	elseif role == "refresh" then
		if not ctx.big or not refresh_worth(hero) then return false end
		Ability.CastNoTarget(item, false, ctx.push == true, true, ctx.tag)
		mark(item)
		return true
	end
	return false
end

-- The equipped items the caller allows, in the order a fight should use them.
---@param hero userdata
---@param allowed fun(name: string, spec?: table): boolean
---@return userdata[]
function fight.items_in_order(hero, allowed)
	local list = {}
	for slot = 0, 5 do
		local item = NPC.GetItemByIndex(hero, slot)
		if item then
			local spec, name = fight.item_spec(item)
			if spec and name and allowed(name, spec) then
				list[#list + 1] = {item = item, rank = ROLE_RANK[spec.role] or 5, slot = slot}
			end
		end
	end
	table.sort(list, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		return a.slot < b.slot
	end)
	local out = {}
	for i, e in ipairs(list) do out[i] = e.item end
	return out
end

-- Spells the hero can actually press, in slot order (talents, stat bonus and the event toys are skipped).
---@param hero userdata
---@return userdata[]
-- Universal combo press order for EVERY hero: summons/clones and defensive self-casts first,
-- then lockdown/nukes, then AoE/ground bursts, ultimates last (their gates inside cast_spell stay).
-- Hero order inside a phase is kept. Works identical in auto (self-play) and in the hold-key Combo,
-- so "the buttons always get pressed" in a sensible order instead of Valve's slot order.
function fight.combo_order(hero)
	local idx = Entity.GetIndex(hero)
	local tc = os.clock()
	local c = fight._combo_order
	if c and c.idx == idx and tc < c.until_t then return c.out end
	local raw = fight.hero_spells(hero)
	local scored = {}
	for i, ab in ipairs(raw) do
		local summon = clone_spell(ab)
		local info = fight.spell_info(ab)
		local kind = info and info.kind or nil
		local phase
		if summon then
			phase = 2 -- clones fight on their own from the first second; cast them first, even the R-slot one
		elseif kind == "save" or kind == "self" or kind == "buff" or kind == "shell" or kind == "toggle" or kind == "chakra" then
			phase = 3
		elseif kind == "unit" or kind == "edict" or kind == "flames" then
			phase = 5
		elseif kind == "around" or kind == "ground" or kind == "line" then
			phase = 6
		else
			phase = 4
		end
		local ab_nm = (Ability.GetName(ab) or ""):lower()
		-- Transformation/buff ults (KotL Spirit Form, Ursa Enrage, Bex Howling Mass) go BEFORE basic AoE spells!
		if Ability.IsUltimate(ab) and not summon and kind ~= "buff" then phase = phase + 2 end
		local hook = ability_hook(ab_nm)
		if hook and hook.phase then phase = hook.phase end
		if ab_nm:find("radiant_bind", 1, true) or ab_nm:find("cosmic_horrors", 1, true) then phase = 4 end
		scored[#scored + 1] = {ab = ab, phase = phase, i = i}
	end
	table.sort(scored, function(a, b)
		if a.phase ~= b.phase then return a.phase < b.phase end
		return a.i < b.i
	end)
	local flat = {}
	for _, e in ipairs(scored) do flat[#flat + 1] = e.ab end
	fight._combo_order = {idx = idx, until_t = tc + 0.5, out = flat}
	return flat
end

function fight.hero_spells(hero)
	local idx = Entity.GetIndex(hero)
	local tc = os.clock()
	local c = fight._hspells
	if c and c.idx == idx and tc < c.until_t then return c.out end
	local out = {}
	for i = 0, 23 do
		local ab = NPC.GetAbilityByIndex(hero, i)
		if ab and (not Entity.IsAbility or (pcall(Entity.IsAbility, ab) and Entity.IsAbility(ab))) then
			local ok_n, name = pcall(Ability.GetName, ab)
			if ok_n and type(name) == "string" and not name:find("^special_bonus") and not name:find("^seasonal_") and not Ability.IsAttributes(ab) and not fight.skipped(name)
				and not (Ability.IsInnate(ab) and Ability.IsHidden(ab)) then
				-- Use dynamic runtime behavior (`from_static_data = false`) so souvenirs/affixes that turn a static
				-- passive (e.g. Axe's Counter Helix 3rd skill!) into an active pressable spell are detected & cast!
				local dflags = Ability.GetBehavior(ab, false) or Ability.GetBehavior(ab) or 0
				local has_active = has(dflags, B_NO_TARGET) or has(dflags, B_POINT) or has(dflags, B_UNIT) or has(dflags, B_TOGGLE)
				local is_pass = Ability.IsPassive(ab, false) and not has_active
				if not is_pass and (not has(dflags, B_HIDDEN) or not Ability.IsHidden(ab)) then
					out[#out + 1] = ab
				end
			end
		end
	end
	fight._hspells = {idx = idx, until_t = tc + 0.2, out = out}
	return out
end


-- Calls a chakram we threw back once nothing is left under it, once we have walked off from it,
-- or when mana is running out. One the player threw by hand is left alone.
---@param hero userdata
---@param tag string
---@param push boolean|nil
---@return boolean
function fight.recall_chakram(hero, tag, push)
	for _, pair in ipairs(CHAKRAMS) do
		local spot = chakram_spot[pair[1]]
		local back = spot and NPC.GetAbility(hero, pair[2])
		if back and not Ability.IsHidden(back) and ready(hero, back) then
			local hx, hy = origin(hero)
			local empty = #fight.enemies(hero, spot, 300) == 0
			local far = dist(hx, hy, spot.x, spot.y) > 1100
			local dry = NPC.GetMana(hero) < NPC.GetMaxMana(hero) * 0.15
			if empty or far or dry then
				Ability.CastNoTarget(back, false, push == true, true, tag)
				mark(back)
				chakram_spot[pair[1]] = nil
				return true
			end
		elseif back and Ability.IsHidden(back) then
			-- not out (any more): it came back by itself, out of mana or range
			local throw = NPC.GetAbility(hero, pair[1])
			local thrown = throw and sent[Entity.GetIndex(throw)]
			local t_now = GameRules.GetGameTime()
			if not thrown or t_now < thrown or t_now - thrown > 3 then chakram_spot[pair[1]] = nil end
		end
	end
	return false
end

---@param hero userdata
---@param pattern string lower-case substring, e.g. "sniper_assassinate"
---@return boolean
function fight.has_augment(hero, pattern)
	if not (hero and pattern) then return false end
	pattern = pattern:lower()
	for slot = 0, 8 do
		local item = NPC.GetItemByIndex(hero, slot)
		if item then
			local name = (Ability.GetName(item) or ""):lower()
			if name:find("^item_dark_carnival_affix_") and name:find(pattern, 1, true) then return true end
		end
	end
	local ok, abilities = pcall(Abilities.GetAll)
	if ok and type(abilities) == "table" then
		for _, ab in ipairs(abilities) do
			local name = (Ability.GetName(ab) or ""):lower()
			if name:find("^item_dark_carnival_affix_") and name:find(pattern, 1, true) then return true end
		end
	end
	return false
end

-- Owned souvenir / relic (e.g. Training Scope). Relics are passive items, but the game may
-- expose them as inventory items, abilities or a modifier on the hero, so check all three.
---@param hero userdata
---@param relic string exact item name, e.g. "item_dark_carnival_relic_training_scope"
---@return boolean
function fight.has_relic(hero, relic)
	if not (hero and relic) then return false end
	relic = relic:lower()
	if NPC.HasModifier and NPC.HasModifier(hero, "modifier_" .. relic) then return true end
	for slot = 0, 15 do
		local ok_i, item = pcall(NPC.GetItemByIndex, hero, slot)
		if ok_i and item then
			local nm = (Ability.GetName(item) or ""):lower()
			if nm == relic then return true end
		end
	end
	local ok, abilities = pcall(Abilities.GetAll)
	if ok and type(abilities) == "table" then
		for _, ab in ipairs(abilities) do
			if (Ability.GetName(ab) or ""):lower() == relic then return true end
		end
	end
	return false
end

---@param hero userdata
---@return boolean
function fight.busy(hero)
	if __hero_channel_like(hero) then return true end
	if NPC.HasModifier(hero, "modifier_spirit_breaker_charge_of_darkness") then return true end
	for i = 0, 15 do
		local ab = NPC.GetAbilityByIndex(hero, i)
		if ab and (not Entity.IsAbility or (pcall(Entity.IsAbility, ab) and Entity.IsAbility(ab))) and Ability.IsInAbilityPhase(ab) then return true end
	end
	return false
end

fight.dist = dist
fight.origin = origin
fight.motion = motion
fight.item_is_active = item_is_active
fight.item_charges = item_charges
--#endregion
return fight
end
