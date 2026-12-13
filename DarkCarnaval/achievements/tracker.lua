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
end
