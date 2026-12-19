--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

TAC.Punishment.Registry = {
	NextID = 1,
	Ongoing = { },
	Completed = { },
	Previous = { },
	MaxHistory = 250,
	File = "trinity/infractions.json"
}

local function BuildRecord(Token, Status)
	local Player = Token.Player
	local ValidPlayer = IsValid(Player) and Player:IsPlayer()

	local Record = {
		TokenID = Token.TokenID or TAC.Punishment.Registry.NextID,
		Status = Status or "completed",

		ID = tostring(Token.ID or "Unknown"),
		Name = tostring(Token.Name or Token.ID or "Unknown"),
		Category = tostring(Token.Category or "None"),
		Description = tostring(Token.Description or ""),
		Info = tostring(Token.Info or ""),
		Reason = tostring(Token.Reason or Token.Info or ""),

		Method = tonumber(Token.Method) or PUNISHMENT_LOG,
		Backend = tostring(Token.Backend or "Default"),
		Time = tonumber(Token.Time) or 0,

		FlagsCount = tonumber(Token.FlagsCount) or 0,
		Maximum = tonumber(Token.Maximum) or 0,

		PlayerName = ValidPlayer and TAC.Fix(Player:Name()) or tostring(Token.PlayerName or "Offline"),
		SteamID64 = tostring(Token.SID or (ValidPlayer and Player:SteamID64()) or "0"),
		SteamID = ValidPlayer and Player:SteamID() or tostring(Token.SteamID or "UNKNOWN"),
		IP = ValidPlayer and TAC.IP(Player) or tostring(Token.IP or "unknown"),

		Timestamp = Token.Timestamp or os.time(),
		DelayTotal = tonumber(Token.Timer) or 0,
		ExpiresAt = Token.ExpiresAt or 0,
		TimerID = Token.TimerID or "",
		CancelledBy = Token.CancelledBy or ""
	}

	if not Token.TokenID then
		Token.TokenID = Record.TokenID
		TAC.Punishment.Registry.NextID = TAC.Punishment.Registry.NextID + 1
	end

	Token.PlayerName = Record.PlayerName
	Token.SteamID = Record.SteamID
	Token.IP = Record.IP
	Token.Timestamp = Record.Timestamp

	return Record
end

local function SerializeRecord(Record)
	local Copy = {
		TokenID = Record.TokenID,
		Status = Record.Status,
		ID = Record.ID,
		Name = Record.Name,
		Category = Record.Category,
		Description = Record.Description,
		Info = Record.Info,
		Reason = Record.Reason,
		Method = Record.Method,
		Backend = Record.Backend,
		Time = Record.Time,
		FlagsCount = Record.FlagsCount,
		Maximum = Record.Maximum,
		PlayerName = Record.PlayerName,
		SteamID64 = Record.SteamID64,
		SteamID = Record.SteamID,
		IP = Record.IP,
		Timestamp = Record.Timestamp,
		DelayTotal = Record.DelayTotal,
		Remaining = 0,
		CancelledBy = Record.CancelledBy or ""
	}

	if Record.Status == "ongoing" and Record.ExpiresAt and Record.ExpiresAt > 0 then
		Copy.Remaining = math.max(0, math.Round(Record.ExpiresAt - CurTime(), 1))
	end

	return Copy
end

local function WriteHistoryNow()
	local Registry = TAC.Punishment.Registry
	local Persist = { }

	for _, Record in ipairs(Registry.Completed) do
		table.insert(Persist, SerializeRecord(Record))
	end

	for _, Record in ipairs(Registry.Previous) do
		if #Persist >= Registry.MaxHistory then
			break
		end

		table.insert(Persist, SerializeRecord(Record))
	end

	file.CreateDir(string.GetPathFromFilename(Registry.File))
	file.Write(Registry.File, util.TableToJSON(Persist, false) or "[]")
end

function TAC.Punishment.SaveHistory()
	timer.Create("TAC.Punishment.SaveHistory", 5, 1, WriteHistoryNow)
end

function TAC.Punishment.LoadHistory()
	local Registry = TAC.Punishment.Registry

	if not file.Exists(Registry.File, "DATA") then
		return
	end

	local Raw = file.Read(Registry.File, "DATA")

	if not Raw or #Raw == 0 then
		return
	end

	local Parsed = util.JSONToTable(Raw)

	if not istable(Parsed) then
		return
	end

	local Highest = 0

	for _, Entry in ipairs(Parsed) do
		if istable(Entry) then
			if Entry.Status == "completed" or Entry.Status == "ongoing" then
				Entry.Status = "previous"
			end

			table.insert(Registry.Previous, Entry)

			local ID = tonumber(Entry.TokenID) or 0

			if ID > Highest then
				Highest = ID
			end
		end
	end

	Registry.NextID = Highest + 1
end

function TAC.Punishment.TrackOngoing(Token)
	if not Token then
		return
	end

	local TimerID = TAC.Punishment.ID(Token.SID)

	Token.TimerID = TimerID
	Token.ExpiresAt = CurTime() + (tonumber(Token.Timer) or 0)

	local Record = BuildRecord(Token, "ongoing")

	TAC.Punishment.Registry.Ongoing[Record.TokenID] = Record

	hook.Run("TAC.InfractionUpdated", SerializeRecord(Record))

	return Record
end

function TAC.Punishment.TrackCompleted(Token)
	if not Token then
		return
	end

	local Registry = TAC.Punishment.Registry

	if Token.TokenID and Registry.Ongoing[Token.TokenID] then
		Registry.Ongoing[Token.TokenID] = nil
	end

	local Record = BuildRecord(Token, "completed")

	table.insert(Registry.Completed, 1, Record)

	if #Registry.Completed > Registry.MaxHistory then
		local Overflow = table.remove(Registry.Completed)
		Overflow.Status = "previous"
		table.insert(Registry.Previous, 1, Overflow)
	end

	TAC.Punishment.SaveHistory()

	hook.Run("TAC.InfractionUpdated", SerializeRecord(Record))

	return Record
end

function TAC.Punishment.TrackFlag(Token)
	if not Token then
		return
	end

	local Registry = TAC.Punishment.Registry
	local Record = BuildRecord(Token, "previous")

	Record.Reason = string.format(
		"Flagged [%i/%i]: %s",
		Record.FlagsCount,
		Record.Maximum,
		Record.Info
	)

	table.insert(Registry.Previous, 1, Record)

	while #Registry.Previous > Registry.MaxHistory do
		table.remove(Registry.Previous)
	end

	TAC.Punishment.SaveHistory()

	hook.Run("TAC.InfractionUpdated", SerializeRecord(Record))

	return Record
end

function TAC.Punishment.Cancel(TokenID, Admin)
	TokenID = tonumber(TokenID)

	if not TokenID then
		return false, "Invalid token ID"
	end

	local Registry = TAC.Punishment.Registry
	local Record = Registry.Ongoing[TokenID]

	if not Record then
		return false, "Ongoing infraction not found"
	end

	if Record.TimerID and #Record.TimerID > 0 and timer.Exists(Record.TimerID) then
		timer.Remove(Record.TimerID)
	end

	Registry.Ongoing[TokenID] = nil

	local AdminLabel = "Console"

	if IsValid(Admin) and Admin:IsPlayer() then
		AdminLabel = string.format("%s (%s)", TAC.Fix(Admin:Name()), Admin:SteamID64())
	end

	Record.Status = "cancelled"
	Record.CancelledBy = AdminLabel
	Record.ExpiresAt = 0

	table.insert(Registry.Previous, 1, Record)

	while #Registry.Previous > Registry.MaxHistory do
		table.remove(Registry.Previous)
	end

	TAC.Punishment.SaveHistory()

	local Message = string.format(
		"Infraction #%i (%s) for %s [%s] was cancelled by %s",
		Record.TokenID,
		Record.ID,
		Record.PlayerName,
		Record.SteamID64,
		AdminLabel
	)

	TAC.Print(
		PRINT_INFO,
		"Punishment",
		Message
	)

	TAC.Tell(
		Message,
		ALERT_STAFF,
		NOTIFY_UNDO,
		TAC.Config.Alerts.Sounds.Notify
	)

	hook.Run("TAC.InfractionUpdated", SerializeRecord(Record))

	return true, Record
end

function TAC.Punishment.GetAll()
	local Registry = TAC.Punishment.Registry
	local Ongoing = { }
	local Completed = { }
	local Previous = { }

	for _, Record in pairs(Registry.Ongoing) do
		table.insert(Ongoing, SerializeRecord(Record))
	end

	table.sort(Ongoing, function(A, B)
		return (A.Timestamp or 0) > (B.Timestamp or 0)
	end)

	for _, Record in ipairs(Registry.Completed) do
		table.insert(Completed, SerializeRecord(Record))
	end

	for _, Record in ipairs(Registry.Previous) do
		table.insert(Previous, SerializeRecord(Record))
	end

	return {
		Ongoing = Ongoing,
		Completed = Completed,
		Previous = Previous
	}
end

function TAC.Punishment.GetForPlayer(SteamID64)
	SteamID64 = tostring(SteamID64 or "")

	local Registry = TAC.Punishment.Registry
	local Results = { }

	for _, Record in pairs(Registry.Ongoing) do
		if Record.SteamID64 == SteamID64 then
			table.insert(Results, SerializeRecord(Record))
		end
	end

	for _, Record in ipairs(Registry.Completed) do
		if Record.SteamID64 == SteamID64 then
			table.insert(Results, SerializeRecord(Record))
		end
	end

	for _, Record in ipairs(Registry.Previous) do
		if Record.SteamID64 == SteamID64 then
			table.insert(Results, SerializeRecord(Record))
		end
	end

	table.sort(Results, function(A, B)
		return (A.Timestamp or 0) > (B.Timestamp or 0)
	end)

	return Results
end

TAC.Punishment.LoadHistory()
