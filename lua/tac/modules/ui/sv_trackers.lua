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

	local SafeFolders = { }

	if istable(Response.Folders) then
		for i = 1, math.min(#Response.Folders, 512) do
			if isstring(Response.Folders[i]) then
				table.insert(SafeFolders, string.sub(Response.Folders[i], 1, 256))
			end
		end
	end

	local SafeFiles = { }

	if istable(Response.Files) then
		for i = 1, math.min(#Response.Files, 1024) do
			local Entry = Response.Files[i]

			if istable(Entry) and isstring(Entry.Name) then
				table.insert(SafeFiles, {
					Name = string.sub(Entry.Name, 1, 256),
					Size = math.max(0, math.floor(tonumber(Entry.Size) or 0))
				})
			end
		end
	end

	Atlas:Send("UI.Tracker.List.Result", Pending.Admin, {
		TargetSID = Sender:SteamID64(),
		Path = string.sub(tostring(Response.Path or ""), 1, 512),
		Scope = string.sub(tostring(Response.Scope or "GAME"), 1, 16),
		Folders = SafeFolders,
		Files = SafeFiles,
		Error = isstring(Response.Error) and string.sub(Response.Error, 1, 256) or nil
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

	local MaxChunk = (TAC.Config.Tracker and tonumber(TAC.Config.Tracker.MaxChunkSize)) or 32768
	local Chunk = tostring(Response.Chunk or "")

	if #Chunk > MaxChunk then
		Chunk = string.sub(Chunk, 1, MaxChunk)
	end

	Atlas:Send("UI.Tracker.Fetch.Result", Pending.Admin, {
		TargetSID = Sender:SteamID64(),
		Path = string.sub(tostring(Response.Path or ""), 1, 512),
		Scope = string.sub(tostring(Response.Scope or "LUA"), 1, 16),
		Offset = math.max(0, math.floor(tonumber(Response.Offset) or 0)),
		TotalSize = math.max(0, math.floor(tonumber(Response.TotalSize) or 0)),
		Chunk = Chunk,
		HasMore = tonumber(Response.HasMore) == 1 and 1 or 0,
		Error = isstring(Response.Error) and string.sub(Response.Error, 1, 256) or nil
	})
end

Atlas:Listen("UI.Tracker.List", "TAC.UI.Trackers.List", MODE_DONE, TAC.UI.Trackers.HandleList)
Atlas:Listen("Tracker.List.Result", "TAC.UI.Trackers.ListResult", MODE_DONE, TAC.UI.Trackers.HandleListResult)

Atlas:Listen("UI.Tracker.Fetch", "TAC.UI.Trackers.Fetch", MODE_DONE, TAC.UI.Trackers.HandleFetch)
Atlas:Listen("Tracker.Fetch.Result", "TAC.UI.Trackers.FetchResult", MODE_DONE, TAC.UI.Trackers.HandleFetchResult)
