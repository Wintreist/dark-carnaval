-- Crystal Maiden: the upstream v3.0 hero brain owns every combat cast (Chilling Cane
-- toggle, Brilliance Aura, Frostbite + Igloo, Nova + Frosty Locket, Freezing Field +
-- Arctic Coat). Our old ability hooks were removed on purpose: they only ran on the ticks
-- the brain declined and then fired a different (stricter/looser) decision, so the hybrid
-- rule is "upstream brain first, no second opinion".
-- What stays ours is the out-of-combat mana top-up with the DC Brilliance/Arcane Aura,
-- which the combat brain never sees because there are no enemies around.
return function(env)
	local __require = env.require
	local shared = __require("assets.shared")

	local cm = {}
	local TAG = "dc_crystal_maiden"
	local B_NO_TARGET, B_UNIT = 4, 8

	local function has(flags, bit) return math.floor(flags / bit) % 2 == 1 end

	local function mana_frac(npc)
		local mx = NPC.GetMaxMana(npc) or 0
		if mx <= 0 then return nil end
		return (NPC.GetMana(npc) or 0) / mx
	end

	local function allied_heroes(hero, hx, hy, range)
		local out = {hero}
		local team = Entity.GetTeamNum(hero)
		local ok, allies = pcall(Heroes.InRadius, Vector(hx, hy, 0), math.max(range or 900, 300) + 80,
			team, Enum.TeamType.TEAM_FRIEND, true, true)
		if ok and type(allies) == "table" then
			for _, a in ipairs(allies) do
				if a ~= hero and Entity.IsAlive(a) and not Entity.IsDormant(a)
					and not (NPC.IsIllusion and NPC.IsIllusion(a)) then
					out[#out + 1] = a
				end
			end
		end
		return out
	end

	-- DC exposes the aura as an active ability ("..._brilliance_aura_dc" / "..._arcane_aura").
	local function find_aura(hero)
		for i = 0, 23 do
			local ab = NPC.GetAbilityByIndex(hero, i)
			if ab and Ability.GetLevel(ab) > 0 and not Ability.IsHidden(ab) then
				local nm = (Ability.GetName(ab) or ""):lower()
				if nm:find("brilliance_aura", 1, true) or nm:find("arcane_aura", 1, true) then
					return ab
				end
			end
		end
		return nil
	end

	local next_idle = 0
	local function idle_step(hero)
		local sp_ui = shared.selfplay_ui
		local fight_w = sp_ui and sp_ui.fight
		if fight_w then
			local ok, on = pcall(function() return fight_w:Get() end)
			if ok and on == false then return false end
		end
		local t = os.clock()
		if t < next_idle then return false end
		next_idle = t + 0.50
		if NPC.IsStunned(hero) or NPC.IsSilenced(hero) or NPC.IsChannellingAbility(hero) then return false end
		local ability = find_aura(hero)
		if not ability or (Ability.GetCooldown(ability) or 0) > 0
			or not Ability.IsCastable(ability, NPC.GetMana(hero)) then
			return false
		end
		local pos = Entity.GetAbsOrigin(hero)
		if not pos then return false end
		local range = Ability.GetCastRange(ability) or 900
		local best, best_frac
		for _, a in ipairs(allied_heroes(hero, pos.x, pos.y, range)) do
			local f = mana_frac(a)
			if f and f < 0.55 and (not best or f < best_frac) then best, best_frac = a, f end
		end
		if not best then return false end
		local flags = Ability.GetBehavior(ability, false) or Ability.GetBehavior(ability) or 0
		if has(flags, B_NO_TARGET) and not has(flags, B_UNIT) then
			Ability.CastNoTarget(ability, false, false, true, TAG)
		else
			Ability.CastTarget(ability, best, false, false, true, TAG)
		end
		return true
	end

	shared.hero_idle_steps[#shared.hero_idle_steps + 1] = {
		match = function(hero)
			return (NPC.GetUnitName(hero) or ""):lower() == "npc_dota_hero_crystal_maiden"
		end,
		step = idle_step,
	}

	return cm
end
