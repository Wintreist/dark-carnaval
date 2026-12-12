-- Achievement tracker state + persistent cache (was DarkCarnaval/ach.lua).
-- Other achievement modules attach their methods to the table this factory returns.
return function(env)
	local __require = env.require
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
	M.TEX_TO_RELIC = TEX_TO_RELIC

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
	M.tbl_count = tbl_count

	function M.counts()
		return tbl_count(M.souvenirs), tbl_count(M.relics), tbl_count(M.diff5_heroes), tbl_count(M.pending_souvenirs)
	end

	function M.souvenir_mode() return M.mode_souvenirs == true end
	function M.relic_mode() return M.mode_relics == true end
	function M.diff5_mode() return M.mode_diff5 == true end

	return M
end
