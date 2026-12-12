-- Tank behavior base class. Inherits the generic hero behavior and raises the dive/aggression
-- parameters shared by Axe, Legion Commander, Timbersaw and Mars. Heroes override only what
-- differs (ability hooks, arena holds, extra conditions).
return function(env)
	local __require = env.require
	local fight = __require("assets.fight")
	local Base = __require("assets.hero_base")

	local TankBase = setmetatable({}, {__index = Base})
	TankBase.__index = TankBase
	-- Marker used by the generic combat code: tanks own boss/target priority, other heroes do not.
	TankBase.is_tank = true

	function TankBase.new(overrides)
		local self = setmetatable({}, TankBase)
		for k, v in pairs(overrides or {}) do self[k] = v end
		if self.init then self:init() end
		return self
	end

	---HP below which the shared cautious movement takes over.
	---@return number
	function TankBase:kite_hp() return 0.40 end

	---Tanks stand in noticeably bigger packs than the default hero.
	---@return number
	function TankBase:engage_mult() return 1.8 end

	---@return number
	function TankBase:kite_close_mult() return 1.55 end

	---HP below which the dive step yields to the shared cautious logic.
	---@return number
	function TankBase:dive_hp() return self:kite_hp() end

	---Generic tank attack step: find the biggest monster pack, dive straight into it,
	---prioritize captains/bosses inside the fight, and back out below the dive HP.
	---@param hero userdata
	---@param units table
	---@param target table|nil
	---@param api table
	---@return boolean
	function TankBase:attack_step(hero, units, target, api)
		local t = GameRules.GetGameTime()
		local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
		if hp < self:dive_hp() then
			self._target, self._last_pos = nil, nil
			return false
		end
		local hpos = Entity.GetAbsOrigin(hero)
		local hx, hy = hpos.x, hpos.y
		local attack_range = (NPC.GetAttackRange(hero) or 150) + 90
		local reach = attack_range + 100

		-- Never interrupt an attack wind-up: a fresh move/attack order restarts the swing and the
		-- hero visibly winds up and cancels forever. This is the attack clock the generic combat
		-- code already tracks from OnUnitAnimation.
		local run = DCSP and DCSP.run
		local anim = run and run.anim
		if type(anim) == "table" and type(anim.t) == "number"
			and t < anim.t + (anim.point or 0.3) + 0.03 then
			return true
		end

		-- 1) Find the pack to dive into. A captain counts as 3 bodies, a boss wins outright.
		--    Packs smaller than min_pack() with no captain/boss are ignored (the hero does not
		--    walk away from a real group just to trade with a single stray monster).
		--    Unit classification is computed once: the pack scan below is O(n^2) and these
		--    helpers hit the engine on every call.
		local pack_r = self:pack_radius()
		local min_pack = self:min_pack()
		-- A boss objective can be carried by a hero-form unit (Puppet King/Cogliacci), which
		-- name/flags alone may miss: while a DefeatBoss objective is pending or we are in a
		-- boss room, any enemy hero is the boss.
		local boss_mode = DCSP ~= nil and not fight.brawl and (
			(DCSP.wants and DCSP.wants("DefeatBoss")) or DCSP.run.had_boss_obj == true
			or DCSP.run.boss_room == true)
		local function is_boss(u)
			if fight.is_boss_target(u) then return true end
			return boss_mode and u.hero == true
		end
		local kind = {}
		for i = 1, #units do
			local u = units[i]
			if Entity.IsAlive(u.npc) and not Entity.IsDormant(u.npc) then
				kind[i] = {cap = fight.is_captain_or_above(u), boss = is_boss(u),
					mon = fight.is_monster(u)}
			end
		end
		-- Bosses always win the anchor: the tank goes to the boss even when a much denser
		-- creep pack (or a captain's pack) stands closer. Captains still count as a top-tier
		-- target once the boss is actually in reach (see best_captain below).
		-- Prefer an explicit boss (named boss / NPC.IsBoss / hero-form finale boss) over a
		-- generic "big" unit, so a big captain never steals the anchor from the real boss.
		local boss_u, boss_d, boss_strong
		for i = 1, #units do
			local u, ku = units[i], kind[i]
			if ku and ku.boss then
				local strong = (u.hero and boss_mode) or fight.is_boss_unit(u.name, u.npc)
					or (NPC.IsBoss and NPC.IsBoss(u.npc) == true)
				local d = fight.dist(hx, hy, u.x, u.y)
				if not boss_u or (strong and not boss_strong)
					or (strong == boss_strong and d < boss_d) then
					boss_u, boss_d, boss_strong = u, d, strong
				end
			end
		end
		local best
		if not boss_u then
		for i = 1, #units do
			local u, ku = units[i], kind[i]
			if ku then
				local monsters, captains, weight, n = 0, 0, 0, 0
				local sx, sy = 0, 0
				local cap_x, cap_y, cap_d
				for j = 1, #units do
					local v, kv = units[j], kind[j]
					if kv and fight.dist(u.x, u.y, v.x, v.y) <= pack_r then
						weight = weight + (v.threat or v.weight or 1)
						sx, sy, n = sx + v.x, sy + v.y, n + 1
						if kv.cap then
							captains = captains + 1
							-- Move target: the captain closest to us (it stands in its pack).
							local cd = fight.dist(hx, hy, v.x, v.y)
							if not cap_d or cd < cap_d then cap_x, cap_y, cap_d = v.x, v.y, cd end
						elseif kv.mon then
							monsters = monsters + 1
						end
					end
				end
				if n > 0 then
					local boss = ku.boss
					if boss or captains > 0 or monsters >= min_pack then
						local d = fight.dist(hx, hy, u.x, u.y)
						local sc = (monsters + captains * 3) * 1000 + weight * 10 - d
						if boss then sc = sc + 1000000 end
						if not best or sc > best.sc then
							best = {sc = sc, monsters = monsters, captains = captains, boss = boss,
								anchor = u, cx = cap_x or (sx / n), cy = cap_y or (sy / n)}
						end
					end
				end
			end
		end
		else
			best = {sc = math.huge, monsters = 0, captains = 1, boss = true,
				anchor = boss_u, cx = boss_u.x, cy = boss_u.y}
		end

		-- 2) Attack pick: any captain/boss in reach first, then the sticky target, then the
		--    lowest-HP monster in reach.
		local function pick_in(list)
			local keep, mon, mon_hp
			for _, v in ipairs(list) do
				if Entity.IsAlive(v.npc) and not Entity.IsDormant(v.npc)
					and fight.dist(hx, hy, v.x, v.y) <= reach then
					local ehp = Entity.GetHealth(v.npc) or math.huge
					if not fight.is_captain_or_above(v) then
						if not mon_hp or ehp < mon_hp then mon, mon_hp = v, ehp end
					end
					if v.npc == self._target then keep = v end
				end
			end
			return keep or mon
		end
		local function best_captain(list)
			local boss, boss_hp, cap, cap_hp
			for _, v in ipairs(list) do
				if Entity.IsAlive(v.npc) and not Entity.IsDormant(v.npc)
					and fight.is_captain_or_above(v)
					and fight.dist(hx, hy, v.x, v.y) <= reach then
					local ehp = Entity.GetHealth(v.npc) or math.huge
					if is_boss(v) then
						if not boss_hp or ehp < boss_hp then boss, boss_hp = v, ehp end
					elseif not cap_hp or ehp < cap_hp then
						cap, cap_hp = v, ehp
					end
				end
			end
			return boss or cap
		end

		local pick
		if best and best.boss then
			-- The boss is the objective. Hit it if it is in reach, otherwise walk to it:
			-- captains and monsters in the surrounding crowd must never pull the tank off
			-- the boss (that was the "Axe fights creeps while the boss is alive" report).
			local b = best.anchor
			if Entity.IsAlive(b.npc) and not Entity.IsDormant(b.npc)
				and fight.dist(hx, hy, b.x, b.y) <= reach then
				pick = b
			end
		else
			pick = best_captain(units)
			if not pick and best then
				local group, reach_n = {}, 0
				for _, v in ipairs(units) do
					if Entity.IsAlive(v.npc) and not Entity.IsDormant(v.npc)
						and fight.dist(best.anchor.x, best.anchor.y, v.x, v.y) <= pack_r then
						group[#group + 1] = v
						if fight.dist(hx, hy, v.x, v.y) <= reach then reach_n = reach_n + 1 end
					end
				end
				-- Do not stop for one or two reachable strays at the edge of a real pack:
				-- walk into the thick of it first, then fight once several bodies are in reach.
				if reach_n >= 3 or best.monsters < min_pack then
					pick = pick_in(group)
				end
			end
			pick = pick or (not best and pick_in(units)) or nil
		end

		if pick then
			local same = (self._target == pick.npc)
			local idle = not NPC.IsAttacking(hero) and not NPC.IsRunning(hero)
			self._last_pos, self._last_move_at = hpos, t
			if not same or (idle and t - (self._last_order or 0) > 0.12) then
				self._target, self._last_order = pick.npc, t
				if api and api.attack then api.attack(pick.npc) end
			end
			return true
		end

		if not best then
			self._target = nil
			return false
		end

		-- 3) The pack is out of reach: walk straight into it (captain position when present,
		--    otherwise the group centroid). Yield to the shared pathing if nothing moves us.
		self._target = nil
		self._last_move_at = self._last_move_at or t
		if self._last_pos and fight.dist(hpos.x, hpos.y, self._last_pos.x, self._last_pos.y) > 55 then
			self._last_move_at = t
		end
		self._last_pos = hpos
		if t - self._last_move_at > 2.5 then return false end
		if api and api.move_to then
			api.move_to(Vector(best.cx, best.cy, hpos.z), true)
		end
		return true
	end

	---Radius that defines one pack for the dive decision.
	---@return number
	function TankBase:pack_radius() return 400 end

	---A group of this many regular monsters is worth diving into on its own.
	---@return number
	function TankBase:min_pack() return 5 end

	return TankBase
end
