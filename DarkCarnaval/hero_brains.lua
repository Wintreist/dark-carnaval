-- Hero brains ported from upstream dark-carnival-v3.0.
-- Decision/casting logic only: movement, items and general combat stay in selfplay/combat.lua.
-- Each hero brain is tried before the generic spell loop and returns true when it cast something.
return function(env)
	local __require = env.require
	local fight = __require("assets.fight")
	local DEV = __require("assets.dev")

	local function log(...) if DEV and DEV.log then DEV.log(...) end end
	local function think_log() end
	local __hero_channel_like = env.hero_channel_like or function() return false end
	local function fighting_range(ctx)
		return NPC.GetAttackRange(ctx.hero) + NPC.GetAttackRangeBonus(ctx.hero) + 250
	end
	local function precious_ok(ctx)
		local heavy = 0
		for _, u in ipairs(ctx.units or {}) do
			if u.big or u.hero then return true end
			if (u.hits_to_kill or 99) > 2.2 then heavy = heavy + 1 end
		end
		return heavy >= 4 or #(ctx.units or {}) >= 6
	end
	local function attack_damage(hero)
		return (NPC.GetMinDamage(hero) or 0) + (NPC.GetBonusDamage(hero) or 0)
	end

	local origin, dist = fight.origin, fight.dist
	local function has(flags, bit) return flags % (bit * 2) >= bit end
	local function special(ability, keys)
		local level = math.max(1, Ability.GetLevel(ability))
		for _, key in ipairs(keys) do
			local v = Ability.GetLevelSpecialValueFor(ability, key, level)
			if v and v > 0 then return v end
		end
		return 0
	end

	local sent = {}
	local function mark(ab) sent[Entity.GetIndex(ab)] = GameRules.GetGameTime() end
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
		return Ability.IsCastable(ability, NPC.GetMana(hero))
	end

	local function cast_point(ability, x, y, ctx)
		Ability.CastPosition(ability, Vector(x, y, Entity.GetAbsOrigin(ctx.hero).z), false, ctx.push == true, true, ctx.tag)
		mark(ability)
		return true
	end

	local function cast_vector(ability, sx, sy, ex, ey, ctx)
		local player = ctx.player or Players.GetLocal()
		if not player then return false end
		local hz = Entity.GetAbsOrigin(ctx.hero).z
		local sp, ep = Vector(sx, sy, hz), Vector(ex, ey, hz)
		local push = ctx.push == true
		local v_ord = (Enum and Enum.UnitOrder and Enum.UnitOrder.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION) or 30
		Player.PrepareUnitOrders(player, v_ord, nil, ep, ability,
			Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, ctx.hero, false, false, push, true, ctx.tag)
		Player.PrepareUnitOrders(player, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION, nil, sp, ability,
			Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, ctx.hero, false, false, push, true, ctx.tag)
		mark(ability)
		return true
	end

	local B_HIDDEN, B_PASSIVE, B_NO_TARGET, B_UNIT, B_POINT, B_AOE = 1, 2, 4, 8, 16, 32
	local B_TOGGLE, B_DIRECTIONAL, B_ATTACK = 512, 1024, 131072
	local B_VECTOR = (Enum and Enum.AbilityBehavior and Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_VECTOR_TARGETING) or 1073741824
	local B_AUTOCAST = (Enum and Enum.AbilityBehavior and Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_AUTOCAST) or 4096
	local TEAM_FRIENDLY_BIT, TEAM_ENEMY_BIT = 1, 2
	local INVULNERABLE = Enum.ModifierState.MODIFIER_STATE_INVULNERABLE
	local OUT_OF_GAME = Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME
	local MAGIC_IMMUNE = Enum.ModifierState.MODIFIER_STATE_MAGIC_IMMUNE
	local SILENCED = Enum.ModifierState.MODIFIER_STATE_SILENCED
	local MUTED = Enum.ModifierState.MODIFIER_STATE_MUTED
	local HEXED = Enum.ModifierState.MODIFIER_STATE_HEXED
	local ROOTED = Enum.ModifierState.MODIFIER_STATE_ROOTED
	local DISARMED = Enum.ModifierState.MODIFIER_STATE_DISARMED
	local rd = { shared = {} }

-- ===== hero-brains-core-013.lua =====
--#region Hero Brains Core
-- Shared helpers, generic AutoCast enforcer, 60 Hz channel-cancel safety guard, controllable
-- summon/clone micro dispatcher, and hero brain registry (all 32 Dark Carnival Act 2 heroes
-- live in modular files 11..16 with zero extra top-level locals).
local hb = {
	DISPATCH = {},
	-- Our own modules are better for these heroes, so the upstream brain never runs for them.
	-- The generic caster still calls their registered ability hooks (Axe Culling/Helix/Hunger,
	-- LC Odds/PTA/Arena, Sniper grenade/headshot/shrapnel/take aim + Assassinate gate,
	-- Dark Seer Vacuum/Vector Wall/Ion Shell, Venomancer Gale/Kiss/Ward/Plague).
	-- Every other hero below is owned by the upstream brain; conflicting module hooks for
	-- CM, Arc Warden, Kunkka and Troll Warlord were removed instead of being blocked.
	BLOCK = { axe = true, legion_commander = true, sniper = true, dark_seer = true, venomancer = true },
	vac_x = nil, vac_y = nil, vac_t = -99,
	acorn_x = nil, acorn_y = nil, acorn_t = -99,
	ward_x = nil, ward_y = nil, ward_t = -99,
	shrap_x = nil, shrap_y = nil, shrap_t = -99,
	mine_x = nil, mine_y = nil, mine_t = -99,
	stance_t = -99,
	last_ac_t = -99,
	last_cane_t = -99,
	chan_stop_t = -99,
	arctic_ff_t = -99,
	arctic_steer_t = -99,
	clone_micro_t = -99,
	clone_atk_t = -99,
	clone_target = {},
	aw_rune_spawn_t = -99,
	summon_micro_t = -99,
	summon_target = {},
	troll_hatchet_t = -99,
}

function hb.reset()
	hb.vac_x, hb.vac_y, hb.vac_t = nil, nil, -99
	hb.acorn_x, hb.acorn_y, hb.acorn_t = nil, nil, -99
	hb.ward_x, hb.ward_y, hb.ward_t = nil, nil, -99
	hb.shrap_x, hb.shrap_y, hb.shrap_t = nil, nil, -99
	hb.mine_x, hb.mine_y, hb.mine_t = nil, nil, -99
	hb.stance_t = -99
	hb.last_ac_t = -99
	hb.last_cane_t = -99
	hb.chan_stop_t = -99
	hb.arctic_ff_t = -99
	hb.arctic_steer_t = -99
	hb.clone_micro_t = -99
	hb.clone_atk_t = -99
	hb.clone_target = {}
	hb.aw_rune_spawn_t = -99
	fight.aw_rune_spawn_t = nil
	hb.summon_micro_t = -99
	hb.summon_target = {}
	hb.troll_hatchet_t = -99
	hb.medic_windup_t = -99
end

function hb.valid_ab(ab)
	if not ab then return false end
	if Entity.IsAbility then
		local ok, is_a = pcall(Entity.IsAbility, ab)
		if not (ok and is_a) then return false end
	end
	return true
end

function hb.find_ab(hero, names, allow_fn)
	for i = 1, #names do
		local ab = NPC.GetAbility(hero, names[i])
		if hb.valid_ab(ab) then
			if allow_fn and allow_fn(ab) == false then return nil end
			return ab
		end
	end
	return nil
end

function hb.ready_ok(hero, ab, ctx)
	if not ab or not ready(hero, ab) then return false end
	local cp = Ability.GetCastPoint(ab, false) or Ability.GetCastPoint(ab, true) or 0
	if ctx and ctx.max_cast_point and cp > ctx.max_cast_point then return false end
	return true, cp
end

function hb.ab_beh(ab)
	return Ability.GetBehavior(ab, false) or Ability.GetBehavior(ab) or 0
end

function hb.ab_range(hero, ab, fallback)
	local base = Ability.GetCastRange(ab) or 0
	if base <= 0 then base = fallback or 0 end
	return base > 0 and (base + (NPC.GetCastRangeBonus(hero) or 0)) or 0
end

function hb.has_mod(hero, mod_name)
	return NPC.HasModifier(hero, mod_name)
end

function hb.enemies_in(units, px, py, r)
	local n, score = 0, 0
	local r2 = r * r
	for i = 1, #units do
		local u = units[i]
		local dx, dy = u.x - px, u.y - py
		if dx * dx + dy * dy <= r2 then
			n = n + 1
			score = score + (u.weight or 1)
		end
	end
	return n, score
end

function hb.best_ally(hero, rng, mode, units)
	local hx, hy = origin(hero)
	local team = Entity.GetTeamNum(hero)
	local all_h = fight.heroes()
	local best, best_v = nil, -99999
	for i = 1, #all_h do
		local a = all_h[i]
		if a ~= hero and Entity.IsAlive(a) and not Entity.IsDormant(a) and not NPC.IsIllusion(a)
			and Entity.GetTeamNum(a) == team then
			local ax, ay = origin(a)
			local d = dist(hx, hy, ax, ay)
			if rng <= 0 or d <= rng + 40 then
				local ahp = Entity.GetHealth(a) / math.max(1, Entity.GetMaxHealth(a))
				if mode == "hurt" then
					local sc = (1.0 - ahp) * 100 - d * 0.01
					if sc > best_v then best_v, best = sc, a end
				elseif mode == "mana" then
					local mxm = NPC.GetMaxMana(a) or 0
					if mxm > 0 then
						local amp = (NPC.GetMana(a) or 0) / mxm
						local sc = (1.0 - amp) * 100 - d * 0.01
						if sc > best_v then best_v, best = sc, a end
					end
				elseif mode == "frontline" then
					local near_n = units and hb.enemies_in(units, ax, ay, 420) or 0
					local sc = near_n * 10 + (1.0 - ahp) * 5 - d * 0.005
					if sc > best_v then best_v, best = sc, a end
				end
			end
		end
	end
	return best
end

function hb.hero_forward(hero)
	local ok_r, rot = pcall(Entity.GetRotation, hero)
	if not (ok_r and rot and rot.GetForward) then return nil, nil end
	local ok_f, fwd = pcall(rot.GetForward, rot)
	if not (ok_f and fwd) then return nil, nil end
	local fl = math.sqrt(fwd.x * fwd.x + fwd.y * fwd.y)
	if fl < 0.001 then return nil, nil end
	return fwd.x / fl, fwd.y / fl
end

function hb.cast_nt(ab, ctx)
	local cp = Ability.GetCastPoint(ab, false) or Ability.GetCastPoint(ab, true) or 0
	local flags = hb.ab_beh(ab)
	Ability.CastNoTarget(ab, false, ctx.push == true, true, ctx.tag)
	mark(ab)
	return true, cp, (cp <= 0.03 and has(flags, B_NO_TARGET))
end

function hb.cast_tgt(ab, tgt, ctx)
	local cp = Ability.GetCastPoint(ab, false) or Ability.GetCastPoint(ab, true) or 0
	Ability.CastTarget(ab, tgt, false, ctx.push == true, true, ctx.tag)
	mark(ab)
	return true, cp, false
end

function hb.cast_pos(ab, x, y, ctx)
	local cp = Ability.GetCastPoint(ab, false) or Ability.GetCastPoint(ab, true) or 0
	cast_point(ab, x, y, ctx)
	return true, cp, false
end

function hb.cast_vec(ab, sx, sy, ex, ey, ctx)
	local cp = Ability.GetCastPoint(ab, false) or Ability.GetCastPoint(ab, true) or 0
	if cast_vector(ab, sx, sy, ex, ey, ctx) then
		return true, cp, false
	end
	return false
end

-- Vector-targeted UNIT spell (e.g. Marci Rebound / marci_companion_run):
-- sends VECTOR_TARGET_POSITION to landing point (ex, ey), then CAST_TARGET on anchor unit `tgt`.
function hb.cast_vec_tgt(ab, tgt, ex, ey, ctx)
	local player = ctx.player or Players.GetLocal()
	if not (player and tgt) then return false end
	local cp = Ability.GetCastPoint(ab, false) or Ability.GetCastPoint(ab, true) or 0
	local hz = Entity.GetAbsOrigin(ctx.hero).z
	local ep = Vector(ex, ey, hz)
	local push = ctx.push == true
	local v_ord = (Enum and Enum.UnitOrder and Enum.UnitOrder.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION) or 30
	Player.PrepareUnitOrders(player, v_ord, nil, ep, ab,
		Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, ctx.hero, false, false, push, true, ctx.tag)
	Player.PrepareUnitOrders(player, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, tgt, Vector(0, 0, 0), ab,
		Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, ctx.hero, false, false, push, true, ctx.tag)
	mark(ab)
	return true, cp, false
end

-- Generic AutoCast enforcer for attack-modifier heroes (Mirana Celestial Quiver, Slark Saltwater Shiv, Kunkka Tidebringer, etc.)
-- Skips alt-cast mobility/point spells (e.g. Lina Dragon Wings alt-cast dive, Hoodwink Acorn, Snapfire Cookie)!
hb.SKIP_AUTOCAST = {
	"dragon_slave", "acorn_shot", "firesnap_cookie", "culling_blade", "grapple", "spear",
	"timber_chain", "celestial_hammer", "rebound", "companion_run", "blast_off", "suicide",
}

function fight.ensure_autocasts(hero, ctx)
	if not hero or not Entity.IsAlive(hero) or NPC.HasState(hero, SILENCED) then return false end
	local t = GameRules.GetGameTime()
	if t < hb.last_ac_t then hb.last_ac_t = -99 end
	if t - hb.last_ac_t < 1.0 then return false end
	if (ctx and ctx.mana or 1) < 0.12 then return false end
	hb.last_ac_t = t
	if not Ability.GetAutoCastState or not Ability.ToggleMod then return false end
	for i = 0, 9 do
		local ab = NPC.GetAbilityByIndex(hero, i)
		if hb.valid_ab(ab) and (Ability.GetLevel(ab) or 0) > 0 and not Ability.IsHidden(ab) then
			local beh = hb.ab_beh(ab)
			if type(B_AUTOCAST) == "number" and B_AUTOCAST > 0 and has(beh, B_AUTOCAST) then
				local ok_n, an = pcall(Ability.GetName, ab)
				local anl = (ok_n and type(an) == "string") and an:lower() or ""
				local skip_ac = false
				for si = 1, #hb.SKIP_AUTOCAST do
					if anl:find(hb.SKIP_AUTOCAST[si], 1, true) then skip_ac = true; break end
				end
				if skip_ac then
					-- Ensure dangerous dive alt-cast (e.g. Lina Dragon Wings) stays OFF!
					local ok_s, st = pcall(Ability.GetAutoCastState, ab)
					if ok_s and st and anl:find("dragon_slave", 1, true) then
						pcall(Ability.ToggleMod, ab, false, ctx and ctx.push == true or false, true, (ctx and ctx.tag) or "dc_ac")
						return true
					end
				else
					local ok_s, st = pcall(Ability.GetAutoCastState, ab)
					if ok_s and not st then
						pcall(Ability.ToggleMod, ab, false, ctx and ctx.push == true or false, true, (ctx and ctx.tag) or "dc_ac")
						return true
					end
				end
			end
		end
	end
	return false
end

-- 60 Hz safety cancel / early release / steering for channeled spells (CM + Arctic Coat, Hoodwink, Snapfire, Mirana, Windranger, Oracle)
function fight.check_channel_stop(hero, tag, push, danger_fn)
	if not hero or not Entity.IsAlive(hero) then return false end
	local hname = (NPC.GetUnitName(hero) or ""):lower()
	local is_cm_ff = hname:find("crystal_maiden", 1, true) and (NPC.HasModifier(hero, "modifier_crystal_maiden_freezing_field")
		or NPC.HasModifier(hero, "modifier_crystal_maiden_freezing_field_dc"))
	if not NPC.IsChannellingAbility(hero) and not is_cm_ff then return false end
	local t = GameRules.GetGameTime()
	if t < hb.chan_stop_t then hb.chan_stop_t = -99 end
	if t < hb.arctic_steer_t then hb.arctic_steer_t = -99 end
	if t - hb.chan_stop_t < 0.12 then return false end

	local pos = Entity.GetAbsOrigin(hero)
	local hx, hy = pos.x, pos.y
	local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
	local in_hazard = danger_fn and (danger_fn(hx, hy) or 0) > 0
	local magic_imm = NPC.HasState(hero, MAGIC_IMMUNE)

	-- 1) Crystal Maiden: Freezing Field stop + Arctic Coat blizzard steering!
	if hname:find("crystal_maiden", 1, true) then
		local has_arctic = hb.has_mod(hero, "modifier_item_dark_carnival_relic_arctic_coat")
		local arctic = has_arctic or (t - (hb.arctic_ff_t or -99)) < 11.0
		local units = fight.enemies(hero, pos, arctic and 1500 or 950)
		local stop_ab = NPC.GetAbility(hero, "crystal_maiden_freezing_field_stop_dc")
			or NPC.GetAbility(hero, "crystal_maiden_freezing_field_stop")
		if hb.valid_ab(stop_ab) and not Ability.IsHidden(stop_ab) and ready(hero, stop_ab) then
			if in_hazard or (hp < 0.30 and not magic_imm) or (#units == 0) then
				Ability.CastNoTarget(stop_ab, false, push == true, true, tag or "dc_chan")
				mark(stop_ab)
				hb.chan_stop_t = t
				local why_cm = in_hazard and "опасность под ногами" or (#units == 0 and "нет врагов рядом" or "критически мало HP")
				log("chan_stop: CM freezing_field", why_cm)
				if rd and rd.shared and rd.shared.think_log then
					rd.shared.think_log("CHAN", "cm_ff", "60Hz Прервал Freezing Field | причина: " .. why_cm, 1.0)
				end
				return true
			end
		end
		-- Arctic Coat souvenir: right-clicking moves the Freezing Field cloud at 400 MS without breaking channel!
		if has_arctic and #units > 0 and (t - (hb.arctic_steer_t or -99)) >= 0.28 then
			local sx, sy = fight.best_circle(hx, hy, units, 620, 1450, 0.35)
			if sx then
				local player = Players.GetLocal()
				if player then
					Player.PrepareUnitOrders(player, Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil,
						Vector(sx, sy, pos.z), nil, Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY,
						hero, false, false, push == true, true, tag or "dc_chan")
					hb.arctic_steer_t = t
				end
			end
		end
		return false
	end

	-- 2) Hoodwink: Sharpshooter early release (fires charged arrow AND frees movement!)
	if hname:find("hoodwink", 1, true) then
		local rel = NPC.GetAbility(hero, "hoodwink_sharpshooter_release")
		if hb.valid_ab(rel) and not Ability.IsHidden(rel) and ready(hero, rel) then
			local units = fight.enemies(hero, pos, 340)
			if in_hazard or hp < 0.34 or #units > 0 then
				Ability.CastNoTarget(rel, false, push == true, true, tag or "dc_chan")
				mark(rel)
				hb.chan_stop_t = t
				log("chan_stop: Hoodwink sharpshooter_release")
				if rd and rd.shared and rd.shared.think_log then
					rd.shared.think_log("CHAN", "hw_ss", "60Hz Досрочно выпустил Sharpshooter (опасность/ближний враг)", 1.0)
				end
				return true
			end
		end
		return false
	end

	-- 3) Snapfire / Mirana (Starcaller's Sight) / Windranger (Powershot) / Oracle (Fortune's End):
	--    stop channel on lethal ground hazard or melee swarm at low HP!
	if hname:find("snapfire", 1, true) or hname:find("mirana", 1, true)
		or hname:find("windrunner", 1, true) or hname:find("oracle", 1, true) then
		local units = fight.enemies(hero, pos, 290)
		if in_hazard or (hp < 0.30 and not magic_imm) or (#units > 0 and hp < 0.50) then
			local player = Players.GetLocal()
			if player then
				Player.PrepareUnitOrders(player, Enum.UnitOrder.DOTA_UNIT_ORDER_STOP, nil, Vector(0, 0, 0), nil,
					Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, hero, false, false, push == true, true, tag or "dc_chan")
				hb.chan_stop_t = t
				log("chan_stop:", hname)
				if rd and rd.shared and rd.shared.think_log then
					rd.shared.think_log("CHAN", "stop:" .. hname, "60Hz Отменил ченнел (" .. hname:gsub("^npc_dota_hero_", "") .. ") из-за угрозы/лоу-HP", 1.0)
				end
				return true
			end
		end
	end
	return false
end

-- Pick highest-value attack target for clones & controllable summons:
-- prio_destroy (Ice Spire / Nether Ward / Tombstone / Vessel) > boss > focus > nearest enemy.
function hb.pick_summon_focus(sx, sy, units, pref_focus)
	local best, best_sc = nil, -1e9
	for i = 1, #units do
		local u = units[i]
		if u and u.npc and Entity.IsAlive(u.npc) and not Entity.IsDormant(u.npc) then
			local d = dist(sx, sy, u.x, u.y)
			local sc = (u.prio_destroy and 6000 or 0)
				+ (u.big and 2500 or 0)
				+ (u.hero and 1800 or 0)
				+ ((pref_focus and pref_focus.npc == u.npc) and 900 or 0)
				+ (u.weight or 1) * 80
				- d * 0.9
			if sc > best_sc then
				best_sc, best = sc, u
			end
		end
	end
	return best
end

-- Check whether an NPC is our controllable combat summon/illusion (Chaotic Sacrifice Golem,
-- Dark Seer Pocket Mirror / Wall illusions, Manta illusions, Warlock Golems, Forged Spirits, etc.)
function hb.is_my_summon(hero, npc, pid)
	if not npc or npc == hero or not Entity.IsAlive(npc) or Entity.IsDormant(npc) then return false end
	if Entity.GetTeamNum(npc) ~= Entity.GetTeamNum(hero) then return false end
	local un = (NPC.GetUnitName(npc) or ""):lower()
	if un == "" or un:find("arc_warden", 1, true) or un:find("ward", 1, true)
		or un:find("courier", 1, true) or un:find("mine", 1, true) or un:find("trap", 1, true)
		or un:find("dummy", 1, true) or un:find("thinker", 1, true) then
		return false
	end
	local is_mine = (Entity.GetOwner(npc) == hero)
	if not is_mine and Entity.OwnedBy then
		local ok_o, ob = pcall(Entity.OwnedBy, npc, hero)
		if ok_o and ob then is_mine = true end
	end
	if not is_mine and pid and Entity.IsControllableByPlayer then
		local ok_c, ctrl = pcall(Entity.IsControllableByPlayer, npc, pid)
		if ok_c and ctrl then is_mine = true end
	end
	if not is_mine then return false end
	if NPC.IsIllusion(npc) then return true end
	if un:find("golem", 1, true) or un:find("bear", 1, true) or un:find("wolf", 1, true)
		or un:find("eidolon", 1, true) or un:find("forged_spirit", 1, true) or un:find("necronomicon", 1, true)
		or un:find("wingman", 1, true) or un:find("boar", 1, true) or un:find("hawk", 1, true)
		or un:find("familiar", 1, true) or un:find("spider", 1, true) then
		return true
	end
	return false
end

-- Parallel controllable summon & clone micro (runs every combat tick without blocking main hero!):
-- handles Arc Warden Tempest Double (full spells + items + runes + attack + kiting) AND generic controllable
-- summons (Chaotic Sacrifice Golem, Riftshadow Crystal clone, Dark Seer Pocket Mirror illusions, Manta, Warlock Golems).
function fight.micro_summons(hero, ctx)
	if not hero or not ctx then return false end
	local hname = (NPC.GetUnitName(hero) or ""):lower()
	if hname:find("arc_warden", 1, true) and hb.arc_warden_micro_clone then
		hb.arc_warden_micro_clone(hero, ctx)
	end
	local t = GameRules.GetGameTime()
	if t < hb.summon_micro_t then hb.summon_micro_t = -99 end
	if t - hb.summon_micro_t < 0.35 then return false end
	hb.summon_micro_t = t
	local player = ctx.player or Players.GetLocal()
	if not player then return false end
	local pid = Player.GetPlayerID and Player.GetPlayerID(player) or nil
	local base_units = ctx.units or {}
	local base_focus = ctx.focus
	for _, npc in ipairs(fight.world()) do
		if hb.is_my_summon(hero, npc, pid) then
			local sx, sy = origin(npc)
			local s_units = base_units
			if #s_units == 0 then
				s_units = fight.enemies(hero, Entity.GetAbsOrigin(npc), 1600)
			end
			local tgt = hb.pick_summon_focus(sx, sy, s_units, base_focus)
			if tgt and tgt.npc then
				local nidx = Entity.GetIndex(npc)
				local tidx = Entity.GetIndex(tgt.npc)
				local prev = hb.summon_target[nidx]
				-- Retarget immediately if idle OR if a higher-priority target (Ice Spire / Boss) appeared!
				if (not NPC.IsAttacking(npc)) or (prev ~= tidx and (tgt.prio_destroy or tgt.big)) then
					hb.summon_target[nidx] = tidx
					pcall(Player.AttackTarget, player, npc, tgt.npc, false, false, true, ctx.tag)
				end
			end
		end
	end
	return false
end

-- Independent high-frequency summon/clone tick called from selfplay_on_update_body():
-- ensures Arc Warden's Tempest Double & controllable summons are ALWAYS commanded even while
-- the main hero is dodging, swinging, moving between packs, channeling, or DEAD!
function fight.micro_summons_tick(hero, tag, push, danger_fn)
	if not hero then return false end
	local t = GameRules.GetGameTime()
	local hname = (NPC.GetUnitName(hero) or ""):lower()
	local is_aw = hname:find("arc_warden", 1, true) ~= nil
	local min_dt = is_aw and 0.14 or 0.35
	if t < (hb._tick_micro_t or -99) then hb._tick_micro_t = -99 end
	if t - (hb._tick_micro_t or -99) < min_dt then return false end
	hb._tick_micro_t = t
	local pos = Entity.GetAbsOrigin(hero)
	local units = pos and fight.enemies(hero, pos, 1800) or {}
	local focus = nil
	if #units > 0 and pos then
		focus = hb.pick_summon_focus(pos.x, pos.y, units, nil)
	end
	local ctx = {
		hero = hero,
		player = Players.GetLocal(),
		units = units,
		focus = focus,
		big = (focus and (focus.big or focus.hero)) or #units >= 4,
		hp = Entity.IsAlive(hero) and (Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))) or 0,
		mana = Entity.IsAlive(hero) and (NPC.GetMana(hero) / math.max(1, NPC.GetMaxMana(hero))) or 0,
		tag = tag or "dc_micro",
		push = push == true,
		danger_fn = danger_fn,
	}
	return fight.micro_summons(hero, ctx)
end

--- Main dedicated hero combat brain entry point.
--- Returns: fired (boolean), cast_point (number), instant_nt (boolean)
function fight.hero_brain_step(hero, ctx, allow_fn)
	if not hero or not Entity.IsAlive(hero) or NPC.HasState(hero, SILENCED) or #ctx.units == 0 then
		return false, 0, false
	end
	fight.ensure_autocasts(hero, ctx)
	local hname = (NPC.GetUnitName(hero) or ""):lower()
	local key = hname:gsub("^npc_dota_hero_", ""):gsub("_dc$", "")
	-- Heroes where our own module is deliberately kept (DC-specific Culling Blade, Wall
	-- policy, Venomancer/Legion rules, Sniper Assassinate gate). Never let upstream override them.
	if hb.BLOCK[key] then return false, 0, false end
	local fn = hb.DISPATCH[key]
	if not fn then return false, 0, false end
	local fired, cp, inst = fn(hero, ctx, allow_fn)
	if fired then
		return true, cp or 0.15, inst == true
	end
	return false, 0, false
end

do
	local prev_reset = fight._reset_brains
	fight._reset_brains = function()
		if prev_reset then prev_reset() end
		hb.reset()
	end
end
--#endregion

-- ===== hero-arc-warden-014.lua =====
--#region Hero: Arc Warden
-- Dedicated Arc Warden brain + continuous Tempest Double clone controller:
--   * Bulletproof clone detection: NPC.IsTempestDouble + dynamic modifier scan (*tempest_double* / *riftshadow*) + owner/controllability check.
--   * Runs continuously from fight.micro_summons_tick (even while main hero dodges, orb-walks, channels, or is DEAD!).
--   * Magnetic Field (arc_warden_magnetic_field_dc): ALWAYS placed UNDER main hero/allies/clone (never on enemies!),
--     stacking charges with Double Bubble souvenir (item_dark_carnival_relic_double_bubble).
--   * Summon Runes (arc_warden_summon_runes_dc): spawns 2 power runes right next to hero (40u) so plates.grab_nearby_rune
--     instantly picks them up via DOTA_UNIT_ORDER_PICKUP_RUNE; clone can also grab runes near itself if main hero is dead/far!
--   * Flux (arc_warden_flux_dc): heals & buffs critically hurt main hero/ally when needed, else nukes & knocks back around focus!
--   * Clone uses ALL active items (slots 0..5 + neutral slot 16), retargets prio_destroy/bosses immediately, closes range, and kites at low HP.
--   * Souvenirs: Double Bubble, Flux Repulsor, Blastfire Wraith (auto-skips passive Spark Wraith), Attunement Core.

function hb.aw_is_my_double(hero, npc)
	if not npc or npc == hero or not Entity.IsAlive(npc) or Entity.IsDormant(npc) then return false end
	if Entity.GetTeamNum(npc) ~= Entity.GetTeamNum(hero) then return false end
	local un = (NPC.GetUnitName(npc) or ""):lower()
	if not un:find("arc_warden", 1, true) then return false end
	-- 1) Check ownership / player control FIRST so we never try to control a teammate's clone
	local is_mine = false
	local own = Entity.GetOwner(npc)
	if own == hero then
		is_mine = true
	elseif Entity.OwnedBy then
		local ok_o, ob = pcall(Entity.OwnedBy, npc, hero)
		if ok_o and ob then is_mine = true end
	end
	if not is_mine then
		local lp = Players.GetLocal()
		if lp and Entity.IsControllableByPlayer and Player.GetPlayerID then
			local ok_c, ctrl = pcall(Entity.IsControllableByPlayer, npc, Player.GetPlayerID(lp))
			if ok_c and ctrl then is_mine = true end
		end
	end
	if not is_mine and own ~= nil then return false end
	-- 2) Check Tempest Double / Riftshadow / Illusion identity (handles both vanilla & _dc modifiers!)
	if NPC.IsTempestDouble then
		local ok_td, is_td = pcall(NPC.IsTempestDouble, npc)
		if ok_td and is_td then return true end
	end
	if NPC.HasModifier(npc, "modifier_arc_warden_tempest_double")
		or NPC.HasModifier(npc, "modifier_arc_warden_tempest_double_dc")
		or NPC.HasModifier(npc, "modifier_item_dark_carnival_relic_riftshadow_crystal") then
		return true
	end
	if NPC.GetModifiers and Modifier and Modifier.GetName then
		local ok_m, mods = pcall(NPC.GetModifiers, npc)
		if ok_m and type(mods) == "table" then
			for i = 1, #mods do
				local ok_n, mn = pcall(Modifier.GetName, mods[i])
				if ok_n and type(mn) == "string" then
					local ml = mn:lower()
					if ml:find("tempest_double", 1, true) or ml:find("riftshadow", 1, true) then
						return true
					end
				end
			end
		end
	end
	-- 3) Any owned/controllable Arc Warden clone that isn't a plain Manta illusion
	if is_mine and not NPC.IsIllusion(npc) then
		return true
	end
	return false
end

function hb.aw_clone_order(player, clone, ord, target, pos, ab, ctx)
	local push = ctx.push == true
	local ok = pcall(Player.PrepareUnitOrders, player, ord, target, pos or Vector(0, 0, 0), ab,
		Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, clone, false, false, push, true, ctx.tag)
	if ok and ab then mark(ab) end
	return ok
end

hb.AW_CLONE_SELF_ITEMS = {
	"item_black_king_bar", "item_satanic", "item_crimson_guard", "item_pipe",
	"item_guardian_greaves", "item_mekansm", "item_manta", "item_shivas_guard",
	"item_blade_mail", "item_bloodstone", "item_phase_boots", "item_buckler",
	"item_boots_of_bearing", "item_dc_boots_of_bearing", "item_ancient_janggo",
	"item_dc_havoc_hammer", "item_havoc_hammer", "item_dc_ogre_seal_totem", "item_ogre_seal_totem",
	"item_dc_trickster_cloak", "item_dc_ofrenda", "item_caduceus", "item_bloodslinger",
	"item_dark_carnival_relic_shukuchi",
}
hb.AW_CLONE_TARGET_ITEMS = {
	"item_bloodthorn", "item_orchid", "item_sheepstick", "item_nullifier",
	"item_ethereal_blade", "item_dagon_5", "item_dagon_4", "item_dagon_3", "item_dagon_2", "item_dagon",
	"item_dc_devils_will", "item_rod_of_atos", "item_diffusal_blade", "item_disperser",
}
hb.AW_CLONE_POINT_ITEMS = {
	"item_gungir", "item_veil_of_discord", "item_crellas_crozier", "item_starforge", "item_fallen_sky",
}

function hb.aw_clone_use_items(player, clone, hero, hero_alive, units, focus, ctx)
	if NPC.HasState(clone, MUTED) then return false end
	local cx, cy = origin(clone)
	local cz = Entity.GetAbsOrigin(clone).z
	local chp = Entity.GetHealth(clone) / math.max(1, Entity.GetMaxHealth(clone))
	local cmana = NPC.GetMana(clone) or 0
	local inv = {}
	for slot = 0, 5 do
		local it = NPC.GetItemByIndex(clone, slot)
		if it and hb.valid_ab(it) then
			local ok_n, nm = pcall(Ability.GetName, it)
			if ok_n and nm and nm ~= "" then inv[nm] = it end
		end
	end
	local neut = NPC.GetItemByIndex(clone, 16)
	if neut and hb.valid_ab(neut) then
		local ok_n, nm = pcall(Ability.GetName, neut)
		if ok_n and nm and nm ~= "" then inv[nm] = neut end
	end

	-- Mjollnir / Solar Crest / Lotus shield on main hero (if alive & close) or clone
	for _, sname in ipairs({"item_mjollnir", "item_solar_crest", "item_lotus_orb"}) do
		local it = inv[sname]
		if it and ready(clone, it) and Ability.IsCastable(it, cmana) then
			local rng = hb.ab_range(clone, it, 800)
			local mod = (sname == "item_mjollnir" and "modifier_item_mjollnir_static")
				or (sname == "item_lotus_orb" and "modifier_item_lotus_orb_active")
				or "modifier_item_solar_crest_armor_addition"
			local tgt = nil
			if hero_alive and not NPC.HasModifier(hero, mod) then
				local hx, hy = origin(hero)
				if dist(cx, cy, hx, hy) <= rng then tgt = hero end
			end
			if not tgt and not NPC.HasModifier(clone, mod) then tgt = clone end
			if tgt then
				return hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, tgt, nil, it, ctx)
			end
		end
	end

	-- Instant self/team/AoE items
	for i = 1, #hb.AW_CLONE_SELF_ITEMS do
		local nm = hb.AW_CLONE_SELF_ITEMS[i]
		local it = inv[nm]
		if it and ready(clone, it) and Ability.IsCastable(it, cmana) then
			local ok_use = true
			if nm == "item_satanic" then ok_use = chp < 0.72
			elseif nm == "item_black_king_bar" then ok_use = chp < 0.60 or ctx.big
			elseif nm == "item_shivas_guard" then ok_use = hb.enemies_in(units, cx, cy, 850) >= 2 or ctx.big
			elseif nm == "item_blade_mail" or nm == "item_dc_havoc_hammer" or nm == "item_havoc_hammer" then
				ok_use = hb.enemies_in(units, cx, cy, 420) >= 1
			elseif nm == "item_dark_carnival_relic_shukuchi" then
				ok_use = chp < 0.65 or hb.enemies_in(units, cx, cy, 400) >= 2
			end
			if ok_use then
				return hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_NO_TARGET, nil, nil, it, ctx)
			end
		end
	end

	-- Point AoE items (Gleipnir / Veil / Crella / Starforge)
	for i = 1, #hb.AW_CLONE_POINT_ITEMS do
		local nm = hb.AW_CLONE_POINT_ITEMS[i]
		local it = inv[nm]
		if it and ready(clone, it) and Ability.IsCastable(it, cmana) then
			local rng = hb.ab_range(clone, it, 950)
			local x, y, sc, hits = fight.best_circle(cx, cy, units, 420, rng, 0.2, focus)
			if x and (hits >= 2 or sc >= 2.2) then
				return hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION, nil, Vector(x, y, cz), it, ctx)
			end
		end
	end

	-- Unit-target offensive items (Bloodthorn / Orchid / Hex / Nullifier / Dagon / Ethereal)
	for i = 1, #hb.AW_CLONE_TARGET_ITEMS do
		local nm = hb.AW_CLONE_TARGET_ITEMS[i]
		local it = inv[nm]
		if it and ready(clone, it) and Ability.IsCastable(it, cmana) then
			local rng = hb.ab_range(clone, it, 850)
			local u = fight.best_unit(cx, cy, units, rng, 0, focus, true)
			if u and (u.big or u.hero or #units >= 2) then
				return hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, u.npc, nil, it, ctx)
			end
		end
	end

	-- Hand of Midas on clone if present!
	local midas = inv["item_hand_of_midas"]
	if midas and ready(clone, midas) and Ability.IsCastable(midas, cmana) then
		local rng = hb.ab_range(clone, midas, 600)
		for i = 1, #units do
			local u = units[i]
			if not u.big and not u.hero and dist(cx, cy, u.x, u.y) <= rng then
				return hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, u.npc, nil, midas, ctx)
			end
		end
	end
	return false
end

-- Find a nearby safe ground rune for the clone to pick up (only if main hero is dead or far away so clone doesn't steal from main!)
function hb.aw_clone_nearby_rune(clone, hero, hero_alive, danger_fn)
	if not (Runes and Runes.GetAll) then return nil end
	local ok_r, rlist = pcall(Runes.GetAll)
	if not (ok_r and type(rlist) == "table" and #rlist > 0) then return nil end
	local cx, cy = origin(clone)
	local hx, hy = hero_alive and origin(hero) or nil, nil
	local best, best_d = nil, 380
	for _, r in pairs(rlist) do
		if r and Entity.IsEntity(r) and not Entity.IsDormant(r) then
			local ro = Entity.GetAbsOrigin(r)
			if ro then
				local dc = dist(cx, cy, ro.x, ro.y)
				if dc < best_d then
					local main_close = hero_alive and hx and dist(hx, hy, ro.x, ro.y) < 340
					local unsafe = danger_fn and (danger_fn(ro.x, ro.y) or 0) > 0.25
					if not main_close and not unsafe then
						best, best_d = r, dc
					end
				end
			end
		end
	end
	return best
end

-- Full Tempest Double parallel controller (runs continuously via fight.micro_summons_tick & fight.micro_summons)
function hb.arc_warden_micro_clone(hero, ctx)
	local t = GameRules.GetGameTime()
	if t < hb.clone_micro_t then hb.clone_micro_t, hb.clone_atk_t = -99, -99 end
	if t - hb.clone_micro_t < 0.14 then return false end
	hb.clone_micro_t = t

	local player = ctx.player or Players.GetLocal()
	if not player then return false end
	local hero_alive = Entity.IsAlive(hero)
	local hx, hy, hz = 0, 0, 0
	if hero_alive then
		local hpv = Entity.GetAbsOrigin(hero)
		hx, hy, hz = hpv.x, hpv.y, hpv.z
	end

	local all_h = fight.heroes()
	local clones, seen_c = {}, {}
	for i = 1, #all_h do
		local c = all_h[i]
		if hb.aw_is_my_double(hero, c) then
			local cid = Entity.GetIndex(c)
			if not seen_c[cid] then seen_c[cid] = true; clones[#clones + 1] = c end
		end
	end
	-- Always also check fight.world() in case DC spawns Tempest Double as non-hero NPC or alongside a hero clone
	for _, npc in ipairs(fight.world()) do
		if hb.aw_is_my_double(hero, npc) then
			local cid = Entity.GetIndex(npc)
			if not seen_c[cid] then seen_c[cid] = true; clones[#clones + 1] = npc end
		end
	end
	if #clones == 0 then return false end

	for ci = 1, #clones do
		local clone = clones[ci]
		if not NPC.IsStunned(clone) and not NPC.HasState(clone, HEXED) and not __hero_channel_like(clone) then
			local cpos = Entity.GetAbsOrigin(clone)
			local cx, cy, cz = cpos.x, cpos.y, cpos.z
			local cmana = NPC.GetMana(clone) or 0
			local c_units = (ctx.units and #ctx.units > 0) and ctx.units or fight.enemies(clone, cpos, 1800)
			if #c_units == 0 then
				c_units = fight.enemies(clone, cpos, 2200)
			end
			local c_focus = hb.pick_summon_focus(cx, cy, c_units, ctx.focus)
			local acted = false

			-- 0) If clone is right next to a rune that main hero isn't grabbing, pick it up!
			local near_rune = hb.aw_clone_nearby_rune(clone, hero, hero_alive, ctx.danger_fn)
			if near_rune and Enum.UnitOrder and Enum.UnitOrder.DOTA_UNIT_ORDER_PICKUP_RUNE then
				acted = hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_PICKUP_RUNE, near_rune, nil, nil, ctx)
			end

			-- 1) Clone items first (Veil/Bloodthorn/Mjollnir/BKB/Shiva/Midas/Shukuchi...)
			if not acted and #c_units > 0 and hb.aw_clone_use_items(player, clone, hero, hero_alive, c_units, c_focus, ctx) then
				acted = true
			end

			-- 2) Clone spells
			if not acted and #c_units > 0 and not NPC.HasState(clone, SILENCED) then
				-- 2a) Magnetic Field UNDER MAIN HERO (if alive & in range & needs bubble/Double Bubble) OR UNDER CLONE!
				local mf = hb.find_ab(clone, {"arc_warden_magnetic_field_dc", "arc_warden_magnetic_field"})
				if mf and ready(clone, mf) and Ability.IsCastable(mf, cmana) then
					local dbl = hb.has_mod(clone, "modifier_item_dark_carnival_relic_double_bubble")
						or (hero_alive and hb.has_mod(hero, "modifier_item_dark_carnival_relic_double_bubble"))
					local rng = hb.ab_range(clone, mf, 900)
					local main_has = hero_alive and hb.has_mod(hero, "modifier_arc_warden_magnetic_field_attack_speed")
					local clone_has = hb.has_mod(clone, "modifier_arc_warden_magnetic_field_attack_speed")
					if hero_alive and (not main_has or dbl) and dist(cx, cy, hx, hy) <= rng then
						acted = hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION, nil, Vector(hx, hy, hz), mf, ctx)
					elseif not clone_has or dbl then
						acted = hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION, nil, Vector(cx, cy, cz), mf, ctx)
					end
				end

				-- 2b) Summon Runes RIGHT NEXT TO MAIN HERO (40u offset so main hero immediately picks up both power runes!)
				if not acted then
					local sr = hb.find_ab(clone, {"arc_warden_summon_runes_dc"})
					if sr and ready(clone, sr) and Ability.IsCastable(sr, cmana) then
						local rng = hb.ab_range(clone, sr, 1000)
						local rx, ry, rz = cx, cy, cz
						if hero_alive and dist(cx, cy, hx, hy) <= rng - 45 then
							local fx, fy = hb.hero_forward(hero)
							rx, ry, rz = hx + (fx or 0) * 40, hy + (fy or 0) * 40, hz
						end
						acted = hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION, nil, Vector(rx, ry, rz), sr, ctx)
						if acted then
							hb.aw_rune_spawn_t = t
							fight.aw_rune_spawn_t = t
						end
					end
				end

				-- 2c) Flux: heal critically hurt main hero/ally (DC Flux heals & buffs allies!) OR nuke focus/boss!
				if not acted then
					local flx = hb.find_ab(clone, {"arc_warden_flux_dc", "arc_warden_flux"})
					if flx and ready(clone, flx) and Ability.IsCastable(flx, cmana) then
						local rng = hb.ab_range(clone, flx, 700)
						local main_hp = hero_alive and (Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))) or 1
						local heal_tgt = nil
						if hero_alive and main_hp < 0.45 and dist(cx, cy, hx, hy) <= rng then
							heal_tgt = hero
						else
							local ally = hb.best_ally(clone, rng, "hurt", c_units)
							if ally and (Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))) < 0.38 then
								heal_tgt = ally
							end
						end
						if heal_tgt then
							acted = hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, heal_tgt, nil, flx, ctx)
						else
							local u = fight.best_unit(cx, cy, c_units, rng, 0, c_focus, true)
							if u then
								acted = hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, u.npc, nil, flx, ctx)
							end
						end
					end
				end

				-- 2d) Spark Wraith (only if active — Blastfire Wraith souvenir makes it passive!)
				if not acted then
					local sw = hb.find_ab(clone, {"arc_warden_spark_wraith_dc", "arc_warden_spark_wraith"})
					if sw and ready(clone, sw) and Ability.IsCastable(sw, cmana) and has(hb.ab_beh(sw), B_POINT) then
						local rng = hb.ab_range(clone, sw, 1800)
						local x, y, sc, hits = fight.best_circle(cx, cy, c_units, 350, rng, 0.9, c_focus)
						if x and hits >= 1 then
							acted = hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION, nil, Vector(x, y, cz), sw, ctx)
						end
					end
				end
			end

			-- 3) Clone positioning & continuous target-switching:
			--    kite if melee is on top at low HP; else immediately retarget prio_destroy/boss or attack focus!
			if not acted and (t - (hb.clone_atk_t or -99)) >= 0.25 then
				hb.clone_atk_t = t
				local chp = Entity.GetHealth(clone) / math.max(1, Entity.GetMaxHealth(clone))
				local near = #c_units > 0 and fight.nearest(cx, cy, c_units) or nil
				local c_haz = ctx.danger_fn and (ctx.danger_fn(cx, cy) or 0) > 0.35
				if (c_haz or (chp < 0.40 and near and dist(cx, cy, near.x, near.y) < 290)) and near then
					local dx, dy = cx - near.x, cy - near.y
					local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
					hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil,
						Vector(cx + dx / dl * 320, cy + dy / dl * 320, cz), nil, ctx)
				elseif c_focus and c_focus.npc then
					local cid = Entity.GetIndex(clone)
					local tid = Entity.GetIndex(c_focus.npc)
					local prev = hb.clone_target[cid]
					local must_retarget = (prev ~= tid) and (c_focus.prio_destroy or c_focus.big or not NPC.IsAttacking(clone))
					local c_rng = (NPC.GetAttackRange(clone) or 625) + (NPC.GetAttackRangeBonus and NPC.GetAttackRangeBonus(clone) or 0)
					local d_foc = dist(cx, cy, c_focus.x, c_focus.y)
					if must_retarget or not NPC.IsAttacking(clone) or d_foc > c_rng + 80 then
						hb.clone_target[cid] = tid
						pcall(Player.AttackTarget, player, clone, c_focus.npc, false, false, true, ctx.tag)
					end
				elseif hero_alive and dist(cx, cy, hx, hy) > 550 then
					-- No enemies near clone yet: follow main hero into the next pack!
					hb.aw_clone_order(player, clone, Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, Vector(hx, hy, hz), nil, ctx)
				end
			end
		end
	end
	return true
end

-- Main Arc Warden combat brain
function hb.arc_warden(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units
	local near = fight.nearest(hx, hy, units)
	if not near then return false end
	local near_d = dist(hx, hy, near.x, near.y)

	-- 1) Tempest Double: ALWAYS summon first in any real fight (safe spot 140u behind/beside hero!)
	local td = hb.find_ab(hero, {"arc_warden_tempest_double_dc", "arc_warden_tempest_double"}, allow_fn)
	if td and hb.ready_ok(hero, td, ctx) and near_d <= 1400 then
		local dx, dy = hx - near.x, hy - near.y
		local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
		return hb.cast_pos(td, hx + dx / dl * 140, hy + dy / dl * 140, ctx)
	end

	-- 2) Magnetic Field (КУПОЛ ПОД СЕБЯ!): ALWAYS cast directly on Arc Warden (and stack charges with Double Bubble!)
	local mf = hb.find_ab(hero, {"arc_warden_magnetic_field_dc", "arc_warden_magnetic_field"}, allow_fn)
	if mf and hb.ready_ok(hero, mf, ctx) and near_d <= fighting_range(ctx) + 300 then
		local has_bubble = hb.has_mod(hero, "modifier_arc_warden_magnetic_field_attack_speed")
		local double_b = hb.has_mod(hero, "modifier_item_dark_carnival_relic_double_bubble")
		if not has_bubble or (double_b and (ctx.big or #units >= 2)) then
			return hb.cast_pos(mf, hx, hy, ctx)
		end
	end

	-- 3) Summon Runes: spawn right at hero's feet (40u ahead) so plates.grab_nearby_rune immediately picks up BOTH power runes!
	local sr = hb.find_ab(hero, {"arc_warden_summon_runes_dc"}, allow_fn)
	if sr and hb.ready_ok(hero, sr, ctx) and near_d <= 1400 then
		local fx, fy = hb.hero_forward(hero)
		local rx = hx + (fx or 0) * 40
		local ry = hy + (fy or 0) * 40
		local ok, cp, inst = hb.cast_pos(sr, rx, ry, ctx)
		if ok then
			local now_t = GameRules.GetGameTime()
			hb.aw_rune_spawn_t = now_t
			fight.aw_rune_spawn_t = now_t
		end
		return ok, cp, inst
	end

	-- 4) Flux: emergency heal/buff on critically hurt ally/self (DC Flux can target allies!), else cast on focus/boss!
	local flx = hb.find_ab(hero, {"arc_warden_flux_dc", "arc_warden_flux"}, allow_fn)
	if flx and hb.ready_ok(hero, flx, ctx) then
		local rng = hb.ab_range(hero, flx, 700)
		local ally = hb.best_ally(hero, rng, "hurt", units)
		if ally and (Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))) < 0.36 then
			return hb.cast_tgt(flx, ally, ctx)
		end
		local u = fight.best_unit(hx, hy, units, rng, 0, ctx.focus, true)
		if u then
			return hb.cast_tgt(flx, u.npc, ctx)
		end
	end

	-- 5) Spark Wraith: spam on enemy cluster (auto-skipped when Blastfire Wraith souvenir makes it passive!)
	local sw = hb.find_ab(hero, {"arc_warden_spark_wraith_dc", "arc_warden_spark_wraith"}, allow_fn)
	if sw and hb.ready_ok(hero, sw, ctx) and has(hb.ab_beh(sw), B_POINT) then
		local rng = hb.ab_range(hero, sw, 1800)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 350, rng, 0.9, ctx.focus)
		if x and (hits >= 2 or sc >= 1.8 or ctx.mana >= 0.30) then
			return hb.cast_pos(sw, x, y, ctx)
		end
	end
	return false
end

hb.DISPATCH.arc_warden = hb.arc_warden
--#endregion

-- ===== heroes-tanks-axe-legion-commander-mars-dawnbreak-015.lua =====
--#region Heroes: Tanks (Axe, Legion Commander, Mars, Dawnbreaker, Spirit Breaker, Kunkka)

-- =============================================================================
-- AXE: Active Counter Helix (Raging Rotor) -> Berserker's Call (+ Blade Mail) ->
--      Friendly Battle Hunger -> Point-AoE Culling Blade Leap-Dunk
-- =============================================================================
function hb.axe(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Active Counter Helix (Raging Rotor souvenir: 5 casts within 2.0s triggers Flight Frenzy -> spam rapidly!)
	local helix = hb.find_ab(hero, {"axe_counter_helix_dc", "axe_counter_helix"}, allow_fn)
	if helix and hb.ready_ok(hero, helix, ctx) then
		local beh = hb.ab_beh(helix)
		if has(beh, B_NO_TARGET) and not has(beh, B_PASSIVE) then
			local rotor = hb.has_mod(hero, "modifier_item_dark_carnival_relic_raging_rotor")
			local h_rad = (rotor and ctx.mana >= 0.25) and 420 or 320
			if hb.enemies_in(units, hx, hy, h_rad) >= 1 then
				return hb.cast_nt(helix, ctx)
			end
		end
	end

	-- 2) Berserker's Call (+ sync Blade Mail immediately!; Red Mist War Drum extends duration per taunt)
	local call = hb.find_ab(hero, {"axe_berserkers_call_dc", "axe_berserkers_call"}, allow_fn)
	if call and hb.ready_ok(hero, call, ctx) then
		local n_call, sc_call = hb.enemies_in(units, hx, hy, 315)
		if n_call >= 3 or sc_call >= 3.0 or (n_call >= 1 and ctx.hp < 0.60) then
			local bm = NPC.GetItem(hero, "item_blade_mail", true)
			if bm and ready(hero, bm) and not NPC.HasState(hero, MUTED) then
				Ability.CastNoTarget(bm, false, ctx.push == true, true, ctx.tag)
				mark(bm)
			end
			return hb.cast_nt(call, ctx)
		end
	end

	-- 3) Battle Hunger (Dark Carnival: FRIENDLY UNIT_TARGET heal + lifesteal; Bloody Stew heals nearby allies!)
	local hunger = hb.find_ab(hero, {"axe_battle_hunger_dc"}, allow_fn)
	if hunger and hb.ready_ok(hero, hunger, ctx) then
		local rng = hb.ab_range(hero, hunger, 700)
		local n_near = hb.enemies_in(units, hx, hy, 650)
		local ally = hb.best_ally(hero, rng, "hurt", units)
		local ahp = ally and (Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))) or 1
		if ally and ahp < 0.65 and ctx.hp > ahp + 0.18 then
			return hb.cast_tgt(hunger, ally, ctx)
		elseif n_near >= 1 and (ctx.hp < 0.88 or ctx.big or n_near >= 3) then
			return hb.cast_tgt(hunger, hero, ctx)
		end
	end

	-- 4) Culling Blade (DC: POINT | AOE leap-dunk! Executioner's Whetstone stacks +20 pure boss dmg per creep dunk!)
	local cull = hb.find_ab(hero, {"axe_culling_blade_dc"}, allow_fn)
	if cull and hb.ready_ok(hero, cull, ctx) and ctx.hp >= 0.38 then
		local rng = hb.ab_range(hero, cull, 550)
		local thresh = special(cull, {"kill_threshold", "damage"})
		if thresh <= 0 then thresh = 350 end
		local whet = hb.has_mod(hero, "modifier_item_dark_carnival_relic_executioners_whetstone")
		for i = 1, #units do
			local u = units[i]
			if (u.big or u.hero) and u.hp <= thresh * 1.15 and dist(hx, hy, u.x, u.y) <= rng then
				return hb.cast_pos(cull, u.x, u.y, ctx)
			end
		end
		if whet and not ctx.kiting then
			local best_x, best_y, best_k = nil, nil, 0
			for i = 1, #units do
				local u = units[i]
				if not u.big and u.hp <= thresh * 1.10 and dist(hx, hy, u.x, u.y) <= rng then
					local k = 0
					for j = 1, #units do
						local o = units[j]
						if o.hp <= thresh * 1.10 and dist(u.x, u.y, o.x, o.y) <= 230 then k = k + 1 end
					end
					if k > best_k then best_k, best_x, best_y = k, u.x, u.y end
				end
			end
			if best_x and best_k >= 2 then
				return hb.cast_pos(cull, best_x, best_y, ctx)
			end
		end
		if not ctx.kiting then
			local x, y, sc, hits = fight.best_circle(hx, hy, units, 240, rng, 0.25, ctx.focus)
			if x and (hits >= 3 or (ctx.big and sc >= 3.0)) then
				return hb.cast_pos(cull, x, y, ctx)
			end
		end
	end
	return false
end

-- =============================================================================
-- LEGION COMMANDER: Press the Attack -> Overwhelming Odds -> Gladiators, Unite!
-- =============================================================================
function hb.legion(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Press the Attack (dispel + heal + AS; Pyrebrand adds AoE burn aura!)
	local pta = hb.find_ab(hero, {"legion_commander_press_the_attack"}, allow_fn)
	if pta and hb.ready_ok(hero, pta, ctx) then
		local rng = hb.ab_range(hero, pta, 700)
		local pyre = hb.has_mod(hero, "modifier_item_dark_carnival_relic_pyrebrand")
		local ally = hb.best_ally(hero, rng, "hurt", units)
		local ahp = ally and (Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))) or 1
		if ally and ahp < 0.62 and ctx.hp > ahp + 0.18 then
			return hb.cast_tgt(pta, ally, ctx)
		elseif hb.enemies_in(units, hx, hy, 650) >= 1 and (ctx.hp < 0.80 or pyre or ctx.big) then
			return hb.cast_tgt(pta, hero, ctx)
		end
	end

	-- 2) Overwhelming Odds (Dark Carnival: NO_TARGET | AOE around self; huge Shard barrier!)
	local oo = hb.find_ab(hero, {"legion_commander_overwhelming_odds_dc", "legion_commander_overwhelming_odds"}, allow_fn)
	if oo and hb.ready_ok(hero, oo, ctx) then
		local rad = special(oo, {"radius"})
		if rad <= 0 then rad = 550 end
		local n_oo, sc_oo = hb.enemies_in(units, hx, hy, rad)
		if n_oo >= 2 or sc_oo >= 2.5 or (n_oo >= 1 and ctx.hp < 0.65) then
			return hb.cast_nt(oo, ctx)
		end
	end

	-- 3) Gladiators, Unite! (Dark Carnival ult: POINT | AOE arena; Commander's Warhorn summons Troopers!)
	local ult = hb.find_ab(hero, {"legion_commander_gladiators_unite"}, allow_fn)
	local horn = hb.has_mod(hero, "modifier_item_dark_carnival_relic_commanders_warhorn")
	if ult and hb.ready_ok(hero, ult, ctx) and (precious_ok(ctx) or horn) then
		local rng = hb.ab_range(hero, ult, 500)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 450, rng, 0.2, ctx.focus)
		if x and (hits >= 3 or sc >= (horn and 2.4 or 3.5)) then
			local ax, ay = hx * 0.35 + x * 0.65, hy * 0.35 + y * 0.65
			return hb.cast_pos(ult, ax, ay, ctx)
		end
	end
	return false
end

-- =============================================================================
-- MARS: Legion Standard Bulwark Formation -> Arena of Blood (+ Colosseum) ->
--       Spear of Mars (+ Boomstick) -> God's Rebuke (+ Total Rebuke blink safety)
-- =============================================================================
function hb.mars(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 0) Bulwark (mars_bulwark_dc can be B_POINT facing-toggle OR B_TOGGLE!):
	--    * With Legion Standard souvenir: 4 invulnerable soldiers march in formation & attack every enemy in front!
	--      Keep Bulwark ON aimed straight at focus/cluster while fighting, and toggle OFF when kiting/retreating!
	--    * Without Legion Standard: keep Bulwark OFF so Mars auto-attacks freely!
	local bul = hb.find_ab(hero, {"mars_bulwark_dc", "mars_bulwark"}, allow_fn)
	if bul and (Ability.GetLevel(bul) or 0) > 0 and not Ability.IsHidden(bul) then
		local bbeh = hb.ab_beh(bul)
		local is_on = (Ability.GetToggleState and Ability.GetToggleState(bul))
			or hb.has_mod(hero, "modifier_mars_bulwark_active")
			or hb.has_mod(hero, "modifier_mars_bulwark_active_dc")
		local has_std = hb.has_mod(hero, "modifier_item_dark_carnival_relic_legion_standard")
		local near_n = hb.enemies_in(units, hx, hy, 640)
		local want_on = has_std and (not ctx.kiting) and ctx.hp >= 0.36 and near_n >= 1
		if want_on and not is_on and ready(hero, bul) then
			if has(bbeh, B_TOGGLE) and not has(bbeh, B_POINT) then
				Ability.Toggle(bul, false, ctx.push == true, true, ctx.tag)
				mark(bul)
				return true, 0, true
			elseif has(bbeh, B_POINT) then
				local tgt = ctx.focus or fight.nearest(hx, hy, units)
				if tgt then
					return hb.cast_pos(bul, tgt.x, tgt.y, ctx)
				end
			else
				return hb.cast_nt(bul, ctx)
			end
		elseif (not want_on) and is_on and ready(hero, bul) then
			if has(bbeh, B_TOGGLE) and not has(bbeh, B_POINT) then
				Ability.Toggle(bul, false, ctx.push == true, true, ctx.tag)
				mark(bul)
				return true, 0, true
			elseif has(bbeh, B_POINT) then
				return hb.cast_pos(bul, hx, hy, ctx)
			else
				return hb.cast_nt(bul, ctx)
			end
		end
	end

	-- 1) Arena of Blood (dense pack or boss; Colosseum creates concentric rings!)
	local arena = hb.find_ab(hero, {"mars_arena_of_blood_dc", "mars_arena_of_blood"}, allow_fn)
	if arena and hb.ready_ok(hero, arena, ctx) and precious_ok(ctx) then
		local rng = hb.ab_range(hero, arena, 450)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 520, rng, 0.35, ctx.focus)
		if x and (hits >= 4 or sc >= 3.8) then
			return hb.cast_pos(arena, x, y, ctx)
		end
	end

	-- 2) Spear of Mars (Dark Carnival skewers multiple captains; Boomstick explodes at max travel!)
	local spear = hb.find_ab(hero, {"mars_spear_dc", "mars_spear"}, allow_fn)
	if spear and hb.ready_ok(hero, spear, ctx) then
		local rng = hb.ab_range(hero, spear, 1100)
		local x, y, sc, hits = fight.best_line(hx, hy, units, 180, rng, 1400, 0.25, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2 or ctx.big) then
			return hb.cast_pos(spear, x, y, ctx)
		end
	end

	-- 3) God's Rebuke (cone crit + knockback; Total Rebuke blinks to target point -> guard HP!)
	local reb = hb.find_ab(hero, {"mars_gods_rebuke_dc", "mars_gods_rebuke"}, allow_fn)
	if reb and hb.ready_ok(hero, reb, ctx) then
		local total_r = hb.has_mod(hero, "modifier_item_dark_carnival_relic_total_rebuke")
		if not total_r or ctx.hp >= 0.42 then
			local rng = hb.ab_range(hero, reb, 500)
			local x, y, sc, hits = fight.best_line(hx, hy, units, 320, rng, 0, 0.2, ctx.focus)
			if x and (hits >= 2 or sc >= 2.0 or ctx.mana >= 0.25) then
				return hb.cast_pos(reb, x, y, ctx)
			end
		end
	end
	return false
end

-- =============================================================================
-- DAWNBREAKER: Active Luminosity (Solar Battery) -> Solar Guardian (ally save / Pulsar) ->
--              Starbreaker (fire_wreath) -> Celestial Hammer (Gleaming Hammer aware!)
-- =============================================================================
function hb.dawnbreaker(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Active Luminosity (Solar Battery souvenir: huge AS + powered-up crit heals!)
	local lum = hb.find_ab(hero, {"dawnbreaker_luminosity_dc"}, allow_fn)
	if lum and hb.ready_ok(hero, lum, ctx) and has(hb.ab_beh(lum), B_NO_TARGET) then
		if hb.enemies_in(units, hx, hy, 550) >= 1 then
			return hb.cast_nt(lum, ctx)
		end
	end

	-- 2) Solar Guardian (debuff-immune in DC! Save hurt ally or slam big pack; Pulsar Explosion fires 8 Celestial Hammers!)
	local sg = hb.find_ab(hero, {"dawnbreaker_solar_guardian"}, allow_fn)
	local pulsar = hb.has_mod(hero, "modifier_item_dark_carnival_relic_pulsar_explosion")
	if sg and hb.ready_ok(hero, sg, ctx) and not ctx.kiting then
		local ally_hurt = hb.best_ally(hero, 0, "hurt", units)
		if ally_hurt then
			local ahp = Entity.GetHealth(ally_hurt) / math.max(1, Entity.GetMaxHealth(ally_hurt))
			if ahp < 0.45 then
				local ax, ay = origin(ally_hurt)
				return hb.cast_pos(sg, ax, ay, ctx)
			end
		end
		if precious_ok(ctx) or pulsar then
			local ally_fl = hb.best_ally(hero, 0, "frontline", units)
			if ally_fl then
				local ax, ay = origin(ally_fl)
				local an, asc = hb.enemies_in(units, ax, ay, 520)
				if an >= (pulsar and 2 or 3) or (pulsar and asc >= 2.5) then
					return hb.cast_pos(sg, ax, ay, ctx)
				end
			elseif pulsar and ctx.big and hb.enemies_in(units, hx, hy, 500) >= 1 then
				return hb.cast_pos(sg, hx, hy, ctx)
			end
		end
	end

	-- 3) Starbreaker (dawnbreaker_fire_wreath): 3-swing AoE stun/crit cone
	local sb = hb.find_ab(hero, {"dawnbreaker_fire_wreath"}, allow_fn)
	if sb and hb.ready_ok(hero, sb, ctx) and ctx.hp >= 0.35 then
		local x, y, sc, hits = fight.best_line(hx, hy, units, 320, 380, 0, 0.2, ctx.focus)
		if x and (hits >= 2 or sc >= 2.0 or ctx.big) then
			return hb.cast_pos(sb, x, y, ctx)
		end
	end

	-- 4) Celestial Hammer (Gleaming Hammer radiates Solar Guardian aura for 10s while grounded — NEVER converge early!)
	local ch = hb.find_ab(hero, {"dawnbreaker_celestial_hammer"}, allow_fn)
	if ch and hb.ready_ok(hero, ch, ctx) then
		local gleam = hb.has_mod(hero, "modifier_item_dark_carnival_relic_gleaming_hammer")
		local rng = hb.ab_range(hero, ch, 1100)
		local x, y, sc, hits = fight.best_line(hx, hy, units, 240, rng, 1500, 0.25, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2 or (gleam and hits >= 1)) then
			return hb.cast_pos(ch, x, y, ctx)
		end
	end
	return false
end

-- =============================================================================
-- SPIRIT BREAKER: Bulldoze (+ Imperator's Regalia) -> Planar Pocket ->
--                 Nether Strike (POINT AoE + Planeshifting!) -> Safe Charge
-- =============================================================================
function hb.spirit_breaker(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Bulldoze (status resist + MS; Imperator's Regalia drops bash clones behind him -> keep active!)
	local bull = hb.find_ab(hero, {"spirit_breaker_bulldoze"}, allow_fn)
	if bull and hb.ready_ok(hero, bull, ctx) then
		local imp = hb.has_mod(hero, "modifier_item_dark_carnival_relic_imperators_regalia")
		if hb.enemies_in(units, hx, hy, imp and 950 or 850) >= (imp and 1 or 2) or ctx.big or ctx.hp < 0.70 then
			return hb.cast_nt(bull, ctx)
		end
	end

	-- 2) Planar Pocket (Shard damage redirect shield on self)
	local pp = hb.find_ab(hero, {"spirit_breaker_planar_pocket"}, allow_fn)
	if pp and hb.ready_ok(hero, pp, ctx) then
		if hb.enemies_in(units, hx, hy, 700) >= 2 or ctx.big then
			return hb.cast_nt(pp, ctx)
		end
	end

	-- 3) Nether Strike (DC: POINT | AOE Greater Bash slam; Planeshifting Gauntlets grants 6s ethereal + 40 AS!)
	local ns = hb.find_ab(hero, {"spirit_breaker_nether_strike_dc", "spirit_breaker_nether_strike"}, allow_fn)
	local pshift = hb.has_mod(hero, "modifier_item_dark_carnival_relic_planeshifting_gauntlets")
	if ns and hb.ready_ok(hero, ns, ctx) and (precious_ok(ctx) or pshift) and ctx.hp >= (pshift and 0.25 or 0.36) then
		local beh = hb.ab_beh(ns)
		local rng = hb.ab_range(hero, ns, 750)
		if has(beh, B_POINT) then
			local x, y, sc, hits = fight.best_circle(hx, hy, units, 350, rng, 0.4, ctx.focus)
			if x and (hits >= (pshift and 2 or 3) or sc >= (pshift and 2.2 or 3.0)) then
				return hb.cast_pos(ns, x, y, ctx)
			end
		elseif has(beh, B_UNIT) then
			local u = fight.best_unit(hx, hy, units, rng, 0, ctx.focus, false)
			if u and (u.big or u.hero or pshift) then
				return hb.cast_tgt(ns, u.npc, ctx)
			end
		end
	end

	-- 4) Charge of Darkness (charge through enemy line when healthy & not already charging!)
	local chg = hb.find_ab(hero, {"spirit_breaker_charge_of_darkness_dc", "spirit_breaker_charge_of_darkness"}, allow_fn)
	if chg and hb.ready_ok(hero, chg, ctx) and ctx.hp >= 0.46
		and not hb.has_mod(hero, "modifier_spirit_breaker_charge_of_darkness") then
		local best_u, best_d = nil, 420
		for i = 1, #units do
			local u = units[i]
			local d = dist(hx, hy, u.x, u.y)
			if d > best_d and d <= 1600 and (u.big or u.hero or #units >= 3) then
				best_d, best_u = d, u
			end
		end
		if best_u then
			return hb.cast_tgt(chg, best_u.npc, ctx)
		end
	end
	return false
end

-- =============================================================================
-- KUNKKA: Tidebringer autocast -> Torrent (+ Tiny Boat!) -> Ghostship (+ Captain's Wheel!) ->
--         Torrent Storm / Tidal Wave -> X Marks (with Sea Legs souvenir!)
-- =============================================================================
function hb.kunkka(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Torrent Storm (Scepter AoE on big pack/boss)
	local ts = hb.find_ab(hero, {"kunkka_torrent_storm"}, allow_fn)
	if ts and hb.ready_ok(hero, ts, ctx) and precious_ok(ctx) then
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 750, 1100, 0.5, ctx.focus)
		if x and (hits >= 4 or sc >= 3.8) then
			return hb.cast_pos(ts, x, y, ctx)
		end
	end

	-- 2) Ghostship (line through cluster for AoE stun + Rum buff; Captain's Wheel spawns Torrents!)
	local ship = hb.find_ab(hero, {"kunkka_ghostship"}, allow_fn)
	if ship and hb.ready_ok(hero, ship, ctx) and precious_ok(ctx) then
		local x, y, sc, hits = fight.best_line(hx, hy, units, 425, 1300, 650, 0.5, ctx.focus)
		if x and (hits >= 3 or sc >= 3.2) then
			return hb.cast_pos(ship, x, y, ctx)
		end
	end

	-- 3) Torrent (with Tiny Boat souvenir automatically sends a mini-Ghostship too!)
	local tor = hb.find_ab(hero, {"kunkka_torrent"}, allow_fn)
	if tor and hb.ready_ok(hero, tor, ctx) then
		local rng = hb.ab_range(hero, tor, 1300)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 240, rng, 1.1, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2 or ctx.mana >= 0.35) then
			return hb.cast_pos(tor, x, y, ctx)
		end
	end

	-- 4) Tidal Wave (Shard knockback wave)
	local tw = hb.find_ab(hero, {"kunkka_tidal_wave"}, allow_fn)
	if tw and hb.ready_ok(hero, tw, ctx) then
		local x, y, sc, hits = fight.best_line(hx, hy, units, 550, 1100, 700, 0.2, ctx.focus)
		if x and (hits >= 2 or sc >= 2.4) then
			return hb.cast_pos(tw, x, y, ctx)
		end
	end

	-- 5) X Marks the Spot (DC: NO_TARGET bonus MS + armor buff! With Sea Legs spawns Torrents every 300u walked!)
	local xm = hb.find_ab(hero, {"kunkka_x_marks_the_spot_dc"}, allow_fn)
	if xm and hb.ready_ok(hero, xm, ctx) then
		local sea = hb.has_mod(hero, "modifier_item_dark_carnival_relic_sea_legs")
		if hb.enemies_in(units, hx, hy, 750) >= (sea and 1 or 2) or ctx.big or ctx.hp < 0.68 then
			return hb.cast_nt(xm, ctx)
		end
	end
	return false
end

hb.DISPATCH.axe              = hb.axe
hb.DISPATCH.legion_commander = hb.legion
hb.DISPATCH.mars             = hb.mars
hb.DISPATCH.dawnbreaker      = hb.dawnbreaker
hb.DISPATCH.spirit_breaker   = hb.spirit_breaker
hb.DISPATCH.kunkka           = hb.kunkka
--#endregion

-- ===== heroes-supports-oracle-dazzle-keeper-of-the-ligh-016.lua =====
--#region Heroes: Supports (Oracle, Dazzle, Keeper of the Light, Crystal Maiden, Dark Seer)

-- =============================================================================
-- ORACLE: False Promise -> Purifying Flames heal-spam -> FRIENDLY Fate's Edict (+ Fatespinner) ->
--         Rain of Destiny -> Fortune's End (+ Wheel of Fortune)
-- =============================================================================
function hb.oracle(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) False Promise: emergency save on low HP, OR off-CD permanent stage-amp stacking with False Prophet's Manuscripts!
	local fp = hb.find_ab(hero, {"oracle_false_promise_dc", "oracle_false_promise"}, allow_fn)
	if fp and hb.ready_ok(hero, fp, ctx) then
		local rng = hb.ab_range(hero, fp, 850)
		local ms = hb.has_mod(hero, "modifier_item_dark_carnival_relic_false_prophets_manuscripts")
		local ally = hb.best_ally(hero, rng, "hurt", units)
		local ahp = ally and (Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))) or 1
		if ally and ahp < 0.34 then
			return hb.cast_tgt(fp, ally, ctx)
		elseif ctx.hp < 0.32 and hb.enemies_in(units, hx, hy, 900) >= 1 then
			return hb.cast_tgt(fp, hero, ctx)
		elseif ms and hb.enemies_in(units, hx, hy, 1100) >= 1 then
			-- False Prophet's Manuscripts gives 1.5x stronger permanent MS + dmg amp on Oracle (or frontline ally)!
			return hb.cast_tgt(fp, hero, ctx)
		end
	end

	-- 2) Purifying Flames on any False-Promised ally IMMEDIATELY (zero damage, 2x amplified heal!)
	local pf = hb.find_ab(hero, {"oracle_purifying_flames_dc", "oracle_purifying_flames"}, allow_fn)
	if pf and hb.ready_ok(hero, pf, ctx) then
		local rng = hb.ab_range(hero, pf, 850)
		local team = Entity.GetTeamNum(hero)
		for _, a in ipairs(fight.heroes()) do
			if Entity.IsAlive(a) and not Entity.IsDormant(a) and not NPC.IsIllusion(a) and Entity.GetTeamNum(a) == team then
				local ax, ay = origin(a)
				if dist(hx, hy, ax, ay) <= rng + 40 and (hb.has_mod(a, "modifier_oracle_false_promise")
					or hb.has_mod(a, "modifier_oracle_false_promise_timer")) then
					return hb.cast_tgt(pf, a, ctx)
				end
			end
		end
	end

	-- 3) Fate's Edict (Dark Carnival: FRIENDLY-ONLY damage reduction shield + Fatespinner AoE reflect!)
	local fe = hb.find_ab(hero, {"oracle_fates_edict_dc"}, allow_fn)
	if fe and hb.ready_ok(hero, fe, ctx) then
		local rng = hb.ab_range(hero, fe, 700)
		local refl = hb.has_mod(hero, "modifier_item_dark_carnival_relic_fatespinners_threads")
		local ally = hb.best_ally(hero, rng, refl and "frontline" or "hurt", units)
		local ahp = ally and (Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))) or 1
		if ally and (ahp < 0.72 or (refl and ctx.big)) and not hb.has_mod(ally, "modifier_oracle_fates_edict") then
			return hb.cast_tgt(fe, ally, ctx)
		elseif (ctx.hp < 0.72 or (refl and hb.enemies_in(units, hx, hy, 450) >= 2))
			and not hb.has_mod(hero, "modifier_oracle_fates_edict") then
			return hb.cast_tgt(fe, hero, ctx)
		end
	end

	-- 4) Rain of Destiny (heals allies + damages enemies in AoE!)
	local rod = hb.find_ab(hero, {"oracle_rain_of_destiny_dc", "oracle_rain_of_destiny"}, allow_fn)
	if rod and hb.ready_ok(hero, rod, ctx) then
		local rng = hb.ab_range(hero, rod, 650)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 450, rng, 0.2, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2) then
			return hb.cast_pos(rod, x, y, ctx)
		end
	end

	-- 5) Purifying Flames heal on Fate's-Edicted / low-HP ally, else nuke focus!
	if pf and hb.ready_ok(hero, pf, ctx) then
		local rng = hb.ab_range(hero, pf, 850)
		local ally = hb.best_ally(hero, rng, "hurt", units)
		local ahp = ally and (Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))) or 1
		if ally and (ahp < 0.50 or (ahp < 0.78 and hb.has_mod(ally, "modifier_oracle_fates_edict"))) then
			return hb.cast_tgt(pf, ally, ctx)
		end
		local u = fight.best_unit(hx, hy, units, rng, 0, ctx.focus, true)
		if u then return hb.cast_tgt(pf, u.npc, ctx) end
	end

	-- 6) Fortune's End (AoE root + dispel + crit with Wheel of Fortune!)
	local fend = hb.find_ab(hero, {"oracle_fortunes_end_dc", "oracle_fortunes_end"}, allow_fn)
	if fend and hb.ready_ok(hero, fend, ctx) and not ctx.kiting then
		local rng = hb.ab_range(hero, fend, 850)
		local u = fight.best_unit(hx, hy, units, rng, 300, ctx.focus, true)
		if u then return hb.cast_tgt(fend, u.npc, ctx) end
	end
	return false
end

-- =============================================================================
-- DAZZLE: Shallow Grave -> Poison Touch (debuff FIRST + Hexbloom!) ->
--         Shadow Wave (+ Dezun Charm barrier!) -> Nothl Projection
-- =============================================================================
function hb.dazzle(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Shallow Grave on critical ally / self (Gravedigger's Cloak heals on kills under Grave!)
	local sg = hb.find_ab(hero, {"dazzle_shallow_grave"}, allow_fn)
	if sg and hb.ready_ok(hero, sg, ctx) then
		local rng = hb.ab_range(hero, sg, 900)
		local ally = hb.best_ally(hero, rng, "hurt", units)
		local ahp = ally and (Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))) or 1
		if ally and ahp < 0.34 then
			return hb.cast_tgt(sg, ally, ctx)
		elseif ctx.hp < 0.32 and hb.enemies_in(units, hx, hy, 900) >= 1 then
			return hb.cast_tgt(sg, hero, ctx)
		end
	end

	-- 2) Poison Touch FIRST (applies Weave armor reduction + Hexbloom Orchid spread!)
	local pt = hb.find_ab(hero, {"dazzle_poison_touch"}, allow_fn)
	if pt and hb.ready_ok(hero, pt, ctx) then
		local rng = hb.ab_range(hero, pt, 700)
		local u = fight.best_unit(hx, hy, units, rng, 280, ctx.focus, true)
		if u then return hb.cast_tgt(pt, u.npc, ctx) end
	end

	-- 3) Shadow Wave (heal hurt ally OR bounce off frontline ally surrounded by melee for huge physical AoE!)
	local sw = hb.find_ab(hero, {"dazzle_shadow_wave_dc", "dazzle_shadow_wave"}, allow_fn)
	if sw and hb.ready_ok(hero, sw, ctx) then
		local rng = hb.ab_range(hero, sw, 800)
		local ally_h = hb.best_ally(hero, rng, "hurt", units)
		local ahp = ally_h and (Entity.GetHealth(ally_h) / math.max(1, Entity.GetMaxHealth(ally_h))) or 1
		if ally_h and ahp < 0.72 then
			return hb.cast_tgt(sw, ally_h, ctx)
		elseif ctx.hp < 0.72 then
			return hb.cast_tgt(sw, hero, ctx)
		else
			local ally_f = hb.best_ally(hero, rng, "frontline", units)
			if ally_f then
				local ax, ay = origin(ally_f)
				if hb.enemies_in(units, ax, ay, 240) >= 2 then
					return hb.cast_tgt(sw, ally_f, ctx)
				end
			end
			if hb.enemies_in(units, hx, hy, 240) >= 2 then
				return hb.cast_tgt(sw, hero, ctx)
			end
		end
	end

	-- 4) Nothl Projection (safe offset point cast in big fight or low HP; Nothl Sigil boosts soul lifesteal -> eager!)
	local np = hb.find_ab(hero, {"dazzle_nothl_projection_dc"}, allow_fn)
	local sigil = hb.has_mod(hero, "modifier_item_dark_carnival_relic_nothl_sigil")
	if np and hb.ready_ok(hero, np, ctx) and (precious_ok(ctx) or ctx.hp < 0.45 or (sigil and (#units >= 2 or ctx.big))) then
		local near = fight.nearest(hx, hy, units)
		if near then
			local dx, dy = near.x - hx, near.y - hy
			local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
			return hb.cast_pos(np, hx + dx / dl * 200, hy + dy / dl * 200, ctx)
		end
	end
	return false
end

-- =============================================================================
-- KEEPER OF THE LIGHT: Spirit Form (+ Wizard's Staff) -> Chakra Magic (+ Prayer Beads) ->
--                      Radiant Bind (magic amp FIRST!) -> Blinding Light -> Illuminate -> Will-o-Wisp
-- =============================================================================
function hb.kotl(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Spirit Form FIRST (makes Illuminate instant/unchanneled; Wizard's Staff deals AoE aura damage!)
	local sf = hb.find_ab(hero, {"keeper_of_the_light_spirit_form"}, allow_fn)
	local wstaff = hb.has_mod(hero, "modifier_item_dark_carnival_relic_wizards_staff")
	if sf and hb.ready_ok(hero, sf, ctx) and (precious_ok(ctx) or #units >= (wstaff and 2 or 3)) then
		return hb.cast_nt(sf, ctx)
	end

	-- 2) Chakra Magic (self CDR + mana battery, or mana-starved ally; Prayer Beads hits extra heroes!)
	local ch = hb.find_ab(hero, {"keeper_of_the_light_chakra_magic"}, allow_fn)
	if ch and hb.ready_ok(hero, ch, ctx) then
		if fight.cast_spell(ch, ctx) then return true, 0.25, false end
	end

	-- 3) Radiant Bind (Dark Carnival: POINT | AOE magic-resistance reduction debuff FIRST!)
	local rb = hb.find_ab(hero, {"keeper_of_the_light_radiant_bind_dc", "keeper_of_the_light_radiant_bind"}, allow_fn)
	if rb and hb.ready_ok(hero, rb, ctx) then
		local rng = hb.ab_range(hero, rb, 750)
		local beh = hb.ab_beh(rb)
		if has(beh, B_POINT) then
			local x, y, sc, hits = fight.best_circle(hx, hy, units, 300, rng, 0.2, ctx.focus)
			if x and (hits >= 2 or sc >= 2.2) then
				return hb.cast_pos(rb, x, y, ctx)
			end
		elseif has(beh, B_UNIT) then
			local u = fight.best_unit(hx, hy, units, rng, 0, ctx.focus, true)
			if u then return hb.cast_tgt(rb, u.npc, ctx) end
		end
	end

	-- 4) Will-o-Wisp (Scepter AoE sleep/control on dense pack or boss)
	local wisp = hb.find_ab(hero, {"keeper_of_the_light_will_o_wisp"}, allow_fn)
	if wisp and hb.ready_ok(hero, wisp, ctx) and precious_ok(ctx) then
		local rng = hb.ab_range(hero, wisp, 900)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 650, rng, 0.4, ctx.focus)
		if x and (hits >= 4 or sc >= 3.5) then
			return hb.cast_pos(wisp, x, y, ctx)
		end
	end

	-- 5) Blinding Light (knockback + miss; Sanctified Shroud grants allies inside a damage barrier!)
	local bl = hb.find_ab(hero, {"keeper_of_the_light_blinding_light"}, allow_fn)
	if bl and hb.ready_ok(hero, bl, ctx) then
		local rng = hb.ab_range(hero, bl, 600)
		local shroud = hb.has_mod(hero, "modifier_item_dark_carnival_relic_sanctified_shroud")
		if shroud then
			local ally = hb.best_ally(hero, rng, "hurt", units)
			if ally then
				local ahp = Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))
				local ax, ay = origin(ally)
				if ahp < 0.65 and hb.enemies_in(units, ax, ay, 550) >= 1 then
					return hb.cast_pos(bl, ax, ay, ctx)
				end
			end
		end
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 550, rng, 0.2, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2 or hb.enemies_in(units, hx, hy, 350) >= 1) then
			return hb.cast_pos(bl, x, y, ctx)
		end
	end

	-- 6) Illuminate (prefer Spirit Form instant Illuminate; regular Illuminate only when safe!)
	local ill_sf = hb.find_ab(hero, {"keeper_of_the_light_spirit_form_illuminate"}, allow_fn)
	local ill = ill_sf or hb.find_ab(hero, {"keeper_of_the_light_illuminate"}, allow_fn)
	if ill and hb.ready_ok(hero, ill, ctx) then
		local is_sf = (ill == ill_sf) or hb.has_mod(hero, "modifier_keeper_of_the_light_spirit_form")
		if is_sf or (not ctx.kiting and ctx.hp >= 0.48 and hb.enemies_in(units, hx, hy, 320) == 0) then
			local x, y, sc, hits = fight.best_line(hx, hy, units, 375, 1550, 900, 0.65, ctx.focus)
			if x and (hits >= 2 or sc >= 2.0) then
				return hb.cast_pos(ill, x, y, ctx)
			end
		end
	end
	return false
end

-- =============================================================================
-- CRYSTAL MAIDEN: Chilling Cane toggle -> Brilliance Aura -> Frostbite (+ Igloo) ->
--                 Crystal Nova (+ Frosty Locket) -> Freezing Field (+ Arctic Coat POINT!)
-- =============================================================================
function hb.cm(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units
	local t = GameRules.GetGameTime()

	-- 1) Chilling Cane souvenir toggle (+spell dmg, +mana cost)
	local cane = hb.find_ab(hero, {"dark_carnival_chilling_cane"}, allow_fn)
	if cane and (Ability.GetLevel(cane) or 0) > 0 and not Ability.IsHidden(cane) and (t - hb.last_cane_t) >= 0.8 then
		local is_on = Ability.GetToggleState(cane)
		if not is_on and ctx.mana >= 0.30 then
			Ability.Toggle(cane, false, ctx.push == true, true, ctx.tag)
			hb.last_cane_t = t
		elseif is_on and ctx.mana < 0.14 then
			Ability.Toggle(cane, false, ctx.push == true, true, ctx.tag)
			hb.last_cane_t = t
		end
	end

	-- 2) Brilliance Aura (Dark Carnival: FRIENDLY UNIT_TARGET active mana restore!)
	local aura = hb.find_ab(hero, {"crystal_maiden_brilliance_aura_dc"}, allow_fn)
	if aura and hb.ready_ok(hero, aura, ctx) and has(hb.ab_beh(aura), B_UNIT) then
		local rng = hb.ab_range(hero, aura, 800)
		if ctx.mana < 0.72 then
			return hb.cast_tgt(aura, hero, ctx)
		end
		local ally = hb.best_ally(hero, rng, "mana", units)
		if ally then
			local mxm = NPC.GetMaxMana(ally) or 0
			if mxm > 0 and (NPC.GetMana(ally) or 0) / mxm < 0.55 then
				return hb.cast_tgt(aura, ally, ctx)
			end
		end
	end

	-- 3) Frostbite (piercing enemy shard; Miniature Igloo allows targeting hurt/frontline ALLIES + self for heal & counter-freeze!)
	local fb = hb.find_ab(hero, {"crystal_maiden_frostbite_dc", "crystal_maiden_frostbite"}, allow_fn)
	if fb and hb.ready_ok(hero, fb, ctx) then
		local rng = hb.ab_range(hero, fb, 600)
		local igloo = hb.has_mod(hero, "modifier_item_dark_carnival_relic_miniature_igloo")
		if igloo then
			if ctx.hp < 0.52 then
				return hb.cast_tgt(fb, hero, ctx)
			end
			local ally = hb.best_ally(hero, rng, "hurt", units)
			if ally then
				local ahp = Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))
				if ahp < 0.58 then
					return hb.cast_tgt(fb, ally, ctx)
				end
			end
		end
		local u = fight.best_unit(hx, hy, units, rng, 0, ctx.focus, true)
		if u and (u.big or u.hero or ctx.mana >= 0.25) then
			return hb.cast_tgt(fb, u.npc, ctx)
		end
	end

	-- 4) Crystal Nova (global + Glacial Guard ally barrier with Frosty Locket!)
	local nova = hb.find_ab(hero, {"crystal_maiden_crystal_nova"}, allow_fn)
	if nova and hb.ready_ok(hero, nova, ctx) then
		local locket = hb.has_mod(hero, "modifier_item_dark_carnival_relic_frosty_locket")
		local rng = locket and 2200 or hb.ab_range(hero, nova, 700)
		if locket then
			local ally = hb.best_ally(hero, rng, "hurt", units)
			if ally then
				local ahp = Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))
				local ax, ay = origin(ally)
				if ahp < 0.65 and hb.enemies_in(units, ax, ay, 450) >= 1 then
					return hb.cast_pos(nova, ax, ay, ctx)
				end
			end
		end
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 425, rng, 0.3, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2 or ctx.mana >= 0.35) then
			return hb.cast_pos(nova, x, y, ctx)
		end
	end

	-- 5) Freezing Field: supports BOTH standard NO_TARGET and Arctic Coat POINT-targeted (steered at 60Hz!)
	local ff = hb.find_ab(hero, {"crystal_maiden_freezing_field_dc", "crystal_maiden_freezing_field"}, allow_fn)
	if ff and hb.ready_ok(hero, ff, ctx) and precious_ok(ctx) then
		local beh = hb.ab_beh(ff)
		local has_arctic = hb.has_mod(hero, "modifier_item_dark_carnival_relic_arctic_coat")
		local safe = ctx.hp >= (has_arctic and 0.42 or 0.50) or NPC.HasState(hero, MAGIC_IMMUNE)
			or hb.has_mod(hero, "modifier_item_glimmer_cape_fade") or hb.has_mod(hero, "modifier_item_crimson_guard_extra")
		if safe and not ctx.kiting then
			if has(beh, B_POINT) or has_arctic then
				local rng = hb.ab_range(hero, ff, 1000)
				local x, y, sc, hits = fight.best_circle(hx, hy, units, 650, rng, 0.2, ctx.focus)
				if x and (hits >= 3 or sc >= 2.6) then
					hb.arctic_ff_t = t
					return hb.cast_pos(ff, x, y, ctx)
				end
			else
				local n_ff, sc_ff = hb.enemies_in(units, hx, hy, 720)
				if n_ff >= 4 or sc_ff >= 3.5 then
					return hb.cast_nt(ff, ctx)
				end
			end
		end
	end
	return false
end

-- =============================================================================
-- DARK SEER: Vacuum -> Vector Wall of Replica -> Surge -> Ion Shell (+ Kaleidoscope ground!)
-- =============================================================================
function hb.dark_seer(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units
	local t = GameRules.GetGameTime()

	-- 1) Wall of Replica right after Vacuum (or on dense pack/boss) using VECTOR TARGETING!
	local wall = hb.find_ab(hero, {"dark_seer_wall_of_replica_dc", "dark_seer_wall_of_replica"}, allow_fn)
	if wall and hb.ready_ok(hero, wall, ctx) and precious_ok(ctx) then
		local rng = hb.ab_range(hero, wall, 1000)
		local wx, wy
		if hb.vac_x and (t - hb.vac_t) <= 1.8 and dist(hx, hy, hb.vac_x, hb.vac_y) <= rng then
			wx, wy = hb.vac_x, hb.vac_y
		else
			local x, y, sc, hits = fight.best_circle(hx, hy, units, 320, rng, 0.3, ctx.focus)
			if x and (hits >= 4 or sc >= 3.5) then wx, wy = x, y end
		end
		if wx then
			local dx, dy = wx - hx, wy - hy
			local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
			local nx, ny = dx / dl, dy / dl
			return hb.cast_vec(wall, wx, wy, wx - ny * 450, wy + nx * 450, ctx)
		end
	end

	-- 2) Vacuum: pull pack together and remember coordinates for Wall!
	local vac = hb.find_ab(hero, {"dark_seer_vacuum_dc", "dark_seer_vacuum"}, allow_fn)
	if vac and hb.ready_ok(hero, vac, ctx) then
		local rng = hb.ab_range(hero, vac, 550)
		local rad = special(vac, {"radius"})
		if rad <= 0 then rad = 450 end
		local x, y, sc, hits = fight.best_circle(hx, hy, units, rad, rng, 0.25, ctx.focus)
		if x and (hits >= 3 or sc >= 3.0) then
			hb.vac_x, hb.vac_y, hb.vac_t = x, y, t
			return hb.cast_pos(vac, x, y, ctx)
		end
	end

	-- 3) Surge on hurt/kiting ally or self (Damathryx' Belt heals as target moves -> cast off-CD!)
	local surge = hb.find_ab(hero, {"dark_seer_surge_dc", "dark_seer_surge"}, allow_fn)
	if surge and hb.ready_ok(hero, surge, ctx) then
		local rng = hb.ab_range(hero, surge, 600)
		local belt = hb.has_mod(hero, "modifier_item_dark_carnival_relic_damathryx_belt")
		if ctx.kiting or ctx.hp < (belt and 0.88 or 0.62) then
			return hb.cast_tgt(surge, hero, ctx)
		end
		local ally = hb.best_ally(hero, rng, "hurt", units)
		if ally and (Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))) < (belt and 0.88 or 0.62) then
			return hb.cast_tgt(surge, ally, ctx)
		end
		if belt and #units >= 2 then
			local fl = hb.best_ally(hero, rng, "frontline", units)
			return hb.cast_tgt(surge, fl or hero, ctx)
		end
	end

	-- 4) Ion Shell: Ishkafel's Kaleidoscope souvenir allows ground placement (and disables enemy targeting) -> place cleanly!
	local shell = hb.find_ab(hero, {"dark_seer_ion_shell"}, allow_fn)
	if shell and hb.ready_ok(hero, shell, ctx) then
		local beh = hb.ab_beh(shell)
		local kaleid = hb.has_mod(hero, "modifier_item_dark_carnival_relic_ishkafels_kaleidoscope")
		if kaleid and has(beh, B_POINT) then
			local rng = hb.ab_range(hero, shell, 700)
			local x, y, sc, hits = fight.best_circle(hx, hy, units, 260, rng, 0.2, ctx.focus)
			if x and (hits >= 2 or sc >= 2.0) then
				return hb.cast_pos(shell, x, y, ctx)
			end
		end
		if fight.cast_spell(shell, ctx) then return true, 0.2, false end
		if has(beh, B_POINT) then
			local rng = hb.ab_range(hero, shell, 700)
			local x, y, sc, hits = fight.best_circle(hx, hy, units, 250, rng, 0.2, ctx.focus)
			if x and (hits >= 2 or sc >= 2.0) then
				return hb.cast_pos(shell, x, y, ctx)
			end
		end
	end
	return false
end

hb.DISPATCH.oracle              = hb.oracle
hb.DISPATCH.dazzle              = hb.dazzle
hb.DISPATCH.keeper_of_the_light = hb.kotl
hb.DISPATCH.crystal_maiden      = hb.cm
hb.DISPATCH.dark_seer           = hb.dark_seer
--#endregion

-- ===== heroes-ranged-venomancer-gyrocopter-sniper-lina--017.lua =====
--#region Heroes: Ranged (Venomancer, Gyrocopter, Sniper, Lina, Windranger, Mirana)

-- =============================================================================
-- VENOMANCER: Snakekiss (FRIENDLY heal/MS/AS) -> Gale -> Noxious Plague -> Plague Ward (+ Nesting Urn)
-- =============================================================================
function hb.venomancer(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units
	local t = GameRules.GetGameTime()

	-- 1) Snakekiss: Dark Carnival custom FRIENDLY heal + HoT + MS/AS (or Serpent Locket DPS burst!)
	local kiss = hb.find_ab(hero, {"venomancer_snakekiss"}, allow_fn)
	if kiss and hb.ready_ok(hero, kiss, ctx) then
		local rng = hb.ab_range(hero, kiss, 600)
		local has_locket = hb.has_mod(hero, "modifier_item_dark_carnival_relic_serpent_locket")
		local ally = hb.best_ally(hero, rng, "hurt", units)
		local ahp = ally and (Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))) or 1
		if ally and (ahp < 0.78 or (has_locket and ctx.big)) and ahp <= ctx.hp + 0.12 then
			return hb.cast_tgt(kiss, ally, ctx)
		elseif ctx.hp < 0.82 or has_locket or ctx.big then
			return hb.cast_tgt(kiss, hero, ctx)
		end
	end

	-- 2) Venomous Gale: debuff FIRST before nukes
	local gale = hb.find_ab(hero, {"venomancer_venomous_gale"}, allow_fn)
	if gale and hb.ready_ok(hero, gale, ctx) then
		local rng = hb.ab_range(hero, gale, 850)
		local x, y, sc, hits = fight.best_line(hx, hy, units, 250, rng, 1200, 0.1, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2 or ctx.big) then
			return hb.cast_pos(gale, x, y, ctx)
		end
	end

	-- 3) Noxious Plague: ultimate on boss or dense pack
	local ult = hb.find_ab(hero, {"venomancer_noxious_plague"}, allow_fn)
	if ult and hb.ready_ok(hero, ult, ctx) and precious_ok(ctx) then
		local rng = hb.ab_range(hero, ult, 850)
		local u = fight.best_unit(hx, hy, units, rng, 450, ctx.focus, true)
		if u and (u.big or u.hero or hb.enemies_in(units, u.x, u.y, 450) >= 3) then
			return hb.cast_tgt(ult, u.npc, ctx)
		end
	end

	-- 4) Plague Ward: spam on cooldown; with Nesting Urn souvenir, stack near previous ward to absorb!
	local ward = hb.find_ab(hero, {"venomancer_plague_ward"}, allow_fn)
	if ward and hb.ready_ok(hero, ward, ctx) and ctx.mana >= 0.15 then
		local rng = hb.ab_range(hero, ward, 850)
		local urn = hb.has_mod(hero, "modifier_item_dark_carnival_relic_nesting_urn")
		local wx, wy
		if urn and hb.ward_x and (t - hb.ward_t) < 25 and dist(hx, hy, hb.ward_x, hb.ward_y) <= rng then
			wx, wy = hb.ward_x, hb.ward_y
		else
			local u = ctx.focus or fight.nearest(hx, hy, units)
			if u then
				local dx, dy = u.x - hx, u.y - hy
				local d = math.max(1, math.sqrt(dx * dx + dy * dy))
				local place_d = math.min(rng - 40, math.max(220, d * 0.65))
				wx, wy = hx + dx / d * place_d, hy + dy / d * place_d
			end
		end
		if wx then
			hb.ward_x, hb.ward_y, hb.ward_t = wx, wy, t
			return hb.cast_pos(ward, wx, wy, ctx)
		end
	end
	return false
end

-- =============================================================================
-- GYROCOPTER: Flak (+ Satanic sync) -> Homing Missile (+ Aviator's Radio!) ->
--             Rocket Barrage (+ Rocket Rig turret on bosses!) ->
--             VECTOR-STEERED Call Down (+ Wingman's Badge / Napalm Array!)
-- =============================================================================
-- Compute optimal directional vector end-point (ex, ey) for Gyrocopter Call Down starting at (sx, sy):
-- leads moving bosses along their velocity vector, or aligns the strike line through the densest
-- secondary cluster of enemies so EVERY rocket strike lands on targets!
function hb.gyro_calldown_dir(hx, hy, sx, sy, units, focus)
	-- 1) Pick best line direction across 12 compass rays + direct target-to-target rays from (sx, sy)
	local best_dx, best_dy, best_sc = nil, nil, -1
	local function eval_dir(ux, uy)
		local sc = 0
		for i = 1, #units do
			local u = units[i]
			-- Predict enemy position 1.4s ahead (average Call Down strike delay)
			local px = u.x + (u.vx or 0) * 1.4
			local py = u.y + (u.vy or 0) * 1.4
			local rx, ry = px - sx, py - sy
			local along = rx * ux + ry * uy
			if along >= -180 and along <= 1050 then
				local side = math.abs(rx * uy - ry * ux)
				if side <= 340 then
					local w = (u.weight or 1) * (u.big and 2.2 or 1.0)
					if focus and u.npc == focus.npc then w = w * 1.4 end
					-- Slight preference for hits in the 120..850u follow-up strike band
					if along >= 100 and along <= 850 then w = w * 1.2 end
					sc = sc + w
				end
			end
		end
		if sc > best_sc then
			best_sc, best_dx, best_dy = sc, ux, uy
		end
	end
	-- Candidate A: focus/boss velocity direction (tracks moving bosses cleanly!)
	if focus then
		local vx, vy = focus.vx or 0, focus.vy or 0
		local sp = math.sqrt(vx * vx + vy * vy)
		if sp >= 40 then
			eval_dir(vx / sp, vy / sp)
		end
	end
	-- Candidate B: ray from (sx, sy) toward each other enemy within 1050u
	for i = 1, #units do
		local u = units[i]
		local rx, ry = u.x - sx, u.y - sy
		local rl = math.sqrt(rx * rx + ry * ry)
		if rl >= 90 and rl <= 1150 then
			eval_dir(rx / rl, ry / rl)
		end
	end
	-- Candidate C: 8 compass directions around (sx, sy)
	for k = 0, 7 do
		local ang = k * 0.785398
		eval_dir(math.cos(ang), math.sin(ang))
	end
	if not best_dx then
		local dx, dy = sx - hx, sy - hy
		local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
		best_dx, best_dy = dx / dl, dy / dl
	end
	return sx + best_dx * 650, sy + best_dy * 650
end

function hb.gyro(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units
	local has_radio = hb.has_mod(hero, "modifier_item_dark_carnival_relic_aviators_radio")
	local has_wing = hb.has_mod(hero, "modifier_item_dark_carnival_relic_wingmans_badge")
	local has_napalm = hb.has_mod(hero, "modifier_item_dark_carnival_relic_napalm_array")
	local has_rig = hb.has_mod(hero, "modifier_item_dark_carnival_relic_rocket_rig")

	-- 1) Flak Cannon (+ sync Satanic if hurt while pack/boss is in attack range!)
	local flak = hb.find_ab(hero, {"gyrocopter_flak_cannon"}, allow_fn)
	if flak and hb.ready_ok(hero, flak, ctx) then
		local n_flak = hb.enemies_in(units, hx, hy, 1100)
		if n_flak >= 2 or ctx.big then
			if ctx.hp < 0.72 and not NPC.HasState(hero, MUTED) then
				local sat = NPC.GetItem(hero, "item_satanic", true)
				if sat and ready(hero, sat) then
					Ability.CastNoTarget(sat, false, ctx.push == true, true, ctx.tag)
					mark(sat)
				end
			end
			return hb.cast_nt(flak, ctx)
		end
	end

	-- 2) Homing Missile (DC: applies dmg amp; Aviator's Radio triggers a FREE Call Down at impact!)
	local mis = hb.find_ab(hero, {"gyrocopter_homing_missile_dc", "gyrocopter_homing_missile"}, allow_fn)
	if mis and hb.ready_ok(hero, mis, ctx) then
		local rng = hb.ab_range(hero, mis, 1050)
		local u = fight.best_unit(hx, hy, units, rng, has_radio and 400 or 0, ctx.focus, true)
		if u and (u.big or u.hero or has_radio or ctx.mana >= 0.25) then
			return hb.cast_tgt(mis, u.npc, ctx)
		end
	end

	-- 3) Rocket Barrage: handles standard NO_TARGET AND Rocket Rig souvenir (ally buff or ground turret — works on solo bosses too!)
	local rb = hb.find_ab(hero, {"gyrocopter_rocket_barrage_dc", "gyrocopter_rocket_barrage"}, allow_fn)
	if rb and hb.ready_ok(hero, rb, ctx) then
		local beh = hb.ab_beh(rb)
		if has(beh, B_POINT) or has(beh, B_UNIT) or has_rig then
			local rng = hb.ab_range(hero, rb, 800)
			if has(beh, B_UNIT) then
				local ally = hb.best_ally(hero, rng, "frontline", units)
				if ally then
					local ax, ay = origin(ally)
					local an, asc = hb.enemies_in(units, ax, ay, 440)
					if an >= 2 or asc >= 2.2 then
						return hb.cast_tgt(rb, ally, ctx)
					end
				end
			end
			if has(beh, B_POINT) then
				local x, y, sc, hits = fight.best_circle(hx, hy, units, 420, rng, 0.1, ctx.focus)
				if x and (hits >= 2 or sc >= 2.0 or ctx.big) then
					return hb.cast_pos(rb, x, y, ctx)
				end
			end
		else
			if hb.enemies_in(units, hx, hy, 440) >= 1 then
				return hb.cast_nt(rb, ctx)
			end
		end
	end

	-- 4) Call Down: ALWAYS vector-steered along moving boss velocity / densest secondary enemy line!
	--    (In Dota 2 7.35+ & Dark Carnival Call Down is vector-targeted; sending VECTOR_TARGET_POSITION + CAST_POSITION
	--    steers the strike line even if high behavior bits shift, and cleanly falls back to CAST_POSITION otherwise.)
	--    Wingman's Badge summons 2 Wingmen per strike & Napalm Array leaves burning DoT -> fire eagerly on bosses!
	local cd = hb.find_ab(hero, {"gyrocopter_call_down_dc", "gyrocopter_call_down"}, allow_fn)
	if cd and hb.ready_ok(hero, cd, ctx) and (precious_ok(ctx) or has_wing or has_napalm) then
		local rng = hb.ab_range(hero, cd, 1000)
		local sx, sy, sc, hits = fight.best_circle(hx, hy, units, 460, rng, 1.0, ctx.focus)
		local ok_cd = sx and (hits >= 3 or sc >= 3.0 or ((has_wing or has_napalm) and (hits >= 2 or sc >= 2.2)))
		if ok_cd then
			local ex, ey = hb.gyro_calldown_dir(hx, hy, sx, sy, units, ctx.focus)
			return hb.cast_vec(cd, sx, sy, ex, ey, ctx)
		end
	end
	return false
end

-- =============================================================================
-- SNIPER: Concussive Grenade peel -> Active Headshot (Sawed-Off Barrel!) ->
--         Shrapnel (no double-stack!) -> Safe Take Aim (+ Drum Mag) -> Assassinate (+ Training Scope)
-- =============================================================================
function hb.sniper(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units
	local t = GameRules.GetGameTime()

	-- 1) Concussive Grenade (Shard knockback peel when melee approaches!)
	local cg = hb.find_ab(hero, {"sniper_concussive_grenade"}, allow_fn)
	if cg and hb.ready_ok(hero, cg, ctx) then
		local near = fight.nearest(hx, hy, units)
		if near and dist(hx, hy, near.x, near.y) <= 380 then
			return hb.cast_pos(cg, (hx + near.x) * 0.5, (hy + near.y) * 0.5, ctx)
		end
	end

	-- 2) Active Headshot (Sawed-Off Barrel souvenir: guaranteed Headshot cone blast!)
	local hs = hb.find_ab(hero, {"sniper_headshot_dc"}, allow_fn)
	if hs and hb.ready_ok(hero, hs, ctx) and has(hb.ab_beh(hs), B_POINT) then
		local rng = hb.ab_range(hero, hs, 600)
		local x, y, sc, hits = fight.best_line(hx, hy, units, 300, rng, 0, 0.1, ctx.focus)
		if x and hits >= 1 then
			return hb.cast_pos(hs, x, y, ctx)
		end
	end

	-- 3) Shrapnel (never double-stack the same circle within 4s; Flak Bombs explode dying creeps!)
	local sh = hb.find_ab(hero, {"sniper_shrapnel"}, allow_fn)
	if sh and hb.ready_ok(hero, sh, ctx) then
		local rng = hb.ab_range(hero, sh, 1600)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 450, rng, 0.8, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2) then
			local same_spot = hb.shrap_x and (t - hb.shrap_t) < 4.5 and dist(x, y, hb.shrap_x, hb.shrap_y) < 340
			if not same_spot then
				hb.shrap_x, hb.shrap_y, hb.shrap_t = x, y, t
				return hb.cast_pos(sh, x, y, ctx)
			end
		end
	end

	-- 4) Safe Take Aim (slows Sniper; Drum Magazine stacks +50 AS/attack so allow at >= 300u if no melee is adjacent!)
	local ta = hb.find_ab(hero, {"sniper_take_aim_dc", "sniper_take_aim"}, allow_fn)
	if ta and hb.ready_ok(hero, ta, ctx) and not ctx.kiting then
		local has_drum = hb.has_mod(hero, "modifier_item_dark_carnival_relic_drum_magazine")
		local near = fight.nearest(hx, hy, units)
		if near then
			local nd = dist(hx, hy, near.x, near.y)
			local close_melee = 0
			for i = 1, #units do
				local u = units[i]
				if not u.ranged and not u.caster_boss and dist(hx, hy, u.x, u.y) < 310 then
					close_melee = close_melee + 1
				end
			end
			local min_safe = (has_drum and close_melee == 0) and 290 or 420
			if nd >= min_safe and nd <= fighting_range(ctx) + 340 then
				return hb.cast_nt(ta, ctx)
			end
		end
	end

	-- 5) Assassinate (boss/captain at safe range; Training Scope pierces cone + permanently scales Agility on Captain kills!)
	local ass = hb.find_ab(hero, {"sniper_assassinate_dc", "sniper_assassinate"}, allow_fn)
	if ass and hb.ready_ok(hero, ass, ctx) and not ctx.kiting and hb.enemies_in(units, hx, hy, 400) == 0 then
		local rng = hb.ab_range(hero, ass, 2800)
		local has_scope = hb.has_mod(hero, "modifier_item_dark_carnival_relic_training_scope")
		local u = fight.best_unit(hx, hy, units, rng, has_scope and 350 or 0, ctx.focus, false)
		if u and (u.big or u.hero or (has_scope and #units >= 2)) then
			return hb.cast_tgt(ass, u.npc, ctx)
		end
	end
	return false
end

-- =============================================================================
-- LINA: Flame Cloak (Scepter) -> Dragon Slave (+ Dancing Dragon LSA!) ->
--       Light Strike Array (+ Brightest Core!) -> Laguna Blade (+ Splintered Bolt!)
-- =============================================================================
function hb.lina(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Flame Cloak (Scepter spell amp + flying + magic resist)
	local fc = hb.find_ab(hero, {"lina_flame_cloak"}, allow_fn)
	if fc and hb.ready_ok(hero, fc, ctx) and (ctx.big or #units >= 3 or ctx.hp < 0.65) then
		return hb.cast_nt(fc, ctx)
	end

	-- 2) Dragon Slave (Dancing Dragon spawns Light Strike Arrays along its full line!)
	local ds = hb.find_ab(hero, {"lina_dragon_slave_dc", "lina_dragon_slave"}, allow_fn)
	if ds and hb.ready_ok(hero, ds, ctx) then
		local rng = hb.ab_range(hero, ds, 1075)
		if hb.has_mod(hero, "modifier_item_dark_carnival_relic_dancing_dragon") then rng = math.max(rng, 1450) end
		local x, y, sc, hits = fight.best_line(hx, hy, units, 260, rng, 1200, 0.35, ctx.focus)
		if x and (hits >= 2 or sc >= 1.8 or ctx.mana >= 0.30) then
			return hb.cast_pos(ds, x, y, ctx)
		end
	end

	-- 3) Light Strike Array (Brightest Core launches fireballs toward nearest enemies!)
	local lsa = hb.find_ab(hero, {"lina_light_strike_array"}, allow_fn)
	if lsa and hb.ready_ok(hero, lsa, ctx) then
		local rng = hb.ab_range(hero, lsa, 625)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 250, rng, 0.6, ctx.focus)
		if x and (hits >= 2 or sc >= 2.0 or ctx.mana >= 0.35) then
			return hb.cast_pos(lsa, x, y, ctx)
		end
	end

	-- 4) Laguna Blade (boss/heavy target; Splintered Bolt hits extra targets in cone -> eager on packs too!)
	local lag = hb.find_ab(hero, {"lina_laguna_blade"}, allow_fn)
	if lag and hb.ready_ok(hero, lag, ctx) and (precious_ok(ctx) or hb.has_mod(hero, "modifier_item_dark_carnival_relic_splintered_bolt")) then
		local rng = hb.ab_range(hero, lag, 600)
		local has_splint = hb.has_mod(hero, "modifier_item_dark_carnival_relic_splintered_bolt")
		local u = fight.best_unit(hx, hy, units, rng, has_splint and 350 or 0, ctx.focus, true)
		if u and (u.big or u.hero or (has_splint and #units >= 3) or (u.hp or 0) >= attack_damage(hero) * 3.0) then
			return hb.cast_tgt(lag, u.npc, ctx)
		end
	end
	return false
end

-- =============================================================================
-- WINDRANGER: Windrun (+ Bladed Fletchettes!) -> Shackleshot (+ Sunbreeze Twine!) ->
--             Gale Force (VECTOR peel!) -> Focus Fire (+ Scattering Prism Whirlwind!) -> Powershot
-- =============================================================================
function hb.windrunner(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Windrun (100% physical evasion + MS; Bladed Fletchettes turns it into a global team aura!)
	local wr = hb.find_ab(hero, {"windrunner_windrun_dc", "windrunner_windrun"}, allow_fn)
	if wr and hb.ready_ok(hero, wr, ctx) then
		local global_a = hb.has_mod(hero, "modifier_item_dark_carnival_relic_bladed_fletchettes")
		if ctx.hp < 0.72 or ctx.kiting or hb.enemies_in(units, hx, hy, 400) >= 1 or (global_a and #units >= 2) then
			return hb.cast_nt(wr, ctx)
		end
	end

	-- 2) Gale Force (Shard VECTOR TARGETING: push swarming enemies AWAY from hero/allies!)
	local gf = hb.find_ab(hero, {"windrunner_gale_force_dc", "windrunner_gale_force"}, allow_fn)
	if gf and hb.ready_ok(hero, gf, ctx) then
		local rng = hb.ab_range(hero, gf, 1200)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 450, rng, 0.2, ctx.focus)
		if x and (hits >= 3 or (hb.enemies_in(units, hx, hy, 420) >= 2)) then
			local dx, dy = x - hx, y - hy
			local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
			return hb.cast_vec(gf, x, y, x + (dx / dl) * 500, y + (dy / dl) * 500, ctx)
		end
	end

	-- 3) Shackleshot (Dark Carnival hits all enemies behind target! Sunbreeze Twine grants dmg amp per hit!)
	local sh = hb.find_ab(hero, {"windrunner_shackleshot_dc", "windrunner_shackleshot"}, allow_fn)
	if sh and hb.ready_ok(hero, sh, ctx) then
		local rng = hb.ab_range(hero, sh, 800)
		local u = fight.best_unit(hx, hy, units, rng, 280, ctx.focus, true)
		if u then return hb.cast_tgt(sh, u.npc, ctx) end
	end

	-- 4) Focus Fire (+ Scattering Prism souvenir: SELF-CAST Whirlwind AoE; cancel if 0 enemies left in range!)
	local ff_cancel = hb.find_ab(hero, {"windrunner_focusfire_cancel_dc", "windrunner_focusfire_cancel"}, allow_fn)
	if ff_cancel and hb.ready_ok(hero, ff_cancel, ctx) and not Ability.IsHidden(ff_cancel) then
		if hb.enemies_in(units, hx, hy, fighting_range(ctx) + 250) == 0 then
			return hb.cast_nt(ff_cancel, ctx)
		end
	end
	local ff = hb.find_ab(hero, {"windrunner_focusfire_dc", "windrunner_focusfire"}, allow_fn)
	if ff and hb.ready_ok(hero, ff, ctx) and precious_ok(ctx) then
		local tteam = Ability.GetTargetTeam(ff) or 0
		local can_whirl = has(tteam, TEAM_FRIENDLY_BIT) or hb.has_mod(hero, "modifier_item_dark_carnival_relic_scattering_prism")
		if can_whirl and #units >= 3 and not (ctx.focus and ctx.focus.big and #units <= 2) then
			if hb.enemies_in(units, hx, hy, fighting_range(ctx) + 150) >= 2 then
				return hb.cast_tgt(ff, hero, ctx)
			end
		end
		local rng = hb.ab_range(hero, ff, 600)
		local u = fight.best_unit(hx, hy, units, rng, 0, ctx.focus, false)
		if u and (u.big or u.hero or (u.hp or 0) >= attack_damage(hero) * 3.0) then
			return hb.cast_tgt(ff, u.npc, ctx)
		end
	end

	-- 5) Powershot (channeled line; Behemoth's Sinew permanently adds +8 dmg when killing Elite/Captain/Boss within 3s!)
	local ps = hb.find_ab(hero, {"windrunner_powershot_dc", "windrunner_powershot"}, allow_fn)
	if ps and hb.ready_ok(hero, ps, ctx) and not ctx.kiting and ctx.hp >= 0.48 and hb.enemies_in(units, hx, hy, 320) == 0 then
		local sinew = hb.has_mod(hero, "modifier_item_dark_carnival_relic_behemoths_sinew")
		if sinew then
			local best_b, best_hp = nil, math.huge
			for i = 1, #units do
				local u = units[i]
				if (u.big or u.hero) and dist(hx, hy, u.x, u.y) <= 2100 and (u.hp or 0) < best_hp then
					local mhp = math.max(1, Entity.GetMaxHealth(u.npc))
					if (u.hp or mhp) / mhp <= 0.55 then
						best_hp, best_b = u.hp or mhp, u
					end
				end
			end
			if best_b then
				return hb.cast_pos(ps, best_b.x, best_b.y, ctx)
			end
		end
		local x, y, sc, hits = fight.best_line(hx, hy, units, 160, 2200, 3000, 0.5, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2 or (sinew and sc >= 1.5)) then
			return hb.cast_pos(ps, x, y, ctx)
		end
	end
	return false
end

-- =============================================================================
-- MIRANA: Celestial Quiver autocast -> Solar Flare -> Starstorm (+ Starcaller!) ->
--         Sacred Arrow -> Safe Leap (+ Moonstrider Saddle!)
-- =============================================================================
function hb.mirana(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Solar Flare (Dark Carnival team AS + dmg ultimate; Sunburst Quiver amps heavily!)
	local flare = hb.find_ab(hero, {"mirana_solar_flare"}, allow_fn)
	if flare and hb.ready_ok(hero, flare, ctx) and (precious_ok(ctx) or hb.has_mod(hero, "modifier_item_dark_carnival_relic_sunburst_quiver")) then
		local sunb = hb.has_mod(hero, "modifier_item_dark_carnival_relic_sunburst_quiver")
		if hb.enemies_in(units, hx, hy, 1050) >= (sunb and 2 or 3) or ctx.big then
			return hb.cast_nt(flare, ctx)
		end
	end

	-- 2) Starstorm: handles BOTH standard NO_TARGET and Starcaller's Sight (POINT channeled)!
	local star = hb.find_ab(hero, {"mirana_starfall_dc", "mirana_starfall"}, allow_fn)
	if star and hb.ready_ok(hero, star, ctx) then
		local beh = hb.ab_beh(star)
		if has(beh, B_POINT) then
			if not ctx.kiting and ctx.hp >= 0.48 and hb.enemies_in(units, hx, hy, 300) == 0 then
				local rng = hb.ab_range(hero, star, 900)
				local x, y, sc, hits = fight.best_circle(hx, hy, units, 450, rng, 0.3, ctx.focus)
				if x and (hits >= 2 or sc >= 2.4) then
					return hb.cast_pos(star, x, y, ctx)
				end
			end
		else
			local n_s, sc_s = hb.enemies_in(units, hx, hy, 620)
			if n_s >= 2 or sc_s >= 2.4 or (n_s >= 1 and ctx.mana >= 0.35) then
				return hb.cast_nt(star, ctx)
			end
		end
	end

	-- 3) Sacred Arrow
	local arr = hb.find_ab(hero, {"mirana_arrow"}, allow_fn)
	if arr and hb.ready_ok(hero, arr, ctx) then
		local x, y, sc, hits = fight.best_line(hx, hy, units, 140, 1500, 950, 0.25, ctx.focus)
		if x and (sc >= 2.0 or ctx.big or ctx.mana >= 0.35) then
			return hb.cast_pos(arr, x, y, ctx)
		end
	end

	-- 4) Safe Leap (escape if swarmed at low HP, or Moonstrider Saddle invuln + team buff!)
	local leap = hb.find_ab(hero, {"mirana_leap"}, allow_fn)
	if leap and hb.ready_ok(hero, leap, ctx) then
		local fx, fy = hb.hero_forward(hero)
		if fx then
			local lx, ly = hx + fx * 550, hy + fy * 550
			local land_n = hb.enemies_in(units, lx, ly, 300)
			local close_n = hb.enemies_in(units, hx, hy, 320)
			local moon = hb.has_mod(hero, "modifier_item_dark_carnival_relic_moonstrider_saddle")
			if land_n == 0 and ((close_n >= 2 and ctx.hp < 0.55) or (moon and ctx.big and close_n >= 1)) then
				return hb.cast_nt(leap, ctx)
			end
		end
	end
	return false
end

hb.DISPATCH.venomancer = hb.venomancer
hb.DISPATCH.gyrocopter = hb.gyro
hb.DISPATCH.sniper     = hb.sniper
hb.DISPATCH.lina       = hb.lina
hb.DISPATCH.windrunner = hb.windrunner
hb.DISPATCH.mirana     = hb.mirana
--#endregion

-- ===== heroes-agile-kez-marci-void-spirit-slark-ursa-tr-018.lua =====
--#region Heroes: Agile (Kez, Marci, Void Spirit, Slark, Ursa, Troll Warlord)

-- =============================================================================
-- KEZ: Dual-stance Katana + Sai brain!
--   Katana: Echo Slash (+ Resonant Uchigatana) -> Grappling Claw (+ Kraw's Old Faithful) ->
--           Kazurai Katana active burst -> Raptor Dance (debuff-immune AoE slash!)
--   Sai:    Raven's Veil (+ Shadowhawk's Charm team buff!) -> Falcon Rush -> Talon Toss (bouncing silence!)
--   Never spams Shodo Sai (which disarms Kez!). Smartly swaps stance when current skills are on CD!
-- =============================================================================
function hb.kez(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units
	local t = GameRules.GetGameTime()

	-- Katana stance abilities (visible when holding Katana)
	local rdance = hb.find_ab(hero, {"kez_raptor_dance"}, allow_fn)
	if rdance and hb.ready_ok(hero, rdance, ctx) and precious_ok(ctx) then
		if hb.enemies_in(units, hx, hy, 450) >= 3 or (ctx.big and hb.enemies_in(units, hx, hy, 450) >= 1) then
			return hb.cast_nt(rdance, ctx)
		end
	end

	local eslash = hb.find_ab(hero, {"kez_echo_slash"}, allow_fn)
	if eslash and hb.ready_ok(hero, eslash, ctx) then
		local x, y, sc, hits = fight.best_line(hx, hy, units, 240, 620, 0, 0.25, ctx.focus)
		if x and (hits >= 2 or sc >= 2.0 or ctx.mana >= 0.25) then
			return hb.cast_pos(eslash, x, y, ctx)
		end
	end

	local gclaw = hb.find_ab(hero, {"kez_grappling_claw"}, allow_fn)
	if gclaw and hb.ready_ok(hero, gclaw, ctx) and ctx.hp >= 0.40 then
		local rng = hb.ab_range(hero, gclaw, 800)
		local kraw = hb.has_mod(hero, "modifier_item_dark_carnival_relic_kraws_old_faithful")
		local u = fight.best_unit(hx, hy, units, rng, 0, ctx.focus, false)
		if u and dist(hx, hy, u.x, u.y) >= (kraw and 155 or 220) then
			return hb.cast_tgt(gclaw, u.npc, ctx)
		end
	end

	local kkat = hb.find_ab(hero, {"kez_kazurai_katana"}, allow_fn)
	if kkat and hb.ready_ok(hero, kkat, ctx) and has(hb.ab_beh(kkat), B_UNIT) then
		local u = fight.best_unit(hx, hy, units, 300, 0, ctx.focus, false)
		if u and (u.big or u.hero or (u.hp or 0) > attack_damage(hero) * 2.0) then
			return hb.cast_tgt(kkat, u.npc, ctx)
		end
	end

	-- Sai stance abilities (visible when holding Sai)
	-- Adept's Talon souvenir: Shodo Sai parries ANY damage type + applies 50% lifesteal mark -> defensive parry!
	if hb.has_mod(hero, "modifier_item_dark_carnival_relic_adepts_talon") then
		local shodo = hb.find_ab(hero, {"kez_shodo_sai"}, allow_fn)
		if shodo and hb.ready_ok(hero, shodo, ctx) then
			local n_close = hb.enemies_in(units, hx, hy, 420)
			if (ctx.hp < 0.56 and n_close >= 1) or n_close >= 3 then
				local near = fight.nearest(hx, hy, units)
				if near and has(hb.ab_beh(shodo), B_POINT) then
					return hb.cast_pos(shodo, near.x, near.y, ctx)
				elseif has(hb.ab_beh(shodo), B_NO_TARGET) then
					return hb.cast_nt(shodo, ctx)
				end
			end
		end
	end

	local rveil = hb.find_ab(hero, {"kez_ravens_veil"}, allow_fn)
	local shawk = hb.has_mod(hero, "modifier_item_dark_carnival_relic_shadowhawks_charm")
	if rveil and hb.ready_ok(hero, rveil, ctx) and (precious_ok(ctx) or ctx.hp < 0.45 or shawk) then
		if hb.enemies_in(units, hx, hy, 650) >= (shawk and 1 or 2) or ctx.hp < 0.45 then
			return hb.cast_nt(rveil, ctx)
		end
	end

	local frush = hb.find_ab(hero, {"kez_falcon_rush"}, allow_fn)
	if frush and hb.ready_ok(hero, frush, ctx) then
		if hb.enemies_in(units, hx, hy, 600) >= 1 then
			return hb.cast_nt(frush, ctx)
		end
	end

	local ttoss = hb.find_ab(hero, {"kez_talon_toss"}, allow_fn)
	if ttoss and hb.ready_ok(hero, ttoss, ctx) then
		local rng = hb.ab_range(hero, ttoss, 1100)
		local u = fight.best_unit(hx, hy, units, rng, 350, ctx.focus, true)
		if u then return hb.cast_tgt(ttoss, u.npc, ctx) end
	end

	-- Smart weapon swap: if current stance spells are all on CD and >= 2.2s since last swap, flip to the other stance!
	local sw = hb.find_ab(hero, {"kez_switch_weapons"}, allow_fn)
	if sw and hb.ready_ok(hero, sw, ctx) and (t - (hb.stance_t or -99)) >= 2.2 and hb.enemies_in(units, hx, hy, 750) >= 1 then
		hb.stance_t = t
		return hb.cast_nt(sw, ctx)
	end
	return false
end

-- =============================================================================
-- MARCI: Grapple Throw (Porter's Gauntlets) -> Bodyguard (NO_TARGET or ally) ->
--        Unleash -> Special Delivery -> Enemy-only Dispose
-- =============================================================================
function hb.marci(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Grapple Throw (Porter's Gauntlets souvenir): throw held units immediately into densest enemy pack!
	local gthrow = hb.find_ab(hero, {"marci_grapple_throw_dc"}, allow_fn)
	if gthrow and hb.ready_ok(hero, gthrow, ctx) then
		local rng = hb.ab_range(hero, gthrow, 650)
		local x, y, _, hits = fight.best_circle(hx, hy, units, 300, rng, 0.25, ctx.focus)
		if x and hits >= 1 then
			return hb.cast_pos(gthrow, x, y, ctx)
		end
		return hb.cast_pos(gthrow, hx, hy, ctx)
	end

	-- 2) Bodyguard: handles BOTH Royal Escort Sash (NO_TARGET aura) and standard UNIT_TARGET!
	local bg = hb.find_ab(hero, {"marci_bodyguard_dc", "marci_bodyguard"}, allow_fn)
	if bg and hb.ready_ok(hero, bg, ctx) then
		local beh = hb.ab_beh(bg)
		if has(beh, B_NO_TARGET) and not has(beh, B_UNIT) then
			if hb.enemies_in(units, hx, hy, 700) >= 1 then
				return hb.cast_nt(bg, ctx)
			end
		else
			local rng = hb.ab_range(hero, bg, 600)
			local ally = hb.best_ally(hero, rng, "frontline", units)
			if ally and (ctx.big or hb.enemies_in(units, hx, hy, 700) >= 2) then
				return hb.cast_tgt(bg, ally, ctx)
			elseif ctx.hp < 0.65 and hb.enemies_in(units, hx, hy, 600) >= 1 then
				return hb.cast_tgt(bg, hero, ctx)
			end
		end
	end

	-- 3) Unleash on boss or pack
	local ult = hb.find_ab(hero, {"marci_unleash"}, allow_fn)
	if ult and hb.ready_ok(hero, ult, ctx) and precious_ok(ctx) then
		if hb.enemies_in(units, hx, hy, 550) >= 2 or ctx.big then
			return hb.cast_nt(ult, ctx)
		end
	end

	-- 3b) Springstep Boots souvenir: landing from Rebound (marci_companion_run) grants a full Unleash Fury combo
	--     or extends active Unleash by +3s! Bounce off a safe ally (or focus if allowed) onto the enemy cluster!
	if hb.has_mod(hero, "modifier_item_dark_carnival_relic_springstep_boots") and ctx.hp >= 0.46 and not ctx.kiting then
		local reb = hb.find_ab(hero, {"marci_companion_run_dc", "marci_companion_run"}, allow_fn)
		if reb and hb.ready_ok(hero, reb, ctx) then
			local rng = hb.ab_range(hero, reb, 800)
			local anchor = hb.best_ally(hero, rng, "frontline", units)
			if not anchor and ctx.focus and dist(hx, hy, ctx.focus.x, ctx.focus.y) <= rng then
				local tteam = Ability.GetTargetTeam(reb) or 0
				if has(tteam, TEAM_ENEMY_BIT) then anchor = ctx.focus.npc end
			end
			if anchor then
				local ax, ay = origin(anchor)
				local x, y, sc, hits = fight.best_circle(ax, ay, units, 320, 680, 0.25, ctx.focus)
				if x and (hits >= 1 or sc >= 1.5) and hb.enemies_in(units, x, y, 280) <= 5 then
					return hb.cast_vec_tgt(reb, anchor, x, y, ctx)
				end
			end
		end
	end

	-- 4) Special Delivery (Dark Carnival custom POINT courier nuke!)
	local sd = hb.find_ab(hero, {"marci_special_delivery_dc"}, allow_fn)
	if sd and hb.ready_ok(hero, sd, ctx) then
		local x, y, sc, hits = fight.best_line(hx, hy, units, 220, 1000, 900, 0.15, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2) then
			return hb.cast_pos(sd, x, y, ctx)
		end
	end

	-- 5) Dispose (ENEMIES ONLY! Never grab allies!)
	local grap = hb.find_ab(hero, {"marci_grapple_dc", "marci_grapple"}, allow_fn)
	if grap and hb.ready_ok(hero, grap, ctx) then
		local rng = hb.ab_range(hero, grap, 185)
		local u = fight.best_unit(hx, hy, units, rng, 0, ctx.focus, false)
		if u and dist(hx, hy, u.x, u.y) <= rng + 40 then
			return hb.cast_tgt(grap, u.npc, ctx)
		end
	end
	return false
end

-- =============================================================================
-- VOID SPIRIT: Resonant Pulse (+ Reverberating Gloves!) -> Vector Aether Remnant ->
--              Dissimilate (dodge/nuke!) -> Safe Astral Step (+ Dimensional Blade / Aether Echoes)
-- =============================================================================
function hb.void_spirit(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Resonant Pulse (physical shield + AoE nuke; Reverberating Gloves adds huge AS!)
	local rp = hb.find_ab(hero, {"void_spirit_resonant_pulse_dc", "void_spirit_resonant_pulse"}, allow_fn)
	if rp and hb.ready_ok(hero, rp, ctx) then
		if hb.enemies_in(units, hx, hy, 500) >= 1 then
			return hb.cast_nt(rp, ctx)
		end
	end

	-- 2) Aether Remnant (VECTOR TARGETING: place at edge of cluster facing into pack!)
	local ar = hb.find_ab(hero, {"void_spirit_aether_remnant_dc", "void_spirit_aether_remnant"}, allow_fn)
	if ar and hb.ready_ok(hero, ar, ctx) then
		local rng = hb.ab_range(hero, ar, 850)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 260, rng, 0.25, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2 or ctx.mana >= 0.30) then
			local dx, dy = x - hx, y - hy
			local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
			local nx, ny = dx / dl, dy / dl
			return hb.cast_vec(ar, x - nx * 120, y - ny * 120, x + nx * 350, y + ny * 350, ctx)
		end
	end

	-- 3) Dissimilate (phase invuln dodge at low HP OR AoE slam on >= 3 enemies!)
	local dis = hb.find_ab(hero, {"void_spirit_dissimilate"}, allow_fn)
	if dis and hb.ready_ok(hero, dis, ctx) then
		local n_d = hb.enemies_in(units, hx, hy, 450)
		if (ctx.hp < 0.48 and n_d >= 1) or n_d >= 3 or (ctx.big and n_d >= 1) then
			return hb.cast_nt(dis, ctx)
		end
	end

	-- 4) Astral Step (dash through enemy line when safe; Dimensional Blade grants 3 huge 700u cleave attacks,
	--    Aether Echoes spawns Remnants at start+end -> fire eagerly on bosses/packs!)
	local as = hb.find_ab(hero, {"void_spirit_astral_step"}, allow_fn)
	if as and hb.ready_ok(hero, as, ctx) and ctx.hp >= 0.44 then
		local rng = hb.ab_range(hero, as, 900)
		local eager_step = hb.has_mod(hero, "modifier_item_dark_carnival_relic_dimensional_blade")
			or hb.has_mod(hero, "modifier_item_dark_carnival_relic_aether_echoes")
		local x, y, sc, hits = fight.best_line(hx, hy, units, 200, rng, 0, 0.15, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2 or (eager_step and (hits >= 1 and (ctx.big or sc >= 1.5)))) then
			local dx, dy = x - hx, y - hy
			local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
			local step_d = math.min(rng - 40, math.max(300, dl + 140))
			local lx, ly = hx + dx / dl * step_d, hy + dy / dl * step_d
			if hb.enemies_in(units, lx, ly, 260) <= 3 then
				return hb.cast_pos(as, lx, ly, ctx)
			end
		end
	end
	return false
end

-- =============================================================================
-- SLARK: Saltwater Shiv autocast -> Shadow Dance save -> Depth Shroud ->
--        Dark Pact (dispel + AoE heal!) -> Facing-checked Pounce
-- =============================================================================
function hb.slark(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Shadow Dance (untargetable + massive regen!)
	local sd = hb.find_ab(hero, {"darkcarnival_slark_shadow_dance", "slark_shadow_dance"}, allow_fn)
	if sd and hb.ready_ok(hero, sd, ctx) then
		if ctx.hp < 0.46 or (ctx.big and ctx.hp < 0.62 and hb.enemies_in(units, hx, hy, 450) >= 2) then
			return hb.cast_nt(sd, ctx)
		end
	end

	-- 2) Depth Shroud (Shard AoE cloud on hurt ally or self)
	local ds = hb.find_ab(hero, {"slark_depth_shroud"}, allow_fn)
	if ds and hb.ready_ok(hero, ds, ctx) then
		local rng = hb.ab_range(hero, ds, 800)
		local ally = hb.best_ally(hero, rng, "hurt", units)
		local ahp = ally and (Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))) or 1
		if ally and ahp < 0.45 then
			local ax, ay = origin(ally)
			return hb.cast_pos(ds, ax, ay, ctx)
		elseif ctx.hp < 0.50 and hb.enemies_in(units, hx, hy, 600) >= 1 then
			return hb.cast_pos(ds, hx, hy, ctx)
		end
	end

	-- 3) Dark Pact (strong dispel + AoE damage + heal per enemy hit!)
	local dp = hb.find_ab(hero, {"darkcarnival_slark_dark_pact", "slark_dark_pact"}, allow_fn)
	if dp and hb.ready_ok(hero, dp, ctx) then
		if hb.enemies_in(units, hx, hy, 350) >= 1 then
			return hb.cast_nt(dp, ctx)
		end
	end

	-- 4) Pounce (only when facing focus within leap range!)
	local pnc = hb.find_ab(hero, {"darkcarnival_slark_pounce", "slark_pounce"}, allow_fn)
	if pnc and hb.ready_ok(hero, pnc, ctx) and ctx.hp >= 0.36 and ctx.focus then
		local fd = dist(hx, hy, ctx.focus.x, ctx.focus.y)
		if fd >= 110 and fd <= 620 then
			local fx, fy = hb.hero_forward(hero)
			if fx then
				local dot = ((ctx.focus.x - hx) * fx + (ctx.focus.y - hy) * fy) / fd
				if dot >= 0.80 then
					return hb.cast_nt(pnc, ctx)
				end
			end
		end
	end
	return false
end

-- =============================================================================
-- URSA: Enrage (+ Rampage Paws!) -> Active Fury Swipes (Bear Scout's Sash!) ->
--       Overpower (+ Sharp Shredders!) -> Earthshock (+ Dirty Claws!)
-- =============================================================================
function hb.ursa(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Enrage (80% dmg reduction + status resist; Rampage Paws pulses Earthshock!)
	local enr = hb.find_ab(hero, {"ursa_enrage"}, allow_fn)
	if enr and hb.ready_ok(hero, enr, ctx) then
		local paws = hb.has_mod(hero, "modifier_item_dark_carnival_relic_rampage_paws")
		local n_close = hb.enemies_in(units, hx, hy, 450)
		if (ctx.hp < 0.54 and n_close >= 1) or (paws and (n_close >= 3 or ctx.big)) or (ctx.big and n_close >= 2) then
			return hb.cast_nt(enr, ctx)
		end
	end

	-- 2) Active Fury Swipes (Bear Scout's Sash souvenir: summons invulnerable bear cubs!)
	local fs = hb.find_ab(hero, {"ursa_fury_swipes_dc", "ursa_fury_swipes"}, allow_fn)
	if fs and hb.ready_ok(hero, fs, ctx) and has(hb.ab_beh(fs), B_NO_TARGET) and not has(hb.ab_beh(fs), B_PASSIVE) then
		if hb.enemies_in(units, hx, hy, 850) >= 1 then
			return hb.cast_nt(fs, ctx)
		end
	end

	-- 3) Overpower (keep permanently active in melee/approach; refreshes on kill with Sharp Shredders!)
	local op = hb.find_ab(hero, {"ursa_overpower"}, allow_fn)
	if op and hb.ready_ok(hero, op, ctx) and not hb.has_mod(hero, "modifier_ursa_overpower") then
		if hb.enemies_in(units, hx, hy, 650) >= 1 then
			return hb.cast_nt(op, ctx)
		end
	end

	-- 4) Earthshock (Dirty Claws adds Fury Swipes burst + spell lifesteal!)
	local es = hb.find_ab(hero, {"ursa_earthshock"}, allow_fn)
	if es and hb.ready_ok(hero, es, ctx) then
		if hb.enemies_in(units, hx, hy, 385) >= 1 then
			return hb.cast_nt(es, ctx)
		end
	end
	return false
end

-- =============================================================================
-- TROLL WARLORD: Battle Trance (+ Hypnotic Salts!) -> Smart Berserker's Rage stance
--                (+ Trick Hatchets!) -> Whirling Axes Melee / Ranged (+ Berserker's Kit!)
-- =============================================================================
function hb.troll_warlord(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units
	local t = GameRules.GetGameTime()

	-- 1) Battle Trance (undying lifesteal save at low HP OR boss DPS melt; Hypnotic Salts extends on kill!)
	local bt = hb.find_ab(hero, {"troll_warlord_battle_trance"}, allow_fn)
	if bt and hb.ready_ok(hero, bt, ctx) then
		local n_close = hb.enemies_in(units, hx, hy, 550)
		if (ctx.hp < 0.38 and n_close >= 1) or (precious_ok(ctx) and ctx.big and n_close >= 1 and ctx.hp < 0.72) then
			return hb.cast_nt(bt, ctx)
		end
	end

	-- 2) Whirling Axes Melee (blind + AoE damage + Ensnare with Berserker's Kit)
	local wam = hb.find_ab(hero, {"troll_warlord_whirling_axes_melee"}, allow_fn)
	if wam and hb.ready_ok(hero, wam, ctx) then
		if hb.enemies_in(units, hx, hy, 450) >= 1 then
			return hb.cast_nt(wam, ctx)
		end
	end

	-- 3) Whirling Axes Ranged (cone slow + nuke + Maim with Berserker's Kit)
	local war = hb.find_ab(hero, {"troll_warlord_whirling_axes_ranged"}, allow_fn)
	if war and hb.ready_ok(hero, war, ctx) then
		local rng = hb.ab_range(hero, war, 950)
		local x, y, sc, hits = fight.best_line(hx, hy, units, 240, rng, 1500, 0.2, ctx.focus)
		if x and (hits >= 2 or sc >= 2.0 or ctx.mana >= 0.25) then
			return hb.cast_pos(war, x, y, ctx)
		end
	end

	-- 4) Smart Berserker's Rage stance toggle (melee <= 270u for bash/armor, ranged when kiting or > 380u!)
	--    Trick Hatchets souvenir: switching stances every 3s fires FREE Whirling Axes on next attack -> weave every 3.3s!
	local rage = hb.find_ab(hero, {"troll_warlord_berserkers_rage", "troll_warlord_switch_stance"}, allow_fn)
	if rage and hb.ready_ok(hero, rage, ctx) and (t - (hb.stance_t or -99)) >= 1.2 then
		local is_melee = Ability.GetToggleState(rage) or (NPC.GetAttackRange(hero) or 150) < 260
		local near = fight.nearest(hx, hy, units)
		local nd = near and dist(hx, hy, near.x, near.y) or 9999
		local want_melee = (not ctx.kiting) and nd <= 270 and ctx.hp >= 0.40
		local want_ranged = ctx.kiting or nd > 380 or ctx.hp < 0.34
		local trick = hb.has_mod(hero, "modifier_item_dark_carnival_relic_trick_hatchets")
		local weave_trick = trick and (not ctx.kiting) and ctx.hp >= 0.44 and nd <= 520
			and (t - (hb.troll_hatchet_t or -99)) >= 3.3
		if (want_melee and not is_melee) or (want_ranged and is_melee) or weave_trick then
			hb.stance_t = t
			if weave_trick then hb.troll_hatchet_t = t end
			if has(hb.ab_beh(rage), B_TOGGLE) then
				Ability.Toggle(rage, false, ctx.push == true, true, ctx.tag)
				mark(rage)
				return true, 0, true
			else
				return hb.cast_nt(rage, ctx)
			end
		end
	end
	return false
end

hb.DISPATCH.kez           = hb.kez
hb.DISPATCH.marci         = hb.marci
hb.DISPATCH.void_spirit   = hb.void_spirit
hb.DISPATCH.slark         = hb.slark
hb.DISPATCH.ursa          = hb.ursa
hb.DISPATCH.troll_warlord = hb.troll_warlord
--#endregion

-- ===== heroes-specialists-timbersaw-muerta-hoodwink-sna-019.lua =====
--#region Heroes: Specialists (Timbersaw, Muerta, Hoodwink, Snapfire, Techies)

-- =============================================================================
-- TIMBERSAW (SHREDDER): Active Reactive Armor (Scepter) -> Whirling Death ->
--                       Dual/Twisted Chakrams -> Safe Timber Chain via Trees.GetAll()
-- =============================================================================
function hb.find_chain_tree(hx, hy, units, rng, escape_mode)
	if not Trees or not Trees.GetAll then return nil, nil end
	local ok_t, all_t = pcall(Trees.GetAll)
	if not (ok_t and type(all_t) == "table") then return nil, nil end
	local best_x, best_y, best_sc = nil, nil, -999
	for i = 1, #all_t do
		local tr = all_t[i]
		local alive = not Tree or not Tree.IsActive or (pcall(Tree.IsActive, tr) and Tree.IsActive(tr))
		if alive and Entity.IsAlive(tr) then
			local tp = Entity.GetAbsOrigin(tr)
			local dx, dy = tp.x - hx, tp.y - hy
			local d = math.sqrt(dx * dx + dy * dy)
			if d >= 280 and d <= rng then
				local land_n = hb.enemies_in(units, tp.x, tp.y, 260)
				if escape_mode then
					if land_n == 0 then
						local sc = d * 0.01
						if sc > best_sc then best_sc, best_x, best_y = sc, tp.x, tp.y end
					end
				elseif land_n <= 2 then
					local nx, ny = dx / d, dy / d
					local hits, wsum = 0, 0
					for j = 1, #units do
						local u = units[j]
						local rx, ry = u.x - hx, u.y - hy
						local along = rx * nx + ry * ny
						if along >= 60 and along <= d - 40 then
							local side = math.abs(rx * ny - ry * nx)
							if side <= 220 then hits, wsum = hits + 1, wsum + (u.weight or 1) end
						end
					end
					if hits >= 2 or wsum >= 2.8 then
						local sc = wsum - land_n * 1.5 - d * 0.001
						if sc > best_sc then best_sc, best_x, best_y = sc, tp.x, tp.y end
					end
				end
			end
		end
	end
	return best_x, best_y
end

function hb.timber(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Active Reactive Armor (Aghanim's Scepter shield)
	local ra = hb.find_ab(hero, {"shredder_reactive_armor_dc", "shredder_reactive_armor"}, allow_fn)
	if ra and hb.ready_ok(hero, ra, ctx) and has(hb.ab_beh(ra), B_NO_TARGET) then
		if hb.enemies_in(units, hx, hy, 520) >= 1 then
			return hb.cast_nt(ra, ctx)
		end
	end

	-- 2) Whirling Death (instant pure/magic nuke around self)
	local wd = hb.find_ab(hero, {"shredder_whirling_death_dc", "shredder_whirling_death"}, allow_fn)
	if wd and hb.ready_ok(hero, wd, ctx) then
		if hb.enemies_in(units, hx, hy, 325) >= 1 then
			return hb.cast_nt(wd, ctx)
		end
	end

	-- 3) Chakram / Chakram 2 / Twisted Chakram (Warped Saw souvenir!)
	local ch_list = {"shredder_chakram", "shredder_chakram_2", "shredder_twisted_chakram"}
	local atk_d = attack_damage(hero)
	for i = 1, #ch_list do
		local ch = hb.find_ab(hero, {ch_list[i]}, allow_fn)
		if ch and hb.ready_ok(hero, ch, ctx) and ctx.mana >= 0.18 then
			local rng = hb.ab_range(hero, ch, 1200)
			local eff_rng = math.min(rng, ctx.kiting and 680 or 880)
			local x, y, sc, hits = fight.best_circle(hx, hy, units, 240, eff_rng, 0.4, ctx.focus)
			if x and hits >= 1 then
				local ch_hp, ch_boss = 0, false
				for j = 1, #units do
					local u = units[j]
					if u.visible ~= false and not u.decoy then
						local ux, uy = u.x + u.vx * 0.4, u.y + u.vy * 0.4
						local lim = 240 + (u.hull or 24) * 0.5
						local dx, dy = ux - x, uy - y
						if dx * dx + dy * dy <= lim * lim then
							if u.big or u.hero then ch_boss = true end
							ch_hp = ch_hp + (u.big and 99999 or (u.hp or 0))
						end
					end
				end
				local ok_ch = false
				if ctx.kiting then
					ok_ch = hits >= 3 or ch_boss or sc >= 2.8
				else
					ok_ch = ch_boss or (hits >= 2 and ch_hp > atk_d * 1.8)
				end
				if ok_ch then
					return hb.cast_pos(ch, x, y, ctx)
				end
			end
		end
	end

	-- 4) Safe Timber Chain (escape at low HP, safe path nuke through enemies, Whirlwind Rig eager, or Lifeline Chain ally!)
	local tc = hb.find_ab(hero, {"shredder_timber_chain_dc", "shredder_timber_chain"}, allow_fn)
	if tc and hb.ready_ok(hero, tc, ctx) then
		local rng = hb.ab_range(hero, tc, 1050)
		local escape = ctx.hp < 0.42 and hb.enemies_in(units, hx, hy, 350) >= 2
		local ww_rig = hb.has_mod(hero, "modifier_item_dark_carnival_relic_whirlwind_rig")
		if escape then
			local tx, ty = hb.find_chain_tree(hx, hy, units, rng, true)
			if tx then return hb.cast_pos(tc, tx, ty, ctx) end
		elseif ctx.hp >= (ww_rig and 0.44 or 0.50) then
			local tx, ty = hb.find_chain_tree(hx, hy, units, rng, false)
			if tx then return hb.cast_pos(tc, tx, ty, ctx) end
		end
		-- Lifeline Chain souvenir: can chain to an ally hero (grants barrier & pulls toward them!)
		if hb.has_mod(hero, "modifier_item_dark_carnival_relic_lifeline_chain") then
			local ally = hb.best_ally(hero, rng, escape and "hurt" or "frontline", units)
			if ally then
				local ax, ay = origin(ally)
				local d_a = dist(hx, hy, ax, ay)
				local ahp = Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))
				if d_a >= 250 and (escape or ahp < 0.58) then
					return hb.cast_pos(tc, ax, ay, ctx)
				end
			end
		end
	end
	return false
end

-- =============================================================================
-- MUERTA: Pierce the Veil (+ Veilwalker's Shroud!) -> Spectral Blast (cone peel!) ->
--         The Calling -> Dead Shot (vector/unit/point)
-- =============================================================================
function hb.muerta(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Pierce the Veil (physical immunity + massive magic attacks!)
	local ult = hb.find_ab(hero, {"muerta_pierce_the_veil"}, allow_fn)
	if ult and hb.ready_ok(hero, ult, ctx) and (precious_ok(ctx) or ctx.hp < 0.42) then
		if hb.enemies_in(units, hx, hy, 900) >= 2 or ctx.big or ctx.hp < 0.42 then
			return hb.cast_nt(ult, ctx)
		end
	end

	-- 2) Spectral Blast (Dark Carnival custom POINT cone: knockback + ethereal peel!)
	local sb = hb.find_ab(hero, {"muerta_spectral_blast"}, allow_fn)
	if sb and hb.ready_ok(hero, sb, ctx) then
		local rng = hb.ab_range(hero, sb, 650)
		local x, y, sc, hits = fight.best_line(hx, hy, units, 300, rng, 1200, 0.15, ctx.focus)
		if x and (hits >= 2 or sc >= 2.5 or hb.enemies_in(units, hx, hy, 360) >= 1) then
			return hb.cast_pos(sb, x, y, ctx)
		end
	end

	-- 3) The Calling (silence + slow AoE!)
	local call = hb.find_ab(hero, {"muerta_the_calling"}, allow_fn)
	if call and hb.ready_ok(hero, call, ctx) then
		local rng = hb.ab_range(hero, call, 700)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 450, rng, 0.35, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2 or ctx.big) then
			return hb.cast_pos(call, x, y, ctx)
		end
	end

	-- 4) Dead Shot (handles vector ricochet, point, or unit)
	local ds = hb.find_ab(hero, {"muerta_dead_shot"}, allow_fn)
	if ds and hb.ready_ok(hero, ds, ctx) then
		local beh = hb.ab_beh(ds)
		local rng = hb.ab_range(hero, ds, 1000)
		local u = fight.best_unit(hx, hy, units, rng, 0, ctx.focus, true)
		if u then
			if type(B_VECTOR) == "number" and B_VECTOR > 0 and has(beh, B_VECTOR) then
				local bx, by = u.x + (u.x - hx), u.y + (u.y - hy)
				local best_d = 99999
				for i = 1, #units do
					local o = units[i]
					if o.npc ~= u.npc then
						local od = dist(u.x, u.y, o.x, o.y)
						if od < best_d and od <= 650 then best_d, bx, by = od, o.x, o.y end
					end
				end
				return hb.cast_vec(ds, u.x, u.y, bx, by, ctx)
			elseif has(beh, B_POINT) then
				return hb.cast_pos(ds, u.x, u.y, ctx)
			elseif has(beh, B_UNIT) then
				return hb.cast_tgt(ds, u.npc, ctx)
			end
		end
	end
	return false
end

-- =============================================================================
-- HOODWINK: Hunter's Boomerang (debuff!) -> Acorn Shot -> Bushwhack (+ Bandit's Net!) ->
--           Scurry (+ Conifer Caltrops) / Decoy -> Safe Sharpshooter
-- =============================================================================
function hb.hoodwink(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units
	local t = GameRules.GetGameTime()

	-- 1) Hunter's Boomerang FIRST (+spell amp + slow debuff!)
	local boom = hb.find_ab(hero, {"hoodwink_hunters_boomerang"}, allow_fn)
	if boom and hb.ready_ok(hero, boom, ctx) then
		local rng = hb.ab_range(hero, boom, 900)
		local x, y, sc, hits = fight.best_line(hx, hy, units, 240, rng, 1100, 0.2, ctx.focus)
		if x and (hits >= 2 or sc >= 2.2 or ctx.big) then
			return hb.cast_pos(boom, x, y, ctx)
		end
	end

	-- 2) Bushwhack immediately onto fresh Acorn tree (or Bandit's Net souvenir!)
	local bw = hb.find_ab(hero, {"hoodwink_bushwhack"}, allow_fn)
	if bw and hb.ready_ok(hero, bw, ctx) then
		local rng = hb.ab_range(hero, bw, 1000)
		local net_s = hb.has_mod(hero, "modifier_item_dark_carnival_relic_bandits_net")
		if hb.acorn_x and (t - hb.acorn_t) <= 3.5 and dist(hx, hy, hb.acorn_x, hb.acorn_y) <= rng then
			if hb.enemies_in(units, hb.acorn_x, hb.acorn_y, 285) >= 1 then
				return hb.cast_pos(bw, hb.acorn_x, hb.acorn_y, ctx)
			end
		elseif net_s then
			local x, y, sc, hits = fight.best_circle(hx, hy, units, 265, rng, 0.35, ctx.focus)
			if x and (hits >= 2 or sc >= 2.5) then
				return hb.cast_pos(bw, x, y, ctx)
			end
		end
	end

	-- 3) Acorn Shot (plants tree for Bushwhack combo!)
	local ac = hb.find_ab(hero, {"hoodwink_acorn_shot"}, allow_fn)
	if ac and hb.ready_ok(hero, ac, ctx) then
		local rng = hb.ab_range(hero, ac, 900)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 300, rng, 0.2, ctx.focus)
		if x and (hits >= 2 or sc >= 2.0 or ctx.mana >= 0.30) then
			hb.acorn_x, hb.acorn_y, hb.acorn_t = x, y, t
			return hb.cast_pos(ac, x, y, ctx)
		end
	end

	-- 4) Scurry / Decoy
	local scur = hb.find_ab(hero, {"hoodwink_scurry"}, allow_fn)
	if scur and hb.ready_ok(hero, scur, ctx) and not hb.has_mod(hero, "modifier_hoodwink_scurry_active") then
		local calt = hb.has_mod(hero, "modifier_item_dark_carnival_relic_conifer_caltrops")
		if ctx.kiting or ctx.hp < 0.65 or hb.enemies_in(units, hx, hy, 400) >= 1 or calt then
			return hb.cast_nt(scur, ctx)
		end
	end
	local dec = hb.find_ab(hero, {"hoodwink_decoy"}, allow_fn)
	if dec and hb.ready_ok(hero, dec, ctx) then
		if ctx.kiting or hb.enemies_in(units, hx, hy, 450) >= 2 then
			return hb.cast_nt(dec, ctx)
		end
	end

	-- 5) Safe Sharpshooter (60 Hz check_channel_stop releases early on danger! Squirrel Scope amps boss/captain snipe!)
	local ss = hb.find_ab(hero, {"hoodwink_sharpshooter"}, allow_fn)
	local sscope = hb.has_mod(hero, "modifier_item_dark_carnival_relic_squirrel_scope")
	if ss and hb.ready_ok(hero, ss, ctx) and not ctx.kiting and ctx.hp >= 0.48 and (precious_ok(ctx) or sscope) then
		if hb.enemies_in(units, hx, hy, 440) == 0 then
			local u = fight.best_unit(hx, hy, units, 2400, 0, ctx.focus, true)
			if u and (u.big or u.hero or #units >= (sscope and 2 or 4)) then
				return hb.cast_pos(ss, u.x, u.y, ctx)
			end
		end
	end
	return false
end

-- =============================================================================
-- SNAPFIRE: Lil' Shredder (boss armor shred!) -> Scatterblast ->
--           Safe Firesnap Cookie (+ Sugarsnaps!) -> Safe Mortimer Kisses (+ Autocannon!)
-- =============================================================================
function hb.snapfire(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units

	-- 1) Lil' Shredder (shreds boss armor + huge Spread Shooter AoE!)
	local shred = hb.find_ab(hero, {"snapfire_lil_shredder"}, allow_fn)
	if shred and hb.ready_ok(hero, shred, ctx) then
		if hb.enemies_in(units, hx, hy, fighting_range(ctx) + 250) >= 1 then
			return hb.cast_nt(shred, ctx)
		end
	end

	-- 2) Scatterblast
	local blast = hb.find_ab(hero, {"snapfire_scatterblast"}, allow_fn)
	if blast and hb.ready_ok(hero, blast, ctx) then
		local rng = hb.ab_range(hero, blast, 800)
		local x, y, sc, hits = fight.best_line(hx, hy, units, 280, rng, 1800, 0.2, ctx.focus)
		if x and (hits >= 2 or sc >= 2.0 or ctx.mana >= 0.30) then
			return hb.cast_pos(blast, x, y, ctx)
		end
	end

	-- 3) Firesnap Cookie
	local cook = hb.find_ab(hero, {"snapfire_firesnap_cookie"}, allow_fn)
	if cook and hb.ready_ok(hero, cook, ctx) then
		local rng = hb.ab_range(hero, cook, 700)
		local sugar = hb.has_mod(hero, "modifier_item_dark_carnival_relic_sugarsnaps")
		if sugar and ctx.hp < 0.58 then
			local fx, fy = hb.hero_forward(hero)
			if fx and hb.enemies_in(units, hx + fx * 420, hy + fy * 420, 280) <= 1 then
				return hb.cast_tgt(cook, hero, ctx)
			end
		end
		local ally = hb.best_ally(hero, rng, sugar and "hurt" or "frontline", units)
		if ally then
			local ax, ay = origin(ally)
			if hb.enemies_in(units, ax, ay, 520) >= 2 then
				return hb.cast_tgt(cook, ally, ctx)
			end
		end
	end

	-- 4) Safe Mortimer Kisses (Autocannon souvenir fires rapid volleys -> eager on bosses too!)
	local ult = hb.find_ab(hero, {"snapfire_mortimer_kisses"}, allow_fn)
	local autocan = hb.has_mod(hero, "modifier_item_dark_carnival_relic_autocannon")
	if ult and hb.ready_ok(hero, ult, ctx) and not ctx.kiting and ctx.hp >= 0.48 and (precious_ok(ctx) or autocan) then
		if hb.enemies_in(units, hx, hy, 460) == 0 then
			local rng = hb.ab_range(hero, ult, 2400)
			local x, y, sc, hits = fight.best_circle(hx, hy, units, 320, rng, 0.8, ctx.focus)
			if x and dist(hx, hy, x, y) >= 560 and (hits >= 3 or sc >= (autocan and 2.4 or 3.2)) then
				return hb.cast_pos(ult, x, y, ctx)
			end
		end
	end
	return false
end

-- =============================================================================
-- TECHIES: Medic Spring Launch -> Damaging Minefield Sign -> Reactive Tazer
--          (+ Spare Coil ground Tesla Coil + early detonate!) -> Sticky Bomb ->
--          Proximity Mines (spaced!) -> Safe Blast Off!
-- =============================================================================
function hb.techies(hero, ctx, allow_fn)
	local hx, hy = origin(hero)
	local units = ctx.units
	local t = GameRules.GetGameTime()

	-- 0) Medic Spring souvenir: Blast Off! enters a windup to load allies and unlocks techies_suicide_launch_dc!
	--    Launch cleanly after 0.35s (or immediately at low HP) so Techies never sits frozen in windup!
	local slaunch = hb.find_ab(hero, {"techies_suicide_launch_dc", "techies_suicide_launch"}, allow_fn)
	if slaunch and not Ability.IsHidden(slaunch) and hb.ready_ok(hero, slaunch, ctx) then
		if (t - (hb.medic_windup_t or -99)) >= 0.35 or ctx.hp < 0.55 then
			return hb.cast_nt(slaunch, ctx)
		end
		return false
	end

	-- 0b) Reactive Tazer early detonate when surrounded & hurt (disarms + blasts attackers immediately!)
	local tz_stop = hb.find_ab(hero, {"techies_reactive_tazer_stop_dc", "techies_reactive_tazer_stop"}, allow_fn)
	if tz_stop and not Ability.IsHidden(tz_stop) and hb.ready_ok(hero, tz_stop, ctx) then
		if ctx.hp < 0.48 and hb.enemies_in(units, hx, hy, 380) >= 2 then
			return hb.cast_nt(tz_stop, ctx)
		end
	end

	-- 1) Reactive Tazer (DC: FRIENDLY UNIT_TARGET MS+disarm; Spare Coil ALSO targets ground as a 2x-duration Tesla Coil!)
	local tz = hb.find_ab(hero, {"techies_reactive_tazer_dc", "techies_reactive_tazer"}, allow_fn)
	if tz and hb.ready_ok(hero, tz, ctx) then
		local beh = hb.ab_beh(tz)
		local coil = hb.has_mod(hero, "modifier_item_dark_carnival_relic_spare_coil")
		local rng = hb.ab_range(hero, tz, 650)
		-- Emergency self/ally save takes priority if someone is hurt or swarmed
		if has(beh, B_UNIT) then
			local ally = hb.best_ally(hero, rng, "hurt", units)
			local ahp = ally and (Entity.GetHealth(ally) / math.max(1, Entity.GetMaxHealth(ally))) or 1
			if ally and ahp < 0.62 then
				return hb.cast_tgt(tz, ally, ctx)
			elseif ctx.hp < 0.68 or hb.enemies_in(units, hx, hy, 380) >= 2 then
				return hb.cast_tgt(tz, hero, ctx)
			end
		end
		-- Spare Coil ground Tesla Coil: lasts 2x duration & shocks enemies around it!
		if (coil or has(beh, B_POINT)) and has(beh, B_POINT) then
			local x, y, sc, hits = fight.best_circle(hx, hy, units, 420, rng, 0.15, ctx.focus)
			if x and (hits >= 2 or sc >= 2.0 or ctx.big) then
				return hb.cast_pos(tz, x, y, ctx)
			end
		end
		if has(beh, B_UNIT) then
			local ally = hb.best_ally(hero, rng, "frontline", units)
			if ally then
				local ax, ay = origin(ally)
				if hb.enemies_in(units, ax, ay, 450) >= 2 then
					return hb.cast_tgt(tz, ally, ctx)
				end
			end
			if hb.enemies_in(units, hx, hy, 420) >= 1 then
				return hb.cast_tgt(tz, hero, ctx)
			end
		elseif has(beh, B_NO_TARGET) and (ctx.hp < 0.75 or hb.enemies_in(units, hx, hy, 400) >= 1) then
			return hb.cast_nt(tz, ctx)
		end
	end

	-- 2) Minefield Sign (Dark Carnival: REAL DAMAGING MINEFIELD AURA! Short 10u cast range -> plant under feet when pack/boss is near!)
	local msign = hb.find_ab(hero, {"techies_minefield_sign_dc"}, allow_fn)
	if msign and hb.ready_ok(hero, msign, ctx) then
		local n_ms, sc_ms = hb.enemies_in(units, hx, hy, 480)
		if n_ms >= 2 or sc_ms >= 2.2 or (ctx.big and n_ms >= 1) then
			return hb.cast_pos(msign, hx, hy, ctx)
		end
	end

	-- 3) Sticky Bomb (Cluster Charge spawns extra sticky bombs!)
	local sb = hb.find_ab(hero, {"techies_sticky_bomb"}, allow_fn)
	if sb and hb.ready_ok(hero, sb, ctx) then
		local rng = hb.ab_range(hero, sb, 1000)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 300, rng, 0.35, ctx.focus)
		if x and (hits >= 1 or sc >= 1.5) then
			return hb.cast_pos(sb, x, y, ctx)
		end
	end

	-- 4) Proximity Mines (space mines >= 355u apart so they never fail placement; Bombastic Ordnance aware!)
	local lm = hb.find_ab(hero, {"techies_land_mines"}, allow_fn)
	if lm and hb.ready_ok(hero, lm, ctx) then
		local rng = hb.ab_range(hero, lm, 450)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 400, rng, 0.4, ctx.focus)
		if x and hits >= 1 then
			local too_close = hb.mine_x and (t - hb.mine_t) < 6.0 and dist(x, y, hb.mine_x, hb.mine_y) < 355
			if not too_close then
				hb.mine_x, hb.mine_y, hb.mine_t = x, y, t
				return hb.cast_pos(lm, x, y, ctx)
			end
		end
	end

	-- 5) Blast Off! (ONLY when healthy >= 0.56 and jumping onto a real pack/boss; tracks Medic Spring windup!)
	local bo = hb.find_ab(hero, {"techies_suicide_dc", "techies_suicide"}, allow_fn)
	if bo and hb.ready_ok(hero, bo, ctx) and not ctx.kiting and ctx.hp >= 0.56 then
		local rng = hb.ab_range(hero, bo, 1000)
		local x, y, sc, hits = fight.best_circle(hx, hy, units, 400, rng, 0.75, ctx.focus)
		if x and (hits >= 3 or sc >= 3.5) then
			hb.medic_windup_t = t
			return hb.cast_pos(bo, x, y, ctx)
		end
	end
	return false
end

hb.DISPATCH.shredder = hb.timber
hb.DISPATCH.muerta   = hb.muerta
hb.DISPATCH.hoodwink = hb.hoodwink
hb.DISPATCH.snapfire = hb.snapfire
hb.DISPATCH.techies  = hb.techies
--#endregion


	return hb
end
