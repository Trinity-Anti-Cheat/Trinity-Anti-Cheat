--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

TAC.UI.Infractions = { }

function TAC.UI.Infractions.HandleList(Stage, Player)
	if not TAC.UI.CanUse(Player) then
		return
	end

	Atlas:Send("UI.Infractions.List", Player, TAC.Punishment.GetAll())
end

function TAC.UI.Infractions.HandleCancel(Stage, Player, TokenID)
	if not TAC.UI.CanUse(Player) then
		return
	end

	local Ok, Result = TAC.Punishment.Cancel(TokenID, Player)

	Atlas:Send("UI.Infractions.Action", Player, {
		Ok = Ok and 1 or 0,
		TokenID = tonumber(TokenID) or 0,
		Message = Ok and "Infraction cancelled" or tostring(Result or "Failed to cancel infraction")
	})

	if Ok then
		TAC.UI.BroadcastAdmins("UI.Infractions.List", TAC.Punishment.GetAll())
	end
end

function TAC.UI.Infractions.OnUpdated()
	if next(TAC.UI.OpenAdmins) == nil then
		return
	end

	if timer.Exists("TAC.UI.Infractions.Ping") then
		return
	end

	timer.Create("TAC.UI.Infractions.Ping", 2, 1, function()
		TAC.UI.BroadcastAdmins("UI.Infractions.Update", 1)
	end)
end

Atlas:Listen("UI.Infractions.List", "TAC.UI.Infractions.List", MODE_DONE, TAC.UI.Infractions.HandleList)
Atlas:Listen("UI.Infractions.Cancel", "TAC.UI.Infractions.Cancel", MODE_DONE, TAC.UI.Infractions.HandleCancel)

hook.Add("TAC.InfractionUpdated", "TAC.UI.Infractions.OnUpdated", TAC.UI.Infractions.OnUpdated)
