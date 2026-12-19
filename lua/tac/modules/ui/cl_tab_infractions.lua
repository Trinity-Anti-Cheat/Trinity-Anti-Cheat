--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

local vgui = _G.vgui
local surface = _G.surface
local draw = _G.draw
local CurTime = _G.CurTime
local SetClipboardText = _G.SetClipboardText
local os = _G.os

local State = {
	Data = {
		Ongoing = { },
		Completed = { },
		Previous = { }
	},
	ReceivedAt = 0,
	Filter = "all",
	Selected = nil,
	Panel = nil
}

local function MethodLabel(Method)
	if Method == 2 then
		return "BAN"
	elseif Method == 1 then
		return "KICK"
	end

	return "LOG"
end

local function StatusColor(Status)
	if Status == "ongoing" then
		return TAC.Theme.Status.Warning
	elseif Status == "completed" then
		return TAC.Theme.Status.Danger
	elseif Status == "cancelled" then
		return TAC.Theme.Status.Info
	end

	return TAC.Theme.Get("TextMuted")
end

local function GetFilteredList()
	local Results = { }
	local Query = (IsValid(State.Panel) and IsValid(State.Panel.Search)) and string.lower(string.Trim(State.Panel.Search:GetText())) or ""

	local function Append(Source)
		for _, Rec in ipairs(Source or { }) do
			if #Query > 0 then
				local Haystack = string.lower(string.format("%s %s %s %s", Rec.PlayerName or "", Rec.SteamID64 or "", Rec.ID or "", Rec.Info or ""))

				if not string.find(Haystack, Query, 1, true) then
					continue
				end
			end

			table.insert(Results, Rec)
		end
	end

	if State.Filter == "all" or State.Filter == "ongoing" then
		Append(State.Data.Ongoing)
	end

	if State.Filter == "all" or State.Filter == "completed" then
		Append(State.Data.Completed)
	end

	if State.Filter == "all" or State.Filter == "previous" then
		Append(State.Data.Previous)
	end

	return Results
end

local function RenderInspector()
	local Panel = State.Panel

	if not IsValid(Panel) or not IsValid(Panel.InspectScroll) then
		return
	end

	local Scroll = Panel.InspectScroll
	Scroll:Clear()

	local Rec = State.Selected

	if not Rec then
		local Empty = Scroll:Add("DPanel")
		Empty:Dock(TOP)
		Empty:SetTall(56)
		Empty:DockMargin(8, 8, 8, 4)

		function Empty:Paint(W, H)
			draw.SimpleText("Infraction Inspector", "TAC.Header", 2, 12, TAC.Theme.Get("Accent"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText("Select any ongoing, completed, or previous token to inspect or cancel it.", "TAC.Small", 2, 34, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		return
	end

	local Header = Scroll:Add("DPanel")
	Header:Dock(TOP)
	Header:SetTall(58)
	Header:DockMargin(6, 6, 6, 6)

	function Header:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
		surface.SetDrawColor(StatusColor(Rec.Status))
		surface.DrawRect(1, 1, 3, H - 2)

		draw.SimpleText(string.format("Token #%i  —  %s", Rec.TokenID or 0, Rec.Name or Rec.ID or "Unknown"), "TAC.Header", 12, 18, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		local StatusText = string.upper(Rec.Status or "previous")

		if Rec.Status == "ongoing" then
			local Left = math.max(0, (Rec.Remaining or 0) - (CurTime() - State.ReceivedAt))
			StatusText = string.format("ONGOING (%.1fs left)", Left)
		end

		draw.SimpleText(StatusText, "TAC.Small", 12, 38, StatusColor(Rec.Status), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	-- Action buttons
	local Actions = Scroll:Add("DPanel")
	Actions:Dock(TOP)
	Actions:SetTall(26)
	Actions:DockMargin(6, 0, 6, 6)
	Actions.Paint = function() end

	if Rec.Status == "ongoing" then
		local CancelBtn = TAC.UI.CreateButton(Actions, "Cancel Infraction", function()
			TAC.Atlas:Send("UI.Infractions.Cancel", Rec.TokenID)
		end, "danger")
		CancelBtn:Dock(LEFT)
		CancelBtn:SetWide(124)
		CancelBtn:DockMargin(0, 0, 6, 0)
	end

	local PlayerBtn = TAC.UI.CreateButton(Actions, "View Player", function()
		TAC.UI.OpenPlayerDetails(Rec.SteamID64)
	end)
	PlayerBtn:Dock(LEFT)
	PlayerBtn:SetWide(88)
	PlayerBtn:DockMargin(0, 0, 6, 0)

	local CopyBtn = TAC.UI.CreateButton(Actions, "Copy Details", function()
		local Summary = string.format(
			"Token #%i | %s | %s (%s) | %s | %s | %s",
			Rec.TokenID or 0,
			string.upper(Rec.Status or ""),
			Rec.PlayerName or "Unknown",
			Rec.SteamID64 or "0",
			Rec.ID or "Unknown",
			MethodLabel(Rec.Method),
			Rec.Info or Rec.Reason or ""
		)

		SetClipboardText(Summary)
		TAC.UI.Toast("Copied infraction details", "success")
	end)
	CopyBtn:Dock(LEFT)
	CopyBtn:SetWide(92)

	-- Key-value details
	local Fields = {
		{ "Player", string.format("%s (%s)", Rec.PlayerName or "Unknown", Rec.SteamID or "UNKNOWN") },
		{ "SteamID64", Rec.SteamID64 or "0" },
		{ "IP Address", Rec.IP or "unknown" },
		{ "Detection ID", Rec.ID or "Unknown" },
		{ "Category", Rec.Category or "None" },
		{ "Method", string.format("%s via %s", MethodLabel(Rec.Method), Rec.Backend or "Default") },
		{ "Ban Time", (Rec.Time or 0) == 0 and "Permanent / N/A" or (tostring(Rec.Time) .. "m") },
		{ "Flags", string.format("%i / %i", Rec.FlagsCount or 0, Rec.Maximum or 0) },
		{ "Timestamp", Rec.Timestamp and os.date("%Y-%m-%d %H:%M:%S", Rec.Timestamp) or "N/A" }
	}

	if Rec.CancelledBy and #Rec.CancelledBy > 0 then
		table.insert(Fields, { "Cancelled By", Rec.CancelledBy })
	end

	local MetaBox = Scroll:Add("DPanel")
	MetaBox:Dock(TOP)
	MetaBox:SetTall(#Fields * 20 + 12)
	MetaBox:DockMargin(6, 0, 6, 6)

	function MetaBox:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))

		for i, Pair in ipairs(Fields) do
			local Y = 14 + (i - 1) * 20
			draw.SimpleText(Pair[1] .. ":", "TAC.Small", 8, Y, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText(Pair[2], "TAC.Small", 94, Y, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
	end

	-- Reason / Description box
	local DescBox = Scroll:Add("DPanel")
	DescBox:Dock(TOP)
	DescBox:SetTall(96)
	DescBox:DockMargin(6, 0, 6, 6)
	DescBox:DockPadding(8, 22, 8, 6)

	function DescBox:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
		draw.SimpleText("Reason & Description", "TAC.Small", 8, 12, TAC.Theme.Get("Accent"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	local DescLabel = vgui.Create("DLabel", DescBox)
	DescLabel:Dock(FILL)
	DescLabel:SetFont("TAC.Small")
	DescLabel:SetTextColor(TAC.Theme.Get("Text"))
	DescLabel:SetWrap(true)
	DescLabel:SetAutoStretchVertical(true)
	DescLabel:SetText(string.format("%s\n\n%s", Rec.Info or Rec.Reason or "No info provided.", Rec.Description or ""))
end

local function RenderList()
	local Panel = State.Panel

	if not IsValid(Panel) or not IsValid(Panel.ListScroll) then
		return
	end

	local Scroll = Panel.ListScroll
	Scroll:Clear()

	local Items = GetFilteredList()

	if #Items == 0 then
		local Empty = Scroll:Add("DPanel")
		Empty:Dock(TOP)
		Empty:SetTall(32)
		Empty:DockMargin(4, 4, 4, 0)

		function Empty:Paint(W, H)
			draw.SimpleText("No infractions match the current filter.", "TAC.Body", 8, H * 0.5, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		return
	end

	for _, Rec in ipairs(Items) do
		local Row = Scroll:Add("DButton")
		Row:Dock(TOP)
		Row:SetTall(46)
		Row:DockMargin(4, 4, 4, 0)
		Row:SetText("")
		Row.HoverFrac = 0

		function Row:Paint(W, H)
			local IsSel = State.Selected and State.Selected.TokenID == Rec.TokenID
			self.HoverFrac = TAC.Theme.Lerp(self.HoverFrac, (self:IsHovered() or IsSel) and 1 or 0, 14)

			local Fill = TAC.Theme.LerpColor(self.HoverFrac, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
			local Border = IsSel and TAC.Theme.Get("Accent") or TAC.Theme.Get("Border")

			TAC.Theme.DrawBox(0, 0, W, H, Fill, Border)

			local Col = StatusColor(Rec.Status)
			surface.SetDrawColor(Col)
			surface.DrawRect(1, 1, 3, H - 2)

			draw.SimpleText(string.format("#%i  %s  —  %s", Rec.TokenID or 0, Rec.PlayerName or "Unknown", Rec.ID or "Unknown"), "TAC.Body", 10, 14, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

			local Badge = string.upper(Rec.Status or "previous")

			if Rec.Status == "ongoing" then
				local Left = math.max(0, (Rec.Remaining or 0) - (CurTime() - State.ReceivedAt))
				Badge = string.format("ONGOING %.0fs", Left)
			end

			draw.SimpleText(Badge, "TAC.Small", W - 8, 14, Col, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			draw.SimpleText(Rec.Info or Rec.Reason or "", "TAC.Small", 10, 31, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText(MethodLabel(Rec.Method), "TAC.Small", W - 8, 31, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		end

		function Row:DoClick()
			State.Selected = Rec
			RenderInspector()
		end
	end
end

TAC.UI.RegisterTab("infractions", function(Parent)
	State.Panel = Parent

	-- Filter bar
	local TopBar = vgui.Create("DPanel", Parent)
	TopBar:Dock(TOP)
	TopBar:SetTall(28)
	TopBar:DockMargin(0, 0, 0, 6)
	TopBar.Paint = function() end

	local Filters = {
		{ ID = "all", Label = "All" },
		{ ID = "ongoing", Label = "Ongoing" },
		{ ID = "completed", Label = "Completed" },
		{ ID = "previous", Label = "Previous" }
	}

	for _, Item in ipairs(Filters) do
		local Btn = TAC.UI.CreateButton(TopBar, Item.Label, function()
			State.Filter = Item.ID
			RenderList()
		end)
		Btn:Dock(LEFT)
		Btn:SetWide(78)
		Btn:DockMargin(0, 0, 4, 0)

		local OrigPaint = Btn.Paint
		function Btn:Paint(W, H)
			self.Variant = (State.Filter == Item.ID) and "accent" or "default"
			OrigPaint(self, W, H)
		end
	end

	local RefreshBtn = TAC.UI.CreateButton(TopBar, "Refresh", function()
		TAC.Atlas:Send("UI.Infractions.List")
	end)
	RefreshBtn:Dock(RIGHT)
	RefreshBtn:SetWide(68)
	RefreshBtn:DockMargin(4, 0, 0, 0)

	local Search = TAC.UI.CreateInput(TopBar, "Filter by player, SteamID64, detection...")
	Search:Dock(FILL)
	Search:DockMargin(4, 0, 0, 0)

	function Search:OnChange()
		RenderList()
	end

	Parent.Search = Search

	-- Split body
	local Left = vgui.Create("DPanel", Parent)
	Left:Dock(LEFT)
	Left:SetWide(420)
	Left:DockMargin(0, 0, 6, 0)
	Left:DockPadding(2, 2, 2, 2)

	function Left:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
	end

	local ListScroll = vgui.Create("DScrollPanel", Left)
	ListScroll:Dock(FILL)
	TAC.Theme.StyleScrollBar(ListScroll:GetVBar())
	Parent.ListScroll = ListScroll

	local Right = vgui.Create("DPanel", Parent)
	Right:Dock(FILL)
	Right:DockPadding(2, 2, 2, 2)

	function Right:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
	end

	local InspectScroll = vgui.Create("DScrollPanel", Right)
	InspectScroll:Dock(FILL)
	TAC.Theme.StyleScrollBar(InspectScroll:GetVBar())
	Parent.InspectScroll = InspectScroll

	function Parent:OnTabSelected()
		TAC.Atlas:Send("UI.Infractions.List")
		RenderInspector()
	end

	RenderInspector()
end)

TAC.Atlas:Listen("UI.Infractions.List", "TAC.UI.Infractions.List", MODE_DONE, function(Stage, Payload)
	if not istable(Payload) then
		return
	end

	State.Data = {
		Ongoing = istable(Payload.Ongoing) and Payload.Ongoing or { },
		Completed = istable(Payload.Completed) and Payload.Completed or { },
		Previous = istable(Payload.Previous) and Payload.Previous or { }
	}
	State.ReceivedAt = CurTime()

	-- Keep selected record in sync if still present
	if State.Selected then
		local TargetID = State.Selected.TokenID
		local Found;

		for _, Bucket in ipairs({ State.Data.Ongoing, State.Data.Completed, State.Data.Previous }) do
			for _, Rec in ipairs(Bucket) do
				if Rec.TokenID == TargetID then
					Found = Rec
					break
				end
			end

			if Found then
				break
			end
		end

		State.Selected = Found
	end

	RenderList()
	RenderInspector()
end)

TAC.Atlas:Listen("UI.Infractions.Update", "TAC.UI.Infractions.Update", MODE_DONE, function()
	if IsValid(TAC.UI.Frame) and TAC.UI.Frame.ActiveTabID == "infractions" then
		TAC.Atlas:Send("UI.Infractions.List")
	end
end)

TAC.Atlas:Listen("UI.Infractions.Action", "TAC.UI.Infractions.Action", MODE_DONE, function(Stage, Res)
	if not istable(Res) then
		return
	end

	TAC.UI.Toast(Res.Message or "Action completed", tonumber(Res.Ok) == 1 and "success" or "error")
end)
