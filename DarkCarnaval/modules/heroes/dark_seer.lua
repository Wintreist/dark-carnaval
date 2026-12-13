-- Dark Seer: Vacuum on big monster+ clumps (or any boss), Ion Shell on allied melee
-- units, Surge on allies below 30% HP (including self), Wall of Replica on captains.
-- Bosses are never used for the Wall count/target.
-- Upstream touches ported here: Wall is aimed as a perpendicular vector after a Vacuum and
-- Ion Shell falls back to self when no melee ally is available. Wall stays captain-only.
return function(env)
	local __require = env.require
	local shared = __require("assets.shared")
	local fight = __require("assets.fight")

	local dark_seer = {}
	local TAG = "dc_dark_seer"
	local ORDER = Enum.UnitOrder
	local ISSUER = Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY
	local VECTOR_ORDER = (type(ORDER.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION) == "number"
		and ORDER.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION) or 30

	local B_NO_TARGET, B_UNIT, B_POINT = 4, 8, 16
	local function vector_bit()
		local ab = Enum and Enum.AbilityBehavior
		local v = ab and ab.DOTA_ABILITY_BEHAVIOR_VECTOR_TARGETING
		return type(v) == "number" and v or 1073741824
	end
	local B_VECTOR = vector_bit()
	local function has(flags, bit) return math.floor(flags / bit) % 2 == 1 end

	-- Last successful Vacuum: the Wall is dropped right where the pack was pulled together.
	local vac = {x = nil, y = nil, t = -99}

	---Vector-targeted cast (Wall of Replica DC): VECTOR_TARGET_POSITION steers the wall line,
	---CAST_POSITION then places it. Any engine that lacks vector targeting falls back to point.
	local function vector_cast(hero, ability, sx, sy, ex, ey)
		local player = Players.GetLocal()
		if not player then return false end
		local pos = Entity.GetAbsOrigin(hero)
		local z = pos and pos.z or 0
		local ok1 = pcall(Player.PrepareUnitOrders, player, VECTOR_ORDER,
			nil, Vector(ex, ey, z), ability, ISSUER, hero, false, false, true, true, TAG)
		if not ok1 then return false end
		pcall(Player.PrepareUnitOrders, player, ORDER.DOTA_UNIT_ORDER_CAST_POSITION,
			nil, Vector(sx, sy, z), ability, ISSUER, hero, false, false, true, true, TAG)
		return true
	end

	-- Most Dark Seer spells are point/directional. Keep a unit/no-target fallback so a
	-- reworked engine behavior never turns into a silently unused spell.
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

	local function is_melee(npc)
		local ok, r = pcall(NPC.IsRanged, npc)
		if ok and type(r) == "boolean" then return not r end
		if ok and type(r) == "number" then return r == 0 end
		local ok2, ar = pcall(NPC.GetAttackRange, npc)
		return ok2 and type(ar) == "number" and ar <= 250
	end

	local function has_mod(npc, key)
		for _, m in ipairs(NPC.GetModifiers(npc) or {}) do
			if (Modifier.GetName(m) or ""):lower():find(key, 1, true) then return true end
		end
		return false
	end

	-- Allied units (heroes, summons, creeps) around us. Cached briefly: the ability hooks run
	-- several times per second and NPCs.GetAll() is not free.
	local ally_cache = {at = 0, list = {}}
	local function allied_units(hero)
		local t = os.clock()
		if t < ally_cache.at then return ally_cache.list end
		ally_cache.at = t + 0.30
		local out = {hero}
		local team = Entity.GetTeamNum(hero)
		for _, a in ipairs(NPCs.GetAll()) do
			if a ~= hero and Entity.IsAlive(a) and not Entity.IsDormant(a)
				and Entity.GetTeamNum(a) == team
				and not (NPC.IsBuilding and NPC.IsBuilding(a))
				and not (NPC.IsIllusion and NPC.IsIllusion(a)) then
				local un = (NPC.GetUnitName(a) or ""):lower()
				if not un:find("courier", 1, true) and not un:find("ward", 1, true)
					and not un:find("thinker", 1, true) then
					out[#out + 1] = a
				end
			end
		end
		ally_cache.list = out
		return out
	end

	local function in_range(npc, hx, hy, range)
		local o = Entity.GetAbsOrigin(npc)
		if not o then return false end
		return fight.dist(hx, hy, o.x, o.y) <= (range or 0) + (NPC.GetHullRadius(npc) or 24) + 40
	end

	local function enemy_weight(api, x, y)
		local n = 0
		for _, u in ipairs(api.units) do
			if fight.dist(x, y, u.x, u.y) <= 380 then n = n + (u.threat or u.weight or 1) end
		end
		return n
	end

	-- 1) Vacuum: any boss in range, otherwise a 7+ monster+ clump (captains included,
	-- bosses excluded from the count — they are handled above).
	local function cast_vacuum(ability, ctx, info, api)
		local pool = {}
		local boss, boss_d
		for _, u in ipairs(api.units) do
			local d = fight.dist(api.hx, api.hy, u.x, u.y)
			if fight.is_boss_target(u) then
				local reach = (api.range or 0) + (u.hull or 24) + 80
				if d <= reach and (not boss_d or d < boss_d) then boss, boss_d = u, d end
			elseif fight.is_monster_plus(u) then
				pool[#pool + 1] = u
			end
		end
		if boss then return cast_ground(ability, boss.x, boss.y, api, boss) end
		if #pool == 0 then return false end
		local radius = math.max(info.radius or 0, 300)
		local x, y, _, hits = fight.best_circle(api.hx, api.hy, pool, radius,
			math.max(api.range or 0, 200), info.delay or 0, ctx.focus)
		if not x or hits < 7 then return false end
		local ok = cast_ground(ability, x, y, api)
		if ok then vac.x, vac.y, vac.t = x, y, GameRules.GetGameTime() end
		return ok
	end

	-- 2) Ion Shell: only allied melee units. Prefer the one standing in the most enemies;
	-- otherwise keep the buff on any melee ally.
	local function cast_ion_shell(ability, ctx, info, api)
		local best, best_score, best_hp, best_d
		for _, a in ipairs(allied_units(ctx.hero)) do
			if a ~= ctx.hero and is_melee(a) and not has_mod(a, "ion_shell")
				and in_range(a, api.hx, api.hy, api.range) then
				local o = Entity.GetAbsOrigin(a)
				if o then
					local score = enemy_weight(api, o.x, o.y)
					local hp = (Entity.GetHealth(a) or 0) / math.max(1, Entity.GetMaxHealth(a) or 1)
					local d = fight.dist(api.hx, api.hy, o.x, o.y)
					if not best or score > best_score
						or (score == best_score and hp < best_hp)
						or (score == best_score and hp == best_hp and d < best_d) then
						best, best_score, best_hp, best_d = a, score, hp, d
					end
				end
			end
		end
		if not best then
			-- No melee ally to carry the shell: keep it on ourselves (upstream behaviour).
			if has_mod(ctx.hero, "ion_shell") then return false end
			return cast_unit(ability, ctx.hero, api)
		end
		return cast_unit(ability, best, api)
	end

	-- 3) Surge: any allied unit below 30% HP (self included) to get it out.
	local function cast_surge(ability, ctx, info, api)
		local best, best_hp, best_d
		for _, a in ipairs(allied_units(ctx.hero)) do
			if not has_mod(a, "surge") and in_range(a, api.hx, api.hy, api.range) then
				local mx = Entity.GetMaxHealth(a) or 0
				if mx > 0 then
					local hp = (Entity.GetHealth(a) or 0) / mx
					if hp < 0.30 then
						local o = Entity.GetAbsOrigin(a)
						local d = o and fight.dist(api.hx, api.hy, o.x, o.y) or math.huge
						if not best or hp < best_hp or (hp == best_hp and d < best_d) then
							best, best_hp, best_d = a, hp, d
						end
					end
				end
			end
		end
		if not best then return false end
		return cast_unit(ability, best, api)
	end

	-- 4) Wall of Replica: captains only (never bosses). A big captain is enough on its own;
	-- otherwise a cluster of 3+ ordinary captains. Cast in the middle of that cluster.
	local function cast_wall(ability, ctx, info, api)
		local caps, big = {}, nil
		for _, u in ipairs(api.units) do
			if fight.is_captain_or_above(u) and not fight.is_boss_target(u) then
				caps[#caps + 1] = u
				if u.big then
					local d = fight.dist(api.hx, api.hy, u.x, u.y)
					if not big or d < big.d then big = {u = u, d = d} end
				end
			end
		end
		if #caps == 0 then return false end
		local range = math.max(api.range or 0, 300)
		local radius = math.max(info.radius or 0, 450)
		local center, center_d = nil, math.huge
		if big and big.d <= range + (big.u.hull or 24) + 80 then
			center, center_d = big.u, big.d
		else
			local best_n
			for _, u in ipairs(caps) do
				if not u.big then
					local d = fight.dist(api.hx, api.hy, u.x, u.y)
					if d <= range + (u.hull or 24) + 80 then
						local n = 0
						for _, v in ipairs(caps) do
							if not v.big and fight.dist(u.x, u.y, v.x, v.y) <= radius then n = n + 1 end
						end
						if n >= 3 and (not best_n or n > best_n or (n == best_n and d < center_d)) then
							best_n, center, center_d = n, u, d
						end
					end
				end
			end
		end
		if not center then return false end
		local cx, cy, n = 0, 0, 0
		for _, u in ipairs(caps) do
			if not u.big and fight.dist(center.x, center.y, u.x, u.y) <= radius then
				cx, cy, n = cx + u.x, cy + u.y, n + 1
			end
		end
		if n > 0 then cx, cy = cx / n, cy / n else cx, cy = center.x, center.y end
		local t = GameRules.GetGameTime()
		-- A fresh Vacuum pulled the pack together: place the Wall exactly there (still only
		-- when captains are the reason for the cast, our captain-only policy is unchanged).
		if vac.x and (t - vac.t) <= 1.8 and (t >= vac.t)
			and fight.dist(cx, cy, vac.x, vac.y) <= math.max(radius, 450) then
			cx, cy = vac.x, vac.y
		end
		local d = fight.dist(api.hx, api.hy, cx, cy)
		if d > range and d > 0 then
			cx = api.hx + (cx - api.hx) / d * range
			cy = api.hy + (cy - api.hy) / d * range
		end
		local flags = Ability.GetBehavior(ability, false) or Ability.GetBehavior(ability) or 0
		if has(flags, B_VECTOR) then
			-- Perpendicular to the hero->target line, like the game aims the Wall.
			local dx, dy = cx - api.hx, cy - api.hy
			local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
			local nx, ny = dx / dl, dy / dl
			if vector_cast(ctx.hero, ability, cx, cy, cx - ny * 450, cy + nx * 450) then
				return true
			end
		end
		return cast_ground(ability, cx, cy, api, center)
	end

	fight.register_ability_hook("dark_seer_vacuum", cast_vacuum)
	fight.register_ability_hook("dark_seer_ion_shell", cast_ion_shell)
	fight.register_ability_hook("dark_seer_surge", cast_surge)
	fight.register_ability_hook("dark_seer_wall_of_replica", cast_wall, 2)

	-- Out of combat: keep Ion Shell on a melee ally and Surge low-HP allies. cast_spell only
	-- runs while enemies are nearby, so this also covers the approach to a fight.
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

	local function ready(ability, hero)
		if not ability then return false end
		local cd = Ability.GetCooldown(ability) or 0
		if cd > 0 then return false end
		if not Ability.IsCastable(ability, NPC.GetMana(hero)) then return false end
		return true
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
		next_idle = t + 0.40
		if NPC.IsStunned(hero) or NPC.IsSilenced(hero) or NPC.IsChannellingAbility(hero) then return false end
		local pos = Entity.GetAbsOrigin(hero)
		if not pos then return false end

		local ion = find_ability(hero, "ion_shell")
		if ready(ion, hero) then
			local best, best_score
			for _, a in ipairs(allied_units(hero)) do
				if a ~= hero and is_melee(a) and not has_mod(a, "ion_shell")
					and in_range(a, pos.x, pos.y, Ability.GetCastRange(ion) or 600) then
					local o = Entity.GetAbsOrigin(a)
					if o then
						local score = enemy_weight({units = {}}, o.x, o.y)
						local d = fight.dist(pos.x, pos.y, o.x, o.y)
						local sc = score * 1000 - d
						if not best or sc > best_score then best, best_score = a, sc end
					end
				end
			end
			if best then
				Ability.CastTarget(ion, best, false, false, true, TAG)
				return true
			end
		end
		local surge = find_ability(hero, "surge")
		if ready(surge, hero) then
			local best, best_hp
			for _, a in ipairs(allied_units(hero)) do
				if not has_mod(a, "surge") and in_range(a, pos.x, pos.y, Ability.GetCastRange(surge) or 600) then
					local mx = Entity.GetMaxHealth(a) or 0
					if mx > 0 then
						local hp = (Entity.GetHealth(a) or 0) / mx
						if hp < 0.30 and (not best_hp or hp < best_hp) then best, best_hp = a, hp end
					end
				end
			end
			if best then
				Ability.CastTarget(surge, best, false, false, true, TAG)
				return true
			end
		end
		return false
	end

	shared.hero_idle_steps[#shared.hero_idle_steps + 1] = {
		match = function(hero)
			return (NPC.GetUnitName(hero) or ""):lower() == "npc_dota_hero_dark_seer"
		end,
		step = idle_step,
	}

	return dark_seer
end
