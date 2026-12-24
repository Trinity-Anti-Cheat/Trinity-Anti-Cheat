TAC.InputGuard = { }

function TAC.InputGuard.Verify(Config, Object, CUserCMD)
	-- Verify angles.
	
	local Angles = Object.Angles - CUserCMD:GetViewAngles()
	local Offset = Config.Offset
	
	Angles.x = math.abs(Angles.x)
	Angles.y = math.abs(Angles.y)
		
	if Config.Angles and Angles.x >= Offset and Angles.y >= Offset then
		TAC.Flag("Input Guard Angles", "Input Guard [angles; offset: %s]", tostring(Angles))
	end
	
	-- Verify buttons.
	
	if Config.Buttons and Object.Buttons ~= CUserCMD:GetButtons() then
		TAC.Flag("Input Guard Buttons", "Input Guard [buttons]")
	end
		
	-- Verify movement.
	
	local Movement = CUserCMD:GetSideMove() + CUserCMD:GetForwardMove()
	
	if Config.Movement and Object.Movement ~= Movement then
		TAC.Flag("Input Guard Movement", "Input Guard [movement; delta: %i; expected: %i]", Movement, Object.Movement)
	end
end

function TAC.InputGuard.StartCommand(Player, CUserCMD)
	if not TAC.Config.InputGuard.Enabled then
		return
	end

	TAC.InputGuard.Storage = {
		Angles = CUserCMD:GetViewAngles(),
		Buttons = CUserCMD:GetButtons(),
		
		Movement = CUserCMD:GetSideMove() + CUserCMD:GetForwardMove()
	}
end

function TAC.InputGuard.SetupMove(Player, CMoveData, CUserCMD)
	local Config = TAC.Config.InputGuard
	local Object = TAC.InputGuard.Storage
	
	if not Config.Enabled then
		return
	end

	if vgui.CursorVisible() then
		return
	end

	if Object and IsFirstTimePredicted() then
		Player = GetPredictionPlayer()

		if IsValid(Player) then
			CUserCMD = Player:GetCurrentCommand()
		
			if CUserCMD and not CUserCMD:IsForced() then
				TAC.InputGuard.Verify(Config, Object, CUserCMD)
			end
		end
		
		TAC.InputGuard.Storage = nil
	end
end

hook.Add("StartCommand", "TAC.InputGuard.StartCommand", TAC.InputGuard.StartCommand)
hook.Add("SetupMove", "TAC.InputGuard.SetupMove", TAC.InputGuard.SetupMove)