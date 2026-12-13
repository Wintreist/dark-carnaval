-- Deterministic 4-bot role assignment, ported from upstream dark-carnival-v3.0 (assets.dc_team).
-- Every bot reads the same static table, so role decisions agree without networking.
return function(env)
	local team = {}

	local function norm_hero_name(hero_or_name)
		local s
		if type(hero_or_name) == "string" then
			s = hero_or_name
		elseif hero_or_name and Entity.IsEntity and Entity.IsEntity(hero_or_name) then
			local ok, un = pcall(NPC.GetUnitName, hero_or_name)
			s = ok and un or ""
		else
			s = ""
		end
		s = s:lower():gsub("^npc_dota_hero_", "")
		return s
	end
	team.hero_key = norm_hero_name

	team.ROLE_AFFINITY = {
		TANK_AURA = {
			axe = 100, legion_commander = 95, largo = 90, shredder = 90, mars = 88,
			kunkka = 86, bristleback = 86, dawnbreaker = 84, dark_seer = 82,
			sven = 78, spirit_breaker = 76, ursa = 64, marci = 60,
		},
		SUPPORT_HEAL = {
			largo = 100, dazzle = 96, oracle = 94, witch_doctor = 92,
			keeper_of_the_light = 88, crystal_maiden = 86, dark_seer = 80,
			dawnbreaker = 55,
		},
		CARRY_AOE = {
			venomancer = 98, gyrocopter = 95, snapfire = 92, hoodwink = 90,
			lina = 88, bex = 86, invoker = 85, muerta = 84, kunkka = 82,
			shredder = 80, dark_seer = 78, sniper = 76, mirana = 74,
			techies = 72, crystal_maiden = 70,
		},
		CARRY_BOSS = {
			marci = 96, sniper = 94, muerta = 92, mirana = 90, hoodwink = 88,
			troll_warlord = 88, ursa = 86, windrunner = 85, kez = 84,
			void_spirit = 82, arc_warden = 82, legion_commander = 80,
			lina = 78, gyrocopter = 76, venomancer = 74,
		},
	}

	team.SUPPORT_MIN = 60

	team.PRIMARY_ROLE = {
		axe = "TANK_AURA", shredder = "TANK_AURA", mars = "TANK_AURA",
		legion_commander = "TANK_AURA", bristleback = "TANK_AURA", dawnbreaker = "TANK_AURA",
		kunkka = "TANK_AURA", sven = "TANK_AURA", spirit_breaker = "TANK_AURA",
		largo = "SUPPORT_HEAL", dazzle = "SUPPORT_HEAL", oracle = "SUPPORT_HEAL",
		witch_doctor = "SUPPORT_HEAL", crystal_maiden = "SUPPORT_HEAL",
		dark_seer = "SUPPORT_HEAL", keeper_of_the_light = "SUPPORT_HEAL",
		venomancer = "CARRY_AOE", gyrocopter = "CARRY_AOE", snapfire = "CARRY_AOE",
		hoodwink = "CARRY_AOE", lina = "CARRY_AOE", bex = "CARRY_AOE",
		invoker = "CARRY_AOE", techies = "CARRY_AOE",
		marci = "CARRY_BOSS", sniper = "CARRY_BOSS", muerta = "CARRY_BOSS",
		mirana = "CARRY_BOSS", troll_warlord = "CARRY_BOSS", ursa = "CARRY_BOSS",
		windrunner = "CARRY_BOSS", kez = "CARRY_BOSS", void_spirit = "CARRY_BOSS",
		arc_warden = "CARRY_BOSS",
	}

	function team.hero_primary_role(name)
		return team.PRIMARY_ROLE[norm_hero_name(name)] or "CARRY_AOE"
	end

	function team.role_score(name, role)
		local tbl = team.ROLE_AFFINITY[role]
		return (tbl and tbl[norm_hero_name(name)]) or 0
	end

	local role_cache = {f = -1, team_num = -1, map = nil, by_role = nil}

	-- Returns my_role, role_map ([entIndex] -> role), by_role ([role] -> hero_userdata).
	function team.roles(hero)
		if not hero or not Entity.IsEntity(hero) then return "CARRY_AOE", {}, {} end
		local f = GlobalVars and GlobalVars.GetFrameCount and GlobalVars.GetFrameCount() or 0
		local my_team = Entity.GetTeamNum(hero)
		local my_idx = Entity.GetIndex(hero)
		if role_cache.f == f and role_cache.team_num == my_team and role_cache.map then
			return role_cache.map[my_idx] or "CARRY_AOE", role_cache.map, role_cache.by_role
		end

		local roster = {}
		local all_h = Heroes.GetAll() or {}
		for hi = 1, #all_h do
			local h = all_h[hi]
			if h and Entity.IsEntity(h) and not NPC.IsIllusion(h) and Entity.GetTeamNum(h) == my_team then
				roster[#roster + 1] = {
					npc = h, idx = Entity.GetIndex(h), key = norm_hero_name(h),
					ranged = NPC.IsRanged(h), max_hp = Entity.GetMaxHealth(h) or 600,
				}
			end
		end
		table.sort(roster, function(a, b) return a.idx < b.idx end)

		local map, by_role, assigned = {}, {}, {}
		local function pick_best_for(role, min_sc)
			local best_e, best_sc = nil, (min_sc or 0) - 0.001
			for i = 1, #roster do
				local e = roster[i]
				if not assigned[e.idx] then
					local sc = team.role_score(e.key, role)
					if role == "TANK_AURA" and not e.ranged then
						sc = sc + 15 + math.min(20, e.max_hp / 250)
					elseif role == "SUPPORT_HEAL" and e.ranged then
						sc = sc + 5
					elseif (role == "CARRY_AOE" or role == "CARRY_BOSS") and e.ranged then
						sc = sc + 8
					end
					if sc > best_sc then best_sc, best_e = sc, e end
				end
			end
			if best_e then
				assigned[best_e.idx] = true
				map[best_e.idx] = role
				by_role[role] = best_e.npc
			end
		end

		if #roster == 1 then
			local e = roster[1]
			local r = (team.role_score(e.key, "TANK_AURA") >= 80 and not e.ranged) and "TANK_AURA" or "CARRY_AOE"
			map[e.idx] = r
			by_role[r] = e.npc
		else
			pick_best_for("TANK_AURA")
			pick_best_for("SUPPORT_HEAL", team.SUPPORT_MIN)
			pick_best_for("CARRY_AOE")
			pick_best_for("CARRY_BOSS")
			for i = 1, #roster do
				local e = roster[i]
				if not assigned[e.idx] then map[e.idx] = "CARRY_AOE" end
			end
		end

		role_cache.f, role_cache.team_num = f, my_team
		role_cache.map, role_cache.by_role = map, by_role
		return map[my_idx] or "CARRY_AOE", map, by_role
	end

	return team
end
