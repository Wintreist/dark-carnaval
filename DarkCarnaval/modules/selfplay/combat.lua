-- Combat movement, spell usage and dodging (extracted from selfplay.lua).
-- Shared state comes from DCSP; module-private locals stay local.
return function(env, DCSP)
--#region Fight
local function allowed_item(name, spec)
	spec = spec or DCSP.fight.ITEMS[name]
	if not spec then return false end
	if not spec.dodge then return true end
	-- BKB / Manta / Ghost are reserved for Umbrella's dodger. When that dodger is not running,
	-- use them ourselves: otherwise the hero never presses them at all.
	local ext = DCSP.ext
	if ext and ext.running_dodger then
		local ok, active = pcall(ext.running_dodger, DCSP.now())
		if ok and active == true then return false end
	end
	return true
end

-- shared mutable: fight_step, sustain

-- How much the hero can stand in at once (in enemy weight: creep 1, boss 3, hero 4). Grows with
-- level, shrinks as health drops: ~3 creeps for a fresh level 1 hero, 15+ for a geared one.
local function engage_limit(hero, hp)
	local level = NPC.GetCurrentLevel(hero)
	local limit = 2.5 + level * 0.5 + Entity.GetMaxHealth(hero) / 800
	if DCSP.fight.brawl then limit = limit * 1.95 end
	-- Ranged heroes (especially squishy casters) must kite earlier instead of face-tanking melee packs!
	if NPC.IsRanged(hero) then
		local pe = DCSP.HERO_PLAN[DCSP.hero_key(hero)]
		local is_caster = not (pe and pe.attacker)
		limit = limit * (is_caster and 0.64 or 0.76)
	end
	local behavior = DCSP.fight and DCSP.fight.hero_behavior and DCSP.fight.hero_behavior(hero)
	if behavior and behavior.engage_mult then limit = limit * behavior:engage_mult() end
	limit = limit * 0.84
	return limit * (0.4 + 0.6 * hp)
end

-- Movement/order bridge handed to hero behavior attack steps. Keeping it in one table avoids
-- allocating an API object every combat tick.
local HERO_STEP_API = {
	move_to = function(pos, attack) DCSP.move_to(pos, attack) end,
	walk_to = function(pos, attack) DCSP.walk_to(pos, attack) end,
	attack = function(npc)
		DCSP.run.focus = npc
		DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, npc)
	end,
	hold = function() DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_HOLD_POSITION) end,
	now = function() return DCSP.now() end,
}

local function crowd_weight(hero, units, radius)
	local pos = Entity.GetAbsOrigin(hero)
	local total = 0
	for _, u in ipairs(units) do
		if DCSP.fight.dist(pos.x, pos.y, u.x, u.y) < radius then total = total + u.weight end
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
	for _, u in ipairs(DCSP.fight.enemies(hero, pos, radius or 2400)) do
		if DCSP.fight.is_captain_or_above(u) then return true end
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

-- Forward declaration: size_up (below) tags boss archetypes through the `spot` helpers, and the
-- full spot table only gets its contents a few dozen lines later. A plain `local spot` here keeps
-- the upvalue bound; the table itself is built further down.
local spot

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
	local t_now = DCSP.now()
	local sc = DCSP.run._unit_stat_c
	if not sc or sc.n > 450 then sc = {n = 0}; DCSP.run._unit_stat_c = sc end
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
		if DCSP.fight.is_monster(u) then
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
		-- Boss archetype tagging (ported from upstream v3.0): kiting a caster boss is actively
		-- wrong (they never melee, we just lose DPS uptime), while kiting a melee bruiser is the
		-- whole point. Every downstream layer reads these fields instead of re-guessing by name.
		u.aoe_r, u.boss_prof, u.boss_state, u.boss_style, u.caster_boss, u.hybrid_boss = 0, nil, nil, nil, false, false
		if u.big and not u.hero and name and not u.prio_destroy and not u.decoy then
			local bprof = spot.boss_profile(name)
			local bst = spot.boss_live_state(npc, name, t_now)
			u.boss_prof, u.boss_state = bprof, bst
			if bprof and DCSP.run._boss_prof_logged ~= bprof.key then
				DCSP.run._boss_prof_logged = bprof.key
				DCSP.dev_log("boss archetype", bprof.key, bprof.style or "?")
			end
			local hero_rng = (hero and ((NPC.GetAttackRange(hero) or 150) + (NPC.GetAttackRangeBonus(hero) or 0)
				+ (NPC.GetHullRadius(hero) or 24))) or 150
			local hero_ranged = hero and NPC.IsRanged(hero)
			if bprof and bprof.style == "caster" then
				-- Magic / NO_ATTACK boss (Lich, Pugna, Morphling, Cogliacci, Aghanim): never a melee
				-- kite threat. Only an active close aura (Lich Frost Shield) earns a berth.
				u.boss_style, u.caster_boss = "caster", true
				ranged = true
				u.reach = (bst.aura_r > 0) and bst.aura_r or 0
				u.aoe_r = math.max(bst.aura_r or 0, bst.cast_r or 0)
				w = (bst.aura_r > 0) and 2.8 or 1.1
			elseif bprof and bprof.style == "hybrid" then
				-- NO_ATTACK telegraphed slam bosses (Sandstinger, Gaoler): ranged holds just outside
				-- slam reach instead of panicking out of the fight.
				u.boss_style, u.hybrid_boss = "hybrid", true
				ranged = true
				u.aoe_r = math.max(bprof.aoe_r or 0, bst.cast_r or 0)
				u.reach = hero_ranged and math.min(bprof.ranged_min or 470, math.max(360, hero_rng - 20)) or (bst.cast_r or 0)
				w = math.min(w, 2.4)
			else
				-- Melee bruisers (Axe, Sven, Tidehunter, Lifestealer, Bashy/Smashy, Primal Beast,
				-- Undying clown, Brood, Giga...): real AoE radius + enrage berth for ranged heroes.
				u.boss_style = (bprof and bprof.style) or (not ranged and "melee" or nil)
				local ar = math.max(spot.boss_aoe_radius(npc, name), bst.aura_r or 0, bst.cast_r or 0)
				u.aoe_r = ar
				if hero_ranged and not ranged then
					local min_r = (bprof and bprof.ranged_min) or 0
					if bst.enraged and (bst.extra_r or 0) > min_r then min_r = bst.extra_r end
					if ar > 0 then min_r = math.max(min_r, ar + (u.hull or 48) + 45) end
					if min_r > 0 then
						u.reach = math.max(u.reach, math.min(min_r, math.max(hero_rng - 15, 380)))
					end
				elseif not hero_ranged and bprof and bprof.cull_hp and hfrac_big < bprof.cull_hp then
					-- Axe Culling Blade execute guard while our own HP sits inside the execute zone
					u.reach = math.max(u.reach, bprof.cull_r or 450)
				elseif not hero_ranged and bst.aura_r > 0 then
					-- Primal Beast Trample active
					u.reach = math.max(u.reach, bst.aura_r)
				end
				if bst.enraged then w = math.min(10.5, w * 1.35) end
			end
		end
		u.threat, u.ranged, u.caster = w, ranged, cast ~= nil
	end
end

-- Mini-dodger for Puppet King (Cogliacci) moving safe circle (spotlight) + spotlight hooks,
-- plus enemy reachability / stuck-target filtering (stops chasing unreachable grandstand units).
spot = {
	boss = nil, boss_next = 0, radius = 230,
	lights = {}, tracks = {}, particles = {}, hooks = {},
	active = false, aim = nil, best = nil, logged_far = 0, last_phase = 0,
}

function spot.reset()
	spot.boss, spot.boss_next, spot.radius = nil, 0, 230
	spot.lights, spot.tracks, spot.particles, spot.hooks = {}, {}, {}, {}
	spot.active, spot.aim, spot.best, spot.logged_far, spot.last_phase = false, nil, nil, 0, 0
	spot._any_boss = nil
	-- Boss archetype caches are keyed by entity index; drop them so a new stage never reuses an
	-- old boss's live state / AoE radius.
	DCSP.run._boss_st, DCSP.run._boss_aoe = nil, nil
	DCSP.run.orbit_dir, DCSP.run.last_orbit_t = nil, nil
end

-- Shared with the generic spell caster: fight.is_boss_unit lives in the fight module
-- (a selfplay-module local would be nil across module chunks). `spot.is_boss_unit`, defined with the
-- archetype profiles below, widens that list so elite bosses that are plain units by name register.

-- Exact Dark Carnival boss ability danger specs (verified against the addon's scripts/npc/*.txt).
-- Only casts that genuinely punish standing close are listed (PBAoE slams / frontal cleaves / close
-- channels). Global, linear and summon casts (Lich Chain Frost, Ice Spire, Pugna wards / Nether
-- Blast, Impending Gaze) are deliberately absent so the bot never panic-runs from a magic boss when
-- it should be dealing damage or killing the summon instead.
spot.BOSS_DANGER_CASTS = {
	dark_carnival_smashy_crush = {r = 700},
	dark_carnival_bashy_crush = {r = 265},
	dark_carnival_axe_automaton_berserkers_call = {r = 460},
	dark_carnival_tidehunter_automaton_anchor_smash = {r = 450, channel = true},
	dark_carnival_sven_automaton_cleaving_strike = {r = 510, cone = true},
	dark_carnival_life_stealer_automaton_swipe = {r = 500, cone = true},
	dark_carnival_primal_beast_pulverize = {r = 610, channel = true},
	dark_carnival_aghanim_summon_portals = {r = 430, channel = true},
	dark_carnival_gaoler_shock = {r = 470, channel = true},
	dark_carnival_gaoler_melee_smash = {r = 370},
	sandstinger_tail_slam = {r = 460},
	sandstinger_stinger = {r = 360},
	sandstinger_burrow = {r = 360},
	giga_clown_melee_smash = {r = 490},
	giga_clown_jump_smash = {r = 450},
	giga_frog_melee_smash = {r = 420},
	dark_carnival_undying_clown_zombie_bite = {r = 290},
	dark_carnival_morphling_automaton_str_adaptive_strike = {r = 460},
	dark_carnival_morphling_automaton_largo_bullbelly_blitz = {r = 610},
	dark_carnival_morphling_automaton_tidal_wave = {r = 610, channel = true},
	dark_carnival_morphling_automaton_kez_raptor_dance = {r = 760},
	dark_carnival_morphling_automaton_crystal_maiden_freezing_field = {r = 980, channel = true},
	dark_carnival_morphling_automaton_techies_suicide = {r = 490},
	dark_carnival_morphling_automaton_ursa_earthshock = {r = 460},
	dark_carnival_morphling_automaton_axe_culling_blade = {r = 420},
}

-- Per-boss combat archetypes (names match as substrings, so "_dc" suffixes still resolve):
--   style = "caster": NO melee auto-attack (Lich, Pugna, Morphling, Cogliacci, Aghanim) -> never
--                     kite! Hold a clean in-range pocket and keep full DPS uptime; only step out of
--                     an active close aura or a ground hazard.
--   style = "hybrid": NO melee auto-attack but close telegraphed slams (Sandstinger, Gaoler) ->
--                     hold ranged_min just outside slam reach, dodge slams instead of panicking.
--   style = "melee":  true bruisers -> orbit/kite outside aoe_r, flank frontal cones, respect
--                     enrage (God's Strength, Rage, Trample) and Axe's Culling Blade execute range.
spot.BOSS_PROFILES = {
	{key = "lich_automaton",          style = "caster", pref_r = 500, frost_aura = 420, no_front_pen = true},
	{key = "pugna_automaton",         style = "caster", pref_r = 510, no_front_pen = true},
	{key = "morphling_automaton",     style = "caster", pref_r = 540, no_front_pen = true},
	{key = "boss_cogliacci",          style = "caster", pref_r = 520, no_front_pen = true},
	{key = "practice_cogliacci",      style = "caster", pref_r = 520, no_front_pen = true},
	{key = "boss_aghanim",            style = "caster", pref_r = 540, no_front_pen = true},
	{key = "sandstinger",             style = "hybrid", ranged_min = 475, aoe_r = 350},
	{key = "dark_carnival_gaoler",    style = "hybrid", ranged_min = 470, aoe_r = 350},
	{key = "axe_automaton",           style = "melee",  ranged_min = 445, aoe_r = 360, cull_hp = 0.32, cull_r = 450},
	{key = "sven_automaton",          style = "melee",  ranged_min = 490, aoe_r = 460, enrage_mod = "gods_strength", enrage_r = 585, flank_heavy = true},
	{key = "tidehunter_automaton",    style = "melee",  ranged_min = 475, aoe_r = 440},
	{key = "life_stealer_automaton",  style = "melee",  ranged_min = 475, aoe_r = 420, enrage_mod = "rage", enrage_r = 585, flank_heavy = true},
	{key = "dark_carnival_smashy",    style = "melee",  ranged_min = 500, aoe_r = 450, enrage_mod = "enrag", enrage_r = 580},
	{key = "dark_carnival_bashy",     style = "melee",  ranged_min = 455, aoe_r = 280, enrage_mod = "enrag", enrage_r = 580},
	{key = "primal_beast",            style = "melee",  ranged_min = 465, aoe_r = 360, trample_mod = "trample", trample_r = 395},
	{key = "undying_clown",           style = "melee",  ranged_min = 430, aoe_r = 280},
	{key = "broodmother",             style = "melee",  ranged_min = 455, aoe_r = 280},
	{key = "giga_melee_clown",        style = "melee",  ranged_min = 475, aoe_r = 420},
	{key = "giga_melee_frog",         style = "melee",  ranged_min = 455, aoe_r = 390},
	{key = "faceless_void",           style = "melee",  ranged_min = 425, aoe_r = 240},
}

---@param name string|nil
---@return table|nil profile
function spot.boss_profile(name)
	if not name or name == "" then return nil end
	local ln = name:lower()
	local profs = spot.BOSS_PROFILES
	for i = 1, #profs do
		if ln:find(profs[i].key, 1, true) then return profs[i] end
	end
	return nil
end

-- Boss detection for the spotlight / brain layers: the fight module's name list plus our archetype
-- profile keys, so elite bosses that are plain units by name still register as bosses. (fight.lua
-- keeps its own copy for spell targeting; this one only widens the shared DCSP.spot surface.)
local fight_is_boss_unit = DCSP.fight.is_boss_unit
function spot.is_boss_unit(name, npc)
	if fight_is_boss_unit(name, npc) then return true end
	return name ~= nil and spot.boss_profile(name) ~= nil
end

-- Live boss buffs + active dangerous PBAoE / channel casts, cached 0.10 s per boss entity.
-- Reads only what the archetype logic needs: active close aura radius, enrage radius, cast radius.
function spot.boss_live_state(npc, name, t_now)
	local cache = DCSP.run._boss_st
	if not cache or cache._n > 80 then cache = {_n = 0}; DCSP.run._boss_st = cache end
	local idx = Entity.GetIndex(npc)
	local c = cache[idx]
	local t = t_now or DCSP.now()
	if c and c.npc == npc and t < c.until_t then return c.st end
	local prof = spot.boss_profile(name)
	local st = {enraged = false, aura_r = 0, extra_r = 0, cast_r = 0, cast_cone = false, cast_name = nil}
	local ok_m, mods = pcall(NPC.GetModifiers, npc)
	if ok_m and mods then
		for i = 1, #mods do
			local ok_mn, mn = pcall(Modifier.GetName, mods[i])
			if ok_mn and type(mn) == "string" and mn ~= "" then
				local lmn = mn:lower()
				if prof and prof.frost_aura and (lmn:find("frost_shield", 1, true) or lmn:find("frost_armor", 1, true)) then
					st.aura_r = math.max(st.aura_r, prof.frost_aura)
				end
				if prof and prof.trample_mod and lmn:find(prof.trample_mod, 1, true) then
					st.aura_r = math.max(st.aura_r, prof.trample_r or 395)
					st.enraged = true
				end
				if prof and prof.enrage_mod and lmn:find(prof.enrage_mod, 1, true) then
					st.enraged = true
					st.extra_r = math.max(st.extra_r, prof.enrage_r or 560)
				end
			end
		end
	end
	local dc = spot.BOSS_DANGER_CASTS
	for i = 0, 9 do
		local ok_a, ab = pcall(NPC.GetAbilityByIndex, npc, i)
		local ok_ab, is_ab = false, false
		if ok_a and ab then ok_ab, is_ab = pcall(Entity.IsAbility, ab) end
		if ok_ab and is_ab then
			local ok_pas, pas = pcall(Ability.IsPassive, ab)
			if not (ok_pas and pas) then
				local ip, ich = false, false
				local ok_p, p = pcall(Ability.IsInAbilityPhase, ab)
				if ok_p and p then ip = true end
				local ok_ch, ch = pcall(Ability.IsChannelling, ab)
				if ok_ch and ch then ich = true end
				if ip or ich then
					local ok_nm, anm = pcall(Ability.GetName, ab)
					local spec = (ok_nm and type(anm) == "string") and dc[anm:lower()] or nil
					if spec and (not ich or spec.channel or ip) then
						if (spec.r or 0) > st.cast_r then
							st.cast_r = spec.r or 0
							st.cast_cone = spec.cone == true
							st.cast_name = anm
						end
					end
				end
			end
		end
	end
	if not c then cache._n = cache._n + 1 end
	cache[idx] = {npc = npc, st = st, until_t = t + 0.10}
	return st
end

-- Biggest no-target AoE radius among a boss's active abilities (Anchor Smash, novas, slams...).
-- Cached per entity index; archetype profiles short-circuit it with their known aoe_r.
local BOSS_AOE_KEYS = {"crush_radius", "splash_radius", "radius", "impact_radius", "aoe_radius", "damage_radius",
	"slam_radius", "area_of_effect", "explosion_radius"}
function spot.boss_aoe_radius(npc, name)
	local prof = spot.boss_profile(name)
	if prof then return prof.aoe_r or 0 end
	local cache = DCSP.run._boss_aoe
	if not cache or cache._n > 120 then cache = {_n = 0}; DCSP.run._boss_aoe = cache end
	local idx = Entity.GetIndex(npc)
	local c = cache[idx]
	if c and c.npc == npc then return c.r end
	local best = 0
	for i = 0, 7 do
		local ok, ab = pcall(NPC.GetAbilityByIndex, npc, i)
		local ok_ab, is_ab = false, false
		if ok and ab then ok_ab, is_ab = pcall(Entity.IsAbility, ab) end
		if ok_ab and is_ab then
			local ok_pas, pas = pcall(Ability.IsPassive, ab)
			local ok_hid, hid = pcall(Ability.IsHidden, ab)
			if not (ok_pas and pas) and not (ok_hid and hid) then
				local ok_b, b = pcall(Ability.GetBehavior, ab)
				-- DOTA_ABILITY_BEHAVIOR_NO_TARGET = 4 (arithmetic check, no bit library)
				if ok_b and type(b) == "number" and math.floor(b / 4) % 2 == 1 then
					for _, k in ipairs(BOSS_AOE_KEYS) do
						local ok_v, v = pcall(Ability.GetLevelSpecialValueFor, ab, k)
						if ok_v and type(v) == "number" and v > 60 and v < 900 then
							if v > best then best = v end
							break
						end
					end
					if best == 0 and Ability.GetAOERadius then
						local ok_ar, ar = pcall(Ability.GetAOERadius, ab)
						if ok_ar and type(ar) == "number" and ar > 60 and ar < 900 and ar > best then best = ar end
					end
				end
			end
		end
	end
	if best == 0 and name then
		local ln = name:lower()
		if ln:find("centaur", 1, true) or ln:find("earthshaker", 1, true) then best = 375 end
	end
	if not c then cache._n = cache._n + 1 end
	cache[idx] = {npc = npc, r = best}
	return best
end

-- True only for actual DefeatBoss stage bosses (Automatons, Cogliacci, Aghanim, Puppet King),
-- NOT wave minibosses / elite creeps (gaoler, giga_melee_clown/frog, undying_clown, broodmother,
-- primal_beast, sandstinger, smashy/bashy) - those are handled by BOSS_PROFILES alone.
---@param npc userdata|nil
---@param name string|nil
---@return boolean
function spot.is_stage_boss(npc, name)
	local nm = name
	if (not nm or nm == "") and npc and Entity.IsEntity(npc) then
		nm = NPC.GetUnitName(npc) or ""
	end
	if nm and nm ~= "" then
		local ln = nm:lower()
		if ln == "npc_dota_boss_cogliacci" or ln == "npc_dota_practice_cogliacci"
			or ln:find("_automaton$")
			or ln:find("^npc_dota_boss_")
			or ln:find("dark_carnival_boss", 1, true)
			or ln:find("puppet_king", 1, true)
			or ln:find("showstopper", 1, true)
			or ln:find("boss_aghanim", 1, true) then
			return true
		end
	end
	return false
end

-- Map-wide boss finder (no small radius cap; also tracks temporarily invulnerable bosses on the same stage plane
-- so the bot never stands AFK in "reposition" when a boss jumps or spawns across a wide arena!)
function spot.find_any_boss(hero, pos)
	if not hero then return nil, nil, false end
	local t_now = DCSP.now()
	local inv_s = Enum.ModifierState and Enum.ModifierState.MODIFIER_STATE_INVULNERABLE or 8
	local c = spot._any_boss
	if c then
		local cb = c.npc
		if cb and Entity.IsEntity(cb) and Entity.IsAlive(cb) and not Entity.IsDormant(cb) then
			local o = Entity.GetAbsOrigin(cb)
			if o and math.abs((o.z or pos.z) - pos.z) <= 520 and (o - pos):Length2D() <= 16000 then
				local inv = NPC.HasState(cb, inv_s) or (NPC.IsVisible and not NPC.IsVisible(cb))
				DCSP.run.last_boss_pos = Vector(o.x, o.y, o.z)
				DCSP.run.last_boss_seen = t_now
				return cb, o, inv
			end
		elseif not cb and t_now < c.next_scan then
			return nil, nil, false
		end
	end
	local my_team = Entity.GetTeamNum(hero)
	local want_boss = DCSP.wants("DefeatBoss") or DCSP.run.had_boss_obj
	local best, best_pos, best_inv, best_d = nil, nil, false, math.huge
	for _, npc in ipairs(DCSP.fight.world()) do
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
		DCSP.run.last_boss_pos = Vector(best_pos.x, best_pos.y, best_pos.z)
		DCSP.run.last_boss_seen = t_now
	end
	return best, best_pos, best_inv
end

function spot.on_particle_create(data)
	if not data or not data.fullName then return end
	local fn = data.fullName:lower()
	if fn:find("cogliacci_spotlight_hook", 1, true) then
		spot.particles[data.index] = {kind = "hook", created = DCSP.now()}
	elseif fn:find("cogliacci_spotlight_lightshaft", 1, true)
		or (fn:find("cogliacci_spotlight", 1, true)
			and not fn:find("hook", 1, true) and not fn:find("damage", 1, true)
			and not fn:find("hit", 1, true) and not fn:find("burn", 1, true)
			and not fn:find("impact", 1, true) and not fn:find("death", 1, true)
			and not fn:find("spark", 1, true) and not fn:find("dust", 1, true)
			and not fn:find("debuff", 1, true) and not fn:find("chain", 1, true)) then
		spot.particles[data.index] = {kind = "light", created = DCSP.now(), seen = DCSP.now()}
	end
end

function spot.on_particle_update(data)
	local p = data and spot.particles[data.index]
	if not p or not data.position then return end
	local cp, pos = data.controlPoint, data.position
	if p.kind == "light" then
		if cp == 0 then
			p.pos = Vector(pos.x, pos.y, pos.z)
			p.seen = DCSP.now()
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
				local t0 = p.created or DCSP.now()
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

	if not (DCSP.ui.spotlight and DCSP.ui.spotlight:Get()) then
		spot.lights, spot.active, spot.best, spot.aim = {}, false, nil, nil
		return
	end

	-- Keep lightweight boss handle to read exact spotlight radius
	local boss = spot.boss
	if not (boss and Entity.IsEntity(boss) and Entity.IsAlive(boss)) then
		spot.boss = nil
		if t >= spot.boss_next then
			spot.boss_next = t + 0.8
			for _, npc in ipairs(DCSP.fight.world()) do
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
	local want_scan = spot.boss ~= nil or DCSP.wants("DefeatBoss") or next(spot.particles) ~= nil or spot.active
	if want_scan then
		local hpos_sp = Entity.GetAbsOrigin(hero)
		for _, npc in ipairs(DCSP.fight.world()) do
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
		local d = DCSP.fight.dist(pos.x, pos.y, l.x, l.y)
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
				local sc = (h and 2000 or 0) + DCSP.fight.dist(px, py, pref_x, pref_y)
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
		local over = DCSP.fight.dist(x, y, l.x, l.y) - safe_r
		if over <= 0 then return 0 end
		if over < best_over then best_over = over end
	end
	return 65 + best_over / 20
end

function spot.point_inside(x, y, pad)
	if not (spot.active and #spot.lights > 0) then return true end
	local p = pad or 42
	for _, l in ipairs(spot.lights) do
		if DCSP.fight.dist(x, y, l.x, l.y) <= math.max(35, l.r - p) then return true end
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
	local bt = DCSP.run.bad_targets
	return bt ~= nil and bt[npc] ~= nil and t < bt[npc]
end

function spot.mark_bad_target(npc, t, dur)
	DCSP.run.bad_targets = DCSP.run.bad_targets or {}
	DCSP.run.bad_targets[npc] = t + (dur or 8)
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
	if DCSP.plates.grid_ok(u.x, u.y, pos.z) then return true end
	local rr = u.big and math.min(420, (u.hull or 24) + 210) or math.min(220, (u.hull or 24) + 115)
	local dirs = u.big and spot._dir12 or spot._dir8
	for i = 1, #dirs do
		local d = dirs[i]
		if DCSP.plates.grid_ok(u.x + d[1] * rr, u.y + d[2] * rr, pos.z) then
			return true
		end
	end
	if u.big and rr > 180 then
		local r2 = rr * 0.55
		local dirs8 = spot._dir8
		for i = 1, 8 do
			local d = dirs8[i]
			if DCSP.plates.grid_ok(u.x + d[1] * r2, u.y + d[2] * r2, pos.z) then
				return true
			end
		end
	end
	return false
end

function spot.filter_reachable(pos, units, t)
	local good = {}
	for _, u in ipairs(units) do
		local is_real_boss = DCSP.fight.is_boss_target and DCSP.fight.is_boss_target(u)
		if not spot.is_bad_target(u.npc, t) and (is_real_boss or spot.is_reachable(pos, u)) then
			good[#good + 1] = u
		end
	end
	if #good > 0 then return good, true end
	-- Second pass: ignore temporary bad_targets, still prefer navigable ground or real boss
	for _, u in ipairs(units) do
		local is_real_boss = DCSP.fight.is_boss_target and DCSP.fight.is_boss_target(u)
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
	-- The 16-ray projection below costs hundreds of native GridNav calls. brain asks for the
	-- arena centre several times per tick right after the boss dies, so return the computed
	-- point (TTL 5 s, reset on room change) before doing any of the expensive work.
	if DCSP.run.boss_center_pt and DCSP.now() < (DCSP.run.boss_center_until or 0)
		and (DCSP.run.boss_center_pt - pos):Length2D() < 5000 then
		return DCSP.run.boss_center_pt
	end
	local start_p = DCSP.run.stage_start_pos
	-- 1) If we recently saw a live boss in this arena, prefer its arena location
	if DCSP.run.last_boss_pos and (DCSP.now() - (DCSP.run.last_boss_seen or 0)) < 18
		and (DCSP.run.last_boss_pos - pos):Length2D() < 5500 then
		local snapped = spot.snap_walkable(DCSP.run.last_boss_pos, 320)
		if snapped then return snapped end
	end
	-- 2) If teammates already walked deep inside the arena (>320u from entrance), join their center
	local sx, sy, n = 0, 0, 0
	for _, u in ipairs(DCSP.fight.world()) do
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
	if DCSP.run.hints then
		for _, h in pairs(DCSP.run.hints) do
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
	if DCSP.run.boss_center_pt and (DCSP.run.boss_center_pt - pos):Length2D() < 5000 then
		DCSP.run.boss_center_until = math.max(DCSP.run.boss_center_until or 0, DCSP.now() + 5)
		return DCSP.run.boss_center_pt
	end
	-- 5) Midpoint between room entrance and room exit (in Dark Carnival boss rooms entrance & exit sit opposite!)
	local ex = DCSP.exit_spot and DCSP.exit_spot(hero) or nil
	if start_p and ex then
		local span = (ex - start_p):Length2D()
		if span >= 550 and span <= 6500 then
			local mid = Vector((start_p.x + ex.x) * 0.5, (start_p.y + ex.y) * 0.5, pos.z)
			local snapped = spot.snap_walkable(mid, 384)
			if snapped then
				DCSP.run.boss_center_pt = snapped
				DCSP.run.boss_center_until = DCSP.now() + 5
				return snapped
			end
		end
	end
	-- 6) 16-ray open-interior projection away from previous backstage room to reach true arena center
	local origin_p = start_p or pos
	local prev_p = DCSP.run.prev_room_pos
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
			DCSP.run.boss_center_pt = snapped
			DCSP.run.boss_center_until = DCSP.now() + 5
			return snapped
		end
	end
	if DCSP.run.safe and (DCSP.run.safe - pos):Length2D() < 3200 and GridNav.IsTraversable(DCSP.run.safe) then
		return DCSP.run.safe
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
	DCSP.log("arena_center: no reference point available (nav missing & no entry history)")
	return nil
end

local function spot_cost(x, y, units, margin, focus, range, want, fctx)
	-- telegraphed spells the Dodger is tracking: never pick a spot inside one
	local c = (DCSP.shared.danger_at and DCSP.shared.danger_at(x, y) * 6 or 0) + spot.outside_penalty(x, y)
	local stand = DCSP.run and DCSP.run.standoff
	local m = margin or 0
	for i = 1, #units do
		local u = units[i]
		local dx, dy = x - u.x, y - u.y
		local d2 = dx * dx + dy * dy
		if u.caster_boss then
			-- Magic / NO_ATTACK boss (Lich, Pugna, Morphling, Cogliacci, Aghanim): never repel the
			-- hero the way a melee body does — that only costs DPS uptime. Pixel overlap and an
			-- active close aura (Frost Shield / Frost Armor) are the only real costs.
			local d = math.sqrt(d2)
			local pix_r = (u.hull or 48) + 95
			if d < pix_r then c = c + 5.5 * (1 - d / pix_r) end
			local aura = u.reach or 0
			if aura > 0 and d < aura + 25 then c = c + 2.8 * (aura + 25 - d) / 100 end
		else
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
	end
	if focus then
		local gap = DCSP.fight.dist(x, y, focus.x, focus.y) - range
		if gap > 0 then c = c + want * gap / 150 end
	end
	-- Team formation: supports/ranged drift into the aura band behind the tank, the tank
	-- intercepts packs pressuring a low-HP ally. No-op in solo (formation returns nil).
	if fctx and DCSP.team and DCSP.team.formation_cost then
		c = c + (DCSP.team.formation_cost(fctx, x, y) or 0)
	end
	return c
end

-- Per-tick cached formation context (Heroes.GetAll scan is cheap but this runs in the 60 Hz layer).
local team_fctx, team_fctx_t = nil, -10
local function current_team_fctx(units)
	local t = DCSP.now()
	if team_fctx and t - team_fctx_t < 0.15 then return team_fctx end
	team_fctx_t = t
	team_fctx = (DCSP.team and DCSP.team.formation) and DCSP.team.formation(Heroes.GetLocal(), units) or nil
	return team_fctx
end

-- Ground known to be open: every cell a mob or the hero has stood on. The nav grid doesn't see
-- arena walls, so ground nobody has walked yet may be one.
local CELL = 128
local function cell_key(x, y) return math.floor(x / CELL) * 65536 + math.floor(y / CELL) end
local function known_ground(x, y)
	local g = DCSP.run.ground
	return g ~= nil and g[cell_key(x, y)] == true
end
local function mark_ground(hero)
	local g = DCSP.run.ground
	if not g then g = {} DCSP.run.ground = g end
	local p = Entity.GetAbsOrigin(hero)
	g[cell_key(p.x, p.y)] = true
	for _, u in ipairs(DCSP.fight.enemies(hero, p, 2000)) do g[cell_key(u.x, u.y)] = true end
end

-- Walls learned by walking into them (fences and props the nav grid doesn't have), within 70.
local function learned_wall(x, y, now_t)
	local walls = DCSP.run.walls
	if not walls then return false end
	local t = now_t or DCSP.now()
	for _, w in ipairs(walls) do
		local dx, dy = w.x - x, w.y - y
		if dx * dx + dy * dy < 4900 and t < w.until_t then return true end
	end
	return false
end

local function blocked(x, y, z, now_t)
	return not DCSP.plates.grid_ok(x, y, z) or learned_wall(x, y, now_t)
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
	local walls = DCSP.run.walls
	if not walls then return false end
	local t = now_t or DCSP.now()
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
		if not DCSP.plates.traversable_xyz(px, py, z, 62) then return false end
	end
	return not near_wall(x, y, fx, fy, now_t)
end

-- buffs that turn each attack into area damage (Flak Cannon): worth taking hits to keep swinging
local AOE_ATTACK_BUFFS = {"flak"}
local function attack_buff_up(hero)
	local t = DCSP.now()
	if DCSP.run.buff_check and t < DCSP.run.buff_check.until_t then return DCSP.run.buff_check.up end
	local up = false
	for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
		local name = Modifier.GetName(m) or ""
		for _, part in ipairs(AOE_ATTACK_BUFFS) do
			if name:find(part, 1, true) then up = true break end
		end
		if up then break end
	end
	DCSP.run.buff_check = {up = up, until_t = t + 0.25}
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
	local want_boss = DCSP.wants("DefeatBoss")
	local beh = DCSP.fight.hero_behavior and DCSP.fight.hero_behavior(hero)
	local tank_class = beh ~= nil and beh.is_tank == true
	local focus_npc = DCSP.run.focus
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
				local bossish = u.hero or DCSP.fight.is_boss_target(u)
				if want_boss and ranged and not tank_class then
					-- Ranged non-tanks have no target priority: whoever is closest is the one
					-- to fight off, bosses and captains included.
					score = d
				elseif want_boss and bossish then
					-- Final/boss rooms: captains and the boss are equal priority — hit whoever
					-- is physically closer. Normal monsters stay behind them.
					score = d
				elseif want_boss then
					score = 1000 + d
				else
					-- Outside boss rooms: captains and above first, captains outrank bosses.
					if u.hero then
						score = score - 12
					elseif DCSP.fight.is_boss_target and DCSP.fight.is_boss_target(u) then
						score = score - 9.5
					end
				end
				if focus_npc == u.npc then score = score - 0.5 end
				if not best or score < best_score then
					local los = (not origin) or d <= 185 or DCSP.clear_line(origin, Vector(u.x, u.y, u.z or z))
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
	local dirs = DCSP.run.stuck_dirs
	if not dirs then return 0 end
	local a, t, c = math.atan(y - hy, x - hx), now_t or DCSP.now(), 0
	for _, d in ipairs(dirs) do
		if t < d.until_t and math.abs(math.atan(math.sin(a - d.a), math.cos(a - d.a))) < math.rad(45) then c = c + 4 end
	end
	return c
end

-- Total non-unit hazard penalty at (x, y): internal danger field (telegraphs + projectile tracks
-- from the sideshow scanner) plus, when another module publishes them, upstream-style linear
-- projectile rays and post-dodge hazard circles. Kept defensive: those extra tables are optional.
function spot.point_hazard(x, y, t)
	t = t or DCSP.now()
	local c = (DCSP.shared.danger_at and DCSP.shared.danger_at(x, y) * 6 or 0)
	local ph = DCSP.shared.proj_hazards
	if ph then
		for k, p in pairs(ph) do
			if t >= (p.until_t or 0) then
				ph[k] = nil
			elseif t >= (p.t or 0) then
				local elapsed = t - p.t
				local px, py = p.x + (p.vx or 0) * elapsed, p.y + (p.vy or 0) * elapsed
				local rem = (p.dist or 0) - (p.speed or 0) * elapsed
				if rem > 0 then
					local dx, dy = x - px, y - py
					local along = dx * p.ux + dy * p.uy
					local horizon = math.min(rem, (p.speed or 0) * 1.15)
					if along >= -40 and along <= horizon then
						local perp = math.abs(dx * (-p.uy) + dy * p.ux)
						local w = (p.radius or 90) + 45
						if perp < w then
							local time_w = 1 - math.max(0, along) / ((p.speed or 0) * 1.35 + 1)
							c = c + 5.5 * (1 - perp / w) * math.max(0.25, time_w)
						end
					end
				end
			end
		end
	end
	local rh = DCSP.shared.recent_hazards
	if rh then
		local i = 1
		while i <= #rh do
			local h = rh[i]
			if t >= (h.until_t or 0) then
				table.remove(rh, i)
			else
				local dx, dy = x - h.x, y - h.y
				local d2 = dx * dx + dy * dy
				local r = h.r or 220
				if d2 < r * r then
					local d = math.sqrt(d2)
					local fade = math.min(1, (h.until_t - t) / 1.6)
					c = c + 4.8 * (1 - d / r) * (0.45 + 0.55 * fade)
				end
				i = i + 1
			end
		end
	end
	return c
end

---@param npc userdata
---@return table|nil forward vector
local function boss_forward(npc)
	if not npc or not Entity.IsEntity(npc) then return nil end
	local ok_r, rot = pcall(Entity.GetRotation, npc)
	if not (ok_r and rot and rot.GetForward) then return nil end
	local ok_f, fwd = pcall(rot.GetForward, rot)
	if not (ok_f and fwd) then return nil end
	return fwd
end

-- Cosine of the angle between the boss facing vector and the vector from the boss to (px, py):
-- > 0.57 is the frontal cone, < -0.34 is the flank/back where melee cleaves do not land.
function spot.boss_front_dot(boss_npc, px, py)
	local fwd = boss_forward(boss_npc)
	if not fwd then return 0 end
	local fl = math.sqrt(fwd.x * fwd.x + fwd.y * fwd.y)
	if fl < 0.001 then return 0 end
	local bp = Entity.GetAbsOrigin(boss_npc)
	local vx, vy = px - bp.x, py - bp.y
	local vl = math.sqrt(vx * vx + vy * vy)
	if vl < 1 then return 0 end
	return (vx * fwd.x + vy * fwd.y) / (vl * fl)
end

-- Boss positioning & orbiting spot (archetype-aware across all Dark Carnival bosses):
--   * caster bosses (Lich, Pugna, Morphling, Cogliacci, Aghanim): NO kiting. Hold a clean DPS
--     pocket, only stepping out of an active close aura, pixel overlap or a ground hazard.
--   * hybrid bosses (Sandstinger, Gaoler): hold ranged_min just outside their close slams; melee
--     heroes stay on the flank.
--   * melee bruisers (Axe, Sven, Tidehunter, Lifestealer, Bashy/Smashy, Primal Beast, ...):
--     orbit outside aoe_r / enrage radius, flank frontal cones, stay glued in melee range between
--     swings when nothing is lethal.
-- Returns nil, nil when the current position is already fine (caller keeps attacking).
function spot.boss_orbit_spot(hero, boss_u, hx, hy, z, units, margin, range, ranged, t)
	if not boss_u then return nil, nil end
	t = t or DCSP.now()
	local bx, by = boss_u.x, boss_u.y
	local bprof = boss_u.boss_prof
	local bst = boss_u.boss_state
	local is_caster_boss = boss_u.caster_boss == true
	local is_hybrid_boss = boss_u.hybrid_boss == true or boss_u.boss_style == "hybrid"
	local hull_b = boss_u.hull or 48
	local hull_h = NPC.GetHullRadius(hero) or 24
	local hp_h = hp_frac(hero)
	local aura_r = (bst and bst.aura_r) or 0
	local enraged = (bst and bst.enraged) == true
	local use_sp = spot.active and spot.best and DCSP.ui.spotlight and DCSP.ui.spotlight:Get()
	local bvx, bvy = 0, 0
	if not is_caster_boss and boss_u.npc then
		-- Predict melee boss movement 0.45 s ahead: never orbit straight into a charging boss.
		local _, _, vx, vy = DCSP.fight.motion(boss_u.npc, nil, t)
		bvx, bvy = vx or 0, vy or 0
	end
	local pbx, pby = bx + bvx * 0.45, by + bvy * 0.45
	local here_d = DCSP.fight.dist(hx, hy, bx, by)

	-- Anti-pixel strafe (self-contained): Umbrella's built-in Dodger cannot build an escape vector
	-- while the hero stands inside the boss's centre pixel, so step out diagonally first. Caster
	-- bosses only clear the literal overlap - never a full kite.
	local pixel_r
	if is_caster_boss then
		pixel_r = ranged and math.max(175, hull_b + hull_h + 95) or (hull_b + hull_h + 18)
	else
		pixel_r = ranged and math.max(245, hull_b + hull_h + 155) or (hull_b + hull_h + 22)
	end
	if here_d < pixel_r then
		local dir_s = DCSP.run.orbit_dir or 1
		local base_a
		if here_d >= 18 then
			base_a = math.atan(hy - by, hx - bx)
		else
			local fwd = boss_forward(boss_u.npc)
			if fwd and (fwd.x ~= 0 or fwd.y ~= 0) then
				base_a = math.atan(fwd.y, fwd.x) + dir_s * (math.pi * 0.5)
			else
				base_a = dir_s * (math.pi * 0.5)
			end
		end
		local target_r = ranged and math.min(range * 0.80, pixel_r + 170)
			or math.max(pixel_r + 32, math.min(range + hull_b - 20, 165))
		local strafe_offs = {dir_s * 0.65, -dir_s * 0.65, dir_s * 1.15, -dir_s * 1.15, 0,
			dir_s * 1.65, -dir_s * 1.65, math.pi}
		local sx, sy, best_sc, best_d = nil, nil, math.huge, dir_s
		for i = 1, #strafe_offs do
			local off = strafe_offs[i]
			local a = base_a + off
			local cx, cy = bx + math.cos(a) * target_r, by + math.sin(a) * target_r
			local step_d = DCSP.fight.dist(hx, hy, cx, cy)
			if step_d > 290 then
				local k = 290 / step_d
				cx, cy = hx + (cx - hx) * k, hy + (cy - hy) * k
			end
			if DCSP.fight.dist(cx, cy, bx, by) > here_d + 25
				and walkable(cx, cy, z, hx, hy, t)
				and (not use_sp or spot.point_inside(cx, cy, 35)) then
				local sc = spot_cost(cx, cy, units, (margin or 0) * 0.5, nil, 0, 0)
					+ stuck_cost(hx, hy, cx, cy, t) + ((off * dir_s > 0) and -0.25 or 0.10)
				if sc < best_sc then
					sx, sy, best_sc = cx, cy, sc
					best_d = off >= 0 and 1 or -1
				end
			end
		end
		if sx then
			DCSP.run.orbit_dir = best_d
			return sx, sy
		end
	end

	-- Desired distance from the boss centre for this archetype / hero combination.
	local want_r
	if is_caster_boss then
		-- Magic / NO_ATTACK boss: stay comfortably IN range and pump maximum DPS.
		if ranged then
			local pref = (bprof and bprof.pref_r) or 500
			want_r = math.max(320, math.min(range - 25, pref))
			if aura_r > 0 then
				want_r = math.max(want_r, math.min(range - 10, aura_r + hull_b + 35))
			end
		else
			want_r = math.max(hull_b + hull_h + 25, math.min(range + hull_b - 25, 160))
			if aura_r > 0 and hp_h < 0.42 then
				want_r = aura_r + hull_b + 45
			end
		end
	elseif is_hybrid_boss then
		if ranged then
			local hmin = (bprof and bprof.ranged_min) or 470
			want_r = math.max(380, math.min(range - 20, math.max(hmin, range * 0.86)))
		else
			want_r = math.max(hull_b + hull_h + 28, math.min(range + hull_b - 20, 170))
		end
	elseif ranged then
		local base_r = math.max(410, math.min(range - 20, range * 0.92))
		local prof_min = (bprof and bprof.ranged_min) or 0
		if enraged and bst and (bst.extra_r or 0) > prof_min then
			prof_min = bst.extra_r
		end
		local aoe_safe = (not boss_u.ranged and (boss_u.aoe_r or 0) > 0)
			and ((boss_u.aoe_r or 0) + hull_b + 65) or 0
		if hp_h < 0.45 or enraged then
			base_r = math.max(base_r, range + (enraged and 55 or 30))
		end
		want_r = math.max(base_r, prof_min, math.min(aoe_safe, range + 90))
	else
		-- Melee hero vs melee boss: stay strictly inside attack range for continuous DPS unless in
		-- lethal danger (Culling Blade zone / active Trample aura / enraged flank-heavy bruiser).
		want_r = math.max(hull_b + hull_h + 28, math.min(range + hull_b - 20, 175))
		if bprof and bprof.cull_hp and hp_h < bprof.cull_hp then
			want_r = math.max(want_r, bprof.cull_r or 450)
		elseif aura_r > 0 and hp_h < 0.48 then
			want_r = math.max(want_r, aura_r + hull_b + 45)
		elseif enraged and bprof and bprof.flank_heavy and hp_h < 0.48 then
			want_r = math.max(want_r, 480)
		end
	end
	local no_front = is_caster_boss or (bprof and bprof.no_front_pen)
	local front_mul = (bprof and bprof.flank_heavy) and (enraged and 2.1 or 1.45) or 1.0
	local m_eff = is_caster_boss and 0 or ((margin or 0) * 0.65)
	local function eval(px, py)
		local sc = spot_cost(px, py, units, m_eff, nil, 0, 0)
		local fd = 0
		if not no_front then
			fd = spot.boss_front_dot(boss_u.npc, px, py)
			if fd > 0.57 then
				sc = sc + (ranged and 1.8 or 3.4) * front_mul * ((fd - 0.57) / 0.43 + 0.35)
			elseif fd < -0.34 then
				sc = sc - (ranged and 0.45 or 0.95) * front_mul
			end
		end
		local dp_now = DCSP.fight.dist(px, py, bx, by)
		local dp_pred = DCSP.fight.dist(px, py, pbx, pby)
		local dp = (ranged and not boss_u.ranged) and math.min(dp_now, dp_pred) or dp_now
		local dr = math.abs(dp - want_r)
		local pix_pen = dp < (want_r - 35) and ((is_caster_boss and 3.5 or 6.5) * (1 - dp / math.max(1, want_r - 35))) or 0
		return sc + dr / 240 + pix_pen, fd
	end
	local here_sc, here_fd = eval(hx, hy)
	local here_pred_d = DCSP.fight.dist(hx, hy, pbx, pby)
	local closing = (ranged and not boss_u.ranged and here_d > 10)
		and (((hx - bx) * bvx + (hy - by) * bvy) / here_d > 75) or false
	local here_haz = spot.point_hazard(hx, hy, t)
	-- Caster bosses (and a safely stacked Gatling Core): stay put and pump DPS unless in a hazard,
	-- an active aura, too close, or already out of attack range.
	local has_gatling = NPC.HasModifier(hero, "modifier_item_dark_carnival_relic_gatling_core")
	if (is_caster_boss or (has_gatling and not enraged and not closing))
		and here_haz < 0.8
		and here_d >= (aura_r > 0 and (aura_r + 25) or (is_caster_boss and 150 or math.max(300, want_r - 70)))
		and here_d <= range - 10 then
		return nil, nil
	end
	local cur_a = here_d > 10 and math.atan(hy - by, hx - bx) or ((DCSP.run.orbit_dir or 1) * 1.57)
	local dir = DCSP.run.orbit_dir or 1
	local urgent = closing or here_pred_d < want_r - 30
	local offs = urgent
		and {0, dir * 0.38, -dir * 0.38, dir * 0.72, -dir * 0.72, dir * 1.05, -dir * 1.05}
		or {dir * 0.55, dir * 0.95, -dir * 0.55, -dir * 0.95, dir * 0.30, -dir * 0.30, dir * 1.45, -dir * 1.45}
	local best_x, best_y, best_c, best_dir = nil, nil, math.huge, dir
	local step_cap = urgent and 380 or 280
	local aim_r = urgent and math.max(want_r + 80, here_d + 220) or want_r
	for i = 1, #offs do
		local off = offs[i]
		local a = cur_a + off
		local tx, ty = bx + math.cos(a) * aim_r, by + math.sin(a) * aim_r
		local dx, dy = tx - hx, ty - hy
		local step_d = math.sqrt(dx * dx + dy * dy)
		if step_d >= 70 then
			local cx, cy = tx, ty
			if step_d > step_cap then
				local k = step_cap / step_d
				cx, cy = hx + dx * k, hy + dy * k
			end
			if walkable(cx, cy, z, hx, hy, t) and (not use_sp or spot.point_inside(cx, cy, 35)) then
				local sc = eval(cx, cy) + stuck_cost(hx, hy, cx, cy, t) + ((off * dir > 0) and -0.25 or 0.12)
				if sc < best_c then
					best_x, best_y, best_c = cx, cy, sc
					best_dir = off >= 0 and 1 or -1
				end
			end
		end
	end
	if best_x and (best_c < here_sc - 0.12 or (not no_front and here_fd > 0.57) or here_haz >= 0.8
		or here_d < want_r - 35 or here_pred_d < want_r - 45) then
		DCSP.run.orbit_dir = best_dir
		return best_x, best_y
	end
	return nil, nil
end

-- Best spot to step to, scored on enemy reach, open lanes and distance to `goal`. Also returns
-- the costs of staying and going.
local function best_spot(hx, hy, z, units, margin, goal, pull)
	local t = DCSP.now()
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
	local t_fctx = current_team_fctx(near_u)
	local lanes, lane_sum = {}, 0
	for i = 1, n_ring do
		lanes[i] = lane_cost(hx, hy, z, RING[i], near_u, pushing, rcos[i], rsin[i], t)
		lane_sum = lane_sum + lanes[i]
	end
	local LANE = 0.25
	local here_gc = has_goal and (gscale * DCSP.fight.dist(hx, hy, gx, gy)) or 0
	local here = spot_cost(hx, hy, near_u, margin, nil, 0, 0, t_fctx) + LANE * lane_sum / n_ring + here_gc + closed_cost(hx, hy, z, pushing, t)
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
			local gc = has_goal and (gscale * DCSP.fight.dist(x, y, gx, gy)) or 0
			local c = spot_cost(x, y, near_u, margin, nil, 0, 0, t_fctx) + r / 600 + lcost + gc + stuck_cost(hx, hy, x, y, t)
				+ closed_cost(x, y, z, pushing, t) + (known_ground(x, y) and 0 or unknown_pen)
			if c < best_c then best_x, best_y, best_c = x, y, c end
			if not move_c or c < move_c then move_x, move_y, move_c = x, y, c end
		end
	end
	-- the spot we're already heading to keeps a small edge, so the hero doesn't zigzag
	-- (skip hysteresis when strongly pushing a goal if the cached spot pulls backwards!)
	local spot = DCSP.run.spot
	if spot and t < spot.until_t and DCSP.fight.dist(hx, hy, spot.x, spot.y) > 60 and walkable(spot.x, spot.y, z, hx, hy, t) then
		local pulls_back = has_goal and (pull or 0) >= 2.2
			and DCSP.fight.dist(spot.x, spot.y, gx, gy) > DCSP.fight.dist(hx, hy, gx, gy) + 40
		if not pulls_back then
			local a = math.atan(spot.y - hy, spot.x - hx)
			local gc = has_goal and (gscale * DCSP.fight.dist(spot.x, spot.y, gx, gy)) or 0
			local c = spot_cost(spot.x, spot.y, near_u, margin, nil, 0, 0, t_fctx) + LANE * lane_cost(hx, hy, z, a, near_u, pushing, nil, nil, t) + gc
				+ stuck_cost(hx, hy, spot.x, spot.y, t) + closed_cost(spot.x, spot.y, z, pushing, t)
			if c <= best_c + 0.25 then best_x, best_y, best_c = spot.x, spot.y, c end
		end
	end
	return best_x, best_y, here, best_c, move_x, move_y
end

local function combat_step(hero, units, goal, pull, anchor, goal_final, exit_rush)
	local t = DCSP.now()
	local pos = Entity.GetAbsOrigin(hero)
	local hx, hy = pos.x, pos.y
	-- King of Puppets safe circle: the dark outside it drains/kills, so step INTO it the moment it
	-- appears - before swinging, kiting or spells. The built-in Dodger only saves against telegraphs;
	-- crossing the open darkness is on us. (user: walk to the circle as soon as it appears)
	if not exit_rush and spot.active and spot.best and DCSP.ui.spotlight and DCSP.ui.spotlight:Get()
		and not spot.point_inside(hx, hy, 40) then
		local dest = spot.safe_point_in(spot.best, hx, hy, pos.z, t)
		if dest and (dest - pos):Length2D() > 55 then
			DCSP.set_task("spotlight_in")
			DCSP.run.swing = nil
			DCSP.run.spot = nil
			local dv = Vector(dest.x, dest.y, pos.z)
			DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, dv)
			DCSP.run.last_move = {pos = dv, attack = false, until_t = t + 1}
			return true
		end
	end
	local hp = hp_frac(hero)
	local ranged = NPC.IsRanged(hero)
	DCSP.run.standoff = ranged
	local range = (NPC.GetAttackRange(hero) or 150) + (NPC.GetAttackRangeBonus(hero) or 0) + (NPC.GetHullRadius(hero) or 24)
	size_up(units, hero)
	DCSP.set_task(exit_rush and "backstage" or (goal and "to_exit" or "fight"))
	-- the Dodger leans its escapes this way, so a hazard on the way doesn't send us back and forth
	local steer_goal = goal or (anchor and (pull or 0) >= 0.75 and anchor) or nil
	if steer_goal then DCSP.shared.goal = {x = steer_goal.x, y = steer_goal.y, until_t = t + 2} end
	if not goal then DCSP.run.goal_stuck = nil end

	-- a move that has had time to get somewhere and didn't: remember that way as temporarily shut
	-- (skip while yielding to external/internal dodger so dodge pauses never paint fake walls!)
	if t < (DCSP.shared.dodge_until or 0) + 0.8 then DCSP.run.mv = nil end
	local mv = DCSP.run.mv
	if mv and t - mv.t > 0.65 then
		if DCSP.fight.dist(hx, hy, mv.x, mv.y) < 45 and not NPC.IsStunned(hero) then
			local cx, cy = hx + math.cos(mv.a) * 90, hy + math.sin(mv.a) * 90
			local bodies = false
			for _, u in ipairs(units) do
				if DCSP.fight.dist(cx, cy, u.x, u.y) < 160 then bodies = true break end
			end
			local dirs = {}
			for _, d in ipairs(DCSP.run.stuck_dirs or {}) do
				if t < d.until_t then dirs[#dirs + 1] = d end
			end
			dirs[#dirs + 1] = {a = mv.a, until_t = t + (bodies and 2.5 or 6)}
			DCSP.run.stuck_dirs = dirs
			local walls = {}
			for _, w in ipairs(DCSP.run.walls or {}) do
				if t < w.until_t and #walls < 80 then walls[#walls + 1] = w end
			end
			local keep = t + (bodies and 10 or 45)
			walls[#walls + 1] = {x = cx, y = cy, until_t = keep}
			if not bodies then
				-- mark a 3-cell arc across the building/wall face (35s TTL) so micro-steps don't walk right back into the same wall
				DCSP.learn_wall_cell(cx, cy, 35)
				DCSP.learn_wall_cell(hx + math.cos(mv.a + 0.52) * 85, hy + math.sin(mv.a + 0.52) * 85, 30)
				DCSP.learn_wall_cell(hx + math.cos(mv.a - 0.52) * 85, hy + math.sin(mv.a - 0.52) * 85, 30)
			end
			DCSP.run.walls = walls
			DCSP.run.spot = nil
			DCSP.log("stuck going", string.format("%.0f%s", math.deg(mv.a), bodies and " (bodies)" or " (wall)"))
		end
		DCSP.run.mv = nil
	end

	local target = target_in_range(hero, units, hx, hy, range, pos.z)
	local nearest = DCSP.fight.nearest(hx, hy, units)
	-- Surrounded by normal monsters: clear the ones already hitting us instead of walking
	-- through their bodies to a boss. A captain in range still keeps priority.
	if not (target and target.hero) then
		local close_creep, close_n = nil, 0
		for _, u in ipairs(units) do
			if DCSP.fight.is_monster(u) then
				local d = DCSP.fight.dist(hx, hy, u.x, u.y)
				if d <= 360 then
					close_n = close_n + 1
					if not close_creep or (u.hp or 0) < (close_creep.hp or 0) then close_creep = u end
				end
			end
		end
		if close_n >= 3 and close_creep then target = close_creep end
	end
	local focus = target or nearest
	DCSP.run.focus = focus and focus.npc
	-- spells and items aim at the same target the right-click goes to
	if focus then DCSP.run.last_move = DCSP.run.last_move or {} DCSP.run.last_move.attack_target = focus.npc end
	DCSP.sustain(hero)
	-- Assess close pressure before casting so kiting casters fire quick spells on the run without stopping dead in melee
	local close_melee = 0
	for _, u in ipairs(units) do
		if not u.ranged and DCSP.fight.dist(hx, hy, u.x, u.y) < u.reach + 95 then close_melee = close_melee + u.threat end
	end
	local behavior = DCSP.fight and DCSP.fight.hero_behavior and DCSP.fight.hero_behavior(hero)
	local kite_hp = (behavior and behavior:kite_hp()) or 0.64
	local kite_close = (behavior and behavior:kite_close_mult()) or 0.78
	local kiting_now = exit_rush or hp < kite_hp or close_melee > engage_limit(hero, hp) * kite_close or t < (DCSP.shared.kiting_until or 0)
	local cast_max_cp = exit_rush and 0.22 or ((kiting_now and close_melee >= 2.5 and hp < 0.50) and 0.28 or nil)
	local fs0 = os.clock()
	local fs_ok = DCSP.fight_step(hero, units, kiting_now, true, {kiting = kiting_now, max_cp = cast_max_cp})
	local fsms = (os.clock() - fs0) * 1000
	DCSP.perf_add("fight_step", fsms)
	if fs_ok then return true end

	-- Hero-specific attack positioning (e.g. Kunkka's Tidebringer cleave cone).
	if not exit_rush and DCSP.shared.hero_attack_steps then
		for _, hs in ipairs(DCSP.shared.hero_attack_steps) do
			if hs.match(hero) and hs.step(hero, units, target or nearest) then return true end
		end
	end
	-- Base-class override: a hero behavior may replace the generic attack positioning
	-- (Axe dives into the densest pack while healthy, then yields to the shared cautious logic).
	-- Never let an aggressive behavior override a live R'shan window: his grab one-shots tanks.
	local roshan_close = false
	if DCSP.plates and DCSP.plates.find_roshan_any then
		local _, _, rd = DCSP.plates.find_roshan_any(hero)
		roshan_close = rd ~= nil and rd <= 1200
	end
	if not exit_rush and not roshan_close and behavior and behavior.attack_step
		and behavior:attack_step(hero, units, target or nearest, HERO_STEP_API) then
		return true
	end

	-- the swing, read from the hero's own attack animations (+ Umbrella's ZHelpers wind-up tracker when present)
	local spa, point = attack_interval(hero), attack_point(hero)
	local anim, swing = DCSP.run.anim, DCSP.run.swing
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
	local left = DCSP.phase_left()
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
	for _, u in ipairs(units) do if DCSP.fight.is_boss_target(u) then boss_tgt = u; break end end
	-- Any real boss in the pack == boss fight, no matter what the objective tracker says (Tide/Morph/finale).
	-- HP no longer switches the mode off — below 50% we stop trading DPS ONLY via evade/pinch, never via a silent orbit.
	local boss_fight_mode = (DCSP.wants("DefeatBoss") or spot.boss ~= nil or boss_tgt ~= nil) and not DCSP.run.survive_boss and not exit_rush
	-- Anchor Umbrella's built-in Dodger toward the boss during boss fights so it dodges tightly around the boss instead of fleeing across the map!
	if boss_fight_mode and boss_tgt and not steer_goal then
		DCSP.shared.goal = {x = boss_tgt.x, y = boss_tgt.y, until_t = t + 1.5}
	end
	local corridor_push = (not boss_fight_mode) and (left == nil) and (goal ~= nil) and hp >= 0.58
	local melee_near, htk_sum, htk_n, close_big, creep_n = 0, 0, 0, 0, 0
	for _, u in ipairs(units) do
		local ud = DCSP.fight.dist(hx, hy, u.x, u.y)
		if ud < 720 then
			if not u.ranged and ud < 640 then
				melee_near = melee_near + u.threat * (ud > 360 and 0.45 or 1.0)
			end
			if DCSP.fight.is_captain_or_above(u) and ud < 460 then close_big = close_big + 1 end
			if DCSP.fight.is_monster(u) then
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
	local round_n = DCSP.shared.round_num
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
		if not u.ranged and DCSP.fight.dist(hx, hy, u.x, u.y) < u.reach + 30 then adjacent = adjacent + u.threat end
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
	local evade = (runs and (overwhelm or late_crowd)) or DCSP.run.survive_boss
	if evade then buffer = math.max(buffer or 0, 180 + 150 * (1 - hp)) end
	-- Pinched: several bodies already on top of us at mid/low HP — widen the berth and commit to
	-- breaking out instead of continuing to stand in the pack getting trampled.
	local pinched = (adjacent >= 1.4 and hp < 0.58) or (adjacent >= 2.1 and hp < 0.76) or (close_melee > limit * 1.05 and hp < 0.30)
	if pinched then
		buffer = math.max(buffer or 0, 235 + 165 * (1 - hp))
		DCSP.shared.kiting_until = t + 0.5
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
			local d = DCSP.fight.dist(hx, hy, u.x, u.y)
			local big_pad = (u.big and (boss_fight_mode and hp >= 0.40 and 20 or 80) or 0)
			if not u.ranged and d < u.reach + buffer + big_pad then
				threatened = threatened + u.threat
			elseif ranged and (u.caster or u.threat >= 2) and d < u.reach then
				-- hard hitters with long reach; ranged only, melee can't outrange a caster
				threatened = threatened + u.threat * 0.5
			end
		end
	end
	local function move(x, y, label)
		DCSP.set_task(label)
		DCSP.run.swing = nil
		-- progress is measured per heading: a new direction starts a new check
		local a = math.atan(y - hy, x - hx)
		local mv = DCSP.run.mv
		if not (mv and math.abs(math.atan(math.sin(a - mv.a), math.cos(a - mv.a))) < math.rad(40)) then
			DCSP.run.mv = {x = hx, y = hy, t = t, a = a}
		end
		DCSP.run.spot = {x = x, y = y, until_t = t + 0.6}
		local dest = Vector(x, y, pos.z)
		local last = DCSP.run.last_move
		if not (last and last.pos and not last.attack and (last.pos - dest):Length2D() < 60 and NPC.IsRunning(hero)) then
			DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, dest)
			DCSP.run.last_move = {pos = dest, attack = false, until_t = t + 1, attack_target = focus and focus.npc}
		end
		return true
	end

	-- Big Top Brawl FFA + boss arena: hold the pocket and pump damage while healthy (>=45% HP) — no orbiting.
	-- Ranged heroes are the exception: standing still at attack range keeps them inside boss AoE/melee,
	-- so they go through the archetype orbit / standoff blocks below instead.
	local pump = (DCSP.fight.brawl and hp >= 0.55)
		or (boss_fight_mode and hp >= 0.45 and not (ranged and boss_tgt))
	local pump_target = target
	if pump_target and pump_target.decoy and boss_tgt then pump_target = boss_tgt end
	-- Boss archetype orbit between swings (ported from upstream v3.0 boss_orbit_spot): a melee
	-- bruiser gets orb-walked outside its slam radius / frontal cone, while a caster boss is never
	-- kited (only pixel overlap and live auras move us).
	if pump and boss_fight_mode and boss_tgt and not exit_rush and not evade and not pinched
		and boss_tgt.caster_boss ~= true and not (pump_target and pump_target.prio_destroy)
		and not ready and (t - (DCSP.run.last_orbit_t or 0)) >= 0.65 then
		local ox, oy = spot.boss_orbit_spot(hero, boss_tgt, hx, hy, pos.z, units, buffer or 0, range, ranged, t)
		if ox and oy then
			DCSP.run.last_orbit_t = t
			return move(ox, oy, "boss")
		end
	end
	if pump and pump_target and not evade and not pinched then
		DCSP.set_task(DCSP.fight.brawl and "arena" or "boss")
		DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, pump_target.npc)
		DCSP.run.swing = {target = target.npc, t = t, in_range = true, release = t + 0.12 + face_time(hero, target.npc) + point + 0.05}
		DCSP.run.last_shot = t
		DCSP.run.spot, DCSP.run.mv = nil, nil
		return true
	end

	-- Archetype-aware boss positioning for ranged heroes and hurt melee heroes: caster/hybrid
	-- bosses are held inside attack range, melee bruisers are orb-walked at their safe radius.
	-- Returns nil when the current spot is already acceptable, so normal attack/kite logic follows.
	-- (Low-HP evade (<22%) and R'shan handling stay untouched: both bail out before this point.)
	if boss_fight_mode and boss_tgt and not exit_rush and not evade and not pinched and hp >= 0.22
		and not (pump_target and pump_target.prio_destroy)
		and (t - (DCSP.run.last_orbit_t or 0)) >= 0.16 then
		local ox, oy = spot.boss_orbit_spot(hero, boss_tgt, hx, hy, pos.z, units, buffer or 0, range, ranged, t)
		if ox and oy then
			DCSP.run.last_orbit_t = t
			return move(ox, oy, "boss")
		end
	end

	-- Ranged boss standoff: only back off when the boss itself gets too close. Target choice
	-- and attacking stay with the normal logic: for ranged heroes every enemy is equal and the
	-- nearest one is the one to fight off, boss included. Caster/hybrid bosses never reach this
	-- block: they have no melee attack, so backing off only costs DPS uptime (the orbit above
	-- already parks us at a clean in-range pocket).
	if boss_fight_mode and ranged and boss_tgt and not exit_rush and hp > 0.26 and not evade
		and boss_tgt.caster_boss ~= true and boss_tgt.hybrid_boss ~= true then
		local ar = NPC.GetAttackRange(hero) or 600
		local hull = boss_tgt.hull or 0
		local boss_ranged = NPC.IsRanged and NPC.IsRanged(boss_tgt.npc)
		local boss_melee = NPC.GetAttackRange(boss_tgt.npc) or 150
		local stand = math.min(ar - 20, math.max(boss_melee + (boss_ranged and 180 or 140), ar * 0.8))
		local d = DCSP.fight.dist(hx, hy, boss_tgt.x, boss_tgt.y)
		local edge = math.max(0, d - hull)
		if edge < stand then
			local ux, uy = hx - boss_tgt.x, hy - boss_tgt.y
			local l = math.sqrt(ux * ux + uy * uy)
			if l < 1 then ux, uy, l = 1, 0, 1 end
			local step = math.min(340, stand - edge + 140)
			local ax, ay = hx + ux / l * step, hy + uy / l * step
			DCSP.set_task("kite")
			DCSP.run.swing = nil
			DCSP.run.spot = {x = ax, y = ay, until_t = t + 0.45}
			DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, Vector(ax, ay, pos.z))
			return true
		end
	end
	DCSP.run.dbg = string.format("n %d tgt %s near %.0f threat %.1f %s pack %d htk %.1f %s", #units,
		target and NPC.GetUnitName(target.npc):gsub("^npc_dota_", "") or "-",
		nearest and DCSP.fight.dist(hx, hy, nearest.x, nearest.y) or 0, threatened, ready and "R" or "-",
		creep_n, avg_htk, pack_over and "OVER" or (early_stage and "early" or "late"))

	-- how much in reach we put up with before stepping away
	local allow_mul = easy_pack and 1.32
		or (boss_fight_mode and 2.2)
		or (hp >= 0.80 and 1.20)
		or (hp >= 0.45 and 0.96)
		or 0.82
	if has_sustain and hp >= 0.42 then allow_mul = allow_mul + 0.22 end
	local allowance = limit * allow_mul * bold
	-- just revived: the mode brings us back where we fell, in the same crowd, so get out first
	if t - (DCSP.run.revived or -99) < 3 or evade then allowance = 0 end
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
		local shut = not DCSP.plates.grid_ok(px, py, pos.z) or DCSP.plates.tree_blocked_pt(px, py, 62)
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
	DCSP.run.dbg = (DCSP.run.dbg or "") .. string.format(" allow %.1f shut %d%s", allowance, blocked, evade and " EVADE" or "")

	-- Emergency break-off: at low HP with bodies stacking on top of us, stop trading and leave the
	-- pack NOW — ONLY toward goal when the lane is actually wide-clear & not wall-pinned/mob-walled
	-- (otherwise let breakout / evade find the open gap around fences instead of slamming back into the fence!).
	if hp < 0.35 and goal and (not evade or exit_rush) and blocked < 8
		and (threatened > allowance * 0.62 or blocked >= 5 or adjacent >= 2.3) then
		local bd = DCSP.fight.dist(hx, hy, goal.x, goal.y)
		if bd > 140 then
			local gvec = Vector(goal.x, goal.y, pos.z)
			local ga = math.atan(goal.y - hy, goal.x - hx)
			if DCSP.plates.clear_line_wide(pos, gvec, 22) and lane_cost(hx, hy, pos.z, ga, units, exit_rush) < 3.5 then
				DCSP.run.spot = nil
				DCSP.set_task(exit_rush and "backstage" or "to_exit")
				DCSP.move_to(gvec, false)
				DCSP.shared.kiting_until = t + 0.6
				return true
			end
		end
	end

	local function shoot()
		DCSP.set_task(goal and "to_exit" or "fight")
		DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, target.npc)
		DCSP.run.swing = {target = target.npc, t = t, in_range = true, release = t + 0.12 + face_time(hero, target.npc) + point + 0.05}
		DCSP.run.last_shot = t
		DCSP.run.spot = nil
		DCSP.run.mv = nil
		return true
	end

	-- a pack closing in around us: go through the widest gap while there still is one
	local angles, pack = {}, 0
	for _, u in ipairs(units) do
		if not u.ranged and DCSP.fight.dist(hx, hy, u.x, u.y) < 650 then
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
			local d_now = dest_ref and DCSP.fight.dist(hx, hy, dest_ref.x, dest_ref.y) or 0
			if exit_rush and want and dest_ref then
				-- Gate is OPEN: never break out 180 deg backwards away from the door!
				-- Pick the cleanest forward/flanking angle that still gets us closer to the open exit.
				local best, best_c
				local offs = hp > 0.30 and {0, -0.26, 0.26, -0.54, 0.54, -0.84, 0.84}
					or {0, -0.28, 0.28, -0.58, 0.58, -0.90, 0.90, -1.18, 1.18}
				for _, off in ipairs(offs) do
					local a = want + off
					local x, y = hx + math.cos(a) * 420, hy + math.sin(a) * 420
					local d_new = DCSP.fight.dist(x, y, dest_ref.x, dest_ref.y)
					if walkable(x, y, pos.z, hx, hy) and (d_new < d_now - 30 or (hp <= 0.30 and d_new <= d_now + 60)) then
						local c = lane_cost(hx, hy, pos.z, a, units, true) + math.abs(off) * 1.9
							+ stuck_cost(hx, hy, x, y) + closed_cost(x, y, pos.z, true)
						if not best_c or c < best_c then best, best_c = {x = x, y = y}, c end
					end
				end
				if best then
					DCSP.shared.kiting_until = t + 0.35
					DCSP.run.dbg = DCSP.run.dbg .. " exit-break"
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
								local d_new = DCSP.fight.dist(x, y, dest_ref.x, dest_ref.y)
								if d_new > 820 then c = c + (d_new - 820) / 140 end
							end
							if not best_c or c < best_c then best, best_c = {x = x, y = y}, c end
						end
					end
				end
				if best then
					DCSP.shared.kiting_until = t + 0.4
					DCSP.run.dbg = DCSP.run.dbg .. string.format(" gap %.0f", math.deg(gap))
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
			if not u.ranged and DCSP.fight.dist(hx, hy, u.x, u.y) < reach_cap then hug = true break end
		end
	end
	if hug and buffer then buffer = buffer + 80 end
	-- A lone small mob at high HP should not ping-pong us out of the pack: widen the allowance 1.5x.
	if #units == 1 and not units[1].big and not units[1].hero then allowance = allowance * 1.5 end
	if threatened > allowance then
		-- the dodger lets small spray through while we back off from a pack
		DCSP.shared.kiting_until = t + 0.4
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
				local d_now = DCSP.fight.dist(hx, hy, dest.x, dest.y)
				local d_new = DCSP.fight.dist(x, y, dest.x, dest.y)
				-- Gate is open: ANY retreat step that does not strictly close on the door is rejected (was +40 tolerance)
				local pad_d = exit_rush and -25 or 65
				if d_new > d_now + pad_d and (hp > 0.08 or d_now < 2200) then
					retreat_from_exit = true
				end
			end
			-- During a boss fight, never kite/drift far away from the boss (> 860u or range+420u) unless critically low HP (<25%)
			if not retreat_from_exit and boss_anchor and hp >= 0.25 then
				local max_boss_r = math.max(range + 420, 860)
				local d_b_now = DCSP.fight.dist(hx, hy, boss_anchor.x, boss_anchor.y)
				local d_b_new = DCSP.fight.dist(x, y, boss_anchor.x, boss_anchor.y)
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
	local d_commit = dest_commit and DCSP.fight.dist(hx, hy, dest_commit.x, dest_commit.y) or math.huge
	if goal and (exit_rush or (hp >= 0.30 and not evade and d_commit <= 950)) then
		DCSP.walk_to(goal_final or goal, false)
		return true
	end
	-- on the way out / pushing through a corridor with obstacles
	if goal then
		local dest_goal = goal_final or goal
		-- Finish any active wall/fence detour cleanly instead of letting best_spot pull us back into the wall!
		if not evade and DCSP.run.walk_detour and t < DCSP.run.walk_detour.until_t and (dest_goal - pos):Length2D() > 140 then
			DCSP.set_task("to_exit")
			DCSP.walk_to(dest_goal, false)
			return true
		end
		local gs = DCSP.run.goal_stuck
		if not gs or DCSP.fight.dist(hx, hy, gs.x, gs.y) > 85 or t < (DCSP.shared.dodge_until or 0) + 0.5 then
			DCSP.run.goal_stuck = {x = hx, y = hy, t = t, tries = 0}
			gs = DCSP.run.goal_stuck
		elseif t - gs.t > 2.2 and not NPC.IsStunned(hero) and (dest_goal - pos):Length2D() > 260 then
			gs.x, gs.y, gs.t, gs.tries = hx, hy, t, (gs.tries or 0) + 1
			DCSP.run.path, DCSP.run.last_move, DCSP.run.spot = nil, nil, nil
			-- body-blocked in a narrow lane: clear the closest visible enemy right in front of us
			local blocker, bd
			for _, u in ipairs(units) do
				local ud = DCSP.fight.dist(hx, hy, u.x, u.y)
				if ud < 200 and u.visible ~= false and DCSP.clear_line(pos, Vector(u.x, u.y, pos.z)) and (not bd or ud < bd) then
					blocker, bd = u, ud
				end
			end
			if blocker and ready then
				DCSP.set_task("to_exit")
				DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, blocker.npc)
				DCSP.run.swing = {target = blocker.npc, t = t, in_range = true, release = t + 0.12 + face_time(hero, blocker.npc) + point + 0.05}
				return true
			end
			if gs.tries >= 2 then
				local base_a = math.atan(goal.y - hy, goal.x - hx)
				local sign = (gs.tries % 2 == 0) and 1 or -1
				local detour_pt = nil
				for _, off in ipairs({sign * 1.2, -sign * 1.2, sign * 1.8}) do
					local sx, sy = hx + math.cos(base_a + off) * 260, hy + math.sin(base_a + off) * 260
					if walkable(sx, sy, pos.z, hx, hy) then
						detour_pt = DCSP.plates.nudge_center(Vector(sx, sy, pos.z))
						break
					end
				end
				detour_pt = detour_pt or DCSP.pick_skirt_detour(pos, dest_goal, sign)
				if detour_pt then
					detour_pt = DCSP.plates.nudge_center(detour_pt)
					DCSP.run.walk_detour = {goal = dest_goal, pt = detour_pt, side = sign, until_t = t + 1.9, chk_x = pos.x, chk_y = pos.y, chk_t = t}
					DCSP.log("corridor unstuck sidestep", gs.tries)
					return move(detour_pt.x, detour_pt.y, "to_exit")
				end
			end
			DCSP.set_task("to_exit")
			DCSP.walk_to(dest_goal, true)
			return true
		end
		-- When not under real combat pressure, follow the smooth tree-aware route directly instead of
		-- letting best_spot yank the hero 340..520u sideways around trees/walls every other tick.
		if not evade and threatened <= allowance * 0.70 and (hp > 0.25 or (pull or 0) >= 1.5) and (dest_goal - pos):Length2D() > 140 then
			DCSP.set_task("to_exit")
			DCSP.walk_to(dest_goal, target == nil and #units > 0 and (pull or 0) < 1.8)
			return true
		end
		local x, y, here_c, best_c, mx, my = best_spot(hx, hy, pos.z, units, buffer or 0, goal, pull)
		-- Never micro-kite away from the exit: only accept the sideways step when it meaningfully reduces danger
		-- and does not push us back from the door
		local dest_keep = goal_final or goal
		local d_keep_now = DCSP.fight.dist(hx, hy, dest_keep.x, dest_keep.y)
		local d_keep_new = DCSP.fight.dist(x, y, dest_keep.x, dest_keep.y)
		if here_c - best_c > 0.30 and d_keep_new <= d_keep_now + 80 then return move(x, y, "to_exit") end
		-- Never freeze in a tight corridor when local rings are hedged by walls/mobs: follow A* instead
		if not evade and (hp > 0.25 or (pull or 0) >= 1.5) and (dest_goal - pos):Length2D() > 140 then
			DCSP.set_task("to_exit")
			DCSP.walk_to(dest_goal, target == nil and #units > 0 and (pull or 0) < 1.8)
			return true
		end
		if evade and mx then return move(mx, my, "evade") end
		return true
	end

	-- close in to just inside range: skip unreachable grandstand/behind-fence units when arena targets exist,
	-- prefer enemies in our own lane (clear_line), prioritize the boss during DefeatBoss
	local is_boss_stage = DCSP.wants("DefeatBoss") or spot.boss ~= nil
	local chase_pool = spot.filter_reachable(pos, units, t)
	-- When the exit hold is urgent, do not chase targets away from the defended point:
	-- keep fighting what is actually near the hold and let ranged spells cover the rest.
	local hold_leash = anchor ~= nil and (pull or 0) >= 1.2
	local best_u, best_score
	for _, u in ipairs(chase_pool) do
		local hold_d = hold_leash and DCSP.fight.dist(anchor.x, anchor.y, u.x, u.y) or 0
		if not hold_leash or hold_d <= 700 then
			local ud = DCSP.fight.dist(hx, hy, u.x, u.y)
			local same_lane = ud <= 160 or DCSP.clear_line(pos, Vector(u.x, u.y, pos.z))
			local sc = ud + (same_lane and 0 or 900)
			-- Teammate-revival coffin / tombstone marker: beating it revives a fallen ally but it is NEVER
			-- worth more than the live fight — hit the boss first (user report). Deprioritize hard.
			local un = NPC.GetUnitName(u.npc) or ""
			if un:find("coffin", 1, true) or un:find("casket", 1, true) or un:find("tombstone", 1, true)
				or un:find("crypt", 1, true) or un:find("revive", 1, true) or un:find("respawn", 1, true) then
				sc = sc + 2600
			end
			if u.decoy then sc = sc + 2600 end
			if is_boss_stage and DCSP.fight.is_boss_target(u) then
				sc = sc - (same_lane and 1600 or 900)
			elseif is_boss_stage and u.big and same_lane then
				sc = sc - 550
			end
			if u.ranged and ud < 1000 and same_lane then sc = sc - 250 end
			if anchor and not u.ranged then
				sc = sc + 0.8 * math.max(0, DCSP.fight.dist(anchor.x, anchor.y, u.x, u.y) - 900)
			end
			if not best_u or sc < best_score then best_u, best_score = u, sc end
		end
	end
	if hold_leash then
		nearest = best_u
		focus = best_u
		DCSP.run.focus = best_u and best_u.npc or nil
	else
		nearest = best_u or nearest
	end
	-- Stay aggressive on bosses (even at 18-30% HP when nothing melee is hugging us)
	local min_chase_hp = (threatened == 0 and (ranged or is_boss_stage)) and (ranged and 0.18 or 0.24)
		or (is_boss_stage and not DCSP.run.survive_boss and 0.32 or 0.42)
	if not target and nearest and hp >= min_chase_hp and not evade then
		-- Never walk outside an active Puppet King spotlight safe circle — instead hug the nearest safe edge toward the boss!
		if spot.active and not spot.point_inside(nearest.x, nearest.y, 44) then
			if spot.best then
				local edge = spot.safe_point_in(spot.best, nearest.x, nearest.y, pos.z, t)
				if edge and (edge - pos):Length2D() > 52 then
					return move(edge.x, edge.y, "spotlight_in")
				end
			end
			DCSP.set_task("spotlight_in")
			return true
		end
		local d = DCSP.fight.dist(hx, hy, nearest.x, nearest.y)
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
				DCSP.set_task("spotlight_in")
				return true
			end
			if DCSP.run.walk_detour and t < DCSP.run.walk_detour.until_t then
				DCSP.set_task("approach")
				DCSP.walk_to(nvec, false)
				return true
			end
			local dir_blocked = false
			if DCSP.run.stuck_dirs then
				local ga = math.atan(ty - hy, tx - hx)
				for _, sd in ipairs(DCSP.run.stuck_dirs) do
					if t < sd.until_t and math.abs(math.atan(math.sin(ga - sd.a), math.cos(ga - sd.a))) < 0.72 then
						dir_blocked = true
						break
					end
				end
			end
			if DCSP.stalled(pos, nvec, 3.0) then
				if #units > 1 then
					spot.mark_bad_target(nearest.npc, t, 8)
					return true
				end
				if dir_blocked then
					-- Blocked by a building/wall: skirt around it via walk_to instead of slamming straight through
					DCSP.set_task("approach")
					DCSP.walk_to(nvec, false)
					return true
				end
				-- Single enemy across a narrow slanted bridge: let engine pathfinder route directly
				DCSP.run.walk_direct = {goal = nvec, until_t = t + 4.0}
				DCSP.run.progress = nil
				DCSP.set_task("approach")
				DCSP.move_to(nvec, true)
				return true
			end
			if dir_blocked or not DCSP.plates.clear_line_wide(pos, dest, 22) then
				-- Enemy is behind a building / around a corner / across a bridge: route around via A*/skirt instead of running into the wall
				DCSP.set_task("approach")
				DCSP.walk_to(nvec, false)
				return true
			end
			return move(tx, ty, "approach")
		elseif d <= range + (nearest.hull or 24) + 55 and nearest.visible ~= false and ready then
			-- Close on a narrow bridge where strict clear_line missed: attack directly instead of freezing
			DCSP.set_task("fight")
			DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, nearest.npc)
			DCSP.run.swing = {target = nearest.npc, t = t, in_range = true, release = t + 0.12 + face_time(hero, nearest.npc) + point + 0.05}
			return true
		end
	elseif not target and nearest and threatened == 0 and hp < min_chase_hp and not evade then
		-- Low-HP safety fallback (fixes 15s AFK freeze on Cogliacci at 3..14% HP when boss is ~2000u away!):
		-- 1) First rush any safe nearby healing cube / HP orb / bonus life (respecting active spotlight!)
		local hdrop, hinfo = DCSP.nearest_pickup(hero, 2600, {fast = true, safe_only = true, heal_priority = true, heal_only = true, hp_thresh = 0.62, include_physical = true})
		if hdrop and hinfo and ((not spot.active) or spot.point_inside(hinfo.pos.x, hinfo.pos.y, 44)) then
			if DCSP.plates.approach_pickup(hero, hdrop, hinfo, 3.2) then
				return true
			end
		end
		-- 2) If boss/enemy is way out of reach (> range + 260), hover closer at safe spell-cast orbit distance
		--    so we keep casting wards/spells/lifesteal instead of idling near the arena wall.
		if is_boss_stage then
			local d = DCSP.fight.dist(hx, hy, nearest.x, nearest.y)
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
					DCSP.set_task("spotlight_in")
					return true
				end
				if DCSP.clear_line(pos, Vector(tx, ty, pos.z)) then
					return move(tx, ty, "reposition")
				end
				DCSP.set_task("reposition")
				DCSP.walk_to(Vector(tx, ty, nearest.z or pos.z), false)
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
-- Cached: this runs for every ability on every tick (fight_step, dodge casts), and an
-- uncached pcall(Config.ReadInt) per ability was a constant hidden cost.
local spell_user_cache = {}
local function spell_user_enabled(ab)
	local name = Ability.GetName(ab)
	if not name then return true end
	local t = os.clock()
	local c = spell_user_cache[name]
	if c and t < c.until_t then return c.v end
	local ok, v = pcall(Config.ReadInt, "dc_combo", "spell:" .. name, 1)
	v = ok and v or 1
	spell_user_cache[name] = {v = v ~= 0, until_t = t + 1.5}
	return v ~= 0
end

function DCSP.fight_step(hero, units, on_the_move, no_attack, opts)
	local hx, hy = DCSP.fight.origin(hero)
	local plan_entry = DCSP.HERO_PLAN[DCSP.hero_key(hero)]
	local is_caster = not (plan_entry and plan_entry.attacker)
	opts = opts or {}
	-- focus: heroes first (FFA), then whatever is closest
	local focus
	for _, u in ipairs(units) do
		if u.hero and (not focus or DCSP.fight.dist(hx, hy, u.x, u.y) < DCSP.fight.dist(hx, hy, focus.x, focus.y)) then focus = u end
	end
	if not focus and DCSP.run.last_move and DCSP.run.last_move.attack_target then
		for _, u in ipairs(units) do
			if u.npc == DCSP.run.last_move.attack_target then focus = u end
		end
	end
	focus = focus or DCSP.fight.nearest(hx, hy, units)
	local ctx = DCSP.fight.context(hero, units, focus, DCSP.TAG, DCSP.ext.enabled())
	ctx.caster = is_caster
	ctx.kiting = opts.kiting == true or on_the_move == true
	ctx.max_cast_point = opts.max_cp
	-- Largo swaps to songs while the Rhapsody is up; basic skills hold their full cast point so movement never cancels them!
	local largo_state, largo_cp
	if DCSP.hero_key(hero):lower():find("largo", 1, true) ~= nil and DCSP.fight.largo_step then
		largo_state, largo_cp = DCSP.fight.largo_step(hero, ctx)
		if largo_state == "basic" then
			DCSP.run.next_order = DCSP.now() + math.max(0.28, (largo_cp or 0.25) + 0.14)
			DCSP.run.last_move = nil
			return true
		elseif largo_state == "song" then
			DCSP.run.next_order = DCSP.now() + 0.06
			return true
		end
	end
	local largo_in_song = (largo_state == "songmode")
	local hkl = DCSP.hero_key(hero):lower()
	local is_invoker = hkl:find("invoker", 1, true) ~= nil
	local is_bex = hkl:find("bex", 1, true) ~= nil
	-- Invoker: full 10-spell dynamic brain (casts ready D/F spells, minimal-orb burst invokes, auto-orbs)
	-- CRITICAL: orbs & Invoke are instant 0-cast-point actions — NEVER return true on "invoke",
	-- so selfplay keeps kiting, dodging, moving, using items, and attacking without freezing!
	if is_invoker and DCSP.fight.invoker_step then
		local inv_state, inv_cp = DCSP.fight.invoker_step(hero, ctx)
		if inv_state == "cast" then
			DCSP.run.next_order = DCSP.now() + math.max(0.05, (inv_cp or 0.05) + 0.03)
			DCSP.run.last_move = nil
			return true
		end
	end
	if DCSP.ui.items:Get() then
		for _, item in ipairs(DCSP.fight.items_in_order(hero, allowed_item)) do
			local spec, iname = DCSP.fight.item_spec(item)
			local role = spec and spec.role
			local early = role == "heal" or role == "blink" or role == "toggle" or role == "buff" or role == "self" or role == "disable"
			-- On the move: allow all instant heals, defensive/speed buffs, self-casts, and zero-cast-point auras
			local move_ok = role == "heal" or role == "buff" or role == "self"
				or iname == "item_shivas_guard" or iname == "item_phase_boots" or iname == "item_blade_mail"
				or iname == "item_crimson_guard" or iname == "item_pipe"
			if role and early and (not on_the_move or move_ok) and DCSP.fight.use_item(item, ctx) then
				DCSP.log("item", iname)
				if on_the_move and move_ok then
					-- Zero-cast-point item: keep moving without halting for 0.1s!
					break
				end
				DCSP.run.next_order = DCSP.now() + 0.08
				return true
			end
		end
	end
	-- Bex & Bogg: exact combo brain (Eldritch Grasp -> Tendril -> Cosmic Horrors -> Howling Mass -> Shriek -> Engorge)
	if is_bex and DCSP.fight.bex_step then
		local bex_state, bex_cp = DCSP.fight.bex_step(hero, ctx)
		if bex_state == "cast" then
			DCSP.run.next_order = DCSP.now() + math.max(0.10, (bex_cp or 0.2) + 0.08)
			DCSP.run.last_move = nil
			return true
		end
	end
	if not largo_in_song and not is_invoker and not is_bex then
	-- Dedicated per-hero combat brain (ported from upstream v3.0). It casts the hero's
	-- signature spell sequence; the generic caster below is the fallback when it has nothing.
	if DCSP.fight.hero_brain_step then
		local ok_hb, hb_fired, hb_cp, hb_inst = pcall(DCSP.fight.hero_brain_step, hero, ctx, spell_user_enabled)
		if ok_hb and hb_fired then
			DCSP.log("brain", hkl, "units", #units, opts.kiting and "(kite)" or "")
			if hb_inst and (on_the_move or opts.kiting) then
				return false
			end
			DCSP.run.next_order = DCSP.now() + (on_the_move and math.max(0.05, (hb_cp or 0.15) + 0.06) or ((hb_cp or 0.15) + 0.10))
			DCSP.run.last_move = nil
			return true
		end
	end
	for _, ab in ipairs(DCSP.fight.combo_order(hero)) do
		if spell_user_enabled(ab) and DCSP.fight.cast_spell(ab, ctx) then
			local cp = Ability.GetCastPoint(ab, false) or Ability.GetCastPoint(ab, true) or 0
			local flags = Ability.GetBehavior(ab, false) or Ability.GetBehavior(ab, true) or 0
			local instant_nt = cp <= 0.03 and has_flag(flags, NO_TARGET)
			DCSP.log("cast", Ability.GetName(ab), "units", #units, opts.kiting and "(kite)" or "")
			if instant_nt and (on_the_move or opts.kiting) then
				-- Instant no-target spell (Whirling Death, Phase/buffs, etc.): don't pause our kite movement!
				return false
			end
			DCSP.run.next_order = DCSP.now() + (on_the_move and math.max(0.05, cp + 0.06) or (cp + 0.12))
			DCSP.run.last_move = nil
			return true
		end
	end
	end -- not largo_in_song

	if DCSP.ui.items:Get() then
		for _, item in ipairs(DCSP.fight.items_in_order(hero, allowed_item)) do
			local spec, iname = DCSP.fight.item_spec(item)
			local role = spec and spec.role
			local is_instant_aoe = role == "heal" or role == "buff" or role == "self"
				or iname == "item_shivas_guard" or iname == "item_blade_mail"
				or iname == "item_crimson_guard" or iname == "item_pipe" or iname == "item_guardian_greaves"
				or iname == "item_veil_of_discord" or iname == "item_crellas_crozier"
			if role and (not on_the_move or is_instant_aoe) and DCSP.fight.use_item(item, ctx) then
				DCSP.log("item", iname)
				if on_the_move and is_instant_aoe then return false end
				DCSP.run.next_order = DCSP.now() + 0.08
				return true
			end
		end
	end
	if not largo_in_song and focus and not on_the_move and not no_attack then
		-- an attack order restarts the swing, so it only goes out for a new target or a hero gone idle
		local last = DCSP.run.last_move
		local idle = not NPC.IsAttacking(hero) and not NPC.IsRunning(hero)
		if not (last and last.attack_target == focus.npc and (DCSP.now() < last.until_t or not idle)) then
			DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, focus.npc)
			DCSP.run.last_move = {attack_target = focus.npc, pos = Entity.GetAbsOrigin(focus.npc), until_t = DCSP.now() + 3}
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
		if DCSP.fight.kotl_check_release and DCSP.fight.kotl_check_release(hero, DCSP.fight.enemies(hero, pos_c, 500), DCSP.TAG, DCSP.ext.enabled(), DCSP.shared.danger_at) then
			return
		end
		if DCSP.fight.bex_check_shriek_stop and DCSP.fight.bex_check_shriek_stop(hero, DCSP.fight.enemies(hero, pos_c, 1050), DCSP.TAG, DCSP.ext.enabled(), DCSP.shared.danger_at) then
			return
		end
	end
	if DCSP.fight.busy(hero) then return end
	-- FINALE phase 3 (last seconds of the clock): no dodging orders, we go in
	if DCSP.run.finale_commit_until and DCSP.now() < DCSP.run.finale_commit_until then return end
	-- Never stop to cast spells while R'shan is closing in! Pure movement toward the exit saves our life.
	local _, rpos_dc, rdist_dc = DCSP.plates.find_roshan(hero)
	if rpos_dc and rdist_dc < 1200 then return end
	local pos = Entity.GetAbsOrigin(hero)
	local units = DCSP.fight.enemies(hero, pos, 1200)
	if #units == 0 then return end
	local t = DCSP.now()
	local hx, hy = pos.x, pos.y
	local hp = hp_frac(hero)
	local plan_entry = DCSP.HERO_PLAN[DCSP.hero_key(hero)]
	local is_caster = not (plan_entry and plan_entry.attacker)
	local ctx = DCSP.fight.context(hero, units, DCSP.fight.nearest(hx, hy, units), DCSP.TAG, DCSP.ext.enabled())
	ctx.caster = is_caster
	ctx.kiting = true
	ctx.dodge_only = true

	-- Let Largo keep strumming instant Rhapsody songs (heal/speed/dmg) while dodging!
	if DCSP.hero_key(hero):lower():find("largo", 1, true) ~= nil and DCSP.fight.largo_step then
		local ls = DCSP.fight.largo_step(hero, ctx)
		if ls == "song" then return end
	end
	-- Invoker: panic Ghost Walk escape when critical HP & surrounded
	if DCSP.hero_key(hero):lower():find("invoker", 1, true) ~= nil and DCSP.fight.invoker_step then
		local inv_s = DCSP.fight.invoker_step(hero, ctx)
		if inv_s then return end
	end

	-- 1) Always allow instant no-turn defensive, heal, buff, self, and AoE items while dodging
	if DCSP.ui.items:Get() then
		for _, item in ipairs(DCSP.fight.items_in_order(hero, allowed_item)) do
			local spec, iname = DCSP.fight.item_spec(item)
			local role = spec and spec.role
			local dodge_ok = role == "heal" or role == "buff" or role == "self"
				or iname == "item_shivas_guard" or iname == "item_veil_of_discord" or iname == "item_crellas_crozier"
			if dodge_ok and DCSP.fight.use_item(item, ctx) then
				DCSP.log("item", iname, "while dodging")
				return
			end
		end
	end

	-- 2) Instant no-turn spells + saves / zero-delay self-buffs never break the dodge
	for _, ab in ipairs(DCSP.fight.hero_spells(hero)) do
		if not spell_user_enabled(ab) then goto continue end
		local flags = Ability.GetBehavior(ab, false) or Ability.GetBehavior(ab, true) or 0
		local info = DCSP.fight.spell_info(ab)
		local cp = Ability.GetCastPoint(ab, false) or Ability.GetCastPoint(ab, true) or 0
		local no_turn = has_flag(flags, NO_TARGET) and (has_flag(flags, IMMEDIATE) or cp <= 0.05)
		local self_quick = info and (info.kind == "save" or info.kind == "self") and cp <= 0.22
		if info and ((no_turn and (info.kind == "around" or info.kind == "buff" or info.kind == "toggle")) or self_quick) then
			if DCSP.fight.cast_spell(ab, ctx) then
				DCSP.log("cast", Ability.GetName(ab), "while dodging")
				return
			end
		end
		::continue::
	end

	-- 3) Quick kite-cast for casters (and fast spells <= 0.28s) under our internal dodger when NOT standing
	--    inside ground danger (avoid interrupting external Umbrella dodger mid-evasion where danger_at isn't populated).
	if not DCSP.ext.enabled() and hp > 0.30 and t >= (DCSP.run.next_fast_dodge_cast or 0) then
		local standing_danger = DCSP.shared.danger_at and (DCSP.shared.danger_at(hx, hy) or 0) or 0
		if standing_danger <= 0.1 then
			local adj = 0
			for _, u in ipairs(units) do
				local ar = NPC.GetAttackRange(u.npc) or 150
				local u_ranged = u.ranged ~= nil and u.ranged or (ar > 260)
				local u_reach = u.reach or (ar + (u.hull or 24))
				if not u_ranged and DCSP.fight.dist(hx, hy, u.x, u.y) < u_reach + 45 then
					adj = adj + (u.threat or u.weight or 1)
				end
			end
			if adj <= (is_caster and 3.0 or 1.8) then
				ctx.max_cast_point = is_caster and 0.30 or 0.20
				for _, ab in ipairs(DCSP.fight.hero_spells(hero)) do
					if spell_user_enabled(ab) and DCSP.fight.cast_spell(ab, ctx) then
						DCSP.run.next_fast_dodge_cast = t + 0.55
						DCSP.log("cast", Ability.GetName(ab), "on the run")
						return
					end
				end
			end
		end
	end
end

-- sustain between fights, so the next pack starts on full health
function DCSP.sustain(hero)
	-- Hero modules may have a proactive out-of-combat cast (Arc Warden's Runic Infusion).
	for _, hs in ipairs(DCSP.shared.hero_idle_steps or {}) do
		if hs.match(hero) and hs.step(hero) then
			DCSP.run.next_order = DCSP.now() + 0.15
			return true
		end
	end
	-- Base-class override for proactive out-of-combat casts.
	local behavior = DCSP.fight.hero_behavior and DCSP.fight.hero_behavior(hero)
	if behavior and behavior.idle_step and behavior:idle_step(hero, DCSP.now()) then
		DCSP.run.next_order = DCSP.now() + 0.15
		return true
	end
	local hkl = DCSP.hero_key(hero):lower()
	if hkl:find("largo", 1, true) ~= nil and DCSP.fight.largo_idle then
		if DCSP.fight.largo_idle(hero, DCSP.TAG, DCSP.ext.enabled()) then
			DCSP.run.next_order = DCSP.now() + 0.08
			return true
		end
	elseif hkl:find("invoker", 1, true) ~= nil and DCSP.fight.invoker_auto_orbs then
		DCSP.fight.invoker_auto_orbs(hero, DCSP.TAG, DCSP.ext.enabled())
	end
	if not DCSP.ui.items:Get() then return false end
	-- Stop Armlet/Brooch drain once no enemy is around; in combat use_item only turns them on.
	if DCSP.fight.toggle_off_idle and DCSP.fight.toggle_off_idle(hero) then
		DCSP.run.next_order = DCSP.now() + 0.2
		return true
	end
	local ctx = DCSP.fight.context(hero, {}, nil, DCSP.TAG, DCSP.ext.enabled())
	for _, item in ipairs(DCSP.fight.items_in_order(hero, allowed_item)) do
		local spec, iname = DCSP.fight.item_spec(item)
		if spec and spec.role == "heal" and DCSP.fight.use_item(item, ctx) then
			DCSP.log("sustain", iname)
			DCSP.run.next_order = DCSP.now() + 0.15
			return true
		end
	end
	return false
end
--#endregion

-- shared with the other Self-Play modules
DCSP.engage_limit = engage_limit
DCSP.crowd_weight = crowd_weight
DCSP.RING = RING
DCSP.hp_frac = hp_frac
DCSP.captain_or_boss_alive = captain_or_boss_alive
DCSP.spot = spot
DCSP.mark_ground = mark_ground
DCSP.closed_cost = closed_cost
DCSP.combat_step = combat_step
DCSP.dodge_cast = dodge_cast
end
