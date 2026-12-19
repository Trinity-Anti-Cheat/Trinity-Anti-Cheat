TAC.Audits = {
	History = { },
	MaxPerPlayer = 100
}

function TAC.Audits.GetForPlayer(SteamID64)
	return TAC.Audits.History[tostring(SteamID64 or "")] or { }
end

function TAC.Audits.Dispatch(Player, Message)
    TAC.Tell(
		Message,
		ALERT_STAFF,
		NOTIFY_CLEANUP,
		TAC.Config.Alerts.Sounds.Notify,
		Player
	)
end

function TAC.Audits.Log(Player, Message)
    TAC.API.Log(
		Player,
		"AUDIT", 
		Message,
		true
	)

    TAC.Print(
		PRINT_INFO,
		"Audit",
		Message
	)
end

function TAC.Audits.Receive(Stage, Player, Message, Source)
	if not TAC.Config.Audits.Enabled then
		return
	end

	local Timeout = TAC.Config.Audits.Timeout

	if Timeout ~= -1 then
		local Time = CurTime()
		
		local Last = Player:Get("Last Audit", 0) + Timeout

		if Last > Time then
			return
		end
		
		Player:Set("Last Audit", Time)
	end

	local CleanMessage = TAC.Fix(Message)
	local CleanSource = TAC.Fix(Source)
	local SID = Player:SteamID64()

	local Entry = {
		Message = CleanMessage,
		Source = CleanSource,
		Timestamp = os.time()
	}

	TAC.Audits.History[SID] = TAC.Audits.History[SID] or { }
	table.insert(TAC.Audits.History[SID], 1, Entry)

	while #TAC.Audits.History[SID] > TAC.Audits.MaxPerPlayer do
		table.remove(TAC.Audits.History[SID])
	end

    local Formatted = string.format(
        "%s [%s] Raised audit: %s [%s]",
        TAC.Fix(Player:Name()),
        SID,
        CleanMessage,
        CleanSource
    )

    TAC.Audits.Log(Player, Formatted)
    TAC.Audits.Dispatch(Player, Formatted)

	hook.Run("TAC.AuditRecorded", Player, Entry)
end

Atlas:Listen("Audit", "TAC.Audits.Receive", MODE_DONE, TAC.Audits.Receive)