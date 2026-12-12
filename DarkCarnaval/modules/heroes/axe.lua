-- Axe: a tank, not a duelist. While healthy he dives into the densest enemy pack and holds
-- it (Counter Helix value), using Berserker's Call on crowds and Culling Blade to finish.
-- Below 40% HP he yields to the shared cautious/kiting movement and backs out.
return function(env)
	local __require = env.require
	local fight = __require("assets.fight")
	local TankBase = __require("assets.tank_base")

	local AXE_UNIT = "npc_dota_hero_axe"

	-- Behavior bits (same low-bit values the shared caster uses): the DC Culling Blade can be
	-- a unit-target ability or a point-target leap depending on the augment, so the hook must
	-- press it with the cast type the ability actually supports, not blindly CastTarget.
	local B_NO_TARGET, B_UNIT, B_POINT = 4, 8, 16
	local function has_flag(flags, bit) return flags % (bit * 2) >= bit end

	local function ability_flags(ability)
		local ok, f = pcall(Ability.GetBehavior, ability, false)
		if ok and type(f) == "number" then return f end
		ok, f = pcall(Ability.GetBehavior, ability)
		return (ok and type(f) == "number") and f or 0
	end

	--- Press Culling Blade with the right cast type for the chosen unit (unit/point/self).
	local function cast_on(ability, api, u)
		if not u then return nil end
		local flags = ability_flags(ability)
		if has_flag(flags, B_UNIT) then return api.cast_target(ability, u.npc) end
		if has_flag(flags, B_POINT) then return api.cast_point(ability, u.x, u.y) end
		if has_flag(flags, B_NO_TARGET) then return api.cast_self(ability) end
		-- Unreadable flags: keep the vanilla unit-target behaviour.
		return api.cast_target(ability, u.npc)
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
		-- The DC ult is often a leap: a point-target ability reports cast range 0 while the
		-- leap itself reaches far. Keep a sane minimum so the hook fires from attack range
		-- instead of waiting until the hero is already hugging the pack.
		local range = math.max(info.range or 0, 350) + NPC.GetCastRangeBonus(ctx.hero)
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
		if boss then return cast_on(ability, api, boss) end

		-- Captains (like bosses above) are top-tier: press the ultimate on a cluster of 3+
		-- captains. A single captain is not worth it, but a real captain pack is.
		local cap, cap_n, cap_hp
		for _, u in ipairs(ctx.units) do
			if fight.is_captain_or_above(u) and not fight.is_boss_target(u) then
				local d = fight.dist(hx, hy, u.x, u.y)
				if d <= reach_of(u) then
					local n = 1
					for _, v in ipairs(ctx.units) do
						if v ~= u and fight.is_captain_or_above(v) and not fight.is_boss_target(v)
							and fight.dist(u.x, u.y, v.x, v.y) <= 340 then
							n = n + 1
						end
					end
					if n >= 3 then
						local hp = Entity.GetHealth(u.npc) or math.huge
						if not cap_n or n > cap_n or (n == cap_n and hp < cap_hp) then
							cap, cap_n, cap_hp = u, n, hp
						end
					end
				end
			end
		end
		if cap then return cast_on(ability, api, cap) end

		-- No boss target: spend the ultimate on a clump of 7+ bodies, where a captain counts
		-- as a body too (7+ "monsters+" in the AoE). Bosses are separate targets and never
		-- fill this count; the 3+ captain rule above still fires on its own.
		local function is_body(u)
			return fight.is_monster_plus ~= nil and fight.is_monster_plus(u)
				and not fight.is_boss_target(u)
		end
		local best, best_n, best_hp
		for _, u in ipairs(ctx.units) do
			if is_body(u) then
				local d = fight.dist(hx, hy, u.x, u.y)
				if d <= reach_of(u) then
					local n = 0
					for _, v in ipairs(ctx.units) do
						if is_body(v) and fight.dist(u.x, u.y, v.x, v.y) <= 340 then
							n = n + 1
						end
					end
					if n >= 7 then
						local hp = Entity.GetHealth(u.npc) or math.huge
						if not best_n or n > best_n or (n == best_n and hp < best_hp) then
							best, best_n, best_hp = u, n, hp
						end
					end
				end
			end
		end
		if best then return cast_on(ability, api, best) end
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
