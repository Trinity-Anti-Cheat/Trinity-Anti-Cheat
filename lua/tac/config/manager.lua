--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

TAC.ConfigManager = {
	Defaults = {
		server = { },
		client = { }
	},

	Overrides = {
		server = { },
		client = { }
	},

	Files = {
		server = "trinity/config_server.json",
		client = "trinity/config_client.json"
	},

	MapKeys = {
		Roles = true,
		IDs = true,
		IPs = true,
		SWEPs = true,
		Whitelisted = true,
		Packages = true,
		Commands = true,
		Ignore = true
	},

	Initialized = false
}

local function DeepCopyData(Source, Visited)
	Visited = Visited or { }

	if not istable(Source) then
		if isfunction(Source) then
			return nil
		end

		return Source
	end

	if Visited[Source] then
		return nil
	end

	Visited[Source] = true

	local Output = { }

	for Key, Value in pairs(Source) do
		if isfunction(Value) then
			continue
		end

		if istable(Value) then
			local Copied = DeepCopyData(Value, Visited)

			if Copied then
				Output[Key] = Copied
			end
		else
			Output[Key] = Value
		end
	end

	return Output
end

local function MergeInPlace(Target, Source)
	if not istable(Target) or not istable(Source) then
		return
	end

	for Key, Value in pairs(Source) do
		if isfunction(Target[Key]) then
			continue
		end

		if istable(Value) and istable(Target[Key]) then
			MergeInPlace(Target[Key], Value)
		elseif not isfunction(Value) then
			Target[Key] = Value
		end
	end
end

local function SetNested(Root, Path, Value)
	local Current = Root

	for i = 1, #Path - 1 do
		local Key = Path[i]

		if not istable(Current[Key]) then
			Current[Key] = { }
		end

		Current = Current[Key]
	end

	Current[Path[#Path]] = Value
end

local function GetNested(Root, Path)
	local Current = Root

	for i = 1, #Path do
		if not istable(Current) then
			return nil
		end

		Current = Current[Path[i]]
	end

	return Current
end

local function DeleteNested(Root, Path)
	if #Path == 0 then
		return
	end

	local Current = Root

	for i = 1, #Path - 1 do
		if not istable(Current) then
			return
		end

		Current = Current[Path[i]]
	end

	if istable(Current) then
		Current[Path[#Path]] = nil
	end
end

function TAC.ConfigManager.GetRoot(Scope)
	if Scope == "client" then
		return TAC.ClientConfig
	end

	return TAC.Config
end

function TAC.ConfigManager.Load()
	TAC.ClientConfig = include("tac/config/client.lua")

	if not TAC.Config.Tracker then
		TAC.Config.Tracker = {
			Enabled = true,
			MaxChunkSize = 32768
		}
	end

	if not TAC.Config.UI then
		TAC.Config.UI = {
			Enabled = true,
			RequireSuperAdminForConfig = false
		}
	end
end

function TAC.ConfigManager.ReadOverrides(Scope)
	local Path = TAC.ConfigManager.Files[Scope]

	if not Path or not file.Exists(Path, "DATA") then
		return { }
	end

	local Raw = file.Read(Path, "DATA")

	if not Raw or #Raw == 0 then
		return { }
	end

	local Parsed = util.JSONToTable(Raw)

	if not istable(Parsed) then
		return { }
	end

	return Parsed
end

function TAC.ConfigManager.SaveOverrides(Scope)
	local Path = TAC.ConfigManager.Files[Scope]

	if not Path then
		return false
	end

	file.CreateDir(string.GetPathFromFilename(Path))

	local Encoded = util.TableToJSON(TAC.ConfigManager.Overrides[Scope], true)

	if not Encoded then
		return false
	end

	file.Write(Path, Encoded)

	return true
end

function TAC.ConfigManager.Initialize()
	if not TAC.ClientConfig then
		TAC.ConfigManager.Load()
	end

	TAC.ConfigManager.Defaults.server = DeepCopyData(TAC.Config)
	TAC.ConfigManager.Defaults.client = DeepCopyData(TAC.ClientConfig)

	for _, Scope in ipairs({ "server", "client" }) do
		local Saved = TAC.ConfigManager.ReadOverrides(Scope)

		TAC.ConfigManager.Overrides[Scope] = Saved

		MergeInPlace(TAC.ConfigManager.GetRoot(Scope), Saved)
	end

	TAC.ConfigManager.Initialized = true
end

function TAC.ConfigManager.EncodeLeaf(Value)
	if isbool(Value) then
		return {
			T = "bool",
			V = Value and 1 or 0
		}
	elseif isnumber(Value) then
		return {
			T = "number",
			V = Value
		}
	elseif isstring(Value) then
		return {
			T = "string",
			V = Value
		}
	end

	return nil
end

function TAC.ConfigManager.DecodeLeaf(Entry)
	if not istable(Entry) or not Entry.T then
		return nil, false
	end

	if Entry.T == "bool" then
		return tonumber(Entry.V) == 1, true
	elseif Entry.T == "number" then
		local Number = tonumber(Entry.V)

		if not Number then
			return nil, false
		end

		return Number, true
	elseif Entry.T == "string" then
		return tostring(Entry.V or ""), true
	elseif Entry.T == "nil" then
		return nil, true
	end

	return nil, false
end

local function SerializeTable(Source, Visited)
	Visited = Visited or { }

	if Visited[Source] then
		return nil
	end

	Visited[Source] = true

	local Output = { }

	for Key, Value in pairs(Source) do
		if isfunction(Value) then
			continue
		end

		local KeyStr = tostring(Key)

		if istable(Value) then
			local Sub = SerializeTable(Value, Visited)

			if Sub then
				Output[KeyStr] = {
					T = "table",
					V = Sub
				}
			end
		else
			local Leaf = TAC.ConfigManager.EncodeLeaf(Value)

			if Leaf then
				Output[KeyStr] = Leaf
			end
		end
	end

	return Output
end

function TAC.ConfigManager.Serialize(Scope)
	local Root = TAC.ConfigManager.GetRoot(Scope)

	if not istable(Root) then
		return { }
	end

	return SerializeTable(Root)
end

function TAC.ConfigManager.Set(Scope, Path, Entry)
	if Scope ~= "server" and Scope ~= "client" then
		return false, "Invalid config scope"
	end

	if not istable(Path) or #Path == 0 then
		return false, "Invalid config path"
	end

	local Root = TAC.ConfigManager.GetRoot(Scope)

	if not istable(Root) then
		return false, "Config root unavailable"
	end

	local Parent = Root

	for i = 1, #Path - 1 do
		local Segment = Path[i]

		if not istable(Parent[Segment]) then
			return false, "Unknown config section"
		end

		Parent = Parent[Segment]
	end

	local LeafKey = Path[#Path]
	local ParentName = #Path >= 2 and Path[#Path - 1] or nil
	local Existing = Parent[LeafKey]

	if isfunction(Existing) then
		return false, "Function config entries cannot be modified"
	end

	local Value, Valid = TAC.ConfigManager.DecodeLeaf(Entry)

	if not Valid then
		return false, "Invalid value format"
	end

	local IsMapEntry = ParentName and TAC.ConfigManager.MapKeys[ParentName]

	if Existing == nil and not IsMapEntry then
		return false, "Unknown config key"
	end

	if Existing ~= nil and Value ~= nil then
		if isbool(Existing) and not isbool(Value) then
			return false, "Expected boolean value"
		elseif isnumber(Existing) and not isnumber(Value) then
			return false, "Expected numeric value"
		elseif isstring(Existing) and not isstring(Value) then
			return false, "Expected string value"
		end
	end

	Parent[LeafKey] = Value

	if Value == nil then
		DeleteNested(TAC.ConfigManager.Overrides[Scope], Path)
	else
		SetNested(TAC.ConfigManager.Overrides[Scope], Path, Value)
	end

	TAC.ConfigManager.SaveOverrides(Scope)

	if Scope == "client" then
		Atlas:Broadcast("Config Update", {
			Path = Path,
			Entry = Entry
		})
	end

	hook.Run("TAC.ConfigChanged", Scope, Path, Value)

	return true
end

function TAC.ConfigManager.Reset(Scope, Path)
	if Scope ~= "server" and Scope ~= "client" then
		return false, "Invalid config scope"
	end

	local Root = TAC.ConfigManager.GetRoot(Scope)
	local Defaults = TAC.ConfigManager.Defaults[Scope]

	if not istable(Root) or not istable(Defaults) then
		return false, "Config defaults unavailable"
	end

	if not istable(Path) or #Path == 0 then
		MergeInPlace(Root, DeepCopyData(Defaults))

		TAC.ConfigManager.Overrides[Scope] = { }
		TAC.ConfigManager.SaveOverrides(Scope)

		if Scope == "client" then
			for _, Player in player.Iterator() do
				if not Player:IsBot() then
					Atlas:Send("Config Update", Player, {
						Full = TAC.ConfigManager.Serialize("client")
					})
				end
			end
		end

		hook.Run("TAC.ConfigChanged", Scope, nil, nil)

		return true
	end

	local DefaultValue = GetNested(Defaults, Path)

	if DefaultValue == nil then
		return false, "Default value not found"
	end

	local Parent = Root

	for i = 1, #Path - 1 do
		if not istable(Parent[Path[i]]) then
			return false, "Unknown config section"
		end

		Parent = Parent[Path[i]]
	end

	local LeafKey = Path[#Path]

	if istable(DefaultValue) and istable(Parent[LeafKey]) then
		table.Empty(Parent[LeafKey])
		MergeInPlace(Parent[LeafKey], DeepCopyData(DefaultValue))
	else
		Parent[LeafKey] = DeepCopyData(DefaultValue)
	end

	DeleteNested(TAC.ConfigManager.Overrides[Scope], Path)
	TAC.ConfigManager.SaveOverrides(Scope)

	if Scope == "client" then
		local Encoded = istable(DefaultValue) and {
			Full = TAC.ConfigManager.Serialize("client")
		} or {
			Path = Path,
			Entry = TAC.ConfigManager.EncodeLeaf(DefaultValue)
		}

		Atlas:Broadcast("Config Update", Encoded)
	end

	hook.Run("TAC.ConfigChanged", Scope, Path, DefaultValue)

	return true
end

function TAC.ConfigManager.GetBackends()
	local Cores = { }

	for _, File in ipairs(file.Find("cores/*.lua", "LUA")) do
		local Name = string.StripExtension(File)

		if Name ~= "readme" then
			table.insert(Cores, Name)
		end
	end

	table.sort(Cores)

	return Cores
end
