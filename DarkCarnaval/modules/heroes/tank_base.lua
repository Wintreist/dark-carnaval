-- Tank behavior base class. Inherits the generic hero behavior and raises the dive/aggression
-- parameters shared by Axe, Legion Commander, Timbersaw and Mars. Heroes override only what
-- differs (ability hooks, arena holds, extra conditions).
return function(env)
	local __require = env.require
	local fight = __require("assets.fight")
	local Base = __require("assets.hero_base")

	local TankBase = setmetatable({}, {__index = Base})
	TankBase.__index = TankBase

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

	---Generic tank attack step: dive into the densest pack, prioritize captains/heroes/bosses,
	---finish the lowest-HP target in reach, and back out below the dive HP.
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

		-- Never interrupt an attack wind-up: a fresh move/attack order restarts the swing and the
		-- hero visibly winds up and cancels forever. This is the attack clock the generic combat
		-- code already tracks from OnUnitAnimation.
		local run = DCSP and DCSP.run
		local anim = run and run.anim
		if type(anim) == "table" and type(anim.t) == "number"
			and t < anim.t + (anim.point or 0.3) + 0.03 then
			return true
		end

		-- Targets inside our attack range take precedence over running into a farther pack:
		-- moving away while a swing is pending is exactly how attacks get cancelled.
		-- The current target is sticky so a re-order goes only when the target changes or the
		-- hero actually stands idle with the order lost.
		local reach_cap, reach_cap_hp, reach_any, reach_any_hp, keep
		for _, u in ipairs(units) do
			if Entity.IsAlive(u.npc) and not Entity.IsDormant(u.npc) then
				local d = fight.dist(hx, hy, u.x, u.y)
				if d <= attack_range + 100 then
					local ehp = Entity.GetHealth(u.npc) or math.huge
					if fight.is_captain_or_above(u) then
						if not reach_cap_hp or ehp < reach_cap_hp then reach_cap, reach_cap_hp = u, ehp end
					else
						if not reach_any_hp or ehp < reach_any_hp then reach_any, reach_any_hp = u, ehp end
					end
					if u.npc == self._target then keep = u end
				end
			end
		end
		local pick = reach_cap or keep or reach_any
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

		-- Nothing in reach: dive into the densest pack. Captains/heroes/bosses get a strong
		-- priority bonus over ordinary creeps.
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
		if not best then
			self._target = nil
			return false
		end

		-- Yield to the shared pathing if the dive has not moved us for a while.
		self._target = nil
		self._last_move_at = self._last_move_at or t
		if self._last_pos and fight.dist(hpos.x, hpos.y, self._last_pos.x, self._last_pos.y) > 55 then
			self._last_move_at = t
		end
		self._last_pos = hpos
		if t - self._last_move_at > 2.5 then return false end
		if api and api.move_to then api.move_to(Vector(best.x, best.y, hpos.z), true) end
		return true
	end

	return TankBase
end
