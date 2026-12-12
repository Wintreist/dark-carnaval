-- Self-Play state, helpers and menu glue (extracted from selfplay.lua).
-- Shared state comes from DCSP; module-private locals stay local.
return function(env, DCSP)
--#region State
local TAG = "dc_selfplay"
local ORDER = Enum.UnitOrder
local ISSUER = Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY
local NPC_PREFIX = "npc_dota_dark_carnival_funhouse_event_npc_"
local SHOPKEEPER = NPC_PREFIX .. "funhouse_shopkeeper"
local PLATE = "modifier_dark_carnival_pressure_plate_standing"

local run = {
	on = false,
	task = "off", detail = nil,
	next_think = 0, next_order = 0, last_move = nil,
	-- server events
	arrow = nil, hints = {}, dialog = nil,
	-- airlock bookkeeping, reset when a stage starts
	talked = {}, visits = {}, train_blocked = {}, plate_try = 0, plate_spot = nil, plate_since = 0, airlock = nil,
	old_npcs = {}, old_airlocks = {}, old_npc_pts = {}, old_al_pts = {}, old_plate_pts = {},
	bad_airlocks = {}, entry_airlocks = {}, bad_airlock_npcs = {}, cur_airlock_seen = {npcs = {}, als = {}},
	-- read from the hud
	objectives = {}, in_airlock = false, encounter = "", boss_room = false,
}

local function now()
	return GameRules.GetGameTime()
end

local function in_mode()
	local tc = os.clock()
	if run._in_mode_t and tc < run._in_mode_t then return run._in_mode_v end
	local v = Engine.IsInGame() and Engine.GetLevelNameShort() == "camp"
	run._in_mode_v = v
	run._in_mode_t = tc + 0.25
	return v
end

local function push_shared_log(line)
	local buf = DCSP.shared.recent_logs
	if not buf then buf = {}; DCSP.shared.recent_logs = buf end
	local t_now = os.clock()
	buf[#buf + 1] = {t = t_now, s = line}
	-- Keep the last ~60 seconds (up to 180 lines) for F8 bug reports. Trim in one batch:
	-- a per-line table.remove(1) shifted the whole array on every log during bursts.
	local drop = #buf - 180
	if drop < 0 then drop = 0 end
	while drop < #buf and (t_now - (buf[drop + 1].t or 0)) > 62 do drop = drop + 1 end
	if drop > 0 then table.remove(buf, 1, drop) end
end
DCSP.shared.push_log = push_shared_log

local function log(...)
	local gt = (GameRules and GameRules.GetGameTime) and GameRules.GetGameTime() or 0
	local parts = {string.format("%.1f", gt)}
	for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
	local msg = table.concat(parts, " ")
	push_shared_log("[SP] " .. msg)
	if not DCSP.ui.debug:Get() then return end
	print("[SelfPlay] " .. msg)
end

-- Dev-only performance counters (flushed once per second from OnUpdate/OnDraw).
local perf = {next = 0}
local _dev_widget
local function dev_mode()
	if _dev_widget == nil then
		local ok, w = pcall(function()
			return Menu and Menu.Find and Menu.Find("SettingsHidden", "", "", "", "Main", "Developer Mode")
		end)
		_dev_widget = (ok and w) or false
		if not _dev_widget then return false end
	end
	local ok, on = pcall(function() return _dev_widget:Get() end)
	return ok and on == true
end

-- Post-boss diagnostics: every sampled call is accumulated (n / max / avg) and one summary
-- line is flushed per key at most every 20 s of Developer Mode. Periodic summaries are the
-- point: a freeze at event end shows up as a key whose max/n keeps climbing, not as a single
-- slow sample. Without Developer Mode or without a boss kill there is no output at all.
function DCSP.hot_log(key, msg, cost_ms)
	if not DCSP.run.boss_killed_at then
		local killed = DCSP.run.boss_killed
			or (DCSP.run.objectives and DCSP.run.objectives.DefeatBoss == true)
		if killed then DCSP.run.boss_killed_at = DCSP.now() end
	end
	local t0 = DCSP.run.boss_killed_at or DCSP.run.gate_open_at
	if not t0 then return end
	local since = DCSP.now() - t0
	if since > 150 then return end

	local key_id = tostring(key)
	local agg = DCSP.run.hot
	if not agg or agg.t0 ~= t0 then
		agg = {t0 = t0, keys = {}}
		DCSP.run.hot = agg
	end
	local a = agg.keys[key_id]
	if not a then
		a = {n = 0, sum = 0, max = 0, hits = 0, shown = 0, at = 0, msg = ""}
		agg.keys[key_id] = a
	end
	a.hits = a.hits + 1
	a.msg = tostring(msg or "")
	if cost_ms then
		a.n = a.n + 1
		a.sum = a.sum + cost_ms
		if cost_ms > a.max then a.max = cost_ms end
	end
	if not dev_mode() then return end
	local c = os.clock()
	if c < a.at + 20 then return end
	a.at = c
	local line = string.format("[Hot +%.0fs] %s max=%.1f avg=%.1f n=%d hits=%d | %s",
		since, key_id, a.max, a.n > 0 and (a.sum / a.n) or 0, a.n, a.hits, a.msg)
	if Log and Log.Write then Log.Write(line) end
	if DCSP.shared and DCSP.shared.push_log then DCSP.shared.push_log(line) end
end
local function perf_add(key, ms)
	local p = perf[key]
	if not p then p = {sum = 0, max = 0, n = 0}; perf[key] = p end
	p.sum = p.sum + ms
	p.n = p.n + 1
	if ms > p.max then p.max = ms end
end

local function set_task(task, detail)
	if task ~= run.task or detail ~= run.detail then
		local t_now = now()
		local is_combat_flip = (task == "fight" or task == "approach" or task == "evade" or task == "kite")
			and (run.task == "fight" or run.task == "approach" or run.task == "evade" or run.task == "kite")
		if not is_combat_flip or (t_now - (run.last_cflip_log or 0)) >= 0.85 then
			log("task", task, detail or "")
			if is_combat_flip then run.last_cflip_log = t_now end
		end
	end
	run.task, run.detail = task, detail
	DCSP.shared.cur_task, DCSP.shared.cur_detail = task, detail
	DCSP.shared.cur_objectives = run.objectives
end


-- shared with the other Self-Play modules
DCSP.TAG = TAG
DCSP.ORDER = ORDER
DCSP.ISSUER = ISSUER
DCSP.NPC_PREFIX = NPC_PREFIX
DCSP.SHOPKEEPER = SHOPKEEPER
DCSP.PLATE = PLATE
DCSP.run = run
DCSP.now = now
DCSP.in_mode = in_mode
DCSP.log = log
DCSP.perf = perf
DCSP.dev_mode = dev_mode
DCSP.perf_add = perf_add
DCSP.set_task = set_task
end
