function TAC.Aimbot.Autoclicker(Player, Cache)
	local Config = TAC.Config.Autoclicker

	if not Config.Enabled then
		return
	end
	
	local leftFlags, rightFlags = 0, 0
	
	for k, Object in ipairs(Cache) do
		local cNew, cOld = Object.cNew, Object.cOld
	
		if TAC.Bitwise(cNew:GetButtons(), IN_ATTACK) and not TAC.Bitwise(cOld:GetButtons(), IN_ATTACK) then
			leftFlags = leftFlags + 1
		elseif Config.ResetOnFailure then
			leftFlags = 0
		end

		if Config.RightMouseButton then
			if TAC.Bitwise(cNew:GetButtons(), IN_ATTACK2) and not TAC.Bitwise(cOld:GetButtons(), IN_ATTACK2) then
				rightFlags = rightFlags + 1
			elseif Config.ResetOnFailure then
				rightFlags = 0
			end
		end
	end
	
	local Size = math.ceil(#Cache / 2)

	TAC.Batch.Punish(leftFlags, "Autoclicker", Player, "Autoclicker [batch: %i/%i; lmb]", leftFlags, Size)
	TAC.Batch.Punish(rightFlags, "Autoclicker", Player, "Autoclicker [batch: %i/%i; rmb]", rightFlags, Size)
end

hook.Add("TAC.StartCommandBatch", "TAC.Aimbot.Autoclicker", TAC.Aimbot.Autoclicker)