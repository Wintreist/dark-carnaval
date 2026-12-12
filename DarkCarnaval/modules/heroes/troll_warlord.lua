-- Troll Warlord: Battle Trance makes him unkillable for its duration, so it is a
-- defensive ultimate. Never burn it at high HP — use it only when actually in danger.
return function(env)
	local __require = env.require
	local fight = __require("assets.fight")

	local troll = {}

	---@param ability userdata
	---@param ctx table FightCtx
	---@param info table
	---@param api table
	---@return boolean
	local function cast_battle_trance(ability, ctx, info, api)
		if ctx.hp >= 0.40 then return false end
		return api.cast_self(ability)
	end

	fight.register_ability_hook("troll_warlord_battle_trance", cast_battle_trance)
	return troll
end
