-- Souvenirs, relics and Diff 5+ hero tracking (was part of DarkCarnaval/ach.lua).
return function(env, M)
	local Log = Log

	local function tbl_count(t)
		local n = 0
		for _, v in pairs(t) do
			if v then n = n + 1 end
		end
		return n
	end

	-- Our own account id, derived from the Steam session by assets.event. Event 54 replies
	-- carry account_id; without this check a lobby teammate's reply overwrites our progress.
	local function my_account_id()
		local ok, INFO = pcall(env.require, "assets.event")
		if not (ok and INFO and INFO.account_id) then return nil end
		local ok_acc, acc = pcall(INFO.account_id)
		return ok_acc and tonumber(acc) or nil
	end

	local function sets_equal(a, b)
		for k, v in pairs(a) do if v and not b[k] then return false end end
		for k, v in pairs(b) do if v and not a[k] then return false end end
		return true
	end

	local ID_TO_ITEM = nil
	local function id_to_item()
		if ID_TO_ITEM then return ID_TO_ITEM end
		ID_TO_ITEM = {}
		local ok, ids = pcall(env.require, "assets.item_ids")
		if ok and type(ids) == "table" then
			for iname, iid in pairs(ids) do
				local n = tonumber(iid)
				if n and type(iname) == "string" and not ID_TO_ITEM[n] then ID_TO_ITEM[n] = iname end
			end
		end
		for iid, iname in pairs(M.GC_ANTIQUE_ID or {}) do ID_TO_ITEM[iid] = iname end
		return ID_TO_ITEM
	end

	local function clean_souvenir_key(key)
		if not key or key == "" then return "" end
		return tostring(key)
			:gsub("^modifier_item_dark_carnival_relic_", "")
			:gsub("^modifier_dark_carnival_relic_", "")
			:gsub("^item_dark_carnival_relic_", "")
	end

	function M.has_souvenir(key)
		local k = clean_souvenir_key(key)
		if k == "" then return false end
		return M.souvenirs[k] == true or M.pending_souvenirs[k] == true
	end

	function M.mark_pending_souvenir(key)
		local k = clean_souvenir_key(key)
		if k == "" or M.souvenirs[k] or M.pending_souvenirs[k] then return false end
		if M.first_boss_cleared then
			M.souvenirs[k] = true
			M.save()
			Log.Write("[DC-Ach] Зачтён сувенир (после 1-го босса): " .. k)
		else
			M.pending_souvenirs[k] = true
			Log.Write("[DC-Ach] Подобран сувенир (ждёт 1-го босса): " .. k)
		end
		return true
	end

	function M.commit_pending_souvenirs()
		M.first_boss_cleared = true
		local added = 0
		for k, v in pairs(M.pending_souvenirs) do
			if v and not M.souvenirs[k] then
				M.souvenirs[k] = true
				added = added + 1
			end
		end
		M.pending_souvenirs = {}
		if added > 0 then
			M.save()
			Log.Write(string.format("[DC-Ach] После босса зачтено сувениров: +%d (всего %d)", added, tbl_count(M.souvenirs)))
		end
	end

	function M.reset_run()
		M.pending_souvenirs = {}
		M.first_boss_cleared = false
	end

	function M.is_relic(item_name)
		return item_name ~= nil and M.RELIC_ITEMS[item_name] == true
	end

	function M.has_relic(item_name)
		return item_name ~= nil and M.relics[item_name] == true
	end

	function M.is_target_relic(item_name)
		return M.mode_relics == true and M.is_relic(item_name) and not M.has_relic(item_name)
	end

	function M.mark_relic(item_name)
		if not item_name or not M.is_relic(item_name) or M.relics[item_name] then return false end
		M.relics[item_name] = true
		M.save()
		Log.Write("[DC-Ach] Зачтена реликвия: " .. item_name .. string.format(" (всего %d/22)", tbl_count(M.relics)))
		return true
	end

	function M.has_diff5(hero_short)
		if not hero_short then return false end
		local h = tostring(hero_short):gsub("^npc_dota_hero_", "")
		return M.diff5_heroes[h] == true
	end

	function M.mark_diff5(hero_short)
		if not hero_short then return false end
		local h = tostring(hero_short):gsub("^npc_dota_hero_", "")
		if h == "" or M.diff5_heroes[h] then return false end
		M.diff5_heroes[h] = true
		M.save()
		Log.Write("[DC-Ach] Зачтён герой для 5+ сложности: " .. h .. string.format(" (всего %d/31)", tbl_count(M.diff5_heroes)))
		return true
	end

	function M.on_gc_event_points(response)
		if type(response) ~= "table" or tonumber(response.event_id) ~= 54 then return end
		-- Ignore other players' replies (lobby teammates): they would overwrite our own
		-- Diff 5+ / action counters with their progress.
		local my_acc = my_account_id()
		local resp_acc = tonumber(response.account_id)
		if my_acc and resp_acc and resp_acc ~= my_acc then return end
		if resp_acc and not M.account_id then M.account_id = resp_acc end
		local meta = {}
		for k, v in pairs(response) do
			if type(v) ~= "table" then
				meta[tostring(k)] = v
			elseif k ~= "completed_actions" then
				meta[tostring(k) .. "_len"] = #v
			end
		end
		M.gc_meta = meta
		local actions = response.completed_actions
		if type(actions) ~= "table" then return end
		local changed = false
		for _, act in ipairs(actions) do
			local id = tonumber(act.action_id)
			local times = tonumber(act.times_completed or 1) or 1
			if id then
				local sk = tostring(id)
				if M.gc_actions[sk] ~= times then
					M.gc_actions[sk] = times
					changed = true
				end
				if id >= 14400 and id <= 14430 and times > 0 then
					local h = M.DIFF5_HERO_ORDER[id - 14400 + 1]
					if h and not M.diff5_heroes[h] then
						M.diff5_heroes[h] = true
						changed = true
					end
				end
			end
		end
		if changed then M.save() end
	end

	-- Authoritative achievements snapshot from CMsgClientToGCDarkCarnivalGetPlayerStats (9144).
	function M.on_gc_player_stats(response)
		if type(response) ~= "table" then return end
		local my_acc = my_account_id() or M.account_id
		local resp_acc = tonumber(response.account_id)
		if my_acc and resp_acc and resp_acc ~= my_acc then return end
		if resp_acc and not M.account_id then M.account_id = resp_acc end

		local raw_sv = type(response.collected_souvenir_ids) == "table" and response.collected_souvenir_ids or {}
		local raw_rl = type(response.collected_antique_ids) == "table" and response.collected_antique_ids or {}
		local gp = type(response.stat_values) == "table" and (tonumber(response.stat_values[1]) or 0) or nil
		-- Empty transient response must not wipe a verified non-empty cache for this account.
		if #raw_sv == 0 and #raw_rl == 0 and (gp == nil or gp > 0)
			and (next(M.souvenirs) ~= nil or next(M.relics) ~= nil) then
			return
		end

		local ids = id_to_item()
		local fresh_sv = {}
		for _, raw_id in ipairs(raw_sv) do
			local nid = tonumber(raw_id)
			if nid then
				local iname = ids[nid]
				local key = iname and clean_souvenir_key(iname) or ("id_" .. tostring(nid))
				if key ~= "" then fresh_sv[key] = true end
			end
		end
		local fresh_rl = {}
		for _, raw_id in ipairs(raw_rl) do
			local nid = tonumber(raw_id)
			local iname = nid and (M.GC_ANTIQUE_ID or {})[nid] or nil
			if iname then fresh_rl[iname] = true end
		end

		local changed = false
		if not sets_equal(fresh_sv, M.souvenirs) then M.souvenirs = fresh_sv; changed = true end
		if not sets_equal(fresh_rl, M.relics) then M.relics = fresh_rl; changed = true end
		if type(response.stat_values) == "table" then
			local st = {}
			local names = M.GC_STAT_NAMES or {"games_played", "games_beaten", "second_form_defeats", "total_kills",
				"most_kills_in_run", "total_damage", "most_damage_in_run", "most_damage_in_beaten_run",
				"highest_ability_level", "total_healing", "total_gold"}
			for i, nm in ipairs(names) do st[nm] = tonumber(response.stat_values[i]) or 0 end
			M.gc_stats = st
		end
		if changed then
			M.save()
			local sv, rl, h5 = M.counts()
			Log.Write(string.format("[DC-Ach] GC 9144 синк: сувениры %d/186, реликвии %d/22, 5+ герои %d/31", sv, rl, h5))
		end
	end
end
