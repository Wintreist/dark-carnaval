-- Extracted from dark_carnival.lua: module selfplay
return function(env)
	local __require = env.require
	local __reset_pchan = env.reset_pchan
	local __hero_channel_like = env.hero_channel_like
	local DC_VERSION = env.version
-- Act 2 self-play: plays the run on its own. Fights with the shared fight module (dc_fight), levels
-- spells, works the airlock list (event NPCs, door prize, shop, chest, plates) and heads backstage
-- when told to. NPC choices come from the Build Helper (dc_build publishes its pick).
--
-- The implementation is split into DarkCarnaval/modules/selfplay/*.lua. Every sub-module receives
-- the same `DCSP` table, which carries the shared state and the callbacks exchanged between them.
local selfplay = {}

local fight = __require("assets.fight")
local net = __require("assets.net")
local HERO_PLAN = __require("assets.hero_plan")
local STATS = __require("assets.stats_data")
local PAGES = __require("assets.menu")
local shared = __require("assets.shared")
local ACH = __require("assets.ach")
local TEAM = __require("assets.team")

local GS = (Enum and Enum.GameState) or {}
local STATE_POST_GAME = GS.DOTA_GAMERULES_STATE_POST_GAME or 6
local STATE_DISCONNECT = GS.DOTA_GAMERULES_STATE_DISCONNECT or 7

local DCSP = {
	env = env,
	__require = __require,
	__reset_pchan = __reset_pchan,
	__hero_channel_like = __hero_channel_like,
	DC_VERSION = DC_VERSION,
	selfplay = selfplay,
	fight = fight,
	net = net,
	HERO_PLAN = HERO_PLAN,
	STATS = STATS,
	PAGES = PAGES,
	shared = shared,
	ACH = ACH,
	team = TEAM,
	STATE_POST_GAME = STATE_POST_GAME,
	STATE_DISCONNECT = STATE_DISCONNECT,
	-- Populated by the objectives/world modules. Created here so every module sees the same table.
	plates = {},
}

local function load(name)
	return require("DarkCarnaval.modules.selfplay." .. name)(env, DCSP)
end

local ui_mod = require("DarkCarnaval.modules.selfplay.ui")(env, shared, PAGES)
DCSP.S, DCSP.ui, DCSP.font = ui_mod.S, ui_mod.ui, ui_mod.font

load("state")
load("dodger")
load("orders")
load("hud")
load("world")
load("combat")
load("objectives")
load("sideshows")
load("brain")

return selfplay
end
