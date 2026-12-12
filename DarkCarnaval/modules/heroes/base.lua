-- Base hero behavior ("class") for Dark Carnival hero modules.
--
-- General combat, autocast, movement and position holding stay in the shared combat code.
-- A hero module creates an instance with Base.new({...overrides}) and registers it with
-- fight.register_hero_behavior(). The combat code asks for the active behavior and only
-- overrides the methods that differ for that hero (kiting threshold, crowd aggression,
-- attack positioning, idle casts).
return function(env)
	local Base = {}
	Base.__index = Base

	---Create a behavior instance. `overrides` may replace any method below.
	---@param overrides table|nil
	---@return table
	function Base.new(overrides)
		local self = setmetatable({}, Base)
		for k, v in pairs(overrides or {}) do self[k] = v end
		if self.init then self:init() end
		return self
	end

	---@param hero userdata
	---@return boolean
	function Base:match(hero) return false end

	---HP below which the shared cautious/kiting movement takes over.
	---@return number
	function Base:kite_hp() return 0.64 end

	---Multiplier for how many enemies the hero is willing to stand in.
	---@return number
	function Base:engage_mult() return 1.0 end

	---Multiplier for the close-melee "too many bodies" kite trigger.
	---@return number
	function Base:kite_close_mult() return 0.78 end

	---Hero-specific attack positioning. Return true when the step took the tick.
	---@param hero userdata
	---@param units table
	---@param target table|nil
	---@return boolean
	function Base:attack_step(hero, units, target) return false end

	---Hero-specific out-of-combat step. Return true when handled.
	---@param hero userdata
	---@param t number
	---@return boolean
	function Base:idle_step(hero, t) return false end

	return Base
end
