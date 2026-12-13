-- Achievements callback module: menu scanning and per-run relic tracking.
-- Event points come from the shared event-data cache (assets.event) as a subscription.
return function(env)
	local __require = env.require
	local ach_mod = {}

	local shared = __require("assets.shared")
	local ACH = __require("assets.ach")
	local INFO = __require("assets.event")
	local UI = require("DarkCarnaval.achievements.ui")(env, ACH)

	local next_scan_t, next_tip_t, next_inv_t = 0, 0, 0

	-- Any fresh points reply (script start, match end, purchase) feeds Diff 5 tracking.
	INFO.on_points(function(snap)
		if snap.raw then
			ACH.on_gc_event_points(snap.raw)
			UI.refresh_status()
		end
	end)

	-- Authoritative GC snapshot (9144): souvenirs/antiques, no Panorama parsing needed.
	INFO.on_stats(function(raw)
		ACH.on_gc_player_stats(raw)
		UI.refresh_status()
	end)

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
