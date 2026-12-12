-- Achievements menu, status labels and tooltip probe queue.
return function(env, ACH)
	local __require = env.require
	local protobuf = __require("protobuf")
	local JSON = __require("assets.JSON")
	local PAGES = __require("assets.menu")

	local TEXT = {
		en = {
			group = "Achievements",
			souvenirs = "Farm Souvenirs",
			souvenirs_tip = "Prioritizes uncollected souvenirs in NPC/DoorPrize dialogs and LTO.\nFalls back to normal best-pick when all offered souvenirs are already collected.",
			relics = "Farm Relics",
			relics_tip = "Pins and crafts uncollected Dark Carnival relics in the shop while keeping your core build viable.",
			diff5 = "Diff 5+ Hero Rotation",
			diff5_tip = "Auto-Pick prioritizes unlocked heroes that haven't beaten Difficulty 5 (Puppet King) yet.",
			diff5_buy = "Auto-Buy Diff 5+ Heroes",
			diff5_buy_tip = "Automatically spends 100 Cogs to unlock the next missing hero for Diff 5+ when no unlocked un-cleared heroes remain.",
			diff5_warn = "[!] Select Difficulty 5 in game",
			dump = "Scan Achievements",
			dump_tip = "Open the Achievements tab in Dota's main menu and click.\nAuto-scans all (i) tooltips and updates your Souvenirs / Relics / 5+ counters.",
			status_sr = "Souv: %d/186 · Rel: %d/22",
			status_d5 = "Diff 5+ wins: %d/31",
			pending_fmt = " (+%d)",
		},
		ru = {
			group = "Достижения",
			souvenirs = "Фарм сувениров",
			souvenirs_tip = "В диалогах и LTO берёт ещё не собранные сувениры.\nЕсли все предложенные уже собраны — работает обычная логика.",
			relics = "Фарм реликвий",
			relics_tip = "Закрепляет и собирает недостающие реликвии без поломки основного билда.",
			diff5 = "Герои для 5+ сложности",
			diff5_tip = "Авто-пик в первую очередь берёт открытых героев, ещё не выигрывавших 5-ю сложность.",
			diff5_buy = "Покупать героев для 5+",
			diff5_buy_tip = "Автоматически покупает следующего недостающего героя за 100 шестерёнок, если открытые герои без победы на 5+ закончились.",
			diff5_warn = "[!] Выберите 5-ю сложность в игре",
			dump = "Сканировать ачивки",
			dump_tip = "Откройте вкладку достижений в меню Доты и нажмите.\nАвтоматически обойдёт все (i)-подсказки и обновит счётчики сувениров, реликвий и побед 5+.",
			status_sr = "Сув: %d/186 · Рел: %d/22",
			status_d5 = "Победы 5+: %d/31",
			pending_fmt = " (+%d)",
		},
	}

	local language_setting = Menu.Find("SettingsHidden", "", "", "", "Main", "Language")
	local language_name = language_setting and language_setting:List()[language_setting:Get() + 1]
	local language_code = language_name and language_name:match("%a+")
	local S = TEXT[language_code] or TEXT.en

	local ach_group = PAGES.group(PAGES.pick, "Achievements")
	ach_group:ForceLocalization(S.group)

	-- Hide legacy widgets from earlier dev builds on hot-reload
	for _, old_w in ipairs({"Diff 5 Reminder", "Dump Achievements"}) do
		local ow = ach_group:Find(old_w)
		if ow and ow.Visible then pcall(ow.Visible, ow, false) end
	end

	local ui = {}
	ui.souvenirs = ach_group:Find("Farm Souvenirs") or ach_group:Switch("Farm Souvenirs", false, "\u{f06b}")
	ui.souvenirs:ForceLocalization(S.souvenirs)
	ui.souvenirs:ToolTip(S.souvenirs_tip)

	ui.relics = ach_group:Find("Farm Relics") or ach_group:Switch("Farm Relics", false, "\u{f3a5}")
	ui.relics:ForceLocalization(S.relics)
	ui.relics:ToolTip(S.relics_tip)

	ui.diff5 = ach_group:Find("Diff 5 Hero Order") or ach_group:Switch("Diff 5 Hero Order", false, "\u{f521}")
	ui.diff5:ForceLocalization(S.diff5)
	ui.diff5:ToolTip(S.diff5_tip)

	local diff5_gear = ui.diff5:Gear("Diff 5 Settings")
	ui.diff5_buy = diff5_gear:Find("Auto-Buy Diff5 Heroes") or diff5_gear:Switch("Auto-Buy Diff5 Heroes", true, "\u{f09c}")
	ui.diff5_buy:ForceLocalization(S.diff5_buy)
	ui.diff5_buy:ToolTip(S.diff5_buy_tip)

	ui.status = ach_group:Find("Achievement Progress") or ach_group:Label("Achievement Progress")
	pcall(function() ui.status:ForceLocalization(string.format(S.status_sr, 0, 0)) end)

	ui.status_d5 = ach_group:Find("Achievement Diff5 Progress") or ach_group:Label("Achievement Diff5 Progress")
	pcall(function() ui.status_d5:ForceLocalization(string.format(S.status_d5, 0)) end)

	ui.diff5_warn = ach_group:Find("Diff5 Warning") or ach_group:Label("Diff5 Warning")
	pcall(function() ui.diff5_warn:ForceLocalization(S.diff5_warn) end)

	ui.dump = ach_group:Find("Scan Achievements") or ach_group:Button("Scan Achievements", function() end)
	ui.dump:Icon("\u{f002}")
	ui.dump:ForceLocalization(S.dump)
	ui.dump:ToolTip(S.dump_tip)

	local U = {ui = ui, S = S}

	function U.sync_modes()
		ACH.mode_souvenirs = ui.souvenirs:Get() == true
		ACH.mode_relics = ui.relics:Get() == true
		ACH.mode_diff5 = ui.diff5:Get() == true
		ACH.mode_diff5_autobuy = ui.diff5_buy and (ui.diff5_buy:Get() == true) or false
		if ui.diff5_warn and ui.diff5_warn.Visible then
			pcall(ui.diff5_warn.Visible, ui.diff5_warn, ACH.mode_diff5)
		end
	end

	local last_sig = ""
	function U.refresh_status()
		local sv, rl, h5, pend = ACH.counts()
		local d5_flag = ACH.mode_diff5 and "1" or "0"
		local sig = string.format("%d:%d:%d:%d:%s", sv, rl, h5, pend, d5_flag)
		if sig ~= last_sig then
			last_sig = sig
			local sr_txt = string.format(S.status_sr, sv, rl)
			if pend > 0 then sr_txt = sr_txt .. string.format(S.pending_fmt, pend) end
			pcall(function() ui.status:ForceLocalization(sr_txt) end)
			pcall(function() ui.status_d5:ForceLocalization(string.format(S.status_d5, h5)) end)
			if ui.diff5_warn and ui.diff5_warn.Visible then
				pcall(ui.diff5_warn.Visible, ui.diff5_warn, ACH.mode_diff5)
			end
		end
	end

	function U.ask_gc_event_points()
		if not (protobuf and protobuf.encodeFromJSON and GC and GC.SendMessage and GC.GetSteamID) then return end
		local ok_s, raw = pcall(GC.GetSteamID)
		local steam = ok_s and math.tointeger(tonumber(raw or "")) or nil
		local account = (steam and steam > 76561197960265728) and (steam - 76561197960265728) or nil
		if not account then return end
		local payload = JSON and JSON.encode and (select(2, pcall(JSON.encode, JSON, {event_id = 54, account_id = account}))) or nil
		if not payload then return end
		local ok, req = pcall(protobuf.encodeFromJSON, "CMsgDOTAGetEventPoints", payload)
		if ok and req and req.binary then
			pcall(GC.SendMessage, req.binary, 7387, req.size)
		end
	end

	ui.souvenirs:SetCallback(function() U.sync_modes() end)
	ui.relics:SetCallback(function() U.sync_modes() end)
	ui.diff5:SetCallback(function() U.sync_modes() end)
	ui.diff5_buy:SetCallback(function() U.sync_modes() end)

	U.probe = {queue = {}, idx = 1, phase = nil, next_t = 0}
	local JS_MOUSE_OVER = "(function(){try{var p=$.GetContextPanel();if(p)$.DispatchEvent('MouseOver',p);}catch(e){}})();"
	local JS_MOUSE_OUT  = "(function(){try{var p=$.GetContextPanel();if(p)$.DispatchEvent('MouseOut',p);}catch(e){}})();"

	local function collect_ach_info_panels()
		local list = {}
		if not (Panorama and Panorama.GetPanelByName) then return list end
		local ok_d, dash = pcall(Panorama.GetPanelByName, "DotaDashboard", false)
		if not (ok_d and dash) then return list end
		local ok_al, ach_list = pcall(dash.FindChildTraverse, dash, "AchievementList")
		if not (ok_al and ach_list) then return list end
		local function pcall1(fn, ...) local ok, r = pcall(fn, ...); return ok and r or nil end
		local n = pcall1(ach_list.GetChildCount, ach_list) or 0
		for i = 0, n - 1 do
			local row = pcall1(ach_list.GetChild, ach_list, i)
			if row and pcall1(row.IsValid, row) then
				local status_row = pcall1(row.FindChildTraverse, row, "AchievementStatusRow")
				if status_row and pcall1(status_row.IsValid, status_row) then
					local sc = pcall1(status_row.GetChildCount, status_row) or 0
					local picked = nil
					for j = 0, sc - 1 do
						local ch = pcall1(status_row.GetChild, status_row, j)
						if ch and pcall1(ch.IsValid, ch) and pcall1(ch.IsVisible, ch) == true then
							local cls = pcall1(ch.GetClassList, ch) or {}
							local cs = type(cls) == "table" and table.concat(cls, " "):lower() or ""
							local cid = (pcall1(ch.GetID, ch) or ""):lower()
							if cs:find("info", 1, true) or cid:find("info", 1, true) or cs:find("tooltip", 1, true) then
								picked = ch
								break
							end
						end
					end
					if picked then list[#list + 1] = picked end
				end
			end
		end
		return list
	end

	function U.probe_active() return U.probe.phase ~= nil end
	function U.reset_probe() U.probe.phase, U.probe.queue = nil, {} end

	-- One tooltip hover/read step. Called from OnFrame while the achievements page is open.
	function U.step_probe(t)
		local pr = U.probe
		if not pr.phase or t < pr.next_t then return end
		local p = pr.queue[pr.idx]
		local ok_v, valid = false, false
		if p and p.IsValid then ok_v, valid = pcall(p.IsValid, p) end
		if not (ok_v and valid) then
			pr.idx = pr.idx + 1
			if pr.idx > #pr.queue then
				U.reset_probe()
				U.refresh_status()
			else
				pr.phase = "over"
				pr.next_t = t + 0.02
			end
		elseif pr.phase == "over" then
			pcall(Engine.RunScript, JS_MOUSE_OVER, p)
			pr.phase = "read"
			pr.next_t = t + 0.18
		else
			ACH.capture_live_tooltip(true)
			pcall(Engine.RunScript, JS_MOUSE_OUT, p)
			pr.idx = pr.idx + 1
			pr.phase = (pr.idx <= #pr.queue) and "over" or nil
			pr.next_t = t + 0.08
			U.refresh_status()
		end
	end

	ui.dump:SetCallback(function()
		U.sync_modes()
		U.ask_gc_event_points()
		ACH.capture_live_tooltip(true)
		ACH.scan_dashboard(false, "manual_btn")
		if Panorama and Panorama.GetPanelByName and Engine and Engine.RunScript then
			U.probe.queue = collect_ach_info_panels()
			U.probe.idx = 1
			U.probe.phase = (#U.probe.queue > 0) and "over" or nil
			U.probe.next_t = os.clock() + 0.05
		end
		U.refresh_status()
	end)

	U.sync_modes()
	U.refresh_status()
	return U
end
