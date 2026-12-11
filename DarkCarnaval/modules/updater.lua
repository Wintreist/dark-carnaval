-- Updates panel for the modular Dark Carnival build.
-- Uses the generic DarkCarnaval/script_updater module and a remote manifest.
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version

	local UP = require("DarkCarnaval.script_updater")
	local PAGES = __require("assets.dc_menu")
	local CONFIG = "dc_updater"
	local CHECK_EVERY = 3600
	local CHECK_ON_START_DELAY = 6

	local TEXT = {
		en = {
			group = "Updates", auto = "Auto-Update",
			auto_tip = "Checks the update manifest once an hour and updates dark_carnival.lua + DarkCarnaval/*.",
			check = "Check", status = "Status",
			no_manifest = "manifest_url is not set",
			checking = "checking...",
			latest = "latest version %s",
			updated = "updated to %s, reloading...",
			failed = "error: %s",
		},
		ru = {
			group = "Обновления", auto = "Автообновление",
			auto_tip = "Раз в час проверяет манифест и обновляет dark_carnival.lua + DarkCarnaval/*.",
			check = "Проверить", status = "Статус",
			no_manifest = "manifest_url не задан",
			checking = "проверяю...",
			latest = "последняя версия %s",
			updated = "обновлено до %s, перезагружаю...",
			failed = "ошибка: %s",
		},
	}

	local language_setting = Menu.Find("SettingsHidden", "", "", "", "Main", "Language")
	local language_name = language_setting and language_setting:List()[language_setting:Get() + 1]
	local language_code = language_name and language_name:match("%a+")
	local S = TEXT[language_code] or TEXT.en

	local function group(name, title)
		local g = PAGES.group(PAGES.shop, name)
		g:ForceLocalization(title)
		return g
	end

	local upd_group = group("Updates", S.group)
	local ui = {}
	ui.auto = upd_group:Find("Auto-Update") or upd_group:Switch("Auto-Update", true, "\u{f033}")
	ui.auto:ForceLocalization(S.auto)
	ui.auto:ToolTip(S.auto_tip)
	ui.status = upd_group:Find("Status") or upd_group:Label(S.status)
	pcall(function() ui.status:ForceLocalization(S.status) end)
	ui.button = upd_group:Find("Check") or upd_group:Button("Check", function() end)
	ui.button:Icon("\u{e064}")
	ui.button:ForceLocalization(S.check)

	local function status(text)
		pcall(function() ui.status:ForceLocalization(text) end)
	end

	local function validate(target, body)
		if #body < 80 then return false, "small" end
		if not body:find("return", 1, true) then return false, "return" end
		return true
	end

	local function check()
		local url = Config.ReadString(CONFIG, "manifest_url", "")
		if url == "" then
			status(S.no_manifest)
			return
		end
		status(S.checking)
		UP.update_all(url, DC_VERSION, function(ok, reason, version)
			if ok then
				if reason == "latest" then
					status(string.format(S.latest, tostring(version)))
				else
					status(string.format(S.updated, tostring(version)))
				end
				pcall(Config.WriteInt, CONFIG, "upd_checked", os.time())
			else
				status(string.format(S.failed, tostring(reason)))
			end
		end, validate)
	end

	ui.button:SetCallback(function() check() end)

	local updater = {}
	local next_check = os.time() + CHECK_ON_START_DELAY

	function updater.OnUpdateEx()
		UP.tick()
		if not ui.auto:Get() then return end
		local t = os.time()
		if t < next_check then return end
		next_check = t + 300
		if t - Config.ReadInt(CONFIG, "upd_checked", 0) < CHECK_EVERY then return end
		if Config.ReadString(CONFIG, "manifest_url", "") ~= "" then
			check()
		end
	end

	return updater
end
