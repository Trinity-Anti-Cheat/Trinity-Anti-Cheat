--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

TAC.UI.Players = { }

local function CountByPlayer(SteamID64)
	local Records = TAC.Punishment.GetForPlayer(SteamID64)
	local Ongoing = 0

	for _, Record in ipairs(Records) do
		if Record.Status == "ongoing" then
			Ongoing = Ongoing + 1
		end
	end

	local Audits = TAC.Audits.GetForPlayer(SteamID64)

	return #Records, Ongoing, #Audits
end

function TAC.UI.Players.BuildList()
	local List = { }

	for _, Target in player.Iterator() do
		if not IsValid(Target) then
			continue
		end

		local SID = Target:SteamID64() or "0"
		local Infractions, Ongoing, Audits = CountByPlayer(SID)

		table.insert(List, {
			Name = TAC.Fix(Target:Name()),
			SteamID64 = SID,
			SteamID = Target:SteamID(),
			UserGroup = Target:GetUserGroup(),
			Ping = Target:Ping(),
			IsBot = Target:IsBot() and 1 or 0,
			IsStaff = TAC.IsStaff(Target) and 1 or 0,
			Infractions = Infractions,
			Ongoing = Ongoing,
			Audits = Audits
		})
	end

	table.sort(List, function(A, B)
		if A.Ongoing ~= B.Ongoing then
			return A.Ongoing > B.Ongoing
		end

		if A.Infractions ~= B.Infractions then
			return A.Infractions > B.Infractions
		end

		return string.lower(A.Name) < string.lower(B.Name)
	end)

	return List
end

function TAC.UI.Players.BuildDetails(Target)
	local SID = Target:SteamID64() or "0"
	local OS = "Windows"

	if Target:Get("OSX") then
		OS = "OSX"
	elseif Target:Get("Linux") then
		OS = "Linux"
	end

	local Resolution = Target:Get("Resolution") or {
		ScrW = 0,
		ScrH = 0
	}

	local Weapon = Target:GetActiveWeapon()
	local WeaponClass = (IsValid(Weapon) and Weapon:GetClass()) or "none"

	local ActiveFlags = { }

	if istable(Target.TAC) then
		for Key, Value in pairs(Target.TAC) do
			if isnumber(Value) and Value > 0 and TAC.Config[Key] then
				local Max = TAC.Config[Key].Maximum or 0

				table.insert(ActiveFlags, {
					ID = tostring(Key),
					Count = Value,
					Maximum = Max
				})
			end
		end
	end

	table.sort(ActiveFlags, function(A, B)
		return A.Count > B.Count
	end)

	local Pos = Target:GetPos()
	local Ang = Target:EyeAngles()

	return {
		Name = TAC.Fix(Target:Name()),
		SteamID64 = SID,
		SteamID = Target:SteamID(),
		IP = TAC.IP(Target),
		UserGroup = Target:GetUserGroup(),
		Ping = Target:Ping(),
		Loss = Target:PacketLoss(),
		IsBot = Target:IsBot() and 1 or 0,
		IsStaff = TAC.IsStaff(Target) and 1 or 0,
		Connected = math.floor(Target:TimeConnected()),

		OS = OS,
		Sensitivity = tonumber(Target:Get("Sensitivity", 3)) or 3,
		Resolution = string.format("%ix%i", tonumber(Resolution.ScrW) or 0, tonumber(Resolution.ScrH) or 0),
		TransferSent = tonumber(Target:Get("Transfer Sent", 0)) or 0,
		TransferTotal = #mStub.Files,

		Weapon = WeaponClass,
		InVehicle = Target:InVehicle() and 1 or 0,
		WaterLevel = Target:WaterLevel(),
		Noclip = Target:GetMoveType() == MOVETYPE_NOCLIP and 1 or 0,
		Position = string.format("%.0f, %.0f, %.0f", Pos.x, Pos.y, Pos.z),
		Angles = string.format("%.1f, %.1f", Ang.p, Ang.y),

		Flags = ActiveFlags,
		Infractions = TAC.Punishment.GetForPlayer(SID),
		Audits = TAC.Audits.GetForPlayer(SID)
	}
end

function TAC.UI.Players.HandleList(Stage, Player)
	if not TAC.UI.CanUse(Player) then
		return
	end

	Atlas:Send("UI.Players.List", Player, TAC.UI.Players.BuildList())
end

function TAC.UI.Players.HandleInspect(Stage, Player, SteamID64)
	if not TAC.UI.CanUse(Player) then
		return
	end

	SteamID64 = tostring(SteamID64 or "")

	local Target;

	for _, Candidate in player.Iterator() do
		if IsValid(Candidate) and Candidate:SteamID64() == SteamID64 then
			Target = Candidate
			break
		end
	end

	if not IsValid(Target) then
		Atlas:Send("UI.Players.Details", Player, {
			Error = "Player is no longer connected",
			SteamID64 = SteamID64
		})
		return
	end

	Atlas:Send("UI.Players.Details", Player, TAC.UI.Players.BuildDetails(Target))
end

Atlas:Listen("UI.Players.List", "TAC.UI.Players.List", MODE_DONE, TAC.UI.Players.HandleList)
Atlas:Listen("UI.Players.Inspect", "TAC.UI.Players.Inspect", MODE_DONE, TAC.UI.Players.HandleInspect)
