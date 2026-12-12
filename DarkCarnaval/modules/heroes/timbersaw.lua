-- Timbersaw: inherits the shared tank dive/aggression behavior. Hero-specific ability hooks can
-- be added here later without touching the generic combat code.
return function(env)
	local __require = env.require
	local fight = __require("assets.fight")
	local TankBase = __require("assets.tank_base")
	fight.register_hero_behavior(TankBase.new({
		match = function(self, hero)
			return (NPC.GetUnitName(hero) or ""):lower() == "npc_dota_hero_shredder"
		end,
	}))
	return {}
end
