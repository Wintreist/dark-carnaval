-- Generic updater for Umbrella Lua scripts.
-- No Dark Carnival specifics: the caller passes target paths, versions and URLs.
--
--   local updater = require("script_updater")
--   updater.check_for_updates(target, current_version, version_url, script_url, done[, validate])
--   updater.update_all(manifest_url, current_version, done[, validate])
--
-- Manifest JSON:
-- {
--   "version": "1.2.3",
--   "base": "https://example.com/v1.2.3/",
--   "files": [
--     {"target": "scripts/my_script.lua", "source": "my_script.lua"},
--     {"target": "scripts/MyScript/module.lua", "source": "MyScript/module.lua"}
--   ]
-- }
--
-- `target` is absolute or relative to the cheat directory.
-- `done(ok, reason, version)` is called when the operation finishes.
-- `validate(target, body)` is optional and returns `ok, reason`.

local ok_json, JSON = pcall(require, "assets.JSON")
if not ok_json then JSON = nil end

local M = {}
local NET_TIMEOUT = 12
local seq = 0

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
	if old then pcall(M.save, p .. ".backup", old) end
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

function M.fetch_text(url, prefix, cb)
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

---Single-file update.
---Reads remote_url_file_version; if its content equals current_version, does nothing.
---Otherwise downloads remote_url_new_script and replaces script_name.
function M.check_for_updates(script_name, current_version, remote_url_file_version, remote_url_new_script, done, validate)
	done = done or function() end
	local function fail(reason, code)
		pcall(done, false, tostring(reason or "error") .. (code and (":" .. tostring(code)) or ""))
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
			pcall(done, true, "updated", remote)
		end)
	end)
end

---Manifest update: main script + any number of modules.
function M.update_all(manifest_url, current_version, done, validate)
	done = done or function() end
	local function fail(reason, code)
		pcall(done, false, tostring(reason or "error") .. (code and (":" .. tostring(code)) or ""))
	end
	if not JSON then return fail("no_json") end
	M.fetch_text(manifest_url, "su_manifest", function(mbody, mcode)
		if not mbody then return fail("manifest_net", mcode) end
		local okj, doc = pcall(function() return JSON:decode(mbody) end)
		if not okj or type(doc) ~= "table" then return fail("manifest_json", mcode) end
		local version = M.trim(doc.version)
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
				M.reload_at = os.time() + 1
				pcall(done, true, "updated", version)
				return
			end
			local f = files[i]
			local target = tostring(f and f.target or "")
			local source = tostring(f and f.source or "")
			if target == "" or source == "" then return fail("manifest_entry:" .. tostring(i)) end
			M.fetch_text(base .. source, "su_file", function(body, code)
				if not body then return fail("file_net:" .. target, code) end
				if validate then
					local okv, why = validate(target, body)
					if not okv then return fail("validate:" .. target .. ":" .. tostring(why), code) end
				end
				local okw, werr = M.save_atomic(target, body)
				if not okw then return fail("write:" .. target .. ":" .. tostring(werr), code) end
				next_file()
			end)
		end
		next_file()
	end)
end

---Call from OnUpdate/OnUpdateEx: reloads the script system after a successful update.
function M.tick()
	if M.reload_at and os.time() >= M.reload_at then
		M.reload_at = nil
		pcall(Engine.ReloadScriptSystem)
	end
end

-- No-op callback: the cheat may auto-load this file from scripts/ before another
-- script requires it. It is still a normal require-able module.
function M.OnScriptsLoaded() end

-- Declared for other scripts / console (shared globals in Umbrella scripts).
check_for_updates = M.check_for_updates
script_update_all = M.update_all

return M
