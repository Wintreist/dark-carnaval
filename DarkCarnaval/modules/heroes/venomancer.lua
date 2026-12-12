-- Venomancer: cone Gale into 5+ targets (or any boss), Snakekiss only on hurt
-- allies, Plague Ward on the densest group, Noxious Plague only at a captain+ with 7+ around it.
return function(env)
	local __require = env.require
	local shared = __require("assets.shared")
	local fight = __require("assets.fight")

	local venom = {}
	local TAG = "dc_venomancer"

	local B_NO_TARGET, B_UNIT, B_POINT = 4, 8, 16

	local function has(flags, bit)
		return math.floor(flags / bit) % 2 == 1
	end

	local function is_monster_plus(u)
		return u ~= nil and not u.decoy and (fight.is_monster(u) or fight.is_captain_or_above(u))
	end

	-- Most of these are point/directional spells, but keep a unit/no-target fallback so a
	-- reworked engine behavior never turns into a silent "spell never fires".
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

	-- 1) Venomous Gale is a cone/line: 5+ monsters+ in it, or simply at a boss.
	local function cast_venomous_gale(ability, ctx, info, api)
		local pool, bosses = {}, {}
		for _, u in ipairs(api.units) do
			if is_monster_plus(u) then
				pool[#pool + 1] = u
				if u.big and fight.is_boss_unit(u.name, u.npc) then bosses[#bosses + 1] = u end
			end
		end
		if #pool == 0 then return false end
		local width = math.max(info.width or 0, 180)
		local length = math.max(info.length or 0, api.range or 0, 600)
		local x, y, _, hits = fight.best_line(api.hx, api.hy, pool, width, length,
			info.speed or 0, info.delay or 0, ctx.focus)
		if not x then return false end
		if hits >= 5 then return cast_ground(ability, x, y, api) end
		-- Below 5 bodies the cone is only worth it for a boss, aimed straight at it.
		if #bosses > 0 then
			local bx, by = fight.best_line(api.hx, api.hy, bosses, width, length,
				info.speed or 0, info.delay or 0, ctx.focus)
			if bx then return cast_ground(ability, bx, by, api) end
		end
		return false
	end

	local function has_snakekiss(npc)
		for _, m in ipairs(NPC.GetModifiers(npc) or {}) do
			if (Modifier.GetName(m) or ""):lower():find("snakekiss", 1, true) then return true end
		end
		return false
	end

	local pid_cache = {idx = nil, pid = nil}
	local function local_player_id(hero)
		local idx = Entity.GetIndex(hero)
		if pid_cache.idx == idx and pid_cache.pid then return pid_cache.pid end
		local pid
		if Hero and Hero.GetPlayerID then
			local ok, v = pcall(Hero.GetPlayerID, hero)
			if ok and type(v) == "number" and v >= 0 then pid = v end
		end
		if not pid and Players and Players.GetLocal and Player and Player.GetPlayerID then
			local ok, v = pcall(function() return Player.GetPlayerID(Players.GetLocal()) end)
			if ok and type(v) == "number" and v >= 0 then pid = v end
		end
		pid_cache.idx, pid_cache.pid = idx, pid
		return pid
	end

	-- 2) Snakekiss: heal friendly heroes (including ourselves) first, then our controlled
	-- units (summons, clones, dominated creeps) if no hero is below 50%.
	local function hurt_ally(hero, hx, hy, range)
		local best, best_hp
		local function consider(a)
			if a and Entity.IsAlive(a) and not Entity.IsDormant(a) and not NPC.IsIllusion(a)
				and not (NPC.IsBuilding and NPC.IsBuilding(a)) then
				local hp = Entity.GetHealth(a) / math.max(1, Entity.GetMaxHealth(a))
				if hp < 0.50 and not has_snakekiss(a) and (not best_hp or hp < best_hp) then
					best, best_hp = a, hp
				end
			end
		end
		consider(hero)
		local team = Entity.GetTeamNum(hero)
		local ok, allies = pcall(Heroes.InRadius, Vector(hx, hy, 0), math.max(range, 300) + 80,
			team, Enum.TeamType.TEAM_FRIEND, true, true)
		if ok and type(allies) == "table" then
			for _, a in ipairs(allies) do
				if a ~= hero then consider(a) end
			end
		end
		if best then return best end

		local pid = local_player_id(hero)
		local max_r = math.max(range, 300) + 80
		local max_r2 = max_r * max_r
		if pid then
			for _, a in ipairs(NPCs.GetAll()) do
				if a ~= hero and Entity.IsAlive(a) and not Entity.IsDormant(a)
					and not NPC.IsHero(a) and not NPC.IsIllusion(a)
					and Entity.GetTeamNum(a) == team
					and NPC.IsControllableByPlayer(a, pid) then
					local un = (NPC.GetUnitName(a) or ""):lower()
					if not un:find("courier", 1, true) and not un:find("plague_ward", 1, true) then
						local o = Entity.GetAbsOrigin(a)
						if o then
							local dx, dy = o.x - hx, o.y - hy
							if dx * dx + dy * dy <= max_r2 then consider(a) end
						end
					end
				end
			end
		end
		return best
	end

	local function cast_snakekiss(ability, ctx, info, api)
		local ally = hurt_ally(ctx.hero, api.hx, api.hy, api.range)
		if not ally then return false end
		api.cast_target(ability, ally)
		return true
	end

	-- 3) Plague Ward: drop it where the most enemies are; simple cooldown spell.
	local function cast_plague_ward(ability, ctx, info, api)
		local pool = {}
		for _, u in ipairs(api.units) do
			if is_monster_plus(u) then pool[#pool + 1] = u end
		end
		if #pool == 0 then return false end
		local radius = math.max(info.radius or 0, 300)
		local x, y, _, hits = fight.best_circle(api.hx, api.hy, pool, radius,
			math.max(api.range or 0, 200), info.delay or 0, ctx.focus)
		if not x or hits < 1 then return false end
		return cast_ground(ability, x, y, api)
	end

	-- 4) Noxious Plague is directional: a captain+ with 7+ monsters+ around it,
	-- or a boss (the boss is a valid target even without a big pack).
	local function cast_noxious_plague(ability, ctx, info, api)
		local pool = {}
		for _, u in ipairs(api.units) do
			if is_monster_plus(u) then pool[#pool + 1] = u end
		end
		if #pool == 0 then return false end
		local radius = math.max(info.radius or 0, 700)
		local target, best_n, best_d
		local boss_t, boss_d
		for _, u in ipairs(pool) do
			local d = fight.dist(api.hx, api.hy, u.x, u.y)
			if fight.is_captain_or_above(u) then
				local n = 0
				for _, o in ipairs(pool) do
					local dx, dy = o.x - u.x, o.y - u.y
					if dx * dx + dy * dy <= radius * radius then n = n + 1 end
				end
				if n >= 7 and (not best_n or n > best_n or (n == best_n and d < best_d)) then
					target, best_n, best_d = u, n, d
				end
			end
			-- Bosses can also carry the hero/considered-hero flag in this mode,
			-- so identify them by their actual boss name/state instead of `not hero`.
			if fight.is_boss_unit(u.name, u.npc) and (not boss_t or d < boss_d) then
				boss_t, boss_d = u, d
			end
		end
		if not target and boss_t then target, best_d = boss_t, boss_d end
		-- Hero-form bosses (Tide/Morph/Pudge finales) can carry the hero flag and are not
		-- matched by name as bosses. On a pending DefeatBoss stage treat the biggest
		-- captain+ health bar as the boss target.
		if not target and shared.cur_objectives and shared.cur_objectives.DefeatBoss == false then
			local best_mh
			for _, u in ipairs(pool) do
				if fight.is_captain_or_above(u) then
					local mh = Entity.GetMaxHealth(u.npc) or 0
					if mh >= 6000 and (not best_mh or mh > best_mh) then
						target, best_d, best_mh = u, fight.dist(api.hx, api.hy, u.x, u.y), mh
					end
				end
			end
		end
		if not target then return false end
		local range = math.max(api.range or 0, 200)
		if best_d > range + 200 then return false end
		-- Directional cast: point the plague at the captain/boss itself.
		local x, y = target.x, target.y
		if best_d > range and best_d > 0 then
			x = api.hx + (target.x - api.hx) / best_d * range
			y = api.hy + (target.y - api.hy) / best_d * range
		end
		return cast_ground(ability, x, y, api, target)
	end

	fight.register_ability_hook("venomancer_venomous_gale", cast_venomous_gale)
	fight.register_ability_hook("venomancer_snakekiss", cast_snakekiss)
	fight.register_ability_hook("venomancer_plague_ward", cast_plague_ward)
	-- Check the ultimate first; if its (strict) condition is not met it returns false and
	-- the lower-priority spells still get their turn in the same tick.
	fight.register_ability_hook("venomancer_noxious_plague", cast_noxious_plague, 2)

	-- Snakekiss must also work between fights: cast_spell only runs with enemies nearby.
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
		next_idle = t + 0.4
		if NPC.IsStunned(hero) or NPC.IsSilenced(hero) or NPC.IsChannellingAbility(hero) then return false end
		local ability = NPC.GetAbility(hero, "venomancer_snakekiss")
		if not ability then
			for i = 0, 23 do
				local ab = NPC.GetAbilityByIndex(hero, i)
				if ab and not Ability.IsHidden(ab) and Ability.GetLevel(ab) > 0
					and (Ability.GetName(ab) or ""):lower():find("snakekiss", 1, true) then
					ability = ab
					break
				end
			end
		end
		if not ability or Ability.GetCooldown(ability) > 0 or not Ability.IsCastable(ability, NPC.GetMana(hero)) then
			return false
		end
		local pos = Entity.GetAbsOrigin(hero)
		local ally = hurt_ally(hero, pos.x, pos.y, Ability.GetCastRange(ability) or 600)
		if not ally then return false end
		Ability.CastTarget(ability, ally, false, false, true, TAG)
		return true
	end

	shared.hero_idle_steps[#shared.hero_idle_steps + 1] = {
		match = function(hero)
			return (NPC.GetUnitName(hero) or ""):lower() == "npc_dota_hero_venomancer"
		end,
		step = idle_step,
	}

	return venom
end
