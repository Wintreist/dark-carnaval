-- Extracted from dark_carnival.lua: module sniper
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version
-- Sniper: Assassinate finishes captains one shot can kill. Each captain it kills gives +3 agility,
-- +50 Assassinate damage and 5% shorter aim (up to 50%), for the rest of the run.
local sniper = {}

local shared = __require("assets.shared")
local fight = __require("assets.fight")

--#region Text
local TEXT = {
	en = {
		enable = "Kill-Steal Captains",
		enable_tip = "Auto-casts Assassinate on captains in range when it secures the kill (+3 agi stack).",
		settings = "Assassinate Settings",
		only_aug = "Only With Training Scope Souvenir",
		only_aug_tip = "Default: stay off unless the Training Scope souvenir (Assassinate upgrade) is owned.\nTurn this off to always kill-steal captains.",
	},
	ru = {
		enable = "Добивать капитанов",
		enable_tip = "Сам даёт Assassinate в капитана, когда хватает урона (+3 ловкости за стак).",
		settings = "Настройки Assassinate",
		only_aug = "Только с сувениром Training Scope",
		only_aug_tip = "По умолчанию: добивать только если куплен сувенир Training Scope (усиление Assassinate).\nВыключите, чтобы добивать капитанов всегда.",
	},
}

local language_setting = Menu.Find("SettingsHidden", "", "", "", "Main", "Language")
local language_name = language_setting and language_setting:List()[language_setting:Get() + 1]
local S = TEXT[language_name and language_name:match("%a+")] or TEXT.en
--#endregion

--#region Menu
-- The old standalone "Sniper" tab is gone: both switches live in the gear of
-- "Bot -> Behavior -> Cast Spells", next to the other combat options.
local ui = {enable = {Get = function() return false end}, only_aug = {Get = function() return true end}}
local sp_ui = shared.selfplay_ui
local fight_w = sp_ui and sp_ui.fight
if fight_w then
	local gear = fight_w:Gear(S.settings, "\u{f013}", true)
	ui.enable = gear:Find("Assassinate Captains") or gear:Switch("Assassinate Captains", true, "\u{f05b}")
	ui.enable:ForceLocalization(S.enable)
	ui.enable:ToolTip(S.enable_tip)
	ui.only_aug = gear:Find("Only With Training Scope Souvenir") or gear:Switch("Only With Training Scope Souvenir", true, "\u{f0eb}")
	ui.only_aug:ForceLocalization(S.only_aug)
	ui.only_aug:ToolTip(S.only_aug_tip)
end
--#endregion

local TAG = "dc_sniper"
local ELITE = "modifier_dark_carnival_elite_"
local next_check, last_cast = 0, -10
local aug_ok, aug_checked_at = false, -10
local ASSASSINATE_RELIC = "item_dark_carnival_relic_training_scope"

local function has_assassinate_relic(hero, t)
	if t - aug_checked_at >= 1.5 then
		aug_checked_at = t
		aug_ok = fight.has_relic and fight.has_relic(hero, ASSASSINATE_RELIC) or false
	end
	return aug_ok
end

-- captains count as heroes for the game; bosses do too, so they're left out by name
---@return boolean captain
---@return number scale share of the damage that lands
local function worth(npc)
	local name = NPC.GetUnitName(npc)
	if not NPC.IsConsideredHero(npc) or name:find("boss", 1, true) or name:find("automaton", 1, true) or name:find("roshan", 1, true) then return false, 1 end
	local scale = 1
	-- a captain can be elite too: shell reflects target spells while it's up, bulwark takes most of a hit from the front
	for _, m in ipairs(NPC.GetModifiers(npc) or {}) do
		local mod = Modifier.GetName(m)
		if mod:sub(1, #ELITE) == ELITE then
			if mod:find("counterspell", 1, true) then return false, 0 end
			if mod:find("bulwark", 1, true) then scale = 0.25 end
		end
	end
	return true, scale
end

local function find_relic(hero)
	for slot = 0, 15 do
		local ok, it = pcall(NPC.GetItemByIndex, hero, slot)
		if ok and it and (Ability.GetName(it) or ""):lower() == ASSASSINATE_RELIC then return it end
	end
	-- Relics may live in the souvenir bag / hidden ability list instead of a real slot.
	local ok_a, abilities = pcall(Abilities.GetAll)
	if ok_a and type(abilities) == "table" then
		for _, ab in ipairs(abilities) do
			if (Ability.GetName(ab) or ""):lower() == ASSASSINATE_RELIC then return ab end
		end
	end
end

-- Training Scope keeps PERMANENT stacks on the hero (not the per-stage kill counter):
-- +agility (already inside true damage) and +captain_damage_gain Assassinate damage.
-- The game caps how many captains count per stage (5), so the applied stack count is
-- exactly the bonus the hero actually has.
local relic_bonus_cache = {at = -10, gain = 0, stacks = 0}

---@return number bonus_damage, number gain, number stacks
local function relic_damage_bonus(hero, t)
	if t - relic_bonus_cache.at < 1.0 then
		return relic_bonus_cache.gain * relic_bonus_cache.stacks,
			relic_bonus_cache.gain, relic_bonus_cache.stacks
	end
	local relic = find_relic(hero)
	if not relic then
		relic_bonus_cache.at, relic_bonus_cache.gain, relic_bonus_cache.stacks = t, 0, 0
		return 0, 0, 0
	end
	local gain = 30
	local ok_g, v = pcall(Ability.GetLevelSpecialValueFor, relic, "captain_damage_gain")
	if ok_g and type(v) == "number" and v > 0 then gain = v end
	local stacks = 0
	local mod = NPC.GetModifier(hero, "modifier_item_dark_carnival_relic_training_scope")
	if mod then
		local ok_s, n = pcall(Modifier.GetStackCount, mod)
		if ok_s and type(n) == "number" and n > stacks then stacks = n end
		for _, fld in ipairs({"m_iStacks", "m_nStackCount", "m_iStackCount", "m_nStacks", "m_iStacksApplied"}) do
			local ok_f, fv = pcall(Modifier.GetField, mod, fld, false)
			if ok_f and type(fv) == "number" and fv > stacks then stacks = fv end
		end
	end
	-- Some builds keep the permanent stacks as item charges.
	local ok_c, charges = pcall(Entity.GetField, relic, "m_iCurrentCharges")
	if ok_c and type(charges) == "number" and charges > stacks then stacks = charges end
	-- Fallback: any training-scope modifier on the hero.
	if stacks == 0 then
		for _, m in ipairs(NPC.GetModifiers(hero) or {}) do
			local mn = (Modifier.GetName(m) or ""):lower()
			if mn:find("training_scope", 1, true) then
				local ok_s, n = pcall(Modifier.GetStackCount, m)
				if ok_s and type(n) == "number" and n > stacks then stacks = n end
			end
		end
	end
	relic_bonus_cache.at, relic_bonus_cache.gain, relic_bonus_cache.stacks = t, gain, stacks
	return gain * stacks, gain, stacks
end

-- Base Assassinate damage per level from npc_abilities_custom.txt ("300 400 500").
local function assassinate_base(ability)
	local lvl = Ability.GetLevel(ability)
	if lvl >= 3 then return 500 end
	if lvl == 2 then return 400 end
	return 300
end

---@return number total
local function shot_damage(hero, ability, t)
	local special = Ability.GetLevelSpecialValueFor(ability, "damage") or 0
	local relic_bonus = 0
	if has_assassinate_relic(hero, t) then
		relic_bonus = select(1, relic_damage_bonus(hero, t))
	end
	-- The game may already fold permanent stacks (and affixes) into the ability's current
	-- special value; taking the larger estimate avoids counting stacks twice.
	local magic = math.max(special, assassinate_base(ability) + relic_bonus)
	return NPC.GetTrueDamage(hero) + magic
end

--#region Rotation (ported from upstream v3.0)
-- Assassinate itself is owned by the OnUpdate gate above (Training Scope relic + kill check).
-- These hooks add the rest of the upstream rotation so the generic caster stops guessing:
-- Concussive Grenade peel -> active Headshot -> Shrapnel -> safe Take Aim.
local B_POINT = 16
local function has_flag(flags, bit) return math.floor(flags / bit) % 2 == 1 end

local function ability_flags(ability)
	return Ability.GetBehavior(ability, false) or Ability.GetBehavior(ability) or 0
end

-- Never stack Shrapnel on the same circle twice in a row.
local shrap = {x = nil, y = nil, t = -99}

-- Souvenir lookup walks the whole inventory; memoize it for a second.
local drum_cache = {at = -10, on = false}
local function has_drum(hero)
	local t = os.clock()
	if t >= drum_cache.at and t - drum_cache.at < 1.0 then return drum_cache.on end
	drum_cache.at = t
	drum_cache.on = (fight.has_relic and fight.has_relic(hero, "item_dark_carnival_relic_drum_magazine")) or false
	return drum_cache.on
end

local function cast_concussive_grenade(ability, ctx, info, api)
	local near = fight.nearest(api.hx, api.hy, api.units)
	if not near then return false end
	if fight.dist(api.hx, api.hy, near.x, near.y) > 380 then return false end
	return api.cast_point(ability, (api.hx + near.x) * 0.5, (api.hy + near.y) * 0.5)
end

local function cast_headshot(ability, ctx, info, api)
	-- Only the DC active variant is point-targeted; the passive Headshot has no info at all.
	if not has_flag(ability_flags(ability), B_POINT) then return false end
	local width = math.max(info.width or 0, 300)
	local range = math.max(api.range or 0, 600)
	local x, y, _, hits = fight.best_line(api.hx, api.hy, api.units, width, range, 0,
		info.delay or 0.1, ctx.focus)
	if not x or hits < 1 then return false end
	return api.cast_point(ability, x, y)
end

local function cast_shrapnel(ability, ctx, info, api)
	local radius = math.max(info.radius or 0, 450)
	local range = math.max(api.range or 0, 1200)
	local x, y, score, hits = fight.best_circle(api.hx, api.hy, api.units, radius, range,
		info.delay or 0.8, ctx.focus)
	if not x or (hits < 2 and score < 2.2) then return false end
	local t = GameRules.GetGameTime()
	if t < shrap.t then shrap.x, shrap.y = nil, nil end
	if shrap.x and (t - shrap.t) < 4.5 and fight.dist(x, y, shrap.x, shrap.y) < radius * 0.75 then
		return false
	end
	shrap.x, shrap.y, shrap.t = x, y, t
	return api.cast_point(ability, x, y)
end

local function cast_take_aim(ability, ctx, info, api)
	-- Take Aim's DC version slows us: never press it while kiting or with melee on top.
	if ctx.kiting then return false end
	local near = fight.nearest(api.hx, api.hy, api.units)
	if not near then return false end
	local nd = fight.dist(api.hx, api.hy, near.x, near.y)
	local drum = has_drum(ctx.hero)
	local close_melee = 0
	for _, u in ipairs(api.units) do
		if not u.ranged and not u.caster_boss and fight.dist(api.hx, api.hy, u.x, u.y) < 310 then
			close_melee = close_melee + 1
		end
	end
	local min_safe = (drum and close_melee == 0) and 290 or 420
	local fighting = NPC.GetAttackRange(ctx.hero) + (NPC.GetAttackRangeBonus(ctx.hero) or 0) + 250
	if nd < min_safe or nd > fighting + 340 then return false end
	return api.cast_self(ability)
end

fight.register_ability_hook("sniper_concussive_grenade", cast_concussive_grenade)
fight.register_ability_hook("sniper_headshot", cast_headshot)
fight.register_ability_hook("sniper_shrapnel", cast_shrapnel)
fight.register_ability_hook("sniper_take_aim", cast_take_aim)
--#endregion

function sniper.OnUpdate()
	if not ui.enable:Get() or Engine.GetLevelNameShort() ~= "camp" then return end
	local t = os.clock()
	if t < next_check then return end
	next_check = t + 0.1
	local hero = Heroes.GetLocal()
	if not hero or NPC.GetUnitName(hero) ~= "npc_dota_hero_sniper" or not Entity.IsAlive(hero) then return end
	if ui.only_aug:Get() and not has_assassinate_relic(hero, t) then return end
	if GameRules.GetGameTime() < (shared.dodge_until or 0) then return end
	if NPC.IsStunned(hero) or NPC.IsSilenced(hero) or NPC.IsChannellingAbility(hero) then return end
	local ability = NPC.GetAbility(hero, "sniper_assassinate_dc")
	if not ability or Ability.GetLevel(ability) <= 0 or t - last_cast < 1 then return end
	if Ability.IsInAbilityPhase(ability) or Ability.GetCooldown(ability) > 0 or not Ability.IsCastable(ability, NPC.GetMana(hero)) then return end
	local range = Ability.GetCastRange(ability) + NPC.GetCastRangeBonus(hero)
	local damage = shot_damage(hero, ability, t)
	local best, best_hp
	for _, npc in ipairs(NPCs.InRadius(Entity.GetAbsOrigin(hero), range, Entity.GetTeamNum(hero), Enum.TeamType.TEAM_ENEMY, true, true) or {}) do
		if not NPC.IsHero(npc) and Entity.IsAlive(npc) and not Entity.IsDormant(npc) and not NPC.IsWaitingToSpawn(npc) then
			local ok, scale = worth(npc)
			local hp = Entity.GetHealth(npc)
			-- a little short of the estimate: regen and rounding during the aim
			if ok and hp <= damage * scale * NPC.GetArmorDamageMultiplier(npc) * 0.9 and (not best or hp > best_hp) then
				best, best_hp = npc, hp
			end
		end
	end
	if not best then return end
	Ability.CastTarget(ability, best, false, true, true, TAG)
	last_cast = t
end

return sniper
end
