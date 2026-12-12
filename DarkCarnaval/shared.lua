-- Extracted from dark_carnival.lua: assets.shared
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version
-- runtime blackboard shared between self-play and helper modules
local blackboard = {}
-- Hero modules may register extra controllers for their summons/clones (Arc Warden's
-- Tempest Double) and proactive out-of-combat casts.
blackboard.hero_unit_steps = {}
blackboard.hero_idle_steps = {}
blackboard.hero_attack_steps = {}
return blackboard
end
