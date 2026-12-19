function TAC.Reporter(Stage, Player, OS, Sensitivity, Resolution)
	OS = isstring(OS) and OS or "Windows"

	if isnumber(Sensitivity) and Sensitivity == Sensitivity and Sensitivity ~= math.huge and Sensitivity ~= -math.huge then
		Sensitivity = math.Clamp(Sensitivity, 0.01, 100)
	else
		Sensitivity = 3
	end
	
	local ScrW = istable(Resolution) and isnumber(Resolution.ScrW) and math.Clamp(math.floor(Resolution.ScrW), 320, 16384) or 1920
	local ScrH = istable(Resolution) and isnumber(Resolution.ScrH) and math.Clamp(math.floor(Resolution.ScrH), 240, 16384) or 1080

	Player:Set("OSX", OS == "OSX")
	Player:Set("Linux", OS == "Linux")
	Player:Set("Windows", OS ~= "OSX" and OS ~= "Linux")

	Player:Set("Sensitivity", Sensitivity)
	Player:Set("Resolution", {
		ScrW = ScrW,
		ScrH = ScrH
	})
end

Atlas:Listen("Reporter", "TAC.Reporter", MODE_DONE, TAC.Reporter)