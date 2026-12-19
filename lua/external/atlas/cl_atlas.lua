-- Fork of:
-- https://github.com/ryanoutcome20/Atlas/tree/main

local tostring = tostring
local tonumber = tonumber
local tobool = tobool
local pairs = pairs
local unpack = unpack
local TypeID = TypeID

local net_Start = net.Start
local net_SendToServer = net.SendToServer
local net_Receive = net.Receive

local net_ReadUInt = net.ReadUInt
local net_ReadData = net.ReadData
local net_ReadBool = net.ReadBool
local net_ReadString = net.ReadString

local net_WriteUInt = net.WriteUInt
local net_WriteData = net.WriteData
local net_WriteBool = net.WriteBool
local net_WriteString = net.WriteString

local util_CRC = util.CRC
local util_Compress = util.Compress
local util_Decompress = util.Decompress
local table_concat = table.concat
local table_insert = table.insert
local timer_Simple = timer.Simple

local string_sub = string.sub
local istable = istable
local isstring = isstring
local pcall = pcall
local type = type

local SFS = include("external/sh_sfs.lua")

local Atlas = {
    Ports = { },

    Cache = { }
}

MODE_FAILED = -2

MODE_NONE = -1
MODE_ALL  = 0

MODE_PARSING  = 1
MODE_DONE     = 2

function Atlas:Call(Function, Meta, ...)
    if not Function then 
        return
    end

    if Meta then 
        Function(Meta, ...)
    else
        Function(...)
    end
end

function Atlas:Listen(Port, Identifier, Mode, Callback, Meta)
    Mode = Mode or MODE_NONE
    
    self.Ports[Port] = self.Ports[Port] or { }

    self.Ports[Port][Identifier] = {
        Callback = Callback,
        Meta     = Meta,
        Mode     = Mode
    }
end

function Atlas:Close(Port, Identifier)
    if not self.Ports[Port] then 
        return
    end

    self.Ports[Port][Identifier] = nil
end

function Atlas:Pack(Data, alreadyPacked)
    alreadyPacked = alreadyPacked or { }

    local Type = TypeID(Data)

    -- Skip invalid types.
    if Data == nil or Type == TYPE_FUNCTION then 
        return 
    end

    -- Only tables and strings need compression.
    if Type ~= TYPE_TABLE and Type ~= TYPE_STRING then 
        return Data
    end

    -- Avoid infinite loops.
    if alreadyPacked[Data] then 
        return
    end

    -- Mark table as packed before recursion
    if Type == TYPE_TABLE then 
        alreadyPacked[Data] = true
    end

    -- Table compression.
    if Type == TYPE_TABLE then
        local Constructed = { }

        for k, subData in pairs(Data) do
            if alreadyPacked[subData] then
                continue
            end
            
            local Value = self:Pack(subData, alreadyPacked)

            if Value ~= nil then
                Constructed[k] = {
                    Value = Value,
                    Type = TypeID(subData)
                }
            end
        end

        return util_Compress(SFS.encode(Constructed))
    end

	if #Data < 32000 then
		return Data
	end

    return util_Compress(Data)
end

function Atlas:Unpack(Data, Depth)
    Depth = Depth or 0

    if Depth > 16 then
        return nil, true
    end

    if not isstring(Data) then
        return Data
    end

    -- Attempt decompression.
    local Decompressed = util_Decompress(Data)
    
    -- If decompression fails, return the original data (not compressed).
    if not Decompressed or Decompressed == "" then
        return Data
    end

    -- Try parsing SFS to check if it's a table.
    local Ok, Parsed, Failed = pcall(SFS.decode, Decompressed)

    if not Ok then
        return nil, true
    end

    -- Some weird low number compression bug.
    if not istable(Parsed) then
        return Decompressed, true
    end

    -- If SFS parsing fails, return decompressed string.
    if Failed ~= nil then
        return Decompressed
    end

    -- Recursive unpacking for nested tables.
    local Constructed = { }

    for k, Entry in pairs(Parsed) do
        if not istable(Entry) or Entry.Value == nil or not Entry.Type then
            continue
        end

        if Entry.Type == TYPE_STRING then
            local DecompressedStr = isstring(Entry.Value) and util_Decompress(Entry.Value) or nil

            Constructed[k] = tostring((DecompressedStr and DecompressedStr ~= "") and DecompressedStr or Entry.Value)
        elseif Entry.Type == TYPE_NUMBER then
            local Num = tonumber(Entry.Value)

            if Num == nil then
                return nil, true
            end

            Constructed[k] = Num
        elseif Entry.Type == TYPE_BOOL then
            if type(Entry.Value) == "boolean" then
                Constructed[k] = Entry.Value
            else
                Constructed[k] = tostring(Entry.Value) == "true"
            end
        elseif Entry.Type == TYPE_TABLE then
            local Unpacked, UnpackFailed = self:Unpack(Entry.Value, Depth + 1)

            if UnpackFailed then 
                return nil, true
            end

            Constructed[k] = Unpacked
        else
            Constructed[k] = Entry.Value
        end
    end

    return Constructed
end

function Atlas:Split(Data)
    if not isstring(Data) or #Data == 0 then
        return { "" }, 1
    end

    local Split, Count = { }, 0
    local Length = #Data
    local ChunkSize = 32000

    for i = 1, Length, ChunkSize do
        Count = Count + 1
        Split[Count] = string_sub(Data, i, i + ChunkSize - 1)
    end

    return Split, Count
end

function Atlas:Read()
    local Data = { }

    Data.Chunk = net_ReadData(net_ReadUInt(16))
    
    Data.Index = net_ReadUInt(8)
    Data.Size  = net_ReadUInt(8)
    Data.Final = net_ReadBool()

    Data.Checksum = net_ReadString()
    Data.Port     = net_ReadString()

    return Data
end

function Atlas:Write(Chunk, Size, Checksum, Index, Port)
    net_WriteUInt(#Chunk, 16)
    net_WriteData(Chunk, #Chunk)
    
    net_WriteUInt(Index, 8)
    net_WriteUInt(Size, 8)

    net_WriteBool(Size == Index)

    net_WriteString(Checksum)
    net_WriteString(Port)
end

function Atlas:Send(Port, ...)
    local Data         = self:Pack({ ... })
    local Split, Count = self:Split(Data)

    local Checksum = util_CRC(Data)
    local Size     = Count

    for i = 1, Size do 
        timer_Simple(i, function()
            net_Start("tac-networking")
                self:Write(Split[i], Size, Checksum, i, Port)
            net_SendToServer()
		end)
    end
end

function Atlas:Process(Callbacks, Stage, ...)
    for Identifier, Data in pairs(Callbacks) do 
        if Data.Mode == MODE_NONE then 
            continue
        end

        if Data.Mode ~= MODE_ALL and Data.Mode ~= Stage then 
            continue
        end

        self:Call(Data.Callback, Data.Meta, Stage, ...)
    end
end

function Atlas:Receive()
    local Data = self:Read()

    if not Data or not Data.Port then 
        return
    end

    local Callbacks = self.Ports[Data.Port]

    if not Callbacks then 
        return
    end

    local Index = self.Cache[Data.Port] or {
        Slot = 0
    }

    Index.Slot = Index.Slot + 1

    Index[Index.Slot] = Data.Chunk

    self:Process(Callbacks, MODE_PARSING, Data, Index)

    if Data.Final then 
        local Combined = table_concat(Index, "", 1, Index.Slot)

        self.Cache[Data.Port] = {
            Slot = 0
        }

        if Data.Checksum == util_CRC(Combined) then 
            local Arguments, Failed = self:Unpack(Combined)
            
            if Failed or not istable(Arguments) then
                self:Process(Callbacks, MODE_FAILED, Combined)
            else
                self:Process(Callbacks, MODE_DONE, unpack(Arguments))
            end
        else
            self:Process(Callbacks, MODE_FAILED, Combined)
        end

        return
    end

    self.Cache[Data.Port] = Index
end

net_Receive("tac-networking", function()
    Atlas:Receive()
end)

timer_Simple(0, function() 
    TAC_Capture_Stack("Atlas")
end)

return Atlas