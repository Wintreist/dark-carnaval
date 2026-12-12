-- Kunkka: Torrent into 5+ monsters+, Tidebringer cleave positioning, X Marks never,
-- Ghost Ship on a captain+ with 7+ monsters+ around it.
return function(env)
	local __require = env.require
	local shared = __require("assets.shared")
	local fight = __require("assets.fight")

	local kunkka = {}
	local TAG = "dc_kunkka"
	local ORDER = Enum.UnitOrder
	local ISSUER = Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY
	local B_NO_TARGET, B_UNIT, B_POINT, B_TOGGLE = 4, 8, 16, 512

	local function has(flags, bit)
		return math.floor(flags / bit) % 2 == 1
	end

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

	-- Torrent: 5+ monsters+ inside the area.
	local function cast_torrent(ability, ctx, info, api)
		local pool = {}
		for _, u in ipairs(api.units) do
			if fight.is_monster_plus(u) then pool[#pool + 1] = u end
		end
		if #pool == 0 then return false end
		local radius = math.max(info.radius or 0, 225)
		local range = math.max(api.range or 0, 300)
		local x, y, _, hits = fight.best_circle(api.hx, api.hy, pool, radius,
			range, info.delay or 0, ctx.focus)
		if x and hits >= 5 then return cast_ground(ability, x, y, api) end
		-- A boss is worth Torrent even as a single target.
		for _, u in ipairs(pool) do
			if fight.is_boss_target(u) then
				local bx, by = fight.best_circle(api.hx, api.hy, {u}, radius,
					range, info.delay or 0, ctx.focus)
				if bx then return cast_ground(ability, bx, by, api) end
				break
			end
		end
		return false
	end

	local function find_tidebringer(hero)
		local ab = NPC.GetAbility(hero, "kunkka_tidebringer")
		if ab then return ab end
		for i = 0, 23 do
			local a = NPC.GetAbilityByIndex(hero, i)
			if a and (Ability.GetName(a) or ""):lower():find("tidebringer", 1, true) then return a end
		end
	end

	-- Tidebringer is a trapezoid: starting radius 150, ending radius 500..650,
	-- distance 650..1100 (read from the ability's own specials when available).
	local geo = {idx = nil, lvl = -1, dist = 650, start_w = 150, end_w = 500}
	local function cleave_geometry(hero)
		local idx = Entity.GetIndex(hero)
		local ab = find_tidebringer(hero)
		local lvl = ab and Ability.GetLevel(ab) or 0
		if geo.idx == idx and geo.lvl == lvl then return geo.dist, geo.start_w, geo.end_w end
		local dist, start_w, end_w = 650, 150, 500
		if ab and lvl > 0 then
			local d = Ability.GetLevelSpecialValueFor(ab, "cleave_distance", lvl)
			local s = Ability.GetLevelSpecialValueFor(ab, "cleave_starting_width", lvl)
			local e = Ability.GetLevelSpecialValueFor(ab, "cleave_ending_width", lvl)
			if type(d) == "number" and d > 0 then dist = d end
			if type(s) == "number" and s > 0 then start_w = s end
			if type(e) == "number" and e > 0 then end_w = e end
		end
		geo.idx, geo.lvl, geo.dist, geo.start_w, geo.end_w = idx, lvl, dist, start_w, end_w
		return geo.dist, geo.start_w, geo.end_w
	end

	local function cleave_count(hx, hy, units, target, dist, start_w, end_w)
		local dx, dy = target.x - hx, target.y - hy
		local len = math.sqrt(dx * dx + dy * dy)
		if len < 1 or dist <= 1 then return 0 end
		local dirx, diry = dx / len, dy / len
		local n = 0
		for _, u in ipairs(units) do
			if fight.is_monster_plus(u) then
				local ux, uy = u.x - hx, u.y - hy
				local hull = (u.hull or 24) * 0.5
				local proj = ux * dirx + uy * diry
				if proj >= -hull and proj <= dist + hull then
					local lat = math.abs(ux * diry - uy * dirx)
					local t = math.max(0, math.min(1, proj / dist))
					local half_w = start_w + (end_w - start_w) * t
					if lat <= half_w + hull then n = n + 1 end
				end
			end
		end
		return n
	end

	-- Tidebringer is managed by kunkka_attack_step (toggle/autocast state). Never let the
	-- generic caster press it on its own.
	local function cast_tidebringer()
		return false
	end

	-- X Marks the Spot (and its DC variant) is intentionally never cast.
	local function never_cast()
		return false
	end

	-- Ghost Ship: captain+ with 7+ monsters+ around it.
	local function cast_ghostship(ability, ctx, info, api)
		local pool, captains = {}, {}
		for _, u in ipairs(api.units) do
			if fight.is_monster_plus(u) then
				pool[#pool + 1] = u
				if fight.is_captain_or_above(u) then captains[#captains + 1] = u end
			end
		end
		if #captains == 0 then return false end
		local radius = math.max(info.radius or 0, info.width or 0, 700)
		local target, best_n, best_d
		local boss_t, boss_d
		for _, c in ipairs(captains) do
			local n = 0
			for _, o in ipairs(pool) do
				local dx, dy = o.x - c.x, o.y - c.y
				if dx * dx + dy * dy <= radius * radius then n = n + 1 end
			end
			local d = fight.dist(api.hx, api.hy, c.x, c.y)
			if n >= 7 and (not best_n or n > best_n or (n == best_n and d < best_d)) then
				target, best_n, best_d = c, n, d
			end
		end
		-- A boss is worth Ghost Ship even if it stands alone.
		for _, u in ipairs(pool) do
			if fight.is_boss_target(u) then
				local d = fight.dist(api.hx, api.hy, u.x, u.y)
				if not boss_t or d < boss_d then boss_t, boss_d = u, d end
			end
		end
		if not target and boss_t then target, best_d = boss_t, boss_d end
		if not target then return false end
		local range = math.max(api.range or 0, 300)
		if best_d > range + 300 then return false end
		local x, y = target.x, target.y
		if best_d > range and best_d > 0 then
			x = api.hx + (target.x - api.hx) / best_d * range
			y = api.hy + (target.y - api.hy) / best_d * range
		end
		return cast_ground(ability, x, y, api, target)
	end

	fight.register_ability_hook("kunkka_torrent", cast_torrent)
	fight.register_ability_hook("kunkka_tidebringer", cast_tidebringer)
	fight.register_ability_hook("kunkka_x_marks_the_spot", never_cast)
	fight.register_ability_hook("kunkka_ghostship", cast_ghostship)

	-- Attack positioning: only attack when the Tidebringer cone covers 5+; otherwise
	-- pick the target that gives the thickest cone and walk/attack it.
	local step_mem = {npc = nil, until_t = 0}
	local function attack_target(hero, npc)
		Player.PrepareUnitOrders(Players.GetLocal(), ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, npc, Vector(0, 0, 0), nil,
			ISSUER, hero, false, false, true, true, TAG)
	end

	-- Tidebringer can be a toggle or an autocast in the mode. Keep it OFF by default and only
	-- switch it ON for a 5+ cone / a boss; after the pack it is switched off again.
	local B_AUTOCAST = 4096
	local state_mem = {at = 0}
	local function set_tidebringer_state(ability, hero, want)
		local t = os.clock()
		if t - (state_mem.at or 0) < 0.30 then return end
		local flags = Ability.GetBehavior(ability, false) or Ability.GetBehavior(ability) or 0
		local toggle_on = Ability.GetToggleState(ability) == true
		local auto_on = Ability.GetAutoCastState(ability) == true
		if has(flags, B_TOGGLE) or toggle_on then
			if toggle_on ~= want then
				state_mem.at = t
				Ability.Toggle(ability, false, false, true, TAG)
			end
		elseif has(flags, B_AUTOCAST) or auto_on then
			if auto_on ~= want then
				state_mem.at = t
				Player.PrepareUnitOrders(Players.GetLocal(), ORDER.DOTA_UNIT_ORDER_CAST_TOGGLE_AUTO, nil, Vector(0, 0, 0),
					ability, ISSUER, hero, false, false, true, true, TAG)
			end
		end
	end

	local function kunkka_attack_step(hero, units, current)
		local ab = find_tidebringer(hero)
		if not ab or Ability.GetLevel(ab) <= 0 then return false end
		if NPC.IsStunned(hero) or NPC.IsChannellingAbility(hero) then return false end
		local t = os.clock()
		local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
		if hp < 0.35 then return false end
		if shared.dodge_until and t < shared.dodge_until then return false end
		if shared.kiting_until and t < shared.kiting_until then return false end

		local boss
		for _, u in ipairs(units) do
			if fight.is_boss_target(u) then boss = u break end
		end
		local pos = Entity.GetAbsOrigin(hero)
		local hx, hy = pos.x, pos.y
		local dist, start_w, end_w = cleave_geometry(hero)
		local best, best_n, best_d
		for _, u in ipairs(units) do
			if fight.is_monster_plus(u) and u.visible ~= false then
				local d = fight.dist(hx, hy, u.x, u.y)
				if d <= 1200 then
					local n = cleave_count(hx, hy, units, u, dist, start_w, end_w)
					if n >= 5 and (not best_n or n > best_n or (n == best_n and d < best_d)) then
						best, best_n, best_d = u, n, d
					end
				end
			end
		end
		-- Keep the current target if it is already good enough (less jitter).
		if current and fight.is_monster_plus(current) then
			local n = cleave_count(hx, hy, units, current, dist, start_w, end_w)
			if n >= 5 and (not best_n or n >= best_n - 1) then
				best, best_n = current, n
			end
		end

		local want = boss ~= nil or best ~= nil
		set_tidebringer_state(ab, hero, want)
		if not want then return false end

		-- Bosses keep priority for Tidebringer even when they are alone.
		if current and fight.is_boss_target(current) then return false end
		if boss then
			if step_mem.npc == boss.npc and t < step_mem.until_t and NPC.IsAttacking(hero) then
				return true
			end
			attack_target(hero, boss.npc)
			step_mem.npc, step_mem.until_t = boss.npc, t + 0.55
			return true
		end
		if current and current.npc == best.npc then return false end
		if step_mem.npc == best.npc and t < step_mem.until_t and NPC.IsAttacking(hero) then
			return true
		end
		attack_target(hero, best.npc)
		step_mem.npc, step_mem.until_t = best.npc, t + 0.55
		return true
	end

	shared.hero_attack_steps[#shared.hero_attack_steps + 1] = {
		match = function(hero)
			return (NPC.GetUnitName(hero) or ""):lower() == "npc_dota_hero_kunkka"
		end,
		step = kunkka_attack_step,
	}

	return kunkka
end
