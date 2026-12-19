--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

TAC.UI.AdminFiles = {
	["tac/modules/ui/cl_theme.lua"] = true,
	["tac/modules/ui/cl_ui.lua"] = true,
	["tac/modules/ui/cl_tab_players.lua"] = true,
	["tac/modules/ui/cl_tab_infractions.lua"] = true,
	["tac/modules/ui/cl_tab_trackers.lua"] = true,
	["tac/modules/ui/cl_tab_configurations.lua"] = true,
	["tac/modules/ui/cl_tab_local.lua"] = true
}

function TAC.UI.CanUse(Player)
	if not IsValid(Player) or not Player:IsPlayer() then
		return false
	end

	if TAC.Config.UI and TAC.Config.UI.Enabled == false then
		return false
	end

	return TAC.IsStaff(Player)
end

function TAC.UI.CanEditConfig(Player)
	if not TAC.UI.CanUse(Player) then
		return false
	end

	if TAC.Config.UI and TAC.Config.UI.RequireSuperAdminForConfig then
		return Player:IsSuperAdmin()
	end

	return true
end

TAC.UI.OpenAdmins = TAC.UI.OpenAdmins or { }

function TAC.UI.BroadcastAdmins(Port, ...)
	for Player, IsOpen in pairs(TAC.UI.OpenAdmins) do
		if not IsValid(Player) then
			TAC.UI.OpenAdmins[Player] = nil
			continue
		end

		if IsOpen and not Player:IsBot() and TAC.UI.CanUse(Player) then
			Atlas:Send(Port, Player, ...)
		end
	end
end

function TAC.UI.HandleState(Stage, Player, IsOpen)
	if not TAC.UI.CanUse(Player) then
		return
	end

	if tonumber(IsOpen) == 1 then
		TAC.UI.OpenAdmins[Player] = true
	else
		TAC.UI.OpenAdmins[Player] = nil
	end
end

function TAC.UI.OnDisconnect(Player)
	TAC.UI.OpenAdmins[Player] = nil
end

function TAC.UI.FilterTransfer(Player, File)
	if TAC.UI.AdminFiles[File] and not TAC.UI.CanUse(Player) then
		return true
	end
end

Atlas:Listen("UI.State", "TAC.UI.State", MODE_DONE, TAC.UI.HandleState)

hook.Add("TAC.Transfer", "TAC.UI.FilterTransfer", TAC.UI.FilterTransfer)
hook.Add("PlayerDisconnected", "TAC.UI.OnDisconnect", TAC.UI.OnDisconnect)
