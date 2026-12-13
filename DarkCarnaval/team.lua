-- Deterministic 4-bot role assignment + zero-network formation/priority, ported from
-- upstream dark-carnival-v3.0 (assets.dc_team). Every bot reads the same static tables,
-- so role/formation/target decisions agree without networking.
return function(env)
	local team = {}

	-- Aura band (units): supports/ranged stay inside 260..850u of the tank, ideally ~520u
	-- behind it relative to the enemy centroid.
	team.BAND_MIN = 260
	team.BAND_MAX = 850
	team.BAND_IDEAL = 520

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

	local function dist2d(ax, ay, bx, by)
		local dx, dy = ax - bx, ay - by
		return math.sqrt(dx * dx + dy * dy)
	end

	-- Difficulty source is optional: without it the module behaves like Diff 1 and the
	-- optional-objective readiness check always passes.
	local DIFF
	local function difficulty()
		if DIFF == nil then
			local ok, mod = false, nil
			if type(env.require) == "function" then ok, mod = pcall(env.require, "assets.difficulty") end
			DIFF = (ok and type(mod) == "table") and mod or false
		end
		if not DIFF or type(DIFF.read) ~= "function" then return 1 end
		-- No argument: keep the module's 1 Hz throttle (force_hud would bypass it).
		local ok, d = pcall(DIFF.read)
		local n = ok and tonumber(d)
		return n or 1
	end
	team.difficulty = difficulty

	-- Build a lightweight formation context for the current frame (used by best_spot / spot_cost).
	-- Ranged/supports get a soft pull into the 260..850u aura band behind the living TANK_AURA;
	-- TANK_AURA gets an intercept point against packs pressuring a low-HP teammate.
	-- Returns nil when no living ally is nearby (solo run / split party): no band to follow.
	function team.formation(hero, units)
		if not hero or not Entity.IsAlive(hero) then return nil end
		local my_role, _, by_role = team.roles(hero)
		by_role = by_role or {}
		local my_team = Entity.GetTeamNum(hero)
		local hpos = Entity.GetAbsOrigin(hero)
		if not hpos then return nil end
		local hx, hy, hz = hpos.x, hpos.y, hpos.z or 0
		local max_hp = math.max(1, Entity.GetMaxHealth(hero) or 1)
		local hp = (Entity.GetHealth(hero) or 0) / max_hp

		local allies = {}
		local sum_x, sum_y, cnt = 0, 0, 0
		local hurt_ally, hurt_hp = nil, 0.55
		for _, h in ipairs(Heroes.GetAll() or {}) do
			if h and h ~= hero and Entity.IsEntity(h) and Entity.IsAlive(h) and not Entity.IsDormant(h)
				and not NPC.IsIllusion(h) and Entity.GetTeamNum(h) == my_team then
				local p = Entity.GetAbsOrigin(h)
				if p and math.abs((p.z or hz) - hz) <= 350 then
					local d = dist2d(hx, hy, p.x, p.y)
					if d <= 2400 then
						local ahp = Entity.GetHealth(h) / math.max(1, Entity.GetMaxHealth(h))
						allies[#allies + 1] = {npc = h, x = p.x, y = p.y, hp = ahp, d = d}
						sum_x, sum_y, cnt = sum_x + p.x, sum_y + p.y, cnt + 1
						if ahp < hurt_hp and d <= 1500 then
							hurt_hp, hurt_ally = ahp, allies[#allies]
						end
					end
				end
			end
		end
		if cnt == 0 then return nil end

		-- Team anchor: living TANK_AURA (when not ourselves and nearby), else centroid of living allies.
		local anc_x, anc_y = sum_x / cnt, sum_y / cnt
		local tank_u = by_role.TANK_AURA
		if tank_u and tank_u ~= hero and Entity.IsEntity(tank_u) and Entity.IsAlive(tank_u) and not Entity.IsDormant(tank_u) then
			local tp = Entity.GetAbsOrigin(tank_u)
			if tp and math.abs((tp.z or hz) - hz) <= 350 and dist2d(hx, hy, tp.x, tp.y) <= 2200 then
				anc_x, anc_y = tp.x, tp.y
			end
		end

		-- Enemy centroid within 1600u: supports/ranged sit BEHIND the tank relative to enemies.
		local ex, ey, en = 0, 0, 0
		if units and #units > 0 then
			for i = 1, #units do
				local u = units[i]
				if u and u.x and u.y and dist2d(hx, hy, u.x, u.y) <= 1600 then
					local w = u.big and 3 or 1
					ex, ey, en = ex + u.x * w, ey + u.y * w, en + w
				end
			end
		end
		local ideal_x, ideal_y = nil, nil
		if my_role ~= "TANK_AURA" and en > 0 then
			local ecx, ecy = ex / en, ey / en
			local bx, by = anc_x - ecx, anc_y - ecy
			local bl = math.sqrt(bx * bx + by * by)
			if bl > 30 then
				ideal_x = anc_x + (bx / bl) * team.BAND_IDEAL
				ideal_y = anc_y + (by / bl) * team.BAND_IDEAL
			end
		end

		-- Tank intercept point: step between a pressured low-HP teammate and the enemies hugging them.
		local int_x, int_y = nil, nil
		if my_role == "TANK_AURA" and hurt_ally and units and #units > 0 then
			local px, py, pn = 0, 0, 0
			for i = 1, #units do
				local u = units[i]
				if u and u.x and u.y and dist2d(hurt_ally.x, hurt_ally.y, u.x, u.y) <= 560 then
					px, py, pn = px + u.x, py + u.y, pn + 1
				end
			end
			if pn >= 1 then
				int_x = (hurt_ally.x + px / pn) * 0.5
				int_y = (hurt_ally.y + py / pn) * 0.5
			end
		end

		return {
			role = my_role, my_role = my_role,
			anchor_x = anc_x, anchor_y = anc_y,
			team_x = sum_x / cnt, team_y = sum_y / cnt,
			ideal_x = ideal_x, ideal_y = ideal_y,
			intercept_x = int_x, intercept_y = int_y,
			band_min = team.BAND_MIN, band_max = team.BAND_MAX,
			tank = tank_u,
			allies_n = cnt,
			hp = hp,
		}
	end

	-- Soft formation cost term for spot_cost (always subordinate to safety/hazards/kiting).
	function team.formation_cost(fctx, x, y)
		if not fctx or not x or not y then return 0 end
		if (fctx.role or fctx.my_role) == "TANK_AURA" then
			local c = 0
			if fctx.intercept_x then
				local di = dist2d(x, y, fctx.intercept_x, fctx.intercept_y)
				c = c + math.min(2.0, di / 420)
			end
			local dt = dist2d(x, y, fctx.team_x, fctx.team_y)
			if dt > 1100 then
				c = c + math.min(1.6, (dt - 1100) / 500)
			end
			return c
		end
		local c = 0
		local bmin = fctx.band_min or team.BAND_MIN
		local bmax = fctx.band_max or team.BAND_MAX
		local da = dist2d(x, y, fctx.anchor_x, fctx.anchor_y)
		if da > bmax then
			-- Outside aura band: gently pull back towards the tank.
			c = c + math.min(2.1, (da - bmax) / 360)
		elseif da < bmin then
			-- Avoid stacking directly on top of the tank's melee cleave.
			c = c + 0.35 * (bmin - da) / bmin
		end
		if fctx.ideal_x then
			local did = dist2d(x, y, fctx.ideal_x, fctx.ideal_y)
			c = c + math.min(1.0, did / 680)
		end
		return c
	end

	-- Unified 4-bot target priority ranking (identical across all clients, deterministic
	-- tie-break by Entity.GetIndex):
	-- Boss / FFA hero > stun/bubble frog, frog shaman, giga frog, automaton > ranged > low-HP elite > creep.
	local PRIO_PATTERNS = {
		{"stun_frog", 760},
		{"bubble_frog", 745},
		{"bubble_cannon", 745},
		{"frog_shaman", 735},
		{"giga_melee_frog", 725},
		{"giga_frog", 715},
		{"automaton", 710},
		{"cosmic_horror", 690},
		{"side_gunner", 520},
	}

	local function is_boss_name(ln)
		if ln == "" then return false end
		if ln:find("dagger", 1, true) or ln:find("bounce_ball", 1, true) or ln:find("thinker", 1, true)
			or ln:find("crate", 1, true) or ln:find("vase", 1, true) or ln:find("chest", 1, true)
			or ln:find("summon_box", 1, true) or ln:find("tonic_vessel", 1, true) or ln:find("howling_mass", 1, true)
			or ln:find("crystal", 1, true) or ln:find("spear", 1, true) or ln:find("tombstone", 1, true)
			or ln:find("egg", 1, true) or ln:find("shield", 1, true) then
			return false
		end
		return ln == "npc_dota_boss_cogliacci"
			or ln == "npc_dota_practice_cogliacci"
			or ln:find("_automaton$") ~= nil
			or ln:find("^npc_dota_boss_") ~= nil
			or ln:find("dark_carnival_boss", 1, true) ~= nil
			or ln:find("puppet_king", 1, true) ~= nil
			or ln:find("showstopper", 1, true) ~= nil
			or ln == "npc_dota_creature_primal_beast"
			or ln == "npc_dota_sandstinger"
			or ln == "npc_dota_dark_carnival_bashy"
			or ln == "npc_dota_dark_carnival_smashy"
			or ln == "npc_dota_dark_carnival_gaoler"
			or ln == "npc_dota_dark_carnival_undying_clown"
			or ln == "npc_dota_dark_carnival_broodmother"
			or ln == "npc_dota_dark_carnival_faceless_void"
			or ln == "npc_dota_giga_melee_clown"
			or ln == "npc_dota_giga_melee_frog"
	end

	-- Our unit tables carry npc/x/y/big/hero/hp/weight/prio_destroy; ranged/caster flags are
	-- not set by fight.enemies, so fall back to the NPC attack range.
	local function unit_ranged(u)
		if u.ranged or u.caster then return true end
		if u.npc and NPC.GetAttackRange then
			local r = NPC.GetAttackRange(u.npc)
			return (r or 0) >= 350
		end
		return false
	end

	function team.target_score(u)
		if not u or u.decoy then return -999 end
		local name = (u.name or ""):lower()
		local score = 0
		if u.prio_destroy then
			-- Destructible boss objects (Ice Spire, Nether Ward, Homing Missile, Anchor,
			-- Tonic Vessel, Tombstone, Crystal, Eggs) always outrank the boss itself.
			score = u.prio_destroy
		elseif u.hero then
			score = 1050
		elseif u.big and (is_boss_name(name) or (u.npc and NPC.IsBoss and NPC.IsBoss(u.npc))) then
			score = 1000
		else
			for i = 1, #PRIO_PATTERNS do
				local p = PRIO_PATTERNS[i]
				if name:find(p[1], 1, true) then
					score = p[2]
					break
				end
			end
			if score == 0 then
				if unit_ranged(u) then
					score = 420
				elseif u.big or (u.hits_to_kill or 0) >= 6 then
					score = 240
				else
					score = 100
				end
			end
		end
		-- Finish low-HP threats faster inside the same priority tier.
		local max_hp = (u.npc and Entity.GetMaxHealth(u.npc)) or math.max(1, u.hp or 1)
		local hp_frac = (u.hp or max_hp) / math.max(1, max_hp)
		score = score + (1 - hp_frac) * 65
		return score
	end

	-- Returns the single deterministic priority target from `units` (all bots agree).
	function team.priority_target(units)
		if not units or #units == 0 then return nil end
		local best, best_sc, best_idx = nil, -1e9, math.huge
		for i = 1, #units do
			local u = units[i]
			if u and u.visible ~= false and not u.decoy and u.npc then
				local sc = team.target_score(u)
				local ok, idx = pcall(Entity.GetIndex, u.npc)
				idx = (ok and idx) or 0
				if sc > best_sc + 0.01 or (math.abs(sc - best_sc) <= 0.01 and idx < best_idx) then
					best, best_sc, best_idx = u, sc, idx
				end
			end
		end
		return best
	end

	-- Healthy bot (hp > 0.72) yields HP orbs to a hurt living ally (hp < 0.55) within 700u of the orb.
	function team.should_yield_hp_orb(hero, orb_pos)
		if not hero or not orb_pos or not orb_pos.x or not orb_pos.y then return false end
		local my_hp = (Entity.GetHealth(hero) or 0) / math.max(1, Entity.GetMaxHealth(hero) or 1)
		if my_hp <= 0.72 then return false end
		local my_team = Entity.GetTeamNum(hero)
		for _, h in ipairs(Heroes.GetAll() or {}) do
			if h and h ~= hero and Entity.IsEntity(h) and Entity.IsAlive(h) and not Entity.IsDormant(h)
				and not NPC.IsIllusion(h) and Entity.GetTeamNum(h) == my_team then
				local ahp = (Entity.GetHealth(h) or 0) / math.max(1, Entity.GetMaxHealth(h) or 1)
				if ahp < 0.55 then
					local ap = Entity.GetAbsOrigin(h)
					if ap and dist2d(ap.x, ap.y, orb_pos.x, orb_pos.y) <= 700 then
						return true
					end
				end
			end
		end
		return false
	end

	-- Diff 3+ group readiness check for optional quests: require >= 2 allies nearby/participating
	-- (scaled to the actual team size) AND average party HP > 0.55.
	function team.optional_group_ok(hero, obj_pos)
		if not hero or not Entity.IsAlive(hero) then return false end
		if difficulty() < 3 then return true end
		local my_team = Entity.GetTeamNum(hero)
		local hpos = Entity.GetAbsOrigin(hero)
		if not hpos then return false end
		local ref = obj_pos
		if not ref or not ref.x or not ref.y then ref = hpos end
		local total_team, alive_team, near_allies, hp_sum = 0, 0, 0, 0
		for _, h in ipairs(Heroes.GetAll() or {}) do
			if h and Entity.IsEntity(h) and not NPC.IsIllusion(h) and Entity.GetTeamNum(h) == my_team then
				total_team = total_team + 1
				if Entity.IsAlive(h) and not Entity.IsDormant(h) then
					alive_team = alive_team + 1
					local ahp = (Entity.GetHealth(h) or 0) / math.max(1, Entity.GetMaxHealth(h) or 1)
					hp_sum = hp_sum + ahp
					if h ~= hero then
						local ap = Entity.GetAbsOrigin(h)
						if ap and (dist2d(ap.x, ap.y, hpos.x, hpos.y) <= 1850 or dist2d(ap.x, ap.y, ref.x, ref.y) <= 1850) then
							near_allies = near_allies + 1
						end
					end
				end
			end
		end
		-- Solo / duo runs: still enforce average HP > 0.55 without blocking on a 4-player headcount.
		if total_team <= 2 then
			return alive_team > 0 and (hp_sum / alive_team) > 0.55
		end
		local req_allies = math.min(2, total_team - 1)
		if near_allies < req_allies then return false end
		if alive_team == 0 or (hp_sum / alive_team) <= 0.55 then return false end
		return true
	end

	function team.reset()
		role_cache.f = -1
		role_cache.team_num = -1
		role_cache.map = nil
		role_cache.by_role = nil
	end

	return team
end
