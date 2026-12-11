-- Dark Carnival updates panel.
-- The generic widget/logic lives in scripts/script_updater.lua; this file only
-- provides the menu group, URL and script name.
return function(env)
	local __require = env.require
	local DC_VERSION = env.version
	local UP = require("script_updater")
	local PAGES = __require("assets.menu")

	local MANIFEST_URL = "https://raw.githubusercontent.com/Wintreist/dark-carnaval/main/manifest.json"

	local T = UP.texts()
	local group = PAGES.group(PAGES.shop, "Updates")
	group:ForceLocalization(T.group)

	local widget = UP.attach({
		parent = group,
		name = "DarkCarnaval",
		manifest_url = MANIFEST_URL,
		current_version = DC_VERSION,
		config = "dc_updater",
		check_every = 3600,
		start_delay = 6,
	})

	return {
		OnUpdateEx = function()
			if widget then widget:tick() end
		end,
	}
end
