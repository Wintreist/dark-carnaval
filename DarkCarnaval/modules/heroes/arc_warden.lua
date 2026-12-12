-- Arc Warden: precise use of Flux / Magnetic Field / Spark Wraith / Runic Infusion,
-- plus a survival-aware controller for the Tempest Double clone.
return function(env)
	local __require = env.require
	local shared = __require("assets.shared")
	local fight = __require("assets.fight")

	local arc = {}

	local TAG = "dc_arc_warden"
	local ORDER = Enum.UnitOrder
	local ISSUER = Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY
	local B_NO_TARGET, B_POINT = 4, 16

	local function has(flags, bit)
		return math.floor(flags / bit) % 2 == 1
	end

	local function ability_flags(ability)
		return Ability.GetBehavior(ability, false) or Ability.GetBehavior(ability) or 0
	end

	local function find_ability(hero, patterns)
		for i = 0, 23 do
			local ab = NPC.GetAbilityByIndex(hero, i)
			if ab and not Ability.IsHidden(ab) and Ability.GetLevel(ab) > 0 then
				local name = (Ability.GetName(ab) or ""):lower()
				for _, pat in ipairs(patterns) do
					if name:find(pat, 1, true) then return ab end
				end
			end
		end
	end

	--#region Ability hooks
	-- Flux: a real nuke/slow, but only worth using on captains and above (never normal monsters).
	local function cast_flux(ability, ctx, info, api)
		local pool = {}
		for _, u in ipairs(api.units) do
			if fight.is_captain_or_above(u) then pool[#pool + 1] = u end
		end
		if #pool == 0 then return false end
		local u = fight.best_unit(api.hx, api.hy, pool, math.max(api.range, 150), info.radius or 0, ctx.focus, true)
		if not u then return false end
		api.cast_target(ability, u.npc)
		return true
	end

	-- Magnetic Field is a friendly attack-speed zone. Put it under us, or on the point
	-- that covers the most allied heroes when the team is stacked.
	local function cast_magnetic_field(ability, ctx, info, api)
		local near = fight.nearest(api.hx, api.hy, api.units)
		if not near then return false end
		local reach = math.max(api.range or 0, 900) + 150
		if fight.dist(api.hx, api.hy, near.x, near.y) > reach then return false end

		local radius = math.max(info.radius or 0, 260)
		local pts = {{x = api.hx, y = api.hy}}
		local ok_a, allies = pcall(NPCs.InRadius, Vector(api.hx, api.hy, 0),
			math.max(api.range or 0, 900) + radius, Entity.GetTeamNum(ctx.hero),
			Enum.TeamType.TEAM_FRIEND, true, true)
		if ok_a and type(allies) == "table" then
			for _, a in ipairs(allies) do
				if a ~= ctx.hero and Entity.IsAlive(a) and not Entity.IsDormant(a) and NPC.IsHero(a) then
					local p = Entity.GetAbsOrigin(a)
					if p then pts[#pts + 1] = {x = p.x, y = p.y} end
				end
			end
		end

		local candidates = {}
		for _, p in ipairs(pts) do candidates[#candidates + 1] = {x = p.x, y = p.y} end
		local sx, sy = 0, 0
		for _, p in ipairs(pts) do sx, sy = sx + p.x, sy + p.y end
		candidates[#candidates + 1] = {x = sx / #pts, y = sy / #pts}
		if #pts <= 8 then
			for i = 1, #pts do
				for j = i + 1, #pts do
					candidates[#candidates + 1] = {x = (pts[i].x + pts[j].x) * 0.5, y = (pts[i].y + pts[j].y) * 0.5}
				end
			end
		end

		local best, best_n, best_d
		for _, c in ipairs(candidates) do
			local n = 0
			for _, p in ipairs(pts) do
				local dx, dy = p.x - c.x, p.y - c.y
				if dx * dx + dy * dy <= radius * radius then n = n + 1 end
			end
			local d = (c.x - api.hx) ^ 2 + (c.y - api.hy) ^ 2
			if not best or n > best_n or (n == best_n and d < best_d) then
				best, best_n, best_d = c, n, d
			end
		end

		local x, y = api.hx, api.hy
		if best then
			x, y = best.x, best.y
			local range = math.max(api.range or 0, 200)
			local dx, dy = x - api.hx, y - api.hy
			local d = math.sqrt(dx * dx + dy * dy)
			if d > range and d > 0 then
				x, y = api.hx + dx / d * range, api.hy + dy / d * range
			end
		end
		return api.cast_point(ability, x, y)
	end

	-- Spark Wraith is only worth a cast when the spirit lands in a real crowd of monsters.
	local function cast_spark_wraith(ability, ctx, info, api)
		local monsters = {}
		for _, u in ipairs(api.units) do
			if fight.is_monster(u) then monsters[#monsters + 1] = u end
		end
		if #monsters < 5 then return false end
		local radius = math.max(info.radius or 0, 250)
		local x, y, _, hits = fight.best_circle(api.hx, api.hy, monsters, radius,
			math.max(api.range or 0, 200), info.delay or 0, ctx.focus)
		if not x or hits < 5 then return false end
		return api.cast_point(ability, x, y)
	end

	-- Runic Infusion (only in Dark Carnival): always drop the runes under ourselves.
	local function cast_runic_infusion(ability, ctx, info, api)
		return api.cast_self(ability)
	end

	fight.register_ability_hook("arc_warden_flux", cast_flux)
	fight.register_ability_hook("arc_warden_magnetic_field", cast_magnetic_field)
	fight.register_ability_hook("arc_warden_spark_wraith", cast_spark_wraith)
	fight.register_ability_hook("arc_warden_summon_runes", cast_runic_infusion)
	fight.register_ability_hook("arc_warden_runic_infusion", cast_runic_infusion)
	--#endregion

	--#region Tempest Double clone
	-- The clone is temporary: it must not stand in a monster pack and soak hits.
	-- It still casts its copied spells/items, but retreats to the hero when focused.
	local clone_mem = {}
	local next_idle = 0

	local function ui_on(key)
		local sp = shared.selfplay_ui
		local w = sp and sp[key]
		if not w then return true end
		local ok, v = pcall(function() return w:Get() end)
		return (not ok) or v ~= false
	end

	local function is_tempest_clone(u)
		if not (u and Entity.IsEntity(u)) then return false end
		local un = (NPC.GetUnitName(u) or ""):lower()
		if un:find("tempest_double", 1, true) or un:find("arc_warden", 1, true) or un:find("tempest", 1, true) then
			return true
		end
		if NPC.HasModifier then
			for _, m in ipairs({"modifier_arc_warden_tempest_double", "modifier_arc_warden_tempest_double_self",
				"modifier_tempest_double"}) do
				local ok, v = pcall(NPC.HasModifier, u, m)
				if ok and v then return true end
			end
		end
		return false
	end

	local function order(unit, kind, target, pos)
		Player.PrepareUnitOrders(Players.GetLocal(), kind, target, pos or Vector(0, 0, 0), nil,
			ISSUER, unit, false, false, true, true, TAG)
	end

	local function same_pos(a, b)
		return a and b and (a - b):Length2D() < 90
	end

	local function issue(unit, idx, mode, target, pos)
		local t = os.clock()
		local mem = clone_mem[idx]
		if mem and mem.mode == mode and mem.target == target and t < (mem.until_t or 0) then
			if mode == "attack" then
				if target and NPC.IsAttacking(unit) then return true end
			elseif same_pos(mem.pos, pos) then
				return true
			end
		end
		order(unit, mode == "attack" and ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET or ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION,
			target, pos)
		clone_mem[idx] = {mode = mode, target = target, pos = pos, until_t = t + 0.55}
		return true
	end

	local function safe_spot(pos)
		if not pos then return false end
		local ok, v = pcall(GridNav.IsTraversable, pos)
		return (not ok) or v == true
	end

	local function clone_step(unit, hero, t)
		if not Entity.IsAlive(unit) or Entity.IsDormant(unit) then return false end
		local upos = Entity.GetAbsOrigin(unit)
		if not upos then return false end
		-- The clone outlives the main hero: keep anchoring on its own position then.
		local hpos = (Entity.IsAlive(hero) and Entity.GetAbsOrigin(hero)) or upos
		local idx = Entity.GetIndex(unit)
		local enemies = fight.enemies(unit, upos, 1500)
		local nearest = fight.nearest(upos.x, upos.y, enemies)
		-- No enemy near the clone: look for the fight around the main hero and go help.
		-- Without this the double just stood still after the first pack died.
		if not nearest and Entity.IsAlive(hero) then
			local hero_enemies = fight.enemies(hero, hpos, 1700)
			local tgt = fight.nearest(upos.x, upos.y, hero_enemies)
			if tgt and fight.dist(hpos.x, hpos.y, tgt.x, tgt.y) <= 1600 then
				enemies, nearest = hero_enemies, tgt
			end
		end

		-- 1) Step out of ground hazards (sawblades, pools, telegraphs).
		if shared.danger_at and (shared.danger_at(upos.x, upos.y) or 0) > 0 then
			for i = 0, 7 do
				local ang = i * math.pi / 4
				local p = Vector(upos.x + math.cos(ang) * 260, upos.y + math.sin(ang) * 260, upos.z)
				if safe_spot(p) and (shared.danger_at(p.x, p.y) or 0) <= 0.001 then
					return issue(unit, idx, "move", nil, p)
				end
			end
			return issue(unit, idx, "move", nil, hpos)
		end

		local hp = Entity.GetHealth(unit) / math.max(1, Entity.GetMaxHealth(unit))
		local threat = false
		if nearest then
			local d = fight.dist(upos.x, upos.y, nearest.x, nearest.y)
			local ar = NPC.GetAttackRange(nearest.npc) or 150
			if d < math.max(ar + 120, 360) then threat = true end
		end

		local function allowed_item(name)
			return fight.ITEMS[name] ~= nil
		end
		local function use_early_items()
			if #enemies == 0 or not ui_on("items") or NPC.IsStunned(unit) or NPC.IsChannellingAbility(unit) then
				return false
			end
			local ctx = fight.context(unit, enemies, nearest, TAG, false)
			for _, item in ipairs(fight.items_in_order(unit, allowed_item)) do
				local spec = fight.item_spec(item)
				local role = spec and spec.role
				if role == "heal" or role == "buff" or role == "self" then
					if fight.use_item(item, ctx) then return true end
				end
			end
			return false
		end

		-- 1) Focused / low: fire only a defensive item, then disengage instead of tanking.
		if threat or hp < 0.35 then
			use_early_items()
			local gx, gy = hpos.x, hpos.y
			if nearest then
				local dx, dy = upos.x - nearest.x, upos.y - nearest.y
				local len = math.sqrt(dx * dx + dy * dy)
				if len < 1 then dx, dy, len = 1, 0, 1 end
				gx, gy = upos.x + dx / len * 420, upos.y + dy / len * 420
			end
			local goal = Vector(gx, gy, upos.z)
			if (goal - hpos):Length2D() > 950 or not safe_spot(goal) then goal = hpos end
			return issue(unit, idx, "move", nil, goal)
		end

		-- 2) Safe enough: cast copied spells/items from range.
		if #enemies > 0 and not NPC.IsStunned(unit) and not NPC.IsChannellingAbility(unit) then
			local acted = use_early_items()
			if not acted and ui_on("fight") then
				local ctx = fight.context(unit, enemies, nearest, TAG, false)
				for _, ab in ipairs(fight.combo_order(unit)) do
					-- The clone must not try to clone itself again.
					if not (Ability.GetName(ab) or ""):lower():find("tempest_double", 1, true) then
						if fight.cast_spell(ab, ctx) then acted = true break end
					end
				end
			end
			if not acted and ui_on("items") then
				local ctx = fight.context(unit, enemies, nearest, TAG, false)
				for _, item in ipairs(fight.items_in_order(unit, allowed_item)) do
					local spec = fight.item_spec(item)
					local role = spec and spec.role
					if role and role ~= "heal" and role ~= "buff" and role ~= "self" and role ~= "blink" then
						if fight.use_item(item, ctx) then acted = true break end
					end
				end
			end
			if acted then return true end
		end

		-- 3) Safe enough: hit the closest enemy. If it is still a bit away, walk to it —
		-- the attack order stops at our own range, so the double does not body-block the pack.
		if nearest then
			local d = fight.dist(upos.x, upos.y, nearest.x, nearest.y)
			if d <= 1800 then
				return issue(unit, idx, "attack", nearest.npc, nil)
			end
		end

		-- 4) No fight anywhere: regroup on the hero instead of standing alone.
		if (upos - hpos):Length2D() > 420 then
			return issue(unit, idx, "move", nil, hpos)
		end
		return true
	end
	--#endregion

	--#region Proactive Runic Infusion
	-- Runic Infusion is a preparation spell: drop the runes under us between fights too,
	-- so the generic pickup logic can collect them before the next pack.
	local function idle_step(hero)
		if not ui_on("fight") then return false end
		local t = os.clock()
		if t < next_idle then return false end
		next_idle = t + 0.5
		if NPC.IsStunned(hero) or NPC.IsSilenced(hero) or NPC.IsChannellingAbility(hero) then return false end
		local ab = find_ability(hero, {"arc_warden_summon_runes", "arc_warden_runic_infusion"})
		if not ab or Ability.GetCooldown(ab) > 0 or not Ability.IsCastable(ab, NPC.GetMana(hero)) then return false end
		local flags = ability_flags(ab)
		local pos = Entity.GetAbsOrigin(hero)
		if has(flags, B_POINT) then
			Ability.CastPosition(ab, Vector(pos.x, pos.y, pos.z), false, false, true, TAG)
		elseif has(flags, B_NO_TARGET) then
			Ability.CastNoTarget(ab, false, false, true, TAG)
		else
			Ability.CastTarget(ab, hero, false, false, true, TAG)
		end
		return true
	end

	shared.hero_unit_steps[#shared.hero_unit_steps + 1] = {match = is_tempest_clone, step = clone_step}
	shared.hero_idle_steps[#shared.hero_idle_steps + 1] = {
		match = function(hero)
			return (NPC.GetUnitName(hero) or ""):lower() == "npc_dota_hero_arc_warden"
		end,
		step = idle_step,
	}
	--#endregion

	return arc
end
