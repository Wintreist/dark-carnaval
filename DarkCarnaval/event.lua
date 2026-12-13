-- Centralised Dark Carnival data layer.
--
-- The GC is strictly request/response (there is no push channel), so every value
-- below is a cache filled asynchronously by reply messages. Public getters never
-- block and never send anything: they return the last known snapshot immediately.
-- Callers decide when the cache is stale (match end, purchase, toggle, script
-- start) and call invalidate + request; a bounded retry covers a lost reply.
return function(env)
	local __require = env.require

	local ok_pb, protobuf = pcall(__require, "protobuf")
	if not ok_pb then protobuf = nil end
	local ok_js, JSON_MOD = pcall(__require, "assets.JSON")
	if not ok_js then JSON_MOD = JSON end

	local M = {}

	M.EVENT_ID = 54
	M.ACTION = {level = 12000, cogs_in = 9000, cogs_out = 9001}
	M.MSG = {
		points = 7387, points_reply = 7388,
		buy_level = 9131, buy_level_reply = 9132,
		save = 9133, save_reply = 9134,
		unlock = 9139, unlock_reply = 9140,
		stats = 9143, stats_reply = 9144,
		ow_get = 8944, ow_get_reply = 8945,
	}
	M.SEASON_OVERWORLD = {[1] = 11, [2] = 12}

	local now = os.clock

	-- Developer Mode only: no periodic logs in the normal mode.
	local DEV = __require("assets.dev")
	local dev_log = DEV.log

	local function json_encode(tbl)
		if not JSON_MOD then return nil end
		if type(JSON_MOD.encode) == "function" then
			local ok, res = pcall(JSON_MOD.encode, JSON_MOD, tbl)
			if ok and type(res) == "string" then return res end
			local ok2, res2 = pcall(JSON_MOD.encode, tbl)
			if ok2 and type(res2) == "string" then return res2 end
		end
		return nil
	end

	local function json_decode(str)
		if not (JSON_MOD and type(str) == "string" and str ~= "") then return nil end
		if type(JSON_MOD.decode) == "function" then
			local ok, res = pcall(JSON_MOD.decode, JSON_MOD, str)
			if ok and type(res) == "table" then return res end
			local ok2, res2 = pcall(JSON_MOD.decode, str)
			if ok2 and type(res2) == "table" then return res2 end
		end
		return nil
	end

	local state = {
		account = nil,
		season = nil,
		level = 0, cogs = 0,
		unlocked = {},
		actions = {},
		known = false,
		points_at = 0,
		points_raw = nil,

		tickets = {season = nil, ow = nil, counts = {}, at = 0},
		want_tickets = true,

		points_sent_at = -100,
		points_retry_at = 0,
		points_retries = 0,
		stats_sent_at = -100,
		stats_retry_at = 0,
		stats_retries = 0,
		stats_raw = nil,
		stats_at = 0,
		stats_ok = false,
		stats_fail = 0,
		stats_disabled = false,
		need_stats = false,
		ow_sent_at = -100,
		ow_retry_at = 0,
		ow_retries = 0,
		pending_ow = nil,
	}

	local points_subs, ticket_subs, stats_subs = {}, {}, {}

	-- Remember the last act immediately: the points reply corrects it if the player
	-- switched acts, and the overworld request can start before the reply arrives.
	do
		if Config and Config.ReadInt then
			local ok, cached = pcall(Config.ReadInt, "dc_tickets", "season", 0)
			if ok and cached and cached > 0 then
				state.season = cached
				state.tickets.season = cached
			end
		end
	end

	local function account_id()
		-- Derived from the current Steam session (never hardcoded) and cached: the
		-- account cannot change without restarting the game/cheat.
		if state.account then return state.account end
		if not (GC and GC.GetSteamID) then return nil end
		local ok, raw = pcall(GC.GetSteamID)
		local steam = ok and math.tointeger(tonumber(raw or "")) or nil
		if steam and steam > 76561197960265728 then
			state.account = steam - 76561197960265728
		end
		return state.account
	end

	local function send(name, body, msg_type)
		if not (protobuf and protobuf.encodeFromJSON and GC and GC.SendMessage) then return false end
		local payload = json_encode(body)
		if not payload then return false end
		local ok, request = pcall(protobuf.encodeFromJSON, name, payload)
		if not (ok and request and request.binary) then return false end
		local ok_s, sent = pcall(GC.SendMessage, request.binary, msg_type, request.size)
		return ok_s and sent ~= false
	end

	--#region Public cache

	function M.season()
		return state.season
	end

	function M.known()
		return state.known == true
	end

	function M.overworld_id(season)
		return M.SEASON_OVERWORLD[season or state.season]
	end

	function M.account_id()
		return account_id()
	end

	--- Last known points snapshot. Never blocks; `known == false` means "stale".
	function M.points()
		return {
			known = state.known,
			level = state.level,
			cogs = state.cogs,
			unlocked = state.unlocked,
			actions = state.actions,
			season = state.season,
			raw = state.points_raw,
			at = state.points_at,
		}
	end

	--- Last known ticket inventory. Empty counts mean "not received yet".
	function M.tickets()
		return {
			counts = state.tickets.counts,
			season = state.tickets.season,
			ow = state.tickets.ow,
			at = state.tickets.at,
		}
	end

	function M.on_points(fn)
		if type(fn) == "function" then points_subs[#points_subs + 1] = fn end
	end

	function M.on_tickets(fn)
		if type(fn) == "function" then ticket_subs[#ticket_subs + 1] = fn end
	end

	-- Authoritative GC achievements snapshot (9144): souvenirs, antiques and career stats.
	function M.on_stats(fn)
		if type(fn) == "function" then stats_subs[#stats_subs + 1] = fn end
	end

	function M.stats_raw()
		return state.stats_raw
	end

	-- Ticket counts are only useful while "Farm Scarce Tickets" is on.
	function M.set_want_tickets(on)
		state.want_tickets = on ~= false
	end

	--#endregion
	--#region Cache invalidation

	--- Mark points stale (after a match, a purchase, hero select, ...).
	--- Getters keep returning the old values until a fresh reply arrives.
	function M.invalidate(reason)
		-- Only a fresh->stale transition forces an immediate request; invalidating an
		-- already stale cache must not bypass the same-tick coalescing (two modules
		-- asking after one match would otherwise send two identical requests).
		if state.known then state.dirty = true end
		state.known = false
		state.points_retry_at, state.points_retries = 0, 0
		state.stale_reason = reason
	end

	--- Drop the ticket inventory (per act/match).
	function M.invalidate_tickets()
		state.tickets.counts = {}
		state.tickets.ow = nil
		state.pending_ow = nil
		state.tickets_dirty = true
		state.ow_retry_at, state.ow_retries = 0, 0
	end

	--#endregion
	--#region Requests (async, never blocking)

	--- Ask the GC for cogs/level/unlocks. Returns true when the request was sent.
	function M.request_points(reason)
		if not protobuf then return false end
		local t = now()
		-- Coalesce requests fired from several callbacks in the same tick, but always
		-- send after an explicit invalidate (that is a real change, not a duplicate).
		if not state.dirty and t - state.points_sent_at < 0.5 then return false end
		state.dirty = false
		state.points_sent_at = t
		state.points_retry_at, state.points_retries = t + 3.0, 0
		local req = {event_id = M.EVENT_ID}
		local acc = account_id()
		if acc then req.account_id = acc end
		dev_log(string.format("[Tickets] request points (event=%s%s)",
			tostring(M.EVENT_ID), reason and (", reason=" .. tostring(reason)) or ""))
		return send("CMsgDOTAGetEventPoints", req, M.MSG.points)
	end

	--- Ask for the ticket inventory of the current act.
	function M.request_tickets(reason)
		local ow = M.overworld_id()
		if not ow then return false end
		local t = now()
		-- Coalesce: same act already fetched recently, or a request for it is still in
		-- flight. Without this the hero-select loop could request the inventory every 0.5 s.
		if not state.tickets_dirty and state.tickets.ow == ow
			and t - (state.tickets.at or 0) < 5 then
			return false
		end
		if not state.tickets_dirty and state.pending_ow == ow
			and t - state.ow_sent_at < 5 then
			return false
		end
		if not state.tickets_dirty and t - state.ow_sent_at < 0.5 then return false end
		state.tickets_dirty = false
		state.ow_sent_at = t
		state.ow_retry_at, state.ow_retries = t + 3.0, 0
		state.pending_ow = ow
		dev_log(string.format("[Tickets] request overworld=%s%s",
			tostring(ow), reason and (", reason=" .. tostring(reason)) or ""))
		return send("CMsgClientToGCOverworldGetUserData", {overworld_id = ow}, M.MSG.ow_get)
	end

	--- Ask the GC for the authoritative achievements snapshot (souvenirs, antiques, stats).
	function M.request_stats(reason, force)
		if not protobuf then return false end
		if state.stats_disabled and not force then return false end
		local t = now()
		-- The snapshot rarely changes: do not re-request it on every Event 54 reply.
		if not force and state.stats_ok and (t - state.stats_at) < 300 then return false end
		if t - state.stats_sent_at < 5 then return false end
		state.stats_sent_at = t
		local req = {}
		local acc = account_id()
		if acc then req.account_id = acc end
		dev_log(string.format("[Tickets] request stats (9143%s)", reason and (", reason=" .. tostring(reason)) or ""))
		local ok = send("CMsgClientToGCDarkCarnivalGetPlayerStats", req, M.MSG.stats)
		if not ok then
			-- Encoding/transport failed: retrying in a tight loop only spams the GC.
			state.stats_fail = (state.stats_fail or 0) + 1
			if state.stats_fail >= 3 then state.stats_disabled = true end
			state.stats_retry_at = 0
			return false
		end
		state.stats_retry_at = t + 5.0
		return true
	end

	--#endregion
	--#region Reply handling

	local function decode(name, msg)
		if not (protobuf and protobuf.decodeToJSON) then return nil end
		if not (msg and msg.binary_buffer_recv and (msg.size or 0) > 0) then return nil end
		local ok, js = pcall(protobuf.decodeToJSON, name, msg.binary_buffer_recv, msg.size)
		if not (ok and js) then return nil end
		return json_decode(js)
	end

	local function apply_points(response)
		if type(response) ~= "table" then return end
		-- Event 54 replies include account_id and are also delivered for lobby teammates.
		-- Never let another player's snapshot overwrite our own points/level/season.
		local acc = account_id()
		local resp_acc = tonumber(response.account_id)
		if acc and resp_acc and resp_acc ~= acc then return end
		local prev_level, prev_cogs, prev_season = state.level, state.cogs, state.season
		state.points_raw = response
		local season = response.active_season_id
		if season ~= nil and season ~= state.season then
			state.season = season
			if Config and Config.WriteInt then
				pcall(Config.WriteInt, "dc_tickets", "season", season)
			end
			-- Counts are per act: never rank heroes against another act's tickets.
			if state.tickets.season ~= season then
				state.tickets.season = season
				M.invalidate_tickets()
			end
		end

		local granted, spent = 0, 0
		local level, unlocked, actions = 0, {}, {}
		for _, action in ipairs(response.completed_actions or {}) do
			local id = tonumber(action.action_id)
			local times = tonumber(action.times_completed or 1) or 1
			if id == M.ACTION.level then level = times
			elseif id == M.ACTION.cogs_in then granted = times
			elseif id == M.ACTION.cogs_out then spent = times
			elseif id and id > M.ACTION.level and id < M.ACTION.level + 100 then unlocked[id] = true end
			if id then actions[tostring(id)] = times end
		end
		state.level, state.unlocked, state.actions = level, unlocked, actions
		state.cogs = granted - spent
		state.known = true
		state.points_at = now()
		state.points_retry_at, state.points_retries = 0, 0

		local changed = (prev_level ~= state.level) or (prev_cogs ~= state.cogs) or (prev_season ~= state.season)
		local snap = M.points()
		for _, fn in ipairs(points_subs) do pcall(fn, snap, changed) end
		-- Any fresh event reply is a good moment to refresh the authoritative achievements
		-- snapshot as well, but only when the cached one is missing or older than 5 minutes.
		if not state.stats_disabled and (not state.stats_ok or (now() - state.stats_at) > 300) then
			state.need_stats = true
			state.stats_retries = 0
		end

		-- Chain the ticket inventory for the act we just learned. Never send a GC message
		-- from inside its own callback (network layer re-entrancy): let OnFrame flush it.
		if state.want_tickets then
			local ow = M.overworld_id()
			if ow and (state.tickets.ow ~= ow) then
				state.need_tickets = true
			end
		end
	end

	local function apply_tickets(response)
		local list = response and response.user_data and response.user_data.token_inventory
			and response.user_data.token_inventory.token_counts
		local counts = {}
		if type(list) == "table" then
			for _, tc in ipairs(list) do
				local id = tonumber(tc.token_id)
				if id then counts[id] = tonumber(tc.token_count) or 0 end
			end
		end
		state.tickets.counts = counts
		state.tickets.ow = state.pending_ow or M.overworld_id()
		state.pending_ow = nil
		state.tickets.season = state.season
		state.tickets.at = now()
		state.ow_retry_at, state.ow_retries = 0, 0
		local snap = M.tickets()
		for _, fn in ipairs(ticket_subs) do pcall(fn, snap) end
	end

	local function apply_stats(response)
		if type(response) ~= "table" then return end
		local acc = account_id()
		local resp_acc = tonumber(response.account_id)
		if acc and resp_acc and resp_acc ~= acc then return end
		state.stats_raw = response
		state.stats_at = now()
		state.stats_ok = true
		state.stats_fail = 0
		state.stats_disabled = false
		state.stats_retry_at, state.stats_retries = 0, 0
		for _, fn in ipairs(stats_subs) do pcall(fn, response) end
	end

	function M.OnGCMessage(msg)
		-- Every GC message is also processed by the game itself. Never report "not handled"
		-- from a script callback: a falsey result made GC replies (StartFindingMatchResponse,
		-- profile card, showcase) look like timeouts and restarted the GC connection.
		if not (msg and msg.binary_buffer_recv and (msg.size or 0) > 0) then return true end
		local t = msg.msg_type
		if t == M.MSG.points_reply then
			local r = decode("CMsgDOTAGetEventPointsResponse", msg)
			if r and r.event_id == M.EVENT_ID then
				apply_points(r)
				return true
			end
		elseif t == M.MSG.ow_get_reply then
			local r = decode("CMsgClientToGCOverworldGetUserDataResponse", msg)
			if r then
				apply_tickets(r)
				return true
			end
		elseif t == M.MSG.stats_reply then
			local r = decode("CMsgClientToGCDarkCarnivalGetPlayerStatsResponse", msg)
			if r then
				apply_stats(r)
				return true
			end
		end
		return true
	end

	--#endregion
	--#region Lifecycle

	local started = false

	function M.OnFrame()
		local t = now()
		if not started then
			-- Do not send anything just because the suite loaded: autoplay asks for a
			-- refresh when the event menu is actually available, and hero select/match
			-- end request the same data. A startup GC message used to race matchmaking.
			started = true
			return
		end
		-- Bounded retry for a lost reply: at most two attempts per request, never a
		-- periodic poll. A new event invalidates the cache and starts a new chain.
		if not state.known and state.points_retry_at > 0 and t >= state.points_retry_at then
			state.points_retry_at = 0
			if state.points_retries < 2 then
				state.points_retries = state.points_retries + 1
				M.request_points("retry")
			end
		end
		if state.need_stats then
			state.need_stats = false
			M.request_stats("points_reply")
		end
		if state.stats_retry_at > 0 and t >= state.stats_retry_at then
			state.stats_retry_at = 0
			if state.stats_retries < 2 then
				state.stats_retries = state.stats_retries + 1
				M.request_stats("retry")
			end
		end
		if state.need_tickets then
			state.need_tickets = false
			if state.want_tickets then M.request_tickets("points_reply") end
		end
		if state.want_tickets and state.tickets.ow ~= M.overworld_id()
			and state.ow_retry_at > 0 and t >= state.ow_retry_at then
			state.ow_retry_at = 0
			if state.ow_retries < 2 then
				state.ow_retries = state.ow_retries + 1
				M.request_tickets("retry")
			end
		end
	end

	--#endregion

	return M
end
