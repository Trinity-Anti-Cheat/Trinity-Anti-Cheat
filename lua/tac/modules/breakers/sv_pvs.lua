TAC.Breakers.PVS = {
	Counter = 0,
	Interval = engine.TickInterval()
}

local Vector = Vector

local util_TraceLine = util.TraceLine
local util_IsInWorld = util.IsInWorld
local player_Iterator = player.Iterator

local TraceFilter = { nil, nil }
local TraceOutput = { }
local TraceConfig = {
	mask = MASK_VISIBLE,
	filter = TraceFilter,
	output = TraceOutput
}

function TAC.Breakers.PVS.BuildOffset()
	TAC.Breakers.PVS.Offsets = { }

	local Size, Squared = TAC.Config.PVS.squareSize, TAC.Config.PVS.squaredSize

	for i = -Size, Size do
		for k = -Size, Size do
			for v = -Size, Size do
				table.insert(
					TAC.Breakers.PVS.Offsets, 
					Vector(i * Squared, k * Squared, v * Squared)
				)
			end
		end
	end
end

function TAC.Breakers.PVS.Set(Player, ENT, Status)
	ENT:SetPreventTransmit(Player, Status)
	
	local Sub = ENT:GetChildren()
	
	for i = 1, #Sub do
		TAC.Breakers.PVS.Set(Player, Sub[i], Status)
	end
end

function TAC.Breakers.PVS.Check(Player, Position, Target, TargetEye)
	TraceFilter[1] = Player
	TraceFilter[2] = Target
	TraceConfig.start = Position
	TraceConfig.endpos = TargetEye or Target:EyePos()

	util_TraceLine(TraceConfig)

	return not TraceOutput.Hit or TraceOutput.Entity == Target
end

function TAC.Breakers.PVS.Predict(Player)
	-- No, we won't do any AABB checks in here since it would be 
	-- too expensive.

	local Data, Index = { }, 1

	local Gravity = Player:GetGravity()
	local Velocity = Player:GetVelocity()
	local Position = Player:EyePos()

	-- Insert squared size.
	if not TAC.Breakers.PVS.Offsets then
		TAC.Breakers.PVS.BuildOffset()
	end
	
	local Offsets = TAC.Breakers.PVS.Offsets

	for i = 1, #Offsets do
		local Point = Position + Offsets[i]

		if util_IsInWorld(Point) then
			Data[Index] = Point
			Index = Index + 1
		end
	end

	-- Insert tick.
	local Tick = TAC.Breakers.PVS.Interval + (Player:Ping() / 1000) * TAC.Config.PVS.intervalScale

	Velocity = Velocity + (-vector_up * Gravity * Tick)

	local Predicted = Position + Velocity * Tick

	if util_IsInWorld(Predicted) then
		Data[Index] = Predicted
	end

	return Data
end

function TAC.Breakers.PVS.Run()
	local Config = TAC.Config.PVS
	
	if not Config.Enabled then
		return
	end
	
	if Config.maximumPlayers ~= -1 and Config.maximumPlayers <= player.GetCount() then
		return
	end

	TAC.Breakers.PVS.Counter = (TAC.Breakers.PVS.Counter or 0) + 1 

	if TAC.Breakers.PVS.Counter % Config.Step ~= 0 then
		return
	end

	for k, Player in player_Iterator() do
		local Positions = TAC.Breakers.PVS.Predict(Player)
		local PosCount = #Positions

		for j, Target in player_Iterator() do
			if Target == Player or not Player:TestPVS(Target) then
				continue
			end
			
			local TargetEye = Target:EyePos()
			local Validated = false

			for i = 1, PosCount do
				if TAC.Breakers.PVS.Check(Player, Positions[i], Target, TargetEye) then
					Validated = true
					break
				end
			end
			
			TAC.Breakers.PVS.Set(Player, Target, not Validated)
		end
	end
end

hook.Add("Tick", "TAC.Breakers.PVS.Run", TAC.Breakers.PVS.Run)

concommand.Add("tac_recompute_pvs", function(Player)
	if IsValid(Player) and not Player:IsSuperAdmin() then
		TAC.API.Alert(
			Player,
			"This command is restricted to Super Admin only",
			NOTIFY_ERROR
		)
		
		TAC.Print(
			PRINT_WARN,
			"PVS",
			"Blocked client `%s` from recomputing PVS", 
			Player:Name()
		)
		
		return
	end

	TAC.Breakers.PVS.Offsets = nil
end)