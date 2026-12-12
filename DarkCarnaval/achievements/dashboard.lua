-- Panorama Dashboard/tooltip scanner for achievements (was part of DarkCarnaval/ach.lua).
return function(env, M)
	local TEX_TO_RELIC = M.TEX_TO_RELIC
	local utf8_lower = M.utf8_lower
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
local last_root_scan_t = 0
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

	-- Collect Dark Carnival achievement tooltip panels under Tooltips.
	-- The known panel id is checked first; walking the Tooltips root every 0.65 s in the
	-- menu is wasted work when no DC tooltip is open.
	local candidates = {}
	local root_children_info = force_all and {} or nil
	local bridge_found = nil
	local direct_tip = p_call(tip_root.FindChildTraverse, tip_root, "DarkCarnivalAchievementTooltip")
	if direct_tip and p_call(direct_tip.IsValid, direct_tip) then
		local cls = p_call(direct_tip.GetClassList, direct_tip) or {}
		local cls_str = type(cls) == "table" and table.concat(cls, " ") or ""
		candidates[1] = {panel = direct_tip, active = cls_str:find("TooltipVisible", 1, true) ~= nil,
			vis = p_call(direct_tip.IsVisible, direct_tip) == true}
	elseif force_all or (now - last_root_scan_t) >= 5.0 then
		last_root_scan_t = now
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
end

