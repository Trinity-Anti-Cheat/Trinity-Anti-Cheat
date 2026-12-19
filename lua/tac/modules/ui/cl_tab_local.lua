--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

local vgui = _G.vgui
local surface = _G.surface
local draw = _G.draw
local GetConVar = _G.GetConVar
local RunConsoleCommand = _G.RunConsoleCommand
local notification = _G.notification
local chat = _G.chat

TAC.UI.RegisterTab("local", function(Parent)
	local SelectedKey = "Accent"

	-- Left column: Notifications + UI Options + Theme Presets
	local Left = vgui.Create("DPanel", Parent)
	Left:Dock(LEFT)
	Left:SetWide(310)
	Left:DockMargin(0, 0, 6, 0)
	Left:DockPadding(6, 6, 6, 6)

	function Left:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
	end

	local LeftScroll = vgui.Create("DScrollPanel", Left)
	LeftScroll:Dock(FILL)
	TAC.Theme.StyleScrollBar(LeftScroll:GetVBar())

	local function AddSectionTitle(Text)
		local Header = LeftScroll:Add("DPanel")
		Header:Dock(TOP)
		Header:SetTall(22)
		Header:DockMargin(2, 4, 2, 4)

		function Header:Paint(W, H)
			draw.SimpleText(Text, "TAC.Tab", 2, H * 0.5, TAC.Theme.Get("Accent"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
	end

	local function AddToggleRow(Title, Description, Initial, OnChange)
		local Row = LeftScroll:Add("DPanel")
		Row:Dock(TOP)
		Row:SetTall(42)
		Row:DockMargin(2, 0, 2, 4)

		function Row:Paint(W, H)
			TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
			draw.SimpleText(Title, "TAC.Body", 8, 13, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText(Description, "TAC.Small", 8, 29, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		local Toggle = TAC.UI.CreateToggle(Row, Initial, OnChange)

		function Row:PerformLayout(W, H)
			Toggle:SetPos(W - Toggle:GetWide() - 8, math.floor((H - Toggle:GetTall()) * 0.5))
		end

		return Toggle
	end

	-- Notifications
	AddSectionTitle("Notification Settings")

	local ChatVar = GetConVar("tac_notify_chat")
	local PopupVar = GetConVar("tac_notify_popups")
	local SoundVar = GetConVar("tac_notify_sounds")

	AddToggleRow("Chat Alerts", "Print TAC alerts into chat", ChatVar and ChatVar:GetBool() or false, function(Val)
		RunConsoleCommand("tac_notify_chat", Val and "1" or "0")
	end)

	AddToggleRow("Popup Notifications", "Show legacy HUD notification banners", PopupVar and PopupVar:GetBool() or false, function(Val)
		RunConsoleCommand("tac_notify_popups", Val and "1" or "0")
	end)

	AddToggleRow("Alert Sounds", "Play sound cues when alerts arrive", SoundVar and SoundVar:GetBool() or false, function(Val)
		RunConsoleCommand("tac_notify_sounds", Val and "1" or "0")
	end)

	local TestBtn = TAC.UI.CreateButton(LeftScroll, "Test Notification", function()
		local UsePopup = GetConVar("tac_notify_popups")
		local UseChat = GetConVar("tac_notify_chat")
		local UseSound = GetConVar("tac_notify_sounds")

		if UsePopup and UsePopup:GetBool() then
			notification.AddLegacy("[TAC]: Sample notification preview.", NOTIFY_GENERIC, 5)
		end

		if UseSound and UseSound:GetBool() then
			surface.PlaySound("ambient/water/drip1.wav")
		end

		if UseChat and UseChat:GetBool() then
			chat.AddText(
				TAC.GRAY, "[ ",
				TAC.SIGNITURE_GREEN, "Trinity",
				TAC.GRAY, " ] ",
				TAC.WHITE, "Sample chat alert preview."
			)
		end

		TAC.UI.Toast("Triggered local notification preview", "info")
	end)
	TestBtn:Dock(TOP)
	TestBtn:DockMargin(2, 2, 2, 8)

	-- UI Behavior
	AddSectionTitle("Interface")

	local AnimToggle = AddToggleRow("Smooth Animations", "Enable open/close fades and hover easing", TAC.Theme.Animations, function(Val)
		TAC.Theme.Animations = Val
		TAC.Theme.Save()
	end)

	-- Theme Presets
	AddSectionTitle("Theme Presets")

	local PresetOrder = {
		"Trinity Crimson",
		"Ocean Blue",
		"Emerald Matrix",
		"Amber Gold",
		"Violet",
		"Monochrome"
	}

	local Mixer;

	for _, Name in ipairs(PresetOrder) do
		local Btn = LeftScroll:Add("DButton")
		Btn:Dock(TOP)
		Btn:SetTall(26)
		Btn:DockMargin(2, 0, 2, 4)
		Btn:SetText("")
		Btn.HoverFrac = 0

		local Preview = TAC.Theme.Presets[Name].Accent

		function Btn:Paint(W, H)
			local Active = TAC.Theme.ActivePreset == Name
			self.HoverFrac = TAC.Theme.Lerp(self.HoverFrac, (self:IsHovered() or Active) and 1 or 0, 14)

			local Fill = TAC.Theme.LerpColor(self.HoverFrac, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
			local Border = Active and TAC.Theme.Get("Accent") or TAC.Theme.Get("Border")

			TAC.Theme.DrawBox(0, 0, W, H, Fill, Border)

			surface.SetDrawColor(Preview[1], Preview[2], Preview[3], 255)
			surface.DrawRect(6, 6, 14, H - 12)

			draw.SimpleText(Name, "TAC.Body", 28, H * 0.5, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		function Btn:DoClick()
			TAC.Theme.ApplyPreset(Name, true)

			if IsValid(Mixer) then
				Mixer:SetColor(TAC.Theme.Get(SelectedKey))
			end

			TAC.UI.Toast("Applied preset: " .. Name, "success")
		end
	end

	-- Right column: Live Theme Color Editor
	local Right = vgui.Create("DPanel", Parent)
	Right:Dock(FILL)
	Right:DockPadding(8, 8, 8, 8)

	function Right:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
	end

	local EditorHeader = vgui.Create("DPanel", Right)
	EditorHeader:Dock(TOP)
	EditorHeader:SetTall(24)
	EditorHeader:DockMargin(0, 0, 0, 6)

	function EditorHeader:Paint(W, H)
		draw.SimpleText("Local Theme Editor", "TAC.Header", 0, H * 0.5, TAC.Theme.Get("Accent"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		draw.SimpleText("Preset: " .. (TAC.Theme.ActivePreset or "Custom"), "TAC.Small", W, H * 0.5, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	-- Swatch selector list
	local SwatchStrip = vgui.Create("DPanel", Right)
	SwatchStrip:Dock(TOP)
	SwatchStrip:SetTall(76)
	SwatchStrip:DockMargin(0, 0, 0, 8)
	SwatchStrip.Paint = function() end

	local SwatchGrid = vgui.Create("DIconLayout", SwatchStrip)
	SwatchGrid:Dock(FILL)
	SwatchGrid:SetSpaceX(4)
	SwatchGrid:SetSpaceY(4)

	for _, Item in ipairs(TAC.Theme.Keys) do
		local Chip = SwatchGrid:Add("DButton")
		Chip:SetSize(142, 22)
		Chip:SetText("")

		function Chip:Paint(W, H)
			local Selected = SelectedKey == Item.Key
			local Border = Selected and TAC.Theme.Get("Accent") or TAC.Theme.Get("Border")
			TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Surface"), Border)

			local Col = TAC.Theme.Get(Item.Key)
			surface.SetDrawColor(Col)
			surface.DrawRect(4, 4, 14, H - 8)
			surface.SetDrawColor(TAC.Theme.Get("Border"))
			surface.DrawOutlinedRect(4, 4, 14, H - 8, 1)

			draw.SimpleText(Item.Label, "TAC.Small", 24, H * 0.5, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		function Chip:DoClick()
			SelectedKey = Item.Key

			if IsValid(Mixer) then
				Mixer:SetColor(TAC.Theme.Get(SelectedKey))
			end
		end
	end

	-- Color Mixer
	Mixer = vgui.Create("DColorMixer", Right)
	Mixer:Dock(FILL)
	Mixer:SetPalette(false)
	Mixer:SetAlphaBar(false)
	Mixer:SetWangs(true)
	Mixer:SetColor(TAC.Theme.Get(SelectedKey))

	function Mixer:ValueChanged(Col)
		TAC.Theme.SetColor(SelectedKey, Col)
	end

	-- Footer buttons
	local Footer = vgui.Create("DPanel", Right)
	Footer:Dock(BOTTOM)
	Footer:SetTall(26)
	Footer:DockMargin(0, 8, 0, 0)
	Footer.Paint = function() end

	local SaveBtn = TAC.UI.CreateButton(Footer, "Save Theme", function()
		TAC.Theme.Save()
		TAC.UI.Toast("Saved local theme", "success")
	end, "accent")
	SaveBtn:Dock(LEFT)
	SaveBtn:SetWide(110)
	SaveBtn:DockMargin(0, 0, 6, 0)

	local ResetBtn = TAC.UI.CreateButton(Footer, "Reset Defaults", function()
		TAC.Theme.Reset()
		AnimToggle:SetValue(TAC.Theme.Animations)
		Mixer:SetColor(TAC.Theme.Get(SelectedKey))
		TAC.UI.Toast("Reset local theme to defaults", "info")
	end)
	ResetBtn:Dock(LEFT)
	ResetBtn:SetWide(115)
end)
