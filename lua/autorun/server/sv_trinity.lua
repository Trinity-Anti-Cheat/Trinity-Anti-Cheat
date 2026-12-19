--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

local function Header()
	MsgN("")
	MsgN("--[[ ~~~~~~~~~~~~~~~~~~ ]]--")
	MsgN("--[[ Trinity Anti-Cheat ]]--")
	MsgN("--[[ ~~~~~~~~~~~~~~~~~~ ]]--")
	MsgN("")
end

--- Initialize ---

Header()

TAC = { }

--- Base ---

MsgN("  Loading stub systems")
include("tac/stubs/punishment_stubs.lua")
include("tac/stubs/module_stubs.lua")

MsgN("  Loading API")
include("tac/api.lua")

MsgN("  Loading base")
include("tac/base.lua")

--- Config ---

TAC.Version = "0.3.4"
TAC.Edition = "Release"

MsgN("  Loading config")
include("tac/config/server.lua")
include("tac/config/manager.lua")
TAC.ConfigManager.Load()

--- Clientside ---

MsgN("  Creating clientside")
AddCSLuaFile("includes/extensions/player_auth.lua")
AddCSLuaFile("includes/extensions/coroutine.lua")
AddCSLuaFile("includes/modules/concommand.lua")
AddCSLuaFile("includes/modules/team.lua")
AddCSLuaFile("includes/util/sql.lua")
AddCSLuaFile("tac/pre-client.lua")
AddCSLuaFile("tac/client.lua")

--- External Libraries ---

MsgN("  Creating Print instance")
AddCSLuaFile("external/sh_print.lua")

MsgN("  Creating SFS instance")
include("external/sh_sfs.lua")
AddCSLuaFile("external/sh_sfs.lua")

MsgN("  Creating Atlas instance")
include("external/atlas/sv_atlas.lua")
AddCSLuaFile("external/atlas/cl_atlas.lua")

MsgN("  Creating pLib instance")
include("external/sv_plib.lua")

MsgN("  Creating gXML instance")
include("external/sv_gxml.lua")

--- Lists ---

MsgN("  Caching lists")

for k, List in ipairs(file.Find("tac/lists/*.lua", "LUA")) do 
	if List:StartWith("sv_") then
		continue
	end
	
	AddCSLuaFile("tac/lists/" .. List)
end

--- Plugins ---

MsgN("  Loading plugins")

TAC.Plugins = 0

local function LoadPlugins(Root)
    Root = Root or "tac/modules"

    local Stack = { }
    table.insert(Stack, Root)

    while #Stack > 0 do
        local Directory = table.remove(Stack)
        local Files, Directories = file.Find(Directory .. "/*", "LUA")

        for k, Sub in ipairs(Directories) do
            table.insert(Stack, Directory .. "/" .. Sub)
        end

        if Root == Directory then
            continue
        end

        local Formatted = Directory .. "/init.lua"

        if file.Exists(Formatted, "LUA") then
		    TAC.Plugins = TAC.Plugins + 1
			
            local Clientside, Absolute = include(Formatted)

            if not Clientside then
                continue
            end

            for k, Sub in ipairs(Clientside) do
                local Path = Absolute and Sub or Directory .. "/" .. Sub
                mStub.Register(Path)
            end
        end
    end
end

LoadPlugins()

TAC.ConfigManager.Initialize()

--- End ---

MsgN("")

MsgN(string.format(
	"  Loaded [%i] Plugins!",
	TAC.Plugins,
	TAC.Lists
))

MsgN(string.format(
	"  Version %s [%s] Done!",
	TAC.Version,
	TAC.Edition
))

MsgN("\n  Open Source Software\n  github.com/Trinity-Anti-Cheat/Trinity-Anti-Cheat")

Header()

--- Dedicated Server ---

if not game.IsDedicated() then
	TAC.Print(
		PRINT_WARN,
		"Info",
		"Loopback / LAN server detected, anti-cheat cannot run at full capacity."
	)
end

--- Singleplayer ---

if game.SinglePlayer() then
	TAC.Print(
		PRINT_WARN,
		"Info",
		"Singleplayer server detected, anti-cheat WILL false flag!"
	)
end