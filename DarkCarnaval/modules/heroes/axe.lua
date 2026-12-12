-- Axe: a tank, not a duelist. While healthy he dives into the densest enemy pack and holds
-- it (Counter Helix value), using Berserker's Call on crowds and Culling Blade to finish.
-- Below 40% HP he yields to the shared cautious/kiting movement and backs out.
return function(env)
	local __require = env.require
	local fight = __require("assets.fight")
	local Base = __require("assets.hero_base")

	local TAG = "dc_axe"
	local AXE_UNIT = "npc_dota_hero_axe"
	local state = {target = nil, last_order = 0, last_pos = nil, last_move_at = nil}

	local function special(ability, keys)
		local lvl = math.max(1, Ability.GetLevel(ability))
		for _, key in ipairs(keys) do
			local ok, v = pcall(Ability.GetLevelSpecialValueFor, ability, key, lvl)
			if ok and type(v) == "number" and v > 0 then return v end
		end
		return nil
	end

	local function cast_berserkers_call(ability, ctx, info, api)
		-- Never taunt the pack while retreating: below 40% the shared cautious logic owns him.
		if ctx.hp < 0.40 then return false end
		local hx, hy = fight.origin(ctx.hero)
		local radius = (info.radius and info.radius > 0) and info.radius or 350
		local n = 0
		for _, u in ipairs(ctx.units) do
			local d = fight.dist(hx, hy, u.x, u.y)
			if d <= radius + (u.hull or 0) then
				n = n + 1
				-- Boss override: Call is allowed on a boss even if it stands alone.
				if fight.is_boss_target(u) then return api.cast_self(ability) end
			end
		end
		if n >= 3 then return api.cast_self(ability) end
		return nil
	end

	local function cast_culling_blade(ability, ctx, info, api)
		local hx, hy = fight.origin(ctx.hero)
		local range = (info.range or 0) + NPC.GetCastRangeBonus(ctx.hero)
		-- Boss override: any ability is allowed on a final boss. Culling Blade is used for
		-- damage even when it cannot kill (the normal kill-threshold rule otherwise blocks it).
		local boss, boss_hp
		for _, u in ipairs(ctx.units) do
			local d = fight.dist(hx, hy, u.x, u.y)
			if d <= range + 40 and fight.is_boss_target(u) then
				local hp = Entity.GetHealth(u.npc) or math.huge
				if not boss_hp or hp < boss_hp then boss, boss_hp = u, hp end
			end
		end
		if boss then return api.cast_target(ability, boss.npc) end

		local threshold = special(ability, {"kill_threshold", "threshold", "kill_damage"})
		if not threshold then return nil end
		local best, best_hp
		for _, u in ipairs(ctx.units) do
			local d = fight.dist(hx, hy, u.x, u.y)
			if d <= range + 40 then
				local hp = Entity.GetHealth(u.npc) or math.huge
				local armor = NPC.GetArmorDamageMultiplier(u.npc) or 1
				if hp <= threshold * armor * 0.95 and (not best_hp or hp < best_hp) then
					best, best_hp = u, hp
				end
			end
		end
		if best then return api.cast_target(ability, best.npc) end
		return nil
	end

	local function axe_attack_step(hero, units, target, api)
		local t = GameRules.GetGameTime()
		local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
		if hp < 0.40 then
			state.target, state.last_pos = nil, nil
			return false
		end
		local hpos = Entity.GetAbsOrigin(hero)
		local hx, hy = hpos.x, hpos.y
		local attack_range = (NPC.GetAttackRange(hero) or 150) + 90

		-- Pick the densest pack (weight of enemies inside 340u), not the closest single creep.
		-- Captains/heroes/bosses get a strong priority bonus over ordinary creeps.
		local best, best_sc
		for _, u in ipairs(units) do
			if Entity.IsAlive(u.npc) and not Entity.IsDormant(u.npc) then
				local weight = 0
				for _, v in ipairs(units) do
					if fight.dist(u.x, u.y, v.x, v.y) <= 340 then
						weight = weight + (v.threat or v.weight or 1)
					end
				end
				local d = fight.dist(hx, hy, u.x, u.y)
				local sc = weight * 1000 - d
				if fight.is_captain_or_above(u) then sc = sc + 5000 end
				if not best_sc or sc > best_sc then best, best_sc = u, sc end
			end
		end
		if not best then return false end

		local best_d = fight.dist(hx, hy, best.x, best.y)
		if best_d > attack_range then
			-- Yield to the shared pathing if the dive has not moved us for a while.
			state.last_move_at = state.last_move_at or t
			if state.last_pos and fight.dist(hpos.x, hpos.y, state.last_pos.x, state.last_pos.y) > 55 then
				state.last_move_at = t
			end
			state.last_pos = hpos
			if t - state.last_move_at > 2.5 then
				state.target = nil
				return false
			end
			if api and api.move_to then api.move_to(Vector(best.x, best.y, hpos.z), true) end
			return true
		end

		-- In the pack: captains/heroes/bosses take priority over ordinary creeps; among the
		-- same class, finish the lowest-HP target in reach.
		local pick_cap, pick_cap_hp, pick_creep, pick_creep_hp
		for _, u in ipairs(units) do
			local d = fight.dist(hx, hy, u.x, u.y)
			if d <= attack_range + 100 then
				local ehp = Entity.GetHealth(u.npc) or math.huge
				if fight.is_captain_or_above(u) then
					if not pick_cap_hp or ehp < pick_cap_hp then pick_cap, pick_cap_hp = u, ehp end
				else
					if not pick_creep_hp or ehp < pick_creep_hp then pick_creep, pick_creep_hp = u, ehp end
				end
			end
		end
		local pick = pick_cap or pick_creep or best
		state.last_pos, state.last_move_at = hpos, t
		if api and api.attack and (state.target ~= pick.npc or t - state.last_order > 0.8) then
			state.target, state.last_order = pick.npc, t
			api.attack(pick.npc)
		end
		return true
	end

	local Axe = Base.new({
		match = function(self, hero)
			return (NPC.GetUnitName(hero) or ""):lower() == AXE_UNIT
		end,
		kite_hp = function(self) return 0.40 end,
		engage_mult = function(self) return 1.8 end,
		kite_close_mult = function(self) return 1.55 end,
		attack_step = function(self, hero, units, target, api)
			return axe_attack_step(hero, units, target, api)
		end,
	})

	fight.register_ability_hook("berserkers_call", cast_berserkers_call)
	fight.register_ability_hook("culling_blade", cast_culling_blade)
	fight.register_hero_behavior(Axe)
	return {}
end
