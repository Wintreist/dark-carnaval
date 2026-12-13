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
-- Shared Developer Mode gate: diagnostic lines must not appear in the normal log.
local DEV = __require("assets.dev")
local dev_log = (DEV and DEV.log) or function() end

local CFG = "dc_tg"
local PRIMARY_VPS_URL = "http://2.26.150.224"
local FALLBACK_CF_URL = "https://dc-party-tg-bot.shukuchhi02.workers.dev"
local DEFAULT_SERVER_URL = PRIMARY_VPS_URL
local SERVER_URLS = { PRIMARY_VPS_URL, FALLBACK_CF_URL }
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
	local list = SERVER_URLS
	return list[1] or DEFAULT_SERVER_URL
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

local srv_state = { active_idx = 1, retry_primary_at = 0, last_logged = "" }

local function post_json(path, payload, cb, tag)
	local servers = SERVER_URLS
	if #servers == 0 then
		if cb then cb(false, nil, "no_url") end
		return false
	end
	local body = j_encode(payload)
	if not body then
		if cb then cb(false, nil, "bad_json") end
		return false
	end
	-- Fail over VPS -> Cloudflare on network errors/timeouts/5xx; periodically re-probe the VPS.
	local now_t = os.clock()
	local start_idx = srv_state.active_idx
	if start_idx > #servers or (start_idx > 1 and now_t >= srv_state.retry_primary_at) then
		start_idx = 1
	end
	local order = {start_idx}
	for i = 1, #servers do
		if i ~= start_idx then order[#order + 1] = i end
	end

	local function attempt(pos)
		local sidx = order[pos]
		local base = servers[sidx]
		local ok, sent = pcall(HTTP.Request, "POST", base .. path, {
			headers = {
				["Content-Type"] = "application/json",
				["User-Agent"] = "DarkCarnival/" .. tostring(DC_VERSION or "3.0"),
			},
			data = body,
			timeout = (pos == 1 and #order > 1) and 6 or 10,
		}, function(res)
			local code = tonumber(res and res.code) or 0
			local data = j_decode(res and res.response)
			if code == 0 and type(data) ~= "table" then
				data = {error = tostring((res and res.error_message) or "timeout")}
			end
			local good_http = code >= 200 and code < 300 and type(data) == "table"
			local definitive = (code == 400 or code == 401 or code == 403 or code == 404) and type(data) == "table"
			if good_http or definitive then
				if srv_state.active_idx ~= sidx or srv_state.last_logged ~= base then
					srv_state.active_idx = sidx
					srv_state.last_logged = base
					if sidx > 1 then srv_state.retry_primary_at = os.clock() + 60.0 end
					dev_log("[DC-TG] Активный сервер: " .. base)
				end
				if cb then cb(good_http and data.ok == true, data, code) end
				return
			end
			if pos < #order then
				attempt(pos + 1)
			elseif cb then
				cb(false, data, code)
			end
		end, tag or "dc_tg")
		if not ok or sent == false then
			if pos < #order then
				attempt(pos + 1)
			elseif cb then
				cb(false, nil, "send_fail")
			end
		end
	end

	attempt(1)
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
	lasthits = 0,
	deaths = 0,
	real_deaths = 0,
	assists = 0,
	networth = 0,
	teammates = {},
	next_snap = 0,
	next_post_scan = 0,
	next_aura_scan = 0,
	want_hurt = false,
	local_hero = nil,
	was_alive = nil,
	was_post_game = false,
	-- Authoritative outcome probes (engine / GC lobby / in-game HUD)
	in_game_outcome = nil,
	lobby_outcome = nil,
	lobby_outcome_mid = "",
	gr_ent = nil,
	-- Death diagnostics & squad aura telemetry
	in_hurt = {},
	death_stage = "",
	death_cause = {},
	unused_saves = {},
	death_log = {},
	team_auras = {},
}

-- Death diagnostics: which save items / save spells were OFF COOLDOWN and affordable right
-- before the local hero died, plus the last hits that actually killed it.
local DIAG_SAVE_ITEMS = {
	item_black_king_bar = true, item_satanic = true, item_manta = true,
	item_ghost = true, item_wind_waker = true, item_book_of_shadows = true,
	item_dc_force_boots = true, item_force_boots = true, item_crimson_guard = true,
	item_pipe = true, item_guardian_greaves = true, item_mekansm = true,
	item_glimmer_cape = true, item_lotus_orb = true, item_disperser = true,
	item_cheese = true, item_royale_with_cheese = true, item_faerie_fire = true,
	item_greater_faerie_fire = true, item_magic_wand = true, item_holy_locket = true,
	item_blade_mail = true, item_bloodstone = true, item_dark_carnival_health_potion = true,
}
local DIAG_SAVE_SPELLS = {
	"shallow_grave", "false_promise", "time_lapse", "enrage", "shadow_dance",
	"fates_edict", "press_the_attack", "frost_shield", "shadow_wave", "snakekiss",
	"reactive_tazer", "windrun", "resonant_pulse", "cold_embrace", "blade_fury",
	"blur", "guardian_angel", "battle_trance", "dissimilate",
}
local DIAG_TEAM_AURAS = {
	item_pipe = true, item_crimson_guard = true, item_vladmir = true,
	item_guardian_greaves = true, item_assault = true, item_shivas_guard = true,
	item_veil_of_discord = true, item_desolator = true, item_dc_stygian_desolator = true,
	item_ristuls_devotion = true, item_boots_of_bearing = true, item_dc_boots_of_bearing = true,
	item_wraith_pact = true, item_mekansm = true, item_lotus_orb = true,
	item_solar_crest = true, item_pavise = true, item_radiance = true,
}

-- Entity.IsAbility is not exposed by every build; when it is missing treat the handle as an
-- ability (items/abilities come straight from NPC.GetItemByIndex / NPC.GetAbilityByIndex).
local function is_ability(e)
	if not e then return false end
	if not Entity.IsAbility then return true end
	local ok, r = pcall(Entity.IsAbility, e)
	return ok and r == true
end

local function record_incoming_hurt(data)
	if not (data and data.damage and data.damage > 0) then return end
	local src_name = "?"
	if data.source and Entity.IsEntity(data.source) then
		if Entity.IsNPC(data.source) then
			local ok_u, un = pcall(NPC.GetUnitName, data.source)
			if ok_u and type(un) == "string" and un ~= "" then
				src_name = un:gsub("^npc_dota_", ""):gsub("^dark_carnival_", "")
			end
		else
			local ok_c, cn = pcall(Entity.GetClassName, data.source)
			if ok_c and type(cn) == "string" and cn ~= "" then src_name = cn end
		end
	end
	if is_ability(data.ability) then
		local ok_a, an = pcall(Ability.GetName, data.ability)
		if ok_a and type(an) == "string" and an ~= "" then
			src_name = src_name .. "/" .. an:gsub("^dark_carnival_", "")
		end
	end
	local t_now = os.clock()
	local buf = match.in_hurt
	buf[#buf + 1] = {t = t_now, src = src_name, dmg = data.damage}
	-- Keep only the last 6.5s / 64 entries so memory stays bounded
	if #buf > 64 then
		local pruned = {}
		local cut = t_now - 6.5
		for i = math.max(1, #buf - 48), #buf do
			if buf[i].t >= cut then pruned[#pruned + 1] = buf[i] end
		end
		match.in_hurt = pruned
	end
end

local function scan_unused_saves(hero)
	local out = {}
	if not (hero and Entity.IsEntity(hero)) then return out end
	local ok_m, mana = pcall(NPC.GetMana, hero)
	mana = (ok_m and type(mana) == "number") and mana or 0
	local seen = {}
	for _, slot in ipairs({0, 1, 2, 3, 4, 5, 16}) do
		local it = NPC.GetItemByIndex(hero, slot)
		if is_ability(it) then
			local ok_n, nm = pcall(Ability.GetName, it)
			if ok_n and type(nm) == "string" and DIAG_SAVE_ITEMS[nm] and not seen[nm] then
				local ok_cd, cd = pcall(Ability.GetCooldown, it)
				local ok_mc, mc = pcall(Ability.GetManaCost, it)
				if ok_cd and (cd or 0) <= 0.1 and mana >= ((ok_mc and mc) or 0) then
					seen[nm] = true
					out[#out + 1] = nm:gsub("^item_", "")
				end
			end
		end
	end
	for i = 0, 15 do
		local ab = NPC.GetAbilityByIndex(hero, i)
		if is_ability(ab) then
			local ok_lv, lv = pcall(Ability.GetLevel, ab)
			local ok_h, hid = pcall(Ability.IsHidden, ab)
			if ok_lv and (lv or 0) > 0 and not (ok_h and hid) then
				local ok_n, nm = pcall(Ability.GetName, ab)
				if ok_n and type(nm) == "string" and nm ~= "" then
					local lo = nm:lower()
					for _, kw in ipairs(DIAG_SAVE_SPELLS) do
						if lo:find(kw, 1, true) and not seen[lo] then
							local ok_cd, cd = pcall(Ability.GetCooldown, ab)
							local ok_mc, mc = pcall(Ability.GetManaCost, ab)
							if ok_cd and (cd or 0) <= 0.1 and mana >= ((ok_mc and mc) or 0) then
								seen[lo] = true
								out[#out + 1] = lo:gsub("_dc$", "")
							end
							break
						end
					end
				end
			end
		end
	end
	table.sort(out)
	return out
end

local function capture_death_diag(hero)
	local t_now = os.clock()
	local cut = t_now - 6.0
	local by_src = {}
	for i = 1, #(match.in_hurt or {}) do
		local e = match.in_hurt[i]
		if e and e.t >= cut then
			by_src[e.src] = (by_src[e.src] or 0) + (e.dmg or 0)
		end
	end
	local rows = {}
	for k, v in pairs(by_src) do rows[#rows + 1] = {k = k, v = v} end
	table.sort(rows, function(a, b) return a.v > b.v end)
	local top3 = {}
	for i = 1, math.min(3, #rows) do
		top3[#top3 + 1] = string.format("%s:%d", rows[i].k, math.floor(rows[i].v + 0.5))
	end
	local unused = scan_unused_saves(hero)
	local stg = (shared.run_stage and shared.run_stage ~= "" and shared.run_stage) or match.stage or ""
	match.death_stage = stg
	match.death_cause = top3
	match.unused_saves = unused
	local dlog = match.death_log
	dlog[#dlog + 1] = {
		stage = stg,
		t_sec = math.floor(math.max(match.max_play_time or 0, match.max_dota_time or 0)),
		cause = top3,
		unused_saves = unused,
	}
	if #dlog > 6 then table.remove(dlog, 1) end
	-- Event-driven (one line per death), still Developer Mode only to keep the normal log clean.
	dev_log(string.format("[DC-Diag] Смерть #%d (%s) | причины=[%s] | не нажаты сейвы=[%s]",
		match.real_deaths or #dlog, stg ~= "" and stg or "?",
		#top3 > 0 and table.concat(top3, ", ") or "-",
		#unused > 0 and table.concat(unused, ", ") or "нет"))
end

local function scan_team_auras(hero)
	if not (hero and Entity.IsEntity(hero) and Heroes and Heroes.GetAll) then return end
	local ok_t, team = pcall(Entity.GetTeamNum, hero)
	if not ok_t then return end
	local ok_all, all_h = pcall(Heroes.GetAll)
	if not (ok_all and type(all_h) == "table") then return end
	local set = {}
	for _, prev in ipairs(match.team_auras or {}) do set[prev] = true end
	for _, h in ipairs(all_h) do
		if h and Entity.IsEntity(h) and not NPC.IsIllusion(h) and Entity.GetTeamNum(h) == team then
			for slot = 0, 8 do
				local it = NPC.GetItemByIndex(h, slot)
				if is_ability(it) then
					local ok_n, nm = pcall(Ability.GetName, it)
					if ok_n and type(nm) == "string" and DIAG_TEAM_AURAS[nm] then
						set[nm:gsub("^item_", "")] = true
					end
				end
			end
		end
	end
	local list = {}
	for k in pairs(set) do list[#list + 1] = k end
	table.sort(list)
	match.team_auras = list
end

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
	match.lasthits = 0
	match.deaths = 0
	match.real_deaths = 0
	match.assists = 0
	match.networth = 0
	match.teammates = {}
	match.next_aura_scan = 0
	match.was_alive = nil
	match.was_post_game = false
	match.in_game_outcome = nil
	match.lobby_outcome = nil
	match.lobby_outcome_mid = ""
	match.gr_ent = nil
	match.in_hurt = {}
	match.death_stage = ""
	match.death_cause = {}
	match.unused_saves = {}
	match.death_log = {}
	match.team_auras = {}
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
	local clean = txt:gsub("<[^>]+>", ""):match("^%s*(.-)%s*$") or ""
	local h, m, s = clean:match("^(%d+):(%d%d):(%d%d)$")
	if h then return tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s) end
	local m2, s2 = clean:match("^(%d+):(%d%d)$")
	if m2 then return tonumber(m2) * 60 + tonumber(s2) end
	return nil
end

local function parse_int_label(txt)
	if type(txt) ~= "string" then return nil end
	-- Strip HTML tags, ASCII spaces, commas, NBSP (\194\160), thin space (\226\128\137), narrow NBSP (\226\128\175)
	local s = txt:gsub("<[^>]+>", ""):gsub("\194\160", ""):gsub("\226\128\137", ""):gsub("\226\128\175", ""):gsub("^%s+", ""):gsub("%s+$", "")
	if s == "" then return nil end
	local lo = utf8_lo(s)
	-- Compact suffixes: "1.4M", "519.8k", "2,1 млн", "519.8 тыс."
	local num_s, suf = lo:match("^([%d%.,]+)%s*([a-z\208\209].*)$")
	if num_s and suf then
		local v = tonumber((num_s:gsub(",", ".")))
		if v then
			if suf:find("^m") or suf:find("млн", 1, true) then return math.floor(v * 1000000 + 0.5) end
			if suf:find("^k") or suf:find("тыс", 1, true) then return math.floor(v * 1000 + 0.5) end
		end
	end
	-- Handle dot-grouped thousands (e.g. "1.234.567") as well as space/comma-grouped integers
	local clean = s:gsub("[%s,]", "")
	if clean:match("^%d+%.%d%d%d$") or clean:match("^%d+%.%d%d%d%.%d%d%d$") then
		clean = clean:gsub("%.", "")
	end
	return tonumber(clean:match("^(%d+)$"))
end

-- Dota 2 internal hero_key -> displayed English name when they differ (used for matching
-- PostGameHeroCard.HeroName in the Dashboard summary).
local HERO_DISPLAY_ALIASES = {
	shredder = "timbersaw",
	windrunner = "windranger",
	nevermore = "shadow fiend",
	zuus = "zeus",
	rattletrap = "clockwerk",
	necrolyte = "necrophos",
	wisp = "io",
	obsidian_destroyer = "outworld destroyer",
	queenofpain = "queen of pain",
	doom_bringer = "doom",
	furion = "nature's prophet",
	life_stealer = "lifestealer",
	skeleton_king = "wraith king",
	magnataur = "magnus",
	treant = "treant protector",
	centaur = "centaur warrunner",
	abyssal_underlord = "underlord",
	vengefulspirit = "vengeful spirit",
	antimage = "anti-mage",
	bex_bogg = "bex & bogg",
	bex = "bex & bogg",
	ringmaster = "ringmaster",
	dawnbreaker = "dawnbreaker",
}

local function parse_lobby_outcome(raw_or_tbl)
	local tbl = type(raw_or_tbl) == "table" and raw_or_tbl or (type(raw_or_tbl) == "string" and j_decode(raw_or_tbl) or nil)
	local mo, mid = nil, ""
	if tbl then
		mo = tbl.match_outcome
		if tbl.match_id and tostring(tbl.match_id) ~= "0" then mid = tostring(tbl.match_id) end
	elseif type(raw_or_tbl) == "string" then
		mo = raw_or_tbl:match('"match_outcome"%s*:%s*"([^"]+)"') or tonumber(raw_or_tbl:match('"match_outcome"%s*:%s*(%d+)'))
		mid = raw_or_tbl:match('"match_id"%s*:%s*"?(%d+)"?') or ""
	end
	local out = nil
	if mo == 2 or (type(mo) == "string" and mo:find("RadVictory", 1, true)) then
		out = "win"
	elseif mo == 3 or (type(mo) == "string" and mo:find("DireVictory", 1, true)) then
		out = "loss"
	end
	return out, mid
end

-- Reads the authoritative match outcome directly from the Dota 2 engine / GC / in-game HUD:
--   1) CSODOTALobby.match_outcome (RadVictory = win, DireVictory = loss)
--   2) CDOTAGamerulesProxy m_nGameWinner (2 = Radiant/Players win, 3 = Dire/Enemies loss)
--   3) DotaHud DOTAGameEnd (.RadiantWin / .DireWin & #DarkCarnivalVictoryLabel / #DarkCarnivalDefeatLabel)
-- Returns outcome, source or nil, nil.
local function read_engine_outcome(allow_hud_end)
	local function pcall1(fn, ...) local ok, r = pcall(fn, ...); return ok and r or nil end
	-- 1) Live CSODOTALobby JSON from GameRules
	if GameRules and GameRules.GetLobbyObjectJson then
		local ok_l, raw_l = pcall(GameRules.GetLobbyObjectJson)
		if ok_l and type(raw_l) == "string" and raw_l ~= "" then
			local lout, lmid = parse_lobby_outcome(raw_l)
			if lout then
				local cur_mid = (match.match_id and match.match_id ~= 0) and tostring(match.match_id) or ""
				if cur_mid == "" or lmid == "" or lmid == "0" or lmid == cur_mid then
					return lout, "LobbyJSON"
				end
			end
		end
	end
	-- 2) Live CDOTAGamerulesProxy entity m_nGameWinner (2 = Radiant win, 3 = Dire win)
	if Engine and Engine.IsInGame and Engine.IsInGame() and Entity and Entity.GetField then
		local gr = match.gr_ent
		if not (gr and Entities and Entities.Contains and Entities.Contains(gr)) then
			gr = nil
			if Entities and Entities.GetAll then
				local ok_e, ents = pcall(Entities.GetAll)
				if ok_e and type(ents) == "table" then
					for _, e in ipairs(ents) do
						local cn = pcall1(Entity.GetClassName, e)
						if cn == "CDOTAGamerulesProxy" then gr = e; match.gr_ent = e; break end
					end
				end
			end
		end
		if gr then
			for _, fld in ipairs({"m_pGameRules.m_nGameWinner", "m_nGameWinner"}) do
				local ok_w, w = pcall(Entity.GetField, gr, fld, false)
				if ok_w and type(w) == "number" then
					if w == 2 then return "win", "GameRulesWinner"
					elseif w == 3 then return "loss", "GameRulesWinner" end
				end
			end
		end
	end
	-- 3) In-game DOTAGameEnd panel inside DotaHud (.RadiantWin = Victory, .DireWin = Defeat)
	if allow_hud_end and Panorama and Panorama.GetPanelByName then
		local hud = pcall1(Panorama.GetPanelByName, "DotaHud", false)
		if hud then
			local win_c = pcall1(hud.FindChildTraverse, hud, "DarkCarnivalWinContainer")
			local ge = win_c and pcall1(win_c.GetParent, win_c) or pcall1(hud.FindChildTraverse, hud, "GameEndContainer")
			if ge and pcall1(ge.IsValid, ge) then
				local active = pcall1(ge.HasClass, ge, "ShowVictory") == true or pcall1(ge.IsVisible, ge) == true
				if active then
					if pcall1(ge.HasClass, ge, "RadiantWin") then return "win", "HudGameEndClass" end
					if pcall1(ge.HasClass, ge, "DireWin") then return "loss", "HudGameEndClass" end
					if win_c and pcall1(win_c.IsValid, win_c) then
						local vl = pcall1(win_c.FindChildTraverse, win_c, "DarkCarnivalVictoryLabel")
						local dl = pcall1(win_c.FindChildTraverse, win_c, "DarkCarnivalDefeatLabel")
						local v_vis = vl and pcall1(vl.IsValid, vl) and pcall1(vl.IsVisible, vl) == true
						local d_vis = dl and pcall1(dl.IsValid, dl) and pcall1(dl.IsVisible, dl) == true
						if v_vis and not d_vis then return "win", "HudGameEndLabel" end
						if d_vis and not v_vis then return "loss", "HudGameEndLabel" end
					end
				end
			end
		end
	end
	return nil, nil
end

-- Reads post-game Victory/Defeat, Duration, Difficulty, Damage, BossDamage, Healing, Kills, Deaths & Gold
-- using Valve's exact verified Panorama layouts:
--   * DotaHud -> DOTAGameEnd (.RadiantWin / .DireWin, #DarkCarnivalWinContainer)
--   * DotaDashboard -> DOTAPostGameDarkCarnival (.Victory / .Defeat, .Outcome, .GameDuration, #AscensionBadge,
--     .MatchIDValue, .HeroCards -> .PostGameHeroCard [.LocalPlayer / #PlayerName / .HeroName] -> #DamageStat,
--     #KillsStat, #BossDamageStat, #HealingStat, #GoldEarnedStat, .HeroStat.Deaths)
--   * DotaDashboard -> #DarkCarnivalProgressScreen (.DidWin / .DidLose)
-- Anti-stale: the returned snapshot is rejected when the Match ID, the HUD-confirmed difficulty or the
-- duration disagree with the match we actually played (a previous post-game tab may still be open).
local function read_post_game_ui(want_hero, want_persona, want_match_id, expect_diff, expect_dur)
	local info = {
		outcome = nil, dmg = 0, boss_dmg = 0, heal = 0, dur = 0, diff = 0,
		kills = 0, deaths = 0, gold = 0,
		has_dmg = false, has_heal = false, has_kills = false, has_deaths = false, has_gold = false,
		has_col = false, has_dc_pg = false, pg_mid = nil, last_stage = nil,
	}
	if not (Panorama and Panorama.GetPanelByName) then return info end
	local function pcall1(fn, ...) local ok, r = pcall(fn, ...); return ok and r or nil end

	local hero_raw = tostring(want_hero or match.hero or ""):lower()
	local hero_key = hero_raw:gsub("^npc_dota_hero_", "")
	local hero_short = hero_key:gsub("_", " ")
	local hero_lo = utf8_lo(hero_short)
	local hero_alias = HERO_DISPLAY_ALIASES[hero_key] or nil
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

	local function panel_has_area(p)
		if not p or not p.GetBounds then return true end
		local ok_b, b = pcall(p.GetBounds, p)
		if not (ok_b and b) then return true end
		return (b.w or 0) >= 8 and (b.h or 0) >= 8
	end

	local function panel_fully_visible(p)
		local cur = p
		for _ = 1, 16 do
			if not cur then break end
			if not pcall1(cur.IsValid, cur) or pcall1(cur.IsVisible, cur) == false then return false end
			local pt = pcall1(cur.GetPanelType, cur)
			if pt == "DOTADashboard" or pt == "DOTAHud" then break end
			cur = pcall1(cur.GetParent, cur)
		end
		return panel_has_area(p)
	end

	local function find_by_class(root, cls_name, max_depth)
		local out = nil
		local seen = {}
		local function rec(p, d)
			if out or not p or d > (max_depth or 8) or seen[p] then return end
			seen[p] = true
			if not pcall1(p.IsValid, p) or pcall1(p.IsVisible, p) == false then return end
			if pcall1(p.HasClass, p, cls_name) then out = p; return end
			local n = pcall1(p.GetChildCount, p) or 0
			for i = 0, n - 1 do
				local ch = pcall1(p.GetChild, p, i)
				if ch then rec(ch, d + 1); if out then return end end
			end
		end
		rec(root, 0)
		return out
	end

	local function collect_by_class(root, cls_name, max_depth)
		local out = {}
		local seen = {}
		local function rec(p, d)
			if not p or d > (max_depth or 8) or seen[p] then return end
			seen[p] = true
			if not pcall1(p.IsValid, p) or pcall1(p.IsVisible, p) == false then return end
			if pcall1(p.HasClass, p, cls_name) then
				out[#out + 1] = p
				return
			end
			local n = pcall1(p.GetChildCount, p) or 0
			for i = 0, n - 1 do
				local ch = pcall1(p.GetChild, p, i)
				if ch then rec(ch, d + 1) end
			end
		end
		rec(root, 0)
		return out
	end

	local function first_label_text(root, max_depth)
		if not root then return "" end
		if pcall1(root.GetPanelType, root) == "Label" then
			return tostring(pcall1(root.GetText, root) or "")
		end
		local res = ""
		local function rec(p, d)
			if res ~= "" or not p or d > (max_depth or 4) then return end
			if not pcall1(p.IsValid, p) or pcall1(p.IsVisible, p) == false then return end
			if pcall1(p.GetPanelType, p) == "Label" then
				local t = pcall1(p.GetText, p)
				if type(t) == "string" and t:match("%S") then res = t; return end
			end
			local n = pcall1(p.GetChildCount, p) or 0
			for i = 0, n - 1 do
				local ch = pcall1(p.GetChild, p, i)
				if ch then rec(ch, d + 1); if res ~= "" then return end end
			end
		end
		rec(root, 0)
		return res
	end

	local function hero_text_matches(lt)
		if lt == "" or hero_lo == "" then return false end
		local strip = lt:gsub("^%(%d+%)%s*", ""):gsub("^%d+%s+", "")
		if lt == hero_lo or strip == hero_lo then return true end
		if hero_alias and (lt == hero_alias or strip == hero_alias) then return true end
		return false
	end

	-- Parse stats directly from a verified Valve .PostGameHeroCard panel
	local function parse_hero_card(card)
		local parsed_any = false
		-- 1) Primary: exact Valve .HeroStat rows (IDs: DamageStat, KillsStat, BossDamageStat, HealingStat, GoldEarnedStat;
		--    classes: Damage, Kills, BossDamage, Healing, GoldEarned, Deaths, DamageTaken)
		local stat_rows = collect_by_class(card, "HeroStat", 6)
		for _, row in ipairs(stat_rows) do
			local rid = (pcall1(row.GetID, row) or ""):lower()
			local val_p = find_by_class(row, "HeroStatValue", 3)
			local val = val_p and parse_int_label(first_label_text(val_p, 2)) or nil
			if val ~= nil then
				if rid == "damagestat" or (pcall1(row.HasClass, row, "Damage") and not pcall1(row.HasClass, row, "BossDamage") and not pcall1(row.HasClass, row, "DamageTaken")) then
					info.dmg = val; info.has_dmg = true; parsed_any = true
				elseif rid == "bossdamagestat" or pcall1(row.HasClass, row, "BossDamage") then
					info.boss_dmg = val; parsed_any = true
				elseif rid == "killsstat" or pcall1(row.HasClass, row, "Kills") then
					info.kills = val; info.has_kills = true; parsed_any = true
				elseif rid == "healingstat" or pcall1(row.HasClass, row, "Healing") then
					info.heal = val; info.has_heal = true; parsed_any = true
				elseif rid == "goldearnedstat" or pcall1(row.HasClass, row, "GoldEarned") then
					info.gold = val; info.has_gold = true; parsed_any = true
				elseif pcall1(row.HasClass, row, "Deaths") then
					info.deaths = val; info.has_deaths = true; parsed_any = true
				end
			end
		end
		-- 2) Secondary fallback: adjacent Label key -> value pairs inside card (in case Valve renames a class/ID)
		if not parsed_any then
			local labels, cseen = {}, {}
			local function cw(p, d)
				if not p or d > 10 or cseen[p] or #labels > 140 then return end
				cseen[p] = true
				if not pcall1(p.IsValid, p) or pcall1(p.IsVisible, p) == false then return end
				if pcall1(p.GetPanelType, p) == "Label" then
					local t = pcall1(p.GetText, p)
					if type(t) == "string" then
						local clean = t:gsub("<[^>]+>", ""):match("^%s*(.-)%s*$") or ""
						if clean ~= "" then labels[#labels + 1] = {txt = clean, lo = utf8_lo(clean)} end
					end
				end
				local n = pcall1(p.GetChildCount, p) or 0
				for i = 0, n - 1 do
					local ch = pcall1(p.GetChild, p, i)
					if ch then cw(ch, d + 1) end
				end
			end
			cw(card, 0)
			local function apply_kv(lo, val)
				if val == nil then return end
				if lo == "урон" or lo == "damage" or lo == "total damage" or lo == "общий урон" or lo == "нанесённый урон" or lo == "damage dealt" then
					info.dmg = val; info.has_dmg = true; parsed_any = true
				elseif lo == "урон боссам" or lo == "boss damage" then
					info.boss_dmg = val; parsed_any = true
				elseif lo == "лечение" or lo == "healing" or lo == "healed" or lo == "исцеление" then
					info.heal = val; info.has_heal = true; parsed_any = true
				elseif lo == "убийства" or lo == "kills" or lo == "убито" then
					info.kills = val; info.has_kills = true; parsed_any = true
				elseif lo == "смерти" or lo == "deaths" then
					info.deaths = val; info.has_deaths = true; parsed_any = true
				elseif lo == "золото" or lo == "gold" or lo == "gold earned" or lo == "net worth" or lo == "общая ценность" then
					info.gold = val; info.has_gold = true; parsed_any = true
				end
			end
			for i, lbl in ipairs(labels) do
				local k_part, v_part = lbl.txt:match("^([^:]+):%s*(.+)$")
				if k_part and v_part then
					apply_kv(utf8_lo(k_part:match("^%s*(.-)%s*$") or ""), parse_int_label(v_part))
				end
				local next_lbl = labels[i + 1]
				if next_lbl then
					local nval = parse_int_label(next_lbl.txt)
					if nval ~= nil then apply_kv(lbl.lo, nval) end
				end
			end
		end
		if parsed_any then
			info.has_col = true
			info.has_dc_pg = true
		end
	end

	-- A) Check DotaDashboard -> DOTAPostGameDarkCarnival (direct targeted lookup, no tree-wide walk)
	local dash = pcall1(Panorama.GetPanelByName, "DotaDashboard", false)
	if dash and pcall1(dash.IsValid, dash) then
		local pg_root = nil
		-- Fast path 1: find unique Dark Carnival post-game anchors and walk up to DOTAPostGameDarkCarnival
		for _, anchor_id in ipairs({"HeroCards", "LeaveMatchButton", "AscensionBadge"}) do
			local anc = pcall1(dash.FindChildTraverse, dash, anchor_id)
			if anc and pcall1(anc.IsValid, anc) then
				local cur = anc
				for _ = 1, 10 do
					if not cur then break end
					local pt = pcall1(cur.GetPanelType, cur) or ""
					if pt == "DOTAPostGameDarkCarnival" or pcall1(cur.HasClass, cur, "PostGameContents") then
						local cand = (pt == "DOTAPostGameDarkCarnival") and cur or (pcall1(cur.GetParent, cur) or cur)
						if panel_fully_visible(cand) then pg_root = cand; break end
					end
					cur = pcall1(cur.GetParent, cur)
				end
				if pg_root then break end
			end
		end
		-- Fast path 2: scan DashboardPages immediate children for a visible DOTAPostGameDarkCarnival
		if not pg_root then
			local pages = pcall1(dash.FindChildTraverse, dash, "DashboardPages")
			if pages and pcall1(pages.IsValid, pages) then
				local function find_pg(p, d)
					if pg_root or not p or d > 5 then return end
					if not pcall1(p.IsValid, p) or pcall1(p.IsVisible, p) == false then return end
					if pcall1(p.GetPanelType, p) == "DOTAPostGameDarkCarnival" and panel_fully_visible(p) then
						pg_root = p; return
					end
					local n = pcall1(p.GetChildCount, p) or 0
					for i = 0, n - 1 do
						local ch = pcall1(p.GetChild, p, i)
						if ch then find_pg(ch, d + 1); if pg_root then return end end
					end
				end
				find_pg(pages, 0)
			end
		end

		if pg_root then
			info.has_dc_pg = true
			-- 1) Outcome ONLY from pg_root itself and .OutcomeContainer (NEVER from .PostGameRoundRow.Defeat!)
			if pcall1(pg_root.HasClass, pg_root, "Victory") then
				info.outcome = "win"
			elseif pcall1(pg_root.HasClass, pg_root, "Defeat") then
				info.outcome = "loss"
			end
			if not info.outcome then
				local oc = find_by_class(pg_root, "OutcomeContainer", 6)
				local ol = oc and find_by_class(oc, "Outcome", 3) or nil
				local otxt = ol and utf8_lo(first_label_text(ol, 2):gsub("<[^>]+>", ""):match("^%s*(.-)%s*$") or "") or ""
				if otxt:find("^victory") or otxt:find("^побед") then
					info.outcome = "win"
				elseif otxt:find("^defeat") or otxt:find("^пораж") then
					info.outcome = "loss"
				end
			end

			-- 2) Exact Match ID from .MatchIDValue (works in RU "Игра №" and EN "Match ID:")
			local mid_p = find_by_class(pg_root, "MatchIDValue", 7)
			if mid_p then
				local mt = first_label_text(mid_p, 2)
				local mm = mt:match("(%d%d%d%d%d%d%d%d%d+)")
				if mm then info.pg_mid = mm end
			end

			-- 3) Exact Duration from .GameDuration -> .GameValue
			local dur_c = find_by_class(pg_root, "GameDuration", 6)
			if dur_c then
				local gv = find_by_class(dur_c, "GameValue", 3)
				local sec = gv and parse_mmss(first_label_text(gv, 2)) or nil
				if sec and sec >= 30 and sec <= 14400 then info.dur = sec end
			end

			-- 4) Exact Difficulty from .GameAscension / #AscensionBadge (.AscensionValue = 1..6, .AscensionLabel)
			local asc = pcall1(pg_root.FindChildTraverse, pg_root, "AscensionBadge") or find_by_class(pg_root, "GameAscension", 6)
			if asc then
				local av = find_by_class(asc, "AscensionValue", 3)
				local av_n = av and parse_int_label(first_label_text(av, 2)) or nil
				if av_n and av_n >= 1 and av_n <= 6 then
					info.diff = av_n
				else
					local al = find_by_class(asc, "AscensionLabel", 3)
					local d_t = al and diff_from_text(utf8_lo(first_label_text(al, 2))) or 0
					if d_t > 0 then info.diff = d_t end
				end
			end

			-- 5) Optional last stage name from .RoundRows -> last .PostGameRoundRow -> .EncounterName
			local rrows = collect_by_class(pg_root, "PostGameRoundRow", 7)
			if #rrows > 0 then
				local last_r = rrows[#rrows]
				local en_p = find_by_class(last_r, "EncounterName", 3)
				local en_t = en_p and (first_label_text(en_p, 2):gsub("<[^>]+>", ""):match("^%s*(.-)%s*$") or "") or ""
				if en_t ~= "" then info.last_stage = en_t end
			end

			-- 6) Find OUR .PostGameHeroCard via .LocalPlayer -> #PlayerName -> .HeroName
			local cards = collect_by_class(pg_root, "PostGameHeroCard", 6)
			local best_card, best_score = nil, -1
			for _, card in ipairs(cards) do
				local score = 0
				if pcall1(card.HasClass, card, "LocalPlayer") or find_by_class(card, "LocalPlayer", 3) ~= nil then
					score = score + 100
				end
				local pn_p = pcall1(card.FindChildTraverse, card, "PlayerName") or find_by_class(card, "HeroCardPlayerName", 4)
				if pn_p and pers_lo ~= "" then
					local pn_lo = utf8_lo(first_label_text(pn_p, 3):gsub("<[^>]+>", ""):match("^%s*(.-)%s*$") or "")
					if pn_lo ~= "" and (pn_lo == pers_lo or (#pers_lo >= 3 and pn_lo:find(pers_lo, 1, true) ~= nil)) then
						score = score + 60
					end
				end
				local hn_p = find_by_class(card, "HeroName", 4)
				if hn_p then
					local hn_lo = utf8_lo(first_label_text(hn_p, 2):gsub("<[^>]+>", ""):match("^%s*(.-)%s*$") or "")
					if hero_text_matches(hn_lo) then score = score + 40 end
				end
				if score > best_score then
					best_score = score
					best_card = card
				end
			end
			if best_card and (best_score > 0 or #cards == 1) then
				parse_hero_card(best_card)
			end
		end

		-- B) Also check #DarkCarnivalProgressScreen (.DidWin / .DidLose) if outcome is still unknown
		if not info.outcome then
			local pm = pcall1(dash.FindChildTraverse, dash, "DarkCarnivalProgressMain")
			if pm and panel_fully_visible(pm) then
				local cur = pm
				for _ = 1, 4 do
					if not cur then break end
					if pcall1(cur.HasClass, cur, "DidWin") then info.outcome = "win"; info.has_dc_pg = true; break end
					if pcall1(cur.HasClass, cur, "DidLose") then info.outcome = "loss"; info.has_dc_pg = true; break end
					cur = pcall1(cur.GetParent, cur)
				end
			end
		end
	end

	-- C) Authoritative engine/GC outcome: LobbyJSON.match_outcome and CDOTAGamerulesProxy
	--    m_nGameWinner always win over Dashboard heuristics. The in-game HUD end panel
	--    (.RadiantWin/.DireWin) is only the last fallback when the engine says nothing.
	local eng_o = read_engine_outcome(false)
	if eng_o then
		info.outcome = eng_o
	elseif not info.outcome then
		local hud_o = read_engine_outcome(true)
		if hud_o then info.outcome = hud_o end
	end

	local empty = {
		outcome = nil, dmg = 0, boss_dmg = 0, heal = 0, dur = 0, diff = 0,
		kills = 0, deaths = 0, gold = 0,
		has_dmg = false, has_heal = false, has_kills = false, has_deaths = false, has_gold = false,
		has_col = false, has_dc_pg = false, pg_mid = info.pg_mid, last_stage = nil,
	}
	-- Anti-fake / stale post-game rejection:
	-- 1) Wrong Match ID
	if want_mid_s and info.pg_mid and info.pg_mid ~= want_mid_s then
		return empty
	end
	-- 2) Different difficulty than this match's HUD-confirmed difficulty
	if expect_diff and expect_diff > 0 and info.diff > 0 and info.diff ~= expect_diff then
		return empty
	end
	-- 3) Completely different duration (>40% and >4min mismatch) = stale previous post-game tab in DotaDashboard
	if expect_dur and expect_dur > 90 and info.dur > 0 and math.abs(info.dur - expect_dur) > math.max(240, expect_dur * 0.40) then
		return empty
	end
	if not info.has_dc_pg and not info.has_col and info.dmg == 0 and info.dur == 0 and info.kills == 0 then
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
	if pg.has_col and pg.has_dmg and ui_d > 0 then
		dmg, src = ui_d, "PostGame"
	elseif ui_d >= hurt_d and ui_d >= tp_d and ui_d > 0 then
		dmg, src = ui_d, "PostGame"
	elseif hurt_d >= tp_d and hurt_d > 0 then
		dmg, src = hurt_d, "CombatLog"
	elseif tp_d > 0 then
		dmg, src = tp_d, "TeamPlayer"
	end

	local heal = (pg.has_col and pg.has_heal) and pg.heal or math.max(snap.healing or 0, pg.heal or 0)
	-- In Dark Carnival PvE TeamData.kills is 0 (PvP only); actual creep/boss kills live in the
	-- PostGame UI or in TeamPlayer.lasthit_count.
	local kills = (pg.has_col and pg.has_kills) and pg.kills
		or math.max(snap.lasthits or 0, snap.kills or 0, pg.kills or 0)
	-- Prefer PostGame deaths only when actually parsed; otherwise real combat deaths
	-- (excluding brawl/minigame respawns).
	local deaths = (pg.has_col and pg.has_deaths) and pg.deaths
		or (snap.real_deaths ~= nil and snap.real_deaths or (snap.deaths or 0))
	local networth = (pg.has_col and pg.has_gold and (pg.gold or 0) > 0) and pg.gold
		or math.max(snap.networth or 0, pg.gold or 0)
	local diff = (pg.has_dc_pg and pg.diff and pg.diff > 0 and (pg.pg_mid == mid or not snap.diff_hud)) and pg.diff
		or ((snap.diff_hud and tonumber(snap.diff) and tonumber(snap.diff) > 0) and tonumber(snap.diff))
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
		stage = (snap.stage and snap.stage ~= "" and snap.stage) or pg.last_stage or "",
		death_stage = snap.death_stage or "",
		death_cause = snap.death_cause or {},
		unused_saves = snap.unused_saves or {},
		death_log = snap.death_log or {},
		team_auras = snap.team_auras or {},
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
		death_stage = match.death_stage or "",
		death_cause = match.death_cause or {},
		unused_saves = match.unused_saves or {},
		team_auras = match.team_auras or {},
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

-- Declared before the SO-cache decoders: leaving a party / a match resets both.
local dash_cache = {}
local next_sync_t = 0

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

local function reset_party_cache(reason)
	gc_party.party_id, gc_party.leader_id, gc_party.state, gc_party.members = nil, nil, nil, {}
	gc_party.invites = {}
	gc_party.pending_accept_pid = nil
	gc_party.last_logged_sig = nil
	gc_party.last_party_json = nil
	dash_cache = {}
	next_sync_t = 0
	auth.want_accept_from = nil
	dev_log("[DC-Party] Сброс кэша пати: " .. tostring(reason or ""))
end

local function decode_so_object(type_id, obj_data, is_remove)
	local tid = tonumber(type_id)
	if not tid then return end
	if is_remove then
		if tid == 2003 then
			gc_party.party_id, gc_party.leader_id, gc_party.state, gc_party.members = nil, nil, nil, {}
			gc_party.last_logged_sig = nil
			dash_cache = {}
			next_sync_t = 0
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
	if tid ~= 2003 and tid ~= 2004 and tid ~= 2006 then return end
	local proto = (tid == 2003 and "CSODOTAParty") or (tid == 2004 and "CSODOTALobby") or "CSODOTAPartyInvite"
	local b64_list = (type(obj_data) == "table") and obj_data or {obj_data}
	for _, b64 in ipairs(b64_list) do
		local parsed, inner = decode_proto_b64(proto, b64)
		if parsed then
			if tid == 2003 then
				gc_party.last_party_json = inner
				parse_gc_party_json(parsed)
			elseif tid == 2004 then
				-- Authoritative lobby outcome (match_outcome) + real match_id, survives the fast
				-- post-game disconnect much longer than the HUD does.
				local lout, lmid = parse_lobby_outcome(parsed)
				if lmid and lmid ~= "" and lmid ~= "0" and match.match_id == 0 and match.active then
					local mid_n = tonumber(lmid)
					if mid_n and mid_n > 0 then match.match_id = mid_n end
				end
				if lout then
					match.lobby_outcome = lout
					match.lobby_outcome_mid = lmid or ""
					if match.active then match.in_game_outcome = lout end
					if match.pending_post and match.pending_post.snap and not match.pending_post.snap.in_game_outcome then
						local pmid = tostring(match.pending_post.snap.match_id or "")
						if pmid == "" or pmid == "0" or lmid == "" or lmid == pmid then
							match.pending_post.snap.in_game_outcome = lout
						end
					end
					dev_log(string.format("[DC-TG] Lobby outcome=%s (mid=%s)", tostring(lout), tostring(lmid)))
				end
			else
				gc_party.last_invite_json = inner
				parse_gc_invite_json(parsed)
			end
		end
	end
end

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

-- True while a Dark Carnival match is being played (Umbrella menu widgets must not be touched).
local function in_match_now()
	-- Post-game result reading happens in the menu/lobby; AQ must be usable there.
	if match.pending_post then return false end
	return (Engine and Engine.IsInGame and Engine.IsInGame() == true)
		or (match.active == true and match.saw_in_progress == true)
end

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
	-- Writing a menu widget while a match is running is pointless and can race Umbrella.
	if in_match_now() then return false end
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
	-- Never touch Umbrella Auto Queue while a match is being played.
	if in_match_now() then return end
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

local act_cd = {
	invited = {}, invite_burst_t = 0, invite_burst_n = 0,
	accept = 0, accept_pid = "", accept_tries = 0,
	leave = 0, last_leave_seq = 0,
}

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
	-- Burst limit: never fire more than 3 native invites in a 10s window (server may re-send the
	-- same invite_members action every sync; the dashboard must not be hammered).
	if t >= (act_cd.invite_burst_t or 0) then
		act_cd.invite_burst_t = t + 10.0
		act_cd.invite_burst_n = 0
	end
	if (act_cd.invite_burst_n or 0) >= 3 then return false end
	act_cd.invite_burst_n = (act_cd.invite_burst_n or 0) + 1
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
	-- Never retry the same invite forever: 4 GC accepts per burst, then a 20s cooldown before the
	-- next burst (a fresh invite keeps the party id, so the party is not lost, just not spammed).
	if act_cd.accept_pid == pid and (act_cd.accept_tries or 0) >= 4 then
		if t < (act_cd.accept_cap_until or 0) then return end
		act_cd.accept_tries = 0
	end
	act_cd.accept = t + 4.0
	if act_cd.accept_pid ~= pid then
		act_cd.accept_pid = pid
		act_cd.accept_tries = 0
	end
	act_cd.accept_tries = (act_cd.accept_tries or 0) + 1
	if act_cd.accept_tries >= 4 then act_cd.accept_cap_until = t + 20.0 end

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
	-- Leaving mid-match would drop the game: only the lobby dashboard path may leave.
	if in_match_now() then return end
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
	reset_party_cache("leave_party")
end
--#endregion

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
	if not (data and data.damage and data.damage > 0) then return end
	local hero = match.local_hero
	if not hero then return end
	-- Incoming damage on the local hero feeds the death diagnostics (top-3 causes in the last 6s)
	-- and must never be counted as outgoing damage dealt.
	local victim = nil
	if data.target and Entity.IsEntity(data.target) then
		victim = data.target
	elseif data.entindex and Entity.Get then
		local ok_v, v = pcall(Entity.Get, data.entindex)
		if ok_v then victim = v end
	end
	if victim and Entity.IsEntity(victim) then
		if victim == hero then
			record_incoming_hurt(data)
			return
		end
		-- Never count friendly fire (heals/shields on allies are not damage dealt).
		local ok_same, same = pcall(Entity.IsSameTeam, hero, victim)
		if ok_same and same and match.stage ~= "bonus_player_battle" then return end
	end
	if not data.source then return end
	-- Walk owner hops (summon -> summon -> hero) so Necronomicon/illusions still credit us.
	local mine, cur = false, data.source
	for _ = 1, 3 do
		if cur == hero then mine = true break end
		if not (cur and Entity.IsEntity(cur)) then break end
		local ok_o, owner = pcall(Entity.GetOwner, cur)
		if not (ok_o and owner) then break end
		if owner == hero then mine = true break end
		cur = owner
	end
	if mine then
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
		-- Damage/death diagnostics also feed the bug report, so they are collected whenever the
		-- Telegram key is configured (the only case where they can ever be sent).
		match.want_hurt = (get_tg_key() ~= "")
		local ok_hn, hname = pcall(NPC.GetUnitName, hero)
		if ok_hn and type(hname) == "string" and hname ~= "" then match.hero = hname end
		-- Real combat deaths (brawl / minigame respawns are not deaths) + death diagnostics.
		local alive_now = Entity.IsAlive(hero) == true
		if match.want_hurt and match.was_alive == true and not alive_now then
			local stg = tostring(match.stage or ""):lower()
			if not stg:find("^bonus_") then
				match.real_deaths = (match.real_deaths or 0) + 1
				capture_death_diag(hero)
			end
		end
		match.was_alive = alive_now
		if match.want_hurt and t >= (match.next_aura_scan or 0) then
			match.next_aura_scan = t + 5.0
			scan_team_auras(hero)
		end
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
				if type(tp.lasthit_count) == "number" and tp.lasthit_count > (match.lasthits or 0) then match.lasthits = tp.lasthit_count end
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
			pp.next_scan = t + 0.85
			local _, _, pname = get_steam_info()
			local exp_diff = (pp.snap.diff_hud and tonumber(pp.snap.diff) or 0)
			local exp_dur = math.max(pp.snap.max_play_time or 0, pp.snap.max_dota_time or 0)
			local pg = read_post_game_ui(pp.snap.hero, pname, pp.snap.match_id, exp_diff, exp_dur)
			local exact_mid = (pp.snap.match_id and pp.snap.match_id ~= 0 and pg.pg_mid == tostring(pp.snap.match_id))
			local fresh_ok = exact_mid or (t >= (pp.min_accept_t or 0))
			local got_good = fresh_ok and (
				(pg.has_col and (pg.has_dmg or pg.has_kills or pg.has_gold))
				or (exact_mid and pg.has_dc_pg and pg.outcome ~= nil and pg.dur > 0)
			)
			if got_good or t >= pp.deadline then
				local lob_o = nil
				if match.lobby_outcome then
					local pmid = tostring(pp.snap.match_id or "")
					if pmid == "" or pmid == "0" or match.lobby_outcome_mid == "" or match.lobby_outcome_mid == pmid then
						lob_o = match.lobby_outcome
					end
				end
				local outcome = pp.safe_leave and "safe_leave"
					or pg.outcome
					or pp.snap.in_game_outcome
					or lob_o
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
	match.next_post_scan = t + 0.85
	if not (Engine and Engine.IsInGame and Engine.IsInGame() and Engine.GetLevelNameShort() == "camp") then return end

	local ok_st, st = pcall(GameRules.GetGameState)
	local state = ok_st and st or 0
	local ok_et, et = pcall(GameRules.GetGameEndTime)
	local end_t = (ok_et and type(et) == "number") and et or 0
	if state == STATE_POST_GAME or (end_t > 1 and state ~= STATE_IN_PROGRESS) then
		match.post_seen_at = match.post_seen_at or t
		match.was_post_game = true
		-- Capture the authoritative engine/HUD outcome right away, BEFORE the fast post-game
		-- disconnect tears the entities/HUD down.
		local eng_o = read_engine_outcome(true)
		if eng_o then match.in_game_outcome = eng_o end
		local _, _, pname = get_steam_info()
		local exp_diff = (match.diff_hud and tonumber(match.diff) or 0)
		local exp_dur = math.max(match.max_play_time or 0, match.max_dota_time or 0)
		local pg = read_post_game_ui(match.hero, pname, match.match_id, exp_diff, exp_dur)
		if pg.outcome then match.in_game_outcome = pg.outcome end
		local waited = t - match.post_seen_at
		-- Do NOT fire prematurely at 2s before disconnect opens DotaDashboard's Dark Carnival PostGame screen!
		-- Only send while still in-game if we actually got real PostGame stats (dmg > 0) or stayed in-game >= 14s.
		if (pg.has_col and pg.dmg > 0) or waited >= 14.0 then
			local outcome = shared.tg_safe_leave and "safe_leave"
				or pg.outcome
				or match.in_game_outcome
				or match.lobby_outcome
				or (shared.final_boss_killed and "win")
				or "loss"
			send_match_log(outcome, pg)
		end
	else
		match.post_seen_at = nil
	end
end

local key_poll_t = 0
-- Party-read cadence bounds (dashboard/GC snapshot) and retry backoff state.
local SYNC_MIN_DT, SYNC_MAX_DT = 2.5, 8.0
local was_in_game = false
local sync_fails = 0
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
	local in_game = Engine and Engine.IsInGame and Engine.IsInGame() == true
	-- Leaving the match: the party snapshot from the game is stale, re-read right away.
	if was_in_game and not in_game then
		was_in_game = false
		next_sync_t = 0
		sync_fails = 0
		dash_cache = {}
	end
	if in_game then was_in_game = true end
	if t < next_sync_t then return end
	local active_search = (ui.party_on:Get() == true) or auth.remote_search
	-- Party-read cadence: in a match it is irrelevant (throttle hard), otherwise clamp the
	-- dashboard/GC party read to [2.5s .. 8s] and back off on consecutive sync failures.
	local base_dt
	if in_game then
		base_dt = active_search and 12.0 or 20.0
	elseif active_search then
		base_dt = 2.5 + math.min(3, sync_fails) * 1.5
	else
		base_dt = 8.0
	end
	if not in_game then
		base_dt = math.max(SYNC_MIN_DT, math.min(SYNC_MAX_DT, base_dt))
	end
	next_sync_t = t + base_dt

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
		if not (ok and type(resp) == "table") then
			-- Sync failed or the reply was lost: back off instead of hammering the dashboard.
			sync_fails = math.min(6, (sync_fails or 0) + 1)
			next_sync_t = math.min(next_sync_t, os.clock() + math.min(SYNC_MAX_DT, SYNC_MIN_DT + sync_fails * 1.5))
			return
		end
		sync_fails = 0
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
		-- Clamp the next party read around the server action: fast while invites/accepts are in
		-- flight (but never faster than 2.5s), slow when everybody is just waiting (max 8s).
		if not in_game and party_active then
			local now_t = os.clock()
			if raw_act == "invite_members" or raw_act == "accept_invite" or raw_act == "wait_more" or raw_act == "leave_party" then
				next_sync_t = math.min(next_sync_t, now_t + SYNC_MIN_DT)
			elseif raw_act == "ready_to_queue" or raw_act == "wait_party_leader" or (raw_act == "wait_in_pool" and pool_same <= 1) then
				next_sync_t = math.max(next_sync_t, now_t + SYNC_MAX_DT)
			end
		end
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
	if match.saw_in_progress and not match.logged then
		-- One final authoritative engine/HUD outcome probe right as the match ends, before
		-- entities/HUD tear down and the fast post-game disconnect fires.
		local eng_o = read_engine_outcome(true)
		local ig_out = match.in_game_outcome or eng_o or match.lobby_outcome
		-- Snapshot match telemetry and wait in Main Menu so DotaDashboard's DOTAPostGameDarkCarnival
		-- screen (and the GC lobby reply) can still be read.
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
			in_game_outcome = ig_out,
			death_stage = match.death_stage,
			death_cause = match.death_cause,
			unused_saves = match.unused_saves,
			death_log = match.death_log,
			team_auras = match.team_auras,
			hurt_dmg = match.hurt_dmg,
			tp_dmg = match.tp_dmg,
			healing = match.healing,
			kills = match.kills,
			lasthits = match.lasthits,
			deaths = match.deaths,
			real_deaths = match.real_deaths,
			assists = match.assists,
			networth = match.networth,
			teammates = match.teammates,
		}
		-- Fallback order: safe_leave -> captured engine/HUD outcome -> final boss -> was-post-game loss -> unknown
		local fb_out = shared.tg_safe_leave and "safe_leave"
			or ig_out
			or (shared.final_boss_killed and "win")
			or (match.was_post_game and "loss")
			or "unknown"
		-- The post-game UI scan only exists to fill the Telegram log: keep its cost to zero when
		-- the log is off or the bot is not configured.
		if ui.log_matches:Get() == true and get_tg_key() ~= "" and get_base_url() ~= "" then
			match.pending_post = {
				snap = snap,
				safe_leave = shared.tg_safe_leave == true,
				final_boss_killed = shared.final_boss_killed == true,
				fallback_outcome = fb_out,
				min_accept_t = os.clock() + 1.8,
				deadline = os.clock() + 12.0,
				next_scan = os.clock() + 0.55,
			}
		end
	end
	reset_match()
	was_in_game = false
	sync_fails = 0
	dash_cache = {}
	next_sync_t = 0
	if ui.party_on:Get() and ui.manage_aq:Get() then
		apply_auto_queue(false)
	end
end
return tg
end
