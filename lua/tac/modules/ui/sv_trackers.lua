--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

TAC.UI.Trackers = {
	NextID = 1,
	Pending = { }
}

local function FindBySID64(SteamID64)
	SteamID64 = tostring(SteamID64 or "")

	for _, Candidate in player.Iterator() do
		if IsValid(Candidate) and Candidate:SteamID64() == SteamID64 then
			return Candidate
		end
	end

	return nil
end

local function PrunePending()
	local Now = CurTime()

	for ID, Entry in pairs(TAC.UI.Trackers.Pending) do
		if Now - Entry.Created > 30 then
			TAC.UI.Trackers.Pending[ID] = nil
		end
	end
end

function TAC.UI.Trackers.HandleList(Stage, Admin, Request)
	if not TAC.UI.CanUse(Admin) or not istable(Request) then
		return
	end

	if TAC.Config.Tracker and TAC.Config.Tracker.Enabled == false then
		Atlas:Send("UI.Tracker.List.Result", Admin, {
			Error = "Lua file tracker is disabled in server configuration"
		})
		return
	end

	local Target = FindBySID64(Request.TargetSID)

	if not IsValid(Target) or Target:IsBot() then
		Atlas:Send("UI.Tracker.List.Result", Admin, {
			Error = "Target player is unavailable or is a bot",
			Path = tostring(Request.Path or "")
		})
		return
	end

	PrunePending()

	local RequestID = TAC.UI.Trackers.NextID
	TAC.UI.Trackers.NextID = RequestID + 1

	TAC.UI.Trackers.Pending[RequestID] = {
		Admin = Admin,
		Target = Target,
		Created = CurTime(),
		Kind = "list"
	}

	Atlas:Send("Tracker.List", Target, {
		RequestID = RequestID,
		Path = tostring(Request.Path or ""),
		Scope = tostring(Request.Scope or "GAME")
	})
end

function TAC.UI.Trackers.HandleListResult(Stage, Sender, Response)
	if not istable(Response) then
		return
	end

	local RequestID = tonumber(Response.RequestID)

	if not RequestID then
		return
	end

	local Pending = TAC.UI.Trackers.Pending[RequestID]

	if not Pending or Pending.Kind ~= "list" or Pending.Target ~= Sender then
		return
	end

	TAC.UI.Trackers.Pending[RequestID] = nil

	if not IsValid(Pending.Admin) or not TAC.UI.CanUse(Pending.Admin) then
		return
	end

	Atlas:Send("UI.Tracker.List.Result", Pending.Admin, {
		TargetSID = Sender:SteamID64(),
		Path = tostring(Response.Path or ""),
		Scope = tostring(Response.Scope or "GAME"),
		Folders = istable(Response.Folders) and Response.Folders or { },
		Files = istable(Response.Files) and Response.Files or { },
		Error = Response.Error
	})
end

function TAC.UI.Trackers.HandleFetch(Stage, Admin, Request)
	if not TAC.UI.CanUse(Admin) or not istable(Request) then
		return
	end

	if TAC.Config.Tracker and TAC.Config.Tracker.Enabled == false then
		Atlas:Send("UI.Tracker.Fetch.Result", Admin, {
			Error = "Lua file tracker is disabled in server configuration"
		})
		return
	end

	local Target = FindBySID64(Request.TargetSID)

	if not IsValid(Target) or Target:IsBot() then
		Atlas:Send("UI.Tracker.Fetch.Result", Admin, {
			Error = "Target player is unavailable or is a bot",
			Path = tostring(Request.Path or "")
		})
		return
	end

	PrunePending()

	local MaxChunk = (TAC.Config.Tracker and tonumber(TAC.Config.Tracker.MaxChunkSize)) or 32768
	local Limit = math.Clamp(tonumber(Request.Limit) or MaxChunk, 1024, MaxChunk)
	local Offset = math.max(0, math.floor(tonumber(Request.Offset) or 0))

	local RequestID = TAC.UI.Trackers.NextID
	TAC.UI.Trackers.NextID = RequestID + 1

	TAC.UI.Trackers.Pending[RequestID] = {
		Admin = Admin,
		Target = Target,
		Created = CurTime(),
		Kind = "fetch"
	}

	Atlas:Send("Tracker.Fetch", Target, {
		RequestID = RequestID,
		Path = tostring(Request.Path or ""),
		Scope = tostring(Request.Scope or "GAME"),
		Offset = Offset,
		Limit = Limit
	})
end

function TAC.UI.Trackers.HandleFetchResult(Stage, Sender, Response)
	if not istable(Response) then
		return
	end

	local RequestID = tonumber(Response.RequestID)

	if not RequestID then
		return
	end

	local Pending = TAC.UI.Trackers.Pending[RequestID]

	if not Pending or Pending.Kind ~= "fetch" or Pending.Target ~= Sender then
		return
	end

	TAC.UI.Trackers.Pending[RequestID] = nil

	if not IsValid(Pending.Admin) or not TAC.UI.CanUse(Pending.Admin) then
		return
	end

	Atlas:Send("UI.Tracker.Fetch.Result", Pending.Admin, {
		TargetSID = Sender:SteamID64(),
		Path = tostring(Response.Path or ""),
		Scope = tostring(Response.Scope or "LUA"),
		Offset = tonumber(Response.Offset) or 0,
		TotalSize = tonumber(Response.TotalSize) or 0,
		Chunk = tostring(Response.Chunk or ""),
		HasMore = tonumber(Response.HasMore) == 1 and 1 or 0,
		Error = Response.Error
	})
end

Atlas:Listen("UI.Tracker.List", "TAC.UI.Trackers.List", MODE_DONE, TAC.UI.Trackers.HandleList)
Atlas:Listen("Tracker.List.Result", "TAC.UI.Trackers.ListResult", MODE_DONE, TAC.UI.Trackers.HandleListResult)

Atlas:Listen("UI.Tracker.Fetch", "TAC.UI.Trackers.Fetch", MODE_DONE, TAC.UI.Trackers.HandleFetch)
Atlas:Listen("Tracker.Fetch.Result", "TAC.UI.Trackers.FetchResult", MODE_DONE, TAC.UI.Trackers.HandleFetchResult)
