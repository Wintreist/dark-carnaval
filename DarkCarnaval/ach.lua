-- Extracted from dark_carnival.lua: assets.ach
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version
-- Achievements tracker, persistent progress cache, and mandatory dev dumper
-- (Souvenirs 186, Relics 22, Difficulty 5+ Cogliacci clears 31).
local JSON = __require("assets.JSON")

local M = {
	souvenirs = {},
	pending_souvenirs = {},
	relics = {},
	diff5_heroes = {},
	gc_actions = {},
	mode_souvenirs = false,
	mode_relics = false,
	mode_diff5 = false,
	mode_diff5_autobuy = true,
	last_dump_at = 0,
	first_boss_cleared = false,
	gc_meta = {},
}

-- Exact 0..30 hero index order observed in DOTATooltipDarkCarnivalAchievement & GC Event 54 (14000/14300/14400+idx)
M.DIFF5_HERO_ORDER = {
	"arc_warden", "axe", "bex", "crystal_maiden", "dark_seer", "dawnbreaker", "dazzle",
	"gyrocopter", "hoodwink", "invoker", "keeper_of_the_light", "kez", "kunkka", "largo",
	"legion_commander", "lina", "marci", "mars", "mirana", "muerta", "oracle",
	"snapfire", "sniper", "spirit_breaker", "techies", "shredder", "troll_warlord",
	"ursa", "venomancer", "void_spirit", "windrunner",
}

local CACHE_DIR = Engine.GetCheatDirectory():gsub("[\\/]$", "") .. "\\assets\\data\\"
local CACHE_FILE = CACHE_DIR .. "dc_ach_cache.json"

local CYR_UP_TO_LO = {
	["А"]="а",["Б"]="б",["В"]="в",["Г"]="г",["Д"]="д",["Е"]="е",["Ё"]="ё",["Ж"]="ж",["З"]="з",["И"]="и",["Й"]="й",
	["К"]="к",["Л"]="л",["М"]="м",["Н"]="н",["О"]="о",["П"]="п",["Р"]="р",["С"]="с",["Т"]="т",["У"]="у",["Ф"]="ф",
	["Х"]="х",["Ц"]="ц",["Ч"]="ч",["Ш"]="ш",["Щ"]="щ",["Ъ"]="ъ",["Ы"]="ы",["Ь"]="ь",["Э"]="э",["Ю"]="ю",["Я"]="я",
}
local function utf8_lower(s)
	if type(s) ~= "string" or s == "" then return "" end
	local out = s:lower()
	out = out:gsub("[\xD0\xD1][\x80-\xBF]", function(ch) return CYR_UP_TO_LO[ch] or ch end)
	return out
end
M.utf8_lower = utf8_lower

-- Known craftable Dark Carnival relics / high-tier DC items (refined automatically once Dashboard dump runs).
M.RELIC_ITEMS = {
	item_dc_ballista = true,
	item_dc_bandits_arbalest = true,
	item_dc_bronze_legion_gauntlets = true,
	item_dc_cluster_bomb = true,
	item_dc_conjurers_catalyst = true,
	item_dc_crusaders_sabatons = true,
	item_dc_demolitionists_boots = true,
	item_dc_devils_will = true,
	item_dc_divine_regalia = true,
	item_dc_elven_tunic = true,
	item_dc_enchanted_quiver = true,
	item_dc_explosive_spring = true,
	item_dc_fairy_trinket = true,
	item_dc_force_boots = true,
	item_dc_giants_ring = true,
	item_dc_grove_bow = true,
	item_dc_havoc_hammer = true,
	item_dc_imp_claw = true,
	item_dc_ironwood_tree = true,
	item_dc_keen_optic = true,
	item_dc_khanda = true,
	item_dc_minotaur_horn = true,
	item_dc_mistwoods_striders = true,
	item_dc_ofrenda = true,
	item_dc_ogre_seal_totem = true,
	item_dc_paladin_sword = true,
	item_dc_penta_edged_sword = true,
	item_dc_princes_knife = true,
	item_dc_pyrebrand = true,
	item_dc_quickening_charm = true,
	item_dc_spell_prism = true,
	item_dc_stygian_desolator = true,
	item_dc_telescope = true,
	item_dc_tesla_coil = true,
	item_dc_timeless_relic = true,
	item_dc_tomokan_ballista = true,
	item_dc_trickster_cloak = true,
	item_dc_trident = true,
	item_dc_vambrace = true,
	item_hydras_breath = true,
	item_necronomicon_4 = true,
	item_ristuls_devotion = true,
	item_slippers_of_the_abyss = true,
	item_specialists_array = true,
	item_treads_of_ermacor = true,
	item_wand_of_the_brine = true,
	item_watchers_gaze = true,
}

-- Map texture stems seen in Dashboard/Shop icons -> item_dc_* name.
local TEX_TO_RELIC = {}
for item_name in pairs(M.RELIC_ITEMS) do
	local short = item_name:gsub("^item_", "")
	TEX_TO_RELIC[short] = item_name
	local no_dc = short:gsub("^dc_", "")
	if not TEX_TO_RELIC[no_dc] then TEX_TO_RELIC[no_dc] = item_name end
end

local function read_file(path)
	local f = io.open(path, "rb")
	if not f then return nil end
	local s = f:read("a")
	f:close()
	return s
end

local function write_file(path, text)
	local f = io.open(path, "wb")
	if not f then return false end
	f:write(text)
	f:close()
	return true
end

local function j_encode(tbl)
	if not (JSON and JSON.encode) then return nil end
	local ok, res = pcall(JSON.encode, JSON, tbl)
	if ok and type(res) == "string" then return res end
	local ok2, res2 = pcall(JSON.encode, tbl)
	return ok2 and type(res2) == "string" and res2 or nil
end

local function j_decode(str)
	if not (JSON and JSON.decode and type(str) == "string" and str ~= "") then return nil end
	local ok, res = pcall(JSON.decode, JSON, str)
	if ok and type(res) == "table" then return res end
	local ok2, res2 = pcall(JSON.decode, str)
	return ok2 and type(res2) == "table" and res2 or nil
end

function M.save()
	local payload = j_encode({
		souvenirs = M.souvenirs,
		relics = M.relics,
		diff5_heroes = M.diff5_heroes,
		gc_actions = M.gc_actions,
		updated_at = os.time(),
	})
	if payload then write_file(CACHE_FILE, payload) end
end

function M.load()
	if M._loaded then return end
	M._loaded = true
	local data = j_decode(read_file(CACHE_FILE))
	if not data then return end
	if type(data.souvenirs) == "table" then M.souvenirs = data.souvenirs end
	if type(data.relics) == "table" then
		M.relics = data.relics
		local pruned = false
		for _, bad_r in ipairs({"item_consecrated_wraps", "item_dc_boots_of_bearing", "item_dc_tranquil_boots"}) do
			if M.relics[bad_r] then M.relics[bad_r] = nil; pruned = true end
		end
		if pruned then M.save() end
	end
	if type(data.diff5_heroes) == "table" then M.diff5_heroes = data.diff5_heroes end
	if type(data.gc_actions) == "table" then M.gc_actions = data.gc_actions end
end

M.load()

local function tbl_count(t)
	local n = 0
	for _, v in pairs(t) do
		if v then n = n + 1 end
	end
	return n
end

function M.counts()
	return tbl_count(M.souvenirs), tbl_count(M.relics), tbl_count(M.diff5_heroes), tbl_count(M.pending_souvenirs)
end

function M.souvenir_mode() return M.mode_souvenirs == true end
function M.relic_mode() return M.mode_relics == true end
function M.diff5_mode() return M.mode_diff5 == true end

local function clean_souvenir_key(key)
	if not key or key == "" then return "" end
	return tostring(key)
		:gsub("^modifier_item_dark_carnival_relic_", "")
		:gsub("^modifier_dark_carnival_relic_", "")
		:gsub("^item_dark_carnival_relic_", "")
end

function M.has_souvenir(key)
	local k = clean_souvenir_key(key)
	if k == "" then return false end
	return M.souvenirs[k] == true or M.pending_souvenirs[k] == true
end

function M.mark_pending_souvenir(key)
	local k = clean_souvenir_key(key)
	if k == "" or M.souvenirs[k] or M.pending_souvenirs[k] then return false end
	if M.first_boss_cleared then
		M.souvenirs[k] = true
		M.save()
		Log.Write("[DC-Ach] Зачтён сувенир (после 1-го босса): " .. k)
	else
		M.pending_souvenirs[k] = true
		Log.Write("[DC-Ach] Подобран сувенир (ждёт 1-го босса): " .. k)
	end
	return true
end

function M.commit_pending_souvenirs()
	M.first_boss_cleared = true
	local added = 0
	for k, v in pairs(M.pending_souvenirs) do
		if v and not M.souvenirs[k] then
			M.souvenirs[k] = true
			added = added + 1
		end
	end
	M.pending_souvenirs = {}
	if added > 0 then
		M.save()
		Log.Write(string.format("[DC-Ach] После босса зачтено сувениров: +%d (всего %d)", added, tbl_count(M.souvenirs)))
	end
end

function M.reset_run()
	M.pending_souvenirs = {}
	M.first_boss_cleared = false
end

function M.is_relic(item_name)
	return item_name ~= nil and M.RELIC_ITEMS[item_name] == true
end

function M.has_relic(item_name)
	return item_name ~= nil and M.relics[item_name] == true
end

function M.is_target_relic(item_name)
	return M.mode_relics == true and M.is_relic(item_name) and not M.has_relic(item_name)
end

function M.mark_relic(item_name)
	if not item_name or not M.is_relic(item_name) or M.relics[item_name] then return false end
	M.relics[item_name] = true
	M.save()
	Log.Write("[DC-Ach] Зачтена реликвия: " .. item_name .. string.format(" (всего %d/22)", tbl_count(M.relics)))
	return true
end

function M.has_diff5(hero_short)
	if not hero_short then return false end
	local h = tostring(hero_short):gsub("^npc_dota_hero_", "")
	return M.diff5_heroes[h] == true
end

function M.mark_diff5(hero_short)
	if not hero_short then return false end
	local h = tostring(hero_short):gsub("^npc_dota_hero_", "")
	if h == "" or M.diff5_heroes[h] then return false end
	M.diff5_heroes[h] = true
	M.save()
	Log.Write("[DC-Ach] Зачтён герой для 5+ сложности: " .. h .. string.format(" (всего %d/31)", tbl_count(M.diff5_heroes)))
	return true
end

function M.on_gc_event_points(response)
	if type(response) ~= "table" or response.event_id ~= 54 then return end
	local meta = {}
	for k, v in pairs(response) do
		if type(v) ~= "table" then
			meta[tostring(k)] = v
		elseif k ~= "completed_actions" then
			meta[tostring(k) .. "_len"] = #v
		end
	end
	M.gc_meta = meta
	local actions = response.completed_actions
	if type(actions) ~= "table" then return end
	local changed = false
	for _, act in ipairs(actions) do
		local id = tonumber(act.action_id)
		local times = tonumber(act.times_completed or 1) or 1
		if id then
			local sk = tostring(id)
			if M.gc_actions[sk] ~= times then
				M.gc_actions[sk] = times
				changed = true
			end
			if id >= 14400 and id <= 14430 and times > 0 then
				local h = M.DIFF5_HERO_ORDER[id - 14400 + 1]
				if h and not M.diff5_heroes[h] then
					M.diff5_heroes[h] = true
					changed = true
				end
			end
		end
	end
	if changed then M.save() end
end

local function p_call(fn, ...)
	local ok, r = pcall(fn, ...)
	if ok then return r end
	return nil
end

local function panel_classes(p)
	local cls = p_call(p.GetClassList, p)
	if type(cls) ~= "table" then return {} end
	local map = {}
	for _, c in ipairs(cls) do map[c] = true end
	return map
end

local function icon_done_state(p)
	local cls = panel_classes(p)
	if cls.Completed or cls.Unlocked or cls.Collected or cls.Owned or cls.Achieved or cls.IsCompleted or cls.HasCleared then
		return true
	end
	if cls.Locked or cls.Grayscale or cls.Incomplete or cls.Unowned or cls.Missing or cls.Disabled or cls.NotEarned then
		return false
	end
	-- Check parent/sibling classes too (common in Valve/custom achievement icon wrappers)
	local par = p_call(p.GetParent, p)
	if par then
		local pcls = panel_classes(par)
		if pcls.Completed or pcls.Unlocked or pcls.Collected or pcls.Owned or pcls.Achieved then return true end
		if pcls.Locked or pcls.Grayscale or pcls.Incomplete or pcls.Unowned then return false end
	end
	return nil
end

-- Passive Panorama tooltip/dashboard scanner (reads colored vs grayscale icons when user opens achievements!).
function M.scan_dashboard(_unused, _reason)
	if not (Panorama and Panorama.GetPanelByName) then return 0 end
	local roots = {"DotaDashboard", "Tooltips", "PopupManager", "CustomUIRoot"}
	local parsed = 0
	local changed = false
	local seen_panels = {}

	local function walk(p, depth, in_ach_ctx)
		if not p or depth > 14 or seen_panels[p] then return end
		seen_panels[p] = true
		if not p_call(p.IsValid, p) then return end
		local vis = p_call(p.IsVisible, p)
		if vis == false then return end

		local pid = p_call(p.GetID, p) or ""
		local pt = p_call(p.GetPanelType, p) or ""
		local cls = p_call(p.GetClassList, p) or {}
		local cls_str = type(cls) == "table" and table.concat(cls, " ") or ""
		local src = (pt == "Image") and p_call(p.GetImageSrc, p) or nil

		local l_id = pid:lower()
		local l_cls = cls_str:lower()
		local l_src = type(src) == "string" and src:lower() or ""
		local ach_match = in_ach_ctx
			or l_id:find("achiev", 1, true) or l_id:find("carnival", 1, true)
			or l_id:find("souvenir", 1, true) or l_id:find("relic", 1, true)
			or l_id:find("cogliacci", 1, true) or l_id:find("tooltip", 1, true)
			or l_cls:find("achiev", 1, true) or l_cls:find("carnival", 1, true)
			or l_cls:find("souvenir", 1, true) or l_cls:find("relic", 1, true)
			or l_src:find("dark_carnival", 1, true)

		if ach_match then
			-- Try parsing Souvenir / Relic / Hero icons when visible
			if vis ~= false and l_src ~= "" then
				local done = icon_done_state(p)
				if done == true then
					local sv = l_src:match("dark_carnival_relic_([%w_]+)")
					if sv and not M.souvenirs[sv] then
						M.souvenirs[sv] = true
						changed = true
						parsed = parsed + 1
					end
					local hero_m = l_src:match("npc_dota_hero_([%w_]+)")
					if hero_m and in_ach_ctx and not M.diff5_heroes[hero_m] then
						M.diff5_heroes[hero_m] = true
						changed = true
						parsed = parsed + 1
					end
					for stem, iname in pairs(TEX_TO_RELIC) do
						if l_src:find(stem, 1, true) and not M.relics[iname] then
							M.relics[iname] = true
							changed = true
							parsed = parsed + 1
							break
						end
					end
				end
			end
		end

		local cnt = p_call(p.GetChildCount, p) or 0
		for i = 0, cnt - 1 do
			local ch = p_call(p.GetChild, p, i)
			if ch then walk(ch, depth + 1, ach_match) end
		end
	end

	for _, rname in ipairs(roots) do
		local root = p_call(Panorama.GetPanelByName, rname, false)
		if root then
			walk(root, 0, false)
		end
	end

	if changed then M.save() end
	return parsed
end

-- Auto-captures hovered (i) achievement tooltips in Main Menu while mouse is still over them.
-- Uses a hidden Panorama Label bridge so JS can pass DOTAHeroImage/DOTAItemImage/DOTAAbilityImage data cleanly to Lua.
local captured_tips = {}
local last_tip_times = {}
local seen_inactive_tips = {}
local scanned_inactive_panels = setmetatable({}, {__mode = "k"})
local last_fb_probe_t = 0
local tip_bridge_lbl = nil

local JS_READ_ACH_TOOLTIP = [[
(function(){
	try {
		var tip = $.GetContextPanel();
		var root = tip;
		while (root && root.GetParent && root.GetParent()) root = root.GetParent();
		var lbl = root && root.FindChildTraverse ? root.FindChildTraverse('__dc_ach_bridge') : null;
		if (lbl) lbl.text = '';
		var out = [];
		var check = ['Completed','Unlocked','Collected','Owned','Achieved','IsCompleted','HasCleared','HasCompleted','Earned','Done','Complete','Active','Obtained','Claimed','Cleared','Checked','Locked','Grayscale','Gray','GrayedOut','Incomplete','Unowned','Missing','Disabled','NotEarned','Unachieved','Hidden','Dimmed','Dim','TooltipVisible','Revealed','Found'];
		var readStyles = function(st) {
			if (!st) return '';
			var ks = [];
			try {
				for (var k in st) {
					var v = st[k];
					if (v !== null && v !== undefined && v !== '' && typeof v !== 'function') {
						ks.push(k + '=' + String(v).slice(0, 40));
					}
				}
			} catch (e) {}
			return ks.slice(0, 8).join(';');
		};
		var walk = function(p, d, inEntries) {
			if (!p || d > 10 || out.length > 1800) return;
			var pt = p.paneltype || '';
			var pid = p.id || '';
			var par = p.GetParent ? p.GetParent() : null;
			var isEntriesBox = (pid === 'AchievementTooltipHeroEntries' || pid === 'AchievementTooltipItemEntries' || pid === 'AchievementTooltipLabelEntries');
			var cls = [];
			for (var i = 0; i < check.length; i++) {
				var c = check[i];
				if ((p.BHasClass && p.BHasClass(c)) || (par && par.BHasClass && par.BHasClass(c))) cls.push(c);
			}
			var hn = p.heroname || '';
			var itn = p.itemname || '';
			var abn = p.abilityname || '';
			var txt = (pt === 'Label' && inEntries) ? (p.text || '').replace(/[\r\n|]+/g, ' ').slice(0, 80) : '';
			if (hn || itn || abn || pt === 'Image' || (inEntries && (pt === 'Label' || pt.indexOf('Souvenir') !== -1 || pt.indexOf('Relic') !== -1))) {
				var st = readStyles(p.style);
				var pst = par ? readStyles(par.style) : '';
				var ac = p.GetAttributeString ? p.GetAttributeString('src', '') : '';
				out.push(pt + '|' + hn + '|' + itn + '|' + abn + '|' + cls.join(',') + '|txt=' + txt + '|st=' + st + '|pst=' + pst + '|src=' + ac.slice(0, 80));
			}
			var n = p.GetChildCount ? p.GetChildCount() : 0;
			for (var k = 0; k < n; k++) walk(p.GetChild(k), d + 1, inEntries || isEntriesBox);
		};
		walk(tip, 0, false);
		if (lbl) lbl.text = out.join('\n');
	} catch (e) {}
})();
]]

local function parse_progress_nums(prog_txt)
	if type(prog_txt) ~= "string" then return nil, nil end
	local a, b = prog_txt:match("(%d+)%s*/%s*(%d+)")
	return tonumber(a), tonumber(b)
end

local function is_positive_cls(lcls)
	return (lcls:find("completed", 1, true) or lcls:find("unlocked", 1, true)
		or lcls:find("collected", 1, true) or lcls:find("owned", 1, true)
		or lcls:find("achieved", 1, true) or lcls:find("earned", 1, true)
		or lcls:find("obtained", 1, true) or lcls:find("claimed", 1, true)
		or lcls:find("cleared", 1, true) or lcls:find("checked", 1, true))
		and not (lcls:find("locked", 1, true) or lcls:find("grayscale", 1, true)
			or lcls:find("incomplete", 1, true) or lcls:find("unachieved", 1, true)
			or lcls:find("notearned", 1, true) or lcls:find("unowned", 1, true)
			or lcls:find("missing", 1, true))
end

local function quick_tip_header(root_p)
	local title_txt, prog_txt = "", ""
	local function walk_hdr(p, depth)
		if not p or depth > 4 or (title_txt ~= "" and prog_txt ~= "") then return end
		if not p_call(p.IsValid, p) then return end
		local pt = p_call(p.GetPanelType, p) or ""
		if pt == "Label" then
			local cls = p_call(p.GetClassList, p) or {}
			local cls_str = type(cls) == "table" and table.concat(cls, " ") or ""
			if title_txt == "" and cls_str:find("AchievementTooltipTitle", 1, true) then
				title_txt = p_call(p.GetText, p) or ""
			elseif prog_txt == "" and cls_str:find("AchievementTooltipProgress", 1, true) then
				prog_txt = p_call(p.GetText, p) or ""
			end
			return
		end
		local pid = p_call(p.GetID, p) or ""
		if pid == "AchievementTooltipHeroEntries" or pid == "AchievementTooltipItemEntries" or pid == "AchievementTooltipLabelEntries" then
			return
		end
		local cnt = p_call(p.GetChildCount, p) or 0
		for i = 0, cnt - 1 do
			local ch = p_call(p.GetChild, p, i)
			if ch then walk_hdr(ch, depth + 1) end
		end
	end
	walk_hdr(root_p, 0)
	return title_txt, prog_txt
end

function M.capture_live_tooltip(force_all)
	if not (Panorama and Panorama.GetPanelByName) then return false end
	local now = os.clock()
	local tip_root = p_call(Panorama.GetPanelByName, "Tooltips", false)
	if not tip_root or not p_call(tip_root.IsValid, tip_root) then return false end

	-- Collect Dark Carnival achievement tooltip panels under Tooltips
	local candidates = {}
	local root_children_info = force_all and {} or nil
	local bridge_found = nil
	local rc = p_call(tip_root.GetChildCount, tip_root) or 0
	for i = 0, rc - 1 do
		local ch = p_call(tip_root.GetChild, tip_root, i)
		if ch and p_call(ch.IsValid, ch) then
			local pt = p_call(ch.GetPanelType, ch) or ""
			local pid = p_call(ch.GetID, ch) or ""
			local vis = p_call(ch.IsVisible, ch) == true
			local cls = p_call(ch.GetClassList, ch) or {}
			local cls_str = type(cls) == "table" and table.concat(cls, " ") or ""
			if root_children_info then
				root_children_info[#root_children_info + 1] = string.format("  [%d] %s id=%s vis=%s cls=[%s]", i, pt, pid, tostring(vis), cls_str)
			end
			if pid == "__dc_ach_bridge" then
				if not bridge_found then
					bridge_found = ch
				else
					-- Remove duplicate bridge labels left by older hot-reloads
					p_call(ch.DeleteAsync, ch, 0)
				end
			elseif pt:find("DarkCarnivalAchievement", 1, true) or pid:find("DarkCarnivalAchievement", 1, true) or cls_str:find("AchievementTooltip", 1, true) then
				local active = cls_str:find("TooltipVisible", 1, true) ~= nil
				candidates[#candidates + 1] = {panel = ch, active = active, vis = vis}
			end
		end
	end
	if #candidates == 0 and (force_all or (now - last_fb_probe_t) >= 10.0) then
		last_fb_probe_t = now
		local fb = p_call(tip_root.FindChildTraverse, tip_root, "DarkCarnivalAchievementTooltip")
		if fb and p_call(fb.IsValid, fb) then
			local cls = p_call(fb.GetClassList, fb) or {}
			local cls_str = type(cls) == "table" and table.concat(cls, " ") or ""
			candidates[1] = {panel = fb, active = cls_str:find("TooltipVisible", 1, true) ~= nil, vis = p_call(fb.IsVisible, fb) == true}
		end
	end
	if #candidates == 0 and not force_all then return false end

	-- Reuse single bridge label across hot-reloads
	if bridge_found and p_call(bridge_found.IsValid, bridge_found) then
		tip_bridge_lbl = bridge_found
	elseif not (tip_bridge_lbl and p_call(tip_bridge_lbl.IsValid, tip_bridge_lbl)) then
		local existing = p_call(tip_root.FindChildTraverse, tip_root, "__dc_ach_bridge")
		if existing and p_call(existing.IsValid, existing) then
			tip_bridge_lbl = existing
		else
			tip_bridge_lbl = p_call(Panorama.CreatePanel, "Label", "__dc_ach_bridge", tip_root, "", "visibility: collapse;")
		end
	end

	-- Prefer active (TooltipVisible) candidates; never re-walk already-scanned inactive panels on passive ticks
	local has_active = false
	for _, c in ipairs(candidates) do
		if c.active then has_active = true break end
	end

	local captured_any = false
	local changed = false
	for _, c in ipairs(candidates) do
		local ach_tip = c.panel
		local should_inspect = force_all or c.active or (not has_active and not scanned_inactive_panels[ach_tip])
		if should_inspect and not force_all then
			-- Cheap header-only pre-check (skips walking 186+ souvenir icons when tooltip was already captured recently)
			local qt, qp = quick_tip_header(ach_tip)
			if not c.active then
				scanned_inactive_panels[ach_tip] = true
				if qt == "" then should_inspect = false end
			end
			if should_inspect and qt ~= "" then
				local qsig = qt .. ":" .. qp
				if c.active and (now - (last_tip_times[qsig] or 0)) < 12.0 then
					should_inspect = false
				elseif not c.active and seen_inactive_tips[qsig] then
					should_inspect = false
				end
			end
		end
		if should_inspect then
			local lines = {}
			local title_txt, prog_txt = "", ""
			local entry_cnt = 0
			local lua_entries = {}
			local seen = {}
			local function walk_tip(p, depth, in_entries, parent_cls_str)
				if not p or depth > 12 or seen[p] or #lines > 2600 then return end
				seen[p] = true
				if not p_call(p.IsValid, p) then return end
				if not force_all and depth > 0 and p_call(p.IsVisible, p) == false then return end
				local pid = p_call(p.GetID, p) or ""
				local pt = p_call(p.GetPanelType, p) or ""
				local cls = p_call(p.GetClassList, p) or {}
				local cls_str = type(cls) == "table" and table.concat(cls, " ") or ""
				local txt = (pt == "Label") and p_call(p.GetText, p) or nil
				local src = (pt == "Image") and p_call(p.GetImageSrc, p) or nil
				if cls_str:find("AchievementTooltipTitle", 1, true) and txt then title_txt = txt end
				if cls_str:find("AchievementTooltipProgress", 1, true) and txt then prog_txt = txt end
				local is_entries_box = (pid == "AchievementTooltipHeroEntries" or pid == "AchievementTooltipItemEntries" or pid == "AchievementTooltipLabelEntries")
				local is_leaf_entry = (pt == "Image" or pt == "DOTAItemImage" or pt == "DOTAHeroImage" or pt == "DOTAAbilityImage")
					or (in_entries and (pt == "Label" or pt:find("Souvenir", 1, true) or pt:find("Relic", 1, true)))
				if is_leaf_entry then
					entry_cnt = entry_cnt + 1
					lua_entries[#lua_entries + 1] = {
						pt = pt,
						cls = cls_str,
						pcls = parent_cls_str or "",
						txt = txt or "",
						src = src or "",
					}
				end
				lines[#lines + 1] = string.format(
					"%s[%s] id=%s cls=[%s]%s%s",
					string.rep("  ", math.min(depth, 5)),
					tostring(pt), tostring(pid), cls_str,
					(txt and txt ~= "") and (" txt=" .. tostring(txt):gsub("[\r\n]+", " ")) or "",
					(src and src ~= "") and (" src=" .. tostring(src)) or ""
				)
				local cnt = p_call(p.GetChildCount, p) or 0
				for i = 0, cnt - 1 do
					local ch = p_call(p.GetChild, p, i)
					if ch then walk_tip(ch, depth + 1, in_entries or is_entries_box, cls_str) end
				end
			end
			walk_tip(ach_tip, 0, false, "")

			if entry_cnt >= 3 or (force_all and title_txt ~= "") then
				local tip_key = tostring(title_txt ~= "" and title_txt or entry_cnt)
				local qsig = tip_key .. ":" .. tostring(prog_txt)
				local sig = qsig .. ":" .. tostring(entry_cnt)
				local allow = false
				if force_all then
					allow = true
				elseif c.active then
					allow = (now - (last_tip_times[sig] or 0)) >= 12.0
				elseif not seen_inactive_tips[sig] then
					seen_inactive_tips[sig] = true
					seen_inactive_tips[qsig] = true
					allow = true
				end
				if allow then
					last_tip_times[sig] = now
					last_tip_times[qsig] = now
					if tip_bridge_lbl and Engine and Engine.RunScript then
						p_call(tip_bridge_lbl.SetText, tip_bridge_lbl, "")
						pcall(Engine.RunScript, JS_READ_ACH_TOOLTIP, ach_tip)
					end
					local bridge_txt = (tip_bridge_lbl and p_call(tip_bridge_lbl.IsValid, tip_bridge_lbl)) and p_call(tip_bridge_lbl.GetText, tip_bridge_lbl) or ""
					local parsed = 0
					local prog_done, prog_total = parse_progress_nums(prog_txt)
					if type(bridge_txt) == "string" and bridge_txt ~= "" then
						lines[#lines + 1] = ""
						lines[#lines + 1] = "--- JS Bridge Entries ---"
						local rows = {}
						for row in bridge_txt:gmatch("[^\r\n]+") do
							lines[#lines + 1] = "  " .. row
							local pt, hn, itn, abn, cls_s = row:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)")
							if pt then
								local idx = #rows + 1
								local le = lua_entries[idx]
								local combined_cls = (cls_s or "")
								if le and le.pt == pt then
									combined_cls = combined_cls .. " " .. (le.cls or "") .. " " .. (le.pcls or "")
								end
								rows[idx] = {
									pt = pt,
									hn = hn or "",
									itn = itn or "",
									abn = abn or "",
									lcls = combined_cls:lower(),
									src = (le and le.src) or (row:match("|src=([^|]*)") or ""),
								}
							end
						end
						-- Auto-detect completion class if progress X/Y has X > 0 and standard class names don't match
						local inferred_pos_cls, inferred_neg_cls = nil, nil
						if prog_done and prog_done > 0 and prog_total and prog_total > prog_done then
							local token_counts = {}
							local real_rows = 0
							for _, r in ipairs(rows) do
								if r.hn ~= "" or r.itn ~= "" or r.abn ~= "" then
									real_rows = real_rows + 1
									local seen_tok = {}
									for tok in r.lcls:gmatch("[%w_%-]+") do
										if not seen_tok[tok] then
											seen_tok[tok] = true
											token_counts[tok] = (token_counts[tok] or 0) + 1
										end
									end
								end
							end
							if real_rows == prog_total then
								for tok, cnt in pairs(token_counts) do
									if cnt == prog_done then inferred_pos_cls = tok; break end
									if cnt == (prog_total - prog_done) then inferred_neg_cls = tok end
								end
							end
						end
						local ltitle = utf8_lower(title_txt or "")
						local is_unlock_heroes_tip = ltitle:find("разблокир", 1, true) ~= nil or ltitle:find("unlock", 1, true) ~= nil
						local is_diff5_tip = (not is_unlock_heroes_tip) and (prog_total == 31
							or ltitle:find("король кукол", 1, true) ~= nil
							or ltitle:find("короля марионеток", 1, true) ~= nil
							or ltitle:find("puppet king", 1, true) ~= nil
							or ltitle:find("каждого героя", 1, true) ~= nil
							or ltitle:find("каждым героем", 1, true) ~= nil
							or ltitle:find("every hero", 1, true) ~= nil)
						local is_relic_tip = ltitle:find("реликв", 1, true) ~= nil or ltitle:find("relic", 1, true) ~= nil
						local is_souvenir_tip = (prog_total and prog_total >= 100)
							or ltitle:find("сувенир", 1, true) ~= nil
							or ltitle:find("souvenir", 1, true) ~= nil

						for _, r in ipairs(rows) do
							local is_done = is_positive_cls(r.lcls)
							if not is_done and inferred_pos_cls then
								is_done = r.lcls:find(inferred_pos_cls, 1, true) ~= nil
							elseif not is_done and inferred_neg_cls then
								is_done = r.lcls:find(inferred_neg_cls, 1, true) == nil
							end
							if is_done then
								if r.hn ~= "" and is_diff5_tip then
									local h = r.hn:gsub("^npc_dota_hero_", "")
									if not M.diff5_heroes[h] then M.diff5_heroes[h] = true; changed = true; parsed = parsed + 1 end
								end
								if r.itn ~= "" then
									if is_souvenir_tip or r.itn:find("^item_dark_carnival_relic_") then
										local sv = r.itn:gsub("^item_dark_carnival_relic_", "")
										if sv ~= "" and not M.souvenirs[sv] then M.souvenirs[sv] = true; changed = true; parsed = parsed + 1 end
									elseif is_relic_tip or M.RELIC_ITEMS[r.itn] then
										M.RELIC_ITEMS[r.itn] = true
										if not M.relics[r.itn] then M.relics[r.itn] = true; changed = true; parsed = parsed + 1 end
									end
								end
								if r.abn ~= "" then
									local sv = r.abn:gsub("^item_dark_carnival_relic_", ""):gsub("^dark_carnival_relic_", "")
									if sv ~= "" and not M.souvenirs[sv] then M.souvenirs[sv] = true; changed = true; parsed = parsed + 1 end
								end
								if r.src and r.src ~= "" then
									local lsrc = r.src:lower()
									local sv_m = lsrc:match("dark_carnival_relic_([%w_]+)")
									if sv_m and sv_m ~= "" then
										if not M.souvenirs[sv_m] then M.souvenirs[sv_m] = true; changed = true; parsed = parsed + 1 end
									elseif is_souvenir_tip then
										local stem = lsrc:match("/([%w_]+)%.png") or lsrc:match("/([%w_]+)%.vtex")
										if stem and stem ~= "" and not stem:find("unknown", 1, true) then
											if not M.souvenirs[stem] then M.souvenirs[stem] = true; changed = true; parsed = parsed + 1 end
										end
									elseif is_relic_tip then
										local stem = lsrc:match("/([%w_]+)%.png") or lsrc:match("/([%w_]+)%.vtex")
										if stem and stem ~= "" and not stem:find("unknown", 1, true) then
											local iname = TEX_TO_RELIC[stem] or ("item_" .. stem)
											M.RELIC_ITEMS[iname] = true
											TEX_TO_RELIC[stem] = iname
											if not M.relics[iname] then M.relics[iname] = true; changed = true; parsed = parsed + 1 end
										end
									end
								end
							end
						end
					end
					captured_tips[tip_key] = true
					captured_any = true
				end
			end
		end
	end

	if changed then M.save() end
	return captured_any
end
return M
end
