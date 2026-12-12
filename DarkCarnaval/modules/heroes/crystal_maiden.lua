-- Crystal Maiden: Nova on 7+ monster+ clumps, Frostbite on captains+, event Arcane
-- Aura on allies below 50% mana, Freezing Field on 13+ monsters+ / 5+ captains.
-- Every damaging spell is used on a boss without any count restrictions.
return function(env)
	local __require = env.require
	local shared = __require("assets.shared")
	local fight = __require("assets.fight")

	local cm = {}
	local TAG = "dc_crystal_maiden"
	local channel_override = env.channel_override

	local B_NO_TARGET, B_UNIT, B_POINT = 4, 8, 16
	local function has(flags, bit) return math.floor(flags / bit) % 2 == 1 end

	local function cast_ground(ability, x, y, api, unit)
		local flags = Ability.GetBehavior(ability, false) or Ability.GetBehavior(ability) or 0
		if has(flags, B_UNIT) and not has(flags, B_POINT) then
			if unit then return api.cast_target(ability, unit.npc or unit) end
			return false
		end
		if has(flags, B_NO_TARGET) and not has(flags, B_POINT) then
			return api.cast_no_target(ability)
		end
		return api.cast_point(ability, x, y)
	end

	local function cast_unit(ability, target, api)
		local flags = Ability.GetBehavior(ability, false) or Ability.GetBehavior(ability) or 0
		if has(flags, B_NO_TARGET) and not has(flags, B_UNIT) then
			return api.cast_self(ability)
		end
		return api.cast_target(ability, target)
	end

	local function has_mod(npc, key)
		for _, m in ipairs(NPC.GetModifiers(npc) or {}) do
			if (Modifier.GetName(m) or ""):lower():find(key, 1, true) then return true end
		end
		return false
	end

	local function mana_frac(npc)
		local mx = NPC.GetMaxMana(npc) or 0
		if mx <= 0 then return nil end
		return (NPC.GetMana(npc) or 0) / mx
	end

	local function allied_heroes(hero, hx, hy, range)
		local out = {hero}
		local team = Entity.GetTeamNum(hero)
		local ok, allies = pcall(Heroes.InRadius, Vector(hx, hy, 0), math.max(range or 900, 300) + 80,
			team, Enum.TeamType.TEAM_FRIEND, true, true)
		if ok and type(allies) == "table" then
			for _, a in ipairs(allies) do
				if a ~= hero and Entity.IsAlive(a) and not Entity.IsDormant(a)
					and not (NPC.IsIllusion and NPC.IsIllusion(a)) then
					out[#out + 1] = a
				end
			end
		end
		return out
	end

	local function has_scepter(hero)
		for _, n in ipairs({"item_ultimate_scepter", "item_ultimate_scepter_2", "item_ultimate_scepter_roshan"}) do
			local ok, item = pcall(NPC.GetItem, hero, n, true)
			if ok and item ~= nil then return true end
		end
		for _, m in ipairs({"modifier_item_ultimate_scepter", "modifier_item_ultimate_scepter_consumed"}) do
			local ok, on = pcall(NPC.HasModifier, hero, m)
			if ok and on then return true end
		end
		return false
	end

	local function field_duration(ability)
		local ok, d = pcall(Ability.GetLevelSpecialValueFor, ability, "duration", Ability.GetLevel(ability) or 1)
		if ok and type(d) == "number" and d > 0 then return d end
		local ok2, d2 = pcall(Ability.GetDuration, ability)
		if ok2 and type(d2) == "number" and d2 > 0 then return d2 end
		return 8
	end

	-- 1) Crystal Nova: boss unrestricted, otherwise 7+ monsters+ in the blast.
	local function cast_crystal_nova(ability, ctx, info, api)
		local pool, boss, boss_d = {}, nil, nil
		for _, u in ipairs(api.units) do
			local d = fight.dist(api.hx, api.hy, u.x, u.y)
			if fight.is_boss_target(u) then
				if d <= (api.range or 0) + (u.hull or 24) + 80 and (not boss_d or d < boss_d) then
					boss, boss_d = u, d
				end
			elseif fight.is_monster_plus(u) then
				pool[#pool + 1] = u
			end
		end
		if boss then return cast_ground(ability, boss.x, boss.y, api, boss) end
		if #pool == 0 then return false end
		local radius = math.max(info.radius or 0, 350)
		local x, y, _, hits = fight.best_circle(api.hx, api.hy, pool, radius,
			math.max(api.range or 0, 200), info.delay or 0, ctx.focus)
		if not x or hits < 7 then return false end
		return cast_ground(ability, x, y, api)
	end

	-- 2) Frostbite: any captain+ in range; bosses first, already-frozen targets skipped.
	local function cast_frostbite(ability, ctx, info, api)
		local best, best_boss, best_d
		for _, u in ipairs(api.units) do
			local npc = u.npc or u
			if fight.is_captain_or_above(u) and not has_mod(npc, "frostbite") then
				local d = fight.dist(api.hx, api.hy, u.x, u.y)
				if d <= (api.range or 0) + (u.hull or 24) + 80 then
					local is_boss = fight.is_boss_target(u)
					if not best or (is_boss and not best_boss)
						or (is_boss == best_boss and d < best_d) then
						best, best_boss, best_d = u, is_boss, d
					end
				end
			end
		end
		if not best then return false end
		return api.cast_target(ability, best.npc or best)
	end

	-- 3) Event Arcane Aura: targeted at the lowest-mana allied hero (self included) below 50%.
	local function cast_arcane_aura(ability, ctx, info, api)
		local range = (api.range and api.range > 0) and api.range or 900
		local best, best_frac
		for _, a in ipairs(allied_heroes(ctx.hero, api.hx, api.hy, range)) do
			local f = mana_frac(a)
			if f and f < 0.50 and (not best or f < best_frac) then best, best_frac = a, f end
		end
		if not best then return false end
		return cast_unit(ability, best, api)
	end

	-- 4) Freezing Field: boss unrestricted, 13+ monsters+ or 5+ captains in the field.
	-- Aghanim's Scepter lets her move/cast/attack during it, so release the channel guard.
	local function cast_freezing_field(ability, ctx, info, api)
		local radius = math.max(info.radius or 0, 800)
		local monsters, captains, boss_in = 0, 0, false
		for _, u in ipairs(api.units) do
			local d = fight.dist(api.hx, api.hy, u.x, u.y)
			if d <= radius + (u.hull or 24) then
				if fight.is_boss_target(u) then
					boss_in = true
				elseif fight.is_monster_plus(u) then
					monsters = monsters + 1
					if fight.is_captain_or_above(u) then captains = captains + 1 end
				end
			end
		end
		if not boss_in and monsters < 13 and captains < 5 then return false end
		if has_scepter(ctx.hero) and channel_override then
			channel_override(ctx.hero, field_duration(ability) + 0.5)
		end
		local flags = Ability.GetBehavior(ability, false) or Ability.GetBehavior(ability) or 0
		if has(flags, B_NO_TARGET) or not has(flags, B_POINT) then
			return api.cast_self(ability)
		end
		return api.cast_point(ability, api.hx, api.hy)
	end

	fight.register_ability_hook("crystal_maiden_crystal_nova", cast_crystal_nova)
	fight.register_ability_hook("crystal_maiden_frostbite", cast_frostbite)
	fight.register_ability_hook("crystal_maiden_arcane_aura", cast_arcane_aura)
	fight.register_ability_hook("crystal_maiden_freezing_field", cast_freezing_field, 2)

	-- Arcane Aura is also useful between fights: top up the lowest-mana allied hero.
	local function find_ability(hero, key)
		for i = 0, 23 do
			local ab = NPC.GetAbilityByIndex(hero, i)
			if ab and Ability.GetLevel(ab) > 0 and not Ability.IsHidden(ab) then
				local nm = (Ability.GetName(ab) or ""):lower()
				if nm:find(key, 1, true) then return ab end
			end
		end
		return nil
	end

	local next_idle = 0
	local function idle_step(hero)
		local sp_ui = shared.selfplay_ui
		local fight_w = sp_ui and sp_ui.fight
		if fight_w then
			local ok, on = pcall(function() return fight_w:Get() end)
			if ok and on == false then return false end
		end
		local t = os.clock()
		if t < next_idle then return false end
		next_idle = t + 0.50
		if NPC.IsStunned(hero) or NPC.IsSilenced(hero) or NPC.IsChannellingAbility(hero) then return false end
		local ability = find_ability(hero, "arcane_aura")
		if not ability or (Ability.GetCooldown(ability) or 0) > 0
			or not Ability.IsCastable(ability, NPC.GetMana(hero)) then
			return false
		end
		local pos = Entity.GetAbsOrigin(hero)
		if not pos then return false end
		local range = Ability.GetCastRange(ability) or 900
		local best, best_frac
		for _, a in ipairs(allied_heroes(hero, pos.x, pos.y, range)) do
			local f = mana_frac(a)
			if f and f < 0.50 and (not best or f < best_frac) then best, best_frac = a, f end
		end
		if not best then return false end
		local flags = Ability.GetBehavior(ability, false) or Ability.GetBehavior(ability) or 0
		if has(flags, B_NO_TARGET) and not has(flags, B_UNIT) then
			Ability.CastNoTarget(ability, false, false, true, TAG)
		else
			Ability.CastTarget(ability, best, false, false, true, TAG)
		end
		return true
	end

	shared.hero_idle_steps[#shared.hero_idle_steps + 1] = {
		match = function(hero)
			return (NPC.GetUnitName(hero) or ""):lower() == "npc_dota_hero_crystal_maiden"
		end,
		step = idle_step,
	}

	return cm
end
