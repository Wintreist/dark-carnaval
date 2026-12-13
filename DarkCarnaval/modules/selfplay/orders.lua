-- Unit orders and movement helpers (extracted from selfplay.lua).
-- Shared state comes from DCSP; module-private locals stay local.
return function(env, DCSP)

--#region Orders
local function hero_and_player()
	return Heroes.GetLocal(), Players.GetLocal()
end

-- Dark Carnival interact order (user-provided capture snippet).
-- Player.PrepareUnitOrders(player, 43, outpostEntity, Vector(0,0,0), nil,
--     Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_HERO_ONLY, hero, false, true, true, t)
-- The target must be the INTERACTABLE entity itself (outpost / chest), never a watch tower.
-- Returns true when the order was issued; callers fall back to ATTACK_TARGET on failure.
local function order_interact(target)
	local hero, player = hero_and_player()
	if not hero or not player or not target then return false end
	local t = DCSP.now()
	local cb = DCSP.ext.enabled()
	DCSP.run.last_move = nil
	DCSP.ext.last_cmd = nil
	local ok = pcall(function()
		Player.PrepareUnitOrders(player, 43, target, Vector(0, 0, 0), nil,
			Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_HERO_ONLY, hero, false, false, cb, true, DCSP.TAG)
	end)
	if not ok then return false end
	DCSP.run.interact_last = {t = t}
	local ok_nm, nm = pcall(NPC.GetUnitName, target)
	DCSP.log("order", 43, (ok_nm and nm) or "")
	return true
end


-- A walk from `from` toward `dest` cut short of the first telegraphed hazard the Dodger tracks
-- (boss claws and circles). nil: the hazard starts right in front of us, so don't walk at all.
---@param from Vector
---@param dest Vector
---@param short number? stop this much before dest anyway (attack range)
---@return Vector?
local function hazard_clip(from, dest, short)
	local danger = DCSP.shared.danger_at
	if not danger or DCSP.run.encounter == "bonus_tight_rope" then return dest end
	-- already inside one: getting out is the Dodger's call
	if danger(from.x, from.y) > 0 then return dest end
	local dx, dy = dest.x - from.x, dest.y - from.y
	local len = math.sqrt(dx * dx + dy * dy) - (short or 0)
	if len < 30 then return dest end
	local ux, uy = dx / (len + (short or 0)), dy / (len + (short or 0))
	local check = math.min(len, 700)
	local step = 50
	local d = step
	while d <= check do
		if danger(from.x + ux * d, from.y + uy * d) > 0 then
			local stop = d - 80
			if stop < 40 then return nil end
			return Vector(from.x + ux * stop, from.y + uy * stop, dest.z)
		end
		d = d + step
	end
	return dest
end

local function order(kind, target, pos, ability, skip_clip)
	local hero, player = hero_and_player()
	local t = DCSP.now()
	-- Repeated ATTACK_TARGET on the same target restarts the swing animation and the hero
	-- never lands a hit. Give the current attack animation point time to finish. A new
	-- target, an idle hero, or an intervening move/hold order is allowed immediately.
	if kind == DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET and target and hero then
		local last = DCSP.run.last_attack_order
		if last and last.target == target and DCSP.run.last_order_kind == DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET then
			local idle = not NPC.IsAttacking(hero) and not NPC.IsRunning(hero)
			if not idle then
				local anim, face = 0.35, 0.0
				local ok_a, a = pcall(NPC.GetAttackAnimPoint, hero)
				if ok_a and type(a) == "number" and a > 0 then anim = a end
				local ok_f, f = pcall(NPC.GetTimeToFace, hero, target)
				if ok_f and type(f) == "number" and f > 0 then face = math.min(f, 1.0) end
				-- The order may only be repeated after the current swing has actually released:
				-- turn time + attack point + a small beat. Re-issuing earlier restarts the wind-up.
				local release = face + anim + 0.17
				local interval = math.max(0.30, math.min(1.60, release))
				if t - last.t < interval then
					DCSP.run.next_order = t + 0.12
					return
				end
			end
		end
		DCSP.run.last_attack_order = {target = target, t = t}
	end
	local mode = DCSP.ext.mode()
	local cb = mode ~= 2
	local walk = kind == DCSP.ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION or kind == DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_MOVE
	local chase = kind == DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET and target
	-- skip_clip: "interact right-click" (outpost capture / unicycle & globe mount / chest channel) MUST stay
	-- an ATTACK_TARGET order — hazard_clip would otherwise rewrite it into a harmless MOVE_TO_POSITION!
	if mode ~= 0 and ((walk and pos) or chase) and not skip_clip then
		-- Only the hazard-clip branch needs the hero position / nearby-enemy probe: computing it
		-- for every order was a full enemy scan on each move order with ext.mode()==0.
		local from = Entity.GetAbsOrigin(hero)
		local pressed = #DCSP.fight.enemies(hero, from, 450) >= 2
		if not pressed then
			local dest = walk and pos or Entity.GetAbsOrigin(target)
			local clipped = hazard_clip(from, dest, chase and (NPC.GetAttackRange(hero) + 60) or nil)
			if not clipped then
				-- wait at the edge for it to land — but don't freeze tick after tick:
				-- try to slide perpendicular around the hazard first (user report: stand-AFK / 1s-walk stutters).
				if t >= (DCSP.run.hazard_slide or 0) then
					local ddx, ddy = dest.x - from.x, dest.y - from.y
					local dl = math.sqrt(ddx * ddx + ddy * ddy)
					if dl > 1 then
						local ux, uy = ddx / dl, ddy / dl
						for _, s in ipairs({1, -1}) do
							local px, py = from.x - uy * 170 * s, from.y + ux * 170 * s
							local ok_g = (not GridNav.IsTraversable) or GridNav.IsTraversable(Vector(px, py, from.z))
							if ok_g and (not DCSP.shared.danger_at or DCSP.shared.danger_at(px, py) <= 0) then
								Player.PrepareUnitOrders(player, DCSP.ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, Vector(px, py, from.z), nil, DCSP.ISSUER, hero, false, false, cb, true, DCSP.TAG)
								DCSP.run.hazard_slide = t + 1.0
								DCSP.run.next_order = t + 0.3
								DCSP.run.last_order_kind = DCSP.ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION
								DCSP.log("hazard edge, sliding aside")
								return
							end
						end
					end
				end
				if t >= (DCSP.run.hazard_hold or 0) then
					DCSP.run.hazard_hold = t + 0.5
					Player.PrepareUnitOrders(player, DCSP.ORDER.DOTA_UNIT_ORDER_HOLD_POSITION, nil, Vector(0, 0, 0), nil, DCSP.ISSUER, hero, false, false, cb, true, DCSP.TAG)
					DCSP.run.last_order_kind = DCSP.ORDER.DOTA_UNIT_ORDER_HOLD_POSITION
					DCSP.log("hazard ahead, holding")
				end
				DCSP.run.next_order = t + 0.15
				return
			end
			if walk and clipped ~= dest then pos = clipped end
			-- the target stands past a hazard: walk up to its edge instead of through
			if chase and clipped ~= dest then kind, target, pos = DCSP.ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, clipped end
		end
	end
	if cb and DCSP.ext.block_orders[kind] then
		DCSP.ext.sent_pending = true
		DCSP.ext.sent_confirmed = false
		DCSP.ext.sent_at = t
		DCSP.ext.sent_kind = kind
	else
		DCSP.ext.sent_pending = false
	end
	if kind == DCSP.ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION or kind == DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_MOVE then
		DCSP.ext.last_cmd = pos and {kind = kind, pos = Vector(pos.x, pos.y, pos.z or 0), t = t} or nil
	elseif kind == DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET and target then
		DCSP.ext.last_cmd = {kind = kind, target = target, t = t}
	else
		DCSP.ext.last_cmd = nil
	end
	Player.PrepareUnitOrders(player, kind, target, pos or Vector(0, 0, 0), ability, DCSP.ISSUER, hero, false, false, cb, true, DCSP.TAG)
	DCSP.run.last_order_kind = kind
	-- `target` can be a non-NPC entity (Ringmaster mystery box, thinker, physical drop):
	-- NPC.GetUnitName validates the class and throws — never let the debug log kill the order!
	local ok_nm, nm = pcall(function()
		if not target then return "" end
		if Entity.GetClassName and NPC.GetUnitName == nil then return Entity.GetClassName(target) or "" end
		local ok1, n1 = pcall(NPC.GetUnitName, target)
		if ok1 and type(n1) == "string" and n1 ~= "" then return n1 end
		local ok2, n2 = pcall(function() return Entity.GetClassName and Entity.GetClassName(target) or "entity" end)
		return (ok2 and n2) or "entity"
	end)
	local ok_ab, ab_n = pcall(function() return ability and Ability.GetName(ability) or "" end)
	DCSP.log("order", kind, (ok_nm and nm) or "", pos and string.format("%.0f,%.0f", pos.x, pos.y) or "", (ok_ab and ab_n) or "")
	DCSP.run.next_order = DCSP.now() + 0.15
	DCSP.run.last_order_t = DCSP.now()
end

-- only resent when the goal changes or the hero stopped, or it stutters
local function move_to(pos, attack_move)
	local hero = Heroes.GetLocal()
	-- During an open backstage rush we may WANT to be ordered into the trigger zone even at <40u;
	-- don't silently eat the order (the exit sometimes lives under the arch lip).
	-- 3D distance: a target directly above/below (ramp, ledge) must still get an order.
	if (Entity.GetAbsOrigin(hero) - pos):Length() < 40 and not DCSP.run.backstage_since then return end
	local last = DCSP.run.last_move
	local t = DCSP.now()
	attack_move = attack_move == true
	if last and last.pos and last.attack == attack_move and (last.pos - pos):Length2D() < 60 and t < last.until_t and NPC.IsRunning(hero) then return end
	order(attack_move and DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_MOVE or DCSP.ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, pos)
	DCSP.run.last_move = {pos = pos, attack = attack_move, until_t = t + 1.5}
	DCSP.shared.goal = {x = pos.x, y = pos.y, until_t = t + 2}
end

---@type fun(pos: Vector, goal: Vector): number
-- shared mutable: path_length -- defined with the pathing below

-- A goal that hasn't got closer in `patience` seconds (a shut gate, the far side of a fence)
-- counts as stalled; measures along the A* path when available so winding corridors don't false-fire.
local function stalled(pos, goal, patience)
	local p = DCSP.run.progress
	local d = DCSP.path_length and DCSP.path_length(pos, goal) or (pos - goal):Length2D()
	local t = DCSP.now()
	if not p or (p.goal - goal):Length2D() > 200 then
		p = {goal = goal, best = d, best_pos = pos, since = t, move_x = pos.x, move_y = pos.y, moved_at = t}
		DCSP.run.progress = p
	end
	if math.sqrt((pos.x - p.move_x) ^ 2 + (pos.y - p.move_y) ^ 2) > 100 then
		p.move_x, p.move_y, p.moved_at = pos.x, pos.y, t
	end
	if d < p.best - 100 then p.best, p.best_pos, p.since = d, pos, t end
	local still_walking = (t - p.moved_at) < 3.5 and (t - p.since) < (patience or 6) * 2.5
	return (not still_walking) and (t - p.since > (patience or 6)), p.best_pos, t - p.since
end

-- 3D progress watchdog: the hero can keep jittering while never getting closer
-- to the goal (zigzag rooms, a target above/below).
-- Thresholds: 5% of the best distance (min 35u) within 3.0s. 3% was too twitchy
-- for normal detours, and a raw "no movement for 5s" may never happen at all.
local function walk_3d_stuck(pos, goal, patience)
	local t = DCSP.now()
	local d = (pos - goal):Length()
	if d < 120 then
		DCSP.run.walk3d = nil
		return false
	end
	local w = DCSP.run.walk3d
	if not w or (w.goal - goal):Length() > 180 then
		DCSP.run.walk3d = {goal = goal, best = d, since = t}
		return false
	end
	if d <= w.best - math.max(w.best * 0.05, 35) then
		w.best, w.since = d, t
	end
	w.goal = goal
	return (t - w.since) >= (patience or 3.0)
end

-- Right-clicking an event NPC is a move-to-target order; the server opens the dialog on arrival.
---@type fun(goal: Vector, attack_move: boolean?)
-- shared mutable: walk_to -- defined with the pathing below

local function talk_to(npc)
	local last = DCSP.run.last_move
	local t = DCSP.now()
	-- far off: walk our own path, the game's route runs into fences. If that stalls (the
	-- shopkeeper is behind a counter, 400 can't be reached) let the game's right-click take over.
	local hero = Heroes.GetLocal()
	local pos, npos = Entity.GetAbsOrigin(hero), Entity.GetAbsOrigin(npc)
	if (npos - pos):Length2D() > 400 and t >= (DCSP.run.talk_direct_until or 0) then
		if stalled(pos, npos, 3) then
			DCSP.run.talk_direct_until, DCSP.run.progress = t + 8, nil
			DCSP.log("talk: own path stalled, letting the game walk there")
		else
			DCSP.walk_to(npos)
			return
		end
	end
	if last and last.npc == npc and t < last.until_t then return end
	order(DCSP.ORDER.DOTA_UNIT_ORDER_MOVE_TO_TARGET, npc)
	DCSP.run.last_move = {npc = npc, pos = Entity.GetAbsOrigin(npc), until_t = t + 2}
end
--#endregion

-- shared with the other Self-Play modules
DCSP.order_interact = order_interact
DCSP.order = order
DCSP.move_to = move_to
DCSP.stalled = stalled
DCSP.walk_3d_stuck = walk_3d_stuck
DCSP.talk_to = talk_to
end
