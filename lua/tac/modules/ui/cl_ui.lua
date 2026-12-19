--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

local vgui = _G.vgui
local surface = _G.surface
local draw = _G.draw
local concommand = _G.concommand
local ScrW = _G.ScrW
local ScrH = _G.ScrH
local Color = _G.Color
local CurTime = _G.CurTime

TAC.UI = TAC.UI or {
	Frame = nil,
	Tabs = { },
	ActiveTab = nil,
	TabOrder = {
		{ ID = "players", Label = "Players" },
		{ ID = "infractions", Label = "Infractions" },
		{ ID = "trackers", Label = "Trackers" },
		{ ID = "configurations", Label = "Configurations" },
		{ ID = "local", Label = "Local Config" }
	}
}

function TAC.UI.RegisterTab(ID, Builder)
	TAC.UI.Tabs[ID] = Builder
end

function TAC.UI.CreateButton(Parent, Label, OnClick, Variant)
	local Button = vgui.Create("DButton", Parent)
	Button:SetText("")
	Button:SetTall(24)
	Button.Label = Label or ""
	Button.Variant = Variant or "default"
	Button.HoverFrac = 0

	function Button:Paint(W, H)
		local Target = self:IsHovered() and 1 or 0
		self.HoverFrac = TAC.Theme.Lerp(self.HoverFrac, Target, 14)

		local Base = TAC.Theme.Get("Surface")
		local Hover = TAC.Theme.Get("Border")
		local Border = TAC.Theme.Get("Border")
		local TextCol = TAC.Theme.Get("Text")

		if self.Variant == "accent" then
			Base = TAC.Theme.Get("Accent", 190)
			Hover = TAC.Theme.Get("Accent")
			Border = TAC.Theme.Get("Accent")
			TextCol = Color(255, 255, 255)
		elseif self.Variant == "danger" then
			Base = Color(140, 24, 32)
			Hover = Color(210, 32, 46)
			Border = Color(225, 45, 58)
			TextCol = Color(255, 255, 255)
		end

		local Fill = TAC.Theme.LerpColor(self.HoverFrac, Base, Hover)

		TAC.Theme.DrawBox(0, 0, W, H, Fill, Border)
		draw.SimpleText(self.Label, "TAC.Body", W * 0.5, H * 0.5, TextCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	function Button:DoClick()
		if OnClick then
			OnClick(self)
		end
	end

	return Button
end

function TAC.UI.CreateInput(Parent, Placeholder)
	local Entry = vgui.Create("DTextEntry", Parent)
	Entry:SetTall(24)
	Entry:SetFont("TAC.Body")
	Entry:SetPlaceholderText(Placeholder or "")
	Entry:SetDrawLanguageID(false)

	function Entry:Paint(W, H)
		local Border = self:HasFocus() and TAC.Theme.Get("Accent") or TAC.Theme.Get("Border")
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), Border)

		self:DrawTextEntryText(
			TAC.Theme.Get("Text"),
			TAC.Theme.Get("Accent", 140),
			TAC.Theme.Get("Text")
		)

		if #self:GetText() == 0 and self:GetPlaceholderText() and #self:GetPlaceholderText() > 0 then
			draw.SimpleText(self:GetPlaceholderText(), "TAC.Body", 6, H * 0.5, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
	end

	return Entry
end

function TAC.UI.CreateToggle(Parent, Initial, OnChange)
	local Toggle = vgui.Create("DButton", Parent)
	Toggle:SetText("")
	Toggle:SetSize(38, 18)
	Toggle.Checked = tobool(Initial)
	Toggle.Frac = Toggle.Checked and 1 or 0

	function Toggle:SetValue(State)
		self.Checked = tobool(State)
	end

	function Toggle:Paint(W, H)
		self.Frac = TAC.Theme.Lerp(self.Frac, self.Checked and 1 or 0, 14)

		local TrackOff = TAC.Theme.Get("Well")
		local TrackOn = TAC.Theme.Get("Accent", 210)
		local TrackCol = TAC.Theme.LerpColor(self.Frac, TrackOff, TrackOn)

		TAC.Theme.DrawBox(0, 0, W, H, TrackCol, TAC.Theme.Get("Border"))

		local KnobSize = H - 4
		local KnobX = 2 + (W - KnobSize - 4) * self.Frac

		surface.SetDrawColor(TAC.Theme.Get("Text"))
		surface.DrawRect(KnobX, 2, KnobSize, KnobSize)
	end

	function Toggle:DoClick()
		self.Checked = not self.Checked

		if OnChange then
			OnChange(self.Checked)
		end
	end

	return Toggle
end

function TAC.UI.Toast(Message, Kind)
	if not IsValid(TAC.UI.Frame) then
		return
	end

	TAC.UI.Frame.ToastMessage = tostring(Message or "")
	TAC.UI.Frame.ToastKind = Kind or "info"
	TAC.UI.Frame.ToastUntil = CurTime() + 3.2
	TAC.UI.Frame.ToastAlpha = 0
end

function TAC.UI.SelectTab(ID)
	local Frame = TAC.UI.Frame

	if not IsValid(Frame) or not Frame.ContentHost then
		return
	end

	if Frame.ActiveTabID == ID then
		return
	end

	Frame.ActiveTabID = ID
	TAC.UI.ActiveTab = ID

	for TabID, Panel in pairs(Frame.TabPanels) do
		if IsValid(Panel) then
			Panel:SetVisible(TabID == ID)
		end
	end

	local TargetPanel = Frame.TabPanels[ID]

	if not IsValid(TargetPanel) and TAC.UI.Tabs[ID] then
		TargetPanel = vgui.Create("DPanel", Frame.ContentHost)
		TargetPanel:Dock(FILL)
		TargetPanel.Paint = function() end
		TargetPanel.FadeAlpha = 0

		TAC.UI.Tabs[ID](TargetPanel)

		Frame.TabPanels[ID] = TargetPanel
	end

	if IsValid(TargetPanel) then
		TargetPanel:SetVisible(true)
		TargetPanel:SetAlpha(TAC.Theme.Animations and 0 or 255)
		TargetPanel.FadeAlpha = TAC.Theme.Animations and 0 or 255

		if TargetPanel.OnTabSelected then
			TargetPanel:OnTabSelected()
		end
	end
end

function TAC.UI.OpenTrackerForPlayer(SteamID64)
	TAC.UI.SelectTab("trackers")

	local Frame = TAC.UI.Frame

	if IsValid(Frame) and IsValid(Frame.TabPanels["trackers"]) and Frame.TabPanels["trackers"].SelectPlayer then
		Frame.TabPanels["trackers"]:SelectPlayer(SteamID64)
	end
end

function TAC.UI.OpenPlayerDetails(SteamID64)
	TAC.UI.SelectTab("players")

	local Frame = TAC.UI.Frame

	if IsValid(Frame) and IsValid(Frame.TabPanels["players"]) and Frame.TabPanels["players"].SelectPlayer then
		Frame.TabPanels["players"]:SelectPlayer(SteamID64)
	end
end

function TAC.UI.Close()
	local Frame = TAC.UI.Frame

	if not IsValid(Frame) then
		return
	end

	TAC.Atlas:Send("UI.State", 0)

	if not TAC.Theme.Animations then
		Frame:Remove()
		TAC.UI.Frame = nil
		return
	end

	if Frame.Closing then
		return
	end

	Frame.Closing = true
	Frame:SetMouseInputEnabled(false)
	Frame:SetKeyboardInputEnabled(false)
end

function TAC.UI.Open()
	if IsValid(TAC.UI.Frame) then
		if TAC.UI.Frame.Closing then
			TAC.UI.Frame:Remove()
			TAC.UI.Frame = nil
		else
			TAC.UI.Frame:MakePopup()
			return
		end
	end

	TAC.Atlas:Send("UI.State", 1)

	local Width = math.min(860, ScrW() - 40)
	local Height = math.min(540, ScrH() - 40)

	local Frame = vgui.Create("DFrame")
	Frame:SetSize(Width, Height)
	Frame:Center()
	Frame:SetTitle("")
	Frame:ShowCloseButton(false)
	Frame:SetDraggable(true)
	Frame:SetSizable(true)
	Frame:SetMinWidth(700)
	Frame:SetMinHeight(440)
	Frame:DockPadding(8, 30, 8, 8)
	Frame:MakePopup()

	Frame.TargetY = Frame.y
	Frame.AnimFrac = TAC.Theme.Animations and 0 or 1
	Frame.Closing = false
	Frame.TabPanels = { }
	Frame.TabButtons = { }
	Frame.IndicatorX = 0
	Frame.IndicatorW = 80
	Frame.ToastAlpha = 0

	if TAC.Theme.Animations then
		Frame:SetPos(Frame.x, Frame.TargetY + 14)
		Frame:SetAlpha(0)
	end

	function Frame:Think()
		local Goal = self.Closing and 0 or 1
		self.AnimFrac = TAC.Theme.Lerp(self.AnimFrac, Goal, 14)

		if TAC.Theme.Animations then
			self:SetAlpha(math.Clamp(self.AnimFrac * 255, 0, 255))

			if not self.Dragging then
				local OffsetY = math.Round((1 - self.AnimFrac) * 14)
				self:SetPos(self.x, self.TargetY + OffsetY)
			else
				self.TargetY = self.y
			end
		end

		if self.Closing and self.AnimFrac <= 0.03 then
			self:Remove()
			TAC.UI.Frame = nil
			return
		end

		local Active = self.TabPanels[self.ActiveTabID]

		if IsValid(Active) and Active.FadeAlpha and Active.FadeAlpha < 255 then
			Active.FadeAlpha = TAC.Theme.Lerp(Active.FadeAlpha, 255, 16)

			if Active.FadeAlpha > 252 then
				Active.FadeAlpha = 255
			end

			Active:SetAlpha(math.floor(Active.FadeAlpha))
		end
	end

	function Frame:Paint(W, H)
		local Bg = TAC.Theme.Get("Background")
		local Border = TAC.Theme.Get("Border")
		local Accent = TAC.Theme.Get("Accent")

		-- Outer frame and 1px crisp dark border matching RealmGuard aesthetic
		TAC.Theme.DrawBox(0, 0, W, H, Bg, Color(8, 8, 8))
		surface.SetDrawColor(Border)
		surface.DrawOutlinedRect(1, 1, W - 2, H - 2, 1)

		-- Top 2px crimson accent bar
		surface.SetDrawColor(Accent)
		surface.DrawRect(1, 1, W - 2, 2)

		-- Title bar text
		draw.SimpleText("Trinity Anti-Cheat", "TAC.Title", 10, 15, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		-- Subtle title divider
		surface.SetDrawColor(Border)
		surface.DrawRect(8, 28, W - 16, 1)
	end

	function Frame:PaintOver(W, H)
		if not self.ToastUntil or not self.ToastMessage then
			return
		end

		local Remaining = self.ToastUntil - CurTime()
		local Goal = Remaining > 0 and 245 or 0

		self.ToastAlpha = TAC.Theme.Lerp(self.ToastAlpha or 0, Goal, 12)

		if self.ToastAlpha < 4 then
			return
		end

		surface.SetFont("TAC.Body")
		local TextW = surface.GetTextSize(self.ToastMessage)
		local BoxW = math.min(W - 32, TextW + 28)
		local BoxH = 28
		local BoxX = W - BoxW - 14
		local BoxY = H - BoxH - 14
		local Alpha = math.floor(self.ToastAlpha)

		local BarCol = TAC.Theme.Get("Accent", Alpha)

		if self.ToastKind == "success" then
			BarCol = Color(66, 205, 108, Alpha)
		elseif self.ToastKind == "error" then
			BarCol = Color(225, 45, 58, Alpha)
		end

		TAC.Theme.DrawBox(BoxX, BoxY, BoxW, BoxH, TAC.Theme.Get("Well", Alpha), TAC.Theme.Get("Border", Alpha))
		surface.SetDrawColor(BarCol)
		surface.DrawRect(BoxX, BoxY, 3, BoxH)

		draw.SimpleText(
			self.ToastMessage,
			"TAC.Body",
			BoxX + 12,
			BoxY + BoxH * 0.5,
			TAC.Theme.Get("Text", Alpha),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	-- Close button
	local CloseBtn = vgui.Create("DButton", Frame)
	CloseBtn:SetSize(22, 20)
	CloseBtn:SetText("")
	CloseBtn.HoverFrac = 0

	function CloseBtn:Paint(W, H)
		self.HoverFrac = TAC.Theme.Lerp(self.HoverFrac, self:IsHovered() and 1 or 0, 14)

		local Col = TAC.Theme.LerpColor(self.HoverFrac, TAC.Theme.Get("TextMuted"), TAC.Theme.Get("Accent"))
		draw.SimpleText("X", "TAC.Tab", W * 0.5, H * 0.5, Col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	function CloseBtn:DoClick()
		TAC.UI.Close()
	end

	function Frame:PerformLayout(W, H)
		CloseBtn:SetPos(W - 28, 6)
	end

	-- Inner container box matching the RealmGuard inset frame
	local Inner = vgui.Create("DPanel", Frame)
	Inner:Dock(FILL)
	Inner:DockPadding(6, 4, 6, 6)

	function Inner:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Background"), TAC.Theme.Get("Border"))
		-- Secondary top accent line right above the tab bar
		surface.SetDrawColor(TAC.Theme.Get("Accent"))
		surface.DrawRect(1, 1, W - 2, 2)
	end

	-- Tab bar
	local TabBar = vgui.Create("DPanel", Inner)
	TabBar:Dock(TOP)
	TabBar:SetTall(28)
	TabBar:DockMargin(0, 2, 0, 6)

	function TabBar:Paint(W, H)
		surface.SetDrawColor(TAC.Theme.Get("Border"))
		surface.DrawRect(0, H - 1, W, 1)

		-- Animated active tab accent underline
		local ActiveBtn = Frame.TabButtons[Frame.ActiveTabID]

		if IsValid(ActiveBtn) then
			local TargetX = ActiveBtn.x
			local TargetW = ActiveBtn:GetWide()

			Frame.IndicatorX = TAC.Theme.Lerp(Frame.IndicatorX, TargetX, 16)
			Frame.IndicatorW = TAC.Theme.Lerp(Frame.IndicatorW, TargetW, 16)

			surface.SetDrawColor(TAC.Theme.Get("Accent"))
			surface.DrawRect(Frame.IndicatorX, 0, Frame.IndicatorW, 2)
		end
	end

	surface.SetFont("TAC.Tab")

	for _, Info in ipairs(TAC.UI.TabOrder) do
		local TextW = surface.GetTextSize(Info.Label)
		local Btn = vgui.Create("DButton", TabBar)
		Btn:Dock(LEFT)
		Btn:DockMargin(0, 2, 3, 0)
		Btn:SetWide(math.max(82, TextW + 24))
		Btn:SetText("")
		Btn.TabID = Info.ID
		Btn.HoverFrac = 0

		function Btn:Paint(W, H)
			local IsActive = Frame.ActiveTabID == self.TabID
			self.HoverFrac = TAC.Theme.Lerp(self.HoverFrac, (self:IsHovered() or IsActive) and 1 or 0, 14)

			local Fill = IsActive and TAC.Theme.Get("Surface") or TAC.Theme.LerpColor(self.HoverFrac, TAC.Theme.Get("Well"), TAC.Theme.Get("Surface"))
			local Border = TAC.Theme.Get("Border")

			surface.SetDrawColor(Fill)
			surface.DrawRect(0, 0, W, H)

			surface.SetDrawColor(Border)
			surface.DrawRect(0, 0, W, 1)
			surface.DrawRect(0, 0, 1, H)
			surface.DrawRect(W - 1, 0, 1, H)

			if not IsActive then
				surface.DrawRect(0, H - 1, W, 1)
			end

			local TextCol = IsActive and TAC.Theme.Get("Text") or TAC.Theme.LerpColor(self.HoverFrac, TAC.Theme.Get("TextMuted"), TAC.Theme.Get("Text"))
			draw.SimpleText(Info.Label, "TAC.Tab", W * 0.5, H * 0.5, TextCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end

		function Btn:DoClick()
			TAC.UI.SelectTab(self.TabID)
		end

		Frame.TabButtons[Info.ID] = Btn
	end

	-- Content area
	local ContentHost = vgui.Create("DPanel", Inner)
	ContentHost:Dock(FILL)
	ContentHost.Paint = function() end

	Frame.ContentHost = ContentHost
	TAC.UI.Frame = Frame

	TAC.UI.SelectTab(TAC.UI.ActiveTab or "players")
end

function TAC.UI.Toggle()
	if IsValid(TAC.UI.Frame) and not TAC.UI.Frame.Closing then
		TAC.UI.Close()
	else
		TAC.UI.Open()
	end
end

concommand.Add("tac_menu", function()
	TAC.UI.Toggle()
end)
