-- Generic updater for Umbrella Lua scripts.
-- No Dark Carnival specifics: the caller passes menu group, version and URLs.
--
--   local updater = require("script_updater")
--   local widget = updater.attach({
--       parent = menu_group,
--       manifest_url = "https://.../manifest.json",
--       current_version = "1.2.3",
--       config = "my_script",          -- optional: last-check timestamp
--       texts = { auto=..., check=..., status=..., ... },
--   })
--   widget:tick()                      -- call from OnUpdateEx
--
-- Also available:
--   updater.check_for_updates(target, current_version, version_url, script_url, done[, validate])
--   updater.update_all(manifest_url, current_version, done[, validate])
--
-- Manifest JSON:
-- {
--   "version": "1.2.3",
--   "base": "https://raw.githubusercontent.com/OWNER/REPO/main/",
--   "repo": "OWNER/REPO",          -- optional; derived from base
--   "ref": "main",                 -- optional; derived from base
--   "directories": [
--     {"source": "DarkCarnaval", "target": "scripts/DarkCarnaval"}
--   ],
--   "files": [
--     {"target": "scripts/my_script.lua", "source": "my_script.lua"}
--   ]
-- }
--
-- `directories` are expanded with the GitHub tree API:
--   https://api.github.com/repos/OWNER/REPO/git/trees/REF?recursive=1
-- No per-file listing or tree.json is needed.

local ok_json, JSON = pcall(require, "assets.JSON")
if not ok_json then JSON = nil end

local M = {}
M.history = {}
local NET_TIMEOUT = 12
local seq = 0

local dev_widget
local function dev_on()
	if dev_widget == nil and Menu and Menu.Find then
		local ok, w = pcall(Menu.Find, "SettingsHidden", "", "", "", "Main", "Developer Mode")
		dev_widget = (ok and w) or false
	end
	if not dev_widget then return false end
	local ok, v = pcall(function() return dev_widget:Get() end)
	return ok and v and true or false
end

local function log(fmt, ...)
	if not (Log and Log.Write) then return end
	if not dev_on() then return end
	pcall(Log.Write, "[script_updater] " .. string.format(fmt, ...))
end

local function req_tag(prefix)
	seq = seq + 1
	return prefix .. "_" .. seq
end

function M.trim(s)
	return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

function M.resolve_path(path)
	path = tostring(path or "")
	if path == "" then return nil end
	if path:match("^%a:[/\\]") or path:match("^[/\\]") then return path end
	local ok, raw = pcall(function() return Engine.GetCheatDirectory() end)
	local dir = (ok and type(raw) == "string") and raw or ""
	dir = dir:gsub("[\\/]$", "")
	if dir == "" then return path end
	return dir .. "\\" .. path:gsub("/", "\\")
end

function M.read_all(path)
	local ok, f = pcall(io.open, path, "rb")
	if not ok or not f then return nil end
	local t = f:read("a") or ""
	f:close()
	return t
end

function M.save(path, body)
	local ok, f = pcall(io.open, path, "wb")
	if not ok or not f then return false end
	local w = f:write(body)
	f:close()
	return w ~= nil
end

---Write a file atomically: old file -> .backup, new content -> .tmp, then replace.
function M.save_atomic(target, body)
	local p = M.resolve_path(target)
	if not p then return false, "path" end
	local old = M.read_all(p)
	local rec = { target = p }
	if old then
		local bak = p .. ".backup"
		if not M.save(bak, old) then return false, "backup" end
		rec.backup = bak
	end
	M.history[#M.history + 1] = rec
	local tmp = p .. ".tmp"
	if not M.save(tmp, body) then return false, "write" end
	pcall(os.remove, p)
	local okr, moved = pcall(os.rename, tmp, p)
	if not okr or not moved then
		if not M.save(p, body) then
			pcall(os.remove, tmp)
			return false, "replace"
		end
		pcall(os.remove, tmp)
	end
	return true
end

---Remove .backup files recorded by save_atomic (call only after a full success).
function M.cleanup_backups()
	local n = 0
	for _, r in ipairs(M.history) do
		if r.backup then
			pcall(os.remove, r.backup)
			n = n + 1
		end
	end
	M.history = {}
	return n
end

---Restore every file written by save_atomic: old files from .backup, new files removed.
---Called automatically when an update fails. Returns the number of restored/removed files.
function M.rollback()
	local n = 0
	for i = #M.history, 1, -1 do
		local r = M.history[i]
		local target = r.target
		pcall(os.remove, target .. ".tmp")
		if r.backup then
			pcall(os.remove, target)
			local okr, moved = pcall(os.rename, r.backup, target)
			if not okr or not moved then
				local old = M.read_all(r.backup)
				if old and M.save(target, old) then
					pcall(os.remove, r.backup)
				end
			end
		else
			pcall(os.remove, target)
		end
		n = n + 1
	end
	M.history = {}
	return n
end

function M.fetch_text(url, prefix, cb)
	if type(url) ~= "string" or url == "" then cb(nil, 0, "url") return true end
	local called = false
	local function finish(body, code, err)
		if called then return end
		called = true
		cb(body, code, err)
	end
	local ok, sent = pcall(function()
		return HTTP.Request("GET", url, {
			timeout = NET_TIMEOUT,
			headers = { ["User-Agent"] = "Umbrella-script-updater" },
		}, function(res)
			local code = tonumber(res and res.code) or 0
			local body = code == 200 and type(res.response) == "string" and res.response or nil
			finish(body, code)
		end, req_tag(prefix))
	end)
	if not ok or sent == false then finish(nil, 0, "send") end
	return true
end

---Single-file update.
function M.check_for_updates(script_name, current_version, remote_url_file_version, remote_url_new_script, done, validate)
	done = done or function() end
	validate = validate or default_validate
	local function fail(reason, code)
		local msg = tostring(reason or "error") .. (code and (":" .. tostring(code)) or "")
		local n = M.rollback()
		log("failed: %s (rolled back %d files)", msg, n)
		pcall(done, false, msg)
	end
	M.fetch_text(remote_url_file_version, "su_ver", function(vbody, vcode)
		if not vbody then return fail("version_net", vcode) end
		local remote = M.trim(vbody:gsub("^\239\187\191", ""))
		if remote == "" then return fail("version_empty", vcode) end
		if remote == tostring(current_version) then
			pcall(done, true, "latest", remote)
			return
		end
		M.fetch_text(remote_url_new_script, "su_file", function(body, code)
			if not body or #body < 100 then return fail("script_net", code) end
			if validate then
				local okv, why = validate(script_name, body)
				if not okv then return fail("validate:" .. tostring(why), code) end
			end
			local ok, why = M.save_atomic(script_name, body)
			if not ok then return fail(why or "write", code) end
			M.cleanup_backups()
			pcall(done, true, "updated", remote)
		end)
	end)
end

local function decode_tree(body)
	if not JSON then return nil, "no_json" end
	local ok, doc = pcall(function() return JSON:decode(body) end)
	if not ok or type(doc) ~= "table" then return nil, "json" end
	if doc.truncated then return nil, "truncated" end
	local tree = doc.tree
	if type(tree) ~= "table" then return nil, "shape" end
	local files = {}
	for _, e in ipairs(tree) do
		if type(e) == "table" and e.type == "blob" and type(e.path) == "string" then
			files[#files + 1] = e.path
		end
	end
	return files
end

---GitHub tree API URL for `doc.repo`/`doc.ref` or parsed from `doc.base`.
local function tree_api_url(doc)
	local repo = tostring(doc.repo or "")
	local ref = tostring(doc.ref or "")
	if repo == "" or ref == "" then
		local owner, name, branch = tostring(doc.base or ""):match("^https://raw%.githubusercontent%.com/([^/]+)/([^/]+)/([^/]+)/")
		if owner then
			repo = owner .. "/" .. name
			ref = branch
		end
	end
	if repo == "" or ref == "" then return nil end
	return "https://api.github.com/repos/" .. repo .. "/git/trees/" .. ref .. "?recursive=1"
end

---Build the explicit target/source list from `files` + `directories` + tree.
local function build_plan(doc, tree_files)
	local list, seen = {}, {}
	local function add(target, source)
		if target == "" or source == "" or seen[target] then return end
		seen[target] = true
		list[#list + 1] = { target = target, source = source }
	end

	for _, f in ipairs(doc.files or {}) do
		add(tostring(f.target or ""), tostring(f.source or ""))
	end

	local dirs = doc.directories
	if type(dirs) == "table" and #dirs > 0 then
		if type(tree_files) ~= "table" then return nil, "tree" end
		for _, d in ipairs(dirs) do
			local src = tostring(d.source or ""):gsub("^/+", ""):gsub("/+$", "")
			local tgt = tostring(d.target or ""):gsub("^/+", ""):gsub("/+$", "")
			if src ~= "" and tgt ~= "" then
				local prefix = src .. "/"
				for _, path in ipairs(tree_files) do
					path = tostring(path or "")
					if path:sub(1, #prefix) == prefix then
						add(tgt .. "/" .. path:sub(#prefix + 1), path)
					end
				end
			end
		end
	end

	return list
end

---Manifest update: main script + explicit files + whole directories.
function M.update_all(manifest_url, current_version, done, validate, name, on_phase)
	done = done or function() end
	validate = validate or default_validate
	local function fail(reason, code)
		local msg = tostring(reason or "error") .. (code and (":" .. tostring(code)) or "")
		local n = M.rollback()
		log("failed: %s (rolled back %d files)", msg, n)
		pcall(done, false, msg)
	end
	if not JSON then return fail("no_json") end

	M.fetch_text(manifest_url, "su_manifest", function(mbody, mcode)
		if not mbody then return fail("manifest_net", mcode) end
		local okj, doc = pcall(function() return JSON:decode(mbody) end)
		if not okj or type(doc) ~= "table" then return fail("manifest_json", mcode) end
		local version = M.trim(doc.version)
		if version == "" then return fail("manifest_version") end
		local label = tostring(name or doc.repo or manifest_url)
		if version == tostring(current_version) then
			log("%s: latest %s", label, version)
			pcall(done, true, "latest", version)
			return
		end

		log("%s: %s -> %s", label, tostring(current_version), version)
		if on_phase then pcall(on_phase, "found", version) end
		local base = tostring(doc.base or "")
		local function start(tree_files)
			local plan, why = build_plan(doc, tree_files)
			if not plan then return fail("manifest_" .. tostring(why or "plan")) end
			if #plan == 0 then return fail("manifest_files") end

			local i = 0
			local function next_file()
				i = i + 1
				if i > #plan then
					log("%s: updated to %s, reloading", label, version)
					M.cleanup_backups()
					M.reload_at = os.time() + 1
					pcall(done, true, "updated", version)
					return
				end
				local f = plan[i]
				M.fetch_text(base .. f.source, "su_file", function(body, code)
					if not body then return fail("file_net:" .. f.target, code) end
					if validate then
						local okv, vwhy = validate(f.target, body)
						if not okv then return fail("validate:" .. f.target .. ":" .. tostring(vwhy), code) end
					end
					local okw, werr = M.save_atomic(f.target, body)
					if not okw then return fail("write:" .. f.target .. ":" .. tostring(werr), code) end
					next_file()
				end)
			end
			next_file()
		end

		local dirs = doc.directories
		if type(dirs) == "table" and #dirs > 0 then
			local tree_url = tree_api_url(doc)
			if not tree_url then return fail("tree_url") end
			M.fetch_text(tree_url, "su_tree", function(tbody, tcode)
				if not tbody then return fail("tree_net", tcode) end
				local tree_files, why = decode_tree(tbody)
				if not tree_files then return fail("tree_" .. tostring(why or "json"), tcode) end
				start(tree_files)
			end)
		else
			start(nil)
		end
	end)
end

local DEFAULT_TEXT = {
	en = {
		group = "Updates", auto = "Auto-Update", auto_tip = "Check for updates automatically",
		check = "Check", status = "Status",
		no_manifest = "manifest_url is not set", checking = "checking...",
		found = "new version %s, updating...",
		latest = "latest version %s", updated = "updated to %s, reloading...",
		failed = "error: %s",
	},
	ru = {
		group = "Обновления", auto = "Автообновление", auto_tip = "Проверять обновления автоматически",
		check = "Проверить", status = "Статус",
		no_manifest = "manifest_url не задан", checking = "проверяю...",
		found = "найдена новая версия %s, обновляюсь...",
		latest = "последняя версия %s", updated = "обновлено до %s, перезагружаю...",
		failed = "ошибка: %s",
	},
}

---Localized default texts for the update widget (same for every script).
function M.texts()
	local lang = Menu and Menu.Find and Menu.Find("SettingsHidden", "", "", "", "Main", "Language")
	local code
	if lang then
		local ok, name = pcall(function() return lang:List()[lang:Get() + 1] end)
		code = ok and name and name:match("%a+") or nil
	end
	return DEFAULT_TEXT[code] or DEFAULT_TEXT.en
end

local function default_validate(target, body)
	if #body < 80 then return false, "small" end
	if not body:find("return", 1, true) then return false, "return" end
	return true
end

-- Updates write 30+ files (with backup copies) and then reload the whole script system. Doing
-- that while a match is running — especially during the post-boss teardown — is a big stall and
-- wipes per-match state, so both the reload and the automatic check are deferred to the menu.
local function in_match()
	local ok, v = pcall(Engine.IsInGame)
	return ok and v == true
end

---Call from OnUpdate/OnUpdateEx: reloads the script system after a successful update.
function M.tick()
	if M.reload_at and os.time() >= M.reload_at then
		if in_match() then return end
		M.reload_at = nil
		pcall(Engine.ReloadScriptSystem)
	end
end

---Create a universal update widget inside `opts.parent` (a menu group).
---@param opts table
---@return table|nil widget
function M.attach(opts)
	opts = opts or {}
	local parent = opts.parent
	if not parent then return nil end

	local T = opts.texts or M.texts()
	local config = opts.config
	local check_every = tonumber(opts.check_every) or 3600
	local start_delay = tonumber(opts.start_delay) or 6

	local id_auto = opts.id_auto or "Auto-Update"
	local id_status = opts.id_status or "Status"
	local id_check = opts.id_check or "Check"

	local ui = {}
	ui.auto = parent:Find(id_auto) or parent:Switch(id_auto, opts.auto_default ~= false, opts.icon_auto or "\u{f033}")
	if T.auto then pcall(function() ui.auto:ForceLocalization(T.auto) end) end
	if T.auto_tip then pcall(function() ui.auto:ToolTip(T.auto_tip) end) end
	ui.status = parent:Find(id_status) or parent:Label(T.status or id_status)
	if T.status then pcall(function() ui.status:ForceLocalization(T.status) end) end
	ui.button = parent:Find(id_check) or parent:Button(id_check, function() end)
	if ui.button.Icon then pcall(function() ui.button:Icon(opts.icon_check or "\u{e064}") end) end
	if T.check then pcall(function() ui.button:ForceLocalization(T.check) end) end

	local widget = { ui = ui }
	local next_check = os.time() + start_delay
	local shown_text

	local function set_status(text)
		if text and text ~= shown_text then
			shown_text = text
			pcall(function() ui.status:ForceLocalization(text) end)
		end
	end

	function widget:check()
		if not opts.manifest_url or opts.manifest_url == "" then
			set_status(T.no_manifest or "manifest_url is not set")
			return
		end
		set_status(T.checking or "checking...")
		M.update_all(opts.manifest_url, opts.current_version, function(ok, reason, version)
			if ok then
				if reason == "latest" then
					set_status(string.format(T.latest or "latest version %s", tostring(version)))
				else
					set_status(string.format(T.updated or "updated to %s, reloading...", tostring(version)))
				end
				if config then pcall(Config.WriteInt, config, "upd_checked", os.time()) end
			else
				set_status(string.format(T.failed or "error: %s", tostring(reason)))
			end
			if opts.on_status then pcall(opts.on_status, ok, reason, version) end
		end, opts.validate, opts.name, function(phase, version)
			if phase == "found" then
				set_status(string.format(T.found or "new version %s, updating...", tostring(version)))
			end
		end)
	end

	function widget:tick()
		M.tick()
		if in_match() then return end
		if ui.auto.Get and not ui.auto:Get() then return end
		local t = os.time()
		if t < next_check then return end
		next_check = t + 300
		if config and Config and Config.ReadInt then
			if t - Config.ReadInt(config, "upd_checked", 0) < check_every then return end
		end
		self:check()
	end

	ui.button:SetCallback(function() widget:check() end)
	return widget
end

-- No-op callback: the cheat may auto-load this file from scripts/ before another
-- script requires it. It is still a normal require-able module.
function M.OnScriptsLoaded() end

-- Declared for other scripts / console (shared globals in Umbrella scripts).
check_for_updates = M.check_for_updates
script_update_all = M.update_all

return M
