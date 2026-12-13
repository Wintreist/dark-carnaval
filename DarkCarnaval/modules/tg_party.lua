-- Extracted from dark_carnival.lua: module tg_party
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version
local tg = {}

local protobuf = __require("protobuf")
local JSON = __require("assets.JSON")
local net = __require("assets.net")
local PAGES = __require("assets.menu")
local STATS = __require("assets.stats_data")
local shared = __require("assets.shared")
local ACH = __require("assets.ach")

local CFG = "dc_tg"
local DEFAULT_SERVER_URL = "https://dc-party-tg-bot.shukuchhi02.workers.dev"
local DUMP_DIR = Engine.GetCheatDirectory():gsub("[\\/]$", "") .. "\\assets\\data\\"

local function utf8_lo(s)
	if ACH and ACH.utf8_lower then return ACH.utf8_lower(s) end
	return type(s) == "string" and s:lower() or ""
end

local TEXT = {
	en = {
		tg_grp = "Telegram & Party",
		key = "TG Key", key_tip = "Get your personal key in @CarnivalScriptbot via /key and paste it here.\nVerifies automatically or via the button below.",
		apply = "Verify Key",
		logs = "Match Logs to TG", logs_tip = "Sends Win/Loss, duration, damage dealt, healing and difficulty to Telegram after each match.",
		test = "Send Test Log",
		bug_key = "Bug Report",
		bug_key_tip = "Press in-game to send a bug report (hero, pos, stage, task + last 60s logs) to TG.\nReply to the bot's message in Telegram to add your comment!",
		bug_btn = "Send Bug Report Now",
		bug_note = "Note (optional)",
		bug_note_tip = "Optional note attached to your next bug report (or just reply to the bot message in TG).",
		party_on = "Auto Party", party_on_tip = "Finds players via TG hub, invites/accepts incrementally (2->3->4), re-queues if someone leaves after a match.",
		diff = "Difficulty",
		diff_list = {"1 · Clown", "2 · Joker", "3 · Jester", "4 · Harlequin", "5 · Puppet King", "6 · Insanity"},
		party_size = "Party Size",
		party_size_tip = "Target party size before turning Umbrella Auto Queue ON (default 4). Players still group up incrementally as soon as 2+ search.",
		size_list = {"4/4 · Full", "3/3 · Trio", "2/2 · Duo"},
		manage_aq = "Manage Auto Queue",
		manage_aq_tip = "Turns Umbrella Auto Queue OFF while party is below target size, and ON when full and leader.",
		unlinked = "TG: not linked",
		checking = "TG: verifying...",
		linked = "TG: %s",
		err_fmt = "TG error: %s",
		party_off = "Party: off",
		party_fmt = "Party: %d/%d · %s",
		ptags = {
			search = "Searching", more = "Filling", idle = "Idle", invite = "Inviting",
			accept = "Joining", wait = "In party", leave = "Leaving", ready = "Ready",
			tg_stop = "Stopped in TG",
		},
		queue_fmt = "%s (%d in queue · D%d)",
		more_fmt = "%s (+%d)",
	},
	ru = {
		tg_grp = "Telegram и пати",
		key = "ТГ-ключ", key_tip = "Возьмите личный ключ в @CarnivalScriptbot командой /key и вставьте сюда.\nПроверяется автоматически или кнопкой ниже.",
		apply = "Проверить ключ",
		logs = "Итоги матчей в ТГ", logs_tip = "Отправляет в Telegram итог игры (Победа/Поражение, время, урон, лечение, сложность).",
		test = "Отправить тест в ТГ",
		bug_key = "Баг-репорт",
		bug_key_tip = "Нажмите в игре чтобы отправить баг-репорт (герой, координаты, этап, задача + логи за последнюю минуту) в ТГ.\nОтветьте на сообщение бота в Telegram чтобы добавить комментарий!",
		bug_btn = "Отправить баг-репорт",
		bug_note = "Комментарий (опц.)",
		bug_note_tip = "Необязательный комментарий (или просто ответьте на сообщение бота в Telegram).",
		party_on = "Авто-поиск пати", party_on_tip = "Собирает пати через сервер (сразу объединяет от 2+ чел. до нужного размера), кидает/принимает инвайты, добирает при ливе после игры.",
		diff = "Сложность",
		diff_list = {"1 · Клоун", "2 · Джокер", "3 · Шут", "4 · Арлекин", "5 · Король кукол", "6 · Безумие"},
		party_size = "Размер пати",
		party_size_tip = "Сколько человек ждать перед включением Auto Queue (по умолчанию 4). Игроки объединяются в пати сразу при 2+ в поиске.",
		size_list = {"4/4 · Фулл", "3/3 · Трио", "2/2 · Дуо"},
		manage_aq = "Управлять Auto Queue",
		manage_aq_tip = "Выключает Auto Queue в Umbrella пока пати неполная, и включает когда пати собрана и вы лидер.",
		unlinked = "ТГ: не привязан",
		checking = "ТГ: проверка...",
		linked = "ТГ: подключён (%s)",
		err_fmt = "ТГ: ошибка (%s)",
		party_off = "Пати: выкл",
		party_fmt = "Пати: %d/%d · %s",
		ptags = {
			search = "Поиск", more = "Добор", idle = "Ожидание", invite = "Инвайты",
			accept = "Вход в пати", wait = "В пати", leave = "Выход из пати", ready = "Готово",
			tg_stop = "Стоп из ТГ",
		},
		queue_fmt = "%s (в очереди: %d · D%d)",
		more_fmt = "%s (+%d)",
	},
}

local language_setting = Menu.Find("SettingsHidden", "", "", "", "Main", "Language")
local language_name = language_setting and language_setting:List()[language_setting:Get() + 1]
local language_code = language_name and language_name:match("%a+")
local S = TEXT[language_code] or TEXT.en

-- Hide legacy bloated widgets from earlier dev build when hot-reloading without restart
for grp_id, wnames in pairs({
	["Telegram & Key"] = {"Server URL", "TG Key", "Apply Key", "TG Status", "TG Match Logs", "Test TG Log"},
	["Party Finder"] = {"Auto Party Finder", "Target Difficulty", "Manage Auto Queue", "Party Status", "Dump Party Menu"},
}) do
	for _, wn in ipairs(wnames) do
		local ow = PAGES.find(PAGES.pick, grp_id, wn)
		if ow and ow.Visible then pcall(ow.Visible, ow, false) end
	end
end

local grp = PAGES.group(PAGES.pick, "Telegram & Party")
grp:ForceLocalization(S.tg_grp)

local ui = {}
local saved_key = Config.ReadString(CFG, "tg_key", "")

ui.key = grp:Find("TG Key") or grp:Input("TG Key", saved_key, "\u{f084}")
ui.key:ForceLocalization(S.key)
ui.key:ToolTip(S.key_tip)
if saved_key ~= "" and (ui.key:Get() or "") == "" then ui.key:Set(saved_key) end

-- Hide legacy Custom Server URL / Verify Key inside gear on hot-reload
do
	local old_gear = ui.key and ui.key.Find and ui.key:Find("Key Settings") or nil
	if old_gear then
		for _, wn in ipairs({"Custom Server URL", "Verify Key"}) do
			local ow = old_gear:Find(wn)
			if ow and ow.Visible then pcall(ow.Visible, ow, false) end
		end
	end
end

ui.apply = grp:Find("Verify Key Now") or grp:Button("Verify Key Now", function() end)
ui.apply:Icon("\u{f00c}")
ui.apply:ForceLocalization(S.apply)

ui.status = grp:Find("TG Party Status") or grp:Label("TG Party Status")
pcall(function() ui.status:ForceLocalization(S.unlinked) end)

ui.log_matches = grp:Find("TG Match Logs") or grp:Switch("TG Match Logs", true, "\u{f1d8}")
ui.log_matches:ForceLocalization(S.logs)
ui.log_matches:ToolTip(S.logs_tip)

local log_gear = ui.log_matches:Gear("Log Settings")
ui.test_log = log_gear:Find("Test TG Log") or log_gear:Button("Test TG Log", function() end)
ui.test_log:Icon("\u{f0c3}")
ui.test_log:ForceLocalization(S.test)

ui.bug_key = grp:Find("Bug Report Key") or grp:Bind("Bug Report Key", Enum.ButtonCode.KEY_F8, "\u{f188}")
ui.bug_key:ForceLocalization(S.bug_key)
ui.bug_key:ToolTip(S.bug_key_tip)

local bug_gear = ui.bug_key:Gear("Bug Report Settings")
ui.bug_note = bug_gear:Find("Bug Report Note") or bug_gear:Input("Bug Report Note", "", "\u{f044}")
ui.bug_note:ForceLocalization(S.bug_note)
ui.bug_note:ToolTip(S.bug_note_tip)
ui.bug_btn = bug_gear:Find("Send Bug Report") or bug_gear:Button("Send Bug Report", function() end)
ui.bug_btn:Icon("\u{f1d8}")
ui.bug_btn:ForceLocalization(S.bug_btn)

ui.party_on = grp:Find("Auto Party Finder") or grp:Switch("Auto Party Finder", false, "\u{f0c0}")
ui.party_on:ForceLocalization(S.party_on)
ui.party_on:ToolTip(S.party_on_tip)

local party_gear = ui.party_on:Gear("Party Settings")
-- Hide legacy difficulty/size combos inside gear on hot-reload since they now live right below Auto Party Finder
do
	for _, wn in ipairs({"Target Difficulty", "Target Party Size"}) do
		local ow = party_gear:Find(wn)
		if ow and ow.Visible then pcall(ow.Visible, ow, false) end
	end
end

ui.manage_aq = party_gear:Find("Manage Auto Queue") or party_gear:Switch("Manage Auto Queue", true, "\u{f0e7}")
ui.manage_aq:ForceLocalization(S.manage_aq)
ui.manage_aq:ToolTip(S.manage_aq_tip)

ui.diff = grp:Find("Party Target Difficulty") or grp:Combo("Party Target Difficulty", S.diff_list, 4)
ui.diff:Icon("\u{f005}")
ui.diff:ForceLocalization(S.diff)

ui.party_size = grp:Find("Party Target Size") or grp:Combo("Party Target Size", S.size_list, 0)
ui.party_size:Icon("\u{f0c0}")
ui.party_size:ForceLocalization(S.party_size)
ui.party_size:ToolTip(S.party_size_tip)

ui.party_status = grp:Find("Party Live Status") or grp:Label("Party Live Status")
pcall(function() ui.party_status:ForceLocalization(S.party_off) end)

local function j_encode(tbl)
	if not (JSON and JSON.encode) then return nil end
	local ok, res = pcall(JSON.encode, JSON, tbl)
	if ok and type(res) == "string" then return res end
	local ok2, res2 = pcall(JSON.encode, tbl)
	return ok2 and type(res2) == "string" and res2 or nil
end

local function j_decode(str)
	if not (JSON and JSON.decode and type(str) == "string" and str ~= "") then return nil end
	local ok, res = pcall(JSON.decode, JSON, str)
	if ok and type(res) == "table" then return res end
	local ok2, res2 = pcall(JSON.decode, str)
	return ok2 and type(res2) == "table" and res2 or nil
end

local function trim(s)
	return type(s) == "string" and s:match("^%s*(.-)%s*$") or ""
end

local function get_base_url()
	return DEFAULT_SERVER_URL
end

local function get_tg_key()
	local k = trim(ui.key:Get() or "")
	if k == "" then k = trim(Config.ReadString(CFG, "tg_key", "")) end
	return k:upper()
end

local function save_creds()
	local k = trim(ui.key:Get() or ""):upper()
	Config.WriteString(CFG, "tg_key", k)
end

local function get_steam_info()
	local sid, aid, name = "", "", ""
	if GC and GC.GetSteamID then
		local ok, raw = pcall(GC.GetSteamID)
		if ok and raw then
			sid = tostring(raw)
			local n = math.tointeger(tonumber(raw or ""))
			if n and n > 76561197960265728 then
				aid = tostring(n - 76561197960265728)
			end
		end
	end
	if Steam and Steam.GetPersonaName then
		local ok, nm = pcall(Steam.GetPersonaName)
		if ok and type(nm) == "string" then name = nm end
	end
	return sid, aid, name
end

local function post_json(path, payload, cb, tag)
	local base = get_base_url()
	if base == "" or not base:find("^https?://") then
		if cb then cb(false, nil, "no_url") end
		return false
	end
	local body = j_encode(payload)
	if not body then
		if cb then cb(false, nil, "bad_json") end
		return false
	end
	local ok, sent = pcall(HTTP.Request, "POST", base .. path, {
		headers = {
			["Content-Type"] = "application/json",
			["User-Agent"] = "DarkCarnival/2.6",
		},
		data = body,
		timeout = 10,
	}, function(res)
		local code = tonumber(res and res.code) or 0
		local data = j_decode(res and res.response)
		if cb then cb(code >= 200 and code < 300 and type(data) == "table" and data.ok == true, data, code) end
	end, tag or "dc_tg")
	if not ok or sent == false then
		if cb then cb(false, nil, "send_fail") end
		return false
	end
	return true
end

local function get_target_size()
	local idx = (ui.party_size and ui.party_size:Get()) or 0
	if idx == 1 then return 3 elseif idx == 2 then return 2 end
	return 4
end

local auth = {
	verified = false, label = S.unlinked, who = nil, party_txt = nil, last_key = "",
	shown_left = nil, shown_party = nil, remote_search = false, ui_override = false,
	want_accept_from = nil, want_accept_until = 0,
}

local function render_status()
	local left = auth.verified and string.format(S.linked, tostring(auth.who or "OK")) or auth.label
	if left ~= auth.shown_left then
		auth.shown_left = left
		pcall(function() ui.status:ForceLocalization(left) end)
	end
	local ptxt = auth.party_txt or (ui.party_on and ui.party_on:Get() and string.format(S.party_fmt, 1, get_target_size(), S.ptags.search) or S.party_off)
	if ptxt ~= auth.shown_party then
		auth.shown_party = ptxt
		pcall(function() ui.party_status:ForceLocalization(ptxt) end)
	end
end

local function set_tg_status(txt)
	auth.label = txt
	render_status()
end

local function verify_key(silent)
	save_creds()
	local key = get_tg_key()
	auth.last_key = key
	if key == "" or get_base_url() == "" then
		auth.verified = false
		auth.who = nil
		set_tg_status(S.unlinked)
		return
	end
	local sid, aid, pname = get_steam_info()
	if not silent then set_tg_status(S.checking) end
	post_json("/api/auth/verify", {
		key = key,
		steam_id = sid,
		account_id = aid,
		persona_name = pname,
	}, function(ok, data, code)
		if ok and data then
			auth.verified = true
			local who = (data.tg_username and data.tg_username ~= "" and ("@" .. data.tg_username)) or data.tg_name or data.tg_id or "OK"
			auth.who = who
			render_status()
			Log.Write("[DC-TG] Ключ привязан: " .. tostring(who) .. " (Steam " .. tostring(sid) .. ")")
		else
			auth.verified = false
			auth.who = nil
			local err = (data and data.error) or tostring(code)
			set_tg_status(string.format(S.err_fmt, tostring(err)))
			Log.Write("[DC-TG] Ошибка проверки ключа: " .. tostring(err))
		end
	end, "dc_tg_verify")
end

--#region Match Telemetry & TG Logger
local GS = (Enum and Enum.GameState) or {}
local STATE_IN_PROGRESS = GS.DOTA_GAMERULES_STATE_GAME_IN_PROGRESS or 5
local STATE_POST_GAME = GS.DOTA_GAMERULES_STATE_POST_GAME or 6

local match = {
	active = false,
	saw_in_progress = false,
	logged = false,
	sent_mid = nil,
	match_id = 0,
	start_gt = nil,
	start_wall = nil,
	max_dota_time = 0,
	max_play_time = 0,
	post_seen_at = nil,
	pending_post = nil,
	hero = "",
	diff = 0,
	diff_hud = false,
	stage = "",
	hurt_dmg = 0,
	tp_dmg = 0,
	healing = 0,
	kills = 0,
	deaths = 0,
	assists = 0,
	networth = 0,
	teammates = {},
	next_snap = 0,
	next_post_scan = 0,
	want_hurt = false,
	local_hero = nil,
}

local function reset_match()
	match.active = false
	match.want_hurt = false
	match.local_hero = nil
	match.saw_in_progress = false
	match.logged = false
	match.match_id = 0
	match.start_gt = nil
	match.start_wall = nil
	match.max_dota_time = 0
	match.max_play_time = 0
	match.post_seen_at = nil
	match.hero = ""
	match.diff = 0
	match.diff_hud = false
	match.stage = ""
	match.hurt_dmg = 0
	match.tp_dmg = 0
	match.healing = 0
	match.kills = 0
	match.deaths = 0
	match.assists = 0
	match.networth = 0
	match.teammates = {}
	shared.tg_safe_leave = nil
	shared.final_boss_killed = nil
end

local function read_dota_duration()
	if GameRules and GameRules.GetDOTATime then
		local ok, dt = pcall(GameRules.GetDOTATime, false, false)
		if ok and type(dt) == "number" and dt > 0 then return dt end
	end
	if GameRules and GameRules.GetGameTime then
		local ok_g, gt = pcall(GameRules.GetGameTime)
		if ok_g and type(gt) == "number" and gt > 0 then
			local st = 0
			if GameRules.GetGameStartTime then
				local ok_s, gst = pcall(GameRules.GetGameStartTime)
				if ok_s and type(gst) == "number" and gst > 0 and gst < gt then st = gst end
			end
			if st > 0 then return gt - st end
			return gt
		end
	end
	return 0
end

local function parse_mmss(txt)
	if type(txt) ~= "string" then return nil end
	local h, m, s = txt:match("^(%d+):(%d%d):(%d%d)$")
	if h then return tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s) end
	local m2, s2 = txt:match("^(%d+):(%d%d)$")
	if m2 then return tonumber(m2) * 60 + tonumber(s2) end
	return nil
end

local function parse_int_label(txt)
	if type(txt) ~= "string" then return nil end
	local clean = txt:gsub("[%s,\194\160]", "")
	return tonumber(clean:match("^(%d+)$"))
end

-- Reads post-game Victory/Defeat, Duration, Difficulty, Damage, Healing, Kills, Deaths & Gold
-- across DotaDashboard (where Dark Carnival's post-game summary screen lives!), CustomUIRoot and DotaHud.
local function read_post_game_ui(want_hero, want_persona, want_match_id)
	local info = {outcome = nil, dmg = 0, boss_dmg = 0, heal = 0, dur = 0, diff = 0, kills = 0, deaths = 0, gold = 0, has_col = false, has_dc_pg = false, pg_mid = nil}
	if not (Panorama and Panorama.GetPanelByName) then return info end
	local function pcall1(fn, ...) local ok, r = pcall(fn, ...); return ok and r or nil end

	local hero_short = tostring(want_hero or match.hero or ""):gsub("^npc_dota_hero_", ""):gsub("_", " ")
	local hero_lo = utf8_lo(hero_short)
	local pers_lo = utf8_lo(tostring(want_persona or ""))
	local want_mid_s = (want_match_id and tonumber(want_match_id) and tonumber(want_match_id) > 0) and tostring(want_match_id) or nil

	local function diff_from_text(lt)
		if lt:find("клоун", 1, true) or lt == "clown" then return 1 end
		if lt:find("джокер", 1, true) or lt == "joker" then return 2 end
		if lt:find("шут", 1, true) or lt == "jester" then return 3 end
		if lt:find("арлекин", 1, true) or lt:find("harlequin", 1, true) then return 4 end
		if lt:find("король кукол", 1, true) or lt:find("король марионет", 1, true) or lt:find("puppet king", 1, true) then return 5 end
		if lt:find("безум", 1, true) or lt:find("insanity", 1, true) then return 6 end
		return 0
	end

	-- Collect labels inside a player's post-game column once we find our hero/persona card
	local function parse_player_column(col)
		local labels = {}
		local cseen = {}
		local function cw(p, d)
			if not p or d > 9 or cseen[p] or #labels > 140 then return end
			cseen[p] = true
			if not pcall1(p.IsValid, p) or pcall1(p.IsVisible, p) == false then return end
			if pcall1(p.GetPanelType, p) == "Label" then
				local t = pcall1(p.GetText, p)
				local pid = (pcall1(p.GetID, p) or ""):lower()
				if type(t) == "string" and t ~= "" then
					local clean = t:match("^%s*(.-)%s*$") or ""
					if clean ~= "" then
						labels[#labels + 1] = {txt = clean, lo = utf8_lo(clean), id = pid}
					end
				end
			end
			local n = pcall1(p.GetChildCount, p) or 0
			for i = 0, n - 1 do
				local ch = pcall1(p.GetChild, p, i)
				if ch then cw(ch, d + 1) end
			end
		end
		cw(col, 0)
		local parsed_any = false
		for i, lbl in ipairs(labels) do
			local next_lbl = labels[i + 1]
			local nval = next_lbl and parse_int_label(next_lbl.txt) or nil
			local my_num = parse_int_label(lbl.txt)
			-- Match ID-based labels directly first
			if my_num then
				if (lbl.id:find("damage", 1, true) or lbl.id:find("dmg", 1, true)) and not lbl.id:find("boss", 1, true) and not lbl.id:find("taken", 1, true) then
					if my_num > info.dmg then info.dmg = my_num; parsed_any = true end
				elseif lbl.id:find("boss", 1, true) and (lbl.id:find("damage", 1, true) or lbl.id:find("dmg", 1, true)) then
					if my_num > info.boss_dmg then info.boss_dmg = my_num; parsed_any = true end
				elseif lbl.id:find("heal", 1, true) then
					if my_num > info.heal then info.heal = my_num; parsed_any = true end
				elseif lbl.id:find("kill", 1, true) then
					if my_num > info.kills then info.kills = my_num; parsed_any = true end
				elseif lbl.id:find("death", 1, true) then
					info.deaths = my_num; parsed_any = true
				elseif lbl.id:find("gold", 1, true) then
					if my_num > info.gold then info.gold = my_num; parsed_any = true end
				end
			end
			-- Match adjacent key -> value label pairs (e.g. "Урон" -> "519 823", "Убийства" -> "777", "Смерти" -> "0")
			if nval then
				local lo = lbl.lo
				if (lo == "урон" or lo == "damage" or lo == "total damage" or lo == "общий урон") then
					if nval > info.dmg then info.dmg = nval; parsed_any = true end
				elseif (lo == "урон боссам" or lo == "boss damage") then
					if nval > info.boss_dmg then info.boss_dmg = nval; parsed_any = true end
				elseif (lo == "лечение" or lo == "healing" or lo == "healed") then
					if nval > info.heal then info.heal = nval; parsed_any = true end
				elseif (lo == "убийства" or lo == "kills") then
					if nval > info.kills then info.kills = nval; parsed_any = true end
				elseif (lo == "смерти" or lo == "deaths") then
					info.deaths = nval; parsed_any = true
				elseif (lo == "золото" or lo == "gold" or lo == "net worth") then
					if nval > info.gold then info.gold = nval; parsed_any = true end
				end
			end
		end
		if parsed_any then info.has_col = true; info.has_dc_pg = true end
	end

	local seen = {}
	local visited = 0
	local col_parsed = false
	local saw_dur_hdr = false
	local function is_postgame_root(pid, cls_list)
		local lid = (pid or ""):lower()
		if lid:find("postgame", 1, true) or lid:find("gameend", 1, true) or lid:find("endscreen", 1, true)
			or lid:find("matchdetails", 1, true) or lid:find("darkcarnivalpost", 1, true) then
			return true
		end
		for _, c in ipairs(cls_list or {}) do
			local lc = c:lower()
			if lc:find("postgame", 1, true) or lc:find("gameend", 1, true) or lc == "showpostgame" or lc:find("darkcarnivalpost", 1, true) then
				return true
			end
		end
		return false
	end

	local function panel_has_area(p)
		if not p.GetBounds then return true end
		local ok_b, b = pcall(p.GetBounds, p)
		if not (ok_b and b) then return true end
		return (b.w or 0) >= 8 and (b.h or 0) >= 8
	end

	local function walk(p, depth, in_pg)
		if not p or depth > 13 or seen[p] then return end
		-- The post-game dashboard is the biggest Panorama tree in the game: cap the walk and
		-- stop as soon as our player column and the Dark Carnival markers are parsed.
		visited = visited + 1
		if visited > 1500 or (info.has_col and info.has_dc_pg) then return end
		seen[p] = true
		if not pcall1(p.IsValid, p) or pcall1(p.IsVisible, p) == false then return end
		local pid = (pcall1(p.GetID, p) or ""):lower()
		local cls = pcall1(p.GetClassList, p) or {}
		local entered_pg = (not in_pg) and is_postgame_root(pid, cls)
		if entered_pg and not panel_has_area(p) then return end
		local pg_ctx = in_pg or entered_pg
		if pg_ctx then
			for _, c in ipairs(cls) do
				local lc = c:lower()
				if lc == "victory" or lc == "radiantvictory" or lc == "gamewon" or lc == "darkcarnivalvictory" then
					info.outcome = "win"
				elseif lc == "defeat" or lc == "direvictory" or lc == "gamelost" or lc == "darkcarnivaldefeat" then
					info.outcome = info.outcome or "loss"
				end
			end
			if pcall1(p.GetPanelType, p) == "Label" then
				local t = pcall1(p.GetText, p)
				if type(t) == "string" and t ~= "" then
					local clean_t = t:match("^%s*(.-)%s*$") or ""
					local lt = utf8_lo(clean_t)
					-- Detect real Dark Carnival post-game markers (prevents false positives from hidden Main Menu tabs!)
					if lt:find("сводка по залам", 1, true) or lt:find("room summary", 1, true)
						or lt:find("урон боссам", 1, true) or lt:find("boss damage", 1, true)
						or lt:find("получено", 1, true) and lt:find("шестер", 1, true) then
						info.has_dc_pg = true
					end
					local mid_m = clean_t:match("(%d%d%d%d%d%d%d%d%d+)")
					if mid_m and (lt:find("матч", 1, true) or lt:find("match", 1, true)) then
						info.pg_mid = mid_m
						info.has_dc_pg = true
					end
					if lt:match("^victory[?!.]*$") or lt:match("^победа[?!.]*$") then
						if panel_has_area(p) then info.outcome = "win" end
					elseif lt:match("^defeat[?!.]*$") or lt:match("^поражение[?!.]*$") then
						if panel_has_area(p) then info.outcome = info.outcome or "loss" end
					end
					if info.diff == 0 and #clean_t <= 24 then
						local d = diff_from_text(lt)
						if d > 0 then info.diff = d end
					end
					if lt == "длительность" or lt == "duration" then
						saw_dur_hdr = true
					else
						local sec = parse_mmss(clean_t)
						if sec and sec >= 60 and sec <= 14400 then
							if saw_dur_hdr or info.dur == 0 then
								info.dur = sec
								saw_dur_hdr = false
							end
						end
					end
					local strip_lvl = lt:gsub("^%(%d+%)%s*", ""):gsub("^%d+%s+", "")
					local match_me = (pers_lo ~= "" and (#pers_lo >= 3 and lt:find(pers_lo, 1, true) ~= nil or lt == pers_lo))
						or (hero_lo ~= "" and (lt == hero_lo or strip_lvl == hero_lo))
					if not col_parsed and match_me then
						local cur = p
						for _ = 1, 7 do
							local par = cur and pcall1(cur.GetParent, cur) or nil
							if not par then break end
							cur = par
							local ok_b, pb = pcall(cur.GetBounds, cur)
							if ok_b and pb and (pb.w or 0) > 780 then break end
							local cc = pcall1(cur.GetChildCount, cur) or 0
							if cc >= 3 then
								parse_player_column(cur)
								if info.has_col then
									col_parsed = true
									break
								end
							end
						end
					end
				end
			end
		end
		local n = pcall1(p.GetChildCount, p) or 0
		for i = 0, n - 1 do
			local ch = pcall1(p.GetChild, p, i)
			if ch then walk(ch, depth + 1, pg_ctx) end
		end
	end
	for _, rname in ipairs({"DotaDashboard", "CustomUIRoot", "DotaHud"}) do
		local r = pcall1(Panorama.GetPanelByName, rname, false)
		if r then walk(r, 0, false) end
		-- The DC summary lives in DotaDashboard; once it is parsed the other roots are noise.
		if info.has_col and info.has_dc_pg then break end
	end
	-- Reject stale/wrong Match ID or hidden Main Menu labels that lack real Dark Carnival post-game content!
	if want_mid_s and info.pg_mid and info.pg_mid ~= want_mid_s then
		return {outcome = nil, dmg = 0, boss_dmg = 0, heal = 0, dur = 0, diff = 0, kills = 0, deaths = 0, gold = 0, has_col = false, has_dc_pg = false, pg_mid = info.pg_mid}
	end
	if not info.has_dc_pg and not info.has_col and info.dmg == 0 and info.dur == 0 and info.kills == 0 then
		info.outcome = nil
		info.diff = 0
	end
	return info
end

local function send_match_log(outcome, pg_info, snap_override)
	local snap = snap_override or match
	if not snap_override and match.logged then return end
	if not ui.log_matches:Get() then return end
	local key = get_tg_key()
	if key == "" or get_base_url() == "" then return end

	local mid = (snap.match_id and snap.match_id ~= 0) and tostring(snap.match_id) or ("local_" .. tostring(os.time()))
	if match.sent_mid == mid then return end
	match.logged = true
	match.sent_mid = mid

	local pg = type(pg_info) == "table" and pg_info or {}
	local dur = (pg.dur and pg.dur > 0) and pg.dur or 0
	if dur <= 0 and snap.max_play_time and snap.max_play_time > 0 then
		dur = snap.max_play_time
	end
	if dur <= 0 then
		dur = math.max(snap.max_dota_time or 0, read_dota_duration())
	end
	if dur <= 0 and snap.start_gt and GameRules and GameRules.GetGameTime then
		local ok_g, gt = pcall(GameRules.GetGameTime)
		if ok_g and type(gt) == "number" and gt > snap.start_gt then dur = gt - snap.start_gt end
	end
	if dur <= 0 and snap.start_wall then
		dur = math.max(0, os.clock() - snap.start_wall)
	end

	local dmg, src = 0, ""
	local hurt_d = snap.hurt_dmg or 0
	local tp_d = snap.tp_dmg or 0
	local ui_d = pg.dmg or 0
	if ui_d >= hurt_d and ui_d >= tp_d and ui_d > 0 then
		dmg, src = ui_d, "PostGame"
	elseif hurt_d >= tp_d and hurt_d > 0 then
		dmg, src = hurt_d, "CombatLog"
	elseif tp_d > 0 then
		dmg, src = tp_d, "TeamPlayer"
	end

	local heal = math.max(snap.healing or 0, pg.heal or 0)
	local kills = (pg.has_col and (pg.kills or 0) >= 0) and pg.kills or math.max(snap.kills or 0, pg.kills or 0)
	local deaths = (pg.has_col and (pg.deaths or 0) >= 0) and pg.deaths or (snap.deaths or 0)
	local networth = (pg.has_col and (pg.gold or 0) > 0) and pg.gold or math.max(snap.networth or 0, pg.gold or 0)
	local diff = (snap.diff_hud and tonumber(snap.diff) and tonumber(snap.diff) > 0) and tonumber(snap.diff)
		or ((pg.diff and pg.diff > 0) and pg.diff)
		or (tonumber(snap.diff) or 0)

	local sid = get_steam_info()
	local sv_cnt, rl_cnt, h5_cnt = ACH.counts()

	if outcome == "win" and diff >= 5 and snap.hero ~= "" then
		ACH.mark_diff5(snap.hero)
		sv_cnt, rl_cnt, h5_cnt = ACH.counts()
	end
	if outcome == "win" then
		ACH.commit_pending_souvenirs()
		sv_cnt, rl_cnt, h5_cnt = ACH.counts()
	end

	local d5_list = {}
	for h, done in pairs(ACH.diff5_heroes or {}) do
		if done then d5_list[#d5_list + 1] = h end
	end
	table.sort(d5_list)

	post_json("/api/match/log", {
		key = key,
		match_id = mid,
		steam_id = sid,
		outcome = outcome or "unknown",
		hero = snap.hero ~= "" and snap.hero or "unknown",
		difficulty = diff,
		duration_sec = math.floor(dur),
		damage_dealt = math.floor(dmg),
		damage_source = src,
		healing = math.floor(heal),
		kills = kills,
		deaths = deaths,
		assists = snap.assists or 0,
		networth = math.floor(networth),
		stage = snap.stage or "",
		souvenirs_n = sv_cnt,
		relics_n = rl_cnt,
		diff5_n = h5_cnt,
		diff5_heroes = d5_list,
		teammates = snap.teammates or {},
	}, function(ok, _d, code)
		Log.Write(ok and string.format("[DC-TG] Лог матча отправлен (outcome=%s, diff=%d, dmg=%d [%s], heal=%d, dur=%ds)",
			tostring(outcome), diff, math.floor(dmg), src, math.floor(heal), math.floor(dur))
			or ("[DC-TG] Ошибка отправки лога матча: " .. tostring(code)))
	end, "dc_tg_match_log")
end

local last_bug_sent_t = 0
local function send_bug_report(trigger)
	local t = os.clock()
	if t - last_bug_sent_t < 3.0 then return end
	last_bug_sent_t = t
	local key = get_tg_key()
	if key == "" or get_base_url() == "" then
		Log.Write("[DC-Bug] Привяжите TG Key в Лобби -> Telegram и пати, чтобы отправлять баг-репорты!")
		return
	end
	local sid, aid, pname = get_steam_info()
	local in_game = Engine and Engine.IsInGame and Engine.IsInGame() == true
	local hero = in_game and Heroes and Heroes.GetLocal and Heroes.GetLocal() or nil
	local hname = match.hero
	local pos_str, hp_str, mp_str, lvl = "", "", "", 0
	local inv = {}
	if hero and Entity.IsEntity(hero) then
		local ok_hn, hn = pcall(NPC.GetUnitName, hero)
		if ok_hn and type(hn) == "string" and hn ~= "" then hname = hn end
		local ok_p, p = pcall(Entity.GetAbsOrigin, hero)
		if ok_p and p then pos_str = string.format("%.0f, %.0f, %.0f", p.x, p.y, p.z) end
		local ok_hp, hp = pcall(Entity.GetHealth, hero)
		local ok_mhp, mhp = pcall(Entity.GetMaxHealth, hero)
		if ok_hp and ok_mhp then hp_str = string.format("%d/%d", math.floor(hp), math.floor(mhp)) end
		local ok_mp, mp = pcall(NPC.GetMana, hero)
		local ok_mmp, mmp = pcall(NPC.GetMaxMana, hero)
		if ok_mp and ok_mmp then mp_str = string.format("%d/%d", math.floor(mp), math.floor(mmp)) end
		local ok_lv, lv = pcall(NPC.GetCurrentLevel, hero)
		if ok_lv and lv then lvl = lv end
		for slot = 0, 8 do
			local it = NPC.GetItemByIndex(hero, slot)
			if it and Entity.IsAbility(it) then
				local ok_in, inm = pcall(Ability.GetName, it)
				if ok_in and type(inm) == "string" then inv[#inv + 1] = inm:gsub("^item_", "") end
			end
		end
	end
	local obj_parts = {}
	if type(shared.cur_objectives) == "table" then
		for k, v in pairs(shared.cur_objectives) do
			obj_parts[#obj_parts + 1] = tostring(k) .. (v and "+" or "-")
		end
		table.sort(obj_parts)
	end
	local note = trim(ui.bug_note and ui.bug_note:Get() or "")
	local logs = {}
	local cutoff = t - 60.0
	for _, entry in ipairs(shared.recent_logs or {}) do
		if type(entry) == "table" then
			if (entry.t or 0) >= cutoff and entry.s then
				logs[#logs + 1] = entry.s
			end
		elseif type(entry) == "string" then
			logs[#logs + 1] = entry
		end
	end
	post_json("/api/bugreport", {
		key = key,
		steam_id = sid,
		account_id = aid,
		persona_name = pname,
		trigger = trigger or "keybind",
		in_game = in_game,
		match_id = match.match_id ~= 0 and tostring(match.match_id) or "",
		hero = hname ~= "" and hname or "menu",
		level = lvl,
		hp = hp_str,
		mp = mp_str,
		pos = pos_str,
		difficulty = tonumber(match.diff) or 0,
		duration_sec = math.floor(math.max(match.max_dota_time or 0, read_dota_duration())),
		stage = shared.run_stage or match.stage or "",
		task = tostring(shared.cur_task or "") .. ((shared.cur_detail and shared.cur_detail ~= "") and (" (" .. tostring(shared.cur_detail) .. ")") or ""),
		objectives = table.concat(obj_parts, " "),
		items = inv,
		recent_logs = logs,
		comment = note,
		version = DC_VERSION,
	}, function(ok, data, code)
		if ok then
			local rid = data and data.report_id or "?"
			Log.Write(string.format("[DC-Bug] Баг-репорт #%s отправлен (%d строк логов за 60с)! Ответьте (Reply) на сообщение бота в Telegram чтобы добавить комментарий.", tostring(rid), #logs))
			if ui.bug_note and ui.bug_note.Set and note ~= "" then pcall(ui.bug_note.Set, ui.bug_note, "") end
		else
			Log.Write("[DC-Bug] Ошибка отправки баг-репорта: " .. tostring(code))
		end
	end, "dc_tg_bug")
end
--#endregion

--#region GC & Panorama Party Reader / Controller
local gc_party = {
	party_id = nil,
	leader_id = nil,
	state = nil,
	members = {},
	invites = {},
	msg_counts = {},
	last_party_json = nil,
	last_invite_json = nil,
	client_version = nil,
	pending_accept_pid = nil,
	last_logged_sig = nil,
}

local MIN_CLIENT_VERSION = 7026
local function get_client_version()
	if gc_party.client_version and gc_party.client_version >= MIN_CLIENT_VERSION then
		return gc_party.client_version
	end
	if Engine and Engine.GetBuildVersion then
		local ok, bv = pcall(Engine.GetBuildVersion)
		if ok and bv then
			local n = tonumber(tostring(bv):match("(%d+)"))
			if n and n >= MIN_CLIENT_VERSION and n <= 99999 then
				gc_party.client_version = n
				return n
			end
		end
	end
	local saved_cv = tonumber(Config.ReadInt(CFG, "client_version", 0)) or 0
	if saved_cv >= MIN_CLIENT_VERSION and saved_cv <= 99999 then
		gc_party.client_version = saved_cv
		return saved_cv
	end
	-- Try cached dc_queue_profile.json only if it is at least MIN_CLIENT_VERSION (never downgrade to stale 7011!)
	pcall(function()
		local f = io.open(DUMP_DIR .. "dc_queue_profile.json", "rb")
		if f then
			local txt = f:read("*a")
			f:close()
			local n = tonumber(txt and txt:match('"client_version"%s*:%s*(%d+)'))
			if n and n >= MIN_CLIENT_VERSION and n <= 99999 then
				gc_party.client_version = n
			end
		end
	end)
	if gc_party.client_version and gc_party.client_version >= MIN_CLIENT_VERSION then
		return gc_party.client_version
	end
	return MIN_CLIENT_VERSION
end

local function parse_gc_party_json(tbl)
	if type(tbl) ~= "table" then return end
	if tbl.party_id or tbl.leader_id or type(tbl.member_ids) == "table" or type(tbl.members) == "table" then
		if tbl.party_id then gc_party.party_id = tostring(tbl.party_id) end
		if tbl.leader_id then gc_party.leader_id = tostring(tbl.leader_id) end
		if tbl.state then gc_party.state = tostring(tbl.state) end
		local my_sid, _, my_name = get_steam_info()
		local list = {}
		-- Dota 2 CSODOTAParty stores SteamID64 strings in `member_ids` (NOT inside `members[i]`)!
		if type(tbl.member_ids) == "table" and #tbl.member_ids > 0 then
			for _, raw_sid in ipairs(tbl.member_ids) do
				local sid = tostring(raw_sid or "")
				if sid ~= "" and sid ~= "0" then
					list[#list + 1] = {
						steam_id = sid,
						name = (sid == my_sid and my_name ~= "") and my_name or sid,
						is_leader = (sid == tostring(gc_party.leader_id or "")),
					}
				end
			end
		elseif type(tbl.members) == "table" then
			for _, m in ipairs(tbl.members) do
				local sid = type(m) == "table" and (m.steam_id or m.member_id) or nil
				if sid then
					local s = tostring(sid)
					list[#list + 1] = {
						steam_id = s,
						name = tostring(m.name or ((s == my_sid and my_name ~= "") and my_name or s)),
						is_leader = (s == tostring(gc_party.leader_id or "")),
					}
				end
			end
		end
		if #list > 0 then
			local prev_n = #gc_party.members
			gc_party.members = list
			if #list >= 2 then
				gc_party.invites = {}
				gc_party.pending_accept_pid = nil
				auth.want_accept_from = nil
			end
			local sig = tostring(gc_party.party_id) .. ":" .. tostring(gc_party.leader_id) .. ":" .. tostring(#list) .. ":" .. tostring(gc_party.state)
			if sig ~= gc_party.last_logged_sig then
				gc_party.last_logged_sig = sig
				if #list ~= prev_n then
					gc_party.force_sync = true
				end
				Log.Write(string.format("[DC-Party] id=%s leader=%s members=%d state=%s",
					tostring(gc_party.party_id), tostring(gc_party.leader_id), #list, tostring(gc_party.state or "")))
			end
		end
	end
end

local function parse_gc_invite_json(tbl)
	if type(tbl) ~= "table" then return end
	-- Dota 2 CSODOTAPartyInvite uses `group_id` (NOT `party_id`)!
	local pid = tbl.group_id or tbl.party_id
	if pid and tostring(pid) ~= "" and tostring(pid) ~= "0" then
		local spid = tostring(pid)
		local sid = tostring(tbl.sender_id or "")
		local sname = tostring(tbl.sender_name or "")
		local entry = {
			party_id = spid,
			sender_id = sid,
			sender_name = sname,
			invite_gid = tostring(tbl.invite_gid or ""),
			ts = os.clock(),
		}
		local updated = false
		for i, inv in ipairs(gc_party.invites) do
			if inv.party_id == spid then
				gc_party.invites[i] = entry
				updated = true
				break
			end
		end
		if not updated then
			gc_party.invites[#gc_party.invites + 1] = entry
		end
		Log.Write(string.format("[DC-Party] Получен GC инвайт: party_id=%s от %s (%s)", spid, sname, sid))
		-- If we are actively waiting to accept an invite from this leader, trigger immediate accept on next OnUpdateEx tick
		if auth.want_accept_from and os.clock() <= (auth.want_accept_until or 0) then
			if sid == "" or sid == tostring(auth.want_accept_from) then
				gc_party.pending_accept_pid = spid
			end
		end
	end
end

local function decode_proto_b64(proto, b64)
	if type(b64) ~= "string" or b64 == "" or not (protobuf and protobuf.decodeToJSONfromString) then return nil, nil end
	-- UC Zone API: protobuf.decodeToJSONfromString(name, base64data) expects BASE64 first!
	local ok, inner = pcall(protobuf.decodeToJSONfromString, proto, b64)
	if ok and type(inner) == "string" and inner ~= "" then
		local parsed = j_decode(inner)
		if type(parsed) == "table" and next(parsed) ~= nil then
			return parsed, inner
		end
	end
	-- Fallback: raw binary if runtime expects decoded bytes
	local raw_bin = (net and net.from_base64) and net.from_base64(b64) or nil
	if type(raw_bin) == "string" and #raw_bin > 0 then
		local ok2, inner2 = pcall(protobuf.decodeToJSONfromString, proto, raw_bin)
		if ok2 and type(inner2) == "string" and inner2 ~= "" then
			local parsed2 = j_decode(inner2)
			if type(parsed2) == "table" and next(parsed2) ~= nil then
				return parsed2, inner2
			end
		end
	end
	return nil, nil
end

local function decode_so_object(type_id, obj_data, is_remove)
	local tid = tonumber(type_id)
	if not tid then return end
	if is_remove then
		if tid == 2003 then
			gc_party.party_id, gc_party.leader_id, gc_party.state, gc_party.members = nil, nil, nil, {}
			gc_party.last_logged_sig = nil
			Log.Write("[DC-Party] удалена (SO remove 2003)")
		elseif tid == 2006 then
			local b64_list = (type(obj_data) == "table") and obj_data or (obj_data and {obj_data} or {})
			local removed_any = false
			for _, b64 in ipairs(b64_list) do
				local parsed = decode_proto_b64("CSODOTAPartyInvite", b64)
				local rpid = parsed and tostring(parsed.group_id or parsed.party_id or "") or ""
				if rpid ~= "" then
					for i = #gc_party.invites, 1, -1 do
						if gc_party.invites[i].party_id == rpid then
							table.remove(gc_party.invites, i)
							removed_any = true
						end
					end
				end
			end
			if not removed_any then
				gc_party.invites = {}
			end
		end
		return
	end
	if tid ~= 2003 and tid ~= 2006 then return end
	local proto = (tid == 2003) and "CSODOTAParty" or "CSODOTAPartyInvite"
	local b64_list = (type(obj_data) == "table") and obj_data or {obj_data}
	for _, b64 in ipairs(b64_list) do
		local parsed, inner = decode_proto_b64(proto, b64)
		if parsed then
			if tid == 2003 then
				gc_party.last_party_json = inner
				parse_gc_party_json(parsed)
			else
				gc_party.last_invite_json = inner
				parse_gc_invite_json(parsed)
			end
		end
	end
end

local dash_cache = {}
local function cached_dash_child(dash, id, pcall1)
	local p = dash_cache[id]
	if p and pcall1(p.IsValid, p) then return p end
	p = pcall1(dash.FindChildTraverse, dash, id)
	dash_cache[id] = p or false
	return p
end

local function read_party_snapshot()
	local sid, _, pname = get_steam_info()
	if #gc_party.members >= 1 then
		return {
			party_id = gc_party.party_id or "",
			size = #gc_party.members,
			is_leader = (gc_party.leader_id == sid) or (#gc_party.members <= 1),
			members = gc_party.members,
			pending_invites = gc_party.invites,
		}
	end
	-- Fallback Panorama Dashboard party member scan (cached panel handles — zero repeated FindChildTraverse)
	local members = {}
	local invites = {}
	local is_leader = true
	if Panorama and Panorama.GetPanelByName then
		local function pcall1(fn, ...) local ok, r = pcall(fn, ...); return ok and r or nil end
		local dash = dash_cache.dash
		if not (dash and pcall1(dash.IsValid, dash)) then
			dash = pcall1(Panorama.GetPanelByName, "DotaDashboard", false)
			dash_cache = {dash = dash}
		end
		if dash and pcall1(dash.IsValid, dash) then
			local pm = cached_dash_child(dash, "PartyMembers", pcall1)
			if pm and pcall1(pm.IsValid, pm) and pcall1(pm.IsVisible, pm) == true then
				local cnt = 0
				local n = pcall1(pm.GetChildCount, pm) or 0
				for i = 0, n - 1 do
					local ch = pcall1(pm.GetChild, pm, i)
					if ch and pcall1(ch.IsValid, ch) and pcall1(ch.IsVisible, ch) == true then
						local cls = pcall1(ch.GetClassList, ch) or {}
						local empty = false
						for _, c in ipairs(cls) do
							local lc = c:lower()
							if lc:find("empty", 1, true) or lc:find("placeholder", 1, true) or lc:find("add", 1, true) or lc == "hidden" then
								empty = true
							end
						end
						if not empty then
							cnt = cnt + 1
							members[#members + 1] = {steam_id = cnt == 1 and sid or ("slot_" .. cnt), name = cnt == 1 and pname or ("Slot " .. cnt), is_leader = cnt == 1}
						end
					end
				end
			end
			if #members > 1 then
				local wt = cached_dash_child(dash, "WeekendTourneySetup", pcall1)
				if wt and pcall1(wt.IsValid, wt) then
					if pcall1(wt.HasClass, wt, "LocalPlayerIsPartyLeader") == true then
						is_leader = true
					elseif pcall1(wt.HasClass, wt, "InParty") == true then
						is_leader = false
					end
				end
			end
			local inv_sec = cached_dash_child(dash, "PendingInvitesSection", pcall1)
			if inv_sec and pcall1(inv_sec.IsValid, inv_sec) and not pcall1(inv_sec.HasClass, inv_sec, "Hidden") and pcall1(inv_sec.IsVisible, inv_sec) == true then
				local inv_lbl = cached_dash_child(dash, "PendingInvitesLabel", pcall1)
				local txt = (inv_lbl and pcall1(inv_lbl.IsValid, inv_lbl) and pcall1(inv_lbl.GetPanelType, inv_lbl) == "Label") and pcall1(inv_lbl.GetText, inv_lbl) or ""
				local inv_n = tonumber(tostring(txt):match("(%d+)")) or 1
				if inv_n > 0 then
					invites[1] = {party_id = "", count = inv_n}
				end
			end
		end
	end
	if #members == 0 then
		members[1] = {steam_id = sid, name = pname, is_leader = true}
	end
	for _, iv in ipairs(gc_party.invites or {}) do invites[#invites + 1] = iv end
	return {
		party_id = gc_party.party_id or "",
		size = #members,
		is_leader = is_leader,
		members = members,
		pending_invites = invites,
	}
end

local aq_state = {widget = nil, diff_widget = nil, last_set = nil, last_diff = nil, warned_missing = false}
local function get_aq_widget()
	if not aq_state.widget then
		local ok, w = pcall(Menu.Find, "Miscellaneous", "Other", "Auto Queue", "Main", "General", "Enable")
		if ok and w then aq_state.widget = w end
	end
	return aq_state.widget
end

local function get_aq_diff_widget()
	if not aq_state.diff_widget then
		local ok, w = pcall(Menu.Find, "Miscellaneous", "Other", "Auto Queue", "Main", "General", "Difficulties")
		if ok and w then aq_state.diff_widget = w end
	end
	return aq_state.diff_widget
end

local function apply_auto_queue_difficulty(diff_1based)
	local d = math.max(1, math.min(6, math.floor(tonumber(diff_1based) or ((ui.diff and ui.diff:Get() or 4) + 1))))
	local w = get_aq_diff_widget()
	if not w then return false end
	local items = nil
	if w.List then
		local ok_l, lst = pcall(w.List, w)
		if ok_l and type(lst) == "table" and #lst > 0 then items = lst end
	end
	local max_n = items and #items or 5
	local idx1 = math.max(1, math.min(d, max_n))
	local target_name = (items and items[idx1]) or tostring(idx1)
	local ok_g, cur = pcall(w.Get, w)
	if ok_g and type(cur) == "number" then
		-- Umbrella Combo (0-based index)
		local idx0 = idx1 - 1
		if cur ~= idx0 then
			pcall(w.Set, w, idx0)
			aq_state.last_diff = idx1
			Log.Write(string.format("[DC-Party] Auto Queue Difficulties -> %s (D%d)", tostring(target_name), idx1))
		end
		return true
	end
	if items then
		-- Umbrella MultiCombo (per-item boolean toggles)
		local changed = false
		for i, name in ipairs(items) do
			local want = (i == idx1)
			local ok_i, on = pcall(w.Get, w, name)
			if not ok_i or on ~= want then
				changed = true
				if w.Set then pcall(w.Set, w, name, want) end
			end
		end
		if changed and w.Update then
			local ok_chk, target_on = pcall(w.Get, w, target_name)
			if not ok_chk or target_on ~= true then
				pcall(w.Update, w, items, {target_name})
			end
		end
		if changed or aq_state.last_diff ~= idx1 then
			aq_state.last_diff = idx1
			Log.Write(string.format("[DC-Party] Auto Queue Difficulties -> %s (D%d)", tostring(target_name), idx1))
		end
		return true
	end
	return false
end

local function apply_auto_queue(want_on, target_diff)
	if not ui.manage_aq:Get() then return end
	if want_on then
		apply_auto_queue_difficulty(target_diff or ((ui.diff and ui.diff:Get() or 4) + 1))
	end
	local w = get_aq_widget()
	if not w then
		if not aq_state.warned_missing then
			aq_state.warned_missing = true
			Log.Write("[DC-Party] Виджет Umbrella Auto Queue не найден (Miscellaneous -> Other -> Auto Queue -> Main -> General -> Enable)")
		end
		return
	end
	local ok_g, cur = pcall(w.Get, w)
	if ok_g and cur ~= want_on then
		pcall(w.Set, w, want_on)
		aq_state.last_set = want_on
		Log.Write("[DC-Party] Auto Queue -> " .. (want_on and "ON (пати собрана, вы лидер)" or "OFF (добор пати)"))
	end
end

local act_cd = {invited = {}, accept = 0, accept_pid = "", accept_tries = 0, leave = 0, last_leave_seq = 0}

local function run_dash_js(js, root_name)
	if not (Panorama and Panorama.GetPanelByName and Engine and Engine.RunScript) then return false end
	local ok_d, root = pcall(Panorama.GetPanelByName, root_name or "DotaDashboard", false)
	if ok_d and root then
		local ok_r = pcall(Engine.RunScript, js, root)
		return ok_r == true
	end
	return false
end

local function send_party_invite(target_sid, target_aid)
	local sid = tostring(target_sid or "")
	local my_sid = get_steam_info()
	if sid == "" or sid == my_sid then return false end
	-- Never send invites if we are already inside someone else's party as non-leader!
	if #gc_party.members >= 2 and gc_party.leader_id and gc_party.leader_id ~= "" and gc_party.leader_id ~= my_sid then
		return false
	end
	-- Skip if target is already inside our active GC party
	for _, m in ipairs(gc_party.members or {}) do
		if tostring(m.steam_id or "") == sid then return false end
	end
	local t = os.clock()
	if t < (act_cd.invited[sid] or 0) then return false end
	act_cd.invited[sid] = t + 12.0
	-- Primary: native Panorama DOTAInviteToParty (Dota C++ sends real client_version + ping_data!)
	local js = string.format("(function(){try{$.DispatchEvent('DOTAInviteToParty','%s');}catch(e){}})();", sid)
	local pan_ok = run_dash_js(js, "DotaDashboard")
	if pan_ok then
		Log.Write("[DC-Party] Отправлен Panorama инвайт (DOTAInviteToParty) игроку " .. sid)
		return true
	end
	-- Fallback: raw GC CMsgInviteToParty (4501) only if Panorama Dashboard unavailable
	local cver = get_client_version()
	if protobuf and protobuf.encodeFromJSON and GC and GC.SendMessage then
		local payload = j_encode({steam_id = sid, client_version = cver})
		if payload then
			local ok, req = pcall(protobuf.encodeFromJSON, "CMsgInviteToParty", payload)
			if ok and req and req.binary then
				local ok_s = pcall(GC.SendMessage, req.binary, 4501, req.size)
				Log.Write(string.format("[DC-Party] Отправлен GC инвайт (4501) игроку %s (ver=%d, size=%s, ok=%s)",
					sid, cver, tostring(req.size), tostring(ok_s)))
			else
				Log.Write("[DC-Party] Ошибка encode CMsgInviteToParty: " .. tostring(req))
			end
		end
	end
	return true
end

local function accept_party_invite(party_id)
	local pid = tostring(party_id or "")
	-- Never re-accept if we are ALREADY inside this party!
	if pid ~= "" and gc_party.party_id == pid and #gc_party.members >= 2 then
		act_cd.accept_tries = 0
		return
	end
	local t = os.clock()
	if t < act_cd.accept then return end
	act_cd.accept = t + 4.0
	if act_cd.accept_pid ~= pid then
		act_cd.accept_pid = pid
		act_cd.accept_tries = 0
	end
	local try_n = act_cd.accept_tries
	act_cd.accept_tries = try_n + 1

	-- Primary: clean GC CMsgPartyInviteResponse (4503) with valid client_version (>= 7026), NO concurrent Panorama walk!
	local cver = get_client_version()
	if pid ~= "" and pid ~= "0" and protobuf and protobuf.encodeFromJSON and GC and GC.SendMessage then
		local payload = j_encode({party_id = pid, accept = true, client_version = cver})
		if payload then
			local ok, req = pcall(protobuf.encodeFromJSON, "CMsgPartyInviteResponse", payload)
			if ok and req and req.binary then
				local ok_s = pcall(GC.SendMessage, req.binary, 4503, req.size)
				Log.Write(string.format("[DC-Party] Отправлен GC AcceptInvite (4503) party_id=%s (ver=%d, size=%s, ok=%s)",
					pid, cver, tostring(req.size), tostring(ok_s)))
				if ok_s then return end
			else
				Log.Write("[DC-Party] Ошибка encode CMsgPartyInviteResponse: " .. tostring(req))
			end
		end
	end

	-- Fallback ONLY if GC AcceptInvite could not be sent
	local js = string.format([[
(function(){
	try {
		var d = $.GetContextPanel();
		if (!d || !d.FindChildTraverse) return;
		var roots = [
			d.FindChildTraverse('PendingInvitesSection'),
			d.FindChildTraverse('PartyInvites')
		];
		var clicked = false;
		var walk = function(p, dep) {
			if (!p || clicked || dep > 7) return;
			if (p.visible === false || (p.BHasClass && p.BHasClass('Hidden'))) return;
			var id = (p.id || '').toLowerCase();
			var pt = p.paneltype || '';
			if ((pt === 'Button' || pt === 'TextButton') && (id.indexOf('accept') !== -1 || id.indexOf('confirm') !== -1 || id.indexOf('join') !== -1)) {
				$.DispatchEvent('Activated', p, 'mouse');
				clicked = true;
				return;
			}
			var n = p.GetChildCount ? p.GetChildCount() : 0;
			for (var i = 0; i < n; i++) walk(p.GetChild(i), dep + 1);
		};
		for (var r = 0; r < roots.length && !clicked; r++) {
			if (roots[r]) walk(roots[r], 0);
		}
	} catch (e) {}
})();
]])
	if run_dash_js(js, "DotaDashboard") then
		Log.Write("[DC-Party] Fallback принятие инвайта через Panorama party_id=" .. pid)
	end
end

local function leave_party()
	local t = os.clock()
	if t < act_cd.leave then return end
	act_cd.leave = t + 4.5
	if protobuf and protobuf.encodeFromJSON and GC and GC.SendMessage then
		local ok, req = pcall(protobuf.encodeFromJSON, "CMsgLeaveParty", "{}")
		if ok and req and req.binary then
			-- k_EMsgGCLeaveParty = 4505 (NOT 4504 which is k_EMsgGCKickFromParty!)
			local ok_s = pcall(GC.SendMessage, req.binary, 4505, req.size)
			Log.Write(string.format("[DC-Party] Отправлен GC LeaveParty (4505, ok=%s)", tostring(ok_s)))
		end
	end
	local js = [[
(function(){
	try {
		try { $.DispatchEvent('DOTALeaveParty'); } catch(e) {}
		var d = $.GetContextPanel();
		var btn = d && d.FindChildTraverse ? (d.FindChildTraverse('LeavePartyButton') || d.FindChildTraverse('PartyLeaveButton')) : null;
		if (btn && btn.visible !== false) $.DispatchEvent('Activated', btn, 'mouse');
	} catch (e) {}
})();
]]
	run_dash_js(js, "DotaDashboard")
end
--#endregion

local next_sync_t = 0
local init_verified = false
local key_debounce_t = 0
ui.apply:SetCallback(function() verify_key(false) end)
ui.key:SetCallback(function()
	save_creds()
	key_debounce_t = os.clock() + 0.65
end)
if ui.bug_btn then ui.bug_btn:SetCallback(function() send_bug_report("button") end) end
ui.party_on:SetCallback(function()
	auth.ui_override = true
	next_sync_t = 0
	if ui.party_on:Get() then
		apply_auto_queue_difficulty((ui.diff and ui.diff:Get() or 4) + 1)
	else
		auth.party_txt = nil
		auth.want_accept_from = nil
	end
	render_status()
end)
if ui.diff then
	ui.diff:SetCallback(function()
		apply_auto_queue_difficulty((ui.diff:Get() or 4) + 1)
		next_sync_t = 0
	end)
end
if ui.party_size then ui.party_size:SetCallback(function() next_sync_t = 0; render_status() end) end
ui.test_log:SetCallback(function()
	save_creds()
	local sid = get_steam_info()
	post_json("/api/match/log", {
		key = get_tg_key(),
		match_id = "test_" .. tostring(os.time()),
		steam_id = sid,
		outcome = "win",
		hero = "npc_dota_hero_axe",
		difficulty = (ui.diff:Get() or 4) + 1,
		duration_sec = 1325,
		damage_dealt = 1845230,
		damage_source = "Test",
		kills = 42, deaths = 1, assists = 19,
		networth = 28400,
		stage = "boss_cogliacci",
		is_test = true,
	}, function(ok, _d, code)
		Log.Write(ok and "[DC-TG] Тестовый лог успешно отправлен в Telegram!" or ("[DC-TG] Ошибка теста лога: " .. tostring(code)))
	end, "dc_tg_test")
end)

function tg.OnGCMessage(msg)
	if not msg then return true end
	local mt = msg.msg_type
	if mt then gc_party.msg_counts[mt] = (gc_party.msg_counts[mt] or 0) + 1 end
	-- Never decode outgoing GC buffers here: the StartFindingMatch send happens through this
	-- callback path, and touching its buffer is not worth the risk. The client version has
	-- Engine.GetBuildVersion / config / queue-profile fallbacks in get_client_version().
	if msg.binary_buffer_recv and protobuf and protobuf.decodeToJSON then
		if mt == 21 or mt == 22 or mt == 23 or mt == 24 or mt == 25 or mt == 26 then
			local proto_name = (mt == 24 and "CMsgSOCacheSubscribed")
				or (mt == 25 and "CMsgSOCacheUnsubscribed")
				or (mt == 26 and "CMsgSOMultipleObjects")
				or "CMsgSOSingleObject"
			local ok, js = pcall(protobuf.decodeToJSON, proto_name, msg.binary_buffer_recv, msg.size)
			if ok and type(js) == "string" then
				local tbl = j_decode(js)
				if tbl then
					if mt == 24 and type(tbl.objects) == "table" then
						for _, obj in ipairs(tbl.objects) do
							decode_so_object(obj.type_id, obj.object_data, false)
						end
					elseif mt == 25 then
						local otype = tonumber(tbl.owner_soid and tbl.owner_soid.type)
						local oid = tostring(tbl.owner_soid and tbl.owner_soid.id or "")
						if otype == 2 then
							if oid == "" or not gc_party.party_id or oid == tostring(gc_party.party_id) then
								gc_party.party_id, gc_party.leader_id, gc_party.state, gc_party.members = nil, nil, nil, {}
								gc_party.last_logged_sig = nil
								Log.Write(string.format("[DC-Party] отписка (SO Unsubscribed type=2 id=%s)", oid))
							else
								Log.Write(string.format("[DC-Party] отписка проигнорирована (старый id=%s != cur=%s)", oid, tostring(gc_party.party_id)))
							end
						elseif otype == 4 then
							gc_party.invites = {}
						end
					elseif mt == 26 then
						for _, obj in ipairs(tbl.objects_added or {}) do decode_so_object(obj.type_id, obj.object_data, false) end
						for _, obj in ipairs(tbl.objects_modified or {}) do decode_so_object(obj.type_id, obj.object_data, false) end
						for _, obj in ipairs(tbl.objects_removed or {}) do decode_so_object(obj.type_id, obj.object_data, true) end
					elseif mt == 21 or mt == 22 then
						decode_so_object(tbl.type_id, tbl.object_data, false)
					elseif mt == 23 then
						decode_so_object(tbl.type_id, tbl.object_data, true)
					end
				end
			end
		elseif mt == 4502 then
			local ok, js = pcall(protobuf.decodeToJSON, "CMsgInvitationCreated", msg.binary_buffer_recv, msg.size)
			if ok and type(js) == "string" then
				local tbl = j_decode(js)
				if tbl then
					Log.Write(string.format("[DC-Party] GC подтвердил инвайт (4502): group_id=%s steam_id=%s",
						tostring(tbl.group_id or ""), tostring(tbl.steam_id or "")))
				end
			end
		end
	end
	return true
end

function tg.OnEntityHurt(data)
	if not match.want_hurt then return end
	if not (data and data.source and data.damage and data.damage > 0) then return end
	local hero = match.local_hero
	if not hero then return end
	local src = data.source
	-- Walk owner hops (summon -> summon -> hero) so Necronomicon/illusions still credit us.
	local mine, cur = false, src
	for _ = 1, 3 do
		if cur == hero then mine = true break end
		if not (cur and Entity.IsEntity(cur)) then break end
		local ok_o, owner = pcall(Entity.GetOwner, cur)
		if not (ok_o and owner) then break end
		if owner == hero then mine = true break end
		cur = owner
	end
	if mine then
		-- Never count friendly fire (heals/shields on same team are not damage dealt).
		local victim = nil
		if data.entindex and Entity.Get then
			local ok_v, v = pcall(Entity.Get, data.entindex)
			if ok_v then victim = v end
		end
		victim = victim or data.target
		if victim and Entity.IsEntity(victim) and Entity.GetTeamNum(victim) == Entity.GetTeamNum(hero) then return end
		match.hurt_dmg = (match.hurt_dmg or 0) + data.damage
	end
end

function tg.OnUpdate()
	local t = os.clock()
	if t < match.next_snap then return end
	match.next_snap = t + 0.5
	if not (Engine and Engine.IsInGame and Engine.IsInGame() and Engine.GetLevelNameShort() == "camp") then
		match.want_hurt = false
		match.local_hero = nil
		return
	end
	match.active = true

	local ok_st, st = pcall(GameRules.GetGameState)
	if ok_st and st == STATE_IN_PROGRESS then
		local ok_gt, gt = pcall(GameRules.GetGameTime)
		if not match.saw_in_progress then
			match.saw_in_progress = true
			match.start_wall = t
			if ok_gt and type(gt) == "number" then match.start_gt = gt end
		elseif ok_gt and type(gt) == "number" and match.start_gt and gt > match.start_gt then
			local pt = gt - match.start_gt
			if pt > (match.max_play_time or 0) then match.max_play_time = pt end
		end
	end
	local dt_now = read_dota_duration()
	if dt_now > (match.max_dota_time or 0) then match.max_dota_time = dt_now end
	if match.match_id == 0 and GameRules and GameRules.GetMatchID then
		local ok_m, mid = pcall(GameRules.GetMatchID)
		if ok_m and mid and mid ~= 0 then match.match_id = mid end
	end
	if (match.diff == 0 or not match.diff_hud) and STATS and STATS.read_difficulty then
		local d_val = tonumber(STATS.read_difficulty()) or 0
		if d_val > 0 then
			match.diff = d_val
			if STATS._diff_from_hud then match.diff_hud = true end
		end
	end
	if shared.run_stage and shared.run_stage ~= "" then
		match.stage = shared.run_stage
	end

	local hero = Heroes.GetLocal()
	if hero and Entity.IsEntity(hero) then
		match.local_hero = hero
		match.want_hurt = (ui.log_matches:Get() == true) and (get_tg_key() ~= "")
		local ok_hn, hname = pcall(NPC.GetUnitName, hero)
		if ok_hn and type(hname) == "string" and hname ~= "" then match.hero = hname end
	else
		match.local_hero = nil
		match.want_hurt = false
	end

	local lp = Players and Players.GetLocal and Players.GetLocal() or nil
	if lp then
		if Player.GetTeamPlayer then
			local ok_tp, tp = pcall(Player.GetTeamPlayer, lp)
			if ok_tp and type(tp) == "table" then
				if type(tp.hero_damage) == "number" and tp.hero_damage > match.tp_dmg then match.tp_dmg = tp.hero_damage end
				if type(tp.healing) == "number" and tp.healing > match.healing then match.healing = tp.healing end
				if type(tp.networth) == "number" and tp.networth > match.networth then match.networth = tp.networth end
			end
		end
		if Player.GetTeamData then
			local ok_td, td = pcall(Player.GetTeamData, lp)
			if ok_td and type(td) == "table" then
				match.kills = td.kills or match.kills
				match.deaths = td.deaths or match.deaths
				match.assists = td.assists or match.assists
			end
		end
	end

	if #match.teammates == 0 and Players and Players.GetAll and Player.GetPlayerData then
		local ok_all, plist = pcall(Players.GetAll)
		if ok_all and type(plist) == "table" then
			local mates = {}
			for _, p in ipairs(plist) do
				if p ~= lp then
					local ok_pd, pd = pcall(Player.GetPlayerData, p)
					if ok_pd and type(pd) == "table" and pd.PlayerName and pd.PlayerName ~= "" then
						mates[#mates + 1] = pd.PlayerName
					end
				end
			end
			if #mates > 0 then match.teammates = mates end
		end
	end
end

function tg.OnFrame()
	local t = os.clock()
	if ui.bug_key and ui.bug_key.IsPressed and ui.bug_key:IsPressed() then
		send_bug_report("keybind")
	end
	-- Delayed post-game dashboard reader (after disconnect, DotaDashboard shows the Dark Carnival summary screen!)
	if match.pending_post then
		local pp = match.pending_post
		if t >= (pp.next_scan or 0) then
			pp.next_scan = t + 1.0
			local _, _, pname = get_steam_info()
			local pg = read_post_game_ui(pp.snap.hero, pname, pp.snap.match_id)
			local got_good = (pg.has_col and (pg.dmg > 0 or pg.heal > 0 or pg.kills > 0))
				or (pg.has_dc_pg and pg.outcome ~= nil and pg.dur > 0)
			if got_good or t >= pp.deadline then
				local outcome = pp.safe_leave and "safe_leave"
					or pg.outcome
					or (pp.final_boss_killed and "win")
					or pp.fallback_outcome
					or "unknown"
				match.pending_post = nil
				send_match_log(outcome, pg, pp.snap)
			end
		end
		return
	end
	if match.logged or not match.saw_in_progress then return end
	-- Match-log UI parsing is pointless when logging is disabled / Telegram is not configured.
	if not (ui.log_matches:Get() == true and get_tg_key() ~= "" and get_base_url() ~= "") then return end
	if t < match.next_post_scan then return end
	match.next_post_scan = t + 0.35
	if not (Engine and Engine.IsInGame and Engine.IsInGame() and Engine.GetLevelNameShort() == "camp") then return end

	local ok_st, st = pcall(GameRules.GetGameState)
	local state = ok_st and st or 0
	local ok_et, et = pcall(GameRules.GetGameEndTime)
	local end_t = (ok_et and type(et) == "number") and et or 0
	if state == STATE_POST_GAME or (end_t > 1 and state ~= STATE_IN_PROGRESS) then
		match.post_seen_at = match.post_seen_at or t
		local _, _, pname = get_steam_info()
		local pg = read_post_game_ui(match.hero, pname, match.match_id)
		local waited = t - match.post_seen_at
		-- Do NOT fire prematurely at 2s before disconnect opens DotaDashboard's Dark Carnival PostGame screen!
		-- Only send while still in-game if we actually got real PostGame stats (dmg > 0) or stayed in-game >= 14s.
		if (pg.has_col and pg.dmg > 0) or waited >= 14.0 then
			local outcome = shared.tg_safe_leave and "safe_leave"
				or pg.outcome
				or (shared.final_boss_killed and "win")
				or "loss"
			send_match_log(outcome, pg)
		end
	else
		match.post_seen_at = nil
	end
end

local key_poll_t = 0
function tg.OnUpdateEx()
	local t = os.clock()
	if not init_verified then
		init_verified = true
		if get_tg_key() ~= "" and get_base_url() ~= "" then
			verify_key(true)
		end
	end
	if t >= key_poll_t then
		key_poll_t = t + 1.0
		local cur_k = get_tg_key()
		if cur_k ~= "" and cur_k ~= auth.last_key and cur_k:match("^DC%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x$") then
			verify_key(false)
		end
	end
	if key_debounce_t > 0 and t >= key_debounce_t then
		key_debounce_t = 0
		local cur_k = get_tg_key()
		if cur_k == "" then
			auth.last_key = ""
			auth.verified = false
			auth.who = nil
			auth.party_txt = nil
			auth.remote_search = false
			set_tg_status(S.unlinked)
		elseif cur_k ~= auth.last_key then
			verify_key(false)
		end
	end
	-- Instant accept when an awaited GC party invite just arrived
	if gc_party.pending_accept_pid then
		local ppid = gc_party.pending_accept_pid
		gc_party.pending_accept_pid = nil
		local in_g = Engine and Engine.IsInGame and Engine.IsInGame() == true
		if not in_g and ((ui.party_on:Get() == true) or auth.remote_search) then
			accept_party_invite(ppid)
		end
	end
	-- Trigger immediate sync when GC party membership changed (e.g. just joined 2/2 or 2/4!)
	if gc_party.force_sync then
		gc_party.force_sync = nil
		next_sync_t = 0
	end
	if t < next_sync_t then return end
	local in_game = Engine and Engine.IsInGame and Engine.IsInGame() == true
	local active_search = (ui.party_on:Get() == true) or auth.remote_search
	next_sync_t = t + (in_game and 12.0 or (active_search and 3.0 or 10.0))

	local key = get_tg_key()
	if key == "" or get_base_url() == "" then return end
	if not ui.party_on:Get() and not auth.verified then return end

	local sid, aid, pname = get_steam_info()
	if sid == "" then return end

	local snap = read_party_snapshot()
	local aq_on = false
	local aqw = get_aq_widget()
	if aqw then
		local ok_aq, v = pcall(aqw.Get, aqw)
		if ok_aq then aq_on = (v == true) end
	end

	local cur_diff = (ui.diff:Get() or 4) + 1
	local cur_tsz = get_target_size()
	local ui_ov = auth.ui_override
	auth.ui_override = false

	post_json("/api/party/sync", {
		key = key,
		steam_id = sid,
		account_id = aid,
		persona_name = pname,
		in_game = in_game,
		ui_state = in_game and "in_game" or "menu",
		want_search = ui.party_on:Get() == true,
		ui_override = ui_ov,
		difficulty = cur_diff,
		target_size = cur_tsz,
		auto_queue_on = aq_on,
		party = snap,
		hero = match.hero,
	}, function(ok, resp)
		if not (ok and type(resp) == "table") then return end
		if resp.remote_leave_seq and resp.remote_leave_seq > act_cd.last_leave_seq then
			if act_cd.last_leave_seq > 0 then
				leave_party()
			end
			act_cd.last_leave_seq = resp.remote_leave_seq
		end
		local psz = tonumber(resp.party_size) or snap.size or 1
		local tsz = tonumber(resp.target_size) or cur_tsz
		local pool_same = tonumber(resp.pool_same_diff) or tonumber(resp.pool_searching) or 0
		local raw_act = tostring(resp.action or "OK")
		local tag = raw_act
		if resp.remote_search == 0 and ui.party_on:Get() then
			tag = S.ptags.tg_stop
		elseif raw_act == "search" or raw_act == "searching" or raw_act == "wait_in_pool" then
			tag = string.format(S.queue_fmt, S.ptags.search, pool_same, tonumber(resp.difficulty) or cur_diff)
		elseif raw_act == "wait_more" then
			tag = string.format(S.more_fmt, S.ptags.more, math.max(1, tsz - psz))
		elseif raw_act == "idle" then tag = S.ptags.idle
		elseif raw_act == "invite_members" then tag = S.ptags.invite
		elseif raw_act == "accept_invite" then tag = S.ptags.accept
		elseif raw_act == "wait_party_leader" then tag = S.ptags.wait
		elseif raw_act == "leave_party" then tag = S.ptags.leave
		elseif raw_act == "ready" or raw_act == "ready_to_queue" then tag = S.ptags.ready end
		if not ui.party_on:Get() and resp.remote_search ~= 1 and raw_act == "idle" then
			auth.party_txt = nil
		else
			auth.party_txt = string.format(S.party_fmt, psz, tsz, tag)
		end
		render_status()

		auth.remote_search = (resp.remote_search == 1)
		local party_active = auth.remote_search or (resp.remote_search ~= 0 and ui.party_on:Get() == true)
		local n_tgt = (type(resp.targets) == "table") and #resp.targets or 0
		local sync_sig = string.format("%s|%d/%d|t=%d|from=%s|act=%s", raw_act, psz, tsz, n_tgt, tostring(resp.from_steam_id or ""), tostring(party_active))
		if party_active and sync_sig ~= auth.last_sync_sig then
			auth.last_sync_sig = sync_sig
			Log.Write(string.format("[DC-Party] Sync: action=%s party=%d/%d diff=%d targets=%d%s",
				raw_act, psz, tsz, tonumber(resp.difficulty) or cur_diff, n_tgt,
				resp.from_steam_id and (" from=" .. tostring(resp.from_steam_id)) or ""))
		end
		if not in_game and party_active then
			if resp.manage_auto_queue then
				apply_auto_queue(resp.auto_queue == true, tonumber(resp.difficulty) or cur_diff)
			end
			if raw_act == "leave_party" then
				auth.want_accept_from = nil
				leave_party()
			elseif raw_act == "invite_members" and type(resp.targets) == "table" then
				auth.want_accept_from = nil
				for _, tgt in ipairs(resp.targets) do
					if tgt.steam_id then
						send_party_invite(tgt.steam_id, tgt.account_id or "")
					end
				end
			elseif raw_act == "accept_invite" then
				local from_sid = tostring(resp.from_steam_id or "")
				auth.want_accept_from = from_sid ~= "" and from_sid or nil
				auth.want_accept_until = os.clock() + 12.0
				-- Wait until a real GC invite arrived (or already exists), don't spam AcceptInvite before invite arrives!
				local pid = nil
				for _, inv in ipairs(gc_party.invites or {}) do
					if inv.party_id and inv.party_id ~= "" and (from_sid == "" or inv.sender_id == from_sid) then
						pid = inv.party_id
						break
					end
				end
				if not pid or pid == "" then
					for _, inv in ipairs(gc_party.invites or {}) do
						if inv.party_id and inv.party_id ~= "" then pid = inv.party_id; break end
					end
				end
				if pid and pid ~= "" then
					accept_party_invite(pid)
				end
			else
				auth.want_accept_from = nil
			end
		else
			auth.want_accept_from = nil
		end
	end, "dc_party_sync")
end

function tg.OnGameEnd()
	-- The post-game UI scan walks the whole DotaDashboard tree for several seconds. It only
	-- exists to fill the Telegram match log, so skip it entirely when that log is off or the
	-- bot is not configured — otherwise every player pays for a feature they don't use.
	local can_log = ui.log_matches:Get() == true and get_tg_key() ~= "" and get_base_url() ~= ""
	if match.saw_in_progress and not match.logged and can_log then
		-- Snapshot match telemetry and wait up to 3.2s in Main Menu so DotaDashboard post-game screen can be read!
		local snap = {
			match_id = match.match_id,
			start_gt = match.start_gt,
			start_wall = match.start_wall,
			max_dota_time = match.max_dota_time,
			max_play_time = match.max_play_time,
			hero = match.hero,
			diff = match.diff,
			diff_hud = match.diff_hud,
			stage = match.stage,
			hurt_dmg = match.hurt_dmg,
			tp_dmg = match.tp_dmg,
			healing = match.healing,
			kills = match.kills,
			deaths = match.deaths,
			assists = match.assists,
			networth = match.networth,
			teammates = match.teammates,
		}
		match.pending_post = {
			snap = snap,
			safe_leave = shared.tg_safe_leave == true,
			final_boss_killed = shared.final_boss_killed == true,
			fallback_outcome = shared.tg_safe_leave and "safe_leave" or (shared.final_boss_killed and "win" or "unknown"),
			deadline = os.clock() + 6.0,
			next_scan = os.clock() + 0.65,
		}
	end
	reset_match()
	next_sync_t = 0
	if ui.party_on:Get() and ui.manage_aq:Get() then
		apply_auto_queue(false)
	end
end
return tg
end
