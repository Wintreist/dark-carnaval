-- Achievements data layer (was DarkCarnaval/ach.lua, exposed as assets.ach).
-- State/persistence lives in store.lua, tracking in tracker.lua, UI scanning in dashboard.lua.
return function(env)
	local M = require("DarkCarnaval.achievements.store")(env)
	require("DarkCarnaval.achievements.tracker")(env, M)
	require("DarkCarnaval.achievements.dashboard")(env, M)
	return M
end
