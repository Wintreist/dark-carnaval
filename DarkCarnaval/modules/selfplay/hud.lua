-- HUD objectives, event callbacks and leveling (extracted from selfplay.lua).
-- Shared state comes from DCSP; module-private locals stay local.
return function(env, DCSP)
--#region Hud and events
-- FindChildTraverse walks the whole HUD. Cache both the root and misses: read_hud runs
-- at 10 Hz and a panel that does not exist yet used to trigger a full traversal every tick.
local hud_cache, hud_miss = {}, {}
local hud_root, hud_root_at = nil, 0
local function hud_root_panel()
	if hud_root and hud_root:IsValid() then return hud_root end
	local t = DCSP.now()
	if t < hud_root_at then return nil end
	hud_root_at = t + 1.0
	hud_root = Panorama.GetPanelByName("DotaHud", false) or nil
	return hud_root
end
local function hud_panel(id)
	local t = DCSP.now()
	local p = hud_cache[id]
	if p and p:IsValid() then return p end
	if p == false and t < (hud_miss[id] or 0) then return nil end
	local root = hud_root_panel()
	p = root and root:FindChildTraverse(id) or nil
	hud_cache[id] = p or false
	if not p then hud_miss[id] = t + 0.5 end
	return p
end

-- objective type -> done, straight from the stage list classes
local function read_hud()
	local was_airlock = DCSP.run.in_airlock
	local game_hud = hud_panel("DarkCarnivalGameHUD")
	DCSP.run.in_airlock = game_hud ~= nil and game_hud:HasClass("Airlock")
	DCSP.shared.in_airlock = DCSP.run.in_airlock
	if DCSP.run.in_airlock and not was_airlock then
		local hero = Heroes.GetLocal()
		DCSP.ext.clear_dodge()
		DCSP.run.talked, DCSP.run.visits, DCSP.run.talk_retries, DCSP.run.shop_finishes = {}, {}, {}, {}
		DCSP.run.talk_watch, DCSP.run.airlock_at, DCSP.run.backstage_since, DCSP.run.plate_direct_until = nil, DCSP.now(), nil, nil
		DCSP.run.talk_direct_until, DCSP.run.shop_closed, DCSP.run.walk_direct = nil, nil, nil
		DCSP.run.barrier_cache, DCSP.run.barrier_locked, DCSP.run.barrier_tgt, DCSP.run.in_vestibule, DCSP.run.exit_commit_until = nil, nil, nil, nil, nil
		DCSP.run.plate_unmet_since, DCSP.run.shop_click_at = nil, nil
		DCSP.run.wall_cells, DCSP.run.path, DCSP.run.last_move = nil, nil, nil
		DCSP.run.plate_try, DCSP.run.plate_spot, DCSP.run.plate_arrived = 0, nil, nil
		DCSP.run.backstage_open, DCSP.run.ten_left, DCSP.run.timed_stage = false, nil, nil
		DCSP.run.stage_teleported = false
		-- Drop stage exit markers, cached arch & temporary door walls so we never stick to the entrance curtain
		DCSP.run.airlock, DCSP.run.arrow, DCSP.run.exit_cache, DCSP.run.exit_last = nil, nil, nil, nil
		DCSP.run.exit_min_dist, DCSP.run.finale_commit_until = nil, nil
		DCSP.run.wall_cells, DCSP.run.wall_version = nil, (DCSP.run.wall_version or 0) + 1
		DCSP.run.path, DCSP.run.progress, DCSP.run.spot, DCSP.run.last_move = nil, nil, nil, nil
		DCSP.run.bad_airlocks, DCSP.run.entry_airlocks = {}, {}
		DCSP.run.bad_airlock_npcs, DCSP.run.cur_airlock_seen, DCSP.run.approach_watch, DCSP.run.explore_pt = {}, {npcs = {}, als = {}}, nil, nil
		DCSP.run.explore_steps, DCSP.run.plate_settled, DCSP.run.plate_recheck, DCSP.run.plate_ready_cnt = 0, nil, nil, 0
		DCSP.run.plate_lock_until = nil
		DCSP.run.nav_cache, DCSP.run.nav_cache_n, DCSP.run.path_ok_cache, DCSP.run.ent_cache, DCSP.run.walk_detour, DCSP.run.walk_osc = nil, 0, nil, nil, nil, nil
		DCSP.run.opened_chests, DCSP.run.chest_watch, DCSP.run.chest_loot_until = {}, nil, nil
		DCSP.run.pickup_watch, DCSP.run.pickup_skip_temp, DCSP.run.pickup_skip, DCSP.run.pickup_meta = nil, {}, {}, nil
		DCSP.run.airlock_entry = hero and Entity.GetAbsOrigin(hero) or nil
		DCSP.run.last_al_pos = DCSP.run.airlock_entry
		if DCSP.run.airlock_entry and DCSP.plates.mark_entry_airlock then
			DCSP.plates.mark_entry_airlock(DCSP.run.airlock_entry)
		end
		Config.WriteString("dc_shared", "shop_done", "")
	elseif DCSP.run.in_airlock and was_airlock then
		local hero = Heroes.GetLocal()
		if hero then
			local hpos = Entity.GetAbsOrigin(hero)
			-- Detect direct jump between two backstages (>1400u teleport without Airlock class toggling off)
			if DCSP.run.last_al_pos and (hpos - DCSP.run.last_al_pos):Length2D() > 1400 then
				if DCSP.plates.retire_airlock then DCSP.plates.retire_airlock() end
				DCSP.run.airlock_entry = hpos
				DCSP.run.bad_airlocks, DCSP.run.entry_airlocks, DCSP.run.bad_airlock_npcs = {}, {}, {}
				DCSP.run.cur_airlock_seen, DCSP.run.approach_watch, DCSP.run.explore_pt = {npcs = {}, als = {}}, nil, nil
		DCSP.run.explore_steps, DCSP.run.plate_settled, DCSP.run.plate_recheck, DCSP.run.plate_ready_cnt = 0, nil, nil, 0
				DCSP.run.plate_spot, DCSP.run.plate_arrived, DCSP.run.path = nil, nil, nil
			DCSP.run.nav_stick = nil
				DCSP.run.nav_cache, DCSP.run.nav_cache_n, DCSP.run.path_ok_cache, DCSP.run.ent_cache, DCSP.run.walk_detour, DCSP.run.walk_osc = nil, 0, nil, nil, nil, nil
				if DCSP.plates.mark_entry_airlock then DCSP.plates.mark_entry_airlock(hpos) end
			end
			DCSP.run.last_al_pos = hpos
			if DCSP.plates.track_airlock_entities then DCSP.plates.track_airlock_entities(hero) end
		end
	elseif was_airlock and not DCSP.run.in_airlock then
		-- Leaving backstage for the next stage: retire its NPCs/arch and clear all stage-exit state
		DCSP.run.barrier_cache, DCSP.run.barrier_locked, DCSP.run.barrier_tgt, DCSP.run.in_vestibule, DCSP.run.exit_commit_until = nil, nil, nil, nil, nil
		DCSP.run.exit_min_dist, DCSP.run.finale_commit_until = nil, nil
		DCSP.run.plate_unmet_since, DCSP.run.shop_click_at = nil, nil
		DCSP.run.wall_cells, DCSP.run.path, DCSP.run.last_move, DCSP.run.channel_wait = nil, nil, nil, nil
		if DCSP.plates.retire_airlock then DCSP.plates.retire_airlock() end
		local lh = Heroes.GetLocal()
		DCSP.run.stage_start_at = DCSP.now()
		DCSP.run.stage_start_pos = lh and Entity.GetAbsOrigin(lh) or DCSP.run.last_al_pos
		DCSP.run.stage_teleported = false
		-- Ready buttons in the airlock were pressed: after the gate opens, run into the new
		-- arena center instead of idling at the doorway (user report: stuck at the entrance).
		DCSP.run.plate_done_at, DCSP.run.arena_walk_next = DCSP.now(), nil
		DCSP.run.backstage_open, DCSP.run.backstage_event, DCSP.run.ten_left, DCSP.run.backstage_since, DCSP.run.timed_stage = false, false, nil, nil, nil
		DCSP.run.had_boss_obj, DCSP.run.had_survive_obj, DCSP.run.boss_killed, DCSP.run.boss_killed_at = false, false, false, nil
		DCSP.run.boss_room = false
		DCSP.run.gate_hold_since, DCSP.run.gate_leave, DCSP.run.leave_team_since, DCSP.run.leave_clear_since = nil, nil, nil, nil
		DCSP.run.gate_open_at = nil
		DCSP.run.gate_hold_until, DCSP.run.gate_exit_goal = nil, nil
		DCSP.shared.boss_killed = nil
		DCSP.shared.final_boss_killed = nil
		DCSP.run.last_boss_pos, DCSP.run.boss_center_pt = nil, nil
		DCSP.run.opened_chests, DCSP.run.chest_watch, DCSP.run.chest_loot_until = {}, nil, nil
		DCSP.run.pickup_watch, DCSP.run.pickup_skip_temp, DCSP.run.pickup_meta = nil, {}, nil
		DCSP.run.airlock, DCSP.run.arrow, DCSP.run.exit_cache, DCSP.run.exit_last = nil, nil, nil, nil
		DCSP.run.hold, DCSP.run.hold_override, DCSP.run.safe = nil, nil, nil
		DCSP.run.plate_try, DCSP.run.plate_spot, DCSP.run.plate_arrived, DCSP.run.plate_direct_until, DCSP.run.plate_lock_until = 0, nil, nil, nil, nil
		DCSP.run.wall_cells, DCSP.run.wall_version = nil, (DCSP.run.wall_version or 0) + 1
		DCSP.run.nav_cache, DCSP.run.nav_cache_n, DCSP.run.path_ok_cache, DCSP.run.walk_detour, DCSP.run.walk_direct = nil, 0, nil, nil, nil
		DCSP.run.ent_cache = nil
		DCSP.run.path, DCSP.run.progress, DCSP.run.spot, DCSP.run.last_move = nil, nil, nil, nil
		DCSP.run.airlock_entry, DCSP.run.entry_airlocks, DCSP.run.bad_airlocks = nil, {}, {}
		DCSP.run.bad_airlock_npcs, DCSP.run.cur_airlock_seen, DCSP.run.approach_watch, DCSP.run.explore_pt, DCSP.run.last_al_pos = {}, {npcs = {}, als = {}}, nil, nil, nil
		DCSP.run.explore_steps, DCSP.run.plate_settled, DCSP.run.plate_recheck, DCSP.run.plate_ready_cnt = 0, nil, nil, 0
		DCSP.run.plate_avoid, DCSP.run.plate_entered_at, DCSP.run.plate_overlap_since = nil, nil, nil
		DCSP.run.escort_vip, DCSP.run.escort_since, DCSP.run.escort_rocks, DCSP.run.escort_watch, DCSP.run.escort_roam, DCSP.run.escort_waiting = nil, nil, nil, nil, nil, nil
		if DCSP.run.side_reset then DCSP.run.side_reset() end
		if DCSP.run.sready_reset then DCSP.run.sready_reset(DCSP.run.encounter or "") end
		if DCSP.plates.get_scene_lists then DCSP.plates.get_scene_lists(true) end
	end
	-- Also detect instant room-to-room teleports (>950u jump, e.g. entering a minigame or boss arena)
	-- so stale backstage pads/props/paths behind walls are purged immediately!
	do
		local lh_tp = Heroes.GetLocal()
		if lh_tp and Entity.IsAlive(lh_tp) then
			local hp_tp = Entity.GetAbsOrigin(lh_tp)
			if DCSP.run.last_hero_pos and (hp_tp - DCSP.run.last_hero_pos):Length2D() > 950 then
				if not DCSP.run.in_airlock then
					local prev_pos = Vector(DCSP.run.last_hero_pos.x, DCSP.run.last_hero_pos.y, DCSP.run.last_hero_pos.z or 0)
					DCSP.run.prev_room_pos = prev_pos
					if DCSP.plates.retire_airlock then DCSP.plates.retire_airlock(prev_pos) end
					DCSP.run.stage_start_pos = hp_tp
					DCSP.run.stage_start_at = DCSP.now()
					DCSP.run.stage_teleported = true
					DCSP.run.plate_spot, DCSP.run.plate_arrived, DCSP.run.plate_avoid, DCSP.run.plate_lock_until = nil, nil, nil, nil
					DCSP.run.airlock, DCSP.run.path, DCSP.run.progress, DCSP.run.walk_detour, DCSP.run.walk_direct = nil, nil, nil, nil, nil
					DCSP.run.nav_cache, DCSP.run.nav_cache_n, DCSP.run.path_ok_cache, DCSP.run.ent_cache = nil, 0, nil, nil
					DCSP.run.boss_center_pt, DCSP.run.pickup_watch, DCSP.run.pickup_meta = nil, nil, nil
					if DCSP.run.side_reset then DCSP.run.side_reset() end
					if DCSP.run.sready_reset then DCSP.run.sready_reset(DCSP.run.encounter or "") end
					if DCSP.plates.get_scene_lists then DCSP.plates.get_scene_lists(true) end
				end
			end
			DCSP.run.last_hero_pos = hp_tp
		end
	end
	local prev_enc = DCSP.run.encounter or ""
	DCSP.run.encounter = ""
	for _, class in ipairs(game_hud and game_hud:GetClassList() or {}) do
		if class:find("^combat_") or class:find("^bonus_") or class:find("^sideshow_") or class:find("^minigame_") then
			DCSP.run.encounter = class
		end
	end
	DCSP.shared.run_stage = DCSP.run.encounter
	if DCSP.run.encounter ~= prev_enc then
		DCSP.run._plate_obj_prev = nil
		DCSP.run.plate_avoid, DCSP.run.plate_entered_at, DCSP.run.plate_overlap_since, DCSP.run.plate_lock_until = nil, nil, nil, nil
		DCSP.run.nav_cache, DCSP.run.nav_cache_n, DCSP.run.path_ok_cache, DCSP.run.ent_cache = nil, 0, nil, nil
		DCSP.run.boss_center_pt, DCSP.run.last_boss_pos, DCSP.run.pickup_watch, DCSP.run.brawl_state, DCSP.run.brawl_done, DCSP.run.last_ping = nil, nil, nil, nil, false, nil
		local entering_bonus = DCSP.run.encounter:find("^bonus_") or DCSP.run.encounter:find("^sideshow_") or DCSP.run.encounter:find("^minigame_")
		local leaving_bonus = prev_enc:find("^bonus_") or prev_enc:find("^sideshow_") or prev_enc:find("^minigame_")
		if (entering_bonus or leaving_bonus) and DCSP.run.side_reset then
			DCSP.run.side_reset()
		end
		if entering_bonus then
			if DCSP.plates.retire_airlock and DCSP.run.prev_room_pos then DCSP.plates.retire_airlock(DCSP.run.prev_room_pos) end
			if DCSP.run.sready_reset then DCSP.run.sready_reset(DCSP.run.encounter) end
			if DCSP.plates.clear_nav_cache then DCSP.plates.clear_nav_cache() elseif DCSP.plates.get_scene_lists then DCSP.plates.get_scene_lists(true) end
			local lh_b = Heroes.GetLocal()
			if lh_b then DCSP.run.stage_start_pos = Entity.GetAbsOrigin(lh_b) end
			DCSP.run.stage_start_at = DCSP.now()
			DCSP.log("encounter bonus enter", DCSP.run.encounter)
		end
	end
	-- Keep fight.brawl OFF during Big Top Brawl pre-start (while standing on the 4 corner start buttons!)
	-- and OFF once the round ends (run.brawl_done / run.backstage_open).
	DCSP.fight.brawl = DCSP.run.encounter == "bonus_player_battle" and not DCSP.run.brawl_done
		and (DCSP.run.brawl_state ~= nil and DCSP.run.brawl_state.started == true and not DCSP.run.brawl_state.done)
		and not DCSP.run.backstage_open
	local t_hud = os.clock()
	if DCSP.run.in_airlock ~= was_airlock or DCSP.run.encounter ~= prev_enc or t_hud >= (DCSP.run._obj_hud_next or 0) then
		DCSP.run._obj_hud_next = t_hud + 0.25
		local list = hud_panel("StageObjectiveList")
		local out = {}
		if list then
			for i = 0, list:GetChildCount() - 1 do
				local entry = list:GetChild(i)
				if entry and entry:IsVisible() then
					for _, class in ipairs(entry:GetClassList() or {}) do
						local kind = class:match("^DarkCarnival_StageObjective_(%w+)$")
						if kind then
							-- Multiple rows of the same kind (e.g. 2 event NPCs in one airlock):
							-- only Complete when ALL visible entries of that kind are complete.
							-- NOTE: explicit if/else (never Lua `and done or ...`, which turns `false` into `nil`!).
							local done = entry:HasClass("Complete")
							if out[kind] == nil then
								out[kind] = done
							else
								out[kind] = out[kind] and done
							end
						end
					end
				end
			end
		end
		DCSP.run.objectives = out
		DCSP.shared.cur_objectives = out
	end
	local out = DCSP.run.objectives or {}
	-- Last pre-round start pad just completed (arena or airlock ready plate): remember it so
	-- the bot runs into the next room's center instead of idling on the last button.
	local prev_plate_obj = DCSP.run._plate_obj_prev
	if out.StandOnPressurePlate == true and prev_plate_obj == false then
		DCSP.run.plate_done_at = DCSP.now()
		DCSP.run.arena_walk_next = nil
	end
	DCSP.run._plate_obj_prev = out.StandOnPressurePlate
	if out.Survive ~= nil or out.DefeatBoss ~= nil then DCSP.run.timed_stage = true end
	if out.DefeatBoss == false then DCSP.run.had_boss_obj = true end
	if out.Survive == false then DCSP.run.had_survive_obj = true end
	if out.DefeatBoss == true then
		if not DCSP.run.boss_killed then DCSP.run.boss_killed_at = DCSP.now() end
		DCSP.run.boss_killed = true
		DCSP.shared.boss_killed = true
		local enc_bk = (DCSP.run.encounter or ""):lower()
		if enc_bk:find("cogliacci", 1, true) or enc_bk:find("ringmaster", 1, true) or enc_bk:find("finale", 1, true) or enc_bk:find("combat_15", 1, true) then
			DCSP.shared.final_boss_killed = true
		end
		DCSP.run.backstage_open = true
	elseif DCSP.run.had_boss_obj and out.DefeatBoss == nil and out.Survive == nil and out.GetBackstage == false then
		-- Boss objective row was replaced by GetBackstage after boss kill: gate is OPEN!
		if not DCSP.run.boss_killed then DCSP.run.boss_killed_at = DCSP.now() end
		DCSP.run.boss_killed = true
		DCSP.run.backstage_open = true
	elseif DCSP.run.had_survive_obj and out.Survive == nil and out.DefeatBoss == nil and out.GetBackstage == false then
		DCSP.run.backstage_open = true
	end
	-- Guard against a stale/false backstage_open carried into an active Survive or DefeatBoss round.
	-- NEVER clear it once ui_notification=2 / airlock arrow fired in THIS round or DefeatBoss turned true/nil.
	if out.Survive == false and out.DefeatBoss == nil and DCSP.run.backstage_open and not DCSP.run.backstage_event and not DCSP.run.arrow then
		local gm = DCSP.run.gamemode
		local tl = (gm and Entities.Contains(gm)) and Entity.GetField(gm, "m_nPhaseTimeLeft") or nil
		if type(tl) == "number" and tl > 3 then
			DCSP.run.backstage_open = false
		end
	end
	if out.DefeatBoss == false and (DCSP.run.backstage_open or DCSP.run.boss_killed) and not DCSP.run.backstage_event and not DCSP.run.arrow then
		DCSP.run.backstage_open, DCSP.run.boss_killed, DCSP.run.backstage_since = false, false, nil
	end
end

-- The way backstage is open: always on stages without a clock (once HUD objectives load),
-- on timed ones once the clock runs out (ui_notification=2 / Survive Complete), the boss drops
-- (DefeatBoss Complete / replaced by GetBackstage / run.boss_killed), or the server shows the airlock arrow.
-- Note: GetBackstage==false can be displayed from the very start of a timed round while the gate is SHUT!
local function backstage_open()
	if DCSP.run.backstage_open or DCSP.run.boss_killed or DCSP.run.objectives.Survive == true or DCSP.run.objectives.DefeatBoss == true then return true end
	if DCSP.run.arrow and not (DCSP.run.objectives.Survive == false) then return true end
	if DCSP.run.objectives.StandOnPressurePlate == false then return false end
	local enc = (DCSP.run.encounter or ""):lower()
	local is_bonus = enc:find("^bonus_") ~= nil or enc:find("^sideshow_") ~= nil or enc:find("^minigame_") ~= nil
	if is_bonus then
		if DCSP.run.objectives.GetBackstage == false and (DCSP.now() - (DCSP.run.stage_start_at or 0)) >= 4.0 then
			return true
		end
		return false
	end
	if DCSP.run.timed_stage then return false end
	if next(DCSP.run.objectives) == nil then return false end
	return true
end

-- outstanding objective of this type (present and not complete)
local function wants(kind)
	return DCSP.run.objectives[kind] == false
end

local function on_event(name, data)
	local hero = Heroes.GetLocal()
	local lp = Players and Players.GetLocal and Players.GetLocal() or nil
	local my_pid = lp and Player and Player.GetPlayerID and Player.GetPlayerID(lp) or nil
	local pid_ok = my_pid == nil or (data.player_id == nil or data.player_id == my_pid)
	local mine = hero and pid_ok and (data.entindex_hero == nil or data.entindex_hero == Entity.GetIndex(hero))
	DCSP.log("event", name, data.notification_type or data.event_npc_name or "")
	if name == "dark_carnival_show_airlock_arrow" then
		local ax, ay, az = tonumber(data.x) or 0, tonumber(data.y) or 0, tonumber(data.z) or 0
		-- Ignore a junk/zero-coordinate arrow event (it poisoned nav goals with (0, ~50) move orders)
		if math.abs(ax) + math.abs(ay) <= 64 then
			DCSP.log("show_airlock_arrow ignored: junk coordinates", string.format("%.0f,%.0f", ax, ay))
		else
			DCSP.run.arrow = Vector(ax, ay, az)
			DCSP.run.exit_last = DCSP.run.arrow
			-- On boss stages (or once Survive isn't counting down), the airlock arrow only appears when the exit unlocks
			if DCSP.run.had_boss_obj or DCSP.run.objectives.DefeatBoss ~= nil or DCSP.run.objectives.Survive ~= false then
				DCSP.run.backstage_open = true
				DCSP.run.backstage_event = true
				-- The arrow proves the EXIT is open, not that the boss died: a timed Survive
				-- finale opens it while a boss can still be alive. boss_killed is set by
				-- read_hud on DefeatBoss completion / the objective row disappearing instead.
				if DCSP.plates.clear_nav_cache then DCSP.plates.clear_nav_cache() end
			end
		end
	elseif name == "dark_carnival_hide_airlock_arrow" then
		-- When the exit arrow hides while we are right at/past the open door, lock vestibule state so we never snap back to exit_goal
		if hero and DCSP.run.backstage_open and DCSP.run.arrow then
			local hp_a = Entity.GetAbsOrigin(hero)
			local d_arch = (hp_a - DCSP.run.arrow):Length2D()
			-- Only when ACTUALLY through the arch: <=145u, or <=460u but already deeper than the arch
			-- (farther from the stage entry). The arrow often hides while we're still ~400u OUTSIDE
			-- (ally entered first) -> false vestibule made the bot pace via step_to_barrier at the gate.
			local past_arch = DCSP.run.stage_start_pos ~= nil
				and (hp_a - DCSP.run.stage_start_pos):Length2D() > (DCSP.run.arrow - DCSP.run.stage_start_pos):Length2D() + 60
			if d_arch <= 145 or (d_arch <= 460 and past_arch) then DCSP.run.in_vestibule = true end
		end
		DCSP.run.arrow = nil
	elseif name == "dark_carnival_ping" then
		local px, py, pz = tonumber(data.x or data.pos_x), tonumber(data.y or data.pos_y), tonumber(data.z or data.pos_z) or 0
		if px and py and (px ~= 0 or py ~= 0) then
			DCSP.run.last_ping = {pos = Vector(px, py, pz), at = DCSP.now()}
		end
	elseif name == "dark_carnival_show_direction_hint" then
		DCSP.run.hints[data.hint_id or 0] = {pos = Vector(data.x or 0, data.y or 0, data.z or 0), entindex = data.entindex}
	elseif name == "dark_carnival_hide_direction_hint" then
		DCSP.run.hints[data.hint_id or 0] = nil
	elseif name == "interact_event_npc" and mine then
		local idx = data.entindex_event_npc or -1
		local npc_name = data.event_npc_name or ""
		if npc_name == DCSP.SHOPKEEPER then
			-- Teammates' shop events broadcast without entindex_hero/player_id:
			-- if ShopIsOpen isn't actually visible on OUR screen, ONLY accept when WE clicked the shopkeeper recently,
			-- haven't already finished shopping here, and aren't parked on a ready pressure plate!
			local ui_root = hud_panel("CustomUIRoot")
			local ok_so, shop_vis = false, false
			if ui_root then ok_so, shop_vis = pcall(ui_root.HasClass, ui_root, "ShopIsOpen") end
			if not (ok_so and shop_vis) then
				local on_plate_now = hero and NPC.HasModifier(hero, DCSP.PLATE)
				local already_done = DCSP.run.shop_finishes and (DCSP.run.shop_finishes[idx] or 0) > 0
				local recent_click = (DCSP.now() - (DCSP.run.shop_click_at or -99)) <= 3.8
				local near_shop = false
				if hero and recent_click and not on_plate_now and not already_done then
					local hpos = Entity.GetAbsOrigin(hero)
					for _, u in ipairs(DCSP.fight.world()) do
						if (idx > 0 and Entity.GetIndex(u) == idx) or NPC.GetUnitName(u) == DCSP.SHOPKEEPER then
							if (Entity.GetAbsOrigin(u) - hpos):Length2D() <= 460 then near_shop = true break end
						end
					end
				end
				if not near_shop then return end
			end
			DCSP.shared.shop_entindex = idx
			Config.WriteString("dc_shared", "shop_done", "")
		end
		DCSP.run.talk_watch = nil
		DCSP.run.dialog = {npc = npc_name, entindex = idx, opened = DCSP.now(), visit = (DCSP.run.visits[idx] or 0) + 1}
		DCSP.run.visits[idx] = DCSP.run.dialog.visit
	elseif name == "interact_event_npc_response" and mine then
		local is_dismiss = (data.dismiss or 0) == 1 or (data.event_npc_response or 0) == 0
		if is_dismiss then
			if DCSP.run.dialog and DCSP.run.dialog.npc == DCSP.SHOPKEEPER then
				-- Never let a teammate's shop close event abort OUR open shop while ShopIsOpen is still visible!
				local ui_root = hud_panel("CustomUIRoot")
				local ok_so, shop_vis = false, false
				if ui_root then ok_so, shop_vis = pcall(ui_root.HasClass, ui_root, "ShopIsOpen") end
				if ok_so and shop_vis then return end
				DCSP.shared.shop_entindex = nil
			end
			DCSP.run.dialog = nil
			DCSP.run.last_dialog_end = DCSP.now()
		elseif DCSP.run.dialog and DCSP.run.dialog.npc ~= DCSP.SHOPKEEPER and DCSP.run.dialog.picked then
			-- Server acknowledged our non-shop option pick without dismiss=1: release after a brief 0.28s grace
			-- (multi-step dialogs send a fresh interact_event_npc if they stay open).
			DCSP.run.dialog.picked = math.min(DCSP.run.dialog.picked, DCSP.now() - 0.45)
		end
	elseif name == "dark_carnival_respawn_used" then
		-- the server took our revive spot; only mark done when it matches our hero (teammates' revives fire it too!)
		local explicit_other = hero and data.entindex_hero ~= nil and data.entindex_hero ~= Entity.GetIndex(hero)
		if not explicit_other and DCSP.run.revive_cast then
			DCSP.run.revive_cast = "done"
			DCSP.run.revive_done_at = DCSP.now()
		end
	elseif name == "ui_notification" and data.notification_type == 1 then
		DCSP.run.ten_left = DCSP.now()
	elseif name == "ui_notification" and data.notification_type == 2 then
		DCSP.run.backstage_open = true
		DCSP.run.backstage_event = true
		DCSP.fight.brawl = false
		if DCSP.run.encounter == "bonus_player_battle" or DCSP.run.brawl_state then
			DCSP.run.brawl_done = true
			if DCSP.run.brawl_state then DCSP.run.brawl_state.done = true end
		end
		DCSP.run.barrier_cache, DCSP.run.barrier_locked, DCSP.run.barrier_tgt, DCSP.run.in_vestibule = nil, nil, nil, nil
		if DCSP.plates.clear_nav_cache then DCSP.plates.clear_nav_cache() else DCSP.run.wall_cells, DCSP.run.path, DCSP.run.last_move = nil, nil, nil end
		DCSP.run.last_move = nil
		if DCSP.run.had_boss_obj or DCSP.run.objectives.DefeatBoss ~= nil then
			if not DCSP.run.boss_killed then DCSP.run.boss_killed_at = DCSP.now() end
			DCSP.run.boss_killed = true
			DCSP.shared.boss_killed = true
			DCSP.ACH.commit_pending_souvenirs()
		end
	elseif name == "ui_notification" and data.notification_type == 0 then
		-- Retire previous backstage arch/NPCs before forgetting them so we never backtrack
		local prev_exit = DCSP.run.exit_last or DCSP.run.exit_cache or DCSP.run.last_al_pos or (hero and Entity.GetAbsOrigin(hero) or nil)
		if prev_exit then DCSP.run.prev_room_pos = Vector(prev_exit.x, prev_exit.y, prev_exit.z or 0) end
		if DCSP.plates.retire_airlock then DCSP.plates.retire_airlock() end
		DCSP.run.backstage_open, DCSP.run.backstage_event, DCSP.run.ten_left, DCSP.run.exit_cache, DCSP.run.walls, DCSP.run.stuck_dirs, DCSP.run.ground = false, false, nil, nil, nil, nil, nil
		DCSP.run.barrier_cache, DCSP.run.barrier_locked, DCSP.run.barrier_tgt, DCSP.run.in_vestibule, DCSP.run.exit_commit_until, DCSP.run.wall_cells, DCSP.run.path = nil, nil, nil, nil, nil, nil, nil
		DCSP.run.chest_stick = nil
		DCSP.run.nav_stick = nil
	DCSP.run.plate_unmet_since = nil
		DCSP.run.had_boss_obj, DCSP.run.had_survive_obj, DCSP.run.boss_killed, DCSP.run.boss_killed_at = false, false, false, nil
		DCSP.run.boss_room = false
		DCSP.run.gate_hold_since, DCSP.run.gate_leave, DCSP.run.leave_team_since, DCSP.run.leave_clear_since = nil, nil, nil, nil
		DCSP.run.gate_open_at = nil
		DCSP.run.gate_hold_until, DCSP.run.gate_exit_goal = nil, nil
		DCSP.shared.boss_killed = nil
		DCSP.shared.final_boss_killed = nil
		local in_brawl_n0 = (DCSP.run.encounter == "bonus_player_battle")
		if in_brawl_n0 and DCSP.run.brawl_state then
			if DCSP.run.brawl_state.done or DCSP.run.brawl_done then
				DCSP.run.brawl_done = true
				DCSP.run.brawl_state.done = true
				DCSP.fight.brawl = false
			elseif DCSP.run.brawl_state.started then
				DCSP.fight.brawl = true
			elseif (DCSP.run.brawl_state.max_ready or 0) >= 2
				or (DCSP.run.brawl_state.saw_ready and (DCSP.now() - (DCSP.run.brawl_state.entered or DCSP.now())) >= 4.0) then
				DCSP.run.brawl_state.started = true
				DCSP.run.brawl_state.started_at = DCSP.now()
				DCSP.fight.brawl = true
				DCSP.log("brawl: FIGHT started (ui_notification 0)")
			else
				-- Stage-entry curtain open before heroes stepped onto start buttons: stay in pre-start!
				DCSP.fight.brawl = false
			end
		elseif not in_brawl_n0 then
			DCSP.run.brawl_state, DCSP.run.brawl_done, DCSP.run.last_ping = nil, false, nil
		end
		DCSP.run.last_boss_pos, DCSP.run.boss_center_pt = nil, nil
		DCSP.run.opened_chests, DCSP.run.chest_watch, DCSP.run.chest_loot_until, DCSP.run.channel_wait = {}, nil, nil, nil
		DCSP.run.pickup_watch, DCSP.run.pickup_skip_temp, DCSP.run.pickup_meta = nil, {}, nil
		DCSP.run.stage_start_at = DCSP.now()
		DCSP.run.stage_start_pos = hero and Entity.GetAbsOrigin(hero) or DCSP.run.stage_start_pos
		if DCSP.run.stage_start_pos and DCSP.plates.is_old_point and DCSP.plates.is_old_point(DCSP.run.stage_start_pos, 650) then
			DCSP.run.stage_teleported = false
		end
		DCSP.run.mbox_picking = false
		DCSP.shared.mbox_pick_phase = nil
		DCSP.run.exit_last = nil
		DCSP.run.wall_cells, DCSP.run.wall_version, DCSP.run.path, DCSP.run.progress, DCSP.run.hold_override = nil, (DCSP.run.wall_version or 0) + 1, nil, nil, nil
		DCSP.run.nav_cache, DCSP.run.nav_cache_n, DCSP.run.path_ok_cache, DCSP.run.walk_detour, DCSP.run.ent_cache = nil, 0, nil, nil, nil
		DCSP.run.safe, DCSP.run.hold, DCSP.run.goal_stuck, DCSP.run.wall_reset_at = nil, nil, nil, nil
		-- a stage started: forget the airlock
		DCSP.run.talked, DCSP.run.visits, DCSP.run.talk_retries, DCSP.run.talk_watch, DCSP.run.shop_finishes = {}, {}, {}, nil, {}
		DCSP.run.plate_try, DCSP.run.plate_spot, DCSP.run.airlock, DCSP.run.plate_arrived, DCSP.run.airlock_at, DCSP.run.last_dialog_end, DCSP.run.plate_lock_until = 0, nil, nil, nil, nil, nil, nil
		DCSP.run.airlock_entry, DCSP.run.entry_airlocks, DCSP.run.bad_airlocks = nil, {}, {}
		DCSP.run.backstage_since, DCSP.run.plate_direct_until, DCSP.run.talk_direct_until, DCSP.run.shop_closed, DCSP.run.walk_direct = nil, nil, nil, nil, nil
		Config.WriteString("dc_shared", "shop_done", "")
		DCSP.run.hints = {}
		DCSP.run.boss_samples, DCSP.run.boss_hopeless, DCSP.run.survive_boss, DCSP.run.timed_stage, DCSP.run.arrow = nil, nil, nil, nil, nil
		DCSP.run.rope_fresh = true
		DCSP.run.escort_vip, DCSP.run.escort_since, DCSP.run.escort_rocks, DCSP.run.escort_watch, DCSP.run.escort_roam, DCSP.run.escort_waiting, DCSP.run.next_channel_click = nil, nil, nil, nil, nil, nil, nil
		if not (in_brawl_n0 and (DCSP.run.brawl_done or (DCSP.run.brawl_state and (DCSP.run.brawl_state.started or DCSP.run.brawl_state.done)))) then
			if DCSP.run.side_reset then DCSP.run.side_reset() end
			if DCSP.run.sready_reset then DCSP.run.sready_reset(DCSP.run.encounter or "") end
		end
		if DCSP.plates.clear_nav_cache then DCSP.plates.clear_nav_cache() elseif DCSP.plates.get_scene_lists then DCSP.plates.get_scene_lists(true) end
	elseif name == "ui_notification" and data.notification_type == 18 then
		-- Mystery Box shuffle/preview round started: lock out premature pick clicks until notification 7
		DCSP.run.mbox_picking = false
		DCSP.shared.mbox_pick_phase = nil
		if DCSP.run.mbox_on_notif then DCSP.run.mbox_on_notif(18) end
	elseif name == "ui_notification" and data.notification_type == 7 then
		-- Mystery Box picking timer started (45s) — safe to walk up and open best closed boxes
		DCSP.run.mbox_picking = true
		DCSP.shared.mbox_pick_phase = DCSP.now()
		if DCSP.run.mbox_on_notif then DCSP.run.mbox_on_notif(7) end
	elseif name == "ui_notification" and data.notification_type == 15 and hero then
		-- an optional objective started: log its units (some names are still guesses)
		DCSP.run.survey_optional_at = DCSP.now() + 2
	elseif name == "ui_notification" and (data.notification_type == 16 or data.notification_type == 21 or data.notification_type == 22) then
		-- 16 ~ elite NPC/gift toast (elite_name_index/elite_surname_index); 21/22 ~ round start/open.
		-- Never mapped to a panel — log the payload so the next log names it.
		local kv = {}
		for k, v in pairs(data) do kv[#kv + 1] = tostring(k) .. "=" .. tostring(v) end
		DCSP.log("notif", data.notification_type, table.concat(kv, " "))
	end
end

-- the objective's own units, once, a moment after it starts
local function survey_optional(hero)
	if not (DCSP.run.survey_optional_at and DCSP.now() >= DCSP.run.survey_optional_at) then return end
	DCSP.run.survey_optional_at = nil
	if not DCSP.ui.debug:Get() then return end
	local team = Entity.GetTeamNum(hero)
	local seen = {}
	for _, npc in ipairs(DCSP.fight.world()) do
		local name = NPC.GetUnitName(npc) or ""
		local objective_like = name:find("vip") or name:find("prison") or name:find("outpost") or name:find("crystal")
			or name:find("button") or name:find("capture") or name:find("retrieval") or name:find("escort")
		if name:find("dark_carnival", 1, true) and not name:find("funhouse_event_npc", 1, true)
			and (Entity.GetTeamNum(npc) == team or Entity.GetTeamNum(npc) == 4 or objective_like) then
			local m = NPC.GetModifierByIndex(npc, 0)
			local key = name .. "/" .. (m and Modifier.GetName(m) or "")
			seen[key] = (seen[key] or 0) + 1
		end
	end
	local parts = {}
	for k, n in pairs(seen) do parts[#parts + 1] = n .. "x " .. k end
	table.sort(parts)
	DCSP.log("optional units", table.concat(parts, ", "))
end

-- the hero's attack animations drive the fight loop's attack clock
function DCSP.selfplay.OnUnitAnimation(data)
	if not DCSP.run.on or not data or not data.unit then return end
	local hidx = DCSP.run._hero_idx
	if not hidx or Entity.GetIndex(data.unit) ~= hidx then return end
	local seq = string.lower(data.sequenceName or "")
	if seq:find("attack", 1, true) then
		local rate = (data.playbackRate and data.playbackRate > 0) and data.playbackRate or 1
		DCSP.run.anim = {t = DCSP.now(), point = (data.castpoint or 0.3) / rate}
		DCSP.run.attacks = (DCSP.run.attacks or 0) + 1
	end
end

-- Debug ledger of what hurts us, by attacker and spell; printed with the beat and reset there.
function DCSP.selfplay.OnEntityHurt(data)
	if not DCSP.run._ui_debug or not data or not data.target or not data.damage then return end
	local hidx = DCSP.run._hero_idx
	if not hidx or Entity.GetIndex(data.target) ~= hidx then return end
	local src = data.source and Entity.IsNPC(data.source) and NPC.GetUnitName(data.source) or "?"
	src = src:gsub("^npc_dota_", ""):gsub("^dark_carnival_", "")
	local key = data.ability and (src .. "/" .. Ability.GetName(data.ability):gsub("^dark_carnival_", "")) or src
	DCSP.run.hurt = DCSP.run.hurt or {}
	DCSP.run.hurt[key] = (DCSP.run.hurt[key] or 0) + data.damage
end

function DCSP.selfplay.OnPostReceivedNetMessage(msg)
	if not msg then return end
	if msg.message_id == 466 then
		local kind = DCSP.net.parse_chat_event(msg)
		if kind ~= nil then DCSP.ext.on_chat_event(kind) end
		return
	end
	if msg.message_id ~= 148 or not DCSP.in_mode() then return end
	local name, data = DCSP.net.parse(msg)
	if name then on_event(name, data or {}) end
end

function DCSP.selfplay.OnChatEvent(data)
	if data and data.type ~= nil then DCSP.ext.on_chat_event(data.type) end
end
--#endregion

--#region Leveling
local function hero_key(hero)
	return NPC.GetUnitName(hero):gsub("^npc_dota_hero_", "")
end

-- Follows live dc-build-brain winning skill_order first; falls back to HERO_PLAN.abilities when offline or exhausted.
local function next_skill(hero)
	local t = DCSP.now()
	local h_lvl = NPC.GetCurrentLevel(hero)
	local npc_name = NPC.GetUnitName(hero)
	local hkey = hero_key(hero)
	-- Largo's trainable skills are cast by fight.largo_step (only skipped by the generic caster),
	-- so NEVER block leveling Frogstomp / Croak of Genius / Catchy Lick / Amphibian Rhapsody!
	local is_invoker = hkey == "invoker"
	-- Invoker's orbs and Invoke are OUR play tools: they must be leveled even though the
	-- generic caster never presses them (they are in SKIP for cast purposes only).
	-- Invoked spells are NOT trainable by hand at all: never spend a point on them.
	local INVOKED_SPELLS = {
		invoker_sun_strike = true, invoker_cataclysm = true, invoker_chaos_meteor = true,
		invoker_emp = true, invoker_tornado = true, invoker_deafening_blast = true,
		invoker_cold_snap = true, invoker_forge_spirit = true, invoker_alacrity = true,
		invoker_ghost_walk = true, invoker_ice_wall = true,
	}
	local function invoke_locked(nm)
		if not is_invoker or not nm then return false end
		local ln = nm:lower()
		if ln:find("_dc$") then ln = ln:gsub("_dc$", "") end
		if INVOKED_SPELLS[ln] then return true end
		return false
	end
	local function train_skipped(nm)
		if not nm or nm == "" then return false end
		local ln = nm:lower()
		if ln:find("largo", 1, true) and (ln:find("frogstomp", 1, true) or ln:find("croak", 1, true)
			or ln:find("lick", 1, true) or ln:find("amphibian", 1, true) or ln:find("rhapsody", 1, true)) then
			return false
		end
		if is_invoker and (ln:find("^invoker_quas") or ln:find("^invoker_wex")
			or ln:find("^invoker_exort") or ln:find("^invoker_invoke")) then
			return false -- orbs are levelable play tools; invoke must be trained, never skipped
		end
		return DCSP.fight.skipped(nm)
	end

	-- Sniper: Shrapnel first point, then Take Aim (range = Keen Scope damage) and Headshot.
	-- With an Assassinate augment, Assassinate jumps to the front instead.
	if hkey == "sniper" then
		local function find_ability(stem)
			for i = 0, 23 do
				local ab = NPC.GetAbilityByIndex(hero, i)
				if ab then
					local nm = (Ability.GetName(ab) or ""):lower()
					if nm ~= "" and not nm:find("^special_bonus") and not nm:find("^seasonal_") and nm:find(stem, 1, true) then
						return ab
					end
				end
			end
		end
		local q = find_ability("shrapnel")
		local w = find_ability("headshot")
		local e = find_ability("take_aim")
		local r = find_ability("assassinate")
		local function lvl(ab) return ab and Ability.GetLevel(ab) or 0 end
		local best_sniper, best_sniper_rank
		local function add(ab, rank)
			if not ab or not Ability.CanBeUpgraded(ab) or Ability.IsHidden(ab) then return end
			local idx = Entity.GetIndex(ab)
			local blocked = DCSP.run.train_blocked[idx]
			if blocked and t < blocked then return end
			if not best_sniper or rank < best_sniper_rank then best_sniper, best_sniper_rank = ab, rank end
		end
		-- One point in Shrapnel at level 1 in both builds.
		if q and lvl(q) == 0 then add(q, -100) end
		if DCSP.fight.has_relic and DCSP.fight.has_relic(hero, "item_dark_carnival_relic_training_scope") then
			add(r, 0 + lvl(r) * 10)
			add(e, 20 + lvl(e) * 10)
			add(w, 30 + lvl(w) * 10)
			add(q, 40 + lvl(q) * 10)
		else
			add(e, 10 + lvl(e) * 10)
			add(w, 20 + lvl(w) * 10)
			add(r, 30 + lvl(r) * 10)
			add(q, 40 + lvl(q) * 10)
		end
		if best_sniper then return best_sniper, "sniper" end
	end

	-- 1) Live dc-build-brain skill_order (exact order used by winners at this difficulty)
	local view = DCSP.STATS and DCSP.STATS.view and DCSP.STATS.view(npc_name) or nil
	local sorder = view and view.data and view.data.skill_order
	if type(sorder) == "table" and #sorder > 0 then
		local by_name = {}
		local spent = 0
		local counted = {}
		for i = 0, 23 do
			local ab = NPC.GetAbilityByIndex(hero, i)
			if ab and not Ability.IsHidden(ab) then
				local nm = Ability.GetName(ab)
				if nm and nm ~= "" and not nm:find("^seasonal_") then
					by_name[nm] = ab
					local base = nm:gsub("_dc$", "")
					if not by_name[base] then by_name[base] = ab end
				end
			end
		end
		local function resolve_ab(raw)
			if type(raw) ~= "string" then return nil end
			return by_name[raw] or by_name[raw:gsub("_dc$", "")] or by_name[raw .. "_dc"]
		end
		for _, raw in ipairs(sorder) do
			local ab = resolve_ab(raw)
			if ab and not counted[ab] then
				counted[ab] = true
				spent = spent + Ability.GetLevel(ab)
			end
		end
		local free = math.max(1, Hero.GetAbilityPoints(hero) or 1)
		local win_end = math.min(#sorder, spent + free)
		local function pick_from_range(limit)
			local want, chosen, chosen_ult = {}, nil, false
			for i = 1, limit do
				local ab = resolve_ab(sorder[i])
				if ab then
					want[ab] = (want[ab] or 0) + 1
					local cur_lvl = Ability.GetLevel(ab)
					if want[ab] > cur_lvl then
						local idx = Entity.GetIndex(ab)
						local blocked = DCSP.run.train_blocked[idx]
						local nm = Ability.GetName(ab) or ""
						local is_dead_talent = nm:find("^special_bonus") ~= nil and nm:find("^special_bonus_attributes") == nil
						local skip_early = train_skipped(nm) and h_lvl < 12
						if (not is_dead_talent) and Ability.CanBeUpgraded(ab) and not (blocked and t < blocked) and not skip_early and not invoke_locked(nm) then
							local is_ult = Ability.IsUltimate(ab)
							if not chosen or (is_ult and not chosen_ult) then
								chosen, chosen_ult = ab, is_ult
							end
						end
					end
				end
			end
			return chosen
		end
		local brain_pick = pick_from_range(win_end) or (win_end < #sorder and pick_from_range(#sorder) or nil)
		if brain_pick then
			return brain_pick, "brain"
		end
	end

	-- 2) Fallback: ultimate first, then HERO_PLAN spells in order, then damaging spells, talents last.
	local plan = DCSP.HERO_PLAN[hkey]
	local order_of = {}
	if plan then
		for i, name in ipairs(plan.abilities) do order_of[name] = i end
	end
	local best, best_rank
	for i = 0, 23 do
		local ab = NPC.GetAbilityByIndex(hero, i)
		local blocked = ab and DCSP.run.train_blocked[Entity.GetIndex(ab)]
		if ab and Ability.CanBeUpgraded(ab) and not Ability.IsHidden(ab) and not (blocked and t < blocked) and not invoke_locked(Ability.GetName(ab)) then
			local name = Ability.GetName(ab)
			local short = name:gsub("^dc_", ""):gsub("^" .. hkey .. "_", ""):gsub("_dc$", "")
			local rank
			if name:find("^special_bonus_attributes") then
				rank = 700
			elseif name:find("^special_bonus") then
				-- Regular Dota hero talents are disabled server-side in Dark Carnival Act 2 (prevents lvl 24+ order 11 spam)
				rank = nil
			elseif name:find("^seasonal_") then
				rank = nil
			elseif train_skipped(name) then
				-- never cast by us (Timber Chain, etc.): save the point for one we do
				rank = h_lvl >= 12 and 950 or nil
			elseif Ability.IsUltimate(ab) then
				rank = 0
			elseif order_of[short] then
				-- a point in every planned spell before maxing any: hordes need the AoE early
				local level = Ability.GetLevel(ab)
				rank = level == 0 and (10 + order_of[short]) or (20 + order_of[short] * 10 + level)
			else
				local info = DCSP.fight.spell_info(ab)
				local damaging = info and (info.kind == "around" or info.kind == "ground" or info.kind == "line" or info.kind == "unit")
				-- one point everywhere first, then the damage spells
				rank = (Ability.GetLevel(ab) == 0 and 50 or 100) + (damaging and 0 or 50) + Ability.GetLevel(ab) * 5 + i
			end
			if rank and (not best_rank or rank < best_rank) then best, best_rank = ab, rank end
		end
	end
	return best, "plan"
end

-- The server can turn a point down (hero level gates, between stages); when the points don't
-- move, that spell waits 10 s and the next one gets a turn.
local function level_up(hero)
	local points = Hero.GetAbilityPoints(hero)
	local last = DCSP.run.last_train
	if last and DCSP.now() - last.t < 0.6 then return false end
	if last and points >= last.points then
		DCSP.run.train_fails = DCSP.run.train_fails or {}
		local fc = (DCSP.run.train_fails[last.index] or 0) + 1
		DCSP.run.train_fails[last.index] = fc
		local cd = fc == 1 and 10 or (fc == 2 and 45 or 120)
		DCSP.run.train_blocked[last.index] = DCSP.now() + cd
	elseif last and points < last.points and DCSP.run.train_fails then
		DCSP.run.train_fails[last.index] = nil
	end
	DCSP.run.last_train = nil
	if points <= 0 then return false end
	local ab, src_tag = next_skill(hero)
	if not ab then return false end
	DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_TRAIN_ABILITY, nil, nil, ab)
	DCSP.run.last_train = {index = Entity.GetIndex(ab), points = points, t = DCSP.now()}
	if Log and Log.Write then
		Log.Write(string.format("[SelfPlay] Прокачка: %s -> ур.%d (%s)",
			tostring(Ability.GetName(ab) or "?"), math.floor((Ability.GetLevel(ab) or 0) + 1),
			src_tag == "brain" and "dc-build-brain" or "HERO_PLAN"))
	end
	return true
end
--#endregion

-- shared with the other Self-Play modules
DCSP.hud_panel = hud_panel
DCSP.read_hud = read_hud
DCSP.backstage_open = backstage_open
DCSP.wants = wants
DCSP.survey_optional = survey_optional
DCSP.hero_key = hero_key
DCSP.level_up = level_up
end
