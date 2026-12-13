-- Legion Commander: tank/diver. Overwhelming Odds on big monster+ packs, Press the Attack on
-- the most hurt ally (or self in combat), Gladiators Unite on 2+ captains, then hold the arena
-- until it expires. Inherits the shared tank dive/aggression behavior.
-- Upstream relic touches: Pyrebrand also covers the frontline ally, Commander's Warhorn lets
-- a single captain surrounded by a pack justify the arena.
return function(env)
	local __require = env.require
	local fight = __require("assets.fight")
	local TankBase = __require("assets.tank_base")

	local LC_UNIT = "npc_dota_hero_legion_commander"
	local B_NO_TARGET, B_UNIT, B_POINT = 4, 8, 16
	local arena = nil

	local function has(flags, bit)
		return math.floor(flags / bit) % 2 == 1
	end

	local function flags_of(ability)
		return Ability.GetBehavior(ability, false) or Ability.GetBehavior(ability) or 0
	end

	local function special(ability, keys, default)
		local lvl = math.max(1, Ability.GetLevel(ability))
		for _, key in ipairs(keys) do
			local ok, v = pcall(Ability.GetLevelSpecialValueFor, ability, key, lvl)
			if ok and type(v) == "number" and v > 0 then return v end
		end
		return default
	end

	local function cast_ground(ability, x, y, api, unit)
		local flags = flags_of(ability)
		if has(flags, B_UNIT) and not has(flags, B_POINT) then
			if unit then return api.cast_target(ability, unit.npc or unit) end
			return false
		end
		if has(flags, B_NO_TARGET) and not has(flags, B_POINT) then
			return api.cast_no_target(ability)
		end
		return api.cast_point(ability, x, y)
	end

	local function has_modifier(unit, part)
		for _, m in ipairs(NPC.GetModifiers(unit) or {}) do
			local mn = (Modifier.GetName(m) or ""):lower()
			if mn:find(part, 1, true) then return true end
		end
		return false
	end

	-- Souvenir lookup walks the whole inventory; memoize it for a second.
	local relic_memo = {}
	local function relic(hero, name)
		local now = os.clock()
		local c = relic_memo[name]
		if c and now >= c.at and now - c.at < 1.0 then return c.on end
		local on = (fight.has_relic and fight.has_relic(hero, name)) or false
		relic_memo[name] = {at = now, on = on}
		return on
	end

	-- 1) Overwhelming Odds: 5+ monsters+ inside the area (a boss is worth it alone).
	local function cast_overwhelming_odds(ability, ctx, info, api)
		local pool = {}
		local boss = nil
		for _, u in ipairs(api.units) do
			if fight.is_monster_plus(u) then
				pool[#pool + 1] = u
				if fight.is_boss_target(u) then boss = u break end
			end
		end
		local radius = math.max(info.radius or 0, 330)
		local range = math.max(api.range or 0, 400)
		if boss then
			local x, y = fight.best_circle(api.hx, api.hy, {boss}, radius, range, info.delay or 0, ctx.focus)
			if x then return cast_ground(ability, x, y, api, boss) end
		end
		if #pool < 5 then return false end
		local x, y, _, hits = fight.best_circle(api.hx, api.hy, pool, radius, range, info.delay or 0, ctx.focus)
		if not x or hits < 5 then return false end
		return cast_ground(ability, x, y, api)
	end

	-- 2) Press the Attack: most hurt ally (<60%), else self while in combat.
	-- Pyrebrand souvenir turns it into an AoE burn aura: with it, also cover the frontline
	-- ally standing in 2+ enemies instead of waiting for someone to drop low.
	local function cast_press_the_attack(ability, ctx, info, api)
		local hero = ctx.hero
		local hpos = Entity.GetAbsOrigin(hero)
		local range = (info.range or 0) + NPC.GetCastRangeBonus(hero)
		local team = Entity.GetTeamNum(hero)
		local best, best_hp = nil, 1.0
		local pyre = relic(hero, "item_dark_carnival_relic_pyrebrand")
		local front, front_n
		local ok, allies = pcall(NPCs.InRadius, hpos, math.max(range, 300), team,
			Enum.TeamType.TEAM_FRIEND, true, true)
		if ok and type(allies) == "table" then
			for _, a in ipairs(allies) do
				if a ~= hero and Entity.IsAlive(a) and not Entity.IsDormant(a)
					and not has_modifier(a, "press_the_attack") then
					local mx = Entity.GetMaxHealth(a) or 0
					if mx > 0 then
						local hp = (Entity.GetHealth(a) or 0) / mx
						if hp < 0.60 and hp < best_hp then best, best_hp = a, hp end
						if pyre then
							local ap = Entity.GetAbsOrigin(a)
							local n = 0
							if ap then
								for _, u in ipairs(ctx.units) do
									if fight.dist(ap.x, ap.y, u.x, u.y) <= 450 then n = n + 1 end
								end
							end
							if n >= 2 and (not front_n or n > front_n) then front, front_n = a, n end
						end
					end
				end
			end
		end
		if best then return api.cast_target(ability, best) end
		if front then return api.cast_target(ability, front) end
		if #ctx.units > 0 and not has_modifier(hero, "press_the_attack") then
			best = hero
		end
		if not best then return false end
		return api.cast_target(ability, best)
	end

	-- 3) Gladiators Unite: 2+ captains nearby; then hold the arena until it ends.
	-- Commander's Warhorn souvenir summons troopers inside the arena, so a single captain
	-- surrounded by a real pack is worth the ultimate too.
	local function cast_gladiators_unite(ability, ctx, info, api)
		local captains = {}
		for _, u in ipairs(api.units) do
			if fight.is_captain_or_above(u) then captains[#captains + 1] = u end
		end
		local horn = relic(ctx.hero, "item_dark_carnival_relic_commanders_warhorn")
		if #captains < 2 and not (horn and #captains == 1) then return false end
		local radius = special(ability, {"radius", "aoe_radius", "area_of_effect", "unite_radius", "gladiators_unite_radius"}, 700)
		local range = math.max(api.range or 0, 400)
		local need = 2
		if horn and #captains == 1 then
			local n = 0
			for _, u in ipairs(api.units) do
				if fight.dist(captains[1].x, captains[1].y, u.x, u.y) <= radius then n = n + 1 end
			end
			if n < 4 then return false end
			need = 1
		end
		local x, y, _, hits = fight.best_circle(api.hx, api.hy, captains, radius, range, info.delay or 0, ctx.focus)
		if not x or hits < need then return false end
		local duration = special(ability, {"duration", "unite_duration", "gladiators_unite_duration", "buff_duration"}, 12)
		local hero = ctx.hero
		local hpos = Entity.GetAbsOrigin(hero)
		local flags = flags_of(ability)
		local ok_cast = cast_ground(ability, x, y, api, captains[1])
		if ok_cast then
			local cx, cy = x, y
			if not has(flags, B_POINT) then
				if has(flags, B_UNIT) and captains[1] then
					local p = Entity.GetAbsOrigin(captains[1].npc)
					cx, cy = p.x, p.y
				else
					cx, cy = hpos.x, hpos.y
				end
			end
			local now_t = GameRules.GetGameTime()
			arena = {x = cx, y = cy, z = hpos.z, radius = radius,
				t0 = now_t, until_t = now_t + duration}
		end
		return ok_cast
	end

	local LC = TankBase.new({
		match = function(self, hero)
			return (NPC.GetUnitName(hero) or ""):lower() == LC_UNIT
		end,
		attack_step = function(self, hero, units, target, api)
			local t = GameRules.GetGameTime()
			-- Game time resets between matches: a stale arena from the previous game must die.
			if arena and (t < arena.t0 or t >= arena.until_t) then arena = nil end
			local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
			if arena and t < arena.until_t and hp >= self:dive_hp() then
				local hpos = Entity.GetAbsOrigin(hero)
				local d = fight.dist(hpos.x, hpos.y, arena.x, arena.y)
				if d > arena.radius - 80 then
					if api and api.move_to then api.move_to(Vector(arena.x, arena.y, hpos.z), false) end
					return true
				end
				-- Stay inside the arena: only fight units that are inside it.
				local inside = {}
				for _, u in ipairs(units) do
					if fight.dist(u.x, u.y, arena.x, arena.y) <= arena.radius then
						inside[#inside + 1] = u
					end
				end
				if #inside > 0 and TankBase.attack_step(self, hero, inside, target, api) then return true end
				if d > 60 then
					if api and api.move_to then api.move_to(Vector(arena.x, arena.y, hpos.z), false) end
				elseif NPC.IsRunning(hero) and t >= (self._hold_at or 0) then
					self._hold_at = t + 0.8
					if api and api.hold then api.hold() end
				end
				return true
			end
			if arena and t >= arena.until_t then arena = nil end
			return TankBase.attack_step(self, hero, units, target, api)
		end,
	})

	fight.register_ability_hook("overwhelming_odds", cast_overwhelming_odds)
	fight.register_ability_hook("press_the_attack", cast_press_the_attack)
	fight.register_ability_hook("gladiators_unite", cast_gladiators_unite)
	fight.register_hero_behavior(LC)
	return {}
end
