-- Dark Carnival updates panel.
-- The generic widget/logic lives in scripts/script_updater.lua; this file only
-- provides the Dark Carnival menu group, URL and localized text.
return function(env)
	local __require = env.require
	local DC_VERSION = env.version
	local UP = require("script_updater")
	local PAGES = __require("assets.menu")

	local MANIFEST_URL = "https://raw.githubusercontent.com/Wintreist/dark-carnaval/main/manifest.json"

	local TEXT = {
		en = {
			group = "Updates",
			auto = "Auto-Update",
			auto_tip = "Checks the update manifest once an hour and updates dark_carnival.lua + script_updater.lua + DarkCarnaval/*.",
			check = "Check",
			status = "Status",
			no_manifest = "manifest_url is not set",
			checking = "checking...",
			latest = "latest version %s",
			updated = "updated to %s, reloading...",
			failed = "error: %s",
		},
		ru = {
			group = "Обновления",
			auto = "Автообновление",
			auto_tip = "Раз в час проверяет манифест и обновляет dark_carnival.lua + script_updater.lua + DarkCarnaval/*.",
			check = "Проверить",
			status = "Статус",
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

	local group = PAGES.group(PAGES.shop, "Updates")
	group:ForceLocalization(S.group)

	local function validate(target, body)
		if #body < 80 then return false, "small" end
		if not body:find("return", 1, true) then return false, "return" end
		return true
	end

	local widget = UP.attach({
		parent = group,
		manifest_url = MANIFEST_URL,
		current_version = DC_VERSION,
		config = "dc_updater",
		check_every = 3600,
		start_delay = 6,
		texts = {
			auto = S.auto,
			auto_tip = S.auto_tip,
			check = S.check,
			status = S.status,
			no_manifest = S.no_manifest,
			checking = S.checking,
			latest = S.latest,
			updated = S.updated,
			failed = S.failed,
		},
		validate = validate,
	})

	return {
		OnUpdateEx = function()
			if widget then widget:tick() end
		end,
	}
end
