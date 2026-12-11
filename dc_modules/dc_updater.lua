-- Extracted from dark_carnival.lua: assets.dc_updater
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version
-- Auto-update, mirroring the Build Brain updater: check GitHub on start and every hour,
-- download the new script from the matching tag, swap the file on disk, reload the scripts.
-- Layout to push to the repo (see the Dark Carnival update instructions):
--   branch main:  dark_carnival/latest.txt          -> "2.4.0"
--   tag dark-carnival-v2.4.0:  dark_carnival/dark_carnival.lua
-- The repo is intentionally EMPTY until the maintainer links his: the updater is inert then.
local U = {}
local VERSION = DC_VERSION
local ok_json, JSON = pcall(__require, "assets.JSON")
if not ok_json then JSON = nil end
local CONFIG = "dc_updater"
local SCRIPT_NAMES = {"dark_carnivalv2.4.lua", "dark_carnivalv2.3.lua", "dark_carnival.lua"}
local REPO = "vovchikscripts/dark-carnival-update"
local FILE = "dark_carnival/dark_carnival.lua"
local LATEST = "latest.txt"
local TAG = "dark-carnival-v"
-- raw + jsdelivr CDNs, same fallback chain as dc_stats
local MIRROR_TPL = {
	"https://raw.githubusercontent.com/%s/%s/%s",
	"https://gcore.jsdelivr.net/gh/%s@%s/%s",
	"https://fastly.jsdelivr.net/gh/%s@%s/%s",
	"https://cdn.jsdelivr.net/gh/%s@%s/%s",
}
local CHECK_ON_START_DELAY = 6
local CHECK_EVERY = 3600
local BUMP_BETWEEN = 30
local NET_TIMEOUT = 12
local BODY_MIN = 150000
local ulog = function(fmt, ...) if Log and Log.Write then Log.Write("[DarkCarnival updater] " .. string.format(fmt, ...)) end end

local ru = false
do
	local ls = Menu.Find("SettingsHidden", "", "", "", "Main", "Language")
	local nm = ls and ls:List() and ls:List()[ls:Get() + 1]
	ru = nm and nm:match("%a+") == "ru"
end

local LT = ru and {
	idle = "проверяю GitHub раз в час",
	checking = "проверяю...",
	latest = "у тебя последняя версия · %s",
	available = "доступна версия %s",
	loading = "скачиваю %s...",
	done = "обновлено до %s, перезагрузи скрипты",
	err_net = "GitHub не ответил. Проверь сеть / включи VPN, либо положи файл в скрипты вручную",
	err_file = "файл пришёл битым, попробуй позже",
	err_write = "не могу записать файл скрипта",
	err_path = "скрипт не найден, скачай вручную",
	unset = "репозиторий не настроен",
	check = "Проверить", install = "Обновить", reload = "Перезагрузить",
	github_ok = "обновление до %s установлено",
} or {
	idle = "checks GitHub every hour",
	checking = "checking...",
	latest = "you have the latest version · %s",
	available = "version %s is available",
	loading = "downloading %s...",
	done = "updated to %s, reload scripts",
	err_net = "GitHub did not answer. Check the network / use a VPN, or drop the file in scripts manually",
	err_file = "file came broken, try later",
	err_write = "cannot write the script file",
	err_path = "script file not found, download it manually",
	unset = "repository not configured",
	check = "Check", install = "Update", reload = "Reload scripts",
	github_ok = "update to %s installed",
}

-- accepts "2.5" and "2.5.0": the repo once published a two-part latest.txt, and the strict
-- three-part pattern silently zeroed it (the updater went quiet = "GitHub did not answer")
local function vnum(v)
	local s = tostring(v or "")
	local a, b, c = s:match("^(%d+)%.(%d+)%.(%d+)$")
	if not a then
		a, b = s:match("^(%d+)%.(%d+)$")
		c = "0"
	end
	if not a then return 0 end
	return tonumber(a) * 1000000 + tonumber(b) * 1000 + (tonumber(c) or 0)
end

local function mirrors()
	local list = {}
	if REPO == "" then return list end
	for _, tpl in ipairs(MIRROR_TPL) do list[#list + 1] = tpl:format(REPO, "%s", "%s") end
	return list
end

-- one shot per mirror, starting from the last one that worked (persisted in Config)
local function mirror_get(ref, file, check, done)
	local list = mirrors()
	if #list == 0 then done(nil) return end
	local start = Config.ReadInt(CONFIG, "mirror", 1)
	if not list[start] then start = 1 end
	local tried = {}
	local function attempt(k)
		local idx = ((start - 1 + k) % #list) + 1
		if tried[idx] then done(nil) return end
		tried[idx] = true
		local sent = HTTP.Request("GET", string.format(list[idx], ref, file), {timeout = NET_TIMEOUT}, function(res)
			local body = tonumber(res and res.code) == 200 and type(res.response) == "string" and res.response or nil
			if not body or not check(body) then
				if k + 1 < #list then attempt(k + 1) else done(nil) end
				return
			end
			Config.WriteInt(CONFIG, "mirror", idx)
			done(body)
		end, "dc_updater")
		if sent == false then
			if k + 1 < #list then attempt(k + 1) else done(nil) end
		end
	end
	attempt(0)
end

local function file_path()
	if U.path then return U.path or nil end
	local list = {}
	local ok_i, info = pcall(function()
		if type(debug) ~= "table" or not debug.getinfo then return nil end
		local ok, inf = pcall(debug.getinfo, 1, "S")
		if not ok or type(inf) ~= "table" then return nil end
		return inf.source
	end)
	if ok_i and type(info) == "string" then
		local s = info:match("^@%s*(.+%.lua)%s*$")
		if s then list[#list + 1] = s end
	end
	local ok_dir, raw_dir = pcall(function()
		return (Engine and Engine.GetCheatDirectory and Engine.GetCheatDirectory()) or ""
	end)
	local dir = (ok_dir and type(raw_dir) == "string") and raw_dir or ""
	dir = dir:gsub("[\\/]$", "")
	if dir ~= "" then
		for _, n in ipairs(SCRIPT_NAMES) do
			list[#list + 1] = dir .. "\\scripts\\" .. n
			list[#list + 1] = dir .. "/scripts/" .. n
		end
	end
	list[#list + 1] = "scripts/dark_carnival.lua"
	list[#list + 1] = "dark_carnival.lua"
	U.path = false
	for _, p in ipairs(list) do
		local ok_f, f = pcall(io.open, p, "rb")
		if ok_f and f then
			f:close()
			U.path = p
			break
		end
	end
	return U.path or nil
end

local function save(path, body)
	local ok, f = pcall(io.open, path, "wb")
	if not ok or not f then return false end
	local w = f:write(body)
	f:close()
	return w ~= nil
end

local function read_all(path)
	local ok, f = pcall(io.open, path, "rb")
	if not ok or not f then return nil end
	local t = f:read("a") or ""
	f:close()
	return t
end

local function valid_body(body, want)
	if #body < BODY_MIN then return false end
	if body:match('DC_VERSION%s*=%s*"([%d%.]+)"') ~= want then return false end
	if not body:match("return suite%s*$") then return false end
	return true
end

U.state, U.err, U.latest = "idle", nil, nil
U.path, U.next_check, U.loaded, U.first, U.reload_at = nil, 0, false, true, nil
U.ui = nil

function U.auto_on()
	if U.ui and U.ui.auto and U.ui.auto.Get then
		local ok, v = pcall(U.ui.auto.Get, U.ui.auto)
		if ok and v ~= nil then return v and true or false end
	end
	return true
end

-- Version probe: latest.txt lives on a BRANCH ref, and jsdelivr edge nodes can serve a stale
-- (older but VALID) copy for hours after a publish (observed: gcore/cdn kept serving "2.4.3" while
-- main already said "2.5.1"). A plain first-success chain then reports "you have the latest version"
-- forever. Fix: query EVERY mirror and keep the HIGHEST valid version (a stale mirror can only
-- under-report). The heavy script download stays on the immutable tag + first-success chain.
function U.check(manual)
	if U.state == "checking" or U.state == "loading" or U.state == "done" then return end

	-- Modular build: if manifest_url is configured, update the main script and all modules.
	local manifest = Config.ReadString(CONFIG, "manifest_url", "")
	if manifest ~= "" then
		U.state, U.err = "checking", nil
		U.render()
		U.update_all(manifest, VERSION, function(ok, reason, version)
			if ok then
				U.latest = version
				U.state = (reason == "latest") and "latest" or "done"
			else
				U.state, U.err = "error", "err_net"
			end
			U.render()
		end)
		return
	end

	if REPO == "" then U.state, U.err = "error", "unset"; U.render() return end
	U.state, U.err = "checking", nil
	U.err_codes = nil
	U.fail_codes = {}
	U.render()
	local list = mirrors()
	if #list == 0 then U.state, U.err = manual and "error" or "idle", "err_net"; U.render() return end

	-- Sequential probe of EVERY mirror instead of four parallel requests on one "dc_updater" tag:
	-- the parallel design depended on ALL FOUR callbacks firing, but Umbrella's HTTP layer dispatches
	-- same-tag callbacks to the latest registration, so responses were swallowed and the check never
	-- completed (or only fell through the os.clock deadline with best = nil) = "GitHub не ответил"
	-- on every single poll. The dc-build-brain stats loader uses the sequential same-tag chain and
	-- demonstrably works — mirror it. Highest valid version wins (stale edges under-report, fine).
	local best, finalized = nil, false
	local idx = 0

	local function finish()
		if finalized then return end
		finalized = true
		U.check_deadline = nil
		U.check_finish = nil
		if Log and Log.Write and U.fail_codes and #U.fail_codes > 0 then
			Log.Write("[Updater] mirrors: " .. table.concat(U.fail_codes, ",") .. (best and (" | best=" .. best) or " | ALL FAILED"))
		end
		local want = best
		if not want then
			-- No mirror answered (edge failures / filtered or DPI-throttled network). If a previous check
			-- had already spotted a newer build, install it instead of showing a dead-end error;
			-- auto-polls stay silent otherwise (no fake error toast every hour).
			local cached = ""
			if Config and Config.ReadString then cached = Config.ReadString(CONFIG, "upd_latest", "") or "" end
			if vnum(cached) > vnum(VERSION) then
				pcall(Config.WriteInt, CONFIG, "upd_fail", 0)
				U.latest, U.state = cached, "available"
				U.render()
				if U.auto_on() then U.install() end
				return
			end
			-- Backoff: after consecutive dead-network checks, auto-polls wait 10/20/30 minutes
			-- instead of hammering a broken route every BUMP_BETWEEN seconds.
			local fails = 0
			if Config and Config.ReadInt then fails = Config.ReadInt(CONFIG, "upd_fail", 0) or 0 end
			fails = fails + 1
			pcall(Config.WriteInt, CONFIG, "upd_fail", fails)
			U.next_check = os.time() + math.min(600 * fails, 1800)
			if manual then
				U.err_codes = table.concat(U.fail_codes or {}, ",")
				U.state, U.err = "error", "err_net"
			else
				U.state, U.err = "idle", nil
			end
			U.render()
			return
		end
		pcall(Config.WriteInt, CONFIG, "upd_fail", 0)
		pcall(Config.WriteInt, CONFIG, "upd_checked", os.time())
		pcall(Config.WriteString, CONFIG, "upd_latest", want)
		pcall(Config.WriteInt, CONFIG, "upd_mirror", U.win_mirror or 1)
		U.latest = want
		if vnum(want) <= vnum(VERSION) then
			U.state = "latest"
			U.render()
			return
		end
		U.state = "available"
		U.render()
		if U.auto_on() then U.install() end
	end

	local function next_attempt()
		idx = idx + 1
		if idx > #list then finish() return end
		local cur = idx
		local url = string.format(list[cur], "main", LATEST)
		local sent
		local ok = pcall(function()
			sent = HTTP.Request("GET", url, {timeout = NET_TIMEOUT}, function(res)
				local code = tonumber(res and res.code) or 0
				local body = code == 200 and type(res.response) == "string" and res.response:gsub("^\239\187\191", "") or nil
				local want = body and (body:match("^%s*(%d+%.%d+%.%d+)%s*$") or body:match("^%s*(%d+%.%d+)%s*$"))
				if want then
					if not best or vnum(want) > vnum(best) then
						best = want
						U.win_mirror = cur
					end
				else
					U.fail_codes[#U.fail_codes + 1] = string.format("%d:%s", cur, tostring(code))
				end
				next_attempt()
			end, "dc_updater_check")
		end)
		if not ok or sent == false then
			U.fail_codes[#U.fail_codes + 1] = string.format("%d:send", cur)
			next_attempt()
		end
	end

	next_attempt()
	-- the deadline only needs to cover the full sequential chain (NET_TIMEOUT per mirror + slack)
	U.check_deadline = os.clock() + NET_TIMEOUT * #list + 10
	U.check_finish = finish
end
function U.install()
	local want = U.latest
	if not want or vnum(want) <= vnum(VERSION) then return end
	if U.state == "loading" or U.state == "done" then return end
	local path = file_path()
	if not path then
		U.state, U.err = "error", "err_path"
		U.render()
		return
	end
	U.state, U.err = "loading", nil
	U.render()
	mirror_get(TAG .. want, FILE, function(body) return valid_body(body, want) end, function(body)
		if not body then
			U.state, U.err = "error", "err_file"
			U.render()
			return
		end
		local old = read_all(path)
		if old then pcall(save, path .. ".backup", old) end
		local tmp = path .. ".tmp"
		if not save(tmp, body) then
			U.state, U.err = "error", "err_write"
			U.render()
			return
		end
		pcall(os.remove, path)
		local okr, moved = pcall(os.rename, tmp, path)
		if not okr or not moved then
			if not save(path, body) then
				pcall(os.remove, tmp)
				U.state, U.err = "error", "err_write"
				U.render()
				return
			end
			pcall(os.remove, tmp)
		end
		U.state = "done"
		ulog(LT.github_ok, want)
		U.render()
	end)
end

function U.action()
	local st = U.state
	if st == "checking" or st == "loading" then return nil end
	if st == "done" then return "reload" end
	if U.latest and vnum(U.latest) > vnum(VERSION) and U.err ~= "err_path" then return "install" end
	return "check"
end

function U.act(kind)
	if kind == "check" then U.check(true)
	elseif kind == "install" then U.install()
	elseif kind == "reload" then U.reload_at = os.time() + 1 end
end

local clock0 = os.time()

function U.tick()
	if U.reload_at and os.time() >= U.reload_at then
		U.reload_at = nil
		pcall(Engine.ReloadScriptSystem)
		return
	end
	if U.state == "checking" and U.check_deadline and os.clock() > U.check_deadline then
		if U.check_finish then U.check_finish() end
	end
	local t = os.time()
	if t < clock0 + CHECK_ON_START_DELAY or t < (U.next_check or 0) then return end
	U.next_check = t + BUMP_BETWEEN
	if not U.loaded then
		U.loaded = true
		local v = Config.ReadString(CONFIG, "upd_latest", "")
		if vnum(v) > vnum(VERSION) then
			U.latest, U.state = v, "available"
			U.render()
			if U.auto_on() then U.install() end
		end
	end
	if not U.first and os.time() - Config.ReadInt(CONFIG, "upd_checked", 0) < CHECK_EVERY then return end
	U.first = false
	U.check(false)
end

function U.render()
	if not U.ui then return end
	local st, err = U.state, U.err
	local text, btn
	if st == "error" then
		text = LT[err or "err_net"]
		if U.err_codes and U.err_codes ~= "" then text = text .. ((ru and " · коды: " or " · codes: ") .. U.err_codes) end
		if U.latest then text = text .. ((ru and " · доступна " or " · available ") .. U.latest) end
		btn = LT.check
	elseif st == "available" or st == "loading" or st == "done" then
		text = string.format(LT[st], U.latest or "?")
		btn = st == "available" and LT.install or (st == "done" and LT.reload or nil)
	elseif st == "latest" then
		text, btn = string.format(LT.latest, VERSION), LT.check
	elseif st == "idle" and REPO == "" then
		text, btn = LT.unset, LT.check
	elseif st == "checking" then
		text, btn = LT.checking, nil
	else
		text, btn = LT[st] or LT.idle, LT.check
	end
	if U.ui.status and text ~= U.ui.shown_text then
		U.ui.shown_text = text
		pcall(U.ui.status.ForceLocalization, U.ui.status, text)
	end
	if U.ui.button and btn and btn ~= U.ui.shown_btn then
		U.ui.shown_btn = btn
		pcall(U.ui.button.ForceLocalization, U.ui.button, btn)
	end
end

--#region Generic updater (single file + manifest)
local req_seq = 0
local function req_tag(prefix)
	req_seq = req_seq + 1
	return prefix .. "_" .. req_seq
end

local function trim_text(s)
	return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function resolve_path(path)
	path = tostring(path or "")
	if path == "" then return nil end
	if path:match("^%a:[/\\]") or path:match("^[/\\]") then return path end
	local ok, raw = pcall(function() return Engine.GetCheatDirectory() end)
	local dir = (ok and type(raw) == "string") and raw or ""
	dir = dir:gsub("[\\/]$", "")
	if dir == "" then return path end
	return dir .. "\\" .. path:gsub("/", "\\")
end

local function fetch_text(url, prefix, cb)
	if type(url) ~= "string" or url == "" then cb(nil, 0, "url") return true end
	local called = false
	local function finish(body, code, err)
		if called then return end
		called = true
		cb(body, code, err)
	end
	local ok, sent = pcall(function()
		return HTTP.Request("GET", url, {timeout = NET_TIMEOUT}, function(res)
			local code = tonumber(res and res.code) or 0
			local body = code == 200 and type(res.response) == "string" and res.response or nil
			finish(body, code)
		end, req_tag(prefix))
	end)
	if not ok or sent == false then finish(nil, 0, "send") end
	return true
end

local function save_atomic(path, body)
	local p = resolve_path(path)
	if not p then return false, "path" end
	local old = read_all(p)
	if old then pcall(save, p .. ".backup", old) end
	local tmp = p .. ".tmp"
	if not save(tmp, body) then return false, "write" end
	pcall(os.remove, p)
	local okr, moved = pcall(os.rename, tmp, p)
	if not okr or not moved then
		if not save(p, body) then
			pcall(os.remove, tmp)
			return false, "replace"
		end
		pcall(os.remove, tmp)
	end
	return true
end

---Download one file if the remote version file differs from current_version.
---@param script_name string target path (absolute or relative to the cheat dir)
---@param current_version string
---@param remote_url_file_version string URL whose body is the version string
---@param remote_url_new_script string URL of the new file
---@param done fun(ok:boolean, reason:string, version:string|nil)|nil
function U.check_for_updates(script_name, current_version, remote_url_file_version, remote_url_new_script, done)
	done = done or function() end
	local function fail(reason, code)
		pcall(done, false, tostring(reason or "error") .. (code and (":" .. tostring(code)) or ""))
	end
	fetch_text(remote_url_file_version, "dc_cfu_ver", function(vbody, vcode)
		if not vbody then return fail("version_net", vcode) end
		local remote = trim_text(vbody:gsub("^\239\187\191", ""))
		if remote == "" then return fail("version_empty", vcode) end
		if remote == tostring(current_version) then
			pcall(done, true, "latest", remote)
			return
		end
		fetch_text(remote_url_new_script, "dc_cfu_file", function(body, code)
			if not body or #body < 200 then return fail("script_net", code) end
			local ok, why = save_atomic(script_name, body)
			if not ok then return fail(why or "write", code) end
			pcall(done, true, "updated", remote)
		end)
	end)
end

local function valid_download(target, body)
	if #body < 200 then return false, "small" end
	local is_main = target:find("dark_carnival.lua", 1, true) ~= nil
		and not target:find("dc_modules", 1, true)
	if is_main then
		if not body:match("DC_VERSION%s*=%s*\"") then return false, "version" end
		if not body:match("return suite%s*$") then return false, "suite" end
	else
		if not body:find("return function", 1, true) then return false, "factory" end
	end
	return true
end

---Update the main script and every module listed in a JSON manifest.
---Manifest: { version = "2.5.6", base = "https://.../dark-carnival-v2.5.6/",
---            files = { { target = "scripts/dark_carnival.lua", source = "dark_carnival.lua" }, ... } }
---@param manifest_url string
---@param current_version string
---@param done fun(ok:boolean, reason:string, version:string|nil)|nil
function U.update_all(manifest_url, current_version, done)
	done = done or function() end
	local function fail(reason, code)
		pcall(done, false, tostring(reason or "error") .. (code and (":" .. tostring(code)) or ""))
	end
	if not JSON then return fail("no_json") end
	fetch_text(manifest_url, "dc_ua_manifest", function(mbody, mcode)
		if not mbody then return fail("manifest_net", mcode) end
		local okj, doc = pcall(function() return JSON:decode(mbody) end)
		if not okj or type(doc) ~= "table" then return fail("manifest_json", mcode) end
		local version = trim_text(doc.version)
		if version == "" then return fail("manifest_version") end
		if version == tostring(current_version) then
			pcall(done, true, "latest", version)
			return
		end
		local base = tostring(doc.base or "")
		local files = doc.files
		if type(files) ~= "table" or #files == 0 then return fail("manifest_files") end
		local i = 0
		local function next_file()
			i = i + 1
			if i > #files then
				U.reload_at = os.time() + 1
				pcall(done, true, "updated", version)
				return
			end
			local f = files[i]
			local target = tostring(f and f.target or "")
			local source = tostring(f and f.source or "")
			if target == "" or source == "" then return fail("manifest_entry:" .. tostring(i)) end
			fetch_text(base .. source, "dc_ua_file", function(body, code)
				if not body then return fail("file_net:" .. target, code) end
				local okv, why = valid_download(target, body)
				if not okv then return fail("file_bad:" .. target .. ":" .. tostring(why), code) end
				local okw, werr = save_atomic(target, body)
				if not okw then return fail("write:" .. target .. ":" .. tostring(werr), code) end
				next_file()
			end)
		end
		next_file()
	end)
end

-- Declared for other scripts / the console. The account/version is the caller's.
check_for_updates = U.check_for_updates
dc_update_all = U.update_all
U.VERSION = VERSION
--#endregion

return U
end
