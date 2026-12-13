-- Task brain, stage flow, pets and callbacks (extracted from selfplay.lua).
-- Shared state comes from DCSP; module-private locals stay local.
return function(env, DCSP)
--#region Brain

-- Team coordination helpers (upstream assets.dc_team): a healthy bot never races a hurt
-- teammate for an HP orb, and Diff 3+ optional objectives need a ready group before we split.
local function yield_hp_orb(hero, drop, info)
	if not (drop and info and info.kind == "hp" and info.pos) then return false end
	local T = DCSP.team
	if not (T and type(T.should_yield_hp_orb) == "function") then return false end
	local ok, yield = pcall(T.should_yield_hp_orb, hero, info.pos)
	if not (ok and yield == true) then return false end
	if info.idx then
		DCSP.run.pickup_skip_temp = DCSP.run.pickup_skip_temp or {}
		DCSP.run.pickup_skip_temp[info.idx] = DCSP.now() + 2.5
	end
	if DCSP.run.hp_yield_log ~= info.idx then
		DCSP.run.hp_yield_log = info.idx
		DCSP.dev_log("team: yield hp orb", string.format("hp=%.2f idx=%s", DCSP.hp_frac(hero), tostring(info.idx)))
	end
	return true
end

local function optional_group_ready(hero, ref_pos)
	local T = DCSP.team
	if not (T and type(T.optional_group_ok) == "function") then return true end
	local ok, ready = pcall(T.optional_group_ok, hero, ref_pos)
	if not ok then return true end
	if ready then
		DCSP.run.opt_group_blocked = nil
		return true
	end
	if not DCSP.run.opt_group_blocked then
		DCSP.run.opt_group_blocked = true
		DCSP.dev_log("team: optional group not ready", string.format("hp=%.2f", DCSP.hp_frac(hero)))
	end
	return false
end

-- Deterministic team focus from a unit list (all 4 bots pick the same unit).
local function team_priority(units)
	local T = DCSP.team
	if not (T and type(T.priority_target) == "function") then return nil end
	local ok, prio = pcall(T.priority_target, units)
	if ok and type(prio) == "table" and prio.npc then return prio end
	return nil
end

local function airlock_step(hero)
	local function in_this_room(n)
		return n ~= nil and not Entity.IsDormant(n) and not DCSP.plates.is_old_npc(n) and not DCSP.plates.is_bad_npc(n)
	end
	local hpos_room = Entity.GetAbsOrigin(hero)
	-- Pick the best REACHABLE matching NPC inside this backstage room.
	-- Always runs wall-aware GridNav pathing (even for a single candidate) and penalizes fogged / heavily detoured
	-- targets so we never walk straight into a fence toward an adjacent or previous backstage.
	local function pick_room_npc(pred, max_r)
		local list = {}
		for _, n in ipairs(DCSP.fight.world()) do
			if n ~= hero and Entity.IsAlive(n) and in_this_room(n) then
				local nm = NPC.GetUnitName(n) or ""
				if pred(nm, n) then
					local o = Entity.GetAbsOrigin(n)
					local d = (o - hpos_room):Length2D()
					if d <= (max_r or 4600) then
						local vis = DCSP.plates.point_visible(o)
						list[#list + 1] = {n = n, o = o, d = d, vis = vis}
					end
				end
			end
		end
		if #list == 0 then return nil, math.huge end
		local best_it, best_sc = nil, math.huge
		for _, it in ipairs(list) do
			-- Use near_path_ok (checks 220u walkable ring) so shopkeepers behind counters / NPCs on unwalkable rugs always match!
			local ok, plen = DCSP.plates.near_path_ok(hpos_room, it.o, 220)
			if ok then
				local sc = plen
				-- Adjacent/previous backstage behind a closed fence sits in fog of war: strongly prefer lit targets
				if it.vis == false then sc = sc + 2800 end
				-- Huge detour ratio usually means looping through another sector/wall gap
				if it.d > 260 and plen > it.d * 2.8 + 750 then sc = sc + 2200 end
				if sc < best_sc then best_sc, best_it = sc, it end
			end
		end
		if best_it then return best_it.n, best_it.d end
		return nil, math.huge
	end
	-- Note: post-round heal is granted automatically as a buff; the backstage shrine is decorative only.
	if not DCSP.ui.objectives:Get() then return false end

	-- Backstage chests FIRST (right upon entering backstage / on the way to the shop!):
	-- open BOTH required elite chests AND proactive bonus/treasure/wooden chests + crates/vases,
	-- then immediately scoop up their dropped gold/loot BEFORE visiting the shopkeeper!
	local function hero_chest_channeling()
		if NPC.IsChannellingAbility(hero) then return true end
		for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
			local mn = (Modifier.GetName(m) or ""):lower()
			if mn:find("open_chest", 1, true) or mn:find("channel_chest", 1, true)
				or mn:find("channel_outpost", 1, true) or mn:find("elite_chest", 1, true) then
				return true
			end
		end
		return false
	end
	local function find_chest_spell()
		local direct = NPC.GetAbility(hero, "ability_dark_carnival_open_chest")
			or NPC.GetAbility(hero, "ability_dark_carnival_channel_chest")
			or NPC.GetAbility(hero, "ability_dark_carnival_channel_outpost")
			or NPC.GetAbility(hero, "ability_capture")
		if direct then return direct end
		for ai = 0, 15 do
			local ab = NPC.GetAbilityByIndex(hero, ai)
			if ab then
				local an = (Ability.GetName(ab) or ""):lower()
				if an ~= "" and not an:find("^special_bonus") and not an:find("balloon", 1, true) and not an:find("pie", 1, true)
					and (an:find("open_chest", 1, true) or an:find("channel_chest", 1, true) or an:find("capture", 1, true)
						or (an:find("dark_carnival", 1, true) and (an:find("chest", 1, true) or an:find("interact", 1, true)))) then
					return ab
				end
			end
		end
		return nil
	end
	local function is_backstage_chest(name, n, for_quest)
		if not name or name == "" then return false end
		local ln = name:lower()
		if ln:find("ringmaster_box", 1, true) or ln:find("mystery_box", 1, true)
			or ln:find("thinker", 1, true) or ln:find("shopkeeper", 1, true) then
			return false
		end
		local is_elite = (ln == "npc_dota_dark_carnival_elite_chest")
		local is_ch = is_elite
			or ln:find("chest", 1, true) ~= nil
			or ln:find("treasure", 1, true) ~= nil
			or ln:find("coffer", 1, true) ~= nil
			or ln:find("strongbox", 1, true) ~= nil
			or ln == "npc_dota_crate" or ln == "npc_dota_vase"
		if not is_ch then return false end
		local idx = Entity.GetIndex(n)
		if DCSP.run.opened_chests and DCSP.run.opened_chests[idx] then return false end
		-- If the OpenEliteChest objective already shows a green checkmark (teammate opened it),
		-- NEVER walk back to the lingering npc_dota_dark_carnival_elite_chest entity!
		if is_elite and not for_quest and DCSP.run.objectives and DCSP.run.objectives.OpenEliteChest == true then
			DCSP.run.opened_chests = DCSP.run.opened_chests or {}
			DCSP.run.opened_chests[idx] = true
			return false
		end
		local st_enum = Enum.ModifierState
		local st_oog = st_enum and st_enum.MODIFIER_STATE_OUT_OF_GAME
		local st_unsel = st_enum and st_enum.MODIFIER_STATE_UNSELECTABLE
		if (st_oog and NPC.HasState(n, st_oog))
			or (not for_quest and st_unsel and NPC.HasState(n, st_unsel)) then
			DCSP.run.opened_chests = DCSP.run.opened_chests or {}
			DCSP.run.opened_chests[idx] = true
			return false
		end
		if NPC.HasModifier(n, "modifier_dark_carnival_teleport_then_delete") then return false end
		for _, m in ipairs(NPC.GetModifiers(n) or {}) do
			local mn = (Modifier.GetName(m) or ""):lower()
			if mn:find("opened", 1, true) or mn:find("looted", 1, true) or mn:find("empty", 1, true)
				or mn:find("chest_open", 1, true) or mn:find("claimed", 1, true)
				or mn:find("complete", 1, true) or mn:find("captured", 1, true)
				or mn:find("unlocked", 1, true) or mn:find("activated", 1, true)
				or mn:find("already_open", 1, true) or mn:find("reward_given", 1, true)
				or mn:find("disabled", 1, true) or mn:find("inactive", 1, true)
				or mn:find("_used", 1, true) or mn:find("chest_used", 1, true) then
				DCSP.run.opened_chests = DCSP.run.opened_chests or {}
				DCSP.run.opened_chests[idx] = true
				return false
			end
		end
		return true
	end
	local function open_chest_npc(chest, is_quest)
		local idx = Entity.GetIndex(chest)
		local ok_cn, cn_tmp = pcall(NPC.GetUnitName, chest)
		local cname = ((ok_cn and cn_tmp) or "chest"):lower()
		local cpos = Entity.GetAbsOrigin(chest)
		local cd = (cpos - hpos_room):Length2D()
		local t = DCSP.now()
		DCSP.run.opened_chests = DCSP.run.opened_chests or {}
		local cw = DCSP.run.chest_watch
		if not cw or cw.idx ~= idx then
			cw = {idx = idx, started = t, arrived = nil, wait_until = 0, tries = 0, channeling = false, chan_end = nil}
			DCSP.run.chest_watch = cw
		end
		local is_elite = (cname == "npc_dota_dark_carnival_elite_chest")
		-- If the OpenEliteChest objective already completed (opened instantly or by teammate), stop immediately and loot!
		if is_elite and DCSP.run.objectives and DCSP.run.objectives.OpenEliteChest == true then
			DCSP.run.opened_chests[idx] = true
			DCSP.run.chest_watch = nil
			DCSP.run.chest_stick = nil
			DCSP.run.chest_loot_until = t + 2.6
			DCSP.run.next_pickup_scan = 0
			return false
		end
		-- Active channel on the chest: NEVER interrupt or time out prematurely!
		if hero_chest_channeling() then
			cw.channeling = true
			cw.chan_end = nil
			cw.arrived = cw.arrived or t
			cw.tries = 0
			DCSP.set_task("chest")
			DCSP.run.chest_loot_until = t + 2.6
			if t - cw.started < 11.5 then return true end
		elseif cw.channeling then
			-- Channel just finished: short 0.45s grace, then mark opened and immediately sweep dropped loot!
			cw.chan_end = cw.chan_end or t
			if t - cw.chan_end >= 0.45 then
				DCSP.run.opened_chests[idx] = true
				DCSP.run.chest_watch = nil
				DCSP.run.chest_stick = nil
				DCSP.run.chest_loot_until = t + 2.6
				DCSP.run.next_pickup_scan = 0
				DCSP.log("chest: channel finished", cname, idx)
				return false
			end
			DCSP.set_task("chest")
			return true
		end
		-- Watchdog: several interact attempts with zero channel ever starting (wrong interaction,
		-- dead server object, chest already consumed by a teammate) — stop standing forever (user report:
		-- chest approached but never opened). Give up and let the run continue.
		if not cw.channeling and (cw.tries or 0) >= 6 then
			DCSP.run.opened_chests = DCSP.run.opened_chests or {}
			DCSP.run.opened_chests[idx] = true
			DCSP.run.chest_watch = nil
			DCSP.run.chest_stick = nil
			DCSP.log("chest: giving up (no channel after 6 tries)", cname, idx)
			return false
		end
		if cd <= 220 then cw.arrived = cw.arrived or t end
		local ally_ch = false
		if cd <= 420 then
			for _, u in ipairs(DCSP.fight.heroes()) do
				if u ~= hero and Entity.IsAlive(u) and NPC.IsHero(u) and not NPC.IsIllusion(u) and Entity.IsSameTeam(hero, u) then
					if (Entity.GetAbsOrigin(u) - cpos):Length2D() <= 240 and NPC.IsChannellingAbility(u) then
						ally_ch = true
						break
					end
				end
			end
		end
		local arrive_lim = ally_ch and 6.0 or (is_quest and 3.8 or 2.6)
		if (cw.arrived and t - cw.arrived > arrive_lim) or (t - cw.started > 9.5) then
			DCSP.run.opened_chests[idx] = true
			DCSP.run.chest_watch = nil
			DCSP.run.chest_stick = nil
			DCSP.run.chest_loot_until = t + 2.0
			local mnames = {}
			for _, m in ipairs(NPC.GetModifiers(chest) or {}) do
				local mn = Modifier.GetName(m) or ""
				if mn ~= "" and #mnames < 4 then mnames[#mnames + 1] = mn end
			end
			DCSP.log("chest: done/skip", cname, idx, #mnames > 0 and table.concat(mnames, ",") or "nomods")
			return false
		end
		if not DCSP.plates.watch_approach(hero, chest, cname) then
			DCSP.run.opened_chests[idx] = true
			DCSP.run.chest_watch = nil
			DCSP.run.chest_stick = nil
			return false
		end
		DCSP.set_task("chest")
		DCSP.run.chest_loot_until = t + 2.2
		local is_crate = (cname == "npc_dota_crate" or cname == "npc_dota_vase")
		local inv_s = Enum.ModifierState and Enum.ModifierState.MODIFIER_STATE_INVULNERABLE or 8
		local can_hit = (not Entity.IsSameTeam(hero, chest)) and not NPC.HasState(chest, inv_s)
		if is_crate and can_hit then
			if t >= (cw.wait_until or 0) then
				cw.wait_until = t + 0.75
				DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, chest)
			end
			return true
		end
		-- Hold in-flight interact / channel click so we don't cancel our own approach/channel!
		if t < (cw.wait_until or 0) and cd <= 420 then
			return true
		end
		if cd > 360 then
			DCSP.walk_to(cpos)
			return true
		end
		-- Chest open: cycle MOVE_TO_TARGET (native right-click) -> order_interact (43) -> ATTACK_TARGET
		-- so a single non-matching order never stalls for 3.8s (previously order_interact always returned true,
		-- making MOVE_TO_TARGET / ATTACK_TARGET unreachable dead code!).
		cw.tries = (cw.tries or 0) + 1
		local cspell = find_chest_spell()
		local can_spell = cspell ~= nil and Ability.IsCastable(cspell, NPC.GetMana(hero))
		local m = cw.tries % 3
		if can_spell and (cw.tries % 2 == 1) then
			Ability.CastTarget(cspell, chest, false, DCSP.ext.enabled(), true, DCSP.TAG)
			DCSP.log("chest: cast interact", Ability.GetName(cspell) or "?", string.format("d=%.0f", cd))
			DCSP.run.last_move = nil
			cw.wait_until = t + 0.85
		elseif m == 1 then
			DCSP.run.last_move = nil
			DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_MOVE_TO_TARGET, chest, nil, nil, true)
			cw.wait_until = t + 0.65
		elseif m == 2 then
			if not DCSP.order_interact(chest) then
				DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, chest, nil, nil, true)
			end
			cw.wait_until = t + 0.65
		else
			DCSP.run.last_move = nil
			DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, chest, nil, nil, true)
			cw.wait_until = t + 0.65
		end
		return true
	end

	-- 1) Open required elite chests AND proactive backstage chests IMMEDIATELY upon entering backstage (before shopping!)
	if DCSP.wants("OpenEliteChest") then
		local chest = pick_room_npc(function(name, n)
			return is_backstage_chest(name, n, true)
		end, 4200)
		if chest and open_chest_npc(chest, true) then return true end
	end
	if DCSP.run.in_airlock and (DCSP.now() - (DCSP.run.airlock_at or DCSP.now())) < 70 then
		-- Detect a chest entity that just vanished after being opened so we sweep its burst loot right away
		if DCSP.run.chest_watch then
			local ok_ce, ce = false, nil
			if Entity.Get then ok_ce, ce = pcall(Entity.Get, DCSP.run.chest_watch.idx) end
			if not (ok_ce and ce and Entities.Contains(ce) and Entity.IsAlive(ce)) then
				DCSP.run.opened_chests = DCSP.run.opened_chests or {}
				DCSP.run.opened_chests[DCSP.run.chest_watch.idx] = true
				DCSP.run.chest_watch = nil
				DCSP.run.chest_stick = nil
				DCSP.run.chest_loot_until = DCSP.now() + 1.6
				DCSP.run.next_pickup_scan = 0
			end
		end
		local _, r_al = DCSP.plates.ally_info(hero)
		local bc_range = (#r_al >= 2) and 900 or 2600
		local t_bc = DCSP.now()
		local bonus_chest = nil
		local stick_c = DCSP.run.chest_stick
		if stick_c and t_bc < stick_c.until_t then
			local ok_e, e2 = pcall(Entity.Get, stick_c.idx)
			if ok_e and e2 and Entities.Contains(e2) and Entity.IsNPC(e2) and Entity.IsAlive(e2)
				and not (DCSP.run.opened_chests and DCSP.run.opened_chests[stick_c.idx])
				and is_backstage_chest(NPC.GetUnitName(e2), e2, false) then
				bonus_chest = e2
			else
				DCSP.run.chest_stick = nil
			end
		end
		if not bonus_chest then
			bonus_chest = pick_room_npc(function(name, n)
				return is_backstage_chest(name, n, false)
			end, bc_range)
			if bonus_chest then DCSP.run.chest_stick = {idx = Entity.GetIndex(bonus_chest), until_t = t_bc + 2.0} end
		end
		if bonus_chest and open_chest_npc(bonus_chest, false) then return true end
		-- Immediately grab loot dropped by the chest (or coins/lives right along our path) BEFORE shopping!
		local loot_r = (t_bc < (DCSP.run.chest_loot_until or 0)) and 1600 or 750
		local early_drop, early_info = DCSP.nearest_pickup(hero, loot_r, {fast = t_bc < (DCSP.run.chest_loot_until or 0), check_path = true, include_physical = true})
		if early_drop and early_info and not yield_hp_orb(hero, early_drop, early_info)
			and DCSP.plates.approach_pickup(hero, early_drop, early_info, 3.6) then
			return true
		end
	end

	if DCSP.wants("ClaimDoorPrize") then
		local npc = pick_room_npc(function(name)
			return name:find("door_prize", 1, true) ~= nil
		end, 4600)
		if npc and DCSP.plates.watch_approach(hero, npc, "door_prize") then
			DCSP.set_task("talk", "door prize"); DCSP.talk_to(npc); return true
		end
	end
	local function is_event_npc(name)
		if not name or name == "" or name == DCSP.SHOPKEEPER or name:find("door_prize", 1, true) then return false end
		if name:find(DCSP.NPC_PREFIX, 1, true) == 1 then return true end
		if name:find("^npc_dota_dark_carnival_") then
			if name:find("shrine", 1, true) or name:find("chest", 1, true) or name:find("crate", 1, true)
				or name:find("vase", 1, true) or name:find("thinker", 1, true) or name:find("airlock", 1, true)
				or name:find("button", 1, true) or name:find("frog", 1, true) or name:find("broodmother", 1, true)
				or name:find("vip", 1, true) or name:find("prison", 1, true) or name:find("outpost", 1, true)
				or name:find("ringmaster_box", 1, true) or name:find("lamp", 1, true) or name:find("rope", 1, true)
				or name:find("tombstone", 1, true) then
				return false
			end
			for _, kw in ipairs({"event_npc", "scrappy", "crumpy", "souvenir", "scroll_dealer", "life_broker",
				"augment_smith", "augment_tuner", "egg_keeper", "egg", "ditto", "doozy", "tubby", "tonko",
				"zappy", "bashy", "splashy", "rubick", "ogre_magi"}) do
				if name:find(kw, 1, true) then return true end
			end
		end
		return false
	end
	local function approach_event_npc(npc)
		if not DCSP.plates.watch_approach(hero, npc, NPC.GetUnitName(npc)) then return false end
		local idx = Entity.GetIndex(npc)
		local t = DCSP.now()
		local w = DCSP.run.talk_watch
		if not w or w.idx ~= idx then
			DCSP.run.talk_watch = {idx = idx, since = t}
		elseif t - w.since > 11 then
			DCSP.log("talk timeout", NPC.GetUnitName(npc), idx)
			DCSP.run.talked[idx] = "timeout"
			DCSP.run.talk_watch = nil
			return false
		end
		DCSP.set_task("talk", NPC.GetUnitName(npc):gsub("^" .. DCSP.NPC_PREFIX, ""):gsub("^npc_dota_dark_carnival_", ""))
		DCSP.talk_to(npc)
		return true
	end
	if DCSP.wants("TalkToEventNPC") then
		local npc = pick_room_npc(function(name, n)
			return is_event_npc(name) and not DCSP.run.talked[Entity.GetIndex(n)]
		end, 4800)
		if not npc and DCSP.now() - (DCSP.run.last_dialog_end or -99) > 3.2 then
			-- Objective still incomplete after visiting all known NPCs: retry dismissed/walked/timed-out ones (up to 3x)
			DCSP.run.talk_retries = DCSP.run.talk_retries or {}
			local best, best_pri, best_d
			local hpos = Entity.GetAbsOrigin(hero)
			for _, n in ipairs(DCSP.fight.world()) do
				if n ~= hero and Entity.IsAlive(n) and not Entity.IsDormant(n) and not DCSP.plates.is_old_npc(n) then
					local name = NPC.GetUnitName(n)
					local idx = Entity.GetIndex(n)
					local tries = DCSP.run.talk_retries[idx] or 0
					if is_event_npc(name) and tries < 3 then
						local o = Entity.GetAbsOrigin(n)
						local d = (o - hpos):Length2D()
						local banned = DCSP.plates.is_bad_npc(n)
						local can_unban = banned and d <= 1400 and DCSP.plates.point_visible(o) ~= false
						if (not banned or can_unban) and d <= 4400 and DCSP.plates.near_path_ok(hpos, o, 220) then
							local st = DCSP.run.talked[idx]
							local pri = (st == "walked" and 1) or (st == "dismiss" and 2) or (st == "timeout" and 3) or (banned and 5 or 4)
							if not best or pri < best_pri or (pri == best_pri and d < best_d) then
								best, best_pri, best_d = n, pri, d
							end
						end
					end
				end
			end
			if best then
				local bidx = Entity.GetIndex(best)
				DCSP.run.talk_retries[bidx] = (DCSP.run.talk_retries[bidx] or 0) + 1
				DCSP.run.talked[bidx] = nil
				if DCSP.run.bad_airlock_npcs then DCSP.run.bad_airlock_npcs[bidx] = nil end
				DCSP.log("talk retry", NPC.GetUnitName(best), DCSP.run.talk_retries[bidx])
				npc = best
			end
		end
		if npc and approach_event_npc(npc) then return true end
	end
	if DCSP.wants("GoShopping") and DCSP.now() - (DCSP.run.shop_closed or -99) > 4 then
		DCSP.run.shop_finishes = DCSP.run.shop_finishes or {}
		local npc = pick_room_npc(function(name, n)
			local idx = Entity.GetIndex(n)
			return name == DCSP.SHOPKEEPER and (DCSP.run.shop_finishes[idx] or 0) == 0 and DCSP.run.talked[idx] ~= "timeout"
		end, 4800)
		if not npc and DCSP.run.in_airlock then
			-- Recovery if the current room's shopkeeper was falsely retired (e.g. visible across a minigame fence)
			-- or sits behind a wide counter (>220u ring): accept a lit, close, reachable shopkeeper in this backstage.
			local best_s, best_sd = nil, math.huge
			for _, n in ipairs(DCSP.fight.world()) do
				if n ~= hero and Entity.IsAlive(n) and not Entity.IsDormant(n) then
					local nm = NPC.GetUnitName(n) or ""
					local idx = Entity.GetIndex(n)
					if nm == DCSP.SHOPKEEPER and (DCSP.run.shop_finishes[idx] or 0) == 0 and DCSP.run.talked[idx] ~= "timeout" then
						local o = Entity.GetAbsOrigin(n)
						local d = (o - hpos_room):Length2D()
						local banned = DCSP.plates.is_bad_npc(n)
						local vis_ok = DCSP.plates.point_visible(o) ~= false
						if d <= 3600 and vis_ok and (not banned or d <= 1400)
							and DCSP.plates.near_path_ok(hpos_room, o, 340) then
							if d < best_sd then best_s, best_sd = n, d end
						end
					end
				end
			end
			if best_s then
				local sidx = Entity.GetIndex(best_s)
				if DCSP.run.old_npcs then DCSP.run.old_npcs[sidx] = nil end
				if DCSP.run.old_npc_pts then
					local so = Entity.GetAbsOrigin(best_s)
					for pi = #DCSP.run.old_npc_pts, 1, -1 do
						local p = DCSP.run.old_npc_pts[pi]
						if (so.x - p.x) ^ 2 + (so.y - p.y) ^ 2 <= 240 * 240 then
							table.remove(DCSP.run.old_npc_pts, pi)
						end
					end
				end
				if DCSP.run.bad_airlock_npcs then DCSP.run.bad_airlock_npcs[sidx] = nil end
				DCSP.log("shop: recovered active backstage shopkeeper", sidx, string.format("d=%.0f", best_sd))
				npc = best_s
			end
		end
		if npc and DCSP.plates.watch_approach(hero, npc, "shopkeeper") then
			local idx = Entity.GetIndex(npc)
			local t = DCSP.now()
			local w = DCSP.run.talk_watch
			if not w or w.idx ~= idx then
				DCSP.run.talk_watch = {idx = idx, since = t}
			elseif t - w.since > 14 then
				DCSP.log("shop talk timeout", idx)
				DCSP.run.talked[idx] = "timeout"
				DCSP.run.talk_watch = nil
				npc = nil
			end
			if npc then DCSP.run.shop_click_at = DCSP.now(); DCSP.set_task("shop"); DCSP.talk_to(npc); return true end
		elseif DCSP.run.in_airlock and (DCSP.now() - (DCSP.run.airlock_at or DCSP.now())) < 18 then
			-- Shopkeeper is still dormant (>2400u down the backstage corridor right after entering the arch):
			-- explore deeper into the backstage first instead of prematurely locking onto StandOnPressurePlate!
			if DCSP.plates.explore_corridor(hero) then return true end
		end
	end
	-- Multi-NPC / silent-HUD airlocks: visit any unvisited event NPC, shopkeeper,
	-- and sweep any remaining dropped coins / bonus lives / own affixes before parking on the pressure plate!
	if DCSP.run.in_airlock and (DCSP.now() - (DCSP.run.airlock_at or DCSP.now())) < 70 then
		local extra = pick_room_npc(function(name, n)
			local idx = Entity.GetIndex(n)
			return is_event_npc(name) and not DCSP.run.talked[idx] and (DCSP.run.visits[idx] or 0) == 0
		end, 4200)
		if extra and approach_event_npc(extra) then return true end
		if DCSP.run.objectives.GoShopping == nil and DCSP.now() - (DCSP.run.shop_closed or -99) > 4 then
			DCSP.run.shop_finishes = DCSP.run.shop_finishes or {}
			local shop_npc = pick_room_npc(function(name, n)
				local idx = Entity.GetIndex(n)
				return name == DCSP.SHOPKEEPER and not DCSP.run.talked[idx] and (DCSP.run.visits[idx] or 0) == 0 and (DCSP.run.shop_finishes[idx] or 0) == 0
			end, 4200)
			if shop_npc and approach_event_npc(shop_npc) then
				DCSP.run.shop_click_at = DCSP.now()
				DCSP.set_task("shop")
				return true
			end
		end
		-- Sweep any remaining coins, bonus lives, tomes, and own affixes dropped in backstage
		local bdrop, binfo = DCSP.nearest_pickup(hero, 2400, {fast = DCSP.now() < (DCSP.run.chest_loot_until or 0), check_path = true, include_physical = true})
		if bdrop and binfo and not yield_hp_orb(hero, bdrop, binfo)
			and DCSP.plates.approach_pickup(hero, bdrop, binfo, 4.2) then
			return true
		end
	end
	DCSP.run.chest_watch = nil
	DCSP.run.talk_watch = nil
	DCSP.run.approach_watch = nil
	-- Buttons pressed and a new round started: enemies are already on the arena, so stop camping
	-- on the ready pads. This check must run here because airlock_step/explore_corridor handle the
	-- pre-round room and otherwise keep waiting on the plate.
	local arena_combat = DCSP.ui.fight:Get() and #DCSP.fight.enemies(hero, Entity.GetAbsOrigin(hero), 2400) > 0
	if (DCSP.wants("StandOnPressurePlate") or DCSP.run.in_airlock) and not arena_combat then
		if DCSP.stand_on_plate(hero) then return true end
	end
	if DCSP.run.in_airlock and DCSP.plates.explore_corridor(hero) then return true end
	return false
end

-- How many teammates already crossed the open exit (only strictly past the gate).
local function allies_past_exit(hero, exit)
	if not exit then return 0 end
	local base = DCSP.run.safe or DCSP.run.stage_start_pos
	local team = Entity.GetTeamNum(hero)
	local count = 0
	-- Abandoned allies are now driven by our own unit controller; they must not
	-- count as "the team crossed the door" and force the main hero to leave.
	local lp = Players.GetLocal()
	local pid
	if lp and Player and Player.GetPlayerID then
		local ok, v = pcall(Player.GetPlayerID, lp)
		if ok and type(v) == "number" and v >= 0 then pid = v end
	end
	for _, h in ipairs(Heroes.GetAll()) do
		if h ~= hero and Entity.IsAlive(h) and Entity.GetTeamNum(h) == team and not NPC.IsIllusion(h)
			and not (pid and NPC.IsControllableByPlayer(h, pid)) then
			local p = Entity.GetAbsOrigin(h)
			local crossed = false
			if base then
				local vx, vy = exit.x - base.x, exit.y - base.y
				local vl = math.sqrt(vx * vx + vy * vy)
				if vl > 1 then
					local ax, ay = p.x - base.x, p.y - base.y
					local proj = (ax * vx + ay * vy) / vl
					local lat = math.abs(ax * vy - ay * vx) / vl
					if proj > vl + 90 and lat < 600 then crossed = true end
				end
			else
				crossed = (p - exit):Length2D() <= 180
			end
			if crossed then count = count + 1 end
		end
	end
	return count
end

-- Legion Commander: stay near an allied LC and inside Gladiators Unite when it is active.
local legion_ult_mem = {}

local function allied_legion(hero, radius)
	if NPC.GetUnitName(hero) == "npc_dota_hero_legion_commander" then return nil end
	local team = Entity.GetTeamNum(hero)
	local best, best_d
	for _, h in ipairs(Heroes.GetAll()) do
		if h ~= hero and Entity.IsAlive(h) and Entity.GetTeamNum(h) == team and not NPC.IsIllusion(h)
			and NPC.GetUnitName(h) == "npc_dota_hero_legion_commander" then
			local d = (Entity.GetAbsOrigin(h) - Entity.GetAbsOrigin(hero)):Length2D()
			if d <= radius and (not best_d or d < best_d) then best, best_d = h, d end
		end
	end
	return best
end

---@return boolean active
---@return number radius
-- The Gladiators Unite arena is a point-target AoE (radius 625, 12s) at the cast location.
-- Allied units inside get a "gladiators unite" buff, so that buff is our client-side way to
-- find active arenas: stand near a buffed ally, not behind the LC.
local GLADIATOR_MODS = {
	"modifier_legion_commander_gladiators_unite",
	"modifier_dark_carnival_gladiators_unite",
}

local function gladiator_buffed(unit)
	if not unit then return false end
	for _, m in ipairs(GLADIATOR_MODS) do
		local ok, v = pcall(NPC.HasModifier, unit, m)
		if ok and v == true then return true end
	end
	for _, m in ipairs(NPC.GetModifiers(unit) or {}) do
		local mn = (Modifier.GetName(m) or ""):lower()
		-- Only the arena buff itself; permanent damage/armor stacks also contain "gladiators_unite"
		-- in their names and must NOT be treated as an active arena.
		if mn:find("gladiators_unite", 1, true)
			and not mn:find("permanent", 1, true) and not mn:find("bonus", 1, true)
			and not mn:find("cooldown", 1, true) and not mn:find("passive", 1, true) then
			return true
		end
	end
	return false
end

local legion_arena_cache = {at = 0, pt = nil, inside = false}
local legion_arena_last = {pt = nil, until_t = 0}

---@return Vector|nil nearest active arena center, boolean hero_inside
local function legion_arena_pt(hero, lc)
	local t = DCSP.now()
	if t < legion_arena_cache.at then return legion_arena_cache.pt, legion_arena_cache.inside end
	local hpos = Entity.GetAbsOrigin(hero)
	local inside = gladiator_buffed(hero)
	local team = Entity.GetTeamNum(hero)
	local best, best_d
	local function consider(unit)
		if unit ~= hero and Entity.IsAlive(unit) and gladiator_buffed(unit) then
			local p = Entity.GetAbsOrigin(unit)
			local d = (p - hpos):Length2D()
			if not best_d or d < best_d then best, best_d = p, d end
		end
	end
	for _, h in ipairs(Heroes.GetAll()) do consider(h) end
	if not best then
		local ok, allies = pcall(NPCs.InRadius, hpos, 2600, team, Enum.TeamType.TEAM_FRIEND, true, false)
		if ok and type(allies) == "table" then
			for _, a in ipairs(allies) do consider(a) end
		end
	end
	if not best and lc and Entity.IsAlive(lc) and gladiator_buffed(lc) then
		best = Entity.GetAbsOrigin(lc)
	end
	if not best and inside then best = hpos end
	if best then
		legion_arena_last.pt, legion_arena_last.until_t = best, t + 12.0
	end
	legion_arena_cache.at, legion_arena_cache.pt, legion_arena_cache.inside = t + 0.25, best, inside
	return best, inside
end

local function legion_ult_state(lc, t)
	if not lc then return false, 700 end
	local idx = Entity.GetIndex(lc)
	local mem = legion_ult_mem[idx]
	if not mem or (mem.t or 0) > t + 5 then
		mem = {t = t}
		legion_ult_mem[idx] = mem
	end
	local ult, fallback
	for i = 0, 23 do
		local ab = NPC.GetAbilityByIndex(lc, i)
		if ab and not Ability.IsHidden(ab) then
			local nm = (Ability.GetName(ab) or ""):lower()
			if nm:find("gladiators_unite", 1, true) or nm:find("gladiator", 1, true) then
				ult = ab
				break
			elseif not fallback and Ability.IsUltimate(ab) then
				fallback = ab
			end
		end
	end
	ult = ult or fallback
	local radius, duration = 700, 8
	if ult then
		local level = math.max(1, Ability.GetLevel(ult))
		local function special(keys)
			for _, key in ipairs(keys) do
				local ok, v = pcall(Ability.GetLevelSpecialValueFor, ult, key, level)
				if ok and type(v) == "number" and v > 0 then return v end
			end
			return nil
		end
		radius = special({"radius", "aoe_radius", "area_of_effect", "effect_radius", "unite_radius", "gladiators_unite_radius"}) or 700
		duration = special({"duration", "unite_duration", "gladiators_unite_duration", "buff_duration"}) or 8
		local cd = Ability.GetCooldown(ult) or 0
		if cd > (mem.last_cd or 0) + 0.15 then
			mem.active_until = t + duration
		end
		mem.last_cd = cd
		if Ability.IsInAbilityPhase(ult) then
			mem.active_until = math.max(mem.active_until or 0, t + duration)
		end
		local ok_t, toggled = pcall(Ability.GetToggleState, ult)
		if ok_t and toggled == true then
			mem.active_until = math.max(mem.active_until or 0, t + duration)
		end
		if DCSP.ui.debug:Get() and not mem.logged then
			mem.logged = true
			Log.Write(string.format("[SelfPlay] LC ult detected: %s, radius %.0f, duration %.1fs",
				tostring(Ability.GetName(ult) or "?"), radius, duration))
		end
	end
	local active = (mem.active_until or 0) > t
	local function has_mod(unit)
		for _, m in ipairs(NPC.GetModifiers(unit) or {}) do
			local mn = (Modifier.GetName(m) or ""):lower()
			-- Arena buff only: permanent damage/armor stacks contain the same words.
			if mn:find("gladiators_unite", 1, true)
				and not mn:find("permanent", 1, true) and not mn:find("bonus", 1, true)
				and not mn:find("cooldown", 1, true) and not mn:find("passive", 1, true)
				and not mn:find("talent", 1, true) then
				return true
			end
		end
		return false
	end
	if not active and has_mod(lc) then
		active, mem.active_until = true, t + duration
	end
	if not active then
		local pos = Entity.GetAbsOrigin(lc)
		local team = Entity.GetTeamNum(lc)
		local ok, allies = pcall(Heroes.InRadius, Vector(pos.x, pos.y, pos.z), math.max(radius, 1200), team, Enum.TeamType.TEAM_FRIEND, true, true)
		if ok and type(allies) == "table" then
			for _, a in ipairs(allies) do
				if a ~= lc and Entity.IsAlive(a) and not NPC.IsIllusion(a) and has_mod(a) then
					active, mem.active_until = true, t + duration
					break
				end
			end
		end
	end
	mem.t = t
	local ready = false
	if ult and Ability.GetLevel(ult) > 0 then
		ready = (Ability.GetCooldown(ult) or 0) <= 0.05 and not active
	end
	return active, radius, ready
end

local function stage_step(hero)
	local pos = Entity.GetAbsOrigin(hero)
	if not DCSP.run.safe then DCSP.run.safe = pos end
	-- Remember a boss room ONLY when the current stage actually has a DefeatBoss
	-- objective. A boss seen in a normal room must not disable the door hold.
	if DCSP.wants("DefeatBoss") or DCSP.run.had_boss_obj then
		DCSP.run.boss_room = true
	end
	-- R'shan's grab one-shots anything within ~400, and he is often dormant while approaching.
	-- Open exit: go THROUGH the door (never kite at the threshold). Arena: sprint straight away
	-- from him until he is out of reach.
	local rs_npc, rs_pos, rs_dist = DCSP.plates.find_roshan_any(hero)
	if rs_npc and rs_dist <= 1400 then
		-- R'shan appears exactly when the exit opens and the exit cannot close while he is
		-- alive. Always use that open exit instead of holding/fighting in the arena.
		local door = DCSP.run.arrow or DCSP.exit_spot(hero, true) or DCSP.hint_spot(hero) or DCSP.run.exit_last
		if door then
			-- Direction from the arena side through the arch: stage start -> door.
			local base = DCSP.run.safe or DCSP.run.stage_start_pos or pos
			local bx, by = door.x - base.x, door.y - base.y
			local blen = math.sqrt(bx * bx + by * by)
			if blen < 1 then bx, by, blen = 1, 0, 1 end
			local dirx, diry = bx / blen, by / blen
			local through
			for _, d in ipairs({650, 450, 300}) do
				local p = Vector(door.x + dirx * d, door.y + diry * d, door.z)
				if GridNav.IsTraversable(p) then through = p break end
			end
			local proj = (pos.x - door.x) * dirx + (pos.y - door.y) * diry
			local d_door = (door - pos):Length2D()
			if d_door <= 180 then DCSP.run.in_vestibule = true end
			if through and proj < 380 and (through - pos):Length2D() > 60 then
				DCSP.sustain(hero)
				DCSP.set_task("backstage", "R'shan")
				DCSP.run.last_move = nil
				DCSP.move_to(DCSP.plates.roshan_escape_pt(pos, through, rs_pos) or through, false)
				return true
			end
		end
		-- No usable door (closed gate, or the open arrow is hidden): flee directly away from
		-- R'shan. This must not depend on the exit state — his grab one-shots even a tank.
		local z = pos.z
		local dx, dy = pos.x - rs_pos.x, pos.y - rs_pos.y
		local base = math.atan(dy, dx)
		local best, best_d
		for _, radius in ipairs({600, 350}) do
			for _, off in ipairs({0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.0, -2.0}) do
				local a = base + off
				local x, y = pos.x + math.cos(a) * radius, pos.y + math.sin(a) * radius
				if GridNav.IsTraversable(Vector(x, y, z)) then
					local d = math.sqrt((x - rs_pos.x) ^ 2 + (y - rs_pos.y) ^ 2)
					if not best_d or d > best_d then best, best_d = Vector(x, y, z), d end
				end
			end
			if best then break end
		end
		if best and (best - pos):Length2D() > 60 then
			DCSP.sustain(hero)
			DCSP.set_task("evade", "R'shan")
			-- re-issue every tick: a stale move marker would make the flee "stutter"
			DCSP.run.last_move = nil
			DCSP.move_to(best, false)
			return true
		end
	end
	-- Never interrupt an active outpost/objective channel (unless spotlight forces moving, the door is open,
	-- a washout crowd is closing in, or we're critically hurt — then the channel is over, run!)
	local ch_foes = DCSP.ui.fight:Get() and DCSP.fight.enemies(hero, pos, 520) or {}
	if DCSP.__hero_channel_like(hero)
		and not DCSP.spot.active and not DCSP.backstage_open() and DCSP.hp_frac(hero) >= 0.24 and #ch_foes < 6 then
		DCSP.set_task("optional", "channel")
		return true
	end
	DCSP.run.survive_boss = DCSP.ui.fight:Get() and DCSP.wants("DefeatBoss") and DCSP.boss_out_of_reach(hero)
	if DCSP.ui.sideshows:Get() then
		local skind = DCSP.side.detect_kind(hero)
		if skind then
			local ok_ss, res_ss = pcall(DCSP.sideshow_step, hero, skind)
			if not ok_ss then
				DCSP.log("sideshow error", skind, tostring(res_ss))
			elseif res_ss then
				return true
			end
		end
	end
	-- Explicit pressure-plate objective outside airlock (e.g. stage 3-3 / penultimate holdout 4-button start):
	-- Hold the button ONLY while StandOnPressurePlate is still incomplete (false) OR before the holdout wave
	-- actually begins (modifier_dark_carnival_holdout_waiting / no Survive clock ticking & no arena enemies).
	-- Once StandOnPressurePlate turns complete (+) AND the Survive wave/timer is running (or enemies spawn in arena),
	-- NEVER walk back to sit AFK on the empty start button!
	local bonus_done_early = DCSP.run.brawl_done or DCSP.side.brawl_done or DCSP.side.mbox_done or DCSP.side.cannon_done or DCSP.side.globe_done or DCSP.side.uni_done or DCSP.side.rope_done
	local holdout_wait = NPC.HasModifier(hero, "modifier_dark_carnival_holdout_waiting")
	local holdout_wave_live = (DCSP.run.objectives.StandOnPressurePlate == true)
		and (DCSP.wants("Survive") or (DCSP.phase_left() ~= nil) or (#DCSP.fight.enemies(hero, pos, 2800) > 0))
	local on_stage_plate = (not holdout_wave_live)
		and (DCSP.wants("StandOnPressurePlate") or (holdout_wait and NPC.HasModifier(hero, DCSP.PLATE))
			or (DCSP.run.objectives.StandOnPressurePlate == true and NPC.HasModifier(hero, DCSP.PLATE) and not DCSP.wants("Survive") and DCSP.phase_left() == nil))
	if DCSP.ui.objectives:Get() and on_stage_plate and not DCSP.backstage_open() and not bonus_done_early then
		local near_e = DCSP.ui.fight:Get() and DCSP.fight.enemies(hero, pos, 600) or {}
		-- A new round starts with the plate row still shown as incomplete in the HUD. As soon as
		-- combat objective appears or enemies are on the arena, the pads are done: leave them and
		-- go hunt instead of standing on the buttons forever.
		local pads_done = DCSP.wants("Survive") or DCSP.wants("DefeatBoss")
			or (DCSP.ui.fight:Get() and #DCSP.fight.enemies(hero, pos, 2200) > 0)
		if not pads_done and #near_e == 0 then
			if DCSP.sready.holdout_plate_step(hero) then return true end
			if DCSP.wants("StandOnPressurePlate") then
				if DCSP.stand_on_plate(hero) then return true end
				local _, rp_st, tc_st = DCSP.plates.ally_info(hero)
				local anc_st = (rp_st[1] and rp_st[1].pos) or tc_st
				if DCSP.sready.step(hero, "plate", anc_st, {rect_ok = true, quad_ok = true}) then return true end
				-- Buttons still deeper ahead in fog: walk out into the room so they enter vision and lock on!
				local fwd = DCSP.hint_spot(hero) or DCSP.run.arrow or DCSP.exit_spot(hero, true) or DCSP.spot.arena_center(hero, pos)
				if fwd and (fwd - pos):Length2D() > 260 then
					DCSP.set_task("plate_go")
					DCSP.walk_to(fwd, false)
					return true
				end
			elseif NPC.HasModifier(hero, DCSP.PLATE) then
				if NPC.IsRunning(hero) then DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_STOP) end
				DCSP.set_task("plate", "holdout")
				return true
			end
		end
	end
	-- R'shan is coming / gate is ACTUALLY open (or boss is dead!): prioritize entering the exit immediately.
	-- Never fake `open = true` while a timed Survive/DefeatBoss clock is still running (GetBackstage can sit false early!).
	if DCSP.wants("DefeatBoss") and not DCSP.run.backstage_event and not DCSP.run.arrow and (DCSP.run.backstage_open or DCSP.run.boss_killed) then
		DCSP.run.backstage_open, DCSP.run.boss_killed, DCSP.run.backstage_since = false, false, nil
	end
	local open = DCSP.backstage_open()
	-- Extra boss-stage safeguard: ONLY after DefeatBoss is no longer pending (DefeatBoss ~= false),
	-- at least 15s into the stage, with no live boss nearby, AND an ally on a ready plate >1200u away
	-- from the starting airlock (so lingering ready-plate modifiers right at stage transition NEVER false-trigger!).
	DCSP.run.stage_start_at = DCSP.run.stage_start_at or DCSP.now()
	if not open and DCSP.run.had_boss_obj and DCSP.run.objectives.DefeatBoss ~= false
		and (DCSP.now() - DCSP.run.stage_start_at) >= 15 then
		local _, rpeers = DCSP.plates.ally_info(hero)
		local far_ready = false
		for _, rp in ipairs(rpeers) do
			if not DCSP.run.stage_start_pos or (rp.pos - DCSP.run.stage_start_pos):Length2D() > 1200 then
				far_ready = true
				break
			end
		end
		if far_ready then
			local boss_alive = false
			for _, u in ipairs(DCSP.fight.enemies(hero, pos, 4500)) do
				local un = NPC.GetUnitName(u.npc) or ""
				if un:find("_automaton$") or (DCSP.spot.is_boss_unit and DCSP.spot.is_boss_unit(un)) then
					boss_alive = true
					break
				end
			end
			if not boss_alive then
				if not DCSP.run.boss_killed then DCSP.run.boss_killed_at = DCSP.now() end
				DCSP.run.boss_killed = true
				DCSP.run.backstage_open = true
				open = true
				DCSP.log("gate OPEN (ally on ready plate after boss)")
			end
		end
	end
	local _, roshan_pos, roshan_dist = DCSP.plates.find_roshan(hero)
	local roshan_live = roshan_pos ~= nil
	-- Latch "the exit was open this stage": the HUD class flickers, and without the latch the
	-- leave decision kept falling back to "hold" (the bot could not decide at the doorway).
	-- The pre-open staging cache is dropped here: once the gate is open we hold on the arch line,
	-- not on the point the bot picked while the door was still closed.
	if open and not DCSP.run.gate_open_at then
		DCSP.run.gate_open_at = DCSP.now()
		DCSP.run.hold, DCSP.run.hold_override = nil, nil
		-- A stale vestibule flag from a pre-open HUD flicker must not skip the hold and send
		-- the bot straight through the newly opened curtain.
		DCSP.run.in_vestibule = nil
	end
	local gate_open = open or DCSP.run.gate_open_at ~= nil
	local want_exit = DCSP.ui.objectives:Get() and gate_open
		and (DCSP.wants("GetBackstage") or DCSP.run.backstage_open or DCSP.run.boss_killed
			or DCSP.run.objectives.Survive == true or DCSP.run.objectives.DefeatBoss == true or DCSP.run.arrow ~= nil)
	-- Sticky gate context: the "open" HUD class and objective flags can flicker for a frame.
	-- Without this, one flicker drops us out of the hold branch into the generic exit walker,
	-- which walks toward the door and then the next frame holds again (the visible ping-pong).
	local gate_sticky = DCSP.run.gate_hold_until and DCSP.now() < DCSP.run.gate_hold_until
	local exit_goal = want_exit and (DCSP.run.arrow or DCSP.exit_spot(hero, true) or DCSP.hint_spot(hero)) or nil
	if not exit_goal and gate_sticky and DCSP.run.gate_exit_goal then
		exit_goal = DCSP.run.gate_exit_goal
		want_exit = true
	end
	-- Why are we heading to the exit? Dev-only one-shot log so a "random" retreat can be
	-- explained (objective finished, door arrow, latched/sticky gate, boss killed, ...).
	local exit_reason
	if not want_exit then
		DCSP.run.exit_dec_sig = nil
		DCSP.run.hold_log_sig = nil
	else
		local why = {}
		if DCSP.run.arrow ~= nil then why[#why + 1] = "arrow" end
		if DCSP.wants("GetBackstage") then why[#why + 1] = "GetBackstage" end
		if DCSP.run.backstage_open then why[#why + 1] = "backstage_open" end
		if DCSP.run.boss_killed then why[#why + 1] = "boss_killed" end
		if DCSP.run.objectives and DCSP.run.objectives.Survive == true then why[#why + 1] = "Survive_done" end
		if DCSP.run.objectives and DCSP.run.objectives.DefeatBoss == true then why[#why + 1] = "DefeatBoss_done" end
		if not open and gate_open then why[#why + 1] = "gate_latched" end
		if #why == 0 and gate_sticky then why[#why + 1] = "gate_sticky" end
		exit_reason = #why > 0 and table.concat(why, "+") or "unknown"
	end
	if want_exit and exit_goal then
		local t_now = DCSP.now()
		-- FINALE urgency phases for the OPEN door (Survive curtain), by seconds left on the clock:
		-- 1 = clock is generous: calm approach; backing off a camped doorway is allowed.
		-- 2 = clock running out: push hard, the door matters more than another soaked pack.
		-- 3 = last seconds: commit at the doorway — the dodger does not get a say, we go IN.
		local fleft = DCSP.phase_left()
		local finale_phase = fleft and (fleft > 20 and 1 or (fleft > 3 and 2 or 3)) or 2
		-- Hold the door and keep fighting. Do NOT commit by the clock: the phase
		-- timer can already read 0 when the gate opens, which used to send the bot
		-- through immediately. Entering is decided by the hold logic below
		-- (room clear / allies crossed / HP / R'shan).
		-- Sticky gate context: a single HUD flicker must not drop the hold/exit branch.
		DCSP.run.gate_hold_until, DCSP.run.gate_exit_goal = t_now + 2.5, exit_goal
		-- Occupied the hold spot with enemies around: no loot runs at all. The door is where
		-- every monster piles up, so stepping out for a coin is what gets the hero killed.
		-- Ranged heroes hold a step back (the "bug" spot with line of sight to the door);
		-- melee heroes hold the exit zone/arch line to body-block monsters.
		local hero_ranged = NPC.IsRanged(hero) == true
		local hold_arch = not hero_ranged
		local hold_pt0 = DCSP.hold_spot(exit_goal, pos, hold_arch)
		local near_foes = #DCSP.fight.enemies(hero, pos, 1800)
		local close_foes = #DCSP.fight.enemies(hero, pos, 700)
		local hold_guard = (not DCSP.run.gate_leave) and DCSP.hp_frac(hero) > 0.40 and not roshan_live
			and (near_foes >= 3 or close_foes > 0)
		-- One line per distinct reason: explains every "why did he run to the exit?".
		if exit_reason and DCSP.run.exit_dec_sig ~= exit_reason then
			DCSP.run.exit_dec_sig = exit_reason
			DCSP.dev_log("exit: want backstage", exit_reason,
				string.format("hp=%.2f rosh=%s dR=%s phase=%s near=%d close=%d task=%s",
					DCSP.hp_frac(hero), tostring(roshan_live),
					roshan_dist == math.huge and "inf" or string.format("%.0f", roshan_dist or -1),
					tostring(DCSP.phase_left()), near_foes, close_foes, tostring(DCSP.run.task)))
		end
		-- Post-kill boss coin sweep (controlled by UI toggle "Loot Boss Coins"):
		-- grab dropped boss coins / bonus lives / affixes within 2200u right after boss death (up to 9.5s cap)
		-- before rushing into the backstage exit! NEVER stop for coins if R'shan is alive!
		local boss_just_died = (not roshan_live) and (DCSP.run.boss_killed or DCSP.run.objectives.DefeatBoss == true)
			and (DCSP.ui.boss_coins and DCSP.ui.boss_coins:Get())
		if boss_just_died and not DCSP.run.boss_killed_at then DCSP.run.boss_killed_at = t_now end
		if boss_just_died and finale_phase ~= 3 and not hold_guard
			and not DCSP.captain_or_boss_alive(hero, 2400)
			and (t_now - (DCSP.run.boss_killed_at or t_now)) < 9.5 and DCSP.hp_frac(hero) > 0.25 then
			-- The boss just died: refresh the pickup cache ONCE (forcing it every tick
			-- here made the entity scan run per frame and tanked FPS after the finale).
			if DCSP.run.boss_coin_scan_at ~= DCSP.run.boss_killed_at then
				DCSP.run.boss_coin_scan_at = DCSP.run.boss_killed_at
				DCSP.run.next_pickup_scan = 0
			end
			if t_now >= (DCSP.run.boss_coin_at or 0) then
				DCSP.run.boss_coin_at = t_now + 0.4
				local b_coin, b_info = DCSP.nearest_pickup(hero, 2200, {fast = true, coins_only = true, safe_only = true, include_physical = true})
				-- A coin sitting safely inside the Puppet King's ring is fair game; nothing else is worth it while spotlighting
				local in_spot_ok = (not DCSP.spot.active) or (b_info and DCSP.spot.point_inside(b_info.pos.x, b_info.pos.y, 44))
				if b_coin and b_info and in_spot_ok then
					local near_threat = DCSP.fight.enemies(hero, pos, 420)
					if #near_threat == 0 or DCSP.hp_frac(hero) > 0.50 then
						if DCSP.plates.approach_pickup(hero, b_coin, b_info, 3.2) then
							return true
						end
					end
				elseif (t_now - (DCSP.run.boss_killed_at or t_now)) < 0.85 and DCSP.run.last_boss_pos
					and (DCSP.run.last_boss_pos - pos):Length2D() < 850 and #DCSP.fight.enemies(hero, pos, 500) == 0 then
					-- Short moment for boss death coin fountain to finish landing
					DCSP.run.next_pickup_scan = 0
					DCSP.set_task("pickup")
					return true
				end
			end
		end
		-- Gate hold: stand at the open door and defend. While holding we never step
		-- into / through the exit. Low HP or R'shan at the gate must trigger a real,
		-- latched retreat through the exit (survival first), not a hover in place.
		local hp_gate = DCSP.hp_frac(hero)
		local g0 = os.clock()
		local guard_units = DCSP.fight.enemies(hero, pos, 1800)
		local gms = (os.clock() - g0) * 1000
		DCSP.perf_add("hold", gms)
		local roshan_danger = roshan_live and roshan_dist <= 1100
		local rs_by_name = false
		if not roshan_danger then
			-- R'shan is npc_dota_cosmic_roshan. find_roshan skips dormant units, so scan by exact
			-- name as well: during the approach he can be dormant/invulnerable yet already lethal.
			-- NPCs.GetAll()+GetUnitName on every NPC is far too heavy for a 10 Hz tick: scan at
			-- 2.5 Hz and reuse the answer in between (Roshan does not teleport).
			if t_now >= (DCSP.run.rs_name_scan_at or 0) then
				DCSP.run.rs_name_scan_at = t_now + 0.4
				DCSP.run.rs_by_name = false
				for _, n in ipairs(NPCs.GetAll()) do
					if (NPC.GetUnitName(n) or "") == "npc_dota_cosmic_roshan" and Entity.IsAlive(n) then
						local np = Entity.GetAbsOrigin(n)
						if np and (np - pos):Length2D() <= 1100 then
							DCSP.run.rs_by_name = true
							break
						end
					end
				end
			end
			roshan_danger = DCSP.run.rs_by_name == true
			rs_by_name = roshan_danger
		end
		if DCSP.ui.debug:Get() and rs_by_name and (not DCSP.run.rs_name_log_at or t_now - DCSP.run.rs_name_log_at >= 2) then
			DCSP.run.rs_name_log_at = t_now
			Log.Write("[Rshan] detected by exact name; find_roshan missed it (dormant?)")
		end
		if DCSP.ui.debug:Get() and roshan_live and (not DCSP.run.rs_log_at or t_now - DCSP.run.rs_log_at >= 1) then
			DCSP.run.rs_log_at = t_now
			Log.Write(string.format("[Rshan] hold open=%s want=%s live=%s dist=%s leave=%s hp=%.2f",
				tostring(open), tostring(want_exit), tostring(roshan_live),
				roshan_dist == math.huge and "inf" or string.format("%.0f", roshan_dist or -1),
				tostring(DCSP.run.gate_leave ~= nil), hp_gate))
		end
		if not DCSP.run.gate_leave then
			-- Leave the open door immediately only after a boss kill / minigame. On an ordinary
			-- monster stage hold the exit zone and fight until HP < 40% or R'shan arrives.
			local enc_now = (DCSP.run.encounter or ""):lower()
			local phase_left = DCSP.phase_left()
			local timer_done = phase_left ~= nil and phase_left <= 0
			local is_minigame = enc_now:find("^bonus_", 1, true) ~= nil
				or enc_now:find("^sideshow_", 1, true) ~= nil
				or enc_now:find("^minigame_", 1, true) ~= nil
			if is_minigame and (open or (gate_open and (timer_done
				or (DCSP.run.objectives and DCSP.run.objectives.Survive == true)))) then
				DCSP.run.gate_leave = t_now
				DCSP.dev_log("exit: gate leave", "minigame",
					string.format("enc=%s phase=%s", enc_now, tostring(phase_left)))
			elseif DCSP.run.boss_killed then
				-- Give freshly dropped boss coins a short beat to spawn/land before
				-- committing to the exit. The post-kill sweep above returns early
				-- whenever a coin is actually found.
				local coin_grace = boss_just_died and (t_now - (DCSP.run.boss_killed_at or t_now)) < 3.0
					and not DCSP.captain_or_boss_alive(hero, 2400)
				if not coin_grace then
					DCSP.run.gate_leave = t_now
					DCSP.dev_log("exit: gate leave", "boss_killed",
						string.format("phase=%s near=%d close=%d", tostring(phase_left), near_foes, close_foes))
				end
			elseif hp_gate <= 0.40 then
				DCSP.run.gate_leave = t_now
				DCSP.dev_log("exit: gate leave", "low_hp",
					string.format("hp=%.2f near=%d close=%d", hp_gate, near_foes, close_foes))
			elseif roshan_danger then
				DCSP.run.gate_leave = t_now
				DCSP.dev_log("exit: gate leave", "roshan",
					string.format("dR=%s near=%d close=%d",
						roshan_dist == math.huge and "inf" or string.format("%.0f", roshan_dist or -1),
						near_foes, close_foes))
			elseif DCSP.run.boss_room then
				-- Boss room: leave immediately after the KILL, not merely because a timed exit
				-- opened while the boss was still alive or the stage once had a boss objective.
				local boss_dead = DCSP.run.boss_killed or DCSP.run.boss_killed_at
				if boss_dead then
					-- Give the freshly dropped boss coins one short extra beat to become
					-- targetable instead of rushing out.
					local coin_grace = boss_just_died and (t_now - (DCSP.run.boss_killed_at or t_now)) < 2.0
						and not DCSP.captain_or_boss_alive(hero, 2400)
					if not coin_grace then
						DCSP.run.gate_leave = t_now
						DCSP.dev_log("exit: gate leave", "boss_dead",
							string.format("phase=%s near=%d close=%d", tostring(DCSP.phase_left()), near_foes, close_foes))
					end
				end
			end
		end
		-- Hold as long as possible: only HP or R'shan makes us leave the door.
		-- (No "2 allies crossed" and no "room clear" auto-leave.)
		if not DCSP.run.gate_leave and not DCSP.run.in_vestibule then
			DCSP.run.gate_hold_since = DCSP.run.gate_hold_since or t_now
			-- Open gate: stand on the arch line (just before the zone that already counts as
			-- "behind the exit"), not on the staging point picked while the door was closed.
			local hold_pt = DCSP.hold_spot(exit_goal, pos, hold_arch)
			if DCSP.run.hold_log_sig ~= (hero_ranged and "ranged" or "melee") then
				DCSP.run.hold_log_sig = hero_ranged and "ranged" or "melee"
				DCSP.dev_log("exit: holding at gate", hero_ranged and "ranged" or "melee",
					string.format("pt=%.0f,%.0f hp=%.2f near=%d close=%d rosh=%s dR=%s",
						hold_pt.x, hold_pt.y, hp_gate, near_foes, close_foes, tostring(roshan_live),
						roshan_dist == math.huge and "inf" or string.format("%.0f", roshan_dist or -1)))
			end
			local hold_d = (hold_pt - pos):Length2D()
			local exit_d = (exit_goal - pos):Length2D()
			local line_d = (hold_pt - exit_goal):Length2D()
			-- The dodger pushed the hero under/past the arch: go back to the hold line. The
			-- monsters' walkable area ends just before it, so this is the safe "tank the door" spot.
			if exit_d + 20 < line_d then
				DCSP.run.gate_attack_target = nil
				DCSP.sustain(hero)
				DCSP.set_task("backstage", "guard")
				DCSP.walk_to(hold_pt, false)
				return true
			end
			local at_hold = hold_d <= 90
			if at_hold and #guard_units > 0 then
				-- Position occupied and enemies around: do not move at all. Attack only what is
				-- already within reach; monsters will come to the door on their own.
				if DCSP.ui.fight:Get() then
					local reach = (NPC.GetAttackRange(hero) or 600) + 220
					local in_range = DCSP.fight.enemies(hero, pos, reach)
					local target
					for _, e in ipairs(in_range) do
						if DCSP.run.focus and e.npc == DCSP.run.focus then target = e break end
					end
					if not target then
						target = team_priority(in_range)
					end
					if not target then
						local bd
						for _, e in ipairs(in_range) do
							local d = DCSP.fight.dist(pos.x, pos.y, e.x, e.y)
							if not bd or d < bd then target, bd = e, d end
						end
					end
					if target then
						if DCSP.run.gate_attack_target ~= target.npc or not NPC.IsAttacking(hero) then
							DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, target.npc)
							DCSP.run.gate_attack_target = target.npc
						end
					else
						DCSP.run.gate_attack_target = nil
					end
					-- Standing at the open gate must still fire spells/items; only movement is banned.
					DCSP.fight_step(hero, guard_units, true, true, {kiting = true, max_cp = 0.30})
				end
				DCSP.sustain(hero)
				DCSP.set_task("backstage", "guard")
				return true
			end
			if DCSP.ui.fight:Get() and #guard_units > 0 then
				local reachable = DCSP.spot.filter_reachable(pos, guard_units, t_now)
				local list = (#reachable > 0) and reachable or guard_units
				DCSP.combat_step(hero, list, DCSP.waypoint(pos, hold_pt), 1.9, hold_pt, hold_pt)
			else
				DCSP.sustain(hero)
				-- Small threshold on the arch line: a dodger nudge is corrected immediately,
				-- while normal attack-range shuffling does not jitter the hero.
				if hold_d > 90 then
					DCSP.walk_to(hold_pt, false)
				else
					-- Never coast through the open curtain: stop on the line first, then poke.
					if NPC.IsRunning(hero) and t_now >= (DCSP.run.hold_stop_at or 0) then
						DCSP.run.hold_stop_at = t_now + 0.8
						DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_HOLD_POSITION)
					end
					local poke = DCSP.ui.fight:Get() and DCSP.fight.enemies(hero, hold_pt, 900) or {}
					if #poke > 0 then DCSP.fight_step(hero, poke, true, true, {kiting = true, max_cp = 0.20}) end
				end
			end
			DCSP.set_task("backstage", "guard")
			return true
		end
		DCSP.run.gate_hold_since = nil
		if not DCSP.run.backstage_since then
			-- Gate JUST opened: purge stale closed-curtain nav cache & drop any old kite heading immediately!
			DCSP.run.backstage_since = t_now
			DCSP.run.barrier_cache, DCSP.run.barrier_locked, DCSP.run.barrier_tgt, DCSP.run.in_vestibule, DCSP.run.wall_cells, DCSP.run.channel_wait, DCSP.run.curtain_hold_t = nil, nil, nil, nil, nil, nil, nil
			DCSP.run.door_hyst = nil
			DCSP.run.spot, DCSP.run.path, DCSP.run.mv, DCSP.run.last_move, DCSP.run.stuck_dirs = nil, nil, nil, nil, nil
			DCSP.run.walk_detour, DCSP.run.walk_direct = nil, nil
			DCSP.run.exit_push, DCSP.run.exit_push_ban, DCSP.run.skirt = nil, nil, nil
			DCSP.run.rush_commit_until, DCSP.run.rush_blk_at = nil, nil
			DCSP.run.exit_min_dist, DCSP.run.finale_commit_until = nil, nil
			if DCSP.plates.clear_nav_cache then DCSP.plates.clear_nav_cache() end
			DCSP.shared.kiting_until = 0
			DCSP.dev_log("exit: rushing", tostring(exit_reason),
				string.format("d=%.0f hp=%.2f phase=%s",
					(exit_goal - pos):Length2D(), DCSP.hp_frac(hero), tostring(DCSP.phase_left())))
		end
		local rush_s = t_now - DCSP.run.backstage_since
		local dist_exit = (exit_goal - pos):Length2D()
		local eff_exit = DCSP.path_length(pos, exit_goal)
		-- Anti-ping-pong across the arch: track how close we got; creeping further out again means
		-- we crossed. The door is behind us now — hand over to the room/barrier logic, stop pulling in.
		DCSP.run.exit_min_dist = DCSP.run.exit_min_dist and math.min(DCSP.run.exit_min_dist, dist_exit) or dist_exit
		if not DCSP.run.in_vestibule and DCSP.run.exit_min_dist and DCSP.run.exit_min_dist <= 450 and dist_exit > DCSP.run.exit_min_dist + 150 and rush_s > 1.4 then
			DCSP.run.in_vestibule = true
			DCSP.dev_log("exit: past arch", tostring(exit_reason), "handing over to backstage room logic")
		end
		local hp = DCSP.hp_frac(hero)
		local exit_wp = DCSP.waypoint(pos, exit_goal)
		local through_pt = (DCSP.plates.door_through_pt and DCSP.plates.door_through_pt(hero, exit_goal, DCSP.run.door_sweep or 0)) or exit_goal
		DCSP.shared.goal = {x = exit_wp.x, y = exit_wp.y, until_t = t_now + 2.5}
		-- Pop Phase Boots / Bearings / Drums / Striders while rushing the open door to slip past mobs & reach exit faster
		if DCSP.ui.items:Get() and dist_exit > 140 then
			local mana_now = NPC.GetMana(hero)
			for _, spd_name in ipairs({"item_phase_boots", "item_dc_boots_of_bearing", "item_boots_of_bearing", "item_ancient_janggo", "item_dc_mistwoods_striders", "item_spider_legs"}) do
				local sb = NPC.GetItem(hero, spd_name, true)
				if sb and not (Ability.IsPassive and Ability.IsPassive(sb)) and Ability.IsCastable(sb, mana_now) then
					Ability.CastNoTarget(sb, false, DCSP.ext.enabled(), true, DCSP.TAG)
					break
				end
			end
		end
		-- Only treat ourselves as "at the doorway" when we are ACTUALLY close along the walkable path
		-- (prevents false doorway triggers when standing <240u across a black chasm or fence from the arch!).
		-- If R'shan is within 900u, NEVER stop at the outside threshold: sprint all the way past the arch (<= 145u)!
		local roshan_close = roshan_live and roshan_dist < 900
		local door_hyst = (not roshan_close) and DCSP.run.door_hyst and t_now < DCSP.run.door_hyst
		local at_door = (DCSP.run.in_vestibule and dist_exit <= 1250)
			or (not roshan_close and dist_exit <= (door_hyst and 330 or 240) and (door_hyst or eff_exit <= 380 or DCSP.clear_line(pos, exit_goal)))
			or (roshan_close and dist_exit <= 145)
		if not at_door and roshan_live and roshan_dist < 760 then
			-- Active R'shan evasion: curve around R'shan's 400u insta-kill grab zone while sprinting toward the exit!
			local esc_pt = DCSP.plates.roshan_escape_pt(pos, exit_wp, roshan_pos)
			if esc_pt then
				DCSP.sustain(hero)
				DCSP.set_task("backstage")
				DCSP.move_to(esc_pt, false)
				return true
			end
		end
		-- Near the open gate our A* may still treat the curtain as closed and hand out sideways/backward
		-- waypoints (bot zig-zags in front of the arch). Commit to the engine route straight into the arch
		-- while we keep getting closer; drop back to A* only if the direct push makes no progress.
		local ep = DCSP.run.exit_push
		if ep and (t_now >= ep.until_t or (ep.goal - exit_goal):Length2D() > 200) then
			DCSP.run.exit_push, ep = nil, nil
		end
		local wp_off = false
		if not ep and dist_exit <= 900 and dist_exit > 1 and t_now >= (DCSP.run.exit_push_ban or 0) then
			local wdx, wdy = exit_wp.x - pos.x, exit_wp.y - pos.y
			local wl = math.sqrt(wdx * wdx + wdy * wdy)
			local cos_w = wl > 25 and ((wdx * (exit_goal.x - pos.x) + wdy * (exit_goal.y - pos.y)) / (wl * dist_exit)) or 1
			wp_off = cos_w < 0.5 or eff_exit > dist_exit * 1.6 + 120
		end
		if not at_door and dist_exit <= 1500 and not NPC.IsStunned(hero) and not (roshan_live and roshan_dist < 760)
			and (ep or wp_off
				or (dist_exit <= 1500 and DCSP.stalled(pos, exit_goal, 1.1) and (dist_exit <= 680 or hp > 0.34))
				-- Open-gate rush window (<=12s after backstage opened): commit to the direct push through
				-- the arch instead of A* sideways flip-flop (user: "на выходу покрутился как идиот")
				or (DCSP.run.backstage_since and (t_now - DCSP.run.backstage_since) <= 12 and dist_exit <= 1500)) then
			if not ep then
				ep = {goal = exit_goal, until_t = t_now + 3.0, best = dist_exit, chk_t = t_now}
				DCSP.run.exit_push = ep
				DCSP.log("exit: pushing through the open gate directly", string.format("dist=%.0f", dist_exit))
			end
			if dist_exit < ep.best - 30 then
				ep.best, ep.chk_t = dist_exit, t_now
				ep.until_t = math.max(ep.until_t, t_now + 1.5)
			end
			if t_now - ep.chk_t <= 1.3 then
				DCSP.set_task("backstage")
				if open and DCSP.plates.use_door_mobility then
					DCSP.plates.use_door_mobility(hero, pos, through_pt, dist_exit, DCSP.stalled(pos, exit_goal, 1.1))
				end
				DCSP.move_to(through_pt, false)
				return true
			end
			-- Direct push stuck (real wall in between): let A*/skirt logic handle it for a while
			DCSP.run.exit_push, DCSP.run.exit_push_ban = nil, t_now + 2.5
			DCSP.log("exit: direct push stalled, back to A*", string.format("dist=%.0f", dist_exit))
		end
		if at_door then
			DCSP.run.door_hyst = t_now + 1.5 -- keep the doorway alive for 1.5s so orders don't flap at the boundary
			-- Mark vestibule ONLY once actually crossing the arch (<= 145u), never while still 220u outside in R'shan's reach!
			if dist_exit <= 145 or (not roshan_close and DCSP.run.objectives and DCSP.run.objectives.GetBackstage == true and dist_exit <= 240) then DCSP.run.in_vestibule = true end
			if dist_exit > 1250 then DCSP.run.in_vestibule = nil end
			if roshan_close and dist_exit > 145 and not DCSP.run.in_vestibule then
				DCSP.set_task("backstage")
				DCSP.walk_to(through_pt, false)
				return true
			end
			-- If we already crossed the open curtain before HUD toggles HasClass("Airlock"),
			-- step inward toward ready/grouped allies or a reachable room NPC (never stop at the decorative shrine).
			if #DCSP.fight.enemies(hero, pos, 360) == 0 then
				local _, rpeers, team_c = DCSP.plates.ally_info(hero)
				local inner_tgt = (rpeers[1] and rpeers[1].pos) or nil
				if not inner_tgt and team_c and (team_c - pos):Length2D() > 360
					and (team_c - exit_goal):Length2D() > 950
					and (not DCSP.run.safe or (team_c - DCSP.run.safe):Length2D() > (exit_goal - DCSP.run.safe):Length2D() + 100)
					and DCSP.plates.path_ok(pos, team_c) then
					inner_tgt = team_c
				end
				if not inner_tgt then
					local rn = DCSP.nearest_npc(hero, function(name, n)
						if DCSP.plates.is_old_npc(n) or DCSP.plates.is_bad_npc(n) then return false end
						return name:find(DCSP.NPC_PREFIX, 1, true) == 1 or name == DCSP.SHOPKEEPER
							or name == "npc_dota_dark_carnival_elite_chest" or name:find("door_prize", 1, true) ~= nil
					end, 1600)
					if rn then
						local ro = Entity.GetAbsOrigin(rn)
						if (ro - pos):Length2D() > 180 and DCSP.plates.point_visible(ro) ~= false and DCSP.plates.path_ok(pos, ro) then
							inner_tgt = ro
						end
					end
				end
				if inner_tgt then
					DCSP.set_task("backstage")
					DCSP.walk_to(inner_tgt, false)
					return true
				end
			end
			local plate_done = DCSP.run.objectives and (
				DCSP.run.objectives.StandOnPressurePlate == true
				or (DCSP.run.objectives.GetBackstage == true and DCSP.run.objectives.StandOnPressurePlate == nil)
			)
			local al = DCSP.find_airlock(hero)
			if not plate_done and al and (Entity.GetAbsOrigin(al) - exit_goal):Length2D() < 650 then
				if DCSP.stand_on_plate(hero, exit_goal, 550) then return true end
			end
			-- Prevent plate_go <-> backstage oscillation: never chase a distant/completed plate (e.g. 884u back in arena)
			-- when already standing at the exit doorway! Only step onto active plates within 480u of exit_goal.
			if not plate_done and DCSP.run.plate_spot and (DCSP.run.plate_spot - exit_goal):Length2D() <= 480 and dist_exit <= 520 then
				if DCSP.stand_on_plate(hero, exit_goal, 480) then return true end
			end
			-- Once we have stepped through the exit arch into the vestibule (dist_exit <= 145), remember it
			-- so advancing 400..800u left/forward up to the blue energy barrier isn't pulled back onto exit_goal!
			if dist_exit <= 145 or (not roshan_close and DCSP.run.objectives and DCSP.run.objectives.GetBackstage == true and dist_exit <= 240) then DCSP.run.in_vestibule = true end
			if dist_exit > 1250 then DCSP.run.in_vestibule = nil end
			if dist_exit > 110 and not DCSP.run.in_vestibule then
				DCSP.set_task("backstage")
				-- Open-gate rush: bias hard onto the engine route through the arch right away
				-- (was: fresh A*/skirt every frame — hero vibrated sideways in front of the door).
				if dist_exit <= 1500 and not NPC.IsStunned(hero) then
					if not DCSP.run.exit_push then
						DCSP.run.exit_push = {goal = exit_goal, until_t = DCSP.now() + 3.0, best = dist_exit, chk_t = DCSP.now()}
						DCSP.log("exit: pushing through the open gate directly", string.format("dist=%.0f", dist_exit))
					end
					DCSP.move_to(exit_goal, false)
					return true
				end
				DCSP.walk_to(exit_goal, false)
				return true
			end
			if not plate_done and DCSP.stand_on_plate(hero, exit_goal, 480) then return true end
			-- Inside the backstage curtain waiting for remaining teammates to enter:
			-- stand still calmly instead of running back and forth along the closed vestibule hallway.
			-- As soon as all teammates enter (`run.in_airlock` -> airlock_step) or `inner_tgt` opens above, bot resumes normally.
			DCSP.run.in_vestibule = true
			DCSP.run.barrier_cache, DCSP.run.barrier_locked, DCSP.run.barrier_tgt, DCSP.run.explore_pt = nil, nil, nil, nil
			if NPC.IsRunning(hero) and t_now >= (DCSP.run.curtain_hold_t or 0) then
				DCSP.run.curtain_hold_t = t_now + 0.60
				DCSP.run.last_move, DCSP.run.path = nil, nil
				DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_HOLD_POSITION)
			end
			DCSP.set_task("backstage", "wait")
			return true
		end
		local units = DCSP.ui.fight:Get() and DCSP.fight.enemies(hero, pos, 950) or {}
		-- Check lane threat along the actual A* waypoint direction (NOT straight across a chasm!)
		local lane_threat = 0
		local wp_dist = (exit_wp - pos):Length2D()
		if wp_dist > 1 and #units > 0 then
			local dx, dy = (exit_wp.x - pos.x) / wp_dist, (exit_wp.y - pos.y) / wp_dist
			local check_len = math.min(wp_dist, 720)
			for _, u in ipairs(units) do
				local ux, uy = u.x - pos.x, u.y - pos.y
				local proj = ux * dx + uy * dy
				if proj > -40 and proj < check_len then
					local perp = math.abs(ux * (-dy) + uy * dx)
					if perp < 195 + (u.hull or 24) then
						lane_threat = lane_threat + (u.threat or u.weight or 1)
					end
				end
			end
		end
		local lane_clear = lane_threat <= 3.5
		-- Survival-first through an OPEN gate (user report: 30+ clowns zerged the bot at the crossing, hp 100->16%).
		-- Don't walk/burn straight into a clump camping the lane at low HP: kite toward the exit instead,
		-- the gate does NOT close on us. Only commit when the lane or HP actually allows it.
		local clump_threat = 0
		for _, u in ipairs(units) do
			if DCSP.fight.dist(pos.x, pos.y, u.x, u.y) < 330 then
				clump_threat = clump_threat + (u.threat or u.weight or 1)
			end
		end
		local door_camped = clump_threat >= 5.0 and hp < 0.55
		-- Wide boss arenas can be 2500-4000u across: commit to the open exit when boss is dead or lane is clear,
		-- but never into a camped doorway with hp already falling.
		local boss_done = DCSP.run.boss_killed or DCSP.run.objectives.DefeatBoss == true
		local direct_commit = roshan_live or (not door_camped and (
			(boss_done and hp > 0.34 and (#units == 0 or lane_clear or rush_s > 2.5))
			or (lane_clear and eff_exit <= 4200 and hp > 0.32)
			or (eff_exit <= 860 and hp > 0.28)
			or (eff_exit <= 2200 and hp > 0.36)
			or (rush_s > 2.5 and eff_exit <= 4200 and hp > 0.32)))
		-- FINALE phases: 3 always commits at the door; 2 commits from close range regardless of a camp
		if finale_phase == 3 or (finale_phase == 2 and eff_exit <= 1600 and hp > 0.20) then direct_commit = true end
		-- Hysteresis: once committed (or mid-wall-detour), don't flap back to combat_step every 0.3s
		if direct_commit then
			DCSP.run.rush_commit_until = t_now + 1.4
		elseif not door_camped and hp > 0.32 and (t_now < (DCSP.run.rush_commit_until or 0) or (DCSP.run.walk_detour and t_now < DCSP.run.walk_detour.until_t)) then
			direct_commit = true
		end
		if direct_commit then
			DCSP.sustain(hero)
			local sprint_only = finale_phase >= 3
			-- When R'shan is closing in (< 1400u), NEVER stop to cast spells or swing at creeps: pure sprint to backstage!
			if DCSP.ui.fight:Get() and #units > 0 and not (roshan_live and roshan_dist < 1400) and not sprint_only then
				-- Instant/fast spells, shields (Crimson/Pipe), heals on the move
				if DCSP.fight_step(hero, units, true, true, {kiting = true, max_cp = eff_exit > 480 and 0.22 or 0.05}) then
					DCSP.set_task("backstage")
					return true
				end
				-- Only take a single anti-bodyblock swing if a mob is ACTUALLY in front of our movement vector
				-- (never stop for 3.5s attacking side/rear mobs when we're actually routing around a wall!)
				if finale_phase < 3 and DCSP.stalled(pos, exit_goal, 1.8) and t_now >= (DCSP.run.rush_blk_at or 0) and not NPC.IsStunned(hero) then
					local fdx, fdy = exit_wp.x - pos.x, exit_wp.y - pos.y
					local flen = math.sqrt(fdx * fdx + fdy * fdy)
					if flen > 1 then fdx, fdy = fdx / flen, fdy / flen end
					local blk, bd
					for _, u in ipairs(units) do
						local ux, uy = u.x - pos.x, u.y - pos.y
						local ud = math.sqrt(ux * ux + uy * uy)
						if ud < 155 and ud > 1 and (flen <= 1 or (ux * fdx + uy * fdy) / ud > 0.35)
							and DCSP.clear_line(pos, Vector(u.x, u.y, pos.z)) and (not bd or ud < bd) then
							blk, bd = u, ud
						end
					end
					if blk then
						DCSP.run.rush_blk_at = t_now + 1.4
						DCSP.set_task("backstage")
						DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, blk.npc)
						return true
					end
				end
			end
			DCSP.set_task("backstage")
			if finale_phase >= 2 then DCSP.move_to(exit_goal, false) else DCSP.walk_to(exit_goal, false) end
			return true
		end
		if DCSP.ui.fight:Get() and #units > 0 then
			local rush_pull = math.min(10.0, 5.2 + (eff_exit < 1400 and 2.2 or 0) + math.min(2.6, rush_s * 0.30))
			DCSP.combat_step(hero, units, exit_wp, rush_pull, nil, exit_goal, true)
			DCSP.set_task("backstage")
			return true
		end
		DCSP.set_task("backstage")
		DCSP.walk_to(exit_goal, false)
		return true
	elseif roshan_live and roshan_dist < 760 then
		local esc_pt = DCSP.plates.roshan_escape_pt(pos, nil, roshan_pos)
		if esc_pt then
			DCSP.sustain(hero)
			DCSP.set_task("backstage")
			DCSP.move_to(esc_pt, false)
			return true
		end
	else
		DCSP.run.backstage_since = nil
		DCSP.run.rush_commit_until, DCSP.run.rush_blk_at = nil, nil
		DCSP.run.in_vestibule, DCSP.run.barrier_locked, DCSP.run.door_hyst = nil, nil, nil
		DCSP.run.exit_push, DCSP.run.exit_push_ban = nil, nil
		DCSP.run.gate_hold_since = nil
		DCSP.run.leave_team_since, DCSP.run.leave_clear_since = nil, nil
		DCSP.run.gate_hold_until, DCSP.run.gate_exit_goal = nil, nil
	end
	-- Adaptive exit positioning on Survive stages (auto balance, no user setting):
	-- On easy/safe rooms (healthy HP, manageable crowd), fight actively across the ENTIRE arena for 3★ Cogs & gold
	-- instead of camping AFK next to a closed door 35s early! Pull back early only when low HP, overwhelmed,
	-- or near the end of the clock.
	local hold, hold_exit, hold_left, hunt_reach, corridor_goal, anchor_pull
	if DCSP.ui.objectives:Get() and DCSP.wants("Survive") and not DCSP.wants("DefeatBoss") then
		local left = DCSP.phase_left()
		local exit = left and DCSP.exit_spot(hero)
		if exit then
			hold_exit, hold_left = exit, left
			hold = DCSP.hold_spot(exit, pos)
			if DCSP.run.hold_override and DCSP.now() >= DCSP.run.hold_override.until_t then DCSP.run.hold_override = nil end
			local d = (hold - pos):Length2D()
			local plen = DCSP.path_length(pos, hold)
			local corridor = plen > d * 1.35 and plen > 1200
			local eff_d = math.max(d, plen)
			local speed = math.max(200, NPC.GetMoveSpeed(hero))
			local travel = math.max(1.22 * plen, 1.45 * d) / speed
			local hp_now = DCSP.hp_frac(hero)
			local units = DCSP.ui.fight:Get() and DCSP.fight.enemies(hero, pos, 1050) or {}
			local cw = 0
			for _, u in ipairs(units) do
				if DCSP.fight.dist(pos.x, pos.y, u.x, u.y) <= 650 then
					cw = cw + (u.weight or 1)
				end
			end
			local lim_s = DCSP.engage_limit(hero, hp_now)
			local overwhelmed = (hp_now < 0.72 and cw > lim_s * 1.45) or (cw > lim_s * 2.25)
			local in_danger = hp_now < 0.44 or overwhelmed
			-- Buffer before gate opens: 9s standard (14s when hurt/overwhelmed, 12s in multi-island/long corridors)
			local buf = (in_danger and 14 or (corridor and 12 or 9))
			local flood_raw = left < travel + buf
			local t_fl = DCSP.now()
			-- 3.2s hysteresis stops fight/approach <-> to_exit flip-flopping on island/corridor approaches
			if flood_raw then
				DCSP.run.exit_commit_until = t_fl + 3.2
			elseif DCSP.run.exit_commit_until and (t_fl >= DCSP.run.exit_commit_until or eff_d <= 420) then
				DCSP.run.exit_commit_until = nil
			end
			local flood = flood_raw or (DCSP.run.exit_commit_until ~= nil and left < travel + buf + 4.5)
			if DCSP.ui.optional:Get() and DCSP.carrying_crystal(hero) and DCSP.optional_safe(hero)
				and optional_group_ready(hero, pos) and DCSP.optional_step(hero) then return true end
			if not flood and DCSP.ui.optional:Get() and DCSP.optional_safe(hero)
				and optional_group_ready(hero, pos) and DCSP.optional_step(hero) then return true end
			local leash = left <= 6 and 210 or (flood and (in_danger and 360 or 520) or 2600)
			-- Smooth Rolling Advance: starting at left <= 30s, progressively funnel fights toward the gate
			-- so the hero drifts into position while fighting instead of panic-sprinting in the final 10s.
			local pull_win = in_danger and 34 or 28
			if left <= math.max(10, buf + 3) then
				anchor_pull = 1.35 + (1 - left / math.max(10, buf + 3)) * 1.15
			elseif left <= pull_win then
				anchor_pull = 0.35 + (pull_win - left) / math.max(8, pull_win) * 0.85
			else
				anchor_pull = (in_danger and 0.24) or 0.10
			end
			local hurt = not flood and hp_now < 0.42
			local shrink_t = in_danger and 18 or 11
			local reach = math.max(leash, (left - shrink_t) * speed * 0.78)
			local fighting = (not flood or (left > 10 and d <= 420 and not in_danger)) and #units > 0 and eff_d <= reach
			hunt_reach = (left > 20 and not in_danger) and 5800
				or (left > 12 and math.max(2600, reach) or (left > 8 and 650 or 320))
			if fighting then DCSP.run.progress = nil end
			-- Always gently bias corridor/funnel movement toward exit in the final 28s so we fight TOWARD the door
			if (corridor or left <= 28) and fighting and eff_d > leash then corridor_goal = hold end
			local stuck, closest, slow = false, nil, 0
			local far = eff_d > (flood and leash or reach)
			if far and not hurt and not fighting then stuck, closest, slow = DCSP.stalled(pos, hold, 10) end
			if stuck and #units == 0 and not DCSP.run.hold_override then
				DCSP.run.hold_override = {pos = closest, until_t = DCSP.now() + 12}
				DCSP.run.progress = nil
				DCSP.log("exit hold out of reach, waiting at", string.format("%.0f,%.0f", closest.x, closest.y))
				hold, d, eff_d = closest, (closest - pos):Length2D(), (closest - pos):Length2D()
				far = eff_d > (flood and leash or reach)
			end
			if far and not hurt and not fighting then
				local urgency = flood and math.min(3.5, math.max(1.5, (travel + buf - left) / 4.2)) or (corridor and 1.35 or 1.15)
				if flood then urgency = math.min(4.0, urgency + math.min(1.6, slow / 5.5)) end
				DCSP.set_task("to_exit")
				-- Final doorway commit: within 600u in the last 9s, walk straight into the arch while firing instant spells
				if left <= 9 and eff_d <= 600 then
					if DCSP.ui.fight:Get() and #units > 0 then
						DCSP.fight_step(hero, units, true, true, {kiting = true, max_cp = 0.12})
					end
					DCSP.move_to(hold)
					return true
				end
				-- During exit push on corridors/islands: if no enemy is actually close (< 520u), keep walking smoothly
				-- via walk_to(hold) while casting ranged spells instead of dropping into close-range approach jitter!
				local close_for_exit = false
				if DCSP.ui.fight:Get() and #units > 0 then
					for _, u in ipairs(units) do
						if DCSP.fight.dist(pos.x, pos.y, u.x, u.y) <= 520 then close_for_exit = true break end
					end
				end
				if DCSP.ui.fight:Get() and #units > 0 and close_for_exit then
					DCSP.combat_step(hero, units, DCSP.waypoint(pos, hold), urgency, hold, hold, false)
					return true
				end
				-- No enemies inside 520u: fire spells while advancing straight along the exit route without stalling
				if DCSP.ui.fight:Get() then
					local poke = #units > 0 and units or DCSP.fight.enemies(hero, pos, 1300)
					if #poke > 0 then
						local poke_cp = (left > 5 and hp_now > 0.35) and 0.32 or 0.18
						DCSP.fight_step(hero, poke, true, true, {kiting = true, max_cp = poke_cp})
					end
				end
				if left <= 8 and eff_d <= 650 then DCSP.move_to(hold) else DCSP.walk_to(hold, false) end
				return true
			end
		end
	elseif DCSP.run.survive_boss then
		-- When surviving a truly unkillable Act 1/2 boss clock, only lean toward the exit in the final 14s
		local left = DCSP.phase_left()
		local exit = left and left <= 14 and DCSP.exit_spot(hero)
		if exit then
			hold, hold_exit, hold_left = DCSP.hold_spot(exit), exit, left
			anchor_pull = left <= 7 and 1.75 or 0.75
			if not DCSP.run.survive_exit_log then
				DCSP.run.survive_exit_log = true
				DCSP.dev_log("exit: survive clock", string.format("left=%.1f", left or -1), "leaning to exit")
			end
		else
			DCSP.run.survive_exit_log = nil
		end
	end
	if not DCSP.run.survive_boss then DCSP.run.survive_exit_log = nil end
	-- Open exit / last seconds of a Survive clock: holding the exit beats any "approach" task.
	-- (At exactly 0s the gate opens and the ordinary hold branch may have no `hold` value yet.)
	local hold_urgent = open or (hold ~= nil and hold_left ~= nil and hold_left <= 12)
	-- optional objective first, unless something is already on top of us
	if not hold and DCSP.ui.optional:Get() and DCSP.wants("Survive") and DCSP.optional_safe(hero)
		and optional_group_ready(hero, pos) and DCSP.optional_step(hero) then return true end
	-- On non-timed gauntlet/corridor stages (no Survive / DefeatBoss), keep advancing toward exit/hint while fighting
	-- NEVER pull toward the closed exit during active Big Top Brawl (bonus_player_battle) — fight across the whole arena!
	local is_brawl = (DCSP.run.encounter == "bonus_player_battle") and not open
		and not DCSP.run.brawl_done and not DCSP.side.brawl_done
		and (DCSP.run.brawl_state ~= nil and DCSP.run.brawl_state.started == true and not DCSP.run.brawl_state.done)
	local push_goal = corridor_goal
	local push_src = corridor_goal and "corridor" or nil
	if not is_brawl and not push_goal and DCSP.ui.objectives:Get() and not DCSP.wants("Survive") and not DCSP.wants("DefeatBoss") then
		if open and DCSP.run.arrow then
			push_goal, push_src = DCSP.run.arrow, "arrow"
		else
			push_goal = DCSP.hint_spot(hero)
			push_src = push_goal and "hint" or nil
			if not push_goal and not DCSP.run.timed_stage then
				push_goal = DCSP.exit_spot(hero)
				push_src = push_goal and "exit" or nil
			end
		end
	end
	if push_src and DCSP.run.push_log_sig ~= push_src then
		DCSP.run.push_log_sig = push_src
		DCSP.dev_log("stage: push goal", push_src,
			string.format("open=%s timed=%s task=%s", tostring(open), tostring(DCSP.run.timed_stage), tostring(DCSP.run.task)))
	elseif not push_src then
		DCSP.run.push_log_sig = nil
	end
	local enc_l = (DCSP.run.encounter or ""):lower()
	-- ringmaster = King of Puppets room; "king" catches combat_king-style slugs for the same boss
	local is_boss_enc = enc_l:find("boss", 1, true) ~= nil or enc_l:find("cogliacci", 1, true) ~= nil
		or enc_l:find("automaton", 1, true) ~= nil or enc_l:find("puppet", 1, true) ~= nil
		or enc_l:find("finale", 1, true) ~= nil or enc_l:find("ringmaster", 1, true) ~= nil
		or enc_l:find("king", 1, true) ~= nil
	local live_boss, live_boss_pos, live_boss_inv = nil, nil, false
	if not open and not DCSP.run.boss_killed then
		live_boss, live_boss_pos, live_boss_inv = DCSP.spot.find_any_boss(hero, pos)
	end
	local is_boss_stage = (not open and not DCSP.run.boss_killed)
		and (DCSP.wants("DefeatBoss") or DCSP.run.had_boss_obj or DCSP.spot.boss ~= nil or live_boss ~= nil or is_boss_enc)
	-- While holding the exit with enemies around, never run out for a healing cube: the door area
	-- is where the whole crowd is. Only pick up when the position is not under threat.
	local exit_hold_danger = false
	if DCSP.backstage_open() then
		local door0 = DCSP.run.arrow or DCSP.exit_spot(hero, true)
		if door0 and (door0 - pos):Length2D() <= 900 and #DCSP.fight.enemies(hero, pos, 1800) > 0 then
			exit_hold_danger = true
		end
	end
	-- Urgent low-HP healing cube / orb grab on boss stages (even when Loot Boss Coins is off!)
	if is_boss_stage and not exit_hold_danger then
		local hp_low = DCSP.hp_frac(hero)
		if hp_low < 0.46 then
			local hdrop, hinfo = DCSP.nearest_pickup(hero, 2400, {fast = true, safe_only = true, heal_priority = true, heal_only = true, hp_thresh = 0.62, include_physical = true})
			if hdrop and hinfo then
				local in_spot_ok = (not DCSP.spot.active) or DCSP.spot.point_inside(hinfo.pos.x, hinfo.pos.y, 44)
				local hugs = DCSP.fight.enemies(hero, pos, 280)
				if in_spot_ok and #hugs == 0 then
					if DCSP.ui.fight:Get() then
						local poke_h = DCSP.fight.enemies(hero, pos, 1100)
						if #poke_h > 0 then DCSP.fight_step(hero, poke_h, true, true, {kiting = true, max_cp = 0.16}) end
					end
					if DCSP.plates.approach_pickup(hero, hdrop, hinfo, 3.2) then return true end
				end
			end
		end
	end
	-- Mid-fight boss coin pickup DISABLED (bug: robbed boss DPS, got the hero killed).
	-- Coins don't despawn — the post-kill sweep above collects them.
	-- On boss stages the LC arena is a distraction: full damage on the boss + dodging its
	-- attacks matters more than stacking next to the Legion Commander.
	local legion = (not open and not is_brawl and not is_boss_stage) and allied_legion(hero, 2400) or nil
	local legion_pos = legion and Entity.GetAbsOrigin(legion) or nil
	local left_now = DCSP.phase_left()
	local exit_priority = open or DCSP.run.exit_commit_until ~= nil or (left_now ~= nil and left_now <= 12)
	-- Incomplete outpost: generic combat must not pull us away forever. While it is safe
	-- enough to hold a capture (optional_safe allows a wider crowd near objectives), resume it
	-- BEFORE the generic fight branch below.
	if DCSP.ui.optional:Get() and not exit_priority and not open and DCSP.run.outpost_goal then
		local op = DCSP.run.outpost_goal
		if not (Entity.IsEntity(op) and Entity.IsAlive(op)) or DCSP.outpost_done(op) then
			DCSP.run.outpost_goal = nil
		else
			local op_pos = Entity.GetAbsOrigin(op)
			if op_pos and (op_pos - pos):Length2D() <= 1200 and DCSP.optional_safe(hero)
				and optional_group_ready(hero, op_pos) then
				if DCSP.optional_step(hero) then return true end
			end
		end
	end
	local legion_ult, legion_ult_r, legion_ready = false, 700, false
	if legion and not exit_priority then
		legion_ult, legion_ult_r, legion_ready = legion_ult_state(legion, DCSP.now())
	end
	-- Active Gladiators Unite arenas are detected by the ally buff (they are placed at the cast
	-- point, not on the LC). Follow the nearest buffed ally, not the LC's movement.
	local arena_pt, arena_inside = nil, false
	if not exit_priority and not is_boss_stage then
		arena_pt, arena_inside = legion_arena_pt(hero, legion)
	end
	local arena_mem = (legion_arena_last.pt and DCSP.now() < legion_arena_last.until_t) and legion_arena_last.pt or nil
	if not legion_ult and not arena_pt then legion_arena_last.pt, legion_arena_last.until_t = nil, 0 end
	local legion_zone = arena_pt or (legion_ult and (arena_mem or legion_pos)) or nil
	local close_foes = DCSP.fight.enemies(hero, pos, 720)
	local in_danger = #close_foes > 0
	local zone_dist = legion_zone and (legion_zone - pos):Length2D() or math.huge
	-- Do not spend the fight running to the LC/arena: if monsters are already on top of us,
	-- only step into the zone when it is right next to us.
	local can_run_zone = legion_zone ~= nil and zone_dist <= 1200 and (not in_danger or zone_dist <= 450)
	-- Share the active allied arena with hero-specific behaviours (a tank would otherwise chase
	-- a captain out of it). Exit priority clears it: running for the open door always wins.
	DCSP.shared.legion_arena = (legion_zone and not exit_priority and (arena_inside or can_run_zone)) and {
		x = legion_zone.x, y = legion_zone.y,
		r = math.max(150, (legion_ult_r or 700) - 90),
		until_t = DCSP.now() + 0.35,
	} or nil
	if legion_zone and not exit_priority and (arena_inside or can_run_zone) then
		local inside = arena_inside
		if not inside and arena_pt == nil then
			inside = zone_dist <= math.max(120, legion_ult_r - 120)
		end
		if not inside then
			if DCSP.ui.fight:Get() then
				local zone_units = DCSP.fight.enemies(hero, pos, 900)
				if #zone_units > 0 then DCSP.fight_step(hero, zone_units, true, true, {kiting = true, max_cp = 0.20}) end
			end
			DCSP.set_task("fight", "legion zone")
			DCSP.walk_to(legion_zone, false)
			return true
		end
	end
	if DCSP.ui.fight:Get() then
		-- Boss & Brawl arenas are wide spaces: engage up to 3400u directly before dropping to map-wide hunt!
		local raw_units = DCSP.fight.enemies(hero, pos, (is_boss_stage or is_brawl) and 3400 or 1400)
		local units, has_reach = DCSP.spot.filter_reachable(pos, raw_units, DCSP.now())
		if #units > 0 and (has_reach or not is_boss_stage) then
			DCSP.run.combat_since = DCSP.run.combat_since or DCSP.now()
			if push_goal and (push_goal - pos):Length2D() > 280 then
				local p_pull = corridor_goal and 1.15 or 1.45
				local cs0 = os.clock()
				local cs_ok = DCSP.combat_step(hero, units, DCSP.waypoint(pos, push_goal), p_pull, nil, push_goal)
				local csms = (os.clock() - cs0) * 1000
				DCSP.perf_add("combat_step_push", csms)
				if cs_ok then return true end
			else
				-- On killable boss stages, NEVER drift toward the exit — keep full aggression on the boss!
				local eff_hold = (is_boss_stage and not DCSP.run.survive_boss) and nil or hold
				local eff_pull = (is_boss_stage and not DCSP.run.survive_boss) and nil or anchor_pull
				local follow_ok = legion_ready and not in_danger and legion_pos
					and (legion_pos - pos):Length2D() <= 900
				local anchor_zone = legion_zone and (arena_inside or can_run_zone) or nil
				local leg_anchor = anchor_zone or (follow_ok and legion_pos) or nil
				if leg_anchor and (not is_boss_stage or (leg_anchor - pos):Length2D() <= 1000) then
					eff_hold = leg_anchor
					local strong_zone = anchor_zone ~= nil and (arena_inside or zone_dist <= 450)
					eff_pull = strong_zone and 1.6 or math.max(eff_pull or 0, 0.9)
				end
				local cs0 = os.clock()
				local cs_ok = DCSP.combat_step(hero, units, nil, eff_pull, eff_hold)
				local csms = (os.clock() - cs0) * 1000
				DCSP.perf_add("combat_step", csms)
				if cs_ok then return true end
			end
		else
			DCSP.run.combat_since = nil
		end
	end
	-- Never idle on the last pre-round pad / at the door after the button room: run into the
	-- arena center (usually the pre-boss room, where the boss/objective appears a moment later).
	local center_until = (DCSP.run.plate_done_at and DCSP.run.plate_done_at <= DCSP.now()
		and DCSP.now() - DCSP.run.plate_done_at <= 45) and (DCSP.run.plate_done_at + 45) or nil
	if center_until and not exit_priority and not open and not is_brawl and not DCSP.run.in_airlock
		and not DCSP.run.survive_boss and not DCSP.wants("StandOnPressurePlate")
		and #DCSP.fight.enemies(hero, pos, 3200) == 0 then
		local amid = DCSP.spot.arena_center(hero, pos) or DCSP.hint_spot(hero)
		if amid and (amid - pos):Length2D() > 180 then
			DCSP.set_task("plate_go", "arena")
			-- re-issue at most every 1.3s: other systems overwrite last_move and the hero
			-- would otherwise stand still at the entrance (user report).
			if DCSP.now() >= (DCSP.run.arena_walk_next or 0) then
				DCSP.run.arena_walk_next = DCSP.now() + 1.3
				DCSP.walk_to(amid, false)
			end
			return true
		end
		DCSP.run.plate_done_at = nil
	end
	if not exit_priority and not open and not is_brawl then
		if arena_inside then
			-- Already inside an active arena: hold it, fighting whatever is in reach.
			DCSP.sustain(hero)
			DCSP.set_task("fight", "legion zone")
			return true
		elseif legion_zone and can_run_zone then
			local inside = arena_pt == nil and zone_dist <= math.max(120, legion_ult_r - 120)
			if not inside then
				DCSP.set_task("fight", "legion zone")
				DCSP.walk_to(legion_zone, false)
				return true
			end
			DCSP.sustain(hero)
			DCSP.set_task("fight", "legion zone")
			return true
		elseif legion_ready and legion_pos and not in_danger
			and (legion_pos - pos):Length2D() <= 900 then
			if (legion_pos - pos):Length2D() > 500 then
				DCSP.set_task("hunt", "legion ready")
				DCSP.walk_to(legion_pos, false)
				return true
			end
		elseif legion_pos and not in_danger and #DCSP.fight.enemies(hero, pos, 900) == 0
			and (legion_pos - pos):Length2D() > 650 and (legion_pos - pos):Length2D() <= 1200 then
			DCSP.set_task("hunt")
			DCSP.walk_to(legion_pos)
			return true
		end
	end
	-- Quiet room button/plate pickup: includes penultimate / pre-boss 4-button rooms when no enemies have spawned yet!
	-- NEVER run pre-round start-button fallback after any minigame has already finished or while Big Top Brawl is active!
	-- DefeatBoss stages have NO pressure-plate objective: never stand/wait on star pads silently there.
	-- (User report: hero idled at the boss-room door 10+ seconds while Nav built and buttons/ready kept saying "wait".)
	local quiet_no_enemies = #DCSP.fight.enemies(hero, pos, 3200) == 0
	local enc_low = (DCSP.run.encounter or ""):lower()
	local bonus_done = DCSP.run.brawl_done or DCSP.side.brawl_done or DCSP.side.mbox_done or DCSP.side.cannon_done or DCSP.side.globe_done or DCSP.side.uni_done or DCSP.side.rope_done
	local pads_allowed = DCSP.wants("StandOnPressurePlate") or not DCSP.wants("DefeatBoss")
	local may_have_start_pads = pads_allowed and (not bonus_done) and (not is_brawl) and (is_boss_stage or DCSP.wants("StandOnPressurePlate")
		or enc_low:find("^bonus_") ~= nil or enc_low:find("finale", 1, true) ~= nil
		or enc_low:find("stage_3", 1, true) ~= nil or enc_low:find("act2_3", 1, true) ~= nil)
	if pads_allowed and (not is_boss_stage or open or quiet_no_enemies) and DCSP.ui.objectives:Get() and (not DCSP.wants("Survive") or (hold_left and hold_left <= 4)) then
		local _, rpeers, team_c = DCSP.plates.ally_info(hero)
		if #rpeers > 0 and (open or (not bonus_done and not is_brawl)) then
			if open then
				local rp_d = (rpeers[1].pos - pos):Length2D()
				if rp_d > 520 then
					DCSP.set_task("backstage")
					DCSP.walk_to(rpeers[1].pos, false)
					return true
				end
				if DCSP.stand_on_plate(hero, rpeers[1].pos, 520) then return true end
			else
				if DCSP.stand_on_plate(hero) then return true end
				if DCSP.sready.step(hero, "plate", rpeers[1].pos, {rect_ok = true, quad_ok = true}) then return true end
			end
		elseif quiet_no_enemies and not open and not bonus_done and not is_brawl then
			-- Search for a fresh 2x2 / 4-button cluster ahead (even when all 4 bots are still grouped at the entrance!)
			local team_ahead = team_c and (team_c - pos):Length2D() > 500
			if may_have_start_pads or team_ahead then
				local cl_anchor = team_ahead and team_c or (DCSP.hint_spot(hero) or DCSP.run.arrow or pos)
				local cl = DCSP.plates.find_cluster(hero, cl_anchor, 4200, DCSP.run.stage_start_pos, 680)
				if #cl >= 3 and (may_have_start_pads or (team_c and (cl[1] - team_c):Length2D() <= 750)) then
					if DCSP.stand_on_plate(hero) then return true end
					if DCSP.sready.step(hero, "plate", cl[1], {rect_ok = true, quad_ok = true}) then return true end
				end
			end
			-- Wide 4-corner or 2x2 start button room without ready modifiers yet (e.g. penultimate fight / Brawl)
			if DCSP.sready.step(hero, "plate", team_c, {strict = true, rect_ok = true, quad_ok = may_have_start_pads}) then return true end
		end
	end
	if DCSP.ui.objectives:Get() and open and (DCSP.wants("GetBackstage") or (DCSP.run.arrow and not DCSP.wants("Survive") and not DCSP.wants("DefeatBoss"))) then
		if DCSP.run.arrow then
			if (DCSP.run.arrow - pos):Length2D() > 250 then
				DCSP.set_task("backstage")
				DCSP.walk_to(DCSP.run.arrow)
				return true
			end
			return DCSP.stand_on_plate(hero)
		end
	end
	if DCSP.ui.objectives:Get() and DCSP.wants("OpenEliteChest") then
		local chest = DCSP.nearest_npc(hero, function(name, n)
			return name == "npc_dota_dark_carnival_elite_chest"
				and not NPC.HasModifier(n, "modifier_dark_carnival_teleport_then_delete")
		end)
		if chest then
			DCSP.set_task("chest")
			local cd = (Entity.GetAbsOrigin(chest) - pos):Length2D()
			local cs = NPC.GetAbility(hero, "ability_dark_carnival_open_chest")
				or NPC.GetAbility(hero, "ability_dark_carnival_channel_chest")
				or NPC.GetAbility(hero, "ability_dark_carnival_channel_outpost")
				or NPC.GetAbility(hero, "ability_capture")
			if cd <= 360 and cs and Ability.IsCastable(cs, NPC.GetMana(hero)) then
				Ability.CastTarget(cs, chest, false, DCSP.ext.enabled(), true, DCSP.TAG)
			else
				DCSP.talk_to(chest)
			end
			return true
		end
	end
	if not hold and DCSP.ui.optional:Get() and DCSP.wants("Survive") and DCSP.optional_step(hero) then return true end
	if DCSP.sustain(hero) then return true end
	if DCSP.ui.fight:Get() then
		local hp_l = DCSP.hp_frac(hero)
		local mp_l = DCSP.plates.mana_frac(hero)
		local need_res = hp_l < 0.72 or mp_l < 0.50
		-- When healthy (full HP/MP), ONLY grab high-value drops (life/affix/tome/coin) right along our path
		-- BEFORE hunting the next creep pack — never wander backwards for heal orbs or distant crates!
		if not DCSP.spot.active then
			local p_opts = {
				safe_only = true,
				include_physical = true,
				coins_only = not need_res,
				exit_pos = hold or hold_exit,
			}
			local drop, dinfo = DCSP.nearest_pickup(hero, need_res and 850 or 460, p_opts)
			if drop and not yield_hp_orb(hero, drop, dinfo) and DCSP.plates.approach_pickup(hero, drop, dinfo, 3.0) then
				return true
			end
			if need_res then
				local crate = DCSP.nearest_npc(hero, function(name) return name == "npc_dota_crate" or name == "npc_dota_vase" end, 620)
				if crate then
					DCSP.set_task("pickup")
					if not (DCSP.run.last_move and DCSP.run.last_move.attack_target == crate) then
						DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, crate)
						DCSP.run.last_move = {attack_target = crate, pos = Entity.GetAbsOrigin(crate), until_t = DCSP.now() + 3}
					end
					return true
				end
			end
		end
		-- nothing close: go after the enemy cheapest to reach and fight (map-wide 16000u on boss stages so
		-- distant bosses are ALWAYS detected instead of dropping into AFK "reposition"!).
		local t_now = DCSP.now()
		local fresh_stage = (t_now - (DCSP.run.stage_start_at or 0)) < 7.0
		local hunt_r = is_boss_stage and 16000 or (fresh_stage and 2400 or 9000)
		local raw_far = DCSP.fight.enemies(hero, pos, hunt_r)
		local far, far_reach = DCSP.spot.filter_reachable(pos, raw_far, t_now)
		local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
		local prev_rm = fresh_stage and DCSP.run.prev_room_pos or nil
		local cur_exit = fresh_stage and DCSP.exit_spot(hero) or nil
		local my_exit_d = cur_exit and DCSP.fight.dist(pos.x, pos.y, cur_exit.x, cur_exit.y) or nil
		local my_prev_d = prev_rm and DCSP.fight.dist(pos.x, pos.y, prev_rm.x, prev_rm.y) or nil
		local target, target_pack, best = nil, 0, math.huge
		if not DCSP.spot.active and (far_reach or not is_boss_stage) then
			local pack_buckets
			if not is_boss_stage and #far > 16 then
				pack_buckets = {}
				for i = 1, #far do
					local o = far[i]
					local bk = math.floor(o.x / 700) * 65536 + math.floor(o.y / 700)
					local bl = pack_buckets[bk]
					if not bl then bl = {}; pack_buckets[bk] = bl end
					bl[#bl + 1] = o
				end
			end
			for _, u in ipairs(far) do
				-- On the first 7s after ui_notification 0, ignore straggler enemies lingering in the previous room behind us
				local du = DCSP.fight.dist(pos.x, pos.y, u.x, u.y)
				local behind_prev = false
				if fresh_stage and du > 1050 then
					if cur_exit and my_exit_d and DCSP.fight.dist(u.x, u.y, cur_exit.x, cur_exit.y) > my_exit_d + 950 then
						behind_prev = true
					elseif prev_rm and my_prev_d and DCSP.fight.dist(u.x, u.y, prev_rm.x, prev_rm.y) + 600 < my_prev_d then
						behind_prev = true
					end
				end
				-- holding the exit: keep hunting widely early; tighten smoothly as the door is about to open
				if not behind_prev and (not hold or DCSP.fight.dist(hold.x, hold.y, u.x, u.y) <= (hunt_reach or 1800)) then
					local pack = 0
					if not is_boss_stage then
						local ux, uy = u.x, u.y
						if pack_buckets then
							local bx0, by0 = math.floor(ux / 700), math.floor(uy / 700)
							for bdx = -1, 1 do
								for bdy = -1, 1 do
									local bl = pack_buckets[(bx0 + bdx) * 65536 + (by0 + bdy)]
									if bl then
										for bi = 1, #bl do
											local o = bl[bi]
											local odx, ody = ux - o.x, uy - o.y
											if odx * odx + ody * ody < 490000 then pack = pack + o.weight end
										end
									end
								end
							end
						else
							for _, o in ipairs(far) do
								local odx, ody = ux - o.x, uy - o.y
								if odx * odx + ody * ody < 490000 then pack = pack + o.weight end
							end
						end
					end
					local elite_bonus = 0
					if is_boss_stage and DCSP.fight.is_captain_or_above(u) then
						-- Boss room: captains and the boss are equal priority; distance decides.
						elite_bonus = 600
					end
					local score = du + 500 * pack - elite_bonus
					if score < best then target, target_pack, best = u, pack, score end
				end
			end
		end
		if target and not hold_urgent then
			local tvec = Vector(target.x, target.y, pos.z)
			if DCSP.stalled(pos, tvec, 2.8) then
				DCSP.spot.mark_bad_target(target.npc, t_now, 9)
				DCSP.log("unreachable hunt target skipped", target.name or "?")
			else
				-- a plain walk: the fight loop picks the target and the spacing once they're in sight
				local label = (is_boss_stage and target.big) and "approach" or (target_pack > DCSP.engage_limit(hero, hp) and "pull" or "hunt")
				DCSP.set_task(label)
				DCSP.walk_to(tvec)
				return true
			end
		end
		-- Boss arena with no immediately targetable enemy:
		--  1) If a live boss exists anywhere on the map (even far away or temporarily invulnerable),
		--     advance smoothly toward it so we engage the instant it is in range/vulnerable!
		--  2) If the boss hasn't spawned yet after entering the room, walk straight to the TRUE arena center
		--     (`spot.arena_center`) to trigger boss spawn immediately instead of standing AFK at the door!
		if is_boss_stage and not DCSP.spot.active and not hold_urgent then
			if live_boss_pos then
				local db = (live_boss_pos - pos):Length2D()
				local stand_off = live_boss_inv and 420 or math.max(180, (NPC.GetAttackRange(hero) or 150) - 40)
				if db > stand_off + 70 then
					-- Boss still alive & far: advance to the arena CENTER (roughly), not straight at a
					-- boss that might sit behind walls/chasm/fog — entering the room is what triggers the fight.
					local dest_b = nil
					if db > 1400 then
						local mid_b = DCSP.spot.arena_center(hero, pos)
						if mid_b then dest_b = DCSP.spot.snap_walkable(mid_b, 320) or mid_b end
					end
					dest_b = dest_b or DCSP.spot.snap_walkable(live_boss_pos, 320) or live_boss_pos
					DCSP.set_task("approach")
					DCSP.walk_to(dest_b)
					return true
				end
			end
			local mid = DCSP.spot.arena_center(hero, pos)
			if mid and (mid - pos):Length2D() > 240 then
				DCSP.set_task("approach")
				-- re-issue at most every 1.3s: NPC.IsRunning flickers and other systems overwrite last_move,
				-- which used to leave the hero silently standing at the door. (user report: AFK at boss entrance)
				if (DCSP.now() or 0) >= (DCSP.run.boss_walk_next or 0) then
					DCSP.run.boss_walk_next = DCSP.now() + 1.3
					DCSP.walk_to(mid)
				end
				return true
			end
			-- Boss door is open but nothing targetable yet and arena_center found nothing:
			-- DO NOT stand AFK at the entrance — push INTO the room along the most open direction
			-- away from where we came from. Entering the arena is what actually triggers the spawn.
			local base_p = DCSP.run.airlock_entry or DCSP.run.prev_room_pos or DCSP.run.stage_start_pos
			local base_a = nil
			if base_p then
				local ax, ay = pos.x - base_p.x, pos.y - base_p.y
				local al = math.sqrt(ax * ax + ay * ay)
				if al > 1 then base_a = math.atan(ay / al, ax / al) end
			end
			local angles = base_a
				and {base_a, base_a + 0.55, base_a - 0.55, base_a + 1.1, base_a - 1.1, base_a + 1.65, base_a - 1.65, base_a + 2.2, base_a - 2.2}
				or {0, 0.7, -0.7, 1.4, -1.4, 2.1, -2.1, 3.0, -3.0}
			for _, a in ipairs(angles) do
				local step_pt = Vector(pos.x + math.cos(a) * 750, pos.y + math.sin(a) * 750, pos.z)
				if (not GridNav.IsTraversable) or GridNav.IsTraversable(step_pt) then
					DCSP.set_task("approach")
					DCSP.walk_to(step_pt)
					return true
				end
			end
			DCSP.log("boss: no walkable entry direction found — pushing straight in")
			local fwd = base_a and Vector(pos.x + math.cos(base_a) * 650, pos.y + math.sin(base_a) * 650, pos.z) or nil
			if fwd then
				DCSP.set_task("approach")
				DCSP.walk_to(fwd)
				return true
			end
			DCSP.set_task("reposition")
			return true
		end
		if DCSP.spot.active then
			-- The safe circle is out there: order the walk INTO it, never just flip the task and stand.
			-- (user report: stood AFK while the circle was on the ground)
			if DCSP.spot.best and not DCSP.spot.point_inside(pos.x, pos.y, 40) then
				local dest = DCSP.spot.safe_point_in(DCSP.spot.best, DCSP.spot.best.x, DCSP.spot.best.y, pos.z, DCSP.now())
				if dest and (dest - pos):Length2D() > 60 then
					DCSP.set_task("spotlight_in")
					DCSP.walk_to(dest)
					return true
				end
			end
			DCSP.set_task("spotlight_in")
			return true
		end
		if hold then
			local min_roam_t = 10
			-- Boss stages keep the door shut until the boss spawns; walking to the room center
			-- accelerates the spawn (user report) — never stand AFK at the gate on a boss stage.
			if (is_boss_enc or DCSP.wants("DefeatBoss")) and not hold_urgent and #DCSP.fight.enemies(hero, pos, 3400) == 0 then
				local bmid2 = DCSP.spot.arena_center(hero, pos)
				if bmid2 and (bmid2 - pos):Length2D() > 300 then
					DCSP.set_task("approach")
					DCSP.walk_to(bmid2)
					return true
				end
			end
			-- Don't stand AFK at the closed door when healthy and plenty of time remains:
			-- do optional objectives, grab pickups/crates, or go help teammates fighting in the arena!
			if DCSP.ui.optional:Get() and DCSP.carrying_crystal(hero) and DCSP.optional_safe(hero)
				and optional_group_ready(hero, pos) and DCSP.optional_step(hero) then
				return true
			end
			if hp >= 0.48 and hold_left and hold_left > min_roam_t then
				if hold_left > min_roam_t + 3 and DCSP.ui.optional:Get() and DCSP.optional_safe(hero)
					and optional_group_ready(hero, pos) and DCSP.optional_step(hero) then
					return true
				end
				if not DCSP.spot.active then
					local need_r2 = hp < 0.72 or DCSP.plates.mana_frac(hero) < 0.50
					local far_drop, fdinfo = DCSP.nearest_pickup(hero, need_r2 and 1200 or 720, {
						safe_only = true,
						include_physical = true,
						coins_only = not need_r2,
						exit_pos = hold,
					})
					if far_drop and fdinfo and (fdinfo.pos - hold):Length2D() <= (hunt_reach or 2200) then
						if not yield_hp_orb(hero, far_drop, fdinfo)
							and DCSP.plates.approach_pickup(hero, far_drop, fdinfo, 3.2) then return true end
					end
					-- Prioritize roaming toward active fighting teammates (where waves spawn) BEFORE breaking crates!
					if hold_left > min_roam_t + 3 then
						local peers, _, team_c = DCSP.plates.ally_info(hero)
						local roam = team_c or (peers[1] and peers[1].pos)
						local mspd = math.max(220, NPC.GetMoveSpeed(hero) or 320)
						local max_back = (hold_left - 9) * mspd * 0.62
						if roam and (roam - pos):Length2D() > 520 and (roam - hold):Length2D() <= max_back then
							DCSP.set_task("hunt")
							DCSP.walk_to(roam)
							return true
						end
					end
					local crate_r = need_r2 and 900 or 360
					local far_crate = DCSP.nearest_npc(hero, function(name) return name == "npc_dota_crate" or name == "npc_dota_vase" end, crate_r)
					if far_crate and (Entity.GetAbsOrigin(far_crate) - hold):Length2D() <= (hunt_reach or 2200) then
						DCSP.set_task("pickup")
						if not (DCSP.run.last_move and DCSP.run.last_move.attack_target == far_crate) then
							DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, far_crate)
							DCSP.run.last_move = {attack_target = far_crate, pos = Entity.GetAbsOrigin(far_crate), until_t = DCSP.now() + 3}
						end
						return true
					end
				end
			end
			-- Standing on the defended point must not mean "stop playing the game":
			-- cast ranged spells/items without issuing a single movement order.
			local hold_units = DCSP.fight.enemies(hero, pos, 1300)
			if #hold_units > 0 and DCSP.fight_step(hero, hold_units, true, true, {kiting = true, max_cp = 0.30}) then
				DCSP.set_task("hold")
				return true
			end
			local wait_pt = (hold_left and hold_left <= 6 and hold_exit) and hold_exit or hold
			local tol = (hold_left and hold_left <= 8) and 130 or 200
			DCSP.set_task("hold")
			if (hp >= 0.45 or (hold_left and hold_left <= 12)) and (wait_pt - pos):Length2D() > tol then
				DCSP.walk_to(wait_pt)
			end
			return true
		end
		-- Corridor / gauntlet / post-boss fallback: when no visible mobs remain, walk ahead to exit / spawn next wave
		-- (NEVER walk to the closed exit during active Big Top Brawl PvP!)
		-- If the gate is open but the exit indicator is fogged/missing, follow ready allies (they walk it).
		local ally_lead = nil
		if open then
			local _, rpeers_g = DCSP.plates.ally_info(hero)
			ally_lead = rpeers_g and rpeers_g[1] and rpeers_g[1].pos or nil
		end
		local nav_goal = (open and (DCSP.run.arrow or DCSP.exit_spot(hero, true) or ally_lead))
			or ((not is_brawl) and DCSP.ui.objectives:Get() and (open or not DCSP.wants("DefeatBoss")) and (DCSP.exit_spot(hero, true) or DCSP.hint_spot(hero)))
			or (open and ally_lead)
			or ((not is_brawl) and DCSP.hint_spot(hero))
			or nil
		if is_brawl and not nav_goal then
			local bmid = DCSP.sready.find_room_origin(hero, "brawl") or DCSP.spot.arena_center(hero, pos)
			if bmid and (bmid - pos):Length2D() > 260 then
				DCSP.set_task("sideshow", "brawl roam")
				DCSP.walk_to(bmid)
				return true
			end
		end
		if nav_goal and (nav_goal - pos):Length2D() > 260 then
			DCSP.set_task("to_exit")
			DCSP.walk_to(nav_goal, true)
			return true
		end
		-- Pre-round start button / plate fallback when room is quiet, exit is STILL closed, and a button/quad/ready peer is visible
		if DCSP.ui.sideshows:Get() and not open and not is_brawl and not bonus_done
			and DCSP.sready.step(hero, "start", nil, {strict = true, rect_ok = true, quad_ok = true}) then
			return true
		end
		-- If a boss/penultimate room hasn't started yet (0 enemies, gate closed) and buttons are still ahead in fog,
		-- step forward toward the arena center / hint instead of idling at the entrance!
		if not open and not is_brawl and not hold_urgent and #DCSP.fight.enemies(hero, pos, 3200) == 0 and (DCSP.wants("DefeatBoss") or DCSP.wants("StandOnPressurePlate") or is_boss_enc) then
			local amid = DCSP.hint_spot(hero) or DCSP.spot.arena_center(hero, pos)
			if amid and (amid - pos):Length2D() > 280 then
				DCSP.set_task("plate_go")
				DCSP.walk_to(amid, false)
				DCSP.log("boss: anti-afk -> stepping into the room", string.format("%.0f,%.0f", amid.x, amid.y))
				return true
			end
		end
	end
	-- Absolute last resort (DefeatBoss pending, quiet room, every branch above declined):
	-- NEVER stand at the door — shove into the room along the entry direction.
	if DCSP.wants("DefeatBoss") and not hold_urgent and #DCSP.fight.enemies(hero, pos, 3200) == 0 and not DCSP.backstage_open() then
		local push = DCSP.spot.arena_center(hero, pos) or DCSP.hint_spot(hero)
		if push and (push - pos):Length2D() > 80 then
			DCSP.set_task("approach")
			DCSP.walk_to(push, false)
			DCSP.log("anti-afk failsafe: no branch matched, forcing entry step")
			return true
		end
	end
	DCSP.set_task("idle")
	return false
end

-- Dead with a life left, the mode lets us pick where to come back (dark_carnival_respawn).
-- Always prefers teleporting close to the stage EXIT (open door, exit hold, direction hint, or the
-- forward-most living ally), stepping back progressively if the server rejects a spot near a closed gate.
local REVIVE_RINGS = {0, 260, 560, 950, 1450, 2100, 2900, 3600}
local function revive_goal(hero)
	if DCSP.run.arrow then return DCSP.run.arrow, true end
	local exit = DCSP.exit_spot(hero)
	if exit then
		if DCSP.backstage_open() then return exit, true end
		return (DCSP.run.hold and DCSP.run.hold.pos) or DCSP.hold_spot(exit) or exit, false
	end
	if DCSP.run.hold and DCSP.run.hold.pos then return DCSP.run.hold.pos, false end
	local hint = DCSP.hint_spot(hero)
	if hint then return hint, false end
	if DCSP.spot.active and DCSP.spot.best then return DCSP.spot.best, false end
	return nil, false
end

local function revive_spot(hero, center, rings, goal, goal_w, units)
	units = units or DCSP.fight.enemies(hero, center, 4500)
	local best, best_c
	local z = center.z or Entity.GetAbsOrigin(hero).z
	for _, r in ipairs(rings) do
		for _, a in ipairs(r == 0 and {0} or DCSP.RING) do
			local x, y = center.x + math.cos(a) * r, center.y + math.sin(a) * r
			if GridNav.IsTraversable(Vector(x, y, z)) and not DCSP.shared.blocked_at(x, y) then
				local c = DCSP.closed_cost(x, y, z)
				if DCSP.shared.danger_at then c = c + (DCSP.shared.danger_at(x, y) or 0) * 5 end
				for _, u in ipairs(units) do
					local d = DCSP.fight.dist(x, y, u.x, u.y)
					if d < 950 then c = c + (u.weight or 1) * (950 - d) / 340 end
				end
				if goal then c = c + DCSP.fight.dist(x, y, goal.x, goal.y) / (goal_w or 120) end
				if not best_c or c < best_c then best, best_c = Vector(x, y, z), c end
			end
		end
	end
	return best, best_c
end

local function pick_revive(hero)
	local ab = NPC.GetAbility(hero, "dark_carnival_respawn")
	if not ab or Ability.IsHidden(ab) or Ability.GetCooldown(ab) > 0 then return end
	local t = DCSP.now()
	-- If "done" came from a teammate's revive event and we're STILL dead after 4.5s with ability ready, retry!
	if DCSP.run.revive_cast == "done" then
		if t - (DCSP.run.revive_done_at or DCSP.run.revive_at or t) < 4.5 then return end
		DCSP.run.revive_cast = nil
		DCSP.run.revive_step = 0
		DCSP.log("revive: still dead after 4.5s, retrying toward exit")
	end
	-- Give each candidate 1.75s for the server to accept before stepping back one tier
	if DCSP.run.revive_cast and t - (DCSP.run.revive_at or t) < 1.75 then return end

	local fell = Entity.GetAbsOrigin(hero)
	local goal, gate_open = revive_goal(hero)
	-- Boss room: revive in the ARENA CENTER, not next to the sealed gate.
	local boss_mode = (DCSP.wants("DefeatBoss") or DCSP.spot.boss ~= nil) and not gate_open
	local boss_mid = boss_mode and DCSP.spot.arena_center(hero, fell) or nil
	if boss_mid then
		goal = boss_mid
		DCSP.log("revive: boss stage -> anchoring to arena center", string.format("%.0f,%.0f", boss_mid.x, boss_mid.y))
	end
	local step = (DCSP.run.revive_step or 0) + 1
	if step > 6 then step = 1 end
	DCSP.run.revive_step = step

	-- Build ordered cascade anchored as close to the EXIT as the server accepts
	local team = Entity.GetTeamNum(hero)
	local fwd_ally, fwd_score = nil, math.huge
	for _, u in ipairs(DCSP.fight.heroes()) do
		if u ~= hero and Entity.IsAlive(u) and Entity.GetTeamNum(u) == team and NPC.IsHero(u) and not NPC.IsIllusion(u) then
			local up = Entity.GetAbsOrigin(u)
			local sc = goal and (up - goal):Length2D() or -(up - fell):Length2D()
			if sc < fwd_score then fwd_ally, fwd_score = up, sc end
		end
	end

	local best, best_c, tag_name
	local function try_step(s)
		if s == 1 and goal then
			-- Tier 1: right in front of the exit gate (slightly inset toward hero if gate is still closed)
			local anchor = goal
			if not gate_open and (goal - fell):Length2D() > 350 then
				local d = (fell - goal):Length2D()
				anchor = Vector(goal.x + (fell.x - goal.x) / d * 240, goal.y + (fell.y - goal.y) / d * 240, goal.z)
			end
			local rings = gate_open and {0, 140, 280, 460, 680, 950} or {160, 340, 560, 820, 1150}
			local b, bc = revive_spot(hero, anchor, rings, goal, gate_open and 65 or 95)
			return b, bc, "exit"
		elseif s == 2 and goal and (goal - fell):Length2D() > 900 then
			-- Tier 2: inset 1100u ahead of the exit toward us (safe if exit arch itself is restricted)
			local d = (fell - goal):Length2D()
			local inset = math.min(1150, d * 0.35)
			local mid = Vector(goal.x + (fell.x - goal.x) / d * inset, goal.y + (fell.y - goal.y) / d * inset, goal.z)
			local b, bc = revive_spot(hero, mid, {0, 240, 520, 850, 1250}, goal, 95)
			return b, bc, "exit_near"
		elseif s == 3 and fwd_ally then
			-- Tier 3: beside the living teammate closest to the exit
			local b, bc = revive_spot(hero, fwd_ally, {180, 380, 650, 980}, goal or fwd_ally, 110)
			return b, bc, "ally_fwd"
		elseif s == 4 and goal and (goal - fell):Length2D() > 1200 then
			-- Tier 4: halfway from death spot to exit
			local half = Vector((fell.x + goal.x) * 0.5, (fell.y + goal.y) * 0.5, fell.z)
			local b, bc = revive_spot(hero, half, {0, 280, 600, 1000, 1450}, goal, 105)
			return b, bc, "half_exit"
		elseif s == 5 then
			-- Tier 5: wide rings from where we fell, heavily pulled toward the exit
			local b, bc = revive_spot(hero, fell, REVIVE_RINGS, goal, 100)
			return b, bc, "far_to_exit"
		else
			-- Tier 6: close fallback near body (always accepted when map forbids far revive)
			local b, bc = revive_spot(hero, fell, {0, 220, 460, 760}, goal, 140)
			return b, bc, "near"
		end
	end

	for off = 0, 5 do
		local s = ((step - 1 + off) % 6) + 1
		best, best_c, tag_name = try_step(s)
		if best then
			DCSP.run.revive_step = s
			break
		end
	end
	if not best then return end
	DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_CAST_POSITION, nil, best, ab)
	DCSP.run.revive_cast, DCSP.run.revive_at = tag_name, t
	local goal_lbl = boss_mid and "arena" or "exit"
	local dex = goal and string.format(", %.0f from %s", (best - goal):Length2D(), goal_lbl) or ""
	DCSP.log("revive spot", string.format("[%s] %.0f,%.0f (%.0f from body%s, cost %.1f)",
		tag_name, best.x, best.y, (best - fell):Length2D(), dex, best_c))
end

--#region Controlled units (summons, dominated creeps, clones, illusions)
local pets = {next = 0, pid = nil, pid_at = 0, last = {}}

local function pets_player_id(hero, t)
	if pets.pid ~= nil and t - (pets.pid_at or 0) < 30 then return pets.pid end
	local pid
	if Hero and Hero.GetPlayerID then
		local ok, v = pcall(Hero.GetPlayerID, hero)
		if ok and type(v) == "number" and v >= 0 then pid = v end
	end
	if not pid and Players and Players.GetLocal and Player and Player.GetPlayerID then
		local ok, v = pcall(Player.GetPlayerID, Players.GetLocal())
		if ok and type(v) == "number" and v >= 0 then pid = v end
	end
	pets.pid, pets.pid_at = pid, t
	return pid
end

local function pets_order(units, kind, target, pos)
	Player.PrepareUnitOrders(Players.GetLocal(), kind, target, pos or Vector(0, 0, 0), nil,
		DCSP.ISSUER, units, false, false, true, true, DCSP.TAG)
end

-- Orders our own controllable units (summons, dominated creeps, clones, illusions):
-- attack the hero's current target, otherwise pick a nearby enemy, otherwise follow the hero.
local function pets_step(hero)
	if not DCSP.ui.pets:Get() or not DCSP.run.on then return end
	local lp = Players.GetLocal()
	if not lp then return end
	local t = DCSP.now()
	if t < pets.next then return end
	pets.next = t + 0.30
	local pid = pets_player_id(hero, t)
	if not pid then return end
	-- The owner may be dead: keep commanding summons/clones/illusions. Fall back to the
	-- last known hero position when the corpse has no usable origin.
	local hpos = Entity.GetAbsOrigin(hero) or DCSP.run.last_hero_pos
	local focus = DCSP.run.focus
	if focus and not (Entity.IsAlive(focus) and not Entity.IsDormant(focus)) then focus = nil end
	local n = 0
	for _, u in ipairs(NPCs.GetAll()) do
		if u ~= hero and Entity.IsAlive(u) and not Entity.IsDormant(u) and NPC.IsControllableByPlayer(u, pid) then
			local un = (NPC.GetUnitName(u) or ""):lower()
			local handled = false
			-- Hero modules may drive their own summons/clones (e.g. Arc Warden's Tempest Double):
			-- those units cast copied spells/items and dodge instead of blindly tanking a pack.
			for _, hs in ipairs(DCSP.shared.hero_unit_steps or {}) do
				if hs.match(u) then
					handled = hs.step(u, hero, t) == true
					if handled then break end
				end
			end
			if not handled and not un:find("courier", 1, true) and not NPC.IsStunned(u) and not NPC.IsChannellingAbility(u) then
				n = n + 1
				local upos = Entity.GetAbsOrigin(u)
				local idx = Entity.GetIndex(u)
				local rec = pets.last[idx]
				local target
				if focus and (Entity.GetAbsOrigin(focus) - upos):Length2D() <= 1400
					and (not hpos or (Entity.GetAbsOrigin(focus) - hpos):Length2D() <= 1500) then
					target = focus
				end
				if not target then
					local best, best_d
					for _, e in ipairs(DCSP.fight.enemies(hero, upos, 900)) do
						if not hpos or DCSP.fight.dist(hpos.x, hpos.y, e.x, e.y) <= 1600 then
							local d = DCSP.fight.dist(upos.x, upos.y, e.x, e.y)
							if not best_d or d < best_d then best, best_d = e.npc, d end
						end
					end
					target = best
				end
				if target then
					if not (rec and rec.mode == "attack" and rec.target == target and t < (rec.until_t or 0) and NPC.IsAttacking(u)) then
						pets_order(u, DCSP.ORDER.DOTA_UNIT_ORDER_ATTACK_TARGET, target, nil)
						pets.last[idx] = {mode = "attack", target = target, until_t = t + 0.8}
					end
				elseif hpos and (upos - hpos):Length2D() > 380 then
					local ang = n * 2.399963
					local goal = Vector(hpos.x + math.cos(ang) * 170, hpos.y + math.sin(ang) * 170, hpos.z)
					if not (rec and rec.mode == "move" and rec.pos and (rec.pos - goal):Length2D() < 70
						and t < (rec.until_t or 0) and NPC.IsRunning(u)) then
						pets_order(u, DCSP.ORDER.DOTA_UNIT_ORDER_MOVE_TO_POSITION, nil, goal)
						pets.last[idx] = {mode = "move", pos = goal, until_t = t + 0.8}
					end
				end
			end
		end
	end
end

-- Abandoned/left allied heroes are controllable like our own hero: cast their
-- spells and items at the current focus (the shop is still off-limits for them).
local ally_cast = {next = 0}
local ALLY_EARLY = {blink = true, toggle = true, buff = true, self = true, disable = true, pull = true}
local function ally_heroes_step(hero)
	if not (DCSP.ui.pets:Get() and DCSP.ui.fight:Get() and DCSP.run.on) then return end
	local lp = Players.GetLocal()
	if not lp then return end
	local t = DCSP.now()
	if t < ally_cast.next then return end
	ally_cast.next = t + 0.20
	local pid = pets_player_id(hero, t)
	if not pid then return end
	local focus = DCSP.run.focus
	if focus and not (Entity.IsAlive(focus) and not Entity.IsDormant(focus)) then focus = nil end
	local function hero_unit_handled(u)
		for _, hs in ipairs(DCSP.shared.hero_unit_steps or {}) do
			if hs.match(u) then return true end
		end
		return false
	end
	for _, u in ipairs(NPCs.GetAll()) do
		if u ~= hero and Entity.IsAlive(u) and not Entity.IsDormant(u)
			and NPC.IsHero(u) and not NPC.IsIllusion(u)
			and not hero_unit_handled(u)
			and not NPC.IsStunned(u) and not NPC.IsChannellingAbility(u)
			and not DCSP.fight.busy(u)
			and NPC.IsControllableByPlayer(u, pid) then
			local upos = Entity.GetAbsOrigin(u)
			local units = DCSP.fight.enemies(u, upos, 1200)
			local f = focus
			if f and (Entity.GetAbsOrigin(f) - upos):Length2D() > 1600 then f = nil end
			if not f and #units > 0 then f = DCSP.fight.nearest(upos.x, upos.y, units) end
			if f then
				local ctx = DCSP.fight.context(u, units, f, DCSP.TAG, false)
				local acted = false
				if DCSP.ui.items:Get() then
					for _, item in ipairs(DCSP.fight.items_in_order(u, function(name) return DCSP.fight.ITEMS[name] ~= nil end)) do
						local spec = DCSP.fight.item_spec(item)
						if spec and ALLY_EARLY[spec.role] and DCSP.fight.use_item(item, ctx) then acted = true; break end
					end
				end
				if not acted then
					for _, ab in ipairs(DCSP.fight.combo_order(u)) do
						if DCSP.fight.cast_spell(ab, ctx) then acted = true; break end
					end
				end
				if not acted and DCSP.ui.items:Get() then
					for _, item in ipairs(DCSP.fight.items_in_order(u, function(name) return DCSP.fight.ITEMS[name] ~= nil end)) do
						local spec = DCSP.fight.item_spec(item)
						if spec and not ALLY_EARLY[spec.role] and DCSP.fight.use_item(item, ctx) then acted = true; break end
					end
				end
			end
		end
	end
end
--#endregion

local function think(hero)
	if not Entity.IsAlive(hero) then
		DCSP.set_task("dead")
		DCSP.run.was_dead = true
		if DCSP.ui.fight:Get() or DCSP.ui.objectives:Get() then pick_revive(hero) end
		return
	end
	if DCSP.run.was_dead then
		DCSP.run.was_dead, DCSP.run.revived, DCSP.run.revive_cast, DCSP.run.revive_step, DCSP.run.revive_done_at = false, DCSP.now(), nil, 0, nil
	end
	if DCSP.ui.level:Get() and DCSP.level_up(hero) then return end
	if DCSP.fight.invoker_pick_aghanim then DCSP.fight.invoker_pick_aghanim(hero) end
	if DCSP.fight.busy(hero) then return end
	if DCSP.ui.fight:Get() and DCSP.fight.recall_chakram(hero, DCSP.TAG, DCSP.ext.enabled()) then
		DCSP.log("recall chakram")
		return
	end
	if DCSP.handle_dialog(hero) then return end
	-- Quiet DefeatBoss room watchdog: curtain already open, boss hasn't spawned, yet NOTHING got ordered
	-- for 4s (nav not built / every plate branch silently declined). Force one entry step.
	if Entity.IsAlive(hero) and not DCSP.run.in_airlock and DCSP.ui.fight:Get() and DCSP.wants("DefeatBoss")
		and (DCSP.now() - (DCSP.run.last_order_t or 0)) > 4.0 and #DCSP.fight.enemies(hero, Entity.GetAbsOrigin(hero), 3400) == 0 then
		local pos_w = Entity.GetAbsOrigin(hero)
		local step_w = DCSP.spot.arena_center(hero, pos_w) or DCSP.hint_spot(hero)
		if step_w and (step_w - pos_w):Length2D() > 120 then
			DCSP.log("anti-afk watchdog: 4s without orders on a quiet boss room, stepping in")
			DCSP.set_task("approach")
			DCSP.walk_to(step_w, false)
		end
	end
	if DCSP.run.in_airlock then
		DCSP.run.safe, DCSP.run.hold = nil, nil
		if DCSP.hero_key(hero):lower():find("largo", 1, true) ~= nil and DCSP.fight.largo_idle then
			DCSP.fight.largo_idle(hero, DCSP.TAG, DCSP.ext.enabled())
		end
		if not airlock_step(hero) then DCSP.set_task("idle") end
	else
		-- NOTE: no "safe circle" mini-dodger override here anymore — it fought Umbrella's real dodger
		-- on Cogliacci sawblade waves (mod confirms sawblades work fine with Dodger only).
		stage_step(hero)
	end
end

local function combo_held()
	return false
end

-- Dota un-minimizes itself on match found / ready check / hero pick / unpause. These ConVars
-- control that; while Self-Play is enabled we pin them to 0 so a minimized window stays minimized.
local WINDOW_ACTIVATE_CVARS = {
	"dota_activate_window_on_match_found",
	"dota_activate_window_on_ready_check",
	"dota_activate_window_on_hero_picking_start",
	"dota_activate_window_on_unpause",
}
local window_saved, window_disabled = nil, false

local function set_window_activation(disable)
	if window_disabled == disable then return end
	window_disabled = disable
	if disable then
		window_saved = window_saved or {}
		for _, name in ipairs(WINDOW_ACTIVATE_CVARS) do
			local ok_f, cv = pcall(function() return ConVar and ConVar.Find and ConVar.Find(name) end)
			cv = ok_f and cv or nil
			if cv then
				if window_saved[name] == nil then
					local ok, v = pcall(ConVar.GetInt, cv)
					window_saved[name] = ok and v or 1
				end
				pcall(ConVar.SetInt, cv, 0)
			else
				pcall(Engine.ExecuteCommand, name .. " 0")
			end
		end
	else
		for _, name in ipairs(WINDOW_ACTIVATE_CVARS) do
			local v = window_saved and window_saved[name]
			if v ~= nil then
				local ok_f, cv = pcall(function() return ConVar and ConVar.Find and ConVar.Find(name) end)
				cv = ok_f and cv or nil
				if cv then
					pcall(ConVar.SetInt, cv, v)
				else
					pcall(Engine.ExecuteCommand, string.format("%s %d", name, v))
				end
			end
		end
		window_saved = nil
	end
end

local function apply_window_setting()
	local want = DCSP.ui.enable and DCSP.ui.enable:Get() and (DCSP.ui.keep_min == nil or DCSP.ui.keep_min:Get())
	set_window_activation(want == true)
end

-- Called both in-game AND on the main menu (unlike OnUpdate which only runs inside a match!)
function DCSP.selfplay.OnUpdateEx()
	apply_window_setting()
	DCSP.ext.tick_session()
end

local function selfplay_on_update_body()
	if not DCSP.ui.enable:Get() then
		DCSP.run._ui_en = false
		DCSP.run.on, DCSP.run.armed = false, false
		DCSP.ext.leave_countdown_at = nil
		DCSP.set_task("off")
		return
	end
	DCSP.run._ui_en = true
	-- switching it on starts it; the key pauses and resumes
	if not DCSP.run.armed then DCSP.run.on, DCSP.run.armed = true, true end
	if DCSP.ui.key:IsPressed() then
		DCSP.run.on = not DCSP.run.on
		if not DCSP.run.on and (DCSP.ext.leave_countdown_at or DCSP.ext.sess_safe) then
			DCSP.ext.leave_countdown_at = nil
			DCSP.ext.sess_safe = false
			DCSP.ext.sess_want_leave = false
			Log.Write("[SelfPlay] Авто-выход отменён пользователем (пауза).")
		end
	end
	if not DCSP.run.on or not DCSP.in_mode() then
		DCSP.set_task("off")
		return
	end
	-- Post-game teardown: never issue unit/hero orders while the client is
	-- dismantling the match (a common source of native client.dll crashes).
	local ok_st, state = pcall(GameRules.GetGameState)
	if ok_st and (state == DCSP.STATE_POST_GAME or state == DCSP.STATE_DISCONNECT) then
		DCSP.set_task("off")
		return
	end
	local hero = Heroes.GetLocal()
	if not hero then return end
	local t = DCSP.now()
	-- Frame-accurate rhythm beat strummer for Largo (runs before 0.1s think throttle so beats hit within ±16ms!)
	local hidx = Entity.GetIndex(hero)
	DCSP.run._hero_idx = hidx
	if DCSP.run._is_largo_idx ~= hidx then
		DCSP.run._is_largo_idx = hidx
		local hkl = DCSP.hero_key(hero):lower()
		DCSP.run._is_largo = hkl:find("largo", 1, true) ~= nil
		DCSP.run._is_invoker = hkl:find("invoker", 1, true) ~= nil
		DCSP.run._is_bex = hkl:find("bex", 1, true) ~= nil
	end
	if not combo_held() and DCSP.fight.reactive_defense_tick then
		-- Frame-accurate saves: dispels, anti-oneshot, team anti-wipe, smart toggle-off.
		-- Runs before the 0.1s think gate and even while the dodger owns movement.
		pcall(DCSP.fight.reactive_defense_tick, hero, DCSP.TAG, DCSP.ext.enabled(), {
			items = DCSP.ui.items:Get(),
			in_airlock = DCSP.run.in_airlock == true,
		})
	end
	if Entity.IsAlive(hero) and not combo_held() then
		if DCSP.run._is_largo and DCSP.fight.largo_beat_tick then
			DCSP.fight.largo_beat_tick(hero, DCSP.TAG, DCSP.ext.enabled())
		elseif DCSP.run._is_invoker and DCSP.fight.invoker_fast_tick then
			DCSP.fight.invoker_fast_tick(hero, DCSP.TAG, DCSP.ext.enabled())
		elseif DCSP.run._is_bex and DCSP.fight.bex_check_shriek_stop and NPC.IsChannellingAbility(hero) then
			local pos_b = Entity.GetAbsOrigin(hero)
			DCSP.fight.bex_check_shriek_stop(hero, DCSP.fight.enemies(hero, pos_b, 1050), DCSP.TAG, DCSP.ext.enabled(), nil)
		end
		-- 60 Hz safety stop/early release for channeled spells (CM Freezing Field, Hoodwink,
		-- Snapfire, Mirana, Windranger, Oracle) before the 0.1s think throttle.
		if DCSP.fight.check_channel_stop and (NPC.IsChannellingAbility(hero)
			or NPC.HasModifier(hero, "modifier_crystal_maiden_freezing_field")
			or NPC.HasModifier(hero, "modifier_crystal_maiden_freezing_field_dc")) then
			pcall(DCSP.fight.check_channel_stop, hero, DCSP.TAG, DCSP.ext.enabled(), DCSP.shared.danger_at)
		end
	end
	-- Summons/clones (Tempest Double, illusions, golems) are commanded even while the hero
	-- is dead or dodging; runs before the 0.1s think gate.
	if not combo_held() and DCSP.fight.micro_summons_tick then
		pcall(DCSP.fight.micro_summons_tick, hero, DCSP.TAG, DCSP.ext.enabled(), DCSP.shared.danger_at)
	end
	if t < DCSP.run.next_think then return end
	DCSP.run.next_think = t + 0.1
	DCSP.run._ui_debug = DCSP.ui.debug:Get()
	DCSP.run._ui_side_or_obj = DCSP.ui.sideshows:Get() or DCSP.ui.objectives:Get()
	DCSP.run._ui_spot = (DCSP.ui.spotlight and DCSP.ui.spotlight:Get()) == true
	if combo_held() then
		DCSP.set_task("paused")
		return
	end
	if DCSP.ext.check_auto_leave(hero, t) then return end
	local h0 = os.clock()
	DCSP.read_hud()
	local hms = (os.clock() - h0) * 1000
	DCSP.perf_add("hud", hms)
	-- Expired sideshow reward/hazard records must be pruned even when no sideshow step runs:
	-- the particle/destroy handlers pay for these tables on every single event, and they are
	-- left behind after a minigame ends (huge bursts around the boss death and match teardown).
	if t >= (DCSP.run.side_prune_at or 0) then
		DCSP.run.side_prune_at = t + 1.0
		if DCSP.side and DCSP.side.prune_fx then DCSP.side.prune_fx(t) end
	end
	-- State heartbeat: makes a stuck state visible in the log (task names from the status bar).
	if DCSP.ui.debug:Get() and (not DCSP.run.dbg_state_at or t - DCSP.run.dbg_state_at >= 5) then
		DCSP.run.dbg_state_at = t
		local objs = {}
		for k, v in pairs(DCSP.run.objectives) do objs[#objs + 1] = k .. (v and "+" or "-") end
		table.sort(objs)
		Log.Write(string.format("[State] task=%s detail=%s on=%s hp=%.0f%% dodge=%.1f enc=%s airlock=%s objs=%s",
			tostring(DCSP.run.task), tostring(DCSP.run.detail), tostring(DCSP.run.on),
			(Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))) * 100,
			(DCSP.shared.dodge_until or 0) - t, tostring(DCSP.run.encounter), tostring(DCSP.run.in_airlock),
			table.concat(objs, ",")))
	end
	DCSP.survey_optional(hero)
	if Entity.IsAlive(hero) then
		local s0 = os.clock()
		DCSP.spot.scan(hero, t)
		local sms = (os.clock() - s0) * 1000
		DCSP.perf_add("spot_scan", sms)
	else
		DCSP.spot.active, DCSP.spot.aim, DCSP.spot.best = false, nil, nil
	end
	if DCSP.ext.enabled() then DCSP.ext.tick(hero, t) end
	if DCSP.ui.debug:Get() and t >= (DCSP.run.next_beat or 0) and Entity.IsAlive(hero) then
		DCSP.run.next_beat = t + 1
		local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
		local near = DCSP.fight.enemies(hero, Entity.GetAbsOrigin(hero), 650)
		local exit = DCSP.exit_spot(hero)
		DCSP.log("beat", string.format("hp %.0f%% (%d) crowd %.1f limit %.1f lvl %d left %s exit %s", hp * 100, math.floor(Entity.GetHealth(hero) or 0),
			DCSP.crowd_weight(hero, near, 650), DCSP.engage_limit(hero, hp), math.floor(NPC.GetCurrentLevel(hero) or 0), tostring(DCSP.phase_left()),
			exit and string.format("%.0f at %.0f,%.0f me %.0f,%.0f", (exit - Entity.GetAbsOrigin(hero)):Length2D(), exit.x, exit.y,
				Entity.GetAbsOrigin(hero).x, Entity.GetAbsOrigin(hero).y) or "-"))
		DCSP.log("combat", string.format("think %.1fms swings %d xp %.0f ", DCSP.run.think_ms or 0, DCSP.run.attacks or 0, Hero.GetCurrentXP(hero)) .. (DCSP.run.dbg or ""))
		DCSP.run.think_ms, DCSP.run.dbg, DCSP.run.attacks = 0, nil, 0
		if DCSP.run.hurt then
			local rows = {}
			for k, v in pairs(DCSP.run.hurt) do rows[#rows + 1] = {k, v} end
			table.sort(rows, function(a, b) return a[2] > b[2] end)
			local parts = {}
			for i = 1, math.min(4, #rows) do parts[i] = string.format("%s %.0f", rows[i][1], rows[i][2]) end
			DCSP.log("hurt", table.concat(parts, ", "))
			DCSP.run.hurt = nil
		end
	end
	if DCSP.ui.debug:Get() then
		local seen = {}
		for kind, done in pairs(DCSP.run.objectives) do seen[#seen + 1] = kind .. (done and "+" or "-") end
		table.sort(seen)
		local key = table.concat(seen, " ") .. (DCSP.run.in_airlock and " [airlock]" or "")
		if key ~= DCSP.run.last_objectives then
			DCSP.run.last_objectives = key
			DCSP.log("objectives", key)
		end
	end
	if t < DCSP.run.next_order then return end
	-- the Dodger is stepping out of something: our orders would walk it back in.
	-- Exception: if Puppet King's spotlight is far away and Umbrella is NOT moving us toward it,
	-- our mini-dodger steps in so the hero doesn't get stranded in the dark.
	if (DCSP.shared.dodge_until or 0) > t + 2.5 then DCSP.shared.dodge_until = t + 2.5 end
	-- Never pause for Umbrella Dodger while backstage between waves or inside a shop/NPC dialog
	if t < (DCSP.shared.dodge_until or 0) and DCSP.ext.reason ~= "manual" and DCSP.ext.safe_no_dodge(t) then
		DCSP.ext.clear_dodge()
	end
	if t < (DCSP.shared.dodge_until or 0) then
		-- Anti-freeze guard inside dodge_ext: if Umbrella holds us stationary (>4.0s without moving >45u), break yield
		local broke_stuck = false
		if Entity.IsAlive(hero) and DCSP.ext.reason ~= "manual" and not DCSP.hero_restricted(hero) then
			local hpos = Entity.GetAbsOrigin(hero)
			if not DCSP.ext.stuck_pos or (hpos - DCSP.ext.stuck_pos):Length2D() > 45 then
				DCSP.ext.stuck_pos = hpos
				DCSP.ext.stuck_since = t
			elseif t - (DCSP.ext.stuck_since or t) >= 4.0 then
				Log.Write("[SelfPlay] Сброс зависшей уступки доджеру Umbrella (герой стоял >4с).")
				DCSP.ext.clear_dodge()
				DCSP.ext.ignore_until = t + 2.0
				broke_stuck = true
			end
		else
			DCSP.ext.stuck_pos = nil
		end
		if not broke_stuck then
			-- Right on the doorstep of the OPEN exit gate: slip inside instead of dodging sideways forever
			local rush_door = false
			if Entity.IsAlive(hero) and not DCSP.run.in_airlock and DCSP.ext.reason ~= "manual"
				and DCSP.ui.objectives:Get() and DCSP.backstage_open() and DCSP.run.backstage_since then
				-- FINALE phase 3 (last seconds of the clock): never yield — the door is closer than death
				if DCSP.run.finale_commit_until and t < DCSP.run.finale_commit_until then rush_door = true end
				local door = DCSP.run.arrow or DCSP.exit_spot(hero)
				if door then
					local hpos = Entity.GetAbsOrigin(hero)
					local d_door = (door - hpos):Length2D()
					local dang = DCSP.shared.danger_at and (DCSP.shared.danger_at(hpos.x, hpos.y) or 0) or 0
					if d_door <= 440 and DCSP.hp_frac(hero) > 0.34 and dang <= 1.2 then
						rush_door = true
					end
				end
			end
			if not rush_door then
				local dtask = DCSP.ext.enabled() and (DCSP.ext.reason == "manual" and "dodge_manual" or "dodge_ext") or "dodge"
				if DCSP.run.task ~= dtask then DCSP.log("yield to dodger", dtask) end
				DCSP.run.last_move = nil
				DCSP.set_task(dtask)
				-- instant spells/items + quick caster spells when not standing inside danger
				if DCSP.ui.fight:Get() and t >= (DCSP.run.next_dodge_cast or 0) then
					DCSP.run.next_dodge_cast = t + 0.22
					DCSP.dodge_cast(hero)
				end
				return
			end
		end
	else
		DCSP.ext.stuck_pos = nil
	end
	local c0 = os.clock()
	if t >= (DCSP.run.next_ground or 0) then
		DCSP.run.next_ground = t + 0.3
		DCSP.mark_ground(hero)
	end
	pets_step(hero)
	ally_heroes_step(hero)
	think(hero)
	-- Keep auto-leave countdown visible in the status bar while still ticking safely
	if DCSP.ext.leave_countdown_at then
		DCSP.set_task("leaving", math.max(1, math.ceil(DCSP.ext.leave_countdown_at - t)))
	end
	-- Anti-freeze watchdog: if alive and unexpectedly idle/stationary for >6.5s outside valid waits
	-- (standing ready on a plate, shopping, mystery box, stunned, spotlight safe zone, holding exit),
	-- flush stuck caches and nudge toward the active room/teammate so Self-Play never silently stalls.
	local enc_now = (DCSP.run.encounter or ""):lower()
	if Entity.IsAlive(hero) and not DCSP.hero_restricted(hero) and not DCSP.run.dialog
		and not DCSP.sready.has_ready_mod(hero)
		and not NPC.HasModifier(hero, "modifier_dark_carnival_mystery_box_in_box")
		and not DCSP.__hero_channel_like(hero)
		and not (DCSP.run.task == "sideshow" and (DCSP.run.detail == "mystery shuffle" or DCSP.run.detail == "mystery opening" or DCSP.run.detail == "mystery done"))
		and not enc_now:find("tight_rope", 1, true) and not enc_now:find("rope", 1, true)
		and DCSP.run.task ~= "hold" and DCSP.run.task ~= "spotlight_in" and DCSP.run.task ~= "dodge_manual" and DCSP.run.task ~= "dodge_ext" then
		local hpos = Entity.GetAbsOrigin(hero)
		local moving = NPC.IsRunning(hero) or DCSP.fight.busy(hero)
			or ((DCSP.run.task == "fight" or DCSP.run.task == "optional") and ((DCSP.run.attacks or 0) > 0 or NPC.IsAttacking(hero)))
		local wd = DCSP.run.wd
		if moving or not wd or (hpos - wd.pos):Length2D() > 55 then
			DCSP.run.wd = {pos = hpos, since = t, nudged = 0}
		elseif t - wd.since > 6.5 and t - (wd.last_reset or 0) > 6.0 then
			wd.last_reset = t
			wd.nudged = (wd.nudged or 0) + 1
			DCSP.ext.clear_dodge()
			DCSP.run.last_move, DCSP.run.path, DCSP.run.mv, DCSP.run.progress = nil, nil, nil, nil
			DCSP.run.plate_spot, DCSP.run.plate_arrived = nil, nil
			DCSP.run.plate_direct_until = t + 4.5
			DCSP.run.walk_direct = nil
			DCSP.run.explore_pt, DCSP.run.explore_next, DCSP.run.explore_steps, DCSP.run.plate_settled, DCSP.run.plate_recheck, DCSP.run.plate_ready_cnt = nil, nil, 0, nil, nil, 0
			DCSP.sready.cur, DCSP.sready.arrived = nil, nil
			if DCSP.side.globe then
				DCSP.side.globe.tgt, DCSP.side.globe.explore_pt, DCSP.side.globe.mount_id, DCSP.side.globe.mount_since = nil, nil, nil, nil
			end
			DCSP.run.next_order = 0
			if DCSP.ui.debug:Get() or wd.nudged == 1 then
				Log.Write(string.format("[SelfPlay] Watchdog: сброс застревания (task=%s, airlock=%s, enc=%s)",
					tostring(DCSP.run.task), tostring(DCSP.run.in_airlock), tostring(DCSP.run.encounter)))
			end
			-- If truly idle with no action taken, walk toward the nearest living teammate (>320u away)
			if DCSP.run.task == "idle" or ((DCSP.run.task == "plate" or DCSP.run.task == "plate_go") and wd.nudged >= 2) then
				local _, rpeers, team_c = DCSP.plates.ally_info(hero)
				local dest = (rpeers[1] and rpeers[1].pos) or team_c or DCSP.run.arrow
				if dest and (dest - hpos):Length2D() > 260 then
					DCSP.move_to(dest, false)
				end
			end
		end
	else
		DCSP.run.wd = nil
	end
	local spent = (os.clock() - c0) * 1000
	if spent > (DCSP.run.think_ms or 0) then DCSP.run.think_ms = spent end
end

local function count_tbl(t)
	local n = 0
	if type(t) == "table" then
		for _k in pairs(t) do
			n = n + 1
		end
	end
	return n
end

local function perf_flush() end

function DCSP.selfplay.OnUpdate()
	local u0 = os.clock()
	local ok, err = pcall(selfplay_on_update_body)
	DCSP.perf_add("upd", (os.clock() - u0) * 1000)
	if not ok then
		local key = tostring(err)
		DCSP.run.err_seen = DCSP.run.err_seen or {}
		if not DCSP.run.err_seen[key] then
			DCSP.run.err_seen[key] = true
			DCSP.log("OnUpdate error (suppressed after first):", key)
	end
	end
	perf_flush()
end

function DCSP.selfplay.OnPrepareUnitOrders(data)
	DCSP.ext.on_order("prep", data)
	return true
end

function DCSP.selfplay.OnUnitOrderAdded(data)
	DCSP.ext.on_order("added", data)
end

function DCSP.selfplay.OnParticleCreate(data)
	DCSP.perf_add("particle", 0)
	if not DCSP.run._ui_en or not DCSP.run._in_mode_v then return end
	if DCSP.run._is_largo and DCSP.fight.largo_on_particle then DCSP.fight.largo_on_particle(data) end
	local raw_nm = data and (data.fullName or data.name)
	if not raw_nm or raw_nm == "" then return end
	if DCSP.run._ui_side_or_obj then
		local enc = DCSP.run.encounter or ""
		if DCSP.run.in_airlock or enc:find("^bonus_") or raw_nm:find("globe", 1, true) or raw_nm:find("Globe", 1, true) then
			DCSP.side.on_particle_create(data)
		end
	end
	if DCSP.run.on and DCSP.run._ui_spot then
		local fn = data.fullName
		if fn and (fn:find("cogliacci_spotlight", 1, true) or fn:find("Cogliacci", 1, true)) then
			DCSP.spot.on_particle_create(data)
		end
	end
end

function DCSP.selfplay.OnParticleUpdate(data)
	DCSP.perf_add("particle", 0)
	if not DCSP.run._ui_en or not DCSP.run._in_mode_v then return end
	local p0 = os.clock()
	if next(DCSP.side.hazards) or next(DCSP.side.rewards) or next(DCSP.side.pads)
		or (DCSP.side.globe and DCSP.side.globe.fx_spots and next(DCSP.side.globe.fx_spots)) then
		DCSP.side.on_particle_update(data)
	end
	if DCSP.run._ui_spot and next(DCSP.spot.particles) then
		DCSP.spot.on_particle_update(data)
	end
	DCSP.perf_add("particle_ms", (os.clock() - p0) * 1000)
end

DCSP.selfplay.OnParticleUpdateFallback = DCSP.selfplay.OnParticleUpdate

function DCSP.selfplay.OnParticleUpdateEntity(data)
	DCSP.perf_add("particle", 0)
	if not DCSP.run._ui_en or not DCSP.run._in_mode_v then return end
	if next(DCSP.side.rewards) or next(DCSP.side.hazards)
		or (DCSP.side.globe and DCSP.side.globe.fx_spots and next(DCSP.side.globe.fx_spots)) then
		DCSP.side.on_particle_update_ent(data)
	end
end

function DCSP.selfplay.OnEntityCreate(entity)
	if DCSP.fight.invalidate_world then DCSP.fight.invalidate_world(entity) end
end

function DCSP.selfplay.OnEntityDestroy(entity)
	if DCSP.fight.invalidate_world then DCSP.fight.invalidate_world(entity) end
	if next(DCSP.side.rewards) or next(DCSP.side.hazards)
		or (DCSP.side.globe and DCSP.side.globe.fx_spots and next(DCSP.side.globe.fx_spots)) then
		DCSP.side.on_entity_destroy(entity)
	end
end

function DCSP.selfplay.OnParticleDestroy(data)
	DCSP.perf_add("particle", 0)
	if not DCSP.run._ui_en or not DCSP.run._in_mode_v then return end
	if next(DCSP.side.hazards) or next(DCSP.side.rewards) or next(DCSP.side.pads)
		or (DCSP.side.globe and DCSP.side.globe.fx_spots and next(DCSP.side.globe.fx_spots)) then
		DCSP.side.on_particle_destroy(data)
	end
	if DCSP.run._ui_spot and next(DCSP.spot.particles) then
		DCSP.spot.on_particle_destroy(data)
	end
end

local function selfplay_draw_body()
	local in_m = DCSP.in_mode()
	local tc = os.clock()
	if tc >= (DCSP.ext._cam_next or 0) then
		DCSP.ext._cam_next = tc + 0.10
		DCSP.ext.update_camera(in_m and Heroes.GetLocal() or nil)
	end
	if not in_m or not DCSP.ui.enable:Get() or not DCSP.ui.status:Get() then return end
	local dc = DCSP.run._draw_c
	local warn = DCSP.run.on and DCSP.ext.umb_warn(DCSP.now())
	local tone = not DCSP.run.on and 0 or ((warn or DCSP.run.task == "leaving") and 2 or 1)
	if not dc or dc.task ~= DCSP.run.task or dc.detail ~= DCSP.run.detail or dc.on ~= DCSP.run.on or dc.warn ~= warn or tc >= dc.style_t then
		local state = DCSP.S.state[DCSP.run.task] or DCSP.run.task
		if DCSP.run.detail then
			local ok_f, fmt = pcall(string.format, state, DCSP.run.detail)
			if ok_f and fmt then state = fmt end
		end
		local text = DCSP.DC_VERSION .. " · " .. (DCSP.run.on and state or DCSP.S.state.off) .. (warn and DCSP.S.umb_off_warn or "")
		local size = Render.TextSize(DCSP.font, 13, text)
		local screen = Render.ScreenSize()
		local dot_w, pad_x, pad_y = 13, 11, 5
		local box_w = size.x + dot_w + pad_x * 2
		local bx = math.floor(screen.x * 0.5 - box_w * 0.5)
		local by = 90
		local bg = Menu.Style("additional_background")
		local accent = Menu.Style("primary")
		local col = tone == 0 and Color(155, 160, 170, 235)
			or (tone == 2 and Color(255, 185, 70, 255) or Color(235, 238, 245, 245))
		local dot_col = tone == 0 and Color(120, 125, 135, 220)
			or (tone == 2 and Color(255, 185, 70, 255) or accent)
		dc = {
			task = DCSP.run.task, detail = DCSP.run.detail, on = DCSP.run.on, warn = warn, style_t = tc + 0.5,
			text = text,
			p0 = Vec2(bx, by), p1 = Vec2(bx + box_w, by + size.y + pad_y * 2),
			dot_p = Vec2(bx + pad_x + 3.5, by + pad_y + size.y * 0.5),
			txt_p = Vec2(bx + pad_x + dot_w, by + pad_y - 0.5),
			bg_col = Color(bg.r, bg.g, bg.b, 210),
			br_col = Color(dot_col.r, dot_col.g, dot_col.b, 95),
			dot_col = dot_col, col = col,
		}
		DCSP.run._draw_c = dc
	end
	Render.FilledRect(dc.p0, dc.p1, dc.bg_col, 6, Enum.DrawFlags.RoundCornersAll)
	Render.Rect(dc.p0, dc.p1, dc.br_col, 6, Enum.DrawFlags.RoundCornersAll, 1.0)
	Render.FilledCircle(dc.dot_p, 3.2, dc.dot_col)
	Render.Text(DCSP.font, 13, dc.text, dc.txt_p, dc.col)
end

function DCSP.selfplay.OnDraw()
	local d0 = os.clock()
	selfplay_draw_body()
	DCSP.perf_add("draw", (os.clock() - d0) * 1000)
	perf_flush()
end

function DCSP.selfplay.OnGameEnd()
	DCSP.run._in_mode_t, DCSP.run._is_largo_idx, DCSP.run._is_largo, DCSP.run._is_invoker, DCSP.run._is_bex, DCSP.run._draw_c = nil, nil, nil, nil, nil, nil
	DCSP.run._hero_idx, DCSP.run._ui_en, DCSP.run._ui_debug, DCSP.run._ui_side_or_obj, DCSP.run._ui_spot = nil, nil, nil, nil, nil
	DCSP.run._map_tree_chunks, DCSP.run.tree_cache, DCSP.run.gnav_fast, DCSP.run.pickup_meta = nil, nil, nil, nil
	DCSP.run._unit_stat_c, DCSP.run._obj_hud_next = nil, nil
	DCSP.__reset_pchan()
	DCSP.run.on, DCSP.run.armed = false, false
	pets.last, pets.pid, pets.pid_at, pets.next = {}, nil, 0, 0
	DCSP.run.arrow, DCSP.run.hints, DCSP.run.dialog, DCSP.run.talked, DCSP.run.visits, DCSP.run.talk_retries, DCSP.run.talk_watch, DCSP.run.airlock = nil, {}, nil, {}, {}, {}, nil, nil
	DCSP.run.shop_finishes, DCSP.run.shop_closed, DCSP.run.talk_direct_until, DCSP.run.walk_direct = {}, nil, nil, nil
	DCSP.run.airlock_at, DCSP.run.last_dialog_end, DCSP.run.backstage_since, DCSP.run.plate_direct_until = nil, nil, nil, nil
	DCSP.run.backstage_open, DCSP.run.timed_stage, DCSP.run.ten_left, DCSP.run.stage_start_at, DCSP.run.stage_start_pos = false, nil, nil, nil, nil
	DCSP.run.airlock_entry, DCSP.run.entry_airlocks, DCSP.run.old_npcs, DCSP.run.old_airlocks, DCSP.run.bad_airlocks = nil, {}, {}, {}, {}
	DCSP.run.old_npc_pts, DCSP.run.old_al_pts, DCSP.run.old_plate_pts, DCSP.run.bad_airlock_npcs, DCSP.run.cur_airlock_seen = {}, {}, {}, {}, {npcs = {}, als = {}}
	DCSP.run.nav_cache, DCSP.run.nav_cache_n, DCSP.run.path_ok_cache, DCSP.run.ent_cache, DCSP.run.walk_detour, DCSP.run.walk_osc = nil, 0, nil, nil, nil, nil
	DCSP.run.had_boss_obj, DCSP.run.had_survive_obj, DCSP.run.boss_killed, DCSP.run.backstage_event = false, false, false, false
	DCSP.run.boss_room = false
	DCSP.run.gate_hold_since = nil
	DCSP.run.gate_leave, DCSP.run.leave_team_since, DCSP.run.leave_clear_since = nil, nil, nil
	DCSP.run.gate_open_at = nil
	DCSP.run.gate_hold_until, DCSP.run.gate_exit_goal = nil, nil
	DCSP.run.escort_vip, DCSP.run.escort_since, DCSP.run.escort_rocks, DCSP.run.escort_watch, DCSP.run.escort_roam = nil, nil, nil, nil, nil
	DCSP.run.approach_watch, DCSP.run.explore_pt, DCSP.run.explore_next, DCSP.run.last_al_pos, DCSP.run.next_al_track = nil, nil, nil, nil, nil
	DCSP.run.barrier_cache, DCSP.run.barrier_locked, DCSP.run.barrier_tgt, DCSP.run.in_vestibule, DCSP.run.exit_commit_until, DCSP.run.cap_peel_until = nil, nil, nil, nil, nil, nil
	DCSP.run.plate_unmet_since, DCSP.run.shop_click_at = nil, nil
	DCSP.run.explore_steps, DCSP.run.plate_settled, DCSP.run.plate_recheck, DCSP.run.plate_ready_cnt = 0, nil, nil, 0
	DCSP.run.revive_cast, DCSP.run.revive_step, DCSP.run.revive_at, DCSP.run.revive_done_at, DCSP.run.next_fast_dodge_cast = nil, 0, nil, nil, nil
	DCSP.run.next_order, DCSP.run.next_pickup_scan, DCSP.run.hazard_hold = 0, 0, nil
	DCSP.run.crystal_click_t, DCSP.run.crystal_yield_until, DCSP.run.had_crystal_at = nil, nil, nil
	DCSP.run.channel_wait, DCSP.run.nav_stick, DCSP.run.nav_far_log, DCSP.run.skirt, DCSP.run.door_hyst = nil, nil, nil, nil, nil
	DCSP.run.rush_commit_until, DCSP.run.rush_blk_at, DCSP.run.exit_min_dist, DCSP.run.finale_commit_until = nil, nil, nil, nil
	DCSP.run.exit_push, DCSP.run.exit_push_ban, DCSP.run.boss_walk_next, DCSP.run.combat_since, DCSP.run.revived = nil, nil, nil, nil, nil
	DCSP.run.mv, DCSP.run.stuck_dirs, DCSP.run.last_move, DCSP.run.swing, DCSP.run.anim, DCSP.run.spot = nil, nil, nil, nil, nil, nil
	DCSP.shared.dodge_until, DCSP.shared.kiting_until, DCSP.shared.goal = 0, 0, nil
	DCSP.shared.legion_arena = nil
	Config.WriteString("dc_shared", "shop_done", "")
	DCSP.run.wall_cells, DCSP.run.walls, DCSP.run.path, DCSP.run.progress, DCSP.run.hold_override, DCSP.run.goal_stuck, DCSP.run.safe, DCSP.run.hold = nil, nil, nil, nil, nil, nil, nil, nil
	DCSP.run.exit_cache, DCSP.run.exit_last, DCSP.run.wall_reset_at, DCSP.run.bad_targets, DCSP.run.wd = nil, nil, nil, nil, nil
	DCSP.run.plate_avoid, DCSP.run.plate_entered_at, DCSP.run.plate_overlap_since, DCSP.run.plate_peer_t = nil, nil, nil, nil
	-- Time-based diagnostics/caches must die with the match: GameRules.GetGameTime() restarts
	-- from 0, so a stale boss_killed_at or Roshan cache would stay "fresh" for minutes of the
	-- next game.
	DCSP.run.boss_killed_at = nil
	DCSP.run.err_seen, DCSP.run.roshan_cache, DCSP.run.roshan_any_cache = {}, nil, nil
	DCSP.run.obj_done, DCSP.run.pickup_skip, DCSP.run.pickups = {}, {}, nil
	DCSP.run.next_think, DCSP.run.next_ground, DCSP.run.next_dodge_cast = 0, nil, nil
	DCSP.ext.last_ds_all, DCSP.ext.cb_dodger_next, DCSP.ext.sess_reconn_tries, DCSP.ext._cam_next = 0, 0, 0, nil
	DCSP.shared.in_airlock = nil
	if DCSP.STATS and DCSP.STATS.check_version then DCSP.STATS.check_version(false) end
	DCSP.shared.shop_entindex = nil
	DCSP.side.reset_fx()
	DCSP.spot.reset()
	DCSP.sready.reset("")
	DCSP.ext.reset()
	DCSP.ext.release_camera()
	DCSP.fight.forget()
end

function DCSP.selfplay.OnPreReload()
	DCSP.ext.release_camera()
end
--#endregion

end
