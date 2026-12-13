-- Arc Warden: the upstream v3.0 brain owns the hero (Tempest Double summon, Magnetic Field
-- under us, Summon Runes, Flux heal/nuke, Spark Wraith) and the continuous clone controller
-- (fight.micro_summons_tick -> hb.arc_warden_micro_clone) keeps the double fighting, iteming
-- and grabbing runes even while the main hero dodges or is dead.
--
-- Our old per-ability hooks and the old shared.hero_unit_steps clone controller were removed:
-- they duplicated the same spells/orders with different rules, and two clone controllers
-- (0.14s upstream vs 0.55s ours) fought over every order. Only the out-of-combat Runic
-- Infusion preparation step stays here, because the combat brain never runs out of combat.
return function(env)
	local __require = env.require
	local shared = __require("assets.shared")

	local arc = {}
	local TAG = "dc_arc_warden"
	local B_NO_TARGET, B_POINT = 4, 16

	local function has(flags, bit) return math.floor(flags / bit) % 2 == 1 end

	local function ui_on(key)
		local sp = shared.selfplay_ui
		local w = sp and sp[key]
		if not w then return true end
		local ok, v = pcall(function() return w:Get() end)
		return (not ok) or v ~= false
	end

	local function find_runes(hero)
		for i = 0, 23 do
			local ab = NPC.GetAbilityByIndex(hero, i)
			if ab and Ability.GetLevel(ab) > 0 and not Ability.IsHidden(ab) then
				local nm = (Ability.GetName(ab) or ""):lower()
				if nm:find("arc_warden_summon_runes", 1, true)
					or nm:find("arc_warden_runic_infusion", 1, true) then
					return ab
				end
			end
		end
		return nil
	end

	local next_idle = 0
	local function idle_step(hero)
		if not ui_on("fight") then return false end
		local t = os.clock()
		if t < next_idle then return false end
		next_idle = t + 0.5
		if NPC.IsStunned(hero) or NPC.IsSilenced(hero) or NPC.IsChannellingAbility(hero) then return false end
		local ab = find_runes(hero)
		if not ab or (Ability.GetCooldown(ab) or 0) > 0
			or not Ability.IsCastable(ab, NPC.GetMana(hero)) then
			return false
		end
		local flags = Ability.GetBehavior(ab, false) or Ability.GetBehavior(ab) or 0
		local pos = Entity.GetAbsOrigin(hero)
		if not pos then return false end
		if has(flags, B_POINT) then
			Ability.CastPosition(ab, Vector(pos.x, pos.y, pos.z), false, false, true, TAG)
		elseif has(flags, B_NO_TARGET) then
			Ability.CastNoTarget(ab, false, false, true, TAG)
		else
			Ability.CastTarget(ab, hero, false, false, true, TAG)
		end
		return true
	end

	shared.hero_idle_steps[#shared.hero_idle_steps + 1] = {
		match = function(hero)
			return (NPC.GetUnitName(hero) or ""):lower() == "npc_dota_hero_arc_warden"
		end,
		step = idle_step,
	}

	return arc
end
