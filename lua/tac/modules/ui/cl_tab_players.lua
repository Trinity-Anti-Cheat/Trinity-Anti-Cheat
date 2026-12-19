--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

local vgui = _G.vgui
local surface = _G.surface
local draw = _G.draw
local player = _G.player
local SetClipboardText = _G.SetClipboardText
local Color = _G.Color
local os = _G.os

local State = {
	Players = { },
	SelectedSID = nil,
	Details = nil,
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

local function FormatTime(Seconds)
	Seconds = tonumber(Seconds) or 0

	if Seconds <= 0 then
		return "N/A"
	end

	return os.date("%H:%M:%S", Seconds)
end

local function FormatDuration(Seconds)
	Seconds = math.max(0, math.floor(tonumber(Seconds) or 0))
	local Mins = math.floor(Seconds / 60)
	local Secs = Seconds % 60

	if Mins >= 60 then
		local Hours = math.floor(Mins / 60)
		Mins = Mins % 60
		return string.format("%ih %im", Hours, Mins)
	end

	return string.format("%im %is", Mins, Secs)
end

local function FindEntityBySID64(SID)
	for _, Ply in ipairs(player.GetAll()) do
		if IsValid(Ply) and Ply:SteamID64() == SID then
			return Ply
		end
	end

	return nil
end

local function RenderDetails()
	local Panel = State.Panel

	if not IsValid(Panel) or not IsValid(Panel.DetailScroll) then
		return
	end

	local Scroll = Panel.DetailScroll
	Scroll:Clear()

	if not State.SelectedSID then
		local Welcome = Scroll:Add("DPanel")
		Welcome:Dock(TOP)
		Welcome:SetTall(76)
		Welcome:DockMargin(6, 6, 6, 4)

		function Welcome:Paint(W, H)
			draw.SimpleText("Happy investigating. :)", "TAC.Header", 4, 10, TAC.Theme.Get("Accent"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText("Select a player on the left to inspect infractions, audits, flags, and client metadata.", "TAC.Body", 4, 34, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText(string.format("Connected players: %i", #State.Players), "TAC.Small", 4, 56, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		return
	end

	if not State.Details or State.Details.SteamID64 ~= State.SelectedSID then
		local Loading = Scroll:Add("DPanel")
		Loading:Dock(TOP)
		Loading:SetTall(36)
		Loading:DockMargin(6, 6, 6, 4)

		function Loading:Paint(W, H)
			draw.SimpleText("Fetching player details via Atlas...", "TAC.Body", 4, H * 0.5, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		return
	end

	local Info = State.Details

	if Info.Error then
		local Err = Scroll:Add("DPanel")
		Err:Dock(TOP)
		Err:SetTall(36)
		Err:DockMargin(6, 6, 6, 4)

		function Err:Paint(W, H)
			draw.SimpleText(Info.Error, "TAC.Body", 4, H * 0.5, TAC.Theme.Status.Danger, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		return
	end

	-- Header Card
	local Header = Scroll:Add("DPanel")
	Header:Dock(TOP)
	Header:SetTall(74)
	Header:DockMargin(6, 6, 6, 6)
	Header:DockPadding(8, 8, 8, 8)

	function Header:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
		draw.SimpleText(Info.Name or "Unknown", "TAC.Header", 10, 14, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		draw.SimpleText(string.format("%s  |  %s  |  Group: %s", Info.SteamID64 or "0", Info.SteamID or "", Info.UserGroup or "user"), "TAC.Small", 10, 32, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	local ActionBar = vgui.Create("DPanel", Header)
	ActionBar:Dock(BOTTOM)
	ActionBar:SetTall(22)
	ActionBar.Paint = function() end

	local CopyBtn = TAC.UI.CreateButton(ActionBar, "Copy SID64", function()
		SetClipboardText(Info.SteamID64 or "")
		TAC.UI.Toast("Copied SteamID64 to clipboard", "success")
	end)
	CopyBtn:Dock(LEFT)
	CopyBtn:SetWide(86)
	CopyBtn:DockMargin(0, 0, 6, 0)

	local TrackBtn = TAC.UI.CreateButton(ActionBar, "Inspect Lua", function()
		TAC.UI.OpenTrackerForPlayer(Info.SteamID64)
	end, "accent")
	TrackBtn:Dock(LEFT)
	TrackBtn:SetWide(92)
	TrackBtn:DockMargin(0, 0, 6, 0)

	local RefreshBtn = TAC.UI.CreateButton(ActionBar, "Refresh", function()
		TAC.Atlas:Send("UI.Players.Inspect", State.SelectedSID)
	end)
	RefreshBtn:Dock(LEFT)
	RefreshBtn:SetWide(72)

	-- Metadata Grid
	local MetaCard = Scroll:Add("DPanel")
	MetaCard:Dock(TOP)
	MetaCard:SetTall(92)
	MetaCard:DockMargin(6, 0, 6, 6)

	local Rows = {
		{ "IP", Info.IP or "N/A", "OS / Res", string.format("%s (%s)", Info.OS or "?", Info.Resolution or "?") },
		{ "Ping / Loss", string.format("%ims / %i%%", Info.Ping or 0, Info.Loss or 0), "Sensitivity", tostring(Info.Sensitivity or 3) },
		{ "Connected", FormatDuration(Info.Connected), "Weapon", Info.Weapon or "none" },
		{ "Transfer", string.format("%i / %i", Info.TransferSent or 0, Info.TransferTotal or 0), "Position", Info.Position or "0, 0, 0" }
	}

	function MetaCard:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))

		local Half = math.floor(W * 0.5)

		for i, Row in ipairs(Rows) do
			local Y = 14 + (i - 1) * 20

			draw.SimpleText(Row[1] .. ":", "TAC.Small", 8, Y, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText(Row[2], "TAC.Small", 76, Y, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

			draw.SimpleText(Row[3] .. ":", "TAC.Small", Half + 6, Y, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText(Row[4], "TAC.Small", Half + 76, Y, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
	end

	-- Active Flags
	local Flags = istable(Info.Flags) and Info.Flags or { }

	if #Flags > 0 then
		local FlagHeader = Scroll:Add("DPanel")
		FlagHeader:Dock(TOP)
		FlagHeader:SetTall(22)
		FlagHeader:DockMargin(6, 4, 6, 2)

		function FlagHeader:Paint(W, H)
			draw.SimpleText(string.format("Active Flags (%i)", #Flags), "TAC.Tab", 2, H * 0.5, TAC.Theme.Get("Accent"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		for _, Entry in ipairs(Flags) do
			local Row = Scroll:Add("DPanel")
			Row:Dock(TOP)
			Row:SetTall(24)
			Row:DockMargin(6, 0, 6, 3)

			function Row:Paint(W, H)
				TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
				draw.SimpleText(Entry.ID or "Unknown", "TAC.Body", 8, H * 0.5, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
				draw.SimpleText(string.format("%i / %i", Entry.Count or 0, Entry.Maximum or 0), "TAC.Small", W - 8, H * 0.5, TAC.Theme.Status.Warning, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			end
		end
	end

	-- Infractions Section
	local Infractions = istable(Info.Infractions) and Info.Infractions or { }

	local InfHeader = Scroll:Add("DPanel")
	InfHeader:Dock(TOP)
	InfHeader:SetTall(22)
	InfHeader:DockMargin(6, 4, 6, 2)

	function InfHeader:Paint(W, H)
		draw.SimpleText(string.format("Infractions (%i)", #Infractions), "TAC.Tab", 2, H * 0.5, TAC.Theme.Get("Accent"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	if #Infractions == 0 then
		local Empty = Scroll:Add("DPanel")
		Empty:Dock(TOP)
		Empty:SetTall(24)
		Empty:DockMargin(6, 0, 6, 4)

		function Empty:Paint(W, H)
			TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
			draw.SimpleText("No recorded infractions for this player.", "TAC.Small", 8, H * 0.5, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
	else
		for _, Rec in ipairs(Infractions) do
			local Row = Scroll:Add("DPanel")
			Row:Dock(TOP)
			Row:SetTall(42)
			Row:DockMargin(6, 0, 6, 4)

			local StatusCol = TAC.Theme.Get("TextMuted")

			if Rec.Status == "ongoing" then
				StatusCol = TAC.Theme.Status.Warning
			elseif Rec.Status == "completed" then
				StatusCol = TAC.Theme.Status.Danger
			elseif Rec.Status == "cancelled" then
				StatusCol = TAC.Theme.Status.Info
			end

			function Row:Paint(W, H)
				TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
				surface.SetDrawColor(StatusCol)
				surface.DrawRect(1, 1, 3, H - 2)

				draw.SimpleText(string.format("#%i  %s  [%s]", Rec.TokenID or 0, Rec.ID or "Unknown", MethodLabel(Rec.Method)), "TAC.Body", 10, 13, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
				draw.SimpleText(string.upper(Rec.Status or "previous") .. "  •  " .. FormatTime(Rec.Timestamp), "TAC.Small", W - 8, 13, StatusCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
				draw.SimpleText(Rec.Info or Rec.Reason or "", "TAC.Small", 10, 29, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			end
		end
	end

	-- Audits Section
	local Audits = istable(Info.Audits) and Info.Audits or { }

	local AudHeader = Scroll:Add("DPanel")
	AudHeader:Dock(TOP)
	AudHeader:SetTall(22)
	AudHeader:DockMargin(6, 4, 6, 2)

	function AudHeader:Paint(W, H)
		draw.SimpleText(string.format("Audits (%i)", #Audits), "TAC.Tab", 2, H * 0.5, TAC.Theme.Get("Accent"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	if #Audits == 0 then
		local Empty = Scroll:Add("DPanel")
		Empty:Dock(TOP)
		Empty:SetTall(24)
		Empty:DockMargin(6, 0, 6, 6)

		function Empty:Paint(W, H)
			TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
			draw.SimpleText("No recorded audits for this player.", "TAC.Small", 8, H * 0.5, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
	else
		for _, Entry in ipairs(Audits) do
			local Row = Scroll:Add("DPanel")
			Row:Dock(TOP)
			Row:SetTall(38)
			Row:DockMargin(6, 0, 6, 4)

			function Row:Paint(W, H)
				TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
				draw.SimpleText(Entry.Source or "Audit", "TAC.Body", 8, 12, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
				draw.SimpleText(FormatTime(Entry.Timestamp), "TAC.Small", W - 8, 12, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
				draw.SimpleText(Entry.Message or "", "TAC.Small", 8, 27, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			end
		end
	end
end

local function RenderPlayerList()
	local Panel = State.Panel

	if not IsValid(Panel) or not IsValid(Panel.ListScroll) then
		return
	end

	local Scroll = Panel.ListScroll
	Scroll:Clear()

	local Query = IsValid(Panel.Search) and string.lower(string.Trim(Panel.Search:GetText())) or ""

	for _, Entry in ipairs(State.Players) do
		if #Query > 0 then
			local NameMatch = string.find(string.lower(Entry.Name or ""), Query, 1, true)
			local SIDMatch = string.find(string.lower(Entry.SteamID64 or ""), Query, 1, true)

			if not NameMatch and not SIDMatch then
				continue
			end
		end

		local Card = Scroll:Add("DButton")
		Card:Dock(TOP)
		Card:SetTall(44)
		Card:DockMargin(4, 4, 4, 0)
		Card:SetText("")
		Card.HoverFrac = 0

		local AvatarBox = vgui.Create("DPanel", Card)
		AvatarBox:SetPos(5, 5)
		AvatarBox:SetSize(34, 34)
		AvatarBox:SetMouseInputEnabled(false)

		function AvatarBox:Paint(W, H)
			TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
		end

		local Avatar = vgui.Create("AvatarImage", AvatarBox)
		Avatar:SetPos(1, 1)
		Avatar:SetSize(32, 32)
		Avatar:SetMouseInputEnabled(false)

		local PlyEnt = FindEntityBySID64(Entry.SteamID64)

		if IsValid(PlyEnt) then
			Avatar:SetPlayer(PlyEnt, 32)
		else
			Avatar:SetSteamID(Entry.SteamID64 or "0", 32)
		end

		function Card:Paint(W, H)
			local Selected = State.SelectedSID == Entry.SteamID64
			self.HoverFrac = TAC.Theme.Lerp(self.HoverFrac, (self:IsHovered() or Selected) and 1 or 0, 14)

			local Fill = TAC.Theme.LerpColor(self.HoverFrac, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
			local Border = Selected and TAC.Theme.Get("Accent") or TAC.Theme.Get("Border")

			TAC.Theme.DrawBox(0, 0, W, H, Fill, Border)

			draw.SimpleText(Entry.Name or "Unknown", "TAC.Body", 46, 14, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText(Entry.SteamID64 or "0", "TAC.Small", 46, 30, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

			if (Entry.Ongoing or 0) > 0 then
				draw.SimpleText(string.format("%i ACTIVE", Entry.Ongoing), "TAC.Small", W - 8, 14, TAC.Theme.Status.Danger, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			elseif (Entry.Infractions or 0) > 0 then
				draw.SimpleText(string.format("%i INF", Entry.Infractions), "TAC.Small", W - 8, 14, TAC.Theme.Status.Warning, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			end

			if (Entry.Audits or 0) > 0 then
				draw.SimpleText(string.format("%i AUD", Entry.Audits), "TAC.Small", W - 8, 30, TAC.Theme.Status.Info, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			end
		end

		function Card:DoClick()
			State.SelectedSID = Entry.SteamID64
			State.Details = nil
			RenderDetails()
			TAC.Atlas:Send("UI.Players.Inspect", Entry.SteamID64)
		end
	end
end

TAC.UI.RegisterTab("players", function(Parent)
	State.Panel = Parent

	-- Left column (search + player list, matching RealmGuard layout)
	local Left = vgui.Create("DPanel", Parent)
	Left:Dock(LEFT)
	Left:SetWide(310)
	Left:DockMargin(0, 0, 6, 0)
	Left.Paint = function() end

	local SearchWrap = vgui.Create("DPanel", Left)
	SearchWrap:Dock(TOP)
	SearchWrap:SetTall(28)
	SearchWrap:DockMargin(0, 0, 0, 6)
	SearchWrap.Paint = function() end

	local Search = TAC.UI.CreateInput(SearchWrap, "Search player or SteamID64...")
	Search:Dock(FILL)

	function Search:OnChange()
		RenderPlayerList()
	end

	local RefreshBtn = TAC.UI.CreateButton(SearchWrap, "Sync", function()
		TAC.Atlas:Send("UI.Players.List")

		if State.SelectedSID then
			TAC.Atlas:Send("UI.Players.Inspect", State.SelectedSID)
		end
	end)
	RefreshBtn:Dock(RIGHT)
	RefreshBtn:SetWide(48)
	RefreshBtn:DockMargin(4, 0, 0, 0)

	Parent.Search = Search

	local ListBox = vgui.Create("DPanel", Left)
	ListBox:Dock(FILL)
	ListBox:DockPadding(2, 2, 2, 2)

	function ListBox:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
	end

	local ListScroll = vgui.Create("DScrollPanel", ListBox)
	ListScroll:Dock(FILL)
	TAC.Theme.StyleScrollBar(ListScroll:GetVBar())
	Parent.ListScroll = ListScroll

	-- Right column (details, infractions, audits)
	local Right = vgui.Create("DPanel", Parent)
	Right:Dock(FILL)
	Right:DockPadding(2, 2, 2, 2)

	function Right:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
	end

	local DetailScroll = vgui.Create("DScrollPanel", Right)
	DetailScroll:Dock(FILL)
	TAC.Theme.StyleScrollBar(DetailScroll:GetVBar())
	Parent.DetailScroll = DetailScroll

	function Parent:SelectPlayer(SID)
		State.SelectedSID = SID
		State.Details = nil
		RenderDetails()
		TAC.Atlas:Send("UI.Players.Inspect", SID)
	end

	function Parent:OnTabSelected()
		TAC.Atlas:Send("UI.Players.List")

		if State.SelectedSID then
			TAC.Atlas:Send("UI.Players.Inspect", State.SelectedSID)
		else
			RenderDetails()
		end
	end

	RenderDetails()
end)

TAC.Atlas:Listen("UI.Players.List", "TAC.UI.Players.List", MODE_DONE, function(Stage, List)
	State.Players = istable(List) and List or { }
	RenderPlayerList()

	if not State.SelectedSID then
		RenderDetails()
	end
end)

TAC.Atlas:Listen("UI.Players.Details", "TAC.UI.Players.Details", MODE_DONE, function(Stage, Details)
	if not istable(Details) then
		return
	end

	State.Details = Details
	RenderDetails()
end)
