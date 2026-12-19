--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

TAC.Tracker = {
	Runtime = { },
	RuntimeOrder = { },
	MaxRuntime = 64,
	MaxRuntimeBytes = 262144
}

local function SanitizePath(Path)
	if not isstring(Path) then
		return ""
	end

	Path = string.gsub(Path, "\\", "/")
	Path = string.Trim(Path, "/")

	if string.find(Path, "..", 1, true) then
		return nil
	end

	return Path
end

function TAC.Tracker.RecordRuntime(Code, Identifier)
	if not isstring(Code) or #Code == 0 then
		return
	end

	local Name = isstring(Identifier) and #Identifier > 0 and Identifier or ("dynamic_" .. tostring(#TAC.Tracker.RuntimeOrder + 1))

	Name = string.gsub(Name, "\\", "/")
	Name = string.gsub(Name, "^@+", "")

	if #Code > TAC.Tracker.MaxRuntimeBytes then
		Code = string.sub(Code, 1, TAC.Tracker.MaxRuntimeBytes)
	end

	if not TAC.Tracker.Runtime[Name] then
		table.insert(TAC.Tracker.RuntimeOrder, Name)

		while #TAC.Tracker.RuntimeOrder > TAC.Tracker.MaxRuntime do
			local Oldest = table.remove(TAC.Tracker.RuntimeOrder, 1)
			TAC.Tracker.Runtime[Oldest] = nil
		end
	end

	TAC.Tracker.Runtime[Name] = Code
end

if TAC.Detours and TAC.Detours.Whitelist and isfunction(TAC.Detours.Whitelist.Update) then
	local OriginalUpdate = TAC.Detours.Whitelist.Update

	TAC.Detours.Whitelist.Update = function(Code, Identifier)
		if isstring(Code) then
			TAC.Tracker.RecordRuntime(Code, Identifier)
		end

		return OriginalUpdate(Code, Identifier)
	end
end

local function ResolveTarget(Path, Scope)
	if Scope == "RUNTIME" or Path == "[Runtime]" or string.StartWith(Path, "[Runtime]/") then
		local Rel = string.gsub(Path, "^%[Runtime%]/?", "")
		return "RUNTIME", Rel
	end

	if Scope == "LUA" or Path == "[LUA VFS]" or string.StartWith(Path, "[LUA VFS]/") then
		local Rel = string.gsub(Path, "^%[LUA VFS%]/?", "")
		return "LUA", Rel
	end

	local Rel = string.gsub(Path, "^lua/", "")
	return "GAME", Rel
end

function TAC.Tracker.HandleList(Stage, Request)
	if not istable(Request) then
		return
	end

	local RequestID = tonumber(Request.RequestID)

	if not RequestID then
		return
	end

	local Path = SanitizePath(Request.Path or "")
	local Scope = tostring(Request.Scope or "GAME")

	if Path == nil then
		TAC.Atlas:Send("Tracker.List.Result", {
			RequestID = RequestID,
			Path = "",
			Scope = Scope,
			Folders = { },
			Files = { },
			Error = "Invalid path"
		})
		return
	end

	local Mode, RelPath = ResolveTarget(Path, Scope)
	local Folders = { }
	local Files = { }

	if Mode == "RUNTIME" then
		for _, Name in ipairs(TAC.Tracker.RuntimeOrder) do
			local Code = TAC.Tracker.Runtime[Name]

			if Code then
				table.insert(Files, {
					Name = Name,
					Size = #Code
				})
			end
		end
	elseif Mode == "LUA" then
		local Search = #RelPath > 0 and (RelPath .. "/*") or "*"
		local FoundFiles, FoundDirs = file.Find(Search, "LUA")

		if istable(FoundDirs) then
			for _, Dir in ipairs(FoundDirs) do
				table.insert(Folders, Dir)
			end
		end

		if istable(FoundFiles) then
			for _, Name in ipairs(FoundFiles) do
				local Full = #RelPath > 0 and (RelPath .. "/" .. Name) or Name

				table.insert(Files, {
					Name = Name,
					Size = file.Size(Full, "LUA") or 0
				})
			end
		end
	else
		local Search = #RelPath > 0 and ("lua/" .. RelPath .. "/*") or "lua/*"
		local FoundFiles, FoundDirs = file.Find(Search, "GAME")

		if #RelPath == 0 then
			table.insert(Folders, "[Runtime]")
			table.insert(Folders, "[LUA VFS]")
		end

		if istable(FoundDirs) then
			for _, Dir in ipairs(FoundDirs) do
				table.insert(Folders, Dir)
			end
		end

		if istable(FoundFiles) then
			for _, Name in ipairs(FoundFiles) do
				local Full = #RelPath > 0 and ("lua/" .. RelPath .. "/" .. Name) or ("lua/" .. Name)

				table.insert(Files, {
					Name = Name,
					Size = file.Size(Full, "GAME") or 0
				})
			end
		end
	end

	TAC.Atlas:Send("Tracker.List.Result", {
		RequestID = RequestID,
		Path = Path,
		Scope = Mode,
		Folders = Folders,
		Files = Files
	})
end

function TAC.Tracker.HandleFetch(Stage, Request)
	if not istable(Request) then
		return
	end

	local RequestID = tonumber(Request.RequestID)

	if not RequestID then
		return
	end

	local Path = SanitizePath(Request.Path or "")
	local Scope = tostring(Request.Scope or "GAME")
	local Offset = math.max(0, math.floor(tonumber(Request.Offset) or 0))
	local Limit = math.Clamp(tonumber(Request.Limit) or 32768, 1024, 32768)

	if Path == nil or #Path == 0 then
		TAC.Atlas:Send("Tracker.Fetch.Result", {
			RequestID = RequestID,
			Path = "",
			Scope = Scope,
			Offset = Offset,
			TotalSize = 0,
			Chunk = "",
			HasMore = 0,
			Error = "Invalid file path"
		})
		return
	end

	local Mode, RelPath = ResolveTarget(Path, Scope)
	local Content;

	if Mode == "RUNTIME" then
		Content = TAC.Tracker.Runtime[RelPath]
	elseif Mode == "LUA" then
		Content = file.Read(RelPath, "LUA")
	else
		Content = file.Read("lua/" .. RelPath, "GAME")

		if not isstring(Content) then
			Content = file.Read(RelPath, "LUA")
		end
	end

	if not isstring(Content) then
		TAC.Atlas:Send("Tracker.Fetch.Result", {
			RequestID = RequestID,
			Path = Path,
			Scope = Mode,
			Offset = Offset,
			TotalSize = 0,
			Chunk = "",
			HasMore = 0,
			Error = "Unable to read file on client"
		})
		return
	end

	local TotalSize = #Content
	local Slice = string.sub(Content, Offset + 1, Offset + Limit)
	local HasMore = (Offset + #Slice) < TotalSize

	TAC.Atlas:Send("Tracker.Fetch.Result", {
		RequestID = RequestID,
		Path = Path,
		Scope = Mode,
		Offset = Offset,
		TotalSize = TotalSize,
		Chunk = Slice,
		HasMore = HasMore and 1 or 0
	})
end

TAC.Atlas:Listen("Tracker.List", "TAC.Tracker.List", MODE_DONE, TAC.Tracker.HandleList)
TAC.Atlas:Listen("Tracker.Fetch", "TAC.Tracker.Fetch", MODE_DONE, TAC.Tracker.HandleFetch)
