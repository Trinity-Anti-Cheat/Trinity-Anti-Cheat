local MissingEntry = {
	Exists = false,
	Lines = 0
}

local function NormalizePath(Directory)
	if not isstring(Directory) or #Directory == 0 then
		return nil
	end

	Directory = string.gsub(Directory, "\\", "/")

	if string.find(Directory, "..", 1, true) then
		return nil
	end

	if string.StartWith(Directory, "lua/") then
		Directory = string.sub(Directory, 5)
	end

	if string.StartWith(Directory, "addons/") then
		local Split = string.Split(Directory, "/")

		if #Split > 3 then
			Directory = table.concat(Split, "/", 4)
		end
	end

	if string.StartWith(Directory, "gamemodes/") then
		Directory = string.sub(Directory, 11)
	end

	return Directory
end

function TAC.Detours.File(Directory)
	Directory = NormalizePath(Directory)

	if not Directory then
		return MissingEntry
	end

	if TAC.Detours.Cache[Directory] then
		return TAC.Detours.Cache[Directory]
	end

	local Exists = file.Exists(Directory, "LUA")

	if not Exists then
		return MissingEntry
	end

	local Entry = {
		Exists = true,
		Lines = 0
	}

	local Code = file.Read(Directory, "LUA")

	if Code then
		Code = string.gsub(Code, "\r\n", "\n")
		Code = string.gsub(Code, "\r", "\n")

		Entry.Split = string.Split(Code, "\n")
		Entry.Lines = #Entry.Split
	end

	TAC.Detours.Cache[Directory] = Entry

	return Entry
end

function TAC.Detours.Get(Directory)
	local Normalized = NormalizePath(Directory)

	if not Normalized then
		return MissingEntry
	end

	if TAC.Detours.Cache[Normalized] then
		return TAC.Detours.Cache[Normalized]
	end

	return TAC.Detours.File(Normalized)
end