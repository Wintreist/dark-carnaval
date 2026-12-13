-- World scans, pathing, pickups and dialogs (extracted from selfplay.lua).
-- Shared state comes from DCSP; module-private locals stay local.
return function(env, DCSP)

--#region World
local function nearest_npc(hero, match, radius)
	local pos = Entity.GetAbsOrigin(hero)
	local best, pick = radius or math.huge, nil
	for _, npc in ipairs(DCSP.fight.world()) do
		if Entity.IsAlive(npc) and not Entity.IsDormant(npc) then
			local name = NPC.GetUnitName(npc)
			if name and match(name, npc) then
				local d = (Entity.GetAbsOrigin(npc) - pos):Length2D()
				if d < best then best, pick = d, npc end
			end
		end
	end
	return pick, best
end

-- The airlock whose plates open the way on. The nearest one on arrival can be the previous
-- room's, so it's found by the event NPC beside it (shopkeeper, Crumpy, the door prize).
-- Only a pick made inside the room is kept.
-- Shared helpers for airlock / bonus / start pressure-plate buttons (2x2 squares or 4-pad arcs).
-- Prevents getting stuck near the old entrance airlock while teammates stand on the real buttons.
-- (plates table is declared above read_hud so enter/leave hooks can call plates.retire_airlock)

function DCSP.plates.clear_nav_cache()
	DCSP.run.nav_cache, DCSP.run.nav_cache_n, DCSP.run.path_ok_cache, DCSP.run.tree_cache, DCSP.run.gnav_fast = nil, 0, nil, nil, nil
	DCSP.run.path, DCSP.run.nav_stick, DCSP.run.walk_detour, DCSP.run.walk_direct = nil, nil, nil, nil
	DCSP.run.wall_cells, DCSP.run.wall_version = nil, (DCSP.run.wall_version or 0) + 1
	DCSP.run.ent_cache = nil
	if DCSP.plates.get_scene_lists then DCSP.plates.get_scene_lists(true) end
end

-- True when stage_start_pos sits at the PREVIOUS backstage airlock (walk-through transition).
-- False when the hero teleported fresh into a minigame lobby whose start buttons may sit 150..500u from spawn!
function DCSP.plates.start_is_old()
	if not DCSP.run.stage_start_pos then return false end
	if DCSP.plates.is_old_point and DCSP.plates.is_old_point(DCSP.run.stage_start_pos, 650) then return true end
	return not DCSP.run.stage_teleported
end

function DCSP.plates.ally_info(hero)
	local team = Entity.GetTeamNum(hero)
	local peers, ready = {}, {}
	local skip_entry = (not DCSP.run.in_airlock) and (not DCSP.backstage_open())
	local start_old = skip_entry and DCSP.plates.start_is_old()
	local tp_fresh = skip_entry and DCSP.run.stage_teleported and (DCSP.now() - (DCSP.run.stage_start_at or 0)) < 2.5
	local function at_old_start(p)
		if not skip_entry or not p then return false end
		if DCSP.plates.is_old_point and DCSP.plates.is_old_point(p, 520) then return true end
		if start_old and DCSP.run.stage_start_pos and (p - DCSP.run.stage_start_pos):Length2D() < 560 then return true end
		if tp_fresh and DCSP.run.stage_start_pos and (p - DCSP.run.stage_start_pos):Length2D() < 260 then return true end
		return false
	end
	for _, u in ipairs(DCSP.fight.heroes()) do
		if u ~= hero and Entity.IsAlive(u) and Entity.GetTeamNum(u) == team and NPC.IsHero(u) and not NPC.IsIllusion(u) then
			local p = Entity.GetAbsOrigin(u)
			local is_rope_r = NPC.HasModifier(u, "modifier_dark_carnival_tight_rope_ready")
			local is_r = is_rope_r or (NPC.HasModifier(u, DCSP.PLATE) and not at_old_start(p))
			local e = {unit = u, pos = p, ready = is_r, old_start = at_old_start(p)}
			peers[#peers + 1] = e
			if is_r then ready[#ready + 1] = e end
		end
	end
	-- Tightest cluster of >= 2 allies (within 780u of each other); outside backstage prefer allies who moved off the old entrance
	local cluster_center, cluster_n = nil, 0
	for pass = 1, 2 do
		for i = 1, #peers do
			if pass == 2 or not peers[i].old_start then
				local sx, sy, sz, cnt = peers[i].pos.x, peers[i].pos.y, peers[i].pos.z, 1
				for j = 1, #peers do
					if j ~= i and (pass == 2 or not peers[j].old_start) and (peers[j].pos - peers[i].pos):Length2D() <= 780 then
						sx, sy, sz, cnt = sx + peers[j].pos.x, sy + peers[j].pos.y, sz + peers[j].pos.z, cnt + 1
					end
				end
				if cnt >= 2 and cnt > cluster_n then
					cluster_n = cnt
					cluster_center = Vector(sx / cnt, sy / cnt, sz / cnt)
				end
			end
		end
		if cluster_center then break end
	end
	return peers, ready, cluster_center, cluster_n
end

-- Cached single-pass scan of static-ish scene entities (C_DynamicProp & Logic_Airlock) so repeated
DCSP.plates._model_fields = {
	"CBodyComponent.m_modelState.m_ModelName",
	"m_CBodyComponent.m_modelState.m_ModelName",
	"m_CBodyComponent.m_skeletonInstance.m_modelState.m_ModelName",
	"m_skeletonInstance.m_modelState.m_ModelName",
	"m_ModelName",
}
DCSP.plates._generic_prop_names = {
	prop_dynamic = true,
	prop_dynamic_override = true,
	prop_physics = true,
	info_target = true,
	dota_item_drop = true,
	trigger_dota = true,
	env_deferred_light = true,
}

function DCSP.plates.prop_model(e)
	if not e then return nil end
	local ec = DCSP.run.ent_cache
	local idx = Entity.GetIndex and Entity.GetIndex(e) or nil
	if ec and idx then
		ec.models = ec.models or {}
		local cached = ec.models[idx]
		if cached ~= nil then return cached or nil end
	end
	local res = nil
	if Entity.GetModelName then
		local ok, m = pcall(Entity.GetModelName, e)
		if ok and type(m) == "string" and m ~= "" then res = m:lower() end
	end
	if not res and Entity.GetField then
		if DCSP.plates._model_field then
			local ok, m = pcall(Entity.GetField, e, DCSP.plates._model_field, false)
			if ok and type(m) == "string" and m ~= "" then res = m:lower() end
		end
		if not res then
			for _, fld in ipairs(DCSP.plates._model_fields) do
				if fld ~= DCSP.plates._model_field then
					local ok, m = pcall(Entity.GetField, e, fld, false)
					if ok and type(m) == "string" and m ~= "" then
						DCSP.plates._model_field = fld
						res = m:lower()
						break
					end
				end
			end
		end
	end
	if not res and Entity.GetUnitName then
		local ok, un = pcall(Entity.GetUnitName, e)
		if ok and type(un) == "string" and un ~= "" then
			local lun = un:lower()
			if not DCSP.plates._generic_prop_names[lun] then res = lun end
		end
	end
	if not res and Entity.GetUnitDesignerName then
		local ok, dn = pcall(Entity.GetUnitDesignerName, e)
		if ok and type(dn) == "string" and dn ~= "" then
			local ldn = dn:lower()
			if not DCSP.plates._generic_prop_names[ldn] then res = ldn end
		end
	end
	if ec and idx then
		ec.models = ec.models or {}
		ec.models[idx] = res or false
	end
	return res
end

function DCSP.plates.entity_tag(e)
	if not e then return "" end
	local parts = {}
	if Entity.GetUnitName then
		local ok, un = pcall(Entity.GetUnitName, e)
		if ok and type(un) == "string" and un ~= "" then parts[#parts + 1] = un:lower() end
	elseif Entity.IsNPC and Entity.IsNPC(e) then
		local ok, un = pcall(NPC.GetUnitName, e)
		if ok and type(un) == "string" and un ~= "" then parts[#parts + 1] = un:lower() end
	end
	if Entity.GetUnitDesignerName then
		local ok, dn = pcall(Entity.GetUnitDesignerName, e)
		if ok and type(dn) == "string" and dn ~= "" then
			local ldn = dn:lower()
			if parts[1] ~= ldn then parts[#parts + 1] = ldn end
		end
	end
	local mdl = DCSP.plates.prop_model(e)
	if mdl and mdl ~= "" and parts[1] ~= mdl and parts[2] ~= mdl then
		parts[#parts + 1] = mdl
	end
	return table.concat(parts, " ")
end

function DCSP.plates.is_button_model(m)
	if not m then return false end
	return m:find("pressure_trigger", 1, true) ~= nil
		or m:find("ancient_trigger", 1, true) ~= nil
		or m:find("button", 1, true) ~= nil
		or m:find("pressure_plate", 1, true) ~= nil
		or m:find("floor_plate", 1, true) ~= nil
		or m:find("ready_pad", 1, true) ~= nil
		or m:find("start_pad", 1, true) ~= nil
		or m:find("star_pad", 1, true) ~= nil
end

-- queries inside the same 0.7s window don't hammer Entities.GetAll() and spike frame time.
function DCSP.plates.get_scene_lists(force)
	local t = DCSP.now()
	local ec = DCSP.run.ent_cache
	if not force and ec and t < ec.until_t then
		return ec.props, ec.airlocks
	end
	local props, airlocks, globe_balls, cannons, holdout_logic = {}, {}, {}, {}, nil
	for _, e in ipairs(DCSP.fight.entities()) do
		local cls = Entity.GetClassName(e)
		if cls == "C_DynamicProp" then
			props[#props + 1] = e
		elseif cls == "CDOTA_DarkCarnival_Logic_Airlock" then
			airlocks[#airlocks + 1] = e
		elseif cls == "CDOTA_DarkCarnival_RollingGlobeBall" then
			globe_balls[#globe_balls + 1] = e
		elseif cls == "CDOTA_DarkCarnival_HeroCannonballCannon" then
			cannons[#cannons + 1] = e
		elseif cls and cls:lower():find("holdout", 1, true) then
			holdout_logic = e
		end
	end
	DCSP.run.ent_cache = {props = props, airlocks = airlocks, globe_balls = globe_balls, cannons = cannons, holdout_logic = holdout_logic, until_t = t + 1.5}
	return props, airlocks
end

function DCSP.plates.get_globe_balls(force)
	DCSP.plates.get_scene_lists(force)
	return (DCSP.run.ent_cache and DCSP.run.ent_cache.globe_balls) or {}
end

function DCSP.plates.get_cannons(force)
	DCSP.plates.get_scene_lists(force)
	return (DCSP.run.ent_cache and DCSP.run.ent_cache.cannons) or {}
end

-- Locate a tight 3..6 cluster of C_DynamicProp pads (like the 2x2 red star plates) on flat traversable ground.
function DCSP.plates.find_cluster(hero, prefer_pos, max_dist, avoid_pos, avoid_r)
	local hpos = Entity.GetAbsOrigin(hero)
	local peers, ready, team_c = DCSP.plates.ally_info(hero)
	local ref = (ready[1] and ready[1].pos) or prefer_pos or team_c or hpos
	local rad = max_dist or 3800
	local all_props = DCSP.plates.get_scene_lists()
	local btn_props, any_props = {}, {}
	for _, e in ipairs(all_props) do
		if Entities.Contains(e) then
			local o = Entity.GetAbsOrigin(e)
			if (o - hpos):Length2D() <= rad or (o - ref):Length2D() <= 1400 then
				if GridNav.IsTraversable(o) then
					local m = DCSP.plates.prop_model(e)
					if DCSP.plates.is_button_model(m) then
						btn_props[#btn_props + 1] = o
					end
					any_props[#any_props + 1] = o
				end
			end
		end
	end
	local props = (#btn_props >= 3) and btn_props or any_props
	local n = #props
	if n < 3 then return {} end
	-- Connected components where edges are 85..340u on same elevation (|dz| < 40)
	local visited = {}
	local best_pts, best_score = nil, math.huge
	for i = 1, n do
		if not visited[i] then
			local comp = {i}
			visited[i] = true
			local head = 1
			while head <= #comp do
				local ci = comp[head]
				head = head + 1
				local cp = props[ci]
				for j = 1, n do
					if not visited[j] then
						local jp = props[j]
						if math.abs(jp.z - cp.z) < 40 then
							local d = (jp - cp):Length2D()
							if d >= 85 and d <= 340 then
								visited[j] = true
								comp[#comp + 1] = j
							end
						end
					end
				end
			end
			if #comp >= 3 and #comp <= 6 then
				local pts = {}
				local cx, cy, cz = 0, 0, 0
				for _, idx in ipairs(comp) do
					local p = props[idx]
					pts[#pts + 1] = p
					cx, cy, cz = cx + p.x, cy + p.y, cz + p.z
				end
				cx, cy, cz = cx / #pts, cy / #pts, cz / #pts
				local cvec = Vector(cx, cy, cz)
				-- Reject sprawled fence lines (max distance from centroid > 460u)
				local spread = 0
				for _, p in ipairs(pts) do
					local sd = (p - cvec):Length2D()
					if sd > spread then spread = sd end
				end
				if spread <= 460 then
					local skip = avoid_pos and avoid_r and (cvec - avoid_pos):Length2D() < avoid_r
					local has_ready = false
					for _, rp in ipairs(ready) do
						if (rp.pos - cvec):Length2D() <= 550 then has_ready = true break end
					end
					-- Reject plate clusters belonging to a retired/previous backstage behind a closed fence.
					-- Check reachability on the ACTUAL plate pads `pts` (never only on centroid `cvec`, which
					-- can sit on an impassable post/pillar), and use a heavy score penalty instead of hard-dropping
					-- when it might be the only visible cluster in the room.
					local any_path = true
					if not skip and not has_ready then
						local old_r = DCSP.run.in_airlock and 290 or ((not DCSP.backstage_open()) and 520 or 0)
						if old_r > 0 and DCSP.plates.is_old_point and DCSP.plates.is_old_point(cvec, old_r) then skip = true end
						if not skip and DCSP.run.in_airlock and DCSP.plates.path_ok then
							any_path = false
							for _, pt in ipairs(pts) do
								if DCSP.plates.path_ok(hpos, pt) then any_path = true break end
							end
						end
					end
					if not skip then
						local sc = (cvec - ref):Length2D()
						if #pts == 4 then sc = sc - 950 end
						if has_ready then sc = sc - 4200 end
						if not any_path then sc = sc + 3800 end
						if DCSP.run.in_airlock and not has_ready and DCSP.plates.point_visible then
							local vis = DCSP.plates.point_visible(cvec)
							if vis == false then sc = sc + 2600 end
						end
						if team_c and (team_c - cvec):Length2D() <= 680 then sc = sc - 1400 end
						if not DCSP.run.in_airlock and DCSP.run.safe and (cvec - DCSP.run.safe):Length2D() < 700 then sc = sc + 1600 end
						if sc < best_score then best_score, best_pts = sc, pts end
					end
				end
			end
		end
	end
	if not best_pts then return {} end
	table.sort(best_pts, function(a, b)
		local oa, ob = false, false
		for _, pe in ipairs(peers) do
			if (pe.pos - a):Length2D() < 88 then oa = true end
			if (pe.pos - b):Length2D() < 88 then ob = true end
		end
		if oa ~= ob then return not oa end
		return (a - hpos):Length2D() < (b - hpos):Length2D()
	end)
	return best_pts
end

-- Record the entrance Logic_Airlock right when stepping into backstage so we never lock onto it as the exit.
-- Geometry-agnostic (works in straight, L-, U-, and Z-shaped backstage rooms without invalid half-plane cuts).
function DCSP.plates.mark_entry_airlock(entry_pos)
	DCSP.run.entry_airlocks = DCSP.run.entry_airlocks or {}
	if not entry_pos then return end
	for _, e in ipairs(DCSP.fight.entities()) do
		if Entity.GetClassName(e) == "CDOTA_DarkCarnival_Logic_Airlock" then
			local o = Entity.GetAbsOrigin(e)
			if o and (o - entry_pos):Length2D() < 560 then
				DCSP.run.entry_airlocks[Entity.GetIndex(e)] = o
			end
		end
	end
end

function DCSP.plates.is_entry_airlock(e, o)
	if not DCSP.run.in_airlock or not e then return false end
	o = o or Entity.GetAbsOrigin(e)
	if not o then return false end
	if DCSP.run.entry_airlocks then
		local prev = DCSP.run.entry_airlocks[Entity.GetIndex(e)]
		if prev and (o - prev):Length2D() < 280 then return true end
	end
	return DCSP.run.airlock_entry ~= nil and (o - DCSP.run.airlock_entry):Length2D() < 560
end

-- Optional Fog-of-War check (returns true/false when Umbrella exposes FogOfWar, nil otherwise).
-- NOTE: Do NOT index _G here — Umbrella's Lua sandbox leaves _G as nil!
function DCSP.plates.point_visible(o)
	if not o then return nil end
	local fow = FogOfWar
	if fow and fow.IsPointVisible then
		local ok, res = pcall(fow.IsPointVisible, o)
		if ok and type(res) == "boolean" then return res end
	end
	return nil
end

-- Helper: append coordinate to a deduplicated list (entindex-independent previous-room memory).
local function push_old_pt(list, o, min_sep)
	if not o then return end
	local sep = min_sep or 110
	for _, p in ipairs(list) do
		if (o.x - p.x) ^ 2 + (o.y - p.y) ^ 2 < sep * sep and math.abs((o.z or 0) - (p.z or 0)) < 120 then
			return
		end
	end
	list[#list + 1] = {x = o.x, y = o.y, z = o.z or 0}
end

function DCSP.plates.is_old_point(o, rad)
	if not o then return false end
	local r2 = (rad or 210) ^ 2
	if DCSP.run.old_npc_pts then
		for _, p in ipairs(DCSP.run.old_npc_pts) do
			local dx, dy = o.x - p.x, o.y - p.y
			if dx * dx + dy * dy <= r2 and math.abs((o.z or 0) - p.z) < 160 then
				return true
			end
		end
	end
	if DCSP.run.old_plate_pts then
		-- Exact positions of retired backstage airlock pressure plates: tight 110u match so they are
		-- 100% rejected from any direction without expanding a wide ban circle into a close new room.
		for _, p in ipairs(DCSP.run.old_plate_pts) do
			local dx, dy = o.x - p.x, o.y - p.y
			if dx * dx + dy * dy <= 110 * 110 and math.abs((o.z or 0) - p.z) < 160 then
				return true
			end
		end
	end
	if DCSP.run.old_al_pts then
		-- CDOTA_DarkCarnival_Logic_Airlock sits ~640u above floor height (z=768 vs floor z=128),
		-- so match retired airlocks with a wide Z tolerance (< 820u).
		for _, p in ipairs(DCSP.run.old_al_pts) do
			local dx, dy = o.x - p.x, o.y - p.y
			if dx * dx + dy * dy <= r2 and math.abs((o.z or 0) - p.z) < 820 then
				return true
			end
		end
	end
	return false
end

-- Unit-safe previous-airlock check (handles entindex reuse AND respawned NPCs/chests on old rugs).
function DCSP.plates.is_old_npc(npc)
	if not npc then return false end
	local o = Entity.GetAbsOrigin(npc)
	if not o then return false end
	if DCSP.run.old_npcs then
		local old = DCSP.run.old_npcs[Entity.GetIndex(npc)]
		if old and (o - old):Length2D() < 280 then return true end
	end
	if DCSP.run.old_npc_pts then
		for _, p in ipairs(DCSP.run.old_npc_pts) do
			local dx, dy = o.x - p.x, o.y - p.y
			if dx * dx + dy * dy <= 210 * 210 and math.abs((o.z or 0) - p.z) < 160 then
				return true
			end
		end
	end
	return false
end

function DCSP.plates.is_bad_npc(npc)
	if not npc or not DCSP.run.bad_airlock_npcs then return false end
	local t = DCSP.now()
	local idx = Entity.GetIndex(npc)
	local rec = DCSP.run.bad_airlock_npcs[idx]
	if rec and t < rec.until_t then return true end
	local o = Entity.GetAbsOrigin(npc)
	if o then
		for _, r in pairs(DCSP.run.bad_airlock_npcs) do
			if t < r.until_t and r.pos then
				local dx, dy = o.x - r.pos.x, o.y - r.pos.y
				if dx * dx + dy * dy <= 165 * 165 then return true end
			end
		end
	end
	return false
end

function DCSP.plates.ban_npc(npc, dur, reason)
	if not npc then return end
	DCSP.run.bad_airlock_npcs = DCSP.run.bad_airlock_npcs or {}
	local idx = Entity.GetIndex(npc)
	local o = Entity.GetAbsOrigin(npc)
	DCSP.run.bad_airlock_npcs[idx] = {until_t = DCSP.now() + (dur or 45), pos = o and {x = o.x, y = o.y, z = o.z or 0} or nil}
	DCSP.log("airlock: banned unreachable target", NPC.GetUnitName(npc) or "?", idx, reason or "wall")
end

-- Continuously record visible non-dormant objects we actually saw in the current backstage
-- so even huge winding backstages are completely retired when we leave.
function DCSP.plates.track_airlock_entities(hero)
	if not DCSP.run.in_airlock or not hero then return end
	local t = DCSP.now()
	if t < (DCSP.run.next_al_track or 0) then return end
	DCSP.run.next_al_track = t + 0.8
	if type(DCSP.run.cur_airlock_seen) ~= "table" or type(DCSP.run.cur_airlock_seen.npcs) ~= "table" or type(DCSP.run.cur_airlock_seen.als) ~= "table" then
		DCSP.run.cur_airlock_seen = {npcs = {}, als = {}}
	end
	local seen_n = DCSP.run.cur_airlock_seen.npcs
	local seen_a = DCSP.run.cur_airlock_seen.als
	local hpos = Entity.GetAbsOrigin(hero)
	for _, n in ipairs(DCSP.fight.world()) do
		if Entity.IsAlive(n) and not Entity.IsDormant(n) then
			local nm = NPC.GetUnitName(n) or ""
			if nm:find(DCSP.NPC_PREFIX, 1, true) == 1 or nm == DCSP.SHOPKEEPER or nm == "npc_dota_dark_carnival_shrine"
				or nm == "npc_dota_dark_carnival_elite_chest" or nm:find("door_prize", 1, true)
				or nm == "npc_dota_building_airlock_indicator" then
				local o = Entity.GetAbsOrigin(n)
				if o and (o - hpos):Length2D() < 1600 and DCSP.plates.point_visible(o) ~= false then
					seen_n[Entity.GetIndex(n)] = o
				end
			end
		end
	end
	local _, airlocks = DCSP.plates.get_scene_lists()
	for _, e in ipairs(airlocks) do
		if Entities.Contains(e) and not Entity.IsDormant(e) then
			local o = Entity.GetAbsOrigin(e)
			if o and (o - hpos):Length2D() < 1600 and DCSP.plates.point_visible(o) ~= false then
				seen_a[Entity.GetIndex(e)] = o
			end
		end
	end
end

function DCSP.plates.retire_airlock(origin_override)
	DCSP.run.old_npcs = DCSP.run.old_npcs or {}
	DCSP.run.old_airlocks = DCSP.run.old_airlocks or {}
	DCSP.run.old_npc_pts = DCSP.run.old_npc_pts or {}
	DCSP.run.old_al_pts = DCSP.run.old_al_pts or {}
	DCSP.run.old_plate_pts = DCSP.run.old_plate_pts or {}
	if DCSP.run.cur_airlock_seen then
		for idx, o in pairs(DCSP.run.cur_airlock_seen.npcs or {}) do
			DCSP.run.old_npcs[idx] = o
			push_old_pt(DCSP.run.old_npc_pts, o, 110)
		end
		for idx, o in pairs(DCSP.run.cur_airlock_seen.als or {}) do
			DCSP.run.old_airlocks[idx] = o
			push_old_pt(DCSP.run.old_al_pts, o, 140)
		end
	end
	if DCSP.run.airlock and Entities.Contains(DCSP.run.airlock) then
		local o = Entity.GetAbsOrigin(DCSP.run.airlock)
		DCSP.run.old_airlocks[Entity.GetIndex(DCSP.run.airlock)] = o
		push_old_pt(DCSP.run.old_al_pts, o, 140)
	end
	for idx, o in pairs(DCSP.run.entry_airlocks or {}) do
		DCSP.run.old_airlocks[idx] = o
		push_old_pt(DCSP.run.old_al_pts, o, 140)
	end
	local hero = Heroes.GetLocal()
	local hpos = origin_override or (hero and Entity.GetAbsOrigin(hero)) or nil
	local ref = origin_override or DCSP.run.airlock_entry or hpos
	local function near_room(o, r)
		if not o then return false end
		if ref and (o - ref):Length2D() < r then return true end
		if not origin_override and hpos and (o - hpos):Length2D() < r then return true end
		return false
	end
	if ref or hpos then
		local anchor_p = ref or hpos
		local retired_als = {}
		local all_ents = DCSP.fight.entities()
		for _, e in ipairs(all_ents) do
			if Entity.GetClassName(e) == "CDOTA_DarkCarnival_Logic_Airlock" then
				local o = Entity.GetAbsOrigin(e)
				if near_room(o, 1100) then
					DCSP.run.old_airlocks[Entity.GetIndex(e)] = o
					push_old_pt(DCSP.run.old_al_pts, o, 140)
					retired_als[#retired_als + 1] = o
				end
			end
		end
		if #retired_als > 0 then
			for _, e in ipairs(all_ents) do
				if Entity.GetClassName(e) == "C_DynamicProp" then
					local o = Entity.GetAbsOrigin(e)
					if o and DCSP.plates.is_button_model(DCSP.plates.prop_model(e)) then
						for _, ao in ipairs(retired_als) do
							if (o - ao):Length2D() <= 460 then
								push_old_pt(DCSP.run.old_plate_pts, o, 75)
								break
							end
						end
					end
				end
			end
		end
		for _, n in ipairs(DCSP.fight.world()) do
			if Entity.IsAlive(n) then
				local nm = NPC.GetUnitName(n) or ""
				if nm:find(DCSP.NPC_PREFIX, 1, true) == 1 or nm == DCSP.SHOPKEEPER or nm == "npc_dota_dark_carnival_shrine"
					or nm == "npc_dota_dark_carnival_elite_chest" or nm:find("door_prize", 1, true)
					or nm == "npc_dota_building_airlock_indicator" then
					local o = Entity.GetAbsOrigin(n)
					-- Retire entities that belong to the room we just left (visible/close & path-connected),
					-- without retiring entities sitting inside an UNVISITED adjacent backstage across a wall/arena!
					local vis = DCSP.plates.point_visible(o)
					local is_lit = not Entity.IsDormant(n) and vis ~= false
					local in_cur = (is_lit and near_room(o, 2600) and (not DCSP.plates.near_path_ok or DCSP.plates.near_path_ok(anchor_p, o, 220)))
						or near_room(o, 650)
					if in_cur then
						DCSP.run.old_npcs[Entity.GetIndex(n)] = o
						push_old_pt(DCSP.run.old_npc_pts, o, 110)
					end
				end
			end
		end
	end
end

local function find_airlock(hero)
	local peers, ready, team_c = DCSP.plates.ally_info(hero)
	local hpos = Entity.GetAbsOrigin(hero)
	local bad_map = DCSP.run.bad_airlocks or {}
	local old_map = DCSP.run.old_airlocks or {}
	local function is_old_al(e, o)
		local prev = old_map[Entity.GetIndex(e)]
		if prev ~= nil and (o - prev):Length2D() < 280 then return true end
		if DCSP.run.old_al_pts then
			for _, p in ipairs(DCSP.run.old_al_pts) do
				local dx, dy = o.x - p.x, o.y - p.y
				if dx * dx + dy * dy <= 310 * 310 and math.abs((o.z or 0) - p.z) < 160 then
					return true
				end
			end
		end
		return false
	end
	local function ready_near(o)
		for _, rp in ipairs(ready) do
			if (rp.pos - o):Length2D() <= 680 then return true end
		end
		return false
	end
	if DCSP.run.in_airlock and DCSP.run.airlock and Entities.Contains(DCSP.run.airlock) then
		local cidx = Entity.GetIndex(DCSP.run.airlock)
		local cached_o = Entity.GetAbsOrigin(DCSP.run.airlock)
		local bad = bad_map[cidx] == true or is_old_al(DCSP.run.airlock, cached_o)
			or (DCSP.plates.is_entry_airlock(DCSP.run.airlock, cached_o) and not ready_near(cached_o))
		for _, rp in ipairs(ready) do
			if (rp.pos - cached_o):Length2D() > 700 then bad = true break end
		end
		if not bad and not ready[1] and team_c and DCSP.run.airlock_entry then
			local td = (team_c - DCSP.run.airlock_entry):Length2D()
			local cd = (cached_o - DCSP.run.airlock_entry):Length2D()
			if td > cd + 700 and (team_c - cached_o):Length2D() > 800 then bad = true end
		end
		if not bad then return DCSP.run.airlock end
		DCSP.run.airlock = nil
	end
	local anchor = Entity.GetAbsOrigin(hero)
	if ready[1] then
		anchor = ready[1].pos
	elseif DCSP.run.in_airlock then
		local entry = DCSP.run.airlock_entry
		-- Prefer the room's event NPC / shopkeeper (the exit plates always sit beside them), then grouped allies
		local npc = nearest_npc(hero, function(name, n)
			if not (name:find(DCSP.NPC_PREFIX, 1, true) == 1 or name == DCSP.SHOPKEEPER) then return false end
			if DCSP.plates.is_old_npc(n) or DCSP.plates.is_bad_npc(n) then return false end
			local no = Entity.GetAbsOrigin(n)
			if DCSP.plates.point_visible(no) == false then return false end
			if DCSP.plates.near_path_ok and not DCSP.plates.near_path_ok(hpos, no, 150) then return false end
			return not entry or (no - entry):Length2D() > 380
		end, 4600) or nearest_npc(hero, function(name, n)
			if not (name:find(DCSP.NPC_PREFIX, 1, true) == 1 or name == DCSP.SHOPKEEPER) then return false end
			if DCSP.plates.is_old_npc(n) or DCSP.plates.is_bad_npc(n) then return false end
			local no = Entity.GetAbsOrigin(n)
			if DCSP.plates.near_path_ok and not DCSP.plates.near_path_ok(hpos, no, 150) then return false end
			return true
		end, 4600)
		if team_c and entry and (team_c - entry):Length2D() > 500 then
			anchor = team_c
		elseif npc then
			anchor = Entity.GetAbsOrigin(npc)
		elseif team_c then
			anchor = team_c
		elseif entry then
			local best_p, best_pd = nil, 450
			for _, pe in ipairs(peers) do
				local pd = (pe.pos - entry):Length2D()
				if pd > best_pd then best_p, best_pd = pe.pos, pd end
			end
			if best_p then anchor = best_p end
		end
	elseif DCSP.run.arrow then
		anchor = DCSP.run.arrow
	elseif team_c then
		anchor = team_c
	end
	local cands = {}
	local _, airlocks = DCSP.plates.get_scene_lists()
	for _, e in ipairs(airlocks) do
		if Entities.Contains(e) then
			local o = Entity.GetAbsOrigin(e)
			local d = (o - anchor):Length2D()
			if d < 5800 then
				cands[#cands + 1] = {
					e = e, o = o, d = d,
					bad = bad_map[Entity.GetIndex(e)] == true,
					old = is_old_al(e, o),
					entry = DCSP.plates.is_entry_airlock(e, o),
				}
			end
		end
	end
	local has_non_spawn = false
	if not DCSP.run.in_airlock and DCSP.run.safe and not ready[1] then
		for _, c in ipairs(cands) do
			if (c.o - DCSP.run.safe):Length2D() > 850 and not c.old then has_non_spawn = true break end
		end
	end
	local best, pick = math.huge, nil
	for _, c in ipairs(cands) do
		local skip = false
		local sc = c.d
		if DCSP.run.in_airlock then
			-- Inside backstage, NEVER return the closed entrance arch or a retired/banned arch
			-- unless an ally is already standing ready on it.
			-- NOTE: Logic_Airlock itself often sits INSIDE an unwalkable archway wall, so check a ring
			-- around it and only penalize (never hard-skip the room's only exit arch!).
			if (c.entry or c.old or c.bad) and not ready_near(c.o) then skip = true end
			if not skip and not ready_near(c.o) and DCSP.plates.near_path_ok and not DCSP.plates.near_path_ok(hpos, c.o, 220) then
				sc = sc + 3400
			end
		elseif not ready[1] then
			if c.old or c.bad then skip = true end
			if has_non_spawn and (c.o - DCSP.run.safe):Length2D() < 750 then skip = true end
		end
		if DCSP.run.in_airlock and not ready_near(c.o) and DCSP.plates.point_visible(c.o) == false then
			sc = sc + 2600
		end
		if not skip and sc < best then
			best, pick = sc, c.e
		end
	end
	if DCSP.run.in_airlock then DCSP.run.airlock = pick end
	return pick
end

-- Drops from crates and kills; walking over one takes it. The entity list is scanned once a second.
-- Classify a ground pickup (`CDOTA_DarkCarnival_Pickup` or `CDOTA_Item_Physical`) so we can:
--  1) skip HP/mana orbs/potions when hero already has full HP/mana (>= 88%)
--  2) always prioritize bonus lives, boss coins, tomes, and own affixes
--  3) reject teammate-owned affixes/drops immediately when ownership fields exist
function DCSP.plates.pickup_desc(e)
	local parts = {}
	local cn = Entity.GetClassName(e)
	if cn and cn ~= "" then parts[#parts + 1] = cn:lower() end
	local un = Entity.GetUnitName and Entity.GetUnitName(e)
	if type(un) == "string" and un ~= "" then parts[#parts + 1] = un:lower() end
	if PhysicalItems and PhysicalItems.GetItem then
		local ok_pi, it = pcall(PhysicalItems.GetItem, e)
		if ok_pi and it then
			local ok_nm, nm = pcall(Ability.GetName, it)
			if ok_nm and type(nm) == "string" and nm ~= "" then parts[#parts + 1] = nm:lower() end
		end
	end
	if Entity.GetModelName then
		local ok_m, m = pcall(Entity.GetModelName, e)
		if ok_m and type(m) == "string" and m ~= "" then parts[#parts + 1] = m:lower() end
	end
	if Entity.GetField then
		for _, fld in ipairs({"m_szPickupName", "m_strPickupName", "m_iszPickupName", "m_szItemName", "m_hItem"}) do
			local ok_f, fv = pcall(Entity.GetField, e, fld, false)
			if ok_f and fv then
				if type(fv) == "string" and fv ~= "" then
					parts[#parts + 1] = fv:lower()
				elseif type(fv) == "userdata" and Entity.IsEntity and Entity.IsEntity(fv) then
					local ok_an, an = pcall(Ability.GetName, fv)
					if ok_an and type(an) == "string" and an ~= "" then parts[#parts + 1] = an:lower() end
				end
			end
		end
	end
	return table.concat(parts, " ")
end

function DCSP.plates.classify_pickup(e)
	local s = DCSP.plates.pickup_desc(e)
	-- Check bonus lives & revives FIRST so "heart_container"/"life" is never mistaken for an HP orb
	if s:find("extra_life", 1, true) or s:find("bonus_life", 1, true) or s:find("life_pickup", 1, true)
		or s:find("item_dark_carnival_life", 1, true) or s:find("revive", 1, true) or s:find("aegis", 1, true)
		or s:find("1up", 1, true) or s:find("heart_container", 1, true) or s:find("phoenix_ash", 1, true) then
		return "life", s
	end
	-- Affixes / scrolls / socket tools / souvenirs / relics
	if s:find("affix", 1, true) or s:find("scroll", 1, true) or s:find("augment", 1, true)
		or s:find("socket_tool", 1, true) or s:find("relic_", 1, true) or s:find("souvenir", 1, true) then
		return "affix", s
	end
	-- Coins / gold bags / tickets / cogs / treasure
	if s:find("coin", 1, true) or s:find("gold", 1, true) or s:find("bag_of_gold", 1, true)
		or s:find("goblins_greed", 1, true) or s:find("treasure", 1, true) or s:find("jackpot", 1, true)
		or s:find("ticket", 1, true) or s:find("cog", 1, true) or s:find("gem", 1, true)
		or s:find("bounty", 1, true) or s:find("dollar", 1, true) or s:find("money", 1, true) then
		return "coin", s
	end
	-- Tomes / XP / shards / stat books
	if s:find("tome", 1, true) or s:find("aghanim", 1, true) or s:find("shard", 1, true)
		or s:find("xp_pickup", 1, true) or s:find("wisdom", 1, true) or s:find("book", 1, true)
		or s:find("attribute", 1, true) or s:find("star", 1, true) or s:find("cheese", 1, true) then
		return "tome", s
	end
	-- Pure mana pickups (clarities, mangoes, mana potions, blue orbs)
	if s:find("mana", 1, true) or s:find("mp_orb", 1, true) or s:find("mp_pot", 1, true)
		or s:find("clarity", 1, true) or s:find("mango", 1, true) or s:find("famango", 1, true)
		or s:find("blue_potion", 1, true) or s:find("potion_blue", 1, true) or s:find("orb_blue", 1, true)
		or s:find("bottle_mp", 1, true) or s:find("arcane_orb", 1, true) or s:find("soda", 1, true) then
		return "mana", s
	end
	-- Pure HP healing pickups (salves, flasks, tangos, meat/food, health potions, red/green heal orbs)
	if s:find("health", 1, true) or s:find("heal", 1, true) or s:find("hp_orb", 1, true) or s:find("hp_pot", 1, true)
		or s:find("salve", 1, true) or s:find("flask", 1, true) or s:find("tango", 1, true)
		or s:find("faerie", 1, true) or s:find("meat", 1, true) or s:find("drumstick", 1, true)
		or s:find("turkey", 1, true) or s:find("chicken", 1, true) or s:find("ham", 1, true)
		or s:find("apple", 1, true) or s:find("cake", 1, true) or s:find("food", 1, true)
		or s:find("candy_heal", 1, true) or s:find("lollipop", 1, true) or s:find("popcorn", 1, true)
		or s:find("hotdog", 1, true) or s:find("pretzel", 1, true) or s:find("red_potion", 1, true)
		or s:find("potion_red", 1, true) or s:find("potion_green", 1, true) or s:find("green_potion", 1, true)
		or s:find("orb_red", 1, true) or s:find("orb_green", 1, true) or s:find("cube_green", 1, true)
		or s:find("green_cube", 1, true) or s:find("heal_box", 1, true) or s:find("hp_box", 1, true)
		or s:find("medkit", 1, true) or s:find("candy", 1, true) or s:find("berry", 1, true)
		or s:find("lotus", 1, true) or s:find("cookie", 1, true) or s:find("donut", 1, true)
		or s:find("elixir", 1, true) or s:find("present", 1, true) or s:find("gift", 1, true)
		or s:find("regen", 1, true) or s:find("heart_small", 1, true) or s:find("bottle_hp", 1, true) then
		return "hp", s
	end
	-- Hazards on ground (never pick up!)
	if s:find("banana", 1, true) or s:find("peel", 1, true) or s:find("bomb", 1, true)
		or s:find("mine", 1, true) or s:find("trap", 1, true) or s:find("hazard", 1, true) then
		return "hazard", s
	end
	-- Generic "life" after healing checks
	if s:find("life", 1, true) then return "life", s end
	return "other", s
end

function DCSP.plates.is_other_owner(hero, e)
	if not (Entity.GetField and hero and e) then return false end
	local my_pid = nil
	if Hero and Hero.GetPlayerID then
		local ok_p, pid = pcall(Hero.GetPlayerID, hero)
		if ok_p and type(pid) == "number" and pid >= 0 then my_pid = pid end
	end
	if not my_pid then
		local ok_p, pid = pcall(Entity.GetField, hero, "m_iPlayerID", false)
		if ok_p and type(pid) == "number" and pid >= 0 then my_pid = pid end
	end
	if my_pid then
		for _, fld in ipairs({"m_iOwnerPlayerID", "m_nPlayerOwnerID", "m_nTargetPlayerID", "m_iPlayerOwnerID", "m_iPlayerID"}) do
			local ok_f, ov = pcall(Entity.GetField, e, fld, false)
			if ok_f and type(ov) == "number" and ov >= 0 and ov ~= my_pid then
				return true
			end
		end
	end
	return false
end

function DCSP.plates.mana_frac(hero)
	local mm = NPC.GetMaxMana and NPC.GetMaxMana(hero) or 0
	if not mm or mm <= 1 then return 1.0 end
	local m = NPC.GetMana and NPC.GetMana(hero) or 0
	return m / mm
end

local function nearest_pickup_body(hero, radius, opts)
	local t = DCSP.now()
	-- Boss/captain alive anywhere near the current fight: never detour for coins first.
	if opts and opts.coins_only then
		local hpos = Entity.GetAbsOrigin(hero)
		if hpos then
			local boss_room = DCSP.run.boss_room or (DCSP.run.objectives and DCSP.run.objectives.DefeatBoss ~= nil)
			for _, u in ipairs(DCSP.fight.enemies(hero, hpos, boss_room and 5000 or 2400)) do
				if DCSP.fight.is_captain_or_above(u) then return nil end
			end
		end
	end
	local scan_interval = (opts and opts.fast) and 0.35 or 0.75
	if t >= (DCSP.run.next_pickup_scan or 0) then
		DCSP.run.next_pickup_scan = t + scan_interval
		local ps0 = os.clock()
		local list, seen = {}, {}
		local all_e = DCSP.fight.entities()
		if type(all_e) == "table" then
			for _, e in pairs(all_e) do
				if e and Entity.IsEntity(e) then
					local cn = Entity.GetClassName(e) or ""
					local is_phys = (cn == "CDOTA_Item_Physical" or cn == "C_DOTA_Item_Physical")
					local is_rune = (cn == "CDOTA_Item_Rune" or cn == "C_DOTA_Item_Rune")
					if cn == "CDOTA_DarkCarnival_Pickup" or cn == "C_DOTA_DarkCarnival_Pickup" or is_phys or is_rune then
						local idx = Entity.GetIndex(e)
						if not seen[idx] then
							seen[idx] = true
							list[#list + 1] = {e = e, idx = idx, phys = is_phys, rune = is_rune}
						end
					end
				end
			end
		end
		local plist = DCSP.fight.physical_items()
		if type(plist) == "table" then
			for _, pi in pairs(plist) do
				if pi and Entity.IsEntity(pi) then
					local idx = Entity.GetIndex(pi)
					if not seen[idx] then
						seen[idx] = true
						list[#list + 1] = {e = pi, idx = idx, phys = true}
					end
				end
			end
		end
		-- Runes (including Arc Warden's Runic Infusion drops) live in their own list on some
		-- builds, so collect them explicitly instead of relying on PhysicalItems.
		if Runes and Runes.GetAll then
			local ok_rn, rlist = pcall(Runes.GetAll)
			if ok_rn and type(rlist) == "table" then
				for _, rn in ipairs(rlist) do
					if rn and Entity.IsEntity(rn) then
						local idx = Entity.GetIndex(rn)
						if not seen[idx] then
							seen[idx] = true
							list[#list + 1] = {e = rn, idx = idx, phys = false, rune = true}
						end
					end
				end
			end
		end
		DCSP.run.pickups = list
		local scan_ms = (os.clock() - ps0) * 1000
		DCSP.perf_add("pickup_scan", scan_ms)
	end
	DCSP.run.pickup_skip = DCSP.run.pickup_skip or {}
	DCSP.run.pickup_skip_temp = DCSP.run.pickup_skip_temp or {}
	DCSP.run.pickup_meta = DCSP.run.pickup_meta or {}
	local pos = Entity.GetAbsOrigin(hero)
	local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
	local mp = DCSP.plates.mana_frac(hero)
	local include_phys = opts == nil or opts.include_physical ~= false
	local coins_only = opts and opts.coins_only == true
	local heal_priority = opts and opts.heal_priority == true
	local heal_only = opts and opts.heal_only == true
	local check_path = opts and opts.check_path == true
	local safe_only = opts and opts.safe_only == true
	local allow_hp_t = (opts and opts.hp_thresh) or 0.86
	local allow_mp_t = (opts and opts.mp_thresh) or 0.86
	local best_sc, pick, pick_info = math.huge, nil, nil
	for _, rec in ipairs(DCSP.run.pickups or {}) do
		local e, idx = rec.e, rec.idx
		if (include_phys or not rec.phys)
			and Entities.Contains(e) and not Entity.IsDormant(e)
			and not DCSP.run.pickup_skip[idx]
			and not (DCSP.run.pickup_skip_temp[idx] and t < DCSP.run.pickup_skip_temp[idx]) then
			local o = Entity.GetAbsOrigin(e)
			if o and math.abs((o.z or pos.z) - pos.z) <= 280 then
				local d = (o - pos):Length2D()
				if d <= radius then
					local meta = DCSP.run.pickup_meta[idx]
					if rec.rune then
						-- Runes are neutral: never treat them as another player's drop.
						meta = {e = e, other = false, kind = "rune", desc = "rune"}
						DCSP.run.pickup_meta[idx] = meta
					elseif not meta or meta.e ~= e then
						local other_own = DCSP.plates.is_other_owner(hero, e)
						local k_p, d_p = nil, nil
						if not other_own then k_p, d_p = DCSP.plates.classify_pickup(e) end
						meta = {e = e, other = other_own, kind = k_p, desc = d_p}
						DCSP.run.pickup_meta[idx] = meta
					end
					if meta.other then
						DCSP.run.pickup_skip[idx] = true
					elseif DCSP.plates.is_old_point(o, 220) then
						DCSP.run.pickup_skip[idx] = true
					else
						local kind, desc = meta.kind, meta.desc
						-- One-time debug inspect of unknown pickup models so we can expand classify_pickup if needed
						if kind == "other" and DCSP.ui.debug and DCSP.ui.debug:Get() then
							DCSP.run.pickup_seen_dbg = DCSP.run.pickup_seen_dbg or {}
							if not DCSP.run.pickup_seen_dbg[desc] then
								DCSP.run.pickup_seen_dbg[desc] = true
								DCSP.log("pickup dbg", desc:sub(1, 90))
							end
						end
						local skip_kind = (kind == "hazard")
							or (kind == "hp" and hp >= allow_hp_t)
							or (kind == "mana" and mp >= allow_mp_t)
							or (kind == "other" and not rec.phys and hp >= 0.84 and mp >= 0.78 and d > 180)
							or (heal_only and kind ~= "hp" and kind ~= "life" and not (kind == "other" and hp < 0.45 and not rec.phys))
							or (coins_only and kind ~= "coin" and kind ~= "life" and kind ~= "tome" and kind ~= "affix" and kind ~= "rune" and (kind ~= "other" or not rec.phys))
							or (coins_only and kind == "other" and hp >= 0.90 and mp >= 0.85 and not rec.phys and d > 220)
						-- Regeneration runes are emergency healing only; every other rune is a buff
						-- and is worth walking over (Arc Warden's own Runic Infusion drops included).
						if not skip_kind and kind == "rune" then
							local is_regen = false
							if Rune and Rune.GetRuneType then
								local ok_rt, rt = pcall(Rune.GetRuneType, e)
								local regen_type = Enum and Enum.RuneType and Enum.RuneType.DOTA_RUNE_REGENERATION or 4
								is_regen = ok_rt and rt == regen_type
							end
							if is_regen and hp >= 0.50 and mp >= 0.50 then skip_kind = true end
						end
						-- Never detour backwards away from the exit for heal/mana/unknown orbs when healthy
						if not skip_kind and opts and opts.exit_pos and (kind == "hp" or kind == "mana" or kind == "other") and hp >= 0.72 then
							local d_me_ex = (pos - opts.exit_pos):Length2D()
							local d_it_ex = (o - opts.exit_pos):Length2D()
							if d_it_ex > d_me_ex + 200 and d > 180 then
								skip_kind = true
							end
						end
						-- Don't waste backpack/pickup attempts on teammate/unpickable physical items if inventory is totally 9/9 full (unless coin/life/tome)
						if not skip_kind and rec.phys and kind == "affix" then
							local has_free = false
							for sl = 0, 8 do
								if not NPC.GetItemByIndex(hero, sl) then has_free = true; break end
							end
							if not has_free then skip_kind = true end
						end
						if not skip_kind and safe_only then
							if DCSP.shared.danger_at and DCSP.shared.danger_at(o.x, o.y) > 0.25 then
								skip_kind = true
							end
						end
						if not skip_kind and check_path then
							if not DCSP.plates.near_path_ok(pos, o, 110) then
								skip_kind = true
							end
						end
						if not skip_kind then
							-- Priority bias: when low HP with heal_priority, rush healing cubes/orbs first!
							local bonus
							if heal_priority and hp < 0.58 then
								bonus = (kind == "hp" and -1400)
									or (kind == "life" and -900)
									or (kind == "other" and -480)
									or (kind == "coin" and -160)
									or 0
							else
								bonus = (kind == "life" and -420)
									or (kind == "coin" and -90)
									or (kind == "affix" and -220)
									or (kind == "tome" and -200)
									or (kind == "rune" and -160)
									or (kind == "hp" and hp < 0.48 and -520)
									or 0
							end
							local sc = d + bonus
							if sc < best_sc then
								best_sc, pick, pick_info = sc, e, {idx = idx, phys = rec.phys, kind = kind, pos = o, d = d}
							end
						end
					end
				end
			end
		end
	end
	return pick, pick_info
end

local function nearest_pickup(hero, radius, opts)
	local p0 = os.clock()
	local a, b = nearest_pickup_body(hero, radius, opts)
	DCSP.perf_add("pickup_all", (os.clock() - p0) * 1000)
	return a, b
end

-- Walk to or interact with a ground pickup with strict timeout protection against teammate-owned affixes
-- and full-HP/MP orbs that cannot be consumed. Returns true if an action was taken.
function DCSP.plates.approach_pickup(hero, e, info, max_walk_s)
	if not (e and Entities.Contains(e) and not Entity.IsDormant(e)) then
		DCSP.run.pickup_watch = nil
		return false
	end
	local t = DCSP.now()
	local idx = (info and info.idx) or Entity.GetIndex(e)
	local o = (info and info.pos) or Entity.GetAbsOrigin(e)
	local is_phys = info and info.phys == true
	local kind = (info and info.kind) or "other"
	local pos = Entity.GetAbsOrigin(hero)
	local d = (o - pos):Length2D()
	DCSP.run.pickup_skip = DCSP.run.pickup_skip or {}
	DCSP.run.pickup_skip_temp = DCSP.run.pickup_skip_temp or {}

	local pw = DCSP.run.pickup_watch
	if not pw or pw.idx ~= idx then
		pw = {idx = idx, started = t, arrived = nil, clicked = 0, last_pos = pos, move_t = t}
		DCSP.run.pickup_watch = pw
	end
	if (pos - pw.last_pos):Length2D() > 38 then
		pw.last_pos, pw.move_t = pos, t
	end
	local arrive_r = is_phys and 175 or 72
	if d <= arrive_r then
		pw.arrived = pw.arrived or t
		local hold_s = t - pw.arrived
		local max_hold = is_phys and 1.15 or 0.90
		if hold_s >= max_hold then
			-- Still on the ground after standing right on it / clicking PICKUP_ITEM:
			-- if unknown pickup while hero is near-full HP/MP, assume full heal/mana orb (temp skip 10s);
			-- otherwise permanently skip (teammate's affix or already-claimed drop)!
			local hp = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))
			local mp = DCSP.plates.mana_frac(hero)
			if not is_phys and kind == "other" and (hp >= 0.94 or mp >= 0.94) then
				DCSP.run.pickup_skip_temp[idx] = t + 10.0
				DCSP.log("pickup: temp skip full-resource orb", idx)
			else
				DCSP.run.pickup_skip[idx] = true
				DCSP.log("pickup: skipping unpickable/ally drop", kind, idx)
			end
			DCSP.run.pickup_watch = nil
			return false
		end
	elseif (t - pw.started > (max_walk_s or 4.0)) or (t - pw.move_t > 2.0 and not NPC.IsStunned(hero)) then
		DCSP.run.pickup_skip[idx] = true
		DCSP.run.pickup_watch = nil
		DCSP.log("pickup: skipping unreachable drop", kind, idx)
		return false
	end

	DCSP.set_task("pickup")
	if is_phys and d <= 260 then
		if t >= (pw.clicked or 0) then
			pw.clicked = t + 0.45
			if DCSP.ORDER.DOTA_UNIT_ORDER_PICKUP_ITEM then
				DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_PICKUP_ITEM, e)
			else
				DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_MOVE_TO_TARGET, e)
			end
		end
	elseif d <= 130 then
		DCSP.move_to(o, false)
	else
		DCSP.walk_to(o, false)
	end
	return true
end

-- Seconds left on the stage clock, from the mode's own entity (nil until it turns up).
local function phase_left()
	local gm = DCSP.run.gamemode
	if not (gm and Entities.Contains(gm)) then
		gm = nil
		if DCSP.now() >= (DCSP.run.next_gm_scan or 0) then
			DCSP.run.next_gm_scan = DCSP.now() + 5
			for _, e in ipairs(DCSP.fight.entities()) do
				if Entity.GetClassName(e) == "CDOTA_DarkCarnival_GameMode" then gm = e break end
			end
		end
		DCSP.run.gamemode = gm
	end
	if gm then
		local rn = Entity.GetField(gm, "m_nCurrentRoundNumber")
		if type(rn) == "number" and rn > 0 then DCSP.shared.round_num = rn end
	end
	local left = gm and Entity.GetField(gm, "m_nPhaseTimeLeft")
	-- -1 between stages
	if type(left) == "number" and left >= 0 then return left end
	-- fallback: the "ten seconds left" notice
	if DCSP.run.ten_left then return math.max(0, 10 - (DCSP.now() - DCSP.run.ten_left)) end
	return nil
end

-- Stage 1 and 2 finale bosses leave when the 120 s clock runs out; only Cogliacci (rounds 14-15)
-- has to die. If the boss won't go down in time, just stay alive until the clock frees the way.
local function boss_out_of_reach(hero)
	local round = DCSP.run.gamemode and Entity.GetField(DCSP.run.gamemode, "m_nCurrentRoundNumber")
	local left = phase_left()
	-- rounds 11-13 have no boss, so 12 splits the finales from Cogliacci whichever way rounds count
	if type(round) ~= "number" or round >= 12 or not left then return false end
	-- Stay aggressive unless timer is actually getting low!
	if left > 42 then
		DCSP.run.boss_hopeless = false
		return false
	end
	local boss
	for _, u in ipairs(DCSP.fight.enemies(hero, Entity.GetAbsOrigin(hero), 14000)) do
		local un = NPC.GetUnitName(u.npc) or ""
		if un:find("_automaton$") or NPC.IsBoss(u.npc) or un:find("_boss_", 1, true) then
			boss = u
			break
		end
	end
	if not boss then return false end
	-- Never give up on a killable boss (below 58% HP) — fight to the death!
	local bmax = math.max(1, Entity.GetMaxHealth(boss.npc))
	if boss.hp / bmax < 0.58 then
		DCSP.run.boss_hopeless = false
		return false
	end
	local t = DCSP.now()
	local samples = DCSP.run.boss_samples or {}
	DCSP.run.boss_samples = samples
	if #samples == 0 or t - samples[#samples].t >= 1 then samples[#samples + 1] = {t = t, hp = boss.hp} end
	while #samples > 1 and t - samples[1].t > 45 do table.remove(samples, 1) end
	local first = samples[1]
	-- Require a full 36s damage window so invulnerable/jump/spotlight phases never falsely abort DPS!
	if t - first.t < 36 then return false end
	local rate = (first.hp - boss.hp) / (t - first.t)
	local near_allies = 0
	for _, ally in ipairs(Heroes.InRadius(Vector(boss.x, boss.y, boss.z or 0), 1800, Entity.GetTeamNum(hero), Enum.TeamType.TEAM_FRIEND, true, true) or {}) do
		if ally ~= hero and Entity.IsAlive(ally) and not NPC.IsIllusion(ally) then
			near_allies = near_allies + 1
		end
	end
	-- Much stricter threshold: only concede a truly hopeless unkillable DPS wall in the final seconds
	local margin = near_allies >= 2 and 1.95 or 1.60
	local hopeless = (rate <= 0 and left < 22) or (rate > 0 and boss.hp / rate > left * margin and left < 30)
	if hopeless ~= DCSP.run.boss_hopeless then
		DCSP.log("boss", hopeless and "out of reach, surviving the clock" or "within reach", string.format("hp %.0f, %.0f/s, %.0fs left", boss.hp, rate, left))
	end
	DCSP.run.boss_hopeless = hopeless
	return hopeless
end

--#region Pathing
-- Our own path search on the 64-unit nav grid. GridNav.BuildPath doesn't know the stage's fences
-- and props; this one also treats walls learned by bumping into them (run.wall_cells) as shut.
local GRID = 64
local function cell_of(v) return math.floor(v / GRID) end
local function grid_key(cx, cy) return (cx + 1024) * 4096 + (cy + 1024) end

local function wall_cell_blocked(cells, k, t)
	if not cells then return false end
	local exp = cells[k]
	return exp ~= nil and t < exp
end

-- remember a wall point the nav grid doesn't have (with TTL so narrow corridors never stay sealed)
local function learn_wall_cell(x, y, ttl)
	DCSP.run.wall_cells = DCSP.run.wall_cells or {}
	local t = DCSP.now()
	local key = grid_key(cell_of(x), cell_of(y))
	-- During an open-exit rush (or a clocked Survive/DefeatBoss arena) a stamped "wall" inside the
	-- only corridor seals it. Keep those walls short so they decay before they misroute the hero.
	local ttl_eff = ttl or 45
	if DCSP.run.backstage_since or DCSP.run.timed_stage then ttl_eff = math.min(ttl_eff, 8) end
	local until_t = t + ttl_eff
	local cur = DCSP.run.wall_cells[key]
	if cur and cur > t then
		-- Already a live wall cell: only extend expiry. The wall SET is unchanged,
		-- so keep wall_version stable and the A* nav cache stays valid.
		DCSP.run.wall_cells[key] = math.max(cur, until_t)
		return
	end
	DCSP.run.wall_cells[key] = until_t
	DCSP.run.wall_version = (DCSP.run.wall_version or 0) + 1
end

-- the Dodger plans its escapes over the same wall map
DCSP.shared.learn_wall = learn_wall_cell
DCSP.shared.blocked_at = function(x, y)
	return wall_cell_blocked(DCSP.run.wall_cells, grid_key(cell_of(x), cell_of(y)), DCSP.now())
end

-- Cached spatial index of active map trees & temp trees (Umbrella API v2.0: GridNav.IsTraversable
-- checks terrain flags only and returns true right on top of C_DOTA_MapTree trunks!).
-- Static map trees never move, so we bucket Trees.GetAll() ONCE per match into 2048u chunks instead of
-- scanning all ~3,500 map trees every 1.2s (which caused 25-30ms think spikes even out of combat!).
function DCSP.plates.get_tree_cache()
	local f = GlobalVars.GetFrameCount()
	local tc = DCSP.run.tree_cache
	if tc and tc.last_f == f then return tc end
	local t = DCSP.now()
	local hero = Heroes.GetLocal()
	local hpos = hero and Entity.GetAbsOrigin(hero) or nil
	if tc and t < tc.until_t then
		if not hpos or not tc.hx then tc.last_f = f; return tc end
		local dx, dy = hpos.x - tc.hx, hpos.y - tc.hy
		if dx * dx + dy * dy <= 750 * 750 then tc.last_f = f; return tc end
	end
	if not DCSP.run._map_tree_chunks and Trees and Trees.GetAll then
		local chunks = {}
		for _, tr in ipairs(Trees.GetAll()) do
			if tr and Entity.IsEntity(tr) then
				local o = Entity.GetAbsOrigin(tr)
				if o then
					local ck = grid_key(math.floor(o.x / 2048), math.floor(o.y / 2048))
					local list = chunks[ck]
					if not list then list = {}; chunks[ck] = list end
					list[#list + 1] = tr
					list[#list + 1] = o.x
					list[#list + 1] = o.y
				end
			end
		end
		if next(chunks) ~= nil then DCSP.run._map_tree_chunks = chunks end
	end
	local cells, buckets = {}, {}
	local function stamp_xy(ox, oy)
		local bx, by = math.floor(ox / 256), math.floor(oy / 256)
		local bk = grid_key(bx, by)
		local list = buckets[bk]
		if not list then list = {}; buckets[bk] = list end
		list[#list + 1] = ox
		list[#list + 1] = oy
		local cx0, cy0 = cell_of(ox), cell_of(oy)
		for dx = -1, 1 do
			for dy = -1, 1 do
				local cx, cy = cx0 + dx, cy0 + dy
				local px, py = cx * GRID + 32, cy * GRID + 32
				local ddx, ddy = px - ox, py - oy
				-- Standard Dota 2 tree occupies 128x128 around its center (4 cells at d=45.25u; neighbor lane at d=101u)
				if ddx * ddx + ddy * ddy <= 72 * 72 then
					cells[grid_key(cx, cy)] = true
				end
			end
		end
	end
	local chunks = DCSP.run._map_tree_chunks
	if chunks and hpos then
		local hx, hy = hpos.x, hpos.y
		local cx0, cy0 = math.floor(hx / 2048), math.floor(hy / 2048)
		local check_act = Tree and Tree.IsActive or nil
		local r2 = 2600 * 2600
		for dx = -1, 1 do
			for dy = -1, 1 do
				local list = chunks[grid_key(cx0 + dx, cy0 + dy)]
				if list then
					for i = 1, #list, 3 do
						local ox, oy = list[i + 1], list[i + 2]
						local ddx, ddy = ox - hx, oy - hy
						if ddx * ddx + ddy * ddy <= r2 then
							local tr = list[i]
							if (not check_act) or (Entity.IsEntity(tr) and check_act(tr)) then
								stamp_xy(ox, oy)
							end
						end
					end
				end
			end
		end
	end
	if TempTrees and TempTrees.GetAll and ((not TempTrees.Count) or TempTrees.Count() > 0) then
		local hx, hy = hpos and hpos.x or 0, hpos and hpos.y or 0
		for _, tr in ipairs(TempTrees.GetAll()) do
			if tr and Entity.IsEntity(tr) then
				local o = Entity.GetAbsOrigin(tr)
				if o and ((not hpos) or ((o.x - hx) ^ 2 + (o.y - hy) ^ 2 <= 2600 * 2600)) then
					stamp_xy(o.x, o.y)
				end
			end
		end
	end
	tc = {
		cells = cells, buckets = buckets, empty = (next(buckets) == nil),
		hx = hpos and hpos.x or nil, hy = hpos and hpos.y or nil,
		last_f = f,
		until_t = t + 2.5,
	}
	DCSP.run.tree_cache = tc
	return tc
end

function DCSP.plates.tree_blocked_pt(x, y, rad)
	local tc = DCSP.plates.get_tree_cache()
	if not tc or tc.empty then return false end
	local buckets = tc.buckets
	local r = rad or 68
	local r2 = r * r
	local bx, by = math.floor(x / 256), math.floor(y / 256)
	for dx = -1, 1 do
		for dy = -1, 1 do
			local list = buckets[grid_key(bx + dx, by + dy)]
			if list then
				for i = 1, #list, 2 do
					local ddx, ddy = list[i] - x, list[i + 1] - y
					if ddx * ddx + ddy * ddy < r2 then return true end
				end
			end
		end
	end
	return false
end

-- Short-TTL (0.4s) 64u-cell cache over GridNav.IsTraversable: eliminates hundreds of repeated
-- C++ GridNav + Vector() calls per 0.1s combat tick across walkable / blocked / clear_line / is_reachable.
function DCSP.plates.grid_ok(x, y, z)
	local gc = DCSP.run.gnav_fast
	local f = GlobalVars.GetFrameCount()
	if not gc or gc.n > 10000 then
		gc = {map = {}, n = 0, last_f = f, until_t = DCSP.now() + 3.0}
		DCSP.run.gnav_fast = gc
	elseif gc.last_f ~= f then
		local t = DCSP.now()
		if t >= gc.until_t then
			gc = {map = {}, n = 0, last_f = f, until_t = t + 3.0}
			DCSP.run.gnav_fast = gc
		else
			gc.last_f = f
		end
	end
	local cx, cy = cell_of(x), cell_of(y)
	local k = grid_key(cx, cy)
	local v = gc.map[k]
	if v == nil then
		v = GridNav.IsTraversable(Vector(cx * GRID + 32, cy * GRID + 32, z))
		gc.map[k] = v
		gc.n = gc.n + 1
	end
	return v
end

function DCSP.plates.traversable_xyz(x, y, z, tree_rad)
	if not DCSP.plates.grid_ok(x, y, z) then return false end
	return not DCSP.plates.tree_blocked_pt(x, y, tree_rad or 68)
end

function DCSP.plates.traversable(v, tree_rad)
	if not v then return false end
	return DCSP.plates.traversable_xyz(v.x, v.y, v.z, tree_rad)
end

-- Flat-array binary heap on f-cost (zero per-node table allocations -> eliminates GC FPS spikes)
local function heap_push(hn, hf, node, f)
	local n = #hn + 1
	hn[n], hf[n] = node, f
	while n > 1 do
		local up = n // 2
		if hf[up] <= f then break end
		hn[n], hf[n] = hn[up], hf[up]
		n = up
	end
	hn[n], hf[n] = node, f
end
local function heap_pop(hn, hf)
	local size = #hn
	if size == 0 then return nil end
	local top = hn[1]
	local ln, lf = hn[size], hf[size]
	hn[size], hf[size] = nil, nil
	size = size - 1
	if size > 0 then
		local n = 1
		while true do
			local l = n * 2
			if l > size then break end
			local r = l + 1
			local m = (r <= size and hf[r] < hf[l]) and r or l
			if lf <= hf[m] then break end
			hn[n], hf[n] = hn[m], hf[m]
			n = m
		end
		hn[n], hf[n] = ln, lf
	end
	return top
end

local STEPS = {{1, 0, 1}, {-1, 0, 1}, {0, 1, 1}, {0, -1, 1}, {1, 1, 1.414}, {1, -1, 1.414}, {-1, 1, 1.414}, {-1, -1, 1.414}}

-- Snap a slightly unwalkable cell (e.g. airlock arch / exit marker embedded inside a curtain wall,
-- or hero pressed against a cliff/tree) to the nearest traversable cell within `max_r` rings.
local function snap_walkable(cx, cy, ref_x, ref_y, max_r, is_free)
	if is_free(cx, cy) then return cx, cy end
	local bx, by, best_sc = nil, nil, math.huge
	for r = 1, max_r do
		for dx = -r, r do
			for dy = -r, r do
				if math.abs(dx) == r or math.abs(dy) == r then
					local nx, ny = cx + dx, cy + dy
					if is_free(nx, ny) then
						local sc = (dx * dx + dy * dy) * 100 + math.abs(nx - ref_x) + math.abs(ny - ref_y)
						if sc < best_sc then bx, by, best_sc = nx, ny, sc end
					end
				end
			end
		end
		if bx then return bx, by end
	end
	return cx, cy
end

-- Corner points of a walkable way from `from` to `goal`, total length, and `exhausted` flag
-- (`true` when `from`'s entire connected component was searched without reaching `goal`).
-- Uses a per-stage GridNav traversability cache (`run.nav_cache`) + flat binary heap to avoid FPS drops.
local function find_path(from, goal, ignore_learned, loose_diag, max_budget, max_pad, max_sec)
	local z = from.z
	local t = DCSP.now()
	local sx, sy, gx, gy = cell_of(from.x), cell_of(from.y), cell_of(goal.x), cell_of(goal.y)
	local pad = max_pad or 38
	local minx, maxx = math.min(sx, gx) - pad, math.max(sx, gx) + pad
	local miny, maxy = math.min(sy, gy) - pad, math.max(sy, gy) + pad
	local walls = (not ignore_learned) and DCSP.run.wall_cells or nil
	local tree_cells = DCSP.plates.get_tree_cache().cells
	local nav = DCSP.run.nav_cache
	local nav_n = DCSP.run.nav_cache_n or 0
	if not nav or nav_n > 14000 then
		nav, nav_n = {}, 0
		DCSP.run.nav_cache = nav
	end
	local function raw_free(cx, cy)
		local k = grid_key(cx, cy)
		if tree_cells and tree_cells[k] then return false end
		local v = nav[k]
		if v == nil then
			v = GridNav.IsTraversable(Vector(cx * GRID + 32, cy * GRID + 32, z))
			nav[k] = v
			nav_n = nav_n + 1
		end
		return v
	end
	local function free(cx, cy)
		if cx < minx or cx > maxx or cy < miny or cy > maxy then return false end
		local k = grid_key(cx, cy)
		if walls and wall_cell_blocked(walls, k, t) then return false end
		return raw_free(cx, cy)
	end
	-- Snap goal (up to 4 cells = 256u) & start (up to 2 cells = 128u) out of arches/cliffs/curtain walls
	sx, sy = snap_walkable(sx, sy, gx, gy, 2, free)
	local ogx, ogy = gx, gy
	gx, gy = snap_walkable(gx, gy, sx, sy, 4, free)
	local snapped_goal = (gx ~= ogx or gy ~= ogy)
	local start, target = grid_key(sx, sy), grid_key(gx, gy)
	if start == target then
		DCSP.run.nav_cache_n = nav_n
		return {snapped_goal and Vector(gx * GRID + 32, gy * GRID + 32, z) or goal}, (goal - from):Length2D(), false
	end
	local function wall_pen(cx, cy)
		local blk = 0
		if not raw_free(cx + 1, cy) then blk = blk + 1 end
		if not raw_free(cx - 1, cy) then blk = blk + 1 end
		if not raw_free(cx, cy + 1) then blk = blk + 1 end
		if not raw_free(cx, cy - 1) then blk = blk + 1 end
		if blk == 0 then return 0 end
		if blk == 1 then return 0.45 end
		return 0.95
	end
	local g, came, closed = {[start] = 0}, {}, {}
	local cx_of, cy_of = {[start] = sx}, {[start] = sy}
	local hn, hf = {}, {}
	heap_push(hn, hf, start, 0)
	local found, timed_out, budget = false, false, max_budget or 1600
	local deadline = os.clock() + (max_sec or 0.0045)
	while budget > 0 do
		if (budget % 64) == 0 and os.clock() >= deadline then
			timed_out = true
			break
		end
		local k = heap_pop(hn, hf)
		if not k then break end
		if k == target then found = true break end
		if not closed[k] then
			closed[k] = true
			budget = budget - 1
			local x, y = cx_of[k], cy_of[k]
			local gk = g[k]
			for i = 1, 8 do
				local s = STEPS[i]
				local nx, ny = x + s[1], y + s[2]
				local nk = grid_key(nx, ny)
				if not closed[nk] then
					local diag_ok = s[3] == 1
						or (loose_diag and (free(x + s[1], y) or free(x, y + s[2])))
						or (free(x + s[1], y) and free(x, y + s[2]))
					if diag_ok and (nk == target or free(nx, ny)) then
						local wpen = (nk == target) and 0 or wall_pen(nx, ny)
						local cost = gk + s[3] + wpen
						local prev = g[nk]
						if not prev or cost < prev then
							g[nk], came[nk], cx_of[nk], cy_of[nk] = cost, k, nx, ny
							local hx, hy = math.abs(nx - gx), math.abs(ny - gy)
							heap_push(hn, hf, nk, cost + math.max(hx, hy) + 0.414 * math.min(hx, hy))
						end
					end
				end
			end
		end
	end
	DCSP.run.nav_cache_n = nav_n
	if not found then return nil, nil, (not timed_out) and (budget > 0) end
	-- Reconstruct in O(N) by pushing then reversing (avoids O(N^2) table.insert at index 1)
	local rev = {}
	local k = target
	while k do
		rev[#rev + 1] = k
		k = came[k]
	end
	local ncells = #rev
	local cells = {}
	for i = 1, ncells do cells[i] = rev[ncells - i + 1] end
	local points = {}
	for i = 2, ncells do
		local a, b, c = cells[i - 1], cells[i], cells[i + 1]
		local turn = not c or (cx_of[b] - cx_of[a] ~= cx_of[c] - cx_of[b]) or (cy_of[b] - cy_of[a] ~= cy_of[c] - cy_of[b])
		if turn then points[#points + 1] = Vector(cx_of[b] * GRID + 32, cy_of[b] * GRID + 32, z) end
	end
	local final_pt = (snapped_goal and not raw_free(ogx, ogy)) and Vector(gx * GRID + 32, gy * GRID + 32, z) or goal
	if #points == 0 then return {final_pt}, (final_pt - from):Length2D(), false end
	points[#points] = final_pt
	return points, (g[target] or 0) * GRID, false
end
--#endregion

-- a straight walk from a to b stays on open ground (GridNav and active walls learned this stage)
---@param a Vector
---@param b Vector
local function clear_line(a, b)
	local dx, dy, dz = b.x - a.x, b.y - a.y, (b.z or a.z) - a.z
	local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dy * dy) / 24))
	local cells = DCSP.run.wall_cells
	local t = cells and DCSP.now() or 0
	for i = 1, steps do
		local k = i / steps
		local x, y, z = a.x + dx * k, a.y + dy * k, a.z + dz * k
		if not DCSP.plates.traversable_xyz(x, y, z, 64) then return false end
		if cells and wall_cell_blocked(cells, grid_key(cell_of(x), cell_of(y)), t) then return false end
	end
	return true
end

-- Hull-width clear-line check (center ray + perpendicular ±half_w rails) so corner-cutting
-- never scrapes wooden fences, statues, trees, or cliff lips.
function DCSP.plates.clear_line_wide(a, b, half_w)
	local dx, dy, dz = b.x - a.x, b.y - a.y, (b.z or a.z) - a.z
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist < 1 then return true end
	local hw = half_w or 26
	local px, py = (-dy / dist) * hw, (dx / dist) * hw
	local steps = math.max(1, math.ceil(dist / 28))
	local cells = DCSP.run.wall_cells
	local t = cells and DCSP.now() or 0
	for i = 1, steps do
		local k = i / steps
		local x, y, z = a.x + dx * k, a.y + dy * k, a.z + dz * k
		if not DCSP.plates.traversable_xyz(x, y, z, 66) then return false end
		if cells and wall_cell_blocked(cells, grid_key(cell_of(x), cell_of(y)), t) then return false end
		if i < steps then
			if not DCSP.plates.traversable_xyz(x + px, y + py, z, 52) then return false end
			if not DCSP.plates.traversable_xyz(x - px, y - py, z, 52) then return false end
		end
	end
	return true
end

-- Nudge a walkable waypoint slightly away from immediately adjacent walls/fences/trees (keeps clicks in corridor center)
function DCSP.plates.nudge_center(pt)
	if not pt then return pt end
	local z = pt.z or 0
	local ox, oy, blocked = 0, 0, 0
	for _, d in ipairs({{42, 0}, {-42, 0}, {0, 42}, {0, -42}}) do
		if DCSP.plates.traversable_xyz(pt.x + d[1], pt.y + d[2], z, 66) then
			ox, oy = ox + d[1], oy + d[2]
		else
			blocked = blocked + 1
		end
	end
	if blocked == 0 or (ox == 0 and oy == 0) then return pt end
	local len = math.sqrt(ox * ox + oy * oy)
	local nx, ny = pt.x + (ox / len) * 26, pt.y + (oy / len) * 26
	return DCSP.plates.traversable_xyz(nx, ny, z, 66) and Vector(nx, ny, z) or pt
end

-- Thin a dense native GridNav.BuildPath polyline into spaced, wall/tree-nudged waypoints preserving corners
function DCSP.plates.simplify_path(pos, raw_path)
	if not raw_path or #raw_path == 0 then return nil, 0 end
	local out = {}
	local prev = pos
	local total = 0
	local n = #raw_path
	for i = 1, n do
		local pt = raw_path[i]
		local d = (pt - prev):Length2D()
		local is_corner = false
		if i < n and d >= 55 then
			local nxt = raw_path[i + 1]
			local dx1, dy1 = pt.x - prev.x, pt.y - prev.y
			local dx2, dy2 = nxt.x - pt.x, nxt.y - pt.y
			local l1 = math.sqrt(dx1 * dx1 + dy1 * dy1)
			local l2 = math.sqrt(dx2 * dx2 + dy2 * dy2)
			if l1 > 1 and l2 > 1 and ((dx1 * dx2 + dy1 * dy2) / (l1 * l2)) < 0.92 then
				is_corner = true
			end
		end
		if i == n or d >= 110 or is_corner then
			local kept = (i == n) and pt or DCSP.plates.nudge_center(pt)
			out[#out + 1] = kept
			total = total + (kept - prev):Length2D()
			prev = kept
		end
	end
	if #out == 0 then return {raw_path[n]}, (raw_path[n] - pos):Length2D() end
	return out, total
end

function DCSP.plates.path_hits_walls(raw_path, t)
	if not raw_path then return false end
	local cells = DCSP.run.wall_cells
	local has_walls = cells and next(cells) ~= nil
	local has_temp_trees = TempTrees and TempTrees.Count and TempTrees.Count() > 0
	if not has_walls and not has_temp_trees then return false end
	local now_t = t or DCSP.now()
	local n = #raw_path
	for i = 1, n do
		local pt = raw_path[i]
		if pt then
			if has_walls and wall_cell_blocked(cells, grid_key(cell_of(pt.x), cell_of(pt.y)), now_t) then
				return true
			end
			if has_temp_trees and DCSP.plates.tree_blocked_pt(pt.x, pt.y, 64) then
				return true
			end
		end
	end
	return false
end

local function snap_goal_traversable(pos, goal, max_r)
	if GridNav.IsTraversable(goal) then return goal end
	local dx, dy = pos.x - goal.x, pos.y - goal.y
	local dl = math.sqrt(dx * dx + dy * dy)
	local base_a = dl > 1 and math.atan(dy, dx) or 0
	local best, best_d = nil, math.huge
	for _, r in ipairs({80, 160, 250, 360, max_r or 480}) do
		for k = 0, 7 do
			local ang = base_a + (k == 0 and 0 or ((k % 2 == 1 and 1 or -1) * math.ceil(k / 2) * 0.78539816))
			local cand = Vector(goal.x + math.cos(ang) * r, goal.y + math.sin(ang) * r, goal.z or pos.z)
			if GridNav.IsTraversable(cand) then
				local dc = (cand - goal):Length2D()
				if dc < best_d then
					best, best_d = cand, dc
				end
			end
		end
		if best then return best end
	end
	return goal
end

local function ensure_path(pos, goal, force)
	local t = DCSP.now()
	local c = DCSP.run.path
	local d_goal = (goal - pos):Length2D()
	local goal_tol = math.min(180, math.max(55, d_goal * 0.14))
	if not force and c and t < c.until_t and (c.goal - goal):Length2D() < goal_tol and c.walls == (DCSP.run.wall_version or 0) then
		return c
	end
	local points, plen, exhausted = nil, nil, false
	local far_goal = d_goal > 1600 or DCSP.run.backstage_since ~= nil
	-- Try native C++ GridNav.BuildPath(ignoreTrees=false) FIRST:
	-- it natively handles multi-island bridges, ramps, static trees and cliffs with zero Lua A* timeout.
	-- If the raw goal sits inside a closed curtain/gate lip, also try the nearest walkable point in front of it.
	local native_path = GridNav.BuildPath(pos, goal, false)
	if not (native_path and #native_path > 0 and ((native_path[#native_path] - goal):Length2D() < 520 or (native_path[#native_path] - goal):Length2D() < d_goal - 200)) then
		local snapped = snap_goal_traversable(pos, goal, 480)
		if snapped ~= goal then
			local np2 = GridNav.BuildPath(pos, snapped, false)
			if np2 and #np2 > 0 then native_path = np2 end
		end
	end
	local native_last = native_path and #native_path > 0 and native_path[#native_path] or nil
	local native_progress = native_last and ((native_last - goal):Length2D() < d_goal - 180 and (native_last - pos):Length2D() > 150) or false
	local native_ok = native_last ~= nil and ((native_last - goal):Length2D() < 540 or native_progress)
	local native_hits_wall = native_ok and DCSP.plates.path_hits_walls(native_path, t) or false
	if native_ok then
		-- Accept native engine path whenever it reaches near goal OR makes substantial real progress across islands/corridors!
		if (far_goal or native_progress or not native_hits_wall) then
			points, plen = DCSP.plates.simplify_path(pos, native_path)
			if far_goal and DCSP.now() - (DCSP.run.nav_far_log or 0) > 3 then
				DCSP.log("nav: engine route for far goal")
				DCSP.run.nav_far_log = DCSP.now()
			end
		end
	end
	if not points then
		points, plen, exhausted = find_path(pos, goal, DCSP.run.backstage_since ~= nil, false, 1600, 36, 0.004)
	end
	-- Narrow slanted wooden bridges over chasms may only connect diagonally on the 64u grid
	if not points and not native_ok then
		points, plen = find_path(pos, goal, DCSP.run.backstage_since ~= nil, true, 1000, 30, 0.0025)
	end
	-- Fallback to native GridNav path whenever valid
	if not points and native_ok then
		points, plen = DCSP.plates.simplify_path(pos, native_path)
	end
	-- Self-heal: if learned walls sealed off the only corridor, retry on raw GridNav and clear them
	if not points and DCSP.run.wall_cells and next(DCSP.run.wall_cells) and t >= (DCSP.run.wall_reset_at or 0) then
		local raw_pts, raw_len = find_path(pos, goal, true, true, 1000, 30, 0.0025)
		if raw_pts then
			DCSP.run.wall_cells, DCSP.run.walls = nil, nil
			DCSP.run.wall_version = (DCSP.run.wall_version or 0) + 1
			DCSP.run.wall_reset_at = t + 6
			points, plen = raw_pts, raw_len
			DCSP.log("cleared learned walls that blocked the corridor")
		elseif exhausted then
			DCSP.run.wall_reset_at = t + 4
		end
	end
	-- Cache valid paths longer (2.2s) to stop mid-turn island flip-flops; failed lookups stay cached 2.0s
	local ttl = points and 2.2 or 2.0
	c = {goal = goal, until_t = t + ttl, built_at = t, points = points, idx = 1, len = plen, walls = DCSP.run.wall_version or 0, native = native_ok}
	DCSP.run.path = c
	return c
end

DCSP.path_length = function(pos, goal)
	local c = ensure_path(pos, goal, false)
	local points = c and c.points
	if not points or #points == 0 then return (goal - pos):Length2D() end
	local idx = math.max(1, math.min(#points, c.idx or 1))
	local sum = (points[idx] - pos):Length2D()
	for i = idx + 1, #points do
		sum = sum + (points[i] - points[i - 1]):Length2D()
	end
	return sum
end

-- Cached reachability check on raw GridNav (3rd return = true if start component exhausted).
function DCSP.plates.path_ok(from, to)
	if not from or not to then return false, math.huge, false end
	local d = (to - from):Length2D()
	if d <= 180 then return true, d, false end
	local t = DCSP.now()
	local cache = DCSP.run.path_ok_cache
	if not cache or (cache._n or 0) > 220 then
		cache = {_n = 0}
		DCSP.run.path_ok_cache = cache
	end
	local key = string.format("%d:%d:%d:%d",
		math.floor(from.x / 128), math.floor(from.y / 128),
		math.floor(to.x / 128), math.floor(to.y / 128))
	local hit = cache[key]
	if hit and t < hit.until_t then
		return hit.ok, hit.len, hit.ex
	end
	-- Try native C++ GridNav.BuildPath FIRST (0.1-0.3ms instead of 15-25ms Lua A*!).
	local ok, len, ex = false, math.huge, false
	local bp = GridNav.BuildPath(from, to, false)
	if bp and #bp > 0 and (bp[#bp] - to):Length2D() <= 220 then
		local sum, prev = 0, from
		for i = 1, #bp do
			sum = sum + (bp[i] - prev):Length2D()
			prev = bp[i]
		end
		ok, len, ex = true, sum, false
	else
		local pts, plen, ex2 = find_path(from, to, true, true, 650, 18, 0.0025)
		ok = pts ~= nil
		len = ok and (plen or d) or math.huge
		ex = ex2 == true
	end
	cache[key] = {ok = ok, len = len, ex = ex, until_t = t + (ok and 3.5 or 2.8)}
	cache._n = (cache._n or 0) + 1
	return ok, len, ex
end

-- Same as path_ok, checking a small ring around `to` only when needed; aborts immediately
-- when `from`'s connected component was already exhausted (fixes massive backstage FPS drops!).
function DCSP.plates.near_path_ok(from, to, rad)
	local ok, plen, ex = DCSP.plates.path_ok(from, to)
	if ok or ex then return ok, plen end
	local r = rad or 150
	for k = 0, 3 do
		local ang = k * 1.5707963
		local cand = Vector(to.x + math.cos(ang) * r, to.y + math.sin(ang) * r, to.z or 0)
		if GridNav.IsTraversable(cand) then
			local ok2, plen2, ex2 = DCSP.plates.path_ok(from, cand)
			if ok2 then return true, plen2 end
			if ex2 then return false, math.huge end
		end
	end
	return false, math.huge
end

-- Fast stall-ban while walking to any backstage target (NPC, shopkeeper, elite chest, door prize).
-- Dynamic closed fences between adjacent backstages are NOT always in static GridNav, so if we fail
-- to close >= 80u over 3.2s while still > 210u away, seal a learned wall toward the fence and ban that target.
function DCSP.plates.watch_approach(hero, npc, label)
	if not hero or not npc then return false end
	local t = DCSP.now()
	local idx = Entity.GetIndex(npc)
	local hpos = Entity.GetAbsOrigin(hero)
	local npos = Entity.GetAbsOrigin(npc)
	local d = (npos - hpos):Length2D()
	local aw = DCSP.run.approach_watch
	if not aw or aw.idx ~= idx then
		DCSP.run.approach_watch = {idx = idx, best_d = d, best_t = t, started = t}
		return true
	end
	if d < aw.best_d - 75 or d <= 215 then
		aw.best_d = math.min(aw.best_d, d)
		aw.best_t = t
		return true
	end
	if DCSP.hero_restricted(hero) or DCSP.run.dialog ~= nil then
		aw.best_t = t
		return true
	end
	if DCSP.run.in_airlock and d > 215 and t - aw.best_t >= 3.2 then
		local vis_close = d <= 900 and DCSP.plates.point_visible(npos) ~= false
		-- Only stamp a fence wall when far (>420u): close stalls are ally bodyblock/props, not an adjacent-room fence!
		if d > 420 then
			local ux, uy = (npos.x - hpos.x) / math.max(d, 1), (npos.y - hpos.y) / math.max(d, 1)
			local px, py = -uy, ux
			for _, sd in ipairs({85, 145}) do
				learn_wall_cell(hpos.x + ux * sd, hpos.y + uy * sd, 40)
				learn_wall_cell(hpos.x + ux * sd + px * 58, hpos.y + uy * sd + py * 58, 35)
				learn_wall_cell(hpos.x + ux * sd - px * 58, hpos.y + uy * sd - py * 58, 35)
			end
		end
		local ban_dur = vis_close and 8 or 45
		DCSP.plates.ban_npc(npc, ban_dur, string.format("fence_stall(%s d=%.0f)", tostring(label or "npc"), d))
		DCSP.run.approach_watch = nil
		DCSP.run.talk_watch = nil
		DCSP.run.talk_direct_until = nil
		DCSP.run.path, DCSP.run.progress, DCSP.run.last_move = nil, nil, nil
		return false
	end
	return true
end

-- Local GridNav BFS inside a freshly entered backstage when no reachable NPC/plates are visible yet
-- (replaces the old decorative-shrine fallback and keeps moving forward down curved corridors).
-- Find the walkable point right up against the closed blue backstage barrier (image-1 vestibule)
-- so while waiting for teammates to enter, the bot stages at the barrier facing the shop/next room
-- instead of standing AFK back near the entry arch / shrine.
function DCSP.plates.barrier_wait_spot(hero, entry_ref)
	if not hero then return nil end
	local t = DCSP.now()
	local pos = Entity.GetAbsOrigin(hero)
	local cache = DCSP.run.barrier_cache
	if cache and t < cache.until_t and cache.pos and (cache.from - pos):Length2D() < 260 then
		return cache.pos
	end
	local z = pos.z
	local entry = entry_ref or DCSP.run.airlock_entry or DCSP.run.safe
	-- 1) Look for the forward room target behind the barrier (shopkeeper, event NPC, chest, door prize, or next airlock)
	local fwd_tgt, fwd_d = nil, math.huge
	for _, n in ipairs(DCSP.fight.world()) do
		if n ~= hero and Entity.IsAlive(n) and not Entity.IsDormant(n) and not DCSP.plates.is_old_npc(n) and not DCSP.plates.is_bad_npc(n) then
			local nm = NPC.GetUnitName(n) or ""
			local is_fwd = (nm == DCSP.SHOPKEEPER)
				or (nm:find(DCSP.NPC_PREFIX, 1, true) == 1)
				or (nm == "npc_dota_dark_carnival_elite_chest")
				or (nm:find("door_prize", 1, true) ~= nil)
				or (nm:find("airlock", 1, true) ~= nil and not DCSP.plates.is_old_point(Entity.GetAbsOrigin(n), 360) and not DCSP.plates.is_entry_airlock(n, Entity.GetAbsOrigin(n)))
			if is_fwd then
				local o = Entity.GetAbsOrigin(n)
				if math.abs(o.z - z) <= 260 then
					local d = (o - pos):Length2D()
					if d > 180 and d <= 4800 and d < fwd_d then
						if not entry or (o - entry):Length2D() > (pos - entry):Length2D() - 80 then
							fwd_tgt, fwd_d = o, d
						end
					end
				end
			end
		end
	end
	-- Fallback forward hint: any active server direction hint away from entry
	if not fwd_tgt and DCSP.run.hints then
		for _, h in pairs(DCSP.run.hints) do
			local ho = h.pos
			if ho and (math.abs(ho.x) > 1 or math.abs(ho.y) > 1) and math.abs((ho.z or z) - z) <= 260 then
				local d = (ho - pos):Length2D()
				if d > 220 and d <= 4800 and d < fwd_d then
					if not entry or (ho - entry):Length2D() > (pos - entry):Length2D() then
						fwd_tgt, fwd_d = ho, d
					end
				end
			end
		end
	end

	-- 2) Compact BFS over currently walkable GridNav cells inside the closed vestibule (<= 16 cells ~ 1024u)
	local sx, sy = cell_of(pos.x), cell_of(pos.y)
	local q = {{sx, sy, 0}}
	local vis_map = {[grid_key(sx, sy)] = true}
	local cells = DCSP.run.wall_cells
	local head = 1
	local dirs = {{1,0},{-1,0},{0,1},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1}}
	local best_pt, best_sc = nil, -math.huge
	-- Helper: slight preference for staying centered off side fences (count traversable cardinal neighbors)
	local function open_neighbors(cx, cy)
		local cnt = 0
		for ni = 1, 4 do
			local nv = Vector((cx + dirs[ni][1] + 0.5) * GRID, (cy + dirs[ni][2] + 0.5) * GRID, z)
			if GridNav.IsTraversable(nv) then cnt = cnt + 1 end
		end
		return cnt
	end
	local shrine_pos = nil
	local sn = nearest_npc(hero, function(nm) return nm == "npc_dota_dark_carnival_shrine" end, 1100)
	if sn then shrine_pos = Entity.GetAbsOrigin(sn) end

	while head <= #q and head <= 320 do
		local cur = q[head]
		head = head + 1
		local cx, cy, dist = cur[1], cur[2], cur[3]
		if dist >= 1 and dist <= 22 then
			local wx, wy = (cx + 0.5) * GRID, (cy + 0.5) * GRID
			local wv = Vector(wx, wy, z)
			local is_back_arena = DCSP.run.safe and entry and (wv - DCSP.run.safe):Length2D() + 60 < (entry - DCSP.run.safe):Length2D()
			if not is_back_arena and not DCSP.plates.is_old_point(wv, 220) then
				local nbrs = open_neighbors(cx, cy)
				-- Only pick a spot with >= 2 open neighbors (or right at the corridor barrier head) so hero doesn't wedge in a fence corner
				local sc
				if fwd_tgt then
					local df = (wv - fwd_tgt):Length2D()
					sc = -df + nbrs * 14
					-- Prefer being deeper inside than the shrine/entry arch
					if entry then sc = sc + math.min(260, (wv - entry):Length2D() * 0.25) end
				else
					-- No target NPC behind barrier yet: hero-independent scoring (never reward `dist` from hero's
					-- moving position, which caused left<->right ping-pong along horizontal corridors!) + deterministic tie-break.
					local de = entry and (wv - entry):Length2D() or 0
					sc = de * 1.15 + nbrs * 18 + wx * 0.0001 + wy * 0.00001
					if shrine_pos then sc = sc + math.min(320, (wv - shrine_pos):Length2D() * 0.42) end
					if nbrs == 3 then sc = sc + 55 end
				end
				if sc > best_sc then
					best_sc, best_pt = sc, wv
				end
			end
		end
		if dist < 22 then
			for _, dv in ipairs(dirs) do
				local nx, ny = cx + dv[1], cy + dv[2]
				local nk = grid_key(nx, ny)
				if not vis_map[nk] and not wall_cell_blocked(cells, nk, t) then
					local nv = Vector((nx + 0.5) * GRID, (ny + 0.5) * GRID, z)
					if GridNav.IsTraversable(nv) and (fwd_tgt or DCSP.plates.point_visible(nv) ~= false or dist <= 7) then
						vis_map[nk] = true
						q[#q + 1] = {nx, ny, dist + 1}
					end
				end
			end
		end
	end
	-- 45u (was 110): after a boss the blue barrier can sit just ahead of the
	-- arch. 110u made barrier_wait_spot return nil and the bot idled under the exit.
	if best_pt and (not entry or (best_pt - entry):Length2D() >= 45) then
		DCSP.run.barrier_cache = {pos = best_pt, from = pos, until_t = t + 0.30}
		return best_pt
	end
	DCSP.run.barrier_cache = {pos = nil, from = pos, until_t = t + 0.30}
	return nil
end

-- Advance up to the closed blue backstage barrier and hold calmly once there,
-- while reacting within ~0.3s the instant the barrier drops / room opens!
-- Fast cached tracker for R'shan (npc_dota_cosmic_roshan), who is invulnerable (invisible to fight.enemies)
-- and insta-kills any hero within 400u! Returns (npc, pos, dist) or (nil, nil, math.huge).
function DCSP.plates.find_roshan(hero)
	if not hero then return nil, nil, math.huge end
	local t = DCSP.now()
	local pos = Entity.GetAbsOrigin(hero)
	local rc = DCSP.run.roshan_cache
	if rc and t < rc.until_t then
		local rn = rc.npc
		if rn and Entities.Contains(rn) and Entity.IsAlive(rn) and not Entity.IsDormant(rn) then
			local rp = Entity.GetAbsOrigin(rn)
			if rp then return rn, rp, (rp - pos):Length2D() end
		end
		return nil, nil, math.huge
	end
	local found = nil
	for _, n in ipairs(DCSP.fight.world()) do
		if n ~= hero and Entity.IsAlive(n) and not Entity.IsDormant(n) and not NPC.IsHero(n) then
			local nm = (NPC.GetUnitName(n) or ""):lower()
			if nm == "npc_dota_cosmic_roshan" or (nm:find("roshan", 1, true) and not Entity.IsSameTeam(hero, n)) then
				found = n
				break
			end
		end
	end
	DCSP.run.roshan_cache = {npc = found, until_t = t + 0.25}
	if found then
		local rp = Entity.GetAbsOrigin(found)
		if rp then return found, rp, (rp - pos):Length2D() end
	end
	return nil, nil, math.huge
end

-- Compute a point 160-240u PAST the exit arch center, with a small deterministic per-hero
-- lateral offset so 4 bots do not jam on the same pixel outside GetBackstage trigger volume.
function DCSP.plates.door_through_pt(hero, exit_goal, sweep_step)
	if not (hero and exit_goal) then return exit_goal end
	local hpos = Entity.GetAbsOrigin(hero)
	local anchor = DCSP.run.safe or DCSP.run.stage_start_pos or hpos
	if (anchor - exit_goal):Length2D() < 260 then anchor = hpos end
	local dx, dy = exit_goal.x - anchor.x, exit_goal.y - anchor.y
	local len = math.sqrt(dx * dx + dy * dy)
	if len < 1 then return exit_goal end
	local ix, iy = dx / len, dy / len
	local px, py = -iy, ix
	local lane = ((Entity.GetIndex(hero) % 3) - 1) * 50
	local fwd_opts = (sweep_step == 1 and {260, 200, 140})
		or (sweep_step == 2 and {220, 160, 100})
		or {185, 240, 120}
	local lat_off = (sweep_step == 2 and (lane >= 0 and -85 or 85)) or lane
	for _, fd in ipairs(fwd_opts) do
		local cand = Vector(exit_goal.x + ix * fd + px * lat_off, exit_goal.y + iy * fd + py * lat_off, exit_goal.z)
		if not GridNav.IsTraversable or GridNav.IsTraversable(cand) then return cand end
	end
	for _, fd in ipairs(fwd_opts) do
		local cand = Vector(exit_goal.x + ix * fd, exit_goal.y + iy * fd, exit_goal.z)
		if not GridNav.IsTraversable or GridNav.IsTraversable(cand) then return cand end
	end
	return exit_goal
end

-- Uses speed/phase/mobility items to break through crowds and enter an open door fast.
function DCSP.plates.use_door_mobility(hero, pos, through_pt, dist_exit, is_stalled)
	if not (hero and Entity.IsAlive(hero) and not NPC.IsStunned(hero)) then return false end
	local mana_now = NPC.GetMana(hero) or 0
	local cb = DCSP.ext.enabled()
	if DCSP.ui.items:Get() and not NPC.HasState(hero, Enum.ModifierState.MODIFIER_STATE_MUTED) then
		if dist_exit >= 320 and dist_exit <= 1150 and through_pt then
			for _, bnm in ipairs({"item_blink", "item_overwhelming_blink", "item_swift_blink", "item_arcane_blink"}) do
				local bl = NPC.GetItem(hero, bnm, true)
				if bl and Ability.IsCastable(bl, mana_now) and (Ability.GetCooldown(bl) or 0) <= 0.05 then
					Ability.CastPosition(bl, through_pt, false, cb, true, DCSP.TAG)
					return true
				end
			end
		end
		if dist_exit > 120 or is_stalled then
			for _, spd_name in ipairs({"item_phase_boots", "item_dc_boots_of_bearing", "item_boots_of_bearing",
				"item_ancient_janggo", "item_dc_mistwoods_striders", "item_spider_legs"}) do
				local sb = NPC.GetItem(hero, spd_name, true)
				if sb and not (Ability.IsPassive and Ability.IsPassive(sb)) and Ability.IsCastable(sb, mana_now) then
					Ability.CastNoTarget(sb, false, cb, true, DCSP.TAG)
					break
				end
			end
			if dist_exit >= 280 and (is_stalled or dist_exit >= 500) then
				local fb = NPC.GetItem(hero, "item_dc_force_boots", true) or NPC.GetItem(hero, "item_force_boots", true)
				if fb and Ability.IsCastable(fb, mana_now) and through_pt then
					local ok_r, rot = pcall(Entity.GetRotation, hero)
					local fwd = ok_r and rot and rot.GetForward and rot:GetForward() or nil
					if fwd then
						local dx, dy = through_pt.x - pos.x, through_pt.y - pos.y
						local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
						local fl = math.max(0.001, math.sqrt(fwd.x * fwd.x + fwd.y * fwd.y))
						if (dx * fwd.x + dy * fwd.y) / (dl * fl) >= 0.82 then
							Ability.CastNoTarget(fb, false, cb, true, DCSP.TAG)
							return true
						end
					end
				end
			end
		end
	end
	return false
end

-- R'shan (npc_dota_cosmic_roshan) can be dormant/invulnerable while he is already approaching,
-- and find_roshan skips dormant units. This exact-name scan (short cache) never misses him.
function DCSP.plates.find_roshan_any(hero)
	if not hero then return nil, nil, math.huge end
	local t = DCSP.now()
	local pos = Entity.GetAbsOrigin(hero)
	local rc = DCSP.run.roshan_any_cache
	if rc and t < rc.until_t then
		local rn = rc.npc
		if rn and Entities.Contains(rn) and Entity.IsAlive(rn) then
			local rp = Entity.GetAbsOrigin(rn)
			if rp then return rn, rp, (rp - pos):Length2D() end
		end
		return nil, nil, math.huge
	end
	local found = nil
	for _, n in ipairs(NPCs.GetAll()) do
		if (NPC.GetUnitName(n) or "") == "npc_dota_cosmic_roshan" and Entity.IsAlive(n) then
			found = n
			break
		end
	end
	DCSP.run.roshan_any_cache = {npc = found, until_t = t + 0.25}
	if found then
		local rp = Entity.GetAbsOrigin(found)
		if rp then return found, rp, (rp - pos):Length2D() end
	end
	return nil, nil, math.huge
end

-- Compute a safe sprint point that curves around R'shan's 400u insta-kill grab ring (560u buffer)
-- while keeping progress toward `goal` (the backstage exit). Returns nil if direct path to `goal` is already clear.
function DCSP.plates.roshan_escape_pt(pos, goal, rpos)
	if not (pos and rpos) then return nil end
	local rdist = (rpos - pos):Length2D()
	if rdist >= 760 then return nil end
	-- Check whether moving straight toward `goal` enters R'shan's 490u danger disk
	local need_steer = rdist < 560
	if not need_steer and goal then
		local gdx, gdy = goal.x - pos.x, goal.y - pos.y
		local glen = math.sqrt(gdx * gdx + gdy * gdy)
		if glen > 1 then
			local ux, uy = gdx / glen, gdy / glen
			local rx, ry = rpos.x - pos.x, rpos.y - pos.y
			local proj = rx * ux + ry * uy
			if proj > 0 and proj < math.min(glen, 780) then
				local perp = math.abs(rx * (-uy) + ry * ux)
				if perp < 490 then need_steer = true end
			end
		end
	end
	if not need_steer then return nil end
	local z = pos.z
	local base_a = goal and math.atan(goal.y - pos.y, goal.x - pos.x) or math.atan(pos.y - rpos.y, pos.x - rpos.x)
	local best_pt, best_sc = nil, -math.huge
	for k = 0, 15 do
		local a = base_a + k * (math.pi / 8)
		local ca, sa = math.cos(a), math.sin(a)
		local reach = 0
		local min_r = math.huge
		for dist_r = 96, 480, 64 do
			local tx, ty = pos.x + ca * dist_r, pos.y + sa * dist_r
			if not GridNav.IsTraversable(Vector(tx, ty, z)) then break end
			local rd = math.sqrt((tx - rpos.x) ^ 2 + (ty - rpos.y) ^ 2)
			if rd < min_r then min_r = rd end
			reach = dist_r
		end
		if reach >= 160 then
			local fx, fy = pos.x + ca * reach, pos.y + sa * reach
			local end_r = math.sqrt((fx - rpos.x) ^ 2 + (fy - rpos.y) ^ 2)
			local g_gain = goal and ((goal - pos):Length2D() - math.sqrt((goal.x - fx) ^ 2 + (goal.y - fy) ^ 2)) or 0
			-- Strongly prioritize staying outside R'shan's 480u lethal grab zone, then progress toward exit!
			local sc = math.min(end_r, 850) * 2.4 + math.min(min_r, 620) * 1.6 + g_gain * 1.15 + reach * 0.35
			if min_r < 440 then sc = sc - 1800 end
			if sc > best_sc then
				best_sc = sc
				best_pt = Vector(fx, fy, z)
			end
		end
	end
	return best_pt and DCSP.plates.nudge_center(best_pt) or nil
end

function DCSP.plates.step_to_barrier(hero, entry_ref)
	if not hero then return false end
	local t = DCSP.now()
	local pos = Entity.GetAbsOrigin(hero)
	-- A plate/button walk is in progress: never yank the hero back to the barrier line mid-walk —
	-- this was the plate_go <-> barrier ping-pong (hero sprinting 900u apart targets every ~1s).
	-- The plate objective or the walk itself ends first; the barrier resumes afterwards.
	if DCSP.run.task == "plate" or DCSP.run.task == "plate_go" then return false end
	-- Fast wake-up: if any visible teammate already pushed clearly further past us away from entry, barrier is OPEN!
	local peers = DCSP.plates.ally_info(hero)
	local my_de = entry_ref and (pos - entry_ref):Length2D() or 0
	for _, pe in ipairs(peers) do
		if pe.pos and entry_ref and (pe.pos - entry_ref):Length2D() > my_de + 220 and (pe.pos - pos):Length2D() > 180 then
			DCSP.run.barrier_locked, DCSP.run.barrier_cache, DCSP.run.wall_cells = nil, nil, nil
			return false
		end
	end
	local bspot = DCSP.plates.barrier_wait_spot(hero, entry_ref)
	if not bspot then
		DCSP.run.barrier_locked = nil
		return false
	end
	local bl = DCSP.run.barrier_locked
	-- Unlock ONLY when the barrier frontier actually advanced FURTHER away from entry_ref by >160u
	-- (ignores 1-cell diagonal BFS jitter like -8864,-12640 <-> -8992,-12768 that caused back-and-forth pacing!)
	if bl and bl.spot then
		local new_de = entry_ref and (bspot - entry_ref):Length2D() or (bspot - pos):Length2D()
		local old_de = entry_ref and (bl.spot - entry_ref):Length2D() or 0
		if (entry_ref and new_de > old_de + 160) or ((not entry_ref) and (bspot - bl.spot):Length2D() > 210) then
			DCSP.run.barrier_locked, DCSP.run.wall_cells = nil, nil
			bl = nil
		end
	end
	if bl and t < bl.until_t and (bl.pos - pos):Length2D() < 130 then
		DCSP.set_task("barrier")
		return true
	end
	local bd = (bspot - pos):Length2D()
	-- 45u (was 112): 112 treated the arch as "already at the barrier" and the
	-- bot stopped right under the exit instead of walking the last few steps.
	if bd <= 45 then
		DCSP.run.explore_pt = nil
		DCSP.run.barrier_locked = {pos = Vector(pos.x, pos.y, pos.z), spot = bspot, until_t = t + 2.0}
		if NPC.IsRunning(hero) and t >= (DCSP.run.curtain_hold_t or 0) then
			DCSP.run.curtain_hold_t = t + 0.60
			DCSP.run.last_move, DCSP.run.path = nil, nil
			DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_HOLD_POSITION)
		end
		DCSP.set_task("barrier")
		return true
	end
	-- Keep current barrier target unless the frontier genuinely advanced much deeper (>220u further from entry)
	-- (prevents left<->right oscillation between symmetric ends of a closed vestibule hallway).
	if DCSP.run.barrier_tgt and entry_ref and GridNav.IsTraversable(DCSP.run.barrier_tgt)
		and (DCSP.run.barrier_tgt - pos):Length2D() <= 1250 then
		local td = (DCSP.run.barrier_tgt - entry_ref):Length2D()
		local nd = (bspot - entry_ref):Length2D()
		if nd <= td + 220 then
			bspot = DCSP.run.barrier_tgt
			bd = (bspot - pos):Length2D()
		end
	end
	DCSP.run.barrier_tgt = bspot
	if bd <= 1250 then
		local moved_from_entry = (not entry_ref) or (my_de >= 140)
		if DCSP.stalled(pos, bspot, 1.5) then
			if moved_from_entry then
				-- Hero physically hit the blue energy barrier: hold cleanly instead of pacing!
				DCSP.run.barrier_locked = {pos = Vector(pos.x, pos.y, pos.z), spot = bspot, until_t = t + 2.0}
				DCSP.run.explore_pt = nil
				if NPC.IsRunning(hero) and t >= (DCSP.run.curtain_hold_t or 0) then
					DCSP.run.curtain_hold_t = t + 0.60
					DCSP.run.last_move, DCSP.run.path = nil, nil
					DCSP.order(DCSP.ORDER.DOTA_UNIT_ORDER_HOLD_POSITION)
				end
				DCSP.set_task("barrier")
				return true
			end
			return false
		end
		DCSP.set_task("barrier")
		if bd <= 165 then DCSP.move_to(bspot, false) else DCSP.walk_to(bspot, false) end
		return true
	end
	return false
end

function DCSP.plates.explore_corridor(hero)
	-- Also usable from the EXIT arch (in_vestibule) so we never AFK-idle at the open doorway
	if not hero or (not DCSP.run.in_airlock and not DCSP.run.in_vestibule) then return false end
	local t = DCSP.now()
	local pos = Entity.GetAbsOrigin(hero)
	-- Stand STILL once on/settled at a ready plate or airlock is active; otherwise stage right up at the blue barrier!
	local peers, ready = DCSP.plates.ally_info(hero)
	-- A new round's enemies on the arena mean the pads are done: never keep waiting on them.
	local arena_combat = DCSP.ui.fight:Get() and #DCSP.fight.enemies(hero, pos, 2400) > 0
	-- Idle-on-plate only inside an AIRLOCK (ready/plate logic); at an EXIT arch we march in instead
	if DCSP.run.in_airlock and not arena_combat and (ready[1] or DCSP.run.plate_settled or (DCSP.run.airlock and Entities.Contains(DCSP.run.airlock))) then
		DCSP.run.explore_pt = nil
		DCSP.set_task("wait", "backstage")
		return true
	end
	-- While waiting behind the closed blue backstage barrier for teammates, walk right up to the barrier line
	if DCSP.plates.step_to_barrier(hero, DCSP.run.airlock_entry) then return true end
	if (DCSP.run.explore_steps or 0) >= 2 then
		local any_near_ally = false
		for _, pe in ipairs(peers) do
			if (pe.pos - pos):Length2D() <= 1600 then any_near_ally = true break end
		end
		if any_near_ally or (DCSP.run.airlock_at and t - DCSP.run.airlock_at >= 14) then
			DCSP.run.explore_pt = nil
			DCSP.set_task("wait", "backstage")
			return true
		end
	end
	local entry = DCSP.run.airlock_entry
	local ep = DCSP.run.explore_pt
	if ep and t < ep.until_t and (ep.pos - pos):Length2D() > 140 then
		if ep.last_d and (ep.pos - pos):Length2D() > ep.last_d - 40 and t - ep.last_t > 2.4 then
			-- Stuck walking toward exploration point: stamp wall and pick a fresh direction
			local dd = (ep.pos - pos):Length2D()
			local ux, uy = (ep.pos.x - pos.x) / math.max(dd, 1), (ep.pos.y - pos.y) / math.max(dd, 1)
			learn_wall_cell(pos.x + ux * 85, pos.y + uy * 85, 35)
			DCSP.run.explore_pt = nil
		else
			local cur_d = (ep.pos - pos):Length2D()
			if not ep.last_d or cur_d < ep.last_d - 40 then ep.last_d, ep.last_t = cur_d, t end
			DCSP.set_task("explore")
			DCSP.walk_to(ep.pos, false)
			return true
		end
	end
	-- Only explore when we still haven't walked far from entrance OR haven't explored recently
	if DCSP.run.explore_next and t < DCSP.run.explore_next then
		DCSP.set_task("wait", "backstage")
		return true
	end
	DCSP.run.explore_next = t + 4.0
	DCSP.run.explore_steps = (DCSP.run.explore_steps or 0) + 1
	local sx, sy = cell_of(pos.x), cell_of(pos.y)
	local q = {{sx, sy, 0}}
	local vis_map = {[grid_key(sx, sy)] = true}
	local best_pt, best_sc = nil, -math.huge
	local cells = DCSP.run.wall_cells
	local z = pos.z
	local head = 1
	local dirs = {{1,0},{-1,0},{0,1},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1}}
	while head <= #q and head <= 220 do
		local cur = q[head]
		head = head + 1
		local cx, cy, dist = cur[1], cur[2], cur[3]
		if dist >= 5 and dist <= 18 then
			local wx, wy = (cx + 0.5) * GRID, (cy + 0.5) * GRID
			local wv = Vector(wx, wy, z)
			local skip = DCSP.plates.is_old_point(wv, 320)
			if not skip and DCSP.run.bad_airlock_npcs then
				for _, r in pairs(DCSP.run.bad_airlock_npcs) do
					if t < r.until_t and r.pos and (wx - r.pos.x) ^ 2 + (wy - r.pos.y) ^ 2 < 420 * 420 then
						skip = true; break
					end
				end
			end
				if not skip then
				local sc = dist * 42
				if entry then sc = sc + (wv - entry):Length2D() * 0.9 end
				-- Prefer the room INTERIOR over backtracking into the arena we just left
				if DCSP.run.safe then sc = sc + math.min(420, (wv - DCSP.run.safe):Length2D() * 0.10) end
				local pv = DCSP.plates.point_visible(wv)
				if pv == true then sc = sc + 350 elseif pv == false then sc = sc - 180 end
				if sc > best_sc then best_sc, best_pt = sc, wv end
			end
		end
		if dist < 18 then
			for _, dv in ipairs(dirs) do
				local nx, ny = cx + dv[1], cy + dv[2]
				local nk = grid_key(nx, ny)
				if not vis_map[nk] and not wall_cell_blocked(cells, nk, t) then
					local nv = Vector((nx + 0.5) * GRID, (ny + 0.5) * GRID, z)
					if GridNav.IsTraversable(nv) then
						vis_map[nk] = true
						q[#q + 1] = {nx, ny, dist + 1}
					end
				end
			end
		end
	end
	if best_pt and (best_pt - pos):Length2D() > 260 then
		-- Stop oscillating back and forth once we're already far inside and everything is visited
		if entry and (best_pt - entry):Length2D() < (pos - entry):Length2D() + 140 and (pos - entry):Length2D() > 850 then
			return false
		end
		DCSP.run.explore_pt = {pos = best_pt, until_t = t + 5.5, last_d = (best_pt - pos):Length2D(), last_t = t}
		DCSP.set_task("explore")
		DCSP.walk_to(best_pt, false)
		DCSP.log("airlock: exploring open corridor", string.format("%.0f,%.0f", best_pt.x, best_pt.y))
		return true
	end
	return false
end

-- The next corner on the walking path to `goal`. Tracks sequential index `c.idx` and checks
-- `clear_line` so winding corridors never jump across a thin partition to another lane.
---@param pos Vector
---@param goal Vector
---@return Vector
-- No route at all (closed backstage barrier/curtain, a void gap): never order the raw goal straight
-- through it. Creep along the line as far as the ground allows and hold there — like a player walking
-- up to a shut door — instead of charging into the gap and dying in the hazard/edge damage.
-- Returns pos itself when already at the blockage, i.e. "hold, don't move".
local function creep_toward(pos, goal, max_dist)
	local dx, dy = goal.x - pos.x, goal.y - pos.y
	local len = math.max(1, math.sqrt(dx * dx + dy * dy))
	local ux, uy = dx / len, dy / len
	local walls = DCSP.run.wall_cells
	local t = DCSP.now()
	local best = nil
	local limit = math.min(len, max_dist or 1500)
	for d = 0, limit, 30 do
		local cx, cy = pos.x + ux * d, pos.y + uy * d
		if not DCSP.plates.traversable_xyz(cx, cy, pos.z, 64) then break end
		if walls and not DCSP.run.backstage_since and wall_cell_blocked(walls, grid_key(cell_of(cx), cell_of(cy)), t) then break end
		best = Vector(cx, cy, pos.z)
	end
	return best
end

-- shared mutable: pick_skirt_detour

local function waypoint(pos, goal)
	local t = DCSP.now()
	local wd_act = DCSP.run.walk_detour
	if wd_act and t < wd_act.until_t and (wd_act.goal - goal):Length2D() < 340
		and (wd_act.pt - pos):Length2D() > 85 and DCSP.plates.clear_line_wide(pos, wd_act.pt, 22) then
		return wd_act.pt
	end
	-- Sticky waypoint: keep committing to the previously chosen intermediate point instead of
	-- re-picking every frame (route flip-flops made the hero spin around gates / alternate orders).
	-- Accept clear_line (not only wide) so narrow island bridges never discard a valid sticky waypoint!
	local stick = DCSP.run.nav_stick
	if stick and t < stick.until_t and (stick.goal - goal):Length2D() < 120
		and (stick.pos - pos):Length2D() > 60
		and (DCSP.plates.clear_line_wide(pos, stick.pos, 20) or clear_line(pos, stick.pos) or stick.native) then
		return stick.pos
	end
	if stick and not (stick.native or clear_line(pos, stick.pos)) then DCSP.run.nav_stick = nil end
	-- Final hop straight at the goal when it's both close and wide-clear (open exit arch / door):
	-- uses hull-width clearance so we never cut straight into a wooden fence corner!
	if (pos - goal):Length2D() <= 900 and DCSP.plates.clear_line_wide(pos, goal, 26) then
		-- exit rush: the doorway point itself may sit in an unwalkable lip cell ("1 step short");
		-- aim deeper INSIDE the arch so the hero always completes the step into the trigger zone.
		if DCSP.run.backstage_since then
			local dx, dy = goal.x - pos.x, goal.y - pos.y
			local dl = math.sqrt(dx * dx + dy * dy)
			if dl > 1 then return Vector(goal.x + dx / dl * 150, goal.y + dy / dl * 150, goal.z) end
		end
		return goal
	end
	local c = ensure_path(pos, goal, false)
	local points = c.points
	if not points or #points == 0 then
		local creep = creep_toward(pos, goal, 1500)
		local creep_d = creep and (creep - pos):Length2D() or 0
		if (not DCSP.run.in_airlock) and (goal - pos):Length2D() > 320
			and ((not creep) or ((creep - goal):Length2D() > 320 and creep_d < 280)) then
			local sk = DCSP.pick_skirt_detour(pos, goal, DCSP.run.detour_side or 1)
			if sk and (sk - pos):Length2D() > 70 then
				sk = DCSP.plates.nudge_center(sk)
				DCSP.run.nav_stick = {goal = goal, pos = sk, until_t = t + 1.8}
				return sk
			end
		end
		if creep and creep_d > 70 then return DCSP.plates.nudge_center(creep) end
		return pos
	end
	local idx = math.max(1, math.min(#points, c.idx or 1))
	while idx < #points do
		local dp = (points[idx] - pos):Length2D()
		if dp < 55 or (dp < 115 and DCSP.plates.clear_line_wide(pos, points[idx + 1], 24)) then
			idx = idx + 1
		else
			break
		end
	end
	-- Advance sequentially only to corners we can walk to with full hero hull clearance
	local look_end = math.min(#points, idx + 8)
	local pick_idx = nil
	for i = idx, look_end do
		if DCSP.plates.clear_line_wide(pos, points[i], 26) then
			pick_idx = i
		elseif pick_idx then
			break
		end
	end
	if not pick_idx then
		for i = idx, look_end do
			if clear_line(pos, points[i]) then
				pick_idx = i
			elseif pick_idx then
				break
			end
		end
	end
	-- Off the cached lane (knockback / external dodge around a corner): rebuild, but never hammer A*
	-- when the previous lookup already failed (`points` empty).
	if not pick_idx and t - (c.built_at or 0) >= 0.45 then
		c = ensure_path(pos, goal, true)
		points = c.points
		if not points or #points == 0 then
			local creep = creep_toward(pos, goal, 1500)
			local creep_d = creep and (creep - pos):Length2D() or 0
			if (not DCSP.run.in_airlock) and (goal - pos):Length2D() > 320
				and ((not creep) or ((creep - goal):Length2D() > 320 and creep_d < 280)) then
				local sk = DCSP.pick_skirt_detour(pos, goal, DCSP.run.detour_side or 1)
				if sk and (sk - pos):Length2D() > 70 then
					sk = DCSP.plates.nudge_center(sk)
					DCSP.run.nav_stick = {goal = goal, pos = sk, until_t = t + 1.8}
					return sk
				end
			end
			if creep and creep_d > 70 then return DCSP.plates.nudge_center(creep) end
			return pos
		end
		idx = 1
		while idx < #points do
			local dp = (points[idx] - pos):Length2D()
			if dp < 55 or (dp < 115 and DCSP.plates.clear_line_wide(pos, points[idx + 1], 24)) then
				idx = idx + 1
			else
				break
			end
		end
		for i = idx, math.min(#points, idx + 6) do
			if DCSP.plates.clear_line_wide(pos, points[i], 24) then pick_idx = i elseif pick_idx then break end
		end
		if not pick_idx then
			for i = idx, math.min(#points, idx + 6) do
				if clear_line(pos, points[i]) then pick_idx = i elseif pick_idx then break end
			end
		end
	end
	local use_idx = pick_idx or idx
	-- On native multi-island paths where clear_line fails across a curved bridge/ramp, pick a point ~420-680u ahead
	-- along the native polyline so Dota's engine walks smoothly across the bridge instead of jittering!
	if c.native and not pick_idx then
		for i = idx, math.min(#points, idx + 8) do
			local dp = (points[i] - pos):Length2D()
			if dp >= 320 and dp <= 760 then
				use_idx = i
				break
			end
		end
	end
	c.idx = use_idx
	local chosen = (use_idx == #points) and points[use_idx] or DCSP.plates.nudge_center(points[use_idx])
	if (chosen - pos):Length2D() < 48 and use_idx < #points then
		use_idx = use_idx + 1
		c.idx = use_idx
		chosen = (use_idx == #points) and points[use_idx] or DCSP.plates.nudge_center(points[use_idx])
	end
	DCSP.run.nav_stick = {goal = goal, pos = chosen, until_t = t + 1.8, native = c.native == true}
	return chosen
end

-- Pick the cleanest open lateral detour point when direct/A* movement stalls at a cliff, chasm, tree, or fence
-- (scores rays at ±35°..±145° by clear walkable reach, open floor area at tip, and progress toward goal).
DCSP.pick_skirt_detour = function(pos, goal, prefer_side)
	local base_a = math.atan(goal.y - pos.y, goal.x - pos.x)
	local side = prefer_side or 1
	local offsets = {0.65, 1.05, 1.48, 1.92, 2.35}
	local best_pt, best_sc = nil, -math.huge
	local z = pos.z
	local cells = DCSP.run.wall_cells
	local t = DCSP.now()
	for _, sgn in ipairs({side, -side}) do
		for _, off in ipairs(offsets) do
			local a = base_a + sgn * off
			local ca, sa = math.cos(a), math.sin(a)
			local reach = 0
			for dist_r = 64, 480, 48 do
				local tx, ty = pos.x + ca * dist_r, pos.y + sa * dist_r
				if not DCSP.plates.traversable(Vector(tx, ty, z), 66)
					or (cells and wall_cell_blocked(cells, grid_key(cell_of(tx), cell_of(ty)), t)) then
					break
				end
				reach = dist_r
			end
			if reach >= 160 then
				local fx, fy = pos.x + ca * reach, pos.y + sa * reach
				-- Measure open floor around the ray tip (favors wide lanes around statues/trees over cliff ledges)
				local open_tip = 0
				for k = 0, 7 do
					local ka = k * 0.78539816
					if DCSP.plates.traversable(Vector(fx + math.cos(ka) * 112, fy + math.sin(ka) * 112, z), 66) then
						open_tip = open_tip + 1
					end
				end
				-- Bonus if from the tip we can advance toward goal (turning the corner past the chasm/statue/tree!)
				local fwd = 0
				local gdx, gdy = goal.x - fx, goal.y - fy
				local gd = math.max(1, math.sqrt(gdx * gdx + gdy * gdy))
				local gcx, gcy = gdx / gd, gdy / gd
				for fd = 64, 320, 64 do
					if DCSP.plates.traversable(Vector(fx + gcx * fd, fy + gcy * fd, z), 66) then
						fwd = fd
					else
						break
					end
				end
				local sc = reach * 1.15 + open_tip * 68 + fwd * 1.35 + (sgn == side and 45 or 0) - off * 55
				if sc > best_sc then
					best_sc = sc
					best_pt = Vector(fx, fy, z)
				end
			end
		end
	end
	return best_pt
end

-- Follows the path; on stall without mobs/dodge, stamps a 3-cell wall arc and re-routes via A*,
-- GridNav.BuildPath, or a tangential skirt around chasms/cliffs/props (instead of blindly clicking into the cliff!).
DCSP.walk_to = function(goal, attack_move)
	local hero = Heroes.GetLocal()
	local pos = Entity.GetAbsOrigin(hero)
	local t = DCSP.now()
	local hp_here = Entity.GetHealth(hero) / math.max(1, Entity.GetMaxHealth(hero))

	-- Active tangential detour around a cliff/chasm/statue: abort early if reached or stalled
	local dt = DCSP.run.walk_detour
	if dt then
		if t >= dt.until_t or (dt.goal - goal):Length2D() > 340 or (dt.pt - pos):Length2D() < 115 then
			DCSP.run.walk_detour = nil
			DCSP.run.path = nil
		else
			if t - dt.chk_t > 1.25 then
				local dm = math.sqrt((pos.x - dt.chk_x) ^ 2 + (pos.y - dt.chk_y) ^ 2)
				if dm < 38 and not NPC.IsStunned(hero) then
					DCSP.run.walk_detour = nil
					DCSP.run.detour_side = -(dt.side or 1)
					DCSP.run.path = nil
				else
					dt.chk_x, dt.chk_y, dt.chk_t = pos.x, pos.y, t
				end
			end
			if DCSP.run.walk_detour then
				DCSP.move_to(dt.pt, attack_move)
				return
			end
		end
	end

	-- Active native-engine direct walk (for narrow slanted wooden bridges): monitor progress so we never camp in a cliff!
	local wd = DCSP.run.walk_direct
	if wd and t < wd.until_t and (wd.goal - goal):Length2D() < 260 then
		local interval = wd.long and 2.4 or 1.45
		if t - (wd.chk_t or t) > interval then
			-- Long routes (height/zigzag) may legitimately take a couple of seconds
			-- before they show movement; compare in 3D so a ramp still counts.
			local dm
			if wd.long then
				dm = (pos - Vector(wd.chk_x or pos.x, wd.chk_y or pos.y, wd.chk_z or pos.z)):Length()
			else
				dm = math.sqrt((pos.x - (wd.chk_x or pos.x)) ^ 2 + (pos.y - (wd.chk_y or pos.y)) ^ 2)
			end
			if dm < (wd.long and 30 or 38) and not NPC.IsStunned(hero) then
				DCSP.run.walk_direct = nil
				local dside = -(DCSP.run.detour_side or 1)
				DCSP.run.detour_side = dside
				local sk = DCSP.pick_skirt_detour(pos, goal, dside)
				if sk then
					DCSP.run.walk_detour = {goal = goal, pt = sk, side = dside, until_t = t + 3.2, chk_x = pos.x, chk_y = pos.y, chk_t = t}
					DCSP.move_to(sk, attack_move)
					return
				end
			else
				wd.chk_x, wd.chk_y, wd.chk_z, wd.chk_t = pos.x, pos.y, pos.z, t
			end
		end
		if DCSP.run.walk_direct then
			DCSP.move_to(goal, attack_move)
			return
		end
	else
		DCSP.run.walk_direct = nil
	end

	-- Soft engine fallback by 3D progress. This is the case the raw "no movement"
	-- check misses: the hero keeps moving/jittering but never gets closer to the
	-- goal (zigzag rooms, a target on another floor). Never fires during combat,
	-- dodging, stun or a channel.
	local combat_task = (DCSP.run.task == "fight" or DCSP.run.task == "kite" or DCSP.run.task == "retreat"
		or DCSP.run.task == "evade" or DCSP.run.task == "cornered" or DCSP.run.task == "pull" or DCSP.run.task == "breakout"
		or DCSP.run.task == "dodge" or DCSP.run.task == "dodge_ext" or DCSP.run.task == "dodge_manual")
	if not DCSP.run.walk_direct and not DCSP.run.walk_detour and not combat_task
		and t >= (DCSP.run.walk3d_cd or 0) and t >= (DCSP.shared.dodge_until or 0)
		and not NPC.IsStunned(hero) and not DCSP.__hero_channel_like(hero) and hp_here > 0.25
		and DCSP.walk_3d_stuck(pos, goal, 3.0) then
		DCSP.run.walk3d, DCSP.run.walk3d_cd = nil, t + 4.0
		DCSP.run.walk_direct = {goal = goal, until_t = t + 5.0, chk_x = pos.x, chk_y = pos.y,
			chk_z = pos.z, chk_t = t, long = true}
		DCSP.run.path, DCSP.run.walk_detour = nil, nil
		DCSP.log("walk: 3D progress <5% for 3s, engine route", string.format("d=%.0f", (pos - goal):Length()))
		DCSP.move_to(goal, attack_move)
		return
	end

	-- Anti-oscillation (island ping-pong) watchdog: if hero bounces inside a 520u area for 3.6s without
	-- closing toward a distant goal (>450u), clear learned walls/detours and hand a clean native GridNav
	-- checkpoint 650u ahead to Dota's engine so we smoothly cross narrow island bridges.
	local d_goal_now = (goal - pos):Length2D()
	if d_goal_now > 450 and not NPC.IsStunned(hero) and t >= (DCSP.shared.dodge_until or 0) + 0.6 then
		local osc = DCSP.run.walk_osc
		if not osc or (osc.goal - goal):Length2D() > 260 or d_goal_now < (osc.best_d - 220) then
			DCSP.run.walk_osc = {goal = goal, x = pos.x, y = pos.y, best_d = d_goal_now, t = t}
		elseif t - osc.t >= 3.6 and math.sqrt((pos.x - osc.x) ^ 2 + (pos.y - osc.y) ^ 2) < 520 then
			DCSP.run.walk_osc = {goal = goal, x = pos.x, y = pos.y, best_d = d_goal_now, t = t + 1.0}
			DCSP.run.wall_cells, DCSP.run.nav_stick, DCSP.run.walk_detour, DCSP.run.path = nil, nil, nil, nil
			DCSP.run.wall_version = (DCSP.run.wall_version or 0) + 1
			local snapped_g = snap_goal_traversable(pos, goal, 480)
			local bp = GridNav.BuildPath(pos, snapped_g, false)
			local engine_pt = snapped_g
			if bp and #bp >= 2 then
				for _, bpt in ipairs(bp) do
					local bd = (bpt - pos):Length2D()
					if bd >= 480 and bd <= 950 then engine_pt = bpt break end
				end
			end
			DCSP.run.walk_direct = {goal = engine_pt, until_t = t + 2.5, chk_x = pos.x, chk_y = pos.y, chk_t = t}
			DCSP.log("walk: anti-oscillation -> native bridge route", string.format("%.0f,%.0f", engine_pt.x, engine_pt.y))
			DCSP.move_to(engine_pt, attack_move)
			return
		end
	else
		DCSP.run.walk_osc = nil
	end

	local w = DCSP.run.walk
	if not w or (w.goal - goal):Length2D() > 160 or t - w.t > 3.2 then
		w = {goal = goal, x = pos.x, y = pos.y, t = t, stalls = 0}
		DCSP.run.walk = w
	elseif t - w.t > 1.05 then
		local moved = math.sqrt((pos.x - w.x) ^ 2 + (pos.y - w.y) ^ 2)
		local holding = t < (DCSP.run.hazard_hold or 0) + 1 or t < (DCSP.shared.dodge_until or 0) + 1
		if moved < 26 and not holding and not NPC.IsStunned(hero) and (goal - pos):Length2D() > 140 then
			w.stalls = (w.stalls or 0) + 1
			DCSP.run.nav_stick = nil
			local ahead = w.next or goal
			local dx, dy = ahead.x - pos.x, ahead.y - pos.y
			local len = math.max(1, math.sqrt(dx * dx + dy * dy))
			local ux, uy = dx / len, dy / len
			local x, y = pos.x + ux * 78, pos.y + uy * 78
			local mobs_ahead = #DCSP.fight.enemies(hero, Vector(x, y, pos.z), 230)
			local open_n = 0
			for _, s in ipairs(STEPS) do
				if GridNav.IsTraversable(Vector(pos.x + s[1] * GRID, pos.y + s[2] * GRID, pos.z)) then
					open_n = open_n + 1
				end
			end
			local ally_near = false
			local team = Entity.GetTeamNum(hero)
			for _, u in ipairs(DCSP.fight.world()) do
				if u ~= hero and Entity.IsAlive(u) and Entity.GetTeamNum(u) == team and NPC.IsHero(u)
					and (Entity.GetAbsOrigin(u) - Vector(x, y, pos.z)):Length2D() < 135 then
					ally_near = true
					break
				end
			end
			if mobs_ahead > 0 then
				-- narrow bridge/corridor blocked by mobs: clear the way instead of nudging into them
				attack_move = true
			elseif DCSP.run.backstage_since or DCSP.run.task == "sideshow" then
				-- Open-exit rush or minigame entry: only click raw goal directly when ALREADY close to the arch (<= 460u).
				-- Farther away (> 460u), route via a nudged BuildPath bend or tangential skirt so we NEVER slam into walls!
				local dist_g = (goal - pos):Length2D()
				if dist_g <= 460 then
					-- aim a bit deeper INSIDE the arch so the step always completes (same reason as the <=900 hop)
					local ok_g = goal
					if DCSP.run.backstage_since then
						local dx, dy = goal.x - pos.x, goal.y - pos.y
						local dl = math.sqrt(dx * dx + dy * dy)
						if dl > 1 then ok_g = Vector(goal.x + dx / dl * 150, goal.y + dy / dl * 150, goal.z) end
					end
					DCSP.run.walk_direct = {goal = ok_g, until_t = t + 2.2, chk_x = pos.x, chk_y = pos.y, chk_t = t}
					DCSP.run.path = nil
					DCSP.log(DCSP.run.backstage_since and "exit rush: direct engine route through the arch" or "sideshow: direct engine route")
					w.x, w.y, w.t = pos.x, pos.y, t
					DCSP.move_to(ok_g, attack_move)
					return
				end
				-- Anti-flap: keep the skirt side while it gains ground; flip it only when its 3.5s window expires
				local dside
				local sk = DCSP.run.skirt
				local dist_now = (goal - pos):Length2D()
				if sk and dist_now < (sk.best or dist_now) - 40 then
					sk.best, sk.until_t = dist_now, t + 3.5
				elseif not sk or t >= sk.until_t then
					local side = -((sk and sk.side) or DCSP.run.detour_side or 1)
					sk = {side = side, until_t = t + 3.5, best = dist_now}
					DCSP.run.skirt = sk
				end
				dside = sk.side
				DCSP.run.detour_side = dside
				local detour_pt = nil
				local bp = GridNav.BuildPath(pos, goal, false)
				if bp and #bp >= 2 then
					for _, bpt in ipairs(bp) do
						local bd = (bpt - pos):Length2D()
						if bd >= 180 and bd <= 620 and clear_line(pos, bpt) then
							detour_pt = DCSP.plates.nudge_center(bpt)
							break
						end
					end
					if not detour_pt then
						for _, bpt in ipairs(bp) do
							local bd = (bpt - pos):Length2D()
							if bd >= 180 and bd <= 620 then
								detour_pt = DCSP.plates.nudge_center(bpt)
								break
							end
						end
					end
				end
				if not detour_pt or (detour_pt - pos):Length2D() < 120 then
					detour_pt = DCSP.pick_skirt_detour(pos, goal, dside)
					if detour_pt then detour_pt = DCSP.plates.nudge_center(detour_pt) end
				end
				DCSP.run.path = nil
				w.x, w.y, w.t = pos.x, pos.y, t
				if detour_pt then
					DCSP.run.walk_detour = {goal = goal, pt = detour_pt, side = dside, until_t = t + 2.4, chk_x = pos.x, chk_y = pos.y, chk_t = t}
					DCSP.log("exit rush: wall skirt ->", string.format("%.0f,%.0f", detour_pt.x, detour_pt.y))
					DCSP.move_to(detour_pt, attack_move)
					return
				end
				DCSP.run.walk_direct = {goal = goal, until_t = t + 1.6, chk_x = pos.x, chk_y = pos.y, chk_t = t}
				DCSP.move_to(goal, attack_move)
				return
			elseif open_n <= 2 or ally_near then
				-- truly narrow 1-tile bridge or ally bodyblock: brief engine route with stall watch
				DCSP.run.walk_direct = {goal = goal, until_t = t + 2.4, chk_x = pos.x, chk_y = pos.y, chk_t = t}
				DCSP.run.path = nil
				DCSP.log("walk: narrow bridge, brief engine route")
				w.x, w.y, w.t = pos.x, pos.y, t
				DCSP.move_to(goal, attack_move)
				return
			elseif w.stalls >= 2 and math.abs((goal.z or 0) - (pos.z or 0)) > 90
				and not NPC.IsStunned(hero) and t >= (DCSP.shared.dodge_until or 0)
				and hp_here > 0.25 then
				-- Goal is on another level (ramp/ledge/lower floor). The custom A*
				-- can't stitch the height, so let the engine pathfinder build it.
				DCSP.run.walk_direct = {goal = goal, until_t = t + 5.0, chk_x = pos.x, chk_y = pos.y,
					chk_z = pos.z, chk_t = t, long = true}
				DCSP.run.path, DCSP.run.walk_detour = nil, nil
				DCSP.log("walk: height difference, long engine route", string.format("dz=%.0f", (goal.z or 0) - (pos.z or 0)))
				w.x, w.y, w.t = pos.x, pos.y, t
				DCSP.move_to(goal, attack_move)
				return
			elseif w.stalls == 1 and open_n >= 4 then
				-- Stamp a small arc across the blocked tree/fence/cliff edge (short 8s TTL on timed stages)
				local ba = math.atan(uy, ux)
				local wttl = DCSP.run.timed_stage and 8 or 40
				learn_wall_cell(pos.x + ux * 68, pos.y + uy * 68, wttl)
				learn_wall_cell(pos.x + ux * 108, pos.y + uy * 108, wttl)
				learn_wall_cell(pos.x + math.cos(ba + 0.65) * 76, pos.y + math.sin(ba + 0.65) * 76, math.min(wttl, 32))
				learn_wall_cell(pos.x + math.cos(ba - 0.65) * 76, pos.y + math.sin(ba - 0.65) * 76, math.min(wttl, 32))
				DCSP.run.path = nil
				DCSP.log("walk blocked at", string.format("%.0f,%.0f", x, y), "- marking arc & rerouting")
			else
				-- Open-gate rush: stop side-stepping, order the doorway itself (watchdog inside walk_direct aborts us back to skirts)
				if DCSP.run.backstage_since and w.stalls >= 2 then
					local dist_g2 = (goal - pos):Length2D()
					local hp_now = hp_frac and hp_frac(hero) or 1
					if dist_g2 <= 2600 and hp_now > 0.30 and not NPC.IsStunned(hero) then
						-- After repeated failures give the engine a longer window (zigzag/height exits).
						local long_exit = w.stalls >= 3
						DCSP.run.walk_direct = {goal = goal, until_t = t + (long_exit and 5.0 or 2.1),
							chk_x = pos.x, chk_y = pos.y, chk_z = pos.z, chk_t = t, long = long_exit}
						DCSP.run.path = nil
						DCSP.log("exit: pushing through the open gate directly", string.format("dist=%.0f", dist_g2))
						w.x, w.y, w.t = pos.x, pos.y, t
						DCSP.move_to(goal, attack_move)
						return
					end
				end
				-- Repeated stall (e.g. fence/chasm/statue, including Survive stages): try native BuildPath bend, else skirt laterally!
				learn_wall_cell(x, y, DCSP.run.timed_stage and 8 or 40)
				DCSP.run.path = nil
				-- Anti-flap: keep the skirt side while it gains ground; flip it only when its 3.5s window expires
				local dside
				local sk = DCSP.run.skirt
				local dist_now = (goal - pos):Length2D()
				if sk and dist_now < (sk.best or dist_now) - 40 then
					sk.best, sk.until_t = dist_now, t + 3.5
				elseif not sk or t >= sk.until_t then
					local side = -((sk and sk.side) or DCSP.run.detour_side or 1)
					sk = {side = side, until_t = t + 3.5, best = dist_now}
					DCSP.run.skirt = sk
				end
				dside = sk.side
				DCSP.run.detour_side = dside
				local detour_pt = nil
				local bp = GridNav.BuildPath(pos, goal, false)
				if bp and #bp >= 2 then
					local ga = math.atan(goal.y - pos.y, goal.x - pos.x)
					for _, bpt in ipairs(bp) do
						local bd = (bpt - pos):Length2D()
						if bd >= 160 and bd <= 560 then
							local da = math.abs(math.atan(math.sin(math.atan(bpt.y - pos.y, bpt.x - pos.x) - ga),
								math.cos(math.atan(bpt.y - pos.y, bpt.x - pos.x) - ga)))
							if da > 0.42 then detour_pt = DCSP.plates.nudge_center(bpt) break end
						end
					end
				end
				detour_pt = detour_pt or DCSP.pick_skirt_detour(pos, goal, dside)
				if detour_pt then
					detour_pt = DCSP.plates.nudge_center(detour_pt)
					DCSP.run.walk_detour = {goal = goal, pt = detour_pt, side = dside, until_t = t + 3.0, chk_x = pos.x, chk_y = pos.y, chk_t = t}
					DCSP.log("walk: cliff/wall skirt ->", string.format("%.0f,%.0f", detour_pt.x, detour_pt.y))
					w.x, w.y, w.t = pos.x, pos.y, t
					DCSP.move_to(detour_pt, attack_move)
					return
				end
				local long_walk = w.stalls >= 3
				DCSP.run.walk_direct = {goal = goal, until_t = t + (long_walk and 5.0 or 2.0),
					chk_x = pos.x, chk_y = pos.y, chk_z = pos.z, chk_t = t, long = long_walk}
				w.x, w.y, w.t = pos.x, pos.y, t
				DCSP.move_to(goal, attack_move)
				return
			end
		elseif moved >= 70 then
			w.stalls = 0
		end
		w.x, w.y, w.t = pos.x, pos.y, t
	end
	local step = waypoint(pos, goal)
	if (step - pos):Length2D() < 25 and (goal - pos):Length2D() > 140 then
		if DCSP.run.backstage_since or DCSP.run.task == "sideshow" then
			-- Custom A* returned our own feet (e.g. dynamic curtain just opened or narrow corridor bend):
			-- pick a nudged intermediate BuildPath point or tangential skirt; only click raw goal when near the arch (<= 520u)!
			local bp = GridNav.BuildPath(pos, goal, false)
			local pick_bp = nil
			if bp and #bp >= 2 then
				for _, bpt in ipairs(bp) do
					local bd = (bpt - pos):Length2D()
					if bd >= 140 and bd <= 620 then pick_bp = DCSP.plates.nudge_center(bpt) break end
				end
				if not pick_bp then
					for _, bpt in ipairs(bp) do
						if (bpt - pos):Length2D() >= 110 then pick_bp = DCSP.plates.nudge_center(bpt) break end
					end
				end
			end
			if not pick_bp then
				local sk = DCSP.pick_skirt_detour(pos, goal, DCSP.run.detour_side or 1)
				if sk then pick_bp = DCSP.plates.nudge_center(sk) end
			end
			step = pick_bp or (((goal - pos):Length2D() <= 520) and goal or step)
		elseif not DCSP.run.in_airlock then
			-- Learned wall / building blocked direct A*: skirt laterally around it instead of freezing in place!
			local dside = DCSP.run.detour_side or 1
			local sk = DCSP.pick_skirt_detour(pos, goal, dside)
			if sk then
				sk = DCSP.plates.nudge_center(sk)
				DCSP.run.walk_detour = {goal = goal, pt = sk, side = dside, until_t = t + 2.6, chk_x = pos.x, chk_y = pos.y, chk_t = t}
				step = sk
			end
		end
	end
	w.next = step
	DCSP.move_to(step, attack_move)
end

-- The way out of the stage: the arrow once it shows, then the exit marker that isn't the door we came
-- in through, and when `allow_fallback` is true (gate already open, e.g. boss killed!), also checks
-- ready teammates, direction hints, and Logic_Airlock arches so we never miss a boss stage exit!
local function exit_spot(hero, allow_fallback)
	if DCSP.run.arrow then return DCSP.run.arrow end
	-- the marker doesn't move; look it up again every few seconds at most
	local cached = DCSP.run.exit_cache
	local spot = nil
	if cached and DCSP.now() < cached.until_t then
		spot = cached.pos
	else
		local safe = DCSP.run.safe
		local pick = nearest_npc(hero, function(name, npc)
			if name ~= "npc_dota_building_airlock_indicator" or DCSP.plates.is_old_npc(npc) then return false end
			return not safe or (Entity.GetAbsOrigin(npc) - safe):Length2D() > 1500
		end)
		if not pick and safe then
			local farthest, far_d = nil, 450
			for _, npc in ipairs(DCSP.fight.world()) do
				if Entity.IsAlive(npc) and NPC.GetUnitName(npc) == "npc_dota_building_airlock_indicator" and not DCSP.plates.is_old_npc(npc) then
					local no = Entity.GetAbsOrigin(npc)
					if not DCSP.plates.is_old_point(no, 420) then
						local d = (no - safe):Length2D()
						if d > far_d then farthest, far_d = npc, d end
					end
				end
			end
			pick = farthest
		end
		spot = pick and Entity.GetAbsOrigin(pick)
		-- the marker drops out of sight at times (dark stages, fog): keep the last sighting
		if spot then DCSP.run.exit_last = spot else spot = DCSP.run.exit_last end
		DCSP.run.exit_cache = {pos = spot, until_t = DCSP.now() + 2.5}
	end
	if spot or not allow_fallback then return spot end
	-- Gate is open (e.g. boss killed or minigame finished) and indicator NPC is absent/fogged:
	-- 1) Ready ally on exit plate, 2) reachable Logic_Airlock, 3) next backstage NPC behind open curtain, 4) allies heading out!
	local hpos = Entity.GetAbsOrigin(hero)
	local peers, rpeers, team_c = DCSP.plates.ally_info(hero)
	for _, rp in ipairs(rpeers) do
		if rp.pos and not DCSP.plates.is_old_point(rp.pos, 420) then return rp.pos end
	end
	local al = find_airlock(hero)
	if al and Entities.Contains(al) then
		local ao = Entity.GetAbsOrigin(al)
		if ao and not DCSP.plates.is_old_point(ao, 420)
			and (not DCSP.run.safe or (ao - DCSP.run.safe):Length2D() > 500)
			and (not DCSP.plates.near_path_ok or DCSP.plates.near_path_ok(hpos, ao, 160)) then
			return ao
		end
	end
	local next_npc = nearest_npc(hero, function(name, n)
		if DCSP.plates.is_old_npc(n) or DCSP.plates.is_bad_npc(n) then return false end
		local is_room = (name == DCSP.SHOPKEEPER) or (name:find(DCSP.NPC_PREFIX, 1, true) == 1)
			or (name == "npc_dota_dark_carnival_elite_chest") or (name:find("door_prize", 1, true) ~= nil)
		if not is_room then return false end
		local no = Entity.GetAbsOrigin(n)
		if DCSP.plates.is_old_point(no, 420) then return false end
		return (not DCSP.plates.near_path_ok) or DCSP.plates.near_path_ok(hpos, no, 160)
	end, 4800)
	if next_npc then
		return Entity.GetAbsOrigin(next_npc)
	end
	if team_c and (team_c - hpos):Length2D() > 300 and not DCSP.plates.is_old_point(team_c, 420)
		and ((not DCSP.run.safe) or (team_c - DCSP.run.safe):Length2D() > (hpos - DCSP.run.safe):Length2D() + 140)
		and ((not DCSP.plates.near_path_ok) or DCSP.plates.near_path_ok(hpos, team_c, 160)) then
		return team_c
	end
	local lead_p, lead_d = nil, (DCSP.run.safe and (hpos - DCSP.run.safe):Length2D() + 180 or 320)
	for _, pe in ipairs(peers) do
		if pe.pos and not DCSP.plates.is_old_point(pe.pos, 420) and (pe.pos - hpos):Length2D() > 300 then
			local pd = DCSP.run.safe and (pe.pos - DCSP.run.safe):Length2D() or (pe.pos - hpos):Length2D()
			if pd > lead_d and ((not DCSP.plates.near_path_ok) or DCSP.plates.near_path_ok(hpos, pe.pos, 160)) then
				lead_p, lead_d = pe.pos, pd
			end
		end
	end
	if lead_p then return lead_p end
	return nil
end

-- Active server direction hint (used on gauntlet / corridor / objective stages when arrow isn't up).
local function hint_spot(hero)
	if not DCSP.run.hints then return nil end
	local pos = Entity.GetAbsOrigin(hero)
	local best, best_d
	for _, h in pairs(DCSP.run.hints) do
		local p = h.pos
		if h.entindex and h.entindex > 0 then
			local e = Entity.Get(h.entindex)
			if e and Entity.IsEntity(e) and Entity.IsAlive(e) then p = Entity.GetAbsOrigin(e) end
		end
		if p and (math.abs(p.x) + math.abs(p.y)) > 64 then
			local d = (p - pos):Length2D()
			if d > 180 and (not best_d or d < best_d) then best, best_d = p, d end
		end
	end
	return best
end

-- Where to wait for the exit to open: a reachable walkable staging point on our side of the closed door
-- (handles multi-island rooms where straight-line offsets toward run.safe may fall into water/chasms).
-- With `arch` set (gate is already open) the point hugs the doorway line: just before the zone that
-- counts as "behind the exit". Standing on that line keeps the hero under the arch, while the monsters'
-- allowed area ends slightly earlier, so they cannot reach the hero there.
local function hold_spot(exit, hero_pos, arch)
	local over = DCSP.run.hold_override
	if over and DCSP.now() < over.until_t and not arch then return over.pos end
	local cached = DCSP.run.hold
	if cached and (cached.exit - exit):Length2D() < 50 and (cached.arch == true) == (arch == true) then return cached.pos end
	local from = hero_pos or DCSP.run.safe or exit
	local dx, dy = from.x - exit.x, from.y - exit.y
	local len = math.sqrt(dx * dx + dy * dy)
	local base_a = len > 1 and math.atan(dy, dx) or 0
	local spot = nil
	-- Arch mode tries the closest valid point to the 145u "inside the exit" boundary first.
	-- Keep a 30-40u margin: a 150u point plus the hero hull/stop overshoot was crossing the
	-- boundary and marking the vestibule, which made the bot run through the open door.
	local dists = arch and {180, 200, 220, 240, 270, 300, 340, 380, 430, 500} or {420, 280, 160, 540}
	-- First try direct straight-line offsets toward our side
	if len > 1 then
		for _, d in ipairs(dists) do
			local p = Vector(exit.x + dx / len * d, exit.y + dy / len * d, exit.z)
			if GridNav.IsTraversable(p) and clear_line(exit, p) and (not hero_pos or DCSP.plates.path_ok(hero_pos, p)) then
				spot = p
				break
			end
		end
	end
	-- Fallback radial search (for island bridges / angled entrances where straight line hits water)
	if not spot then
		local best_p, best_sc = nil, math.huge
		local radial = arch and {180, 220, 260, 320, 380, 460, 620} or {300, 460, 620}
		for _, d in ipairs(radial) do
			for k = 0, 7 do
				local ang = base_a + (k == 0 and 0 or ((k % 2 == 1 and 1 or -1) * math.ceil(k / 2) * 0.78539816))
				local p = Vector(exit.x + math.cos(ang) * d, exit.y + math.sin(ang) * d, exit.z)
				if GridNav.IsTraversable(p) then
					local ok_p = (not hero_pos) or DCSP.plates.path_ok(hero_pos, p)
					if ok_p then
						local sc = d + math.abs(math.atan(math.sin(ang - base_a), math.cos(ang - base_a))) * 140
						if sc < best_sc then best_p, best_sc = p, sc end
					end
				end
			end
			if best_p then break end
		end
		spot = best_p or snap_goal_traversable(from, exit, 480)
	end
	DCSP.run.hold = {exit = exit, pos = spot, arch = arch == true}
	return spot
end

-- The plates: four buttons in an arc 150-450 from the airlock, on the room side of it (props
-- behind it are the door). Plain props, so they're told apart by where they sit. The room side
-- is the way to the room's NPC, snapped to the map axis.
local function plate_spots(hero, airlock)
	local _, ready, team_c = DCSP.plates.ally_info(hero)
	local c = airlock and Entity.GetAbsOrigin(airlock) or nil
	local avoid_p = DCSP.run.in_airlock and DCSP.run.airlock_entry or ((not DCSP.backstage_open() and DCSP.plates.start_is_old()) and DCSP.run.stage_start_pos or nil)
	local avoid_r = DCSP.run.in_airlock and 560 or 680
	-- If an ally is already standing on a plate far from this airlock, locate their real button cluster
	if ready[1] and (not c or (ready[1].pos - c):Length2D() > 550) then
		local cl = DCSP.plates.find_cluster(hero, ready[1].pos, 4200, avoid_p, avoid_r)
		if #cl >= 2 then return cl end
	end
	if not c then
		return DCSP.plates.find_cluster(hero, DCSP.run.arrow or team_c, 4800, avoid_p, avoid_r)
	end
	local anchor = (ready[1] and ready[1].pos) or team_c or Entity.GetAbsOrigin(hero)
	local npc = nearest_npc(hero, function(name, n)
		return (name:find(DCSP.NPC_PREFIX, 1, true) == 1 or name == DCSP.SHOPKEEPER) and not DCSP.plates.is_old_npc(n)
	end, 4200)
	if npc and not ready[1] and DCSP.run.in_airlock then anchor = Entity.GetAbsOrigin(npc) end
	local rx, ry = anchor.x - c.x, anchor.y - c.y
	if math.abs(rx) >= math.abs(ry) then rx, ry = rx > 0 and 1 or -1, 0 else rx, ry = 0, ry > 0 and 1 or -1 end
	local front, both = {}, {}
	local entry = DCSP.run.in_airlock and DCSP.run.airlock_entry or nil
	local all_props = DCSP.plates.get_scene_lists()
	for _, e in ipairs(all_props) do
		if Entities.Contains(e) then
			local o = Entity.GetAbsOrigin(e)
			local d_entry = entry and (o - entry):Length2D() or 9999
			if d_entry >= 260 then
				local dx, dy = o.x - c.x, o.y - c.y
				local d = math.sqrt(dx * dx + dy * dy)
				if d_entry >= 320 and d > 95 and d < 580 and dx * rx + dy * ry > 5 and GridNav.IsTraversable(o) then
					front[#front + 1] = o
				end
				if d > 85 and d < 760 and GridNav.IsTraversable(o) then both[#both + 1] = o end
			end
		end
	end
	if #front >= 2 then return front end
	-- Hero may be behind the arch (e.g. inside old corridor): keep paired/clustered props on either side
	local paired = {}
	for i, a in ipairs(both) do
		for j, b in ipairs(both) do
			if i ~= j and math.abs(a.z - b.z) < 40 then
				local pd = (a - b):Length2D()
				if pd >= 85 and pd <= 340 then paired[#paired + 1] = a break end
			end
		end
	end
	if #paired >= 2 then return paired end
	if #front > 0 then return front end
	-- Last resort: free-standing 2x2 / 4-pad cluster near allies or arrow (away from entrance arch / stage start)
	local cl = DCSP.plates.find_cluster(hero, DCSP.run.arrow or team_c or c, 4800, avoid_p, avoid_r)
	if #cl >= 2 then return cl end
	return both
end

local function stand_on_plate(hero, max_anchor, max_radius)
	local t = DCSP.now()
	local pos = Entity.GetAbsOrigin(hero)
	local peers, ready, team_c = DCSP.plates.ally_info(hero)
	local entry = DCSP.run.in_airlock and DCSP.run.airlock_entry or nil
	local my_idx = Entity.GetIndex(hero)
	local function in_bounds(pt)
		if not pt then return false end
		if max_anchor and max_radius then
			return (pt - max_anchor):Length2D() <= max_radius
		end
		return true
	end
	-- Reset calm backstage wait if a teammate steps onto a pressure plate
	if #ready ~= (DCSP.run.plate_ready_cnt or 0) then
		DCSP.run.plate_ready_cnt = #ready
		if #ready > 0 then
			DCSP.run.plate_settled = nil
			DCSP.run.plate_recheck = nil
		end
	end
	-- Discard cached plate_spot if it falls outside caller's max_radius (prevents exit <-> distant plate oscillation!)
	if DCSP.run.plate_spot and not in_bounds(DCSP.run.plate_spot) then
		DCSP.run.plate_spot, DCSP.run.plate_arrived = nil, nil
	end

	-- Track when teammates stop near a spot so we know who stepped onto a plate first
	DCSP.run.plate_peer_t = DCSP.run.plate_peer_t or {}
	local active_peer_ids = {}
	for _, pe in ipairs(peers) do
		local pid = Entity.GetIndex(pe.unit)
		active_peer_ids[pid] = true
		local rec = DCSP.run.plate_peer_t[pid]
		if not rec or (pe.pos - rec.pos):Length2D() > 38 then
			DCSP.run.plate_peer_t[pid] = {pos = pe.pos, since = t}
		end
	end
	for pid in pairs(DCSP.run.plate_peer_t) do
		if not active_peer_ids[pid] then DCSP.run.plate_peer_t[pid] = nil end
	end

	-- Prune expired temporary avoid list (plates we intentionally stepped off because a teammate shares them)
	if DCSP.run.plate_avoid then
		local kept = {}
		for _, av in ipairs(DCSP.run.plate_avoid) do
			if t < av.until_t then kept[#kept + 1] = av end
		end
		DCSP.run.plate_avoid = kept
	end
	local function is_avoided(pt)
		for _, av in ipairs(DCSP.run.plate_avoid or {}) do
			if (av.pos - pt):Length2D() < 86 then return true end
		end
		return false
	end
	-- Pressure pads sit ~110-180u apart in narrow corridors, each pad radius is ~55-65u.
	-- Keep occupation radius tight (82u) so a teammate on a NEIGHBORING pad never makes a free pad look busy!
	local function plate_occupied(pt, rad)
		local r = rad or 82
		for _, pe in ipairs(peers) do
			if (pe.pos - pt):Length2D() < r and math.abs(pe.pos.z - pt.z) <= 65 then
				return true, pe
			end
		end
		return false, nil
	end
	local function ally_heading_to(pt)
		local my_d = (pt - pos):Length2D()
		for _, pe in ipairs(peers) do
			if NPC.IsRunning(pe.unit) then
				local pd = (pt - pe.pos):Length2D()
				if pd < my_d - 110 and pd < 280 then
					local fwd = Entity.GetRotation(pe.unit):GetForward()
					local dx, dy = (pt.x - pe.pos.x) / math.max(pd, 1), (pt.y - pe.pos.y) / math.max(pd, 1)
					if dx * fwd.x + dy * fwd.y > 0.86 then return true end
				end
			end
		end
		return false
	end

	-- If already standing on a plate: FIRST verify it is NOT a stale plate from the PREVIOUS backstage room
	-- (e.g. Round 3-3 opens while we still stand physically on the old airlock button -> PLATE stays on,
	--  yet HUD shows StandOnPressurePlate == false and teammates ran ahead to the new 2x2 plates!).
	local has_plate_mod = NPC.HasModifier(hero, DCSP.PLATE)
	if has_plate_mod and DCSP.wants("StandOnPressurePlate") then
		DCSP.run.plate_unmet_since = DCSP.run.plate_unmet_since or t
		local unmet_s = t - DCSP.run.plate_unmet_since
		local far_ready_ally, far_allies = false, 0
		for _, pe in ipairs(peers) do
			local pd = (pe.pos - pos):Length2D()
			if pd > 420 and NPC.HasModifier(pe.unit, DCSP.PLATE) then far_ready_ally = true end
			if pd > 500 then far_allies = far_allies + 1 end
		end
		local on_old_spot = DCSP.plates.is_old_point(pos, (not DCSP.run.in_airlock and not DCSP.backstage_open()) and 520 or 320)
			or ((not DCSP.run.in_airlock and not DCSP.backstage_open() and DCSP.plates.start_is_old()) and DCSP.run.stage_start_pos ~= nil and (pos - DCSP.run.stage_start_pos):Length2D() < 560)
			or (DCSP.run.in_airlock and entry ~= nil and (pos - entry):Length2D() < 260)
		local stale_plate = false
		if not DCSP.run.in_airlock then
			if on_old_spot or far_ready_ally or far_allies >= 2 then
				stale_plate = true
			end
		else
			if unmet_s >= 2.2 and (far_ready_ally or on_old_spot) then
				stale_plate = true
			end
		end
		if stale_plate then
			DCSP.run.plate_avoid = DCSP.run.plate_avoid or {}
			if not is_avoided(pos) then
				DCSP.run.plate_avoid[#DCSP.run.plate_avoid + 1] = {pos = Vector(pos.x, pos.y, pos.z), until_t = t + 14.0}
			end
			DCSP.run.plate_spot, DCSP.run.plate_arrived, DCSP.run.plate_overlap_since, DCSP.run.plate_entered_at = nil, nil, nil, nil
			DCSP.run.plate_settled, DCSP.run.plate_recheck, DCSP.run.plate_unmet_since = nil, nil, nil
			DCSP.run.plate_direct_until = nil
			if not DCSP.run.stale_plate_log_at or t - DCSP.run.stale_plate_log_at > 2.5 then
				DCSP.run.stale_plate_log_at = t
				DCSP.log("plate: ignoring stale PLATE (objective still incomplete)", string.format("old=%s far_r=%s far=%d", tostring(on_old_spot), tostring(far_ready_ally), far_allies))
			end
			has_plate_mod = false
		end
	else
		DCSP.run.plate_unmet_since = nil
	end

	-- Verify NO other stationary ready hero is sharing THIS EXACT SAME plate!
	-- Tight 76u radius + require ally is NOT just running past us and also has PLATE modifier.
	if has_plate_mod then
		DCSP.run.plate_entered_at = DCSP.run.plate_entered_at or t
		local sharer, sharer_d = nil, 76
		for _, pe in ipairs(peers) do
			if not NPC.IsRunning(pe.unit) and NPC.HasModifier(pe.unit, DCSP.PLATE) then
				local pd = (pe.pos - pos):Length2D()
				if pd < sharer_d and math.abs(pe.pos.z - pos.z) <= 65 then
					sharer, sharer_d = pe, pd
				end
			end
		end
		if sharer then
			DCSP.run.plate_overlap_since = DCSP.run.plate_overlap_since or t
			local overlap_age = t - DCSP.run.plate_overlap_since
			local sid = Entity.GetIndex(sharer.unit)
			local s_since = (DCSP.run.plate_peer_t[sid] and DCSP.run.plate_peer_t[sid].since) or t
			local i_arrived_later = DCSP.run.plate_entered_at > s_since + 0.45
			local tie_lose = math.abs(DCSP.run.plate_entered_at - s_since) <= 0.45 and my_idx > sid
			-- Yield only after we actually overlap the same button; leave enough margin so bots never dance off solo pads
			local should_yield = (i_arrived_later and overlap_age >= 0.65)
				or (tie_lose and overlap_age >= 1.15)
				or (overlap_age >= 2.60)
			if should_yield then
				DCSP.run.plate_avoid = DCSP.run.plate_avoid or {}
				DCSP.run.plate_avoid[#DCSP.run.plate_avoid + 1] = {pos = Vector(pos.x, pos.y, pos.z), until_t = t + 7.5}
				DCSP.run.plate_spot, DCSP.run.plate_arrived, DCSP.run.plate_overlap_since, DCSP.run.plate_entered_at = nil, nil, nil, nil
				DCSP.run.plate_direct_until = t + 3.5
				DCSP.log("plate: yielding shared button to ally", string.format("d=%.0f overlap=%.1fs", sharer_d, overlap_age))
			else
				DCSP.run.plate_since = t
				DCSP.set_task("plate")
				return true
			end
		else
			DCSP.run.plate_overlap_since = nil
			DCSP.run.plate_since = t
			DCSP.run.plate_direct_until = nil
			DCSP.set_task("plate")
			return true
		end
	else
		DCSP.run.plate_entered_at = nil
		DCSP.run.plate_overlap_since = nil
	end

	-- Immediately retarget if a stationary/ready teammate actually occupies the exact button we are walking to
	-- (use short lock hysteresis so two moving bots never oscillate back and forth mid-walk!)
	if DCSP.run.plate_spot then
		local occ, pe = plate_occupied(DCSP.run.plate_spot, 74)
		local hard_taken = occ and pe and (NPC.HasModifier(pe.unit, DCSP.PLATE) or not NPC.IsRunning(pe.unit))
		local soft_bad = is_avoided(DCSP.run.plate_spot) and t >= (DCSP.run.plate_lock_until or 0)
		if hard_taken or soft_bad then
			local cur_d = (DCSP.run.plate_spot - pos):Length2D()
			if cur_d > 50 or not NPC.HasModifier(hero, DCSP.PLATE) then
				DCSP.run.plate_spot, DCSP.run.plate_arrived, DCSP.run.plate_lock_until = nil, nil, nil
			end
		end
	end
	-- Immediately retarget if a teammate already activated a plate far from our current target spot
	if DCSP.run.plate_spot and ready[1] and (ready[1].pos - DCSP.run.plate_spot):Length2D() > 580 then
		-- Make sure at least no ready ally is near our current spot (wide 4-corner buttons can be >580u apart)
		local any_near = false
		for _, rp in ipairs(ready) do
			if (rp.pos - DCSP.run.plate_spot):Length2D() <= 950 then any_near = true break end
		end
		if not any_near then
			DCSP.run.airlock, DCSP.run.plate_spot, DCSP.run.plate_arrived, DCSP.run.plate_try = nil, nil, nil, 0
		end
	end
	-- Also drop stale entrance-side spot if >= 2 grouped allies are far away deeper in the room
	if DCSP.run.plate_spot and team_c and (team_c - DCSP.run.plate_spot):Length2D() > 750
		and ((not DCSP.run.in_airlock and (DCSP.run.plate_try or 0) >= 2)
			or (entry and (team_c - entry):Length2D() > (DCSP.run.plate_spot - entry):Length2D() + 400)) then
		DCSP.run.airlock, DCSP.run.plate_spot, DCSP.run.plate_arrived, DCSP.run.plate_try = nil, nil, nil, 0
	end
	-- Inside backstage, never stay glued to a spot right beside the closed entrance curtain
	if entry and DCSP.run.plate_spot and (DCSP.run.plate_spot - entry):Length2D() < 460
		and not (ready[1] and (ready[1].pos - entry):Length2D() < 560) then
		if DCSP.run.airlock and Entities.Contains(DCSP.run.airlock) and DCSP.plates.is_entry_airlock(DCSP.run.airlock) then
			DCSP.run.bad_airlocks = DCSP.run.bad_airlocks or {}
			DCSP.run.bad_airlocks[Entity.GetIndex(DCSP.run.airlock)] = true
		end
		DCSP.run.airlock, DCSP.run.plate_spot, DCSP.run.plate_arrived, DCSP.run.path = nil, nil, nil, nil
		DCSP.run.nav_stick = nil
	end
	local airlock = find_airlock(hero)
	if airlock and not in_bounds(Entity.GetAbsOrigin(airlock)) then airlock = nil end
	-- Outside backstage before the exit opens (e.g. penultimate wave 4-button start):
	-- NEVER pick the entrance airlock behind us near run.stage_start_pos!
	if airlock and not DCSP.run.in_airlock and not DCSP.backstage_open() and DCSP.plates.start_is_old() and DCSP.run.stage_start_pos then
		if (Entity.GetAbsOrigin(airlock) - DCSP.run.stage_start_pos):Length2D() < 1100 then
			airlock = nil
		end
	end
	-- Calm idle while waiting in backstage after checking candidate plates (wake up immediately if any ally gets ready!)
	if DCSP.run.plate_settled and DCSP.run.in_airlock and not max_anchor then
		if #ready > 0 or t >= (DCSP.run.plate_recheck or 0) then
			DCSP.run.plate_settled, DCSP.run.plate_recheck = nil, nil
		else
			DCSP.set_task("wait", "backstage")
			return true
		end
	end
	-- Only count as "arrived" when standing right ON the pad center (< 48u), so we never stop outside
	-- the ~55u button hitbox and falsely blacklist a real button!
	if DCSP.run.plate_spot and (DCSP.run.plate_spot - pos):Length2D() < 48 then
		DCSP.run.plate_arrived = DCSP.run.plate_arrived or t
	end
	local done_here = DCSP.run.plate_arrived and t - DCSP.run.plate_arrived > 1.75
	if not DCSP.run.plate_spot or done_here or t - DCSP.run.plate_since > 11.5 then
		if done_here and DCSP.run.plate_spot then
			DCSP.run.plate_avoid = DCSP.run.plate_avoid or {}
			DCSP.run.plate_avoid[#DCSP.run.plate_avoid + 1] = {pos = Vector(DCSP.run.plate_spot.x, DCSP.run.plate_spot.y, DCSP.run.plate_spot.z), until_t = t + 11.0}
		end
		DCSP.run.plate_arrived = nil
		DCSP.run.plate_spot = nil
		DCSP.run.plate_lock_until = nil
		local spots = {}
		-- After 3+ failed attempts around this airlock, retire it and search deeper ahead (respecting max_radius!)
		if (DCSP.run.plate_try or 0) >= 3 and not max_anchor then
			local avoid = entry or (airlock and Entity.GetAbsOrigin(airlock)) or pos
			if airlock and Entities.Contains(airlock) and entry
				and (Entity.GetAbsOrigin(airlock) - entry):Length2D() < 700 then
				DCSP.run.bad_airlocks = DCSP.run.bad_airlocks or {}
				DCSP.run.bad_airlocks[Entity.GetIndex(airlock)] = true
			end
			DCSP.run.airlock = nil
			spots = DCSP.plates.find_cluster(hero, (ready[1] and ready[1].pos) or team_c or DCSP.run.arrow, 4800, avoid, 620)
			if #spots == 0 then
				spots = DCSP.plates.find_cluster(hero, (ready[1] and ready[1].pos) or team_c or DCSP.run.arrow, 4800)
			end
		end
		if #spots == 0 then
			spots = plate_spots(hero, airlock)
		end
		-- Enforce max_anchor/max_radius, same Z-plane, skip retired previous-room pads behind fences, and verify walkable path
		local bounded, fallback_bounded = {}, {}
		local skip_entry_r = (not DCSP.run.in_airlock and not DCSP.backstage_open()) and 560 or 220
		local plate_max_dz = (not DCSP.run.in_airlock and DCSP.wants("StandOnPressurePlate")) and 520 or 180
		for _, sp in ipairs(spots) do
			local near_start = (not DCSP.run.in_airlock and not DCSP.backstage_open() and DCSP.plates.start_is_old() and DCSP.run.stage_start_pos ~= nil)
				and (sp - DCSP.run.stage_start_pos):Length2D() < 560
			if in_bounds(sp) and math.abs((sp.z or pos.z) - pos.z) <= plate_max_dz
				and not DCSP.plates.is_old_point(sp, skip_entry_r) and not near_start then
				local sd = (sp - pos):Length2D()
				local max_out = (DCSP.wants("StandOnPressurePlate") or #DCSP.fight.enemies(hero, pos, 2000) == 0) and 3800 or 1600
				local far_outside = (not DCSP.run.in_airlock) and (not ready[1]) and sd > max_out
				if not far_outside then
					local pok, plen = true, sd
					if sd > 140 then
						pok, plen = DCSP.plates.near_path_ok(pos, sp, 95)
					end
					if pok and plen <= sd * 2.8 + 750 then
						bounded[#bounded + 1] = sp
					elseif pok then
						fallback_bounded[#fallback_bounded + 1] = sp
					end
				end
			end
		end
		spots = #bounded > 0 and bounded or fallback_bounded
		-- After scanning every local plate (>= max(6, #spots + 2) tries) with no ready ally, take a brief 4.5s breather instead of spinning!
		if DCSP.run.in_airlock and not max_anchor and #ready == 0 and #spots > 0 and (DCSP.run.plate_try or 0) >= math.max(6, #spots + 2) then
			DCSP.run.plate_settled = true
			DCSP.run.plate_recheck = t + 4.5
			DCSP.run.plate_try = 0
			DCSP.run.plate_spot = nil
			DCSP.set_task("wait", "backstage")
			return true
		end
		-- Filter out plates actually occupied by a teammate (tight 82u radius so adjacent pads stay selectable!)
		local free_spots, backup_free = {}, {}
		for _, sp in ipairs(spots) do
			if not plate_occupied(sp, 82) then
				if not is_avoided(sp) and not ally_heading_to(sp) then
					free_spots[#free_spots + 1] = sp
				elseif not is_avoided(sp) then
					backup_free[#backup_free + 1] = sp
				end
			end
		end
		if #free_spots == 0 then free_spots = backup_free end
		-- If every known spot was temporarily avoided/occupied, retry any physically unoccupied spot (ignore avoid list)
		if #free_spots == 0 then
			for _, sp in ipairs(spots) do
				if not plate_occupied(sp, 72) then
					free_spots[#free_spots + 1] = sp
				end
			end
		end
		-- Also append 4th-corner rectangle extrapolation if 3 allies are already ready on 3 corners!
		if #free_spots == 0 and #ready >= 3 then
			for i = 1, #ready do
				for j = i + 1, #ready do
					for k = j + 1, #ready do
						local pts = {ready[i].pos, ready[j].pos, ready[k].pos}
						for ci = 1, 3 do
							local c = pts[ci]
							local a = pts[ci % 3 + 1]
							local b = pts[(ci + 1) % 3 + 1]
							local ax, ay = a.x - c.x, a.y - c.y
							local bx, by = b.x - c.x, b.y - c.y
							local la, lb = math.sqrt(ax * ax + ay * ay), math.sqrt(bx * bx + by * by)
							if la >= 90 and la <= 1900 and lb >= 90 and lb <= 1900 then
								if math.abs((ax * bx + ay * by) / (la * lb)) <= 0.30 then
									local f = Vector(a.x + b.x - c.x, a.y + b.y - c.y, (a.z + b.z + c.z) / 3)
									if not plate_occupied(f, 80) and GridNav.IsTraversable(f) then
										free_spots[#free_spots + 1] = f
									end
								end
							end
						end
					end
				end
			end
		end
		-- Row extrapolation when 2+ allies sit in a line of buttons
		if #free_spots == 0 and #ready >= 2 then
			for i = 1, #ready do
				for j = i + 1, #ready do
					local dx, dy = ready[j].pos.x - ready[i].pos.x, ready[j].pos.y - ready[i].pos.y
					local sd = math.sqrt(dx * dx + dy * dy)
					if sd >= 95 and sd <= 520 then
						for _, cand in ipairs({
							Vector(ready[i].pos.x - dx, ready[i].pos.y - dy, ready[i].pos.z),
							Vector(ready[j].pos.x + dx, ready[j].pos.y + dy, ready[j].pos.z),
							Vector((ready[i].pos.x + ready[j].pos.x) * 0.5, (ready[i].pos.y + ready[j].pos.y) * 0.5, ready[i].pos.z),
						}) do
							if not plate_occupied(cand, 80) and GridNav.IsTraversable(cand) then
								free_spots[#free_spots + 1] = cand
							end
						end
					end
				end
			end
		end

		if #free_spots > 0 then
			-- Pick the closest truly un-avoided, unoccupied pad deterministically (never flip-flop via modulo over
			-- a live-changing distance sort, which previously caused A <-> B back-and-forth oscillation!).
			-- When multiple bots exist and no tries failed yet, break close ties by stable spatial order + hero index.
			table.sort(free_spots, function(a, b)
				local da, db = (a - pos):Length2D(), (b - pos):Length2D()
				if math.abs(da - db) > 90 then return da < db end
				if math.abs(a.x - b.x) > 25 then return a.x < b.x end
				return a.y < b.y
			end)
			if (DCSP.run.plate_try or 0) == 0 and #free_spots >= 2 then
				local near_tie = ((free_spots[2] - pos):Length2D() - (free_spots[1] - pos):Length2D()) < 140
				DCSP.run.plate_spot = near_tie and free_spots[(my_idx % math.min(#free_spots, 2)) + 1] or free_spots[1]
			else
				DCSP.run.plate_spot = free_spots[1]
			end
			DCSP.run.plate_lock_until = t + 2.2
		elseif ready[1] and in_bounds(ready[1].pos)
			and not DCSP.plates.is_old_point(ready[1].pos, skip_entry_r)
			and not ((not DCSP.run.in_airlock and not DCSP.backstage_open() and DCSP.plates.start_is_old() and DCSP.run.stage_start_pos ~= nil) and (ready[1].pos - DCSP.run.stage_start_pos):Length2D() < 560) then
			-- Ring search around ready ally, strictly skipping any angle occupied by an ally
			local rp = ready[1].pos
			local chosen
			for step_r = 1, 2 do
				local rad = step_r == 1 and 185 or 270
				for k = 0, 7 do
					local ang = math.rad(45 * ((DCSP.run.plate_try + k) % 8))
					local cand = Vector(rp.x + math.cos(ang) * rad, rp.y + math.sin(ang) * rad, rp.z)
					if in_bounds(cand) and not plate_occupied(cand, 80) and not is_avoided(cand) and GridNav.IsTraversable(cand) then
						chosen = cand
						break
					end
				end
				if chosen then break end
			end
			if chosen then DCSP.run.plate_spot = chosen end
		elseif team_c and in_bounds(team_c) and (team_c - pos):Length2D() > 300
			and not DCSP.plates.is_old_point(team_c, skip_entry_r)
			and not ((not DCSP.run.in_airlock and not DCSP.backstage_open() and DCSP.plates.start_is_old() and DCSP.run.stage_start_pos ~= nil) and (team_c - DCSP.run.stage_start_pos):Length2D() < 560)
			and (not entry or (team_c - entry):Length2D() > (pos - entry):Length2D() + 120) then
			DCSP.run.plate_spot = team_c
		elseif airlock and (DCSP.run.plate_try or 0) < 4 then
			local c = Entity.GetAbsOrigin(airlock)
			for k = 0, 7 do
				local angle = math.rad(45 * ((DCSP.run.plate_try + k) % 8) + 22.5 * math.floor(DCSP.run.plate_try / 8))
				local cand = Vector(c.x + math.cos(angle) * 195, c.y + math.sin(angle) * 195, c.z)
				if in_bounds(cand) and not plate_occupied(cand, 118) and not is_avoided(cand) and GridNav.IsTraversable(cand) then
					DCSP.run.plate_spot = cand
					break
				end
			end
		elseif airlock and DCSP.run.in_airlock and not max_anchor then
			-- Already checked 4 angles around airlock without PLATE triggering: brief calm wait before rechecking
			DCSP.run.plate_settled = true
			DCSP.run.plate_recheck = t + 4.5
			DCSP.run.plate_try = 0
			DCSP.set_task("wait", "backstage")
			return true
		elseif DCSP.run.in_airlock and not max_anchor then
			-- Exit airlock/plates haven't streamed in yet (e.g. long Z/U corridor):
			-- follow a deeper reachable ally or advance toward a reachable new room NPC (never walk to the decorative shrine).
			local dest = nil
			if entry then
				local best_pd = math.max(460, (pos - entry):Length2D() + 180)
				for _, pe in ipairs(peers) do
					local pd = (pe.pos - entry):Length2D()
					if pd > best_pd and not DCSP.plates.is_old_point(pe.pos, 260) and DCSP.plates.path_ok(pos, pe.pos) then
						dest, best_pd = pe.pos, pd
					end
				end
			end
			if not dest then
				local npc = nearest_npc(hero, function(name, n)
					if DCSP.plates.is_old_npc(n) or DCSP.plates.is_bad_npc(n) then return false end
					local is_room = name:find(DCSP.NPC_PREFIX, 1, true) == 1 or name == DCSP.SHOPKEEPER
						or name:find("door_prize", 1, true) or name == "npc_dota_dark_carnival_elite_chest"
					if not is_room then return false end
					local no = Entity.GetAbsOrigin(n)
					if entry and (no - entry):Length2D() <= 380 then return false end
					if DCSP.plates.point_visible(no) == false then return false end
					return DCSP.plates.path_ok(pos, no)
				end, 4800)
				if npc and (Entity.GetAbsOrigin(npc) - pos):Length2D() > 260 then
					dest = Entity.GetAbsOrigin(npc)
				end
			end
			if dest then
				DCSP.run.plate_spot = dest
				DCSP.log("plate: advancing into backstage", string.format("%.0f,%.0f", dest.x, dest.y))
			else
				return false
			end
		else
			return false
		end
		if not DCSP.run.plate_spot then return false end
		DCSP.run.plate_try = DCSP.run.plate_try + 1
		DCSP.run.plate_since = t
	end
	if not DCSP.run.plate_spot then return false end
	local pd_spot = (DCSP.run.plate_spot - pos):Length2D()
	if pd_spot <= 26 then
		-- Standing squarely on the exact center of the pad: do NOT spam move orders / jitter in place!
		DCSP.set_task("plate", "wait")
		return true
	end
	DCSP.set_task("plate_go")
	-- Straight onto the button with the engine route (ПКМ): the server walks around stones/allies
	-- onto the pad. A* bails out when the cell in front is blocked (user: stood beside the button for 15s).
	if pd_spot <= 420 then
		DCSP.move_to(DCSP.run.plate_spot, false)
		return true
	end
	-- Fence-ban ONLY for far unreachable backstage plate targets (>320u, stalled >=4.8s after >=5.8s)
	-- so normal navigation around allies/corners near real buttons never false-triggers.
	if DCSP.run.in_airlock and pd_spot > 320 and t - (DCSP.run.plate_since or t) > 5.8 and DCSP.stalled(pos, DCSP.run.plate_spot, 4.8) then
		local ux, uy = (DCSP.run.plate_spot.x - pos.x) / math.max(pd_spot, 1), (DCSP.run.plate_spot.y - pos.y) / math.max(pd_spot, 1)
		learn_wall_cell(pos.x + ux * 85, pos.y + uy * 85, 35)
		learn_wall_cell(pos.x + ux * 145, pos.y + uy * 145, 35)
		DCSP.run.plate_avoid = DCSP.run.plate_avoid or {}
		DCSP.run.plate_avoid[#DCSP.run.plate_avoid + 1] = {pos = Vector(DCSP.run.plate_spot.x, DCSP.run.plate_spot.y, DCSP.run.plate_spot.z), until_t = t + 16}
		if DCSP.run.airlock and Entities.Contains(DCSP.run.airlock) and (Entity.GetAbsOrigin(DCSP.run.airlock) - DCSP.run.plate_spot):Length2D() < 550 then
			DCSP.run.bad_airlocks = DCSP.run.bad_airlocks or {}
			DCSP.run.bad_airlocks[Entity.GetIndex(DCSP.run.airlock)] = true
			DCSP.run.airlock = nil
		end
		DCSP.log("plate: banned unreachable plate behind fence", string.format("d=%.0f", pd_spot))
		DCSP.run.plate_spot, DCSP.run.plate_arrived, DCSP.run.plate_direct_until, DCSP.run.path, DCSP.run.progress = nil, nil, nil, nil, nil
		return false
	end
	-- If custom grid path stalls against an arch/rock/tree, hand off to engine pathing for 6 s
	if t < (DCSP.run.plate_direct_until or 0) then
		DCSP.move_to(DCSP.run.plate_spot, false)
	elseif DCSP.stalled(pos, DCSP.run.plate_spot, 2.0) then
		DCSP.run.plate_direct_until = t + 6
		DCSP.run.progress = nil
		DCSP.log("plate: own path stalled, letting engine walk around obstacle")
		DCSP.move_to(DCSP.run.plate_spot, false)
	else
		DCSP.walk_to(DCSP.run.plate_spot)
	end
	return true
end
--#endregion

--#region Dialogs
-- dc_build writes "entindex:option" for the dialog it is showing advice on
local function published_pick(entindex)
	local text = Config.ReadString("dc_shared", "npc_pick", "")
	local idx, option = text:match("^(%-?%d+):(%-?%d+)$")
	if tonumber(idx) == entindex then return tonumber(option) end
	return nil
end

-- True while a dialog holds us.
local function handle_dialog(hero)
	local d = DCSP.run.dialog
	if not d then return false end
	local t = DCSP.now()
	if d.npc == DCSP.SHOPKEEPER then
		DCSP.set_task("shop")
		-- If the shop HUD already closed (e.g. missed interact_event_npc_response or manual Esc), release immediately
		local ui_root = DCSP.hud_panel("CustomUIRoot")
		local ok_so, shop_vis = false, true
		if ui_root then ok_so, shop_vis = pcall(ui_root.HasClass, ui_root, "ShopIsOpen") end
		if ok_so and not shop_vis and t - d.opened > 2.2 then
			DCSP.shared.shop_entindex = nil
			DCSP.run.dialog = nil
			DCSP.run.shop_closed = t
			return false
		end
		-- buying is the Build Helper's job: close once it says it is done (accept "-1" fallback from recover_dialog).
		-- Allow up to 54s while Build Helper is actively buying/rerolling/socketing (late-game 10k+ pre-boss shopping!).
		local sd = Config.ReadString("dc_shared", "shop_done", "")
		local done = sd ~= "" and (sd == tostring(d.entindex) or sd == "-1")
		local shop_busy = DCSP.shared.shop_active_at and (os.clock() - DCSP.shared.shop_active_at < 9.0)
		local shop_limit = shop_busy and 54 or 26
		if (done and t - d.opened > 1.2) or t - d.opened > shop_limit then
			DCSP.net.pick_option(0, d.entindex)
			DCSP.run.shop_finishes = DCSP.run.shop_finishes or {}
			DCSP.run.shop_finishes[d.entindex] = (DCSP.run.shop_finishes[d.entindex] or 0) + 1
			Config.WriteString("dc_shared", "shop_done", "")
			DCSP.shared.shop_entindex = nil
			DCSP.run.dialog = nil
			DCSP.run.shop_closed = t
			-- Close lingering shop overlay via gentle step ONLY when our shop panel is actually still open
			-- and we are NOT already standing on a ready pressure plate (never step off a plate on a teammate's shop event!)
			if ok_so and shop_vis and not NPC.HasModifier(hero, DCSP.PLATE) and not (DCSP.run.objectives and DCSP.run.objectives.StandOnPressurePlate == true) then
				local hpos = Entity.GetAbsOrigin(hero)
				DCSP.move_to(hpos + Vector(140, 0, 0), false)
			end
		end
		return true
	end
	DCSP.set_task("talk", d.npc:gsub("^" .. DCSP.NPC_PREFIX, ""))
	if d.picked then
		if t - d.picked > 0.72 then
			DCSP.run.dialog = nil
			DCSP.run.last_dialog_end = t
		end
		return true
	end
	local safe_only = d.npc:find("scrappy", 1, true) ~= nil or d.npc:find("life_broker", 1, true) ~= nil
	local is_tuner = d.npc:find("augment_tuner", 1, true) ~= nil
	local pick = published_pick(d.entindex)
	-- Special signal -1 from Build Helper: option 0 looked destructive (e.g. Scrappy item card) and
	-- no safe Leave button was found — step away without picking so we never destroy gear/lives.
	if pick == -1 and t - d.opened > 0.55 then
		DCSP.log("pick safe walk-away", d.npc)
		DCSP.run.talked[d.entindex] = "walked"
		DCSP.run.last_dialog_end = t
		local pos = Entity.GetAbsOrigin(hero)
		DCSP.move_to(pos + Vector(260, 0, 0), false)
		DCSP.run.dialog = nil
		return true
	end
	-- For Scrappy / Life Broker, dismiss swiftly if Build Helper didn't publish within ~1.0s (option 0 is Leave/Exit).
	if not pick and safe_only and t - d.opened > (d.visit > 1 and 0.85 or 1.15) then
		pick = 0
	end
	-- No recognized title in Build Helper (e.g. localized RU augment_tuner card): do NOT stall 3s + walk away + revisit!
	-- Build Helper scans every 0.25s, so by 1.10s take option 0 right away when a quest/revisit or tuner dialog is open.
	local need_talk = DCSP.wants("TalkToEventNPC") or DCSP.wants("ClaimDoorPrize")
	if not pick and not safe_only and (need_talk or is_tuner or d.visit > 1) and t - d.opened > 1.10 then
		pick = 0
	end
	-- Free-choice funhouse NPCs (Zappy/Tonko/Bashy/Splashy/Tubby/OgreMagi/Ditto/Doozy/ScrollDealer/Crumpy/
	-- Egg Keeper): when Build Helper publishes no pick, take option 0 anyway — every option is a free gain,
	-- walking away grants nothing. Rubick spends gold, Scrappy/LifeBroker are destructive (handled above).
	if not pick and not safe_only then
		local ln = d.npc:lower()
		local free = ln:find("zappy", 1, true) or ln:find("tonko", 1, true) or ln:find("bashy", 1, true)
			or ln:find("splashy", 1, true) or ln:find("tubby", 1, true) or ln:find("ogre_magi", 1, true)
			or ln:find("ditto", 1, true) or ln:find("doozy", 1, true) or ln:find("scroll_dealer", 1, true)
			or ln:find("crumpy", 1, true) or ln:find("souvenir_dealer", 1, true)
			or ln:find("egg_keeper", 1, true) or ln:find("egg", 1, true)
		if free and t - d.opened > (d.visit > 1 and 1.0 or 1.35) then
			pick = 0
		end
	end
	if pick and pick >= 0 and t - d.opened > 0.45 then
		DCSP.log("pick", pick, d.npc)
		DCSP.net.pick_option(pick, d.entindex)
		d.picked = t
		DCSP.run.talked[d.entindex] = ((safe_only or is_tuner) and pick == 0) and "dismiss" or true
		DCSP.run.last_dialog_end = t
	elseif t - d.opened > 1.45 then
		if not need_talk then
			DCSP.run.talked[d.entindex] = "walked"
		end
		DCSP.run.last_dialog_end = t
		-- nothing worth taking: walk away, which dismisses the dialog
		local pos = Entity.GetAbsOrigin(hero)
		DCSP.move_to(pos + Vector(250, 0, 0), false)
		DCSP.run.dialog = nil
	end
	return true
end
--#endregion

-- shared with the other Self-Play modules
DCSP.nearest_npc = nearest_npc
DCSP.find_airlock = find_airlock
DCSP.nearest_pickup = nearest_pickup
DCSP.phase_left = phase_left
DCSP.boss_out_of_reach = boss_out_of_reach
DCSP.cell_of = cell_of
DCSP.grid_key = grid_key
DCSP.wall_cell_blocked = wall_cell_blocked
DCSP.learn_wall_cell = learn_wall_cell
DCSP.clear_line = clear_line
DCSP.waypoint = waypoint
DCSP.exit_spot = exit_spot
DCSP.hint_spot = hint_spot
DCSP.hold_spot = hold_spot
DCSP.stand_on_plate = stand_on_plate
DCSP.handle_dialog = handle_dialog
end
