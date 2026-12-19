--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

TAC.UI = { }

include("sv_ui.lua")
include("sv_players.lua")
include("sv_infractions.lua")
include("sv_trackers.lua")
include("sv_config.lua")

return {
	"cl_tracker.lua",
	"cl_theme.lua",
	"cl_ui.lua",
	"cl_tab_players.lua",
	"cl_tab_infractions.lua",
	"cl_tab_trackers.lua",
	"cl_tab_configurations.lua",
	"cl_tab_local.lua"
}
