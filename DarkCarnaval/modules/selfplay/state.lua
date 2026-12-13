-- Self-Play state, helpers and menu glue (extracted from selfplay.lua).
-- Shared state comes from DCSP; module-private locals stay local.
return function(env, DCSP)
--#region State
local TAG = "dc_selfplay"
local DEV = env.require("assets.dev")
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

-- Hazard field for combat/spot_cost: particle telegraphs and predicted projectile paths recorded
-- by the sideshow scanner. Empty between stages, so this is cheap.
function DCSP.shared.danger_at(x, y)
	if not (x and y) then return 0 end
	local side = DCSP.side
	if not side then return 0 end
	local t = now()
	local danger = 0
	local hazards = side.hazards
	if hazards then
		for _, h in pairs(hazards) do
			local p = h.pos
			if p and type(p.x) == "number" then
				local dx, dy = x - p.x, y - p.y
				local r = h.r or 150
				if dx * dx + dy * dy <= r * r then danger = 1; break end
			end
		end
	end
	if danger < 1 and side.projs then
		for _, pr in pairs(side.projs) do
			local dt = t - (pr.t or t)
			if dt >= 0 and dt <= (pr.life or 5) then
				local px, py = pr.x + (pr.vx or 0) * dt, pr.y + (pr.vy or 0) * dt
				local dx, dy = x - px, y - py
				if dx * dx + dy * dy <= 135 * 135 then danger = 1; break end
			end
		end
	end
	return danger
end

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

-- Developer Mode only: decisions that explain why the bot retreats / goes backstage.
-- Unlike log(), this does not require the per-module Self-Play debug checkbox.
function DCSP.dev_log(...)
	if not DEV.on() then return end
	local gt = (GameRules and GameRules.GetGameTime) and GameRules.GetGameTime() or 0
	local parts = {string.format("%.1f", gt)}
	for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
	local msg = table.concat(parts, " ")
	push_shared_log("[SP] " .. msg)
	print("[SelfPlay] " .. msg)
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
DCSP.dev_mode = DEV.on
DCSP.perf_add = perf_add
DCSP.set_task = set_task
end
