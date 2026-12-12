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
		local swinging = type(anim) == "table" and type(anim.t) == "number"
			and t < anim.t + (anim.point or 0.3) + 0.03
		-- The animation event can be missed (no OnUnitAnimation for that swing): Umbrella's
		-- wind-up tracker is an independent second opinion.
		if not swinging and type(ZHelpers) == "table"
			and type(ZHelpers.get_attack_phase_left_time) == "function" then
			local ok_zh, left = pcall(ZHelpers.get_attack_phase_left_time, hero)
			swinging = ok_zh and type(left) == "number" and left > 0 and left < 1.5
		end
		if swinging then return true end
		-- Order lock: even without a detected animation, a just-issued attack must not be
		-- re-issued mid-wind-up. Repeating ATTACK_TARGET restarts the swing (the hero turns
		-- and cancels over and over), so keep the current order for its wind-up window.
		if self._swing_until and t < self._swing_until then return true end

		-- 1) Find the pack to dive into. A captain counts as 3 bodies, a boss wins outright.
		--    Packs smaller than min_pack() with no captain/boss are ignored (the hero does not
		--    walk away from a real group just to trade with a single stray monster).
		--    Unit classification is computed once: the pack scan below is O(n^2) and these
		--    helpers hit the engine on every call.
		-- Allied Legion Commander arena: stay inside until it ends. brain clears this state as
		-- soon as the exit rush starts, so running to an open door always takes priority.
		local arena = DCSP and DCSP.shared and DCSP.shared.legion_arena
		if arena and (type(arena) ~= "table" or DCSP.now() > (arena.until_t or 0)) then arena = nil end
		local arena_r = arena and (arena.r or 700) or 0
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
			if not boss_mode then return false end
			if u.hero == true then return true end
			-- Finale bosses may be plain units with a hero name (Morphling/Tidehunter
			-- automatons): no hero/big flags and no "boss" in the name.
			local ln = type(u.name) == "string" and u.name:lower() or ""
			return ln:find("morphling", 1, true) ~= nil or ln:find("tidehunter", 1, true) ~= nil
				or ln:find("automaton", 1, true) ~= nil
		end
		local kind = {}
		for i = 1, #units do
			local u = units[i]
			if Entity.IsAlive(u.npc) and not Entity.IsDormant(u.npc)
				and (not arena or fight.dist(u.x, u.y, arena.x, arena.y) <= arena_r + 60) then
				kind[i] = {cap = fight.is_captain_or_above(u), boss = is_boss(u),
					mon = fight.is_monster(u)}
			end
		end
		-- Tank priority: bosses and captains are the SAME top tier; ordinary monsters are low
		-- priority. The tank goes to the nearest top-tier target (boss or captain) and fights
		-- it; only when no boss/captain is in the fight does it dive into a 5+ monster pack.
		local top_u, top_d
		for i = 1, #units do
			local u, ku = units[i], kind[i]
			if ku and (ku.boss or ku.cap) and Entity.IsAlive(u.npc) and not Entity.IsDormant(u.npc) then
				local d = fight.dist(hx, hy, u.x, u.y)
				if not top_d or d < top_d then top_u, top_d = u, d end
			end
		end
		local best
		if top_u then
			best = {top = true, anchor = top_u, cx = top_u.x, cy = top_u.y, monsters = 0}
		else
			-- No boss/captain: dive into the densest monster pack.
			for i = 1, #units do
				local u, ku = units[i], kind[i]
				if ku and ku.mon then
					local monsters, weight = 0, 0
					for j = 1, #units do
						local v, kv = units[j], kind[j]
						if kv and kv.mon and fight.dist(u.x, u.y, v.x, v.y) <= pack_r then
							monsters = monsters + 1
							weight = weight + (v.threat or v.weight or 1)
						end
					end
					if monsters >= min_pack then
						local d = fight.dist(hx, hy, u.x, u.y)
						local sc = monsters * 1000 + weight * 10 - d
						if not best or sc > best.sc then
							best = {sc = sc, monsters = monsters, anchor = u, cx = u.x, cy = u.y}
						end
					end
				end
			end
		end

		-- 2) Attack pick for the monster-only case: sticky target, then the lowest-HP monster.
		local function pick_in(list)
			local keep, mon, mon_hp
			for _, v in ipairs(list) do
				local is_cur = (v.npc == self._target)
				local d = fight.dist(hx, hy, v.x, v.y)
				if Entity.IsAlive(v.npc) and not Entity.IsDormant(v.npc)
					and (d <= reach or (is_cur and d <= reach + 260)) then
					local ehp = Entity.GetHealth(v.npc) or math.huge
					if not fight.is_captain_or_above(v) then
						if not mon_hp or ehp < mon_hp then mon, mon_hp = v, ehp end
					end
					if is_cur then keep = v end
				end
			end
			return keep or mon
		end

		local pick
		if best and best.top then
			-- Bosses and captains are equal: hit the closest one in reach. If none is in reach,
			-- walk to the nearest top-tier target instead of trading with the monster crowd.
			local top, td
			for i = 1, #units do
				local v, kv = units[i], kind[i]
				if kv and (kv.boss or kv.cap)
					and Entity.IsAlive(v.npc) and not Entity.IsDormant(v.npc) then
					local d = fight.dist(hx, hy, v.x, v.y)
					if d <= reach and (not td or d < td) then top, td = v, d end
				end
			end
			-- Stick to the current target while it is still a valid top-tier unit in reach:
			-- two equally close bosses/captains would otherwise swap every swing and reset
			-- the wind-up on each swap. The extra window lets an already-issued attack
			-- order finish its chase instead of being replaced by a move order.
			if not top and self._target then
				for i = 1, #units do
					local v, kv = units[i], kind[i]
					if v.npc == self._target and kv and (kv.boss or kv.cap)
						and Entity.IsAlive(v.npc) and not Entity.IsDormant(v.npc)
						and fight.dist(hx, hy, v.x, v.y) <= reach + 260 then
						top = v
						break
					end
				end
			end
			pick = top
		elseif best then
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
			if reach_n >= 3 then pick = pick_in(group) end
		else
			pick = pick_in(units)
		end

		if pick then
			local same = (self._target == pick.npc)
			local idle = not NPC.IsAttacking(hero) and not NPC.IsRunning(hero)
			self._last_pos, self._last_move_at = hpos, t
			-- Re-order only when the target actually changed, or after a real idle pause.
			-- A short 0.12 s retry used to restart the wind-up when IsAttacking flickered
			-- false while the hero was still turning toward the target.
			if not same or (idle and t - (self._last_order or 0) > 0.5) then
				self._target, self._last_order = pick.npc, t
				self._swing_until = t + 0.42
				if api and api.attack then api.attack(pick.npc) end
			end
			return true
		end

		-- No targets inside the allied arena: hold near its centre instead of leaving it.
		-- If we are near the edge, drift back in so a moving fight cannot push us out.
		if arena and not best then
			local d = fight.dist(hx, hy, arena.x, arena.y)
			if d > arena_r - 130 then
				local ux, uy = arena.x - hx, arena.y - hy
				local l = math.sqrt(ux * ux + uy * uy)
				if l > 1 and api and api.move_to then
					local step = math.min(220, math.max(60, d - arena_r * 0.55))
					api.move_to(Vector(hx + ux / l * step, hy + uy / l * step, hpos.z), false)
				end
			elseif api and api.hold then
				api.hold()
			end
			self._target = nil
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
