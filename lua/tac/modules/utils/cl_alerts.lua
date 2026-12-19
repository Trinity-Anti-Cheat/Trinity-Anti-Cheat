local tac_notify_chat = CreateClientConVar("tac_notify_chat", 1)
local tac_notify_popups = CreateClientConVar("tac_notify_popups", 1)
local tac_notify_sounds = CreateClientConVar("tac_notify_sounds", 1)

local notification = _G.notification

TAC.Atlas:Listen("Alert", "TAC.Alert", MODE_DONE, function(Mode, Data)
	local Message, Type, Sound = unpack(Data)
	
	assert(isstring(Message), "No `Message` string provided to TAC.Alert!", type(Message))

	if tac_notify_popups and tac_notify_popups:GetBool() then
		notification.AddLegacy("[TAC]: " .. Message, Type, 8)
	end

	if tac_notify_sounds and tac_notify_sounds:GetBool() and Sound then
		surface.PlaySound(Sound)
	end
	
	if tac_notify_chat and tac_notify_chat:GetBool() then
		chat.AddText(
			TAC.GRAY,
			"[ ",
			TAC.SIGNITURE_GREEN,
			"Trinity",
			TAC.GRAY,
			" ] ",
			TAC.WHITE,
			Message
		)
	end
end)