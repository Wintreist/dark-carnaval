-- Extracted from dark_carnival.lua: module updater
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version
-- Wires the updater into the module lifecycle: first check shortly after load, then every minute
-- the module asks dc_updater to tick; dc_updater itself throttles to once an hour plus its retry.
-- The swap finishes with Engine.ReloadScriptSystem.
local updater = {}
local UPD = __require("assets.dc_updater")
local PAGES = __require("assets.dc_menu")

local TEXT = {
	en = {group = "Updates", auto = "Auto-Update", auto_tip = "Checks GitHub for a new Dark Carnival build every hour and swaps the script in place.\nInert until the update repository is published by the maintainer.", check = "Check", status = "Status"},
	ru = {group = "Обновления", auto = "Автообновление", auto_tip = "Раз в час проверяет GitHub на новую сборку Dark Carnival и подменяет файл скрипта.\nВыключено, пока автор не опубликует репозиторий обновлений.", check = "Проверить", status = "Статус"},
}

local language_setting = Menu.Find("SettingsHidden", "", "", "", "Main", "Language")
local language_name = language_setting and language_setting:List()[language_setting:Get() + 1]
local language_code = language_name and language_name:match("%a+")
local S = TEXT[language_code] or TEXT.en

local function group(name, title)
	local g = PAGES.group(PAGES.shop, name)
	g:ForceLocalization(title)
	return g
end

local upd_group = group("Updates", S.group)
local ui = {}
ui.auto = upd_group:Find("Auto-Update") or upd_group:Switch("Auto-Update", true, "\u{f033}")
ui.auto:ForceLocalization(S.auto)
ui.auto:ToolTip(S.auto_tip)
ui.status = upd_group:Find("Status") or upd_group:Label(S.status)
pcall(function() ui.status:ForceLocalization(S.status) end)
ui.button = upd_group:Find("Check") or upd_group:Button("Check", function() end)
ui.button:SetCallback(function() UPD.act(UPD.action()) end)
ui.button:Icon("\u{e064}")
ui.button:ForceLocalization(S.check)
UPD.ui = ui
UPD.render()

function updater.OnUpdate()
	UPD.tick()
end

-- OnUpdate stops on the main menu / while paused, but the updater must also work there:
function updater.OnUpdateEx()
	UPD.tick()
end

return updater
end
