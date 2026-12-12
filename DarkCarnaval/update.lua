-- Dark Carnival updates panel.
-- The generic widget/logic lives in scripts/script_updater.lua; this file only
-- provides the menu group, URL and script name.
return function(env)
	local __require = env.require
	local DC_VERSION = env.version
	local PAGES = __require("assets.menu")

	-- script_updater.lua is optional: if the user deletes it, the suite must still load.
	-- There is simply no update widget and no auto-update in that case.
	local ok_up, UP = pcall(require, "script_updater")
	if not ok_up or type(UP) ~= "table" or type(UP.texts) ~= "function" or type(UP.attach) ~= "function" then
		return {}
	end

	local ok_texts, T = pcall(UP.texts)
	if not ok_texts or type(T) ~= "table" then return {} end

	local MANIFEST_URL = "https://raw.githubusercontent.com/Wintreist/dark-carnaval/main/manifest.json"

	local group = PAGES.group(PAGES.shop, "Updates")
	group:ForceLocalization(T.group)

	local ok_attach, widget = pcall(UP.attach, {
		parent = group,
		name = "DarkCarnaval",
		manifest_url = MANIFEST_URL,
		current_version = DC_VERSION,
		config = "dc_updater",
		check_every = 3600,
		start_delay = 6,
	})
	if not ok_attach or not widget then return {} end

	return {
		OnUpdateEx = function()
			if widget then widget:tick() end
		end,
	}
end
