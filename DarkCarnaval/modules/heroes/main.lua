-- Hero module registry. Every hero-specific behaviour lives in this directory; the root
-- main.lua only loads this one module instead of listing each hero itself.
-- Add a new hero here (file must return a factory: function(env) ... return module end).
local HERO_ORDER = {
	"sniper",
	"arc_warden",
	"troll_warlord",
	"venomancer",
	"dark_seer",
	"crystal_maiden",
	"kunkka",
	"axe",
	"legion_commander",
	"timbersaw",
	"mars",
}

return function(env)
	local list = {}
	for _, name in ipairs(HERO_ORDER) do
		local factory = require("DarkCarnaval.modules.heroes." .. name)
		if type(factory) == "function" then
			list[#list + 1] = {name = name, module = factory(env)}
		end
	end
	return list
end
