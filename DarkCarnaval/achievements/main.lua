-- Achievements callback module: GC points replies, menu scanning and per-run relic tracking.
return function(env)
	local __require = env.require
	local ach_mod = {}

	local protobuf = __require("protobuf")
	local JSON = __require("assets.JSON")
	local shared = __require("assets.shared")
	local ACH = __require("assets.ach")
	local UI = require("DarkCarnaval.achievements.ui")(env, ACH)

	local next_scan_t, next_tip_t, next_inv_t, next_gc_ask_t = 0, 0, 0, 0
	-- GC has no push: only a reply to our request can bring new data. Ask once at start,
	-- once after every match (see OnGameEnd) and keep a rare fallback instead of polling
	-- every minute — autoplay's own replies are fed into ACH.on_gc_event_points anyway.
	local GC_ASK_FALLBACK = 300

	function ach_mod.OnGCMessage(msg)
		if not (msg and msg.binary_buffer_recv and msg.msg_type == 7388 and protobuf and protobuf.decodeToJSON) then
			return true
		end
		local ok, js = pcall(protobuf.decodeToJSON, "CMsgDOTAGetEventPointsResponse", msg.binary_buffer_recv, msg.size)
		if ok and type(js) == "string" and JSON and JSON.decode then
			local okd, tbl = pcall(JSON.decode, JSON, js)
			if okd and type(tbl) == "table" then
				ACH.on_gc_event_points(tbl)
				UI.refresh_status()
			end
		end
		return true
	end

	-- A finished match changes cogs/tickets and Diff 5 progress: refresh once in the menu.
	function ach_mod.OnGameEnd()
		next_gc_ask_t = 0
	end

	function ach_mod.OnFrame()
		local t = os.clock()
		if not UI.probe_active() and t < next_tip_t and t < next_scan_t then return end
		local in_game = Engine and Engine.IsInGame and Engine.IsInGame() == true
		if not in_game then
			UI.step_probe(t)
			if not UI.probe_active() and t >= next_tip_t then
				next_tip_t = t + 0.65
				if ACH.capture_live_tooltip() then
					UI.refresh_status()
				end
			end
		else
			if UI.probe_active() then
				UI.reset_probe()
			end
			if t >= next_tip_t then next_tip_t = t + 2.0 end
		end
		if t < next_scan_t then return end
		next_scan_t = t + 1.0
		UI.sync_modes()
		if not in_game and t >= next_gc_ask_t then
			-- Do not duplicate a reply that just arrived (autoplay asks on match end,
			-- hero select and toggle), then wait for the rare fallback.
			local last = (shared and shared.last_points_reply_at) or 0
			if last == 0 or (t - last) >= 20 then
				next_gc_ask_t = t + GC_ASK_FALLBACK
				UI.ask_gc_event_points()
			else
				next_gc_ask_t = t + 10
			end
		end
		UI.refresh_status()
	end

	function ach_mod.OnUpdate()
		local t = os.clock()
		if t < next_inv_t then return end
		next_inv_t = t + 1.5
		if not (Engine and Engine.IsInGame and Engine.IsInGame() and Engine.GetLevelNameShort() == "camp") then return end
		local hero = Heroes.GetLocal()
		if not hero or not Entity.IsAlive(hero) then return end
		if shared.boss_killed then
			ACH.commit_pending_souvenirs()
		end
		for _, slot in ipairs({0, 1, 2, 3, 4, 5, 6, 7, 8, 15, 16}) do
			local it = NPC.GetItemByIndex(hero, slot)
			if it and Entity.IsAbility(it) then
				local ok_n, nm = pcall(Ability.GetName, it)
				if ok_n and type(nm) == "string" then
					if ACH.is_relic(nm) then
						ACH.mark_relic(nm)
					elseif nm:find("^item_dark_carnival_relic_") then
						ACH.mark_pending_souvenir(nm)
					end
				end
			end
		end
		for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
			local ok_m, mn = pcall(Modifier.GetName, m)
			if ok_m and type(mn) == "string" and (mn:find("^modifier_item_dark_carnival_relic_") or mn:find("^modifier_dark_carnival_relic_")) then
				ACH.mark_pending_souvenir(mn)
			end
		end
		UI.refresh_status()
	end

	function ach_mod.OnGameEnd()
		ACH.reset_run()
		UI.refresh_status()
	end

	return ach_mod
end
