-- Axe: a tank, not a duelist. While healthy he dives into the densest enemy pack and holds
-- it (Counter Helix value), using Berserker's Call on crowds and Culling Blade to finish.
-- Below 40% HP he yields to the shared cautious/kiting movement and backs out.
return function(env)
	local __require = env.require
	local fight = __require("assets.fight")
	local TankBase = __require("assets.tank_base")

	local AXE_UNIT = "npc_dota_hero_axe"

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
		-- Big bosses have a large hull: the cast range is measured to the model edge, so a
		-- plain range+40 check misses them from melee. Match the generic caster's +150 reach.
		local function reach_of(u) return range + math.max(150, (u.hull or 0) + 60) end
		-- Boss override: any ability is allowed on a final boss. Culling Blade is used for
		-- damage even when it cannot kill (the normal kill-threshold rule otherwise blocks it).
		local boss, boss_hp
		for _, u in ipairs(ctx.units) do
			local d = fight.dist(hx, hy, u.x, u.y)
			if d <= reach_of(u) and fight.is_boss_target(u) then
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
			if d <= reach_of(u) then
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

	local Axe = TankBase.new({
		match = function(self, hero)
			return (NPC.GetUnitName(hero) or ""):lower() == AXE_UNIT
		end,
	})

	fight.register_ability_hook("berserkers_call", cast_berserkers_call)
	fight.register_ability_hook("culling_blade", cast_culling_blade)
	fight.register_hero_behavior(Axe)
	return {}
end
