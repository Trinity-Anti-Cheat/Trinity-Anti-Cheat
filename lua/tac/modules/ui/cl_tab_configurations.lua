--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

local vgui = _G.vgui
local surface = _G.surface
local draw = _G.draw

local State = {
	Panel = nil,
	Scope = "server",
	Category = "Core",
	Data = {
		server = { },
		client = { }
	},
	Backends = { "default", "ulx", "sam", "serverguard", "xadmin" },
	CanEdit = true,
	SelectedSection = nil
}

local MAP_SECTIONS = {
	Roles = true,
	IDs = true,
	IPs = true,
	SWEPs = true,
	Whitelisted = true,
	Packages = true,
	Commands = true,
	Ignore = true
}

local EXACT_LABELS = {
	SWEPs = "SWEPs",
	IDs = "IDs",
	IPs = "IPs",
	URL = "URL",
	DB = "Database",
	PVS = "PVS",
	FSB = "File Stealer Breaker",
	ESP = "ESP Breaker",
	FarESP = "Far ESP",
	UI = "UI",
	DelaySID = "Delay SteamID64",
	AntiConnectSpam = "Anti Connect Spam",
	InputGuard = "Input Guard",
	MenuMovement = "Menu Movement",
	DebugSelf = "Debug Self"
}

local CLIENT_CATEGORIES = {
	General = "Core",
	Heartbeat = "Core",
	Packages = "Core",
	Prediction = "Aimbot",
	InputGuard = "Aimbot",
	MenuMovement = "Aimbot",
	Integrity = "Integrity",
	Scans = "Scans",
	Static = "Scans",
	Listeners = "Scans",
	FSB = "Breakers",
	ESP = "Breakers"
}

local SERVER_CATEGORY_ORDER = {
	"Core",
	"Aimbot",
	"Movement",
	"Exploit",
	"Integrity",
	"Scans",
	"Commands",
	"Extra",
	"Networking"
}

local CLIENT_CATEGORY_ORDER = {
	"Core",
	"Aimbot",
	"Integrity",
	"Scans",
	"Breakers"
}

local OPTION_TOOLTIPS = {
	Enabled = "Enable or disable this check or module.",
	Name = "Display name used in alerts, logs, and the UI.",
	Description = "Human-readable explanation of what this check detects.",
	Category = "Check category grouping (e.g. Aimbot, Movement, Exploit, Integrity).",
	Client = "Whether this check is triggered from clientside reports.",
	Backend = "Punishment backend core (see lua/cores/) used for kicks and bans.",
	Method = "Action to take when triggered: LOG (0), KICK (1), or BAN (2).",
	Message = "Kick/ban reason shown to the player. Supports interpolated tags like {Contact}.",
	Time = "Ban duration in minutes (0 = permanent).",
	Flags = "Require multiple flags before punishing instead of immediate action.",
	Maximum = "Number of flags required before the punishment executes.",
	Decay = "Seconds before a flag decays (-1 disables decay).",
	AlertFlagsMinimum = "Minimum flag count required before alerting staff and recording in Infractions.",
	Delay = "Delay punishment execution by a random timer between Delay Minimum and Delay Maximum.",
	DelayMinimum = "Minimum delay in seconds before executing a delayed punishment.",
	DelayMaximum = "Maximum delay in seconds before executing a delayed punishment.",
	DelaySID = "Still apply SteamID64 ban if the player disconnects during the delay window.",
	DelayIgnoreLogOnly = "Skip delay timers when the punishment method is set to LOG.",
	Evaluate = "Who receives alerts when this check is evaluated (NONE, STAFF, EVERYONE).",
	Delays = "Who receives alerts when a delayed punishment starts (NONE, STAFF, EVERYONE).",
	Punishment = "Who receives alerts when a punishment executes (NONE, STAFF, EVERYONE).",
	FormatEvaluate = "Message format used when evaluating this check.",
	FormatFlags = "Message format used when a player is flagged.",
	FormatPunishment = "Message format used when a player is kicked or banned.",
	FormatDelayedPunishment = "Message format used when a delayed punishment countdown starts.",
	FormatLog = "Message format used when a log-only infraction occurs.",
	Ping = "Bypass this check if player ping is at or above this value (-1 disables).",
	Loss = "Bypass this check if player packet loss is at or above this value (-1 disables).",
	Sensitivity = "Bypass this check if player mouse sensitivity is below this value (-1 disables).",
	Vehicles = "Bypass this check while the player is inside a vehicle.",
	Water = "Bypass this check while the player is in water.",
	Noclip = "Bypass this check while the player is in noclip.",
	SWEPs = "List of weapon classes that bypass this check while active.",
	Verbose = "Dump verbose player state to logs when this check evaluates.",
	Contact = "Contact URL or text substituted for the {Contact} placeholder.",
	Sanitization = "Maximum character length allowed for client-supplied strings in logs.",
	AccurateAngles = "Use more accurate angle calculations (higher server CPU cost).",
	IgnoreStaff = "Exempt staff members from anti-cheat punishments.",
	GlobalFilter = "Enable custom GlobalFilterCallback filtering for punishments.",
	Timeout = "Cooldown in seconds between audit reports per player (-1 disables).",
	Console = "Print TAC logs to the server console.",
	File = "Write per-player log files to data/trinity/.",
	DB = "Write TAC logs to the configured SQL database.",
	Directory = "Base data directory used for per-player log files.",
	URL = "Discord webhook URL for punishment embeds.",
	Batch = "Maximum byte size of each batched client net message.",
	ProcessTime = "Interval in seconds between client batch transmissions.",
	MaxChunkSize = "Maximum bytes per Atlas chunk when inspecting player Lua files (default 32768).",
	RequireSuperAdminForConfig = "Restrict live config edits in the UI to Super Admins only.",
	Await = "Heartbeat interval / timeout in seconds.",
	checkModified = "Flag missing or unexpected Lua standard library packages.",
	Roles = "Usergroups recognized as TAC staff.",
	IDs = "SteamID / SteamID64 entries recognized as TAC staff.",
	IPs = "IP addresses recognized as TAC staff.",
	Whitelisted = "Whitelisted entries ignored by this check."
}

local ENUM_OPTIONS = {
	Method = {
		{ Label = "LOG (0)", Value = 0 },
		{ Label = "KICK (1)", Value = 1 },
		{ Label = "BAN (2)", Value = 2 }
	},
	Evaluate = {
		{ Label = "NONE (0)", Value = 0 },
		{ Label = "STAFF (1)", Value = 1 },
		{ Label = "EVERYONE (2)", Value = 2 }
	},
	Flags = {
		{ Label = "NONE (0)", Value = 0 },
		{ Label = "STAFF (1)", Value = 1 },
		{ Label = "EVERYONE (2)", Value = 2 }
	},
	Delays = {
		{ Label = "NONE (0)", Value = 0 },
		{ Label = "STAFF (1)", Value = 1 },
		{ Label = "EVERYONE (2)", Value = 2 }
	},
	Punishment = {
		{ Label = "NONE (0)", Value = 0 },
		{ Label = "STAFF (1)", Value = 1 },
		{ Label = "EVERYONE (2)", Value = 2 }
	}
}

local function FormatOptionName(Key)
	Key = tostring(Key or "")

	if EXACT_LABELS[Key] then
		return EXACT_LABELS[Key]
	end

	local Formatted = string.gsub(Key, "_", " ")
	Formatted = string.gsub(Formatted, "([a-z0-9])([A-Z])", "%1 %2")
	Formatted = string.gsub(Formatted, "([A-Z]+)([A-Z][a-z])", "%1 %2")
	Formatted = string.Trim(Formatted)

	if #Formatted > 0 then
		Formatted = string.upper(string.sub(Formatted, 1, 1)) .. string.sub(Formatted, 2)
	end

	return Formatted
end

local function GetTooltip(Key, ParentKey)
	local Base = OPTION_TOOLTIPS[Key]

	if ParentKey == "Alerts" and Key == "Flags" then
		Base = "Who receives alerts when a player is flagged (NONE, STAFF, EVERYONE)."
	elseif ParentKey == "Sounds" then
		Base = "Sound file path played for this alert type."
	end

	if Base then
		return string.format("%s\nKey: %s", Base, Key)
	end

	return string.format("Configure %s (Key: %s)", FormatOptionName(Key), Key)
end

local function SendUpdate(Path, Entry)
	if not State.CanEdit then
		TAC.UI.Toast("You do not have permission to edit config", "error")
		return
	end

	TAC.Atlas:Send("UI.Config.Set", {
		Scope = State.Scope,
		Path = Path,
		Entry = Entry
	})
end

local function ResolveSectionCategory(Scope, Name, Entry)
	if Scope == "client" then
		return CLIENT_CATEGORIES[Name] or "Core"
	end

	if Name == "General" or Name == "Fallback" then
		return "Core"
	end

	if istable(Entry) and Entry.T == "table" and istable(Entry.V) then
		local Cat = Entry.V.Category

		if istable(Cat) and Cat.T == "string" and isstring(Cat.V) and #Cat.V > 0 and Cat.V ~= "None" then
			return Cat.V
		end
	end

	return "Core"
end

local function BuildCategoryMap(Scope, ScopeData)
	local Categories = { }
	local Primitives = { }

	for Key, Entry in pairs(ScopeData or { }) do
		if istable(Entry) and Entry.T == "table" then
			local Cat = ResolveSectionCategory(Scope, Key, Entry)
			Categories[Cat] = Categories[Cat] or { }
			table.insert(Categories[Cat], Key)
		elseif istable(Entry) then
			Primitives[Key] = Entry
		end
	end

	if next(Primitives) ~= nil then
		Categories["Core"] = Categories["Core"] or { }
		table.insert(Categories["Core"], "General")
	end

	for _, List in pairs(Categories) do
		table.sort(List, function(A, B)
			if A == "General" then
				return true
			elseif B == "General" then
				return false
			end

			return string.lower(A) < string.lower(B)
		end)
	end

	local Order = { }
	local Seen = { }
	local Preferred = (Scope == "server") and SERVER_CATEGORY_ORDER or CLIENT_CATEGORY_ORDER

	for _, Cat in ipairs(Preferred) do
		if Categories[Cat] and #Categories[Cat] > 0 then
			table.insert(Order, Cat)
			Seen[Cat] = true
		end
	end

	local Extras = { }

	for Cat, List in pairs(Categories) do
		if not Seen[Cat] and #List > 0 then
			table.insert(Extras, Cat)
		end
	end

	table.sort(Extras)

	for _, Cat in ipairs(Extras) do
		table.insert(Order, Cat)
	end

	return Order, Categories, Primitives
end

local function ClonePath(Base, Extra)
	local Out = { }

	for _, Seg in ipairs(Base) do
		table.insert(Out, Seg)
	end

	if Extra ~= nil then
		table.insert(Out, Extra)
	end

	return Out
end

local function RenderFields(Scroll, TableData, BasePath, Depth)
	local Keys = { }

	for Key in pairs(TableData or { }) do
		table.insert(Keys, Key)
	end

	table.sort(Keys, function(A, B)
		if A == "Enabled" then
			return true
		elseif B == "Enabled" then
			return false
		end

		return string.lower(A) < string.lower(B)
	end)

	for _, Key in ipairs(Keys) do
		local Entry = TableData[Key]

		if not istable(Entry) or not Entry.T then
			continue
		end

		local FullPath = ClonePath(BasePath, Key)
		local DisplayName = FormatOptionName(Key)
		local ParentKey = BasePath[#BasePath]
		local Tooltip = GetTooltip(Key, ParentKey)

		if Entry.T == "table" and istable(Entry.V) then
			local SubHeader = Scroll:Add("DPanel")
			SubHeader:Dock(TOP)
			SubHeader:SetTall(24)
			SubHeader:DockMargin(Depth * 10 + 4, 6, 4, 2)
			SubHeader:SetTooltip(Tooltip)

			function SubHeader:Paint(W, H)
				draw.SimpleText(DisplayName, "TAC.Tab", 2, H * 0.5, TAC.Theme.Get("Accent"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
				surface.SetDrawColor(TAC.Theme.Get("Border"))
				surface.DrawRect(0, H - 1, W, 1)
			end

			if MAP_SECTIONS[Key] then
				local AddBar = Scroll:Add("DPanel")
				AddBar:Dock(TOP)
				AddBar:SetTall(24)
				AddBar:DockMargin(Depth * 10 + 6, 2, 6, 4)
				AddBar.Paint = function() end

				local KeyInput = TAC.UI.CreateInput(AddBar, "Add key to " .. DisplayName .. "...")
				KeyInput:Dock(FILL)

				local AddBtn = TAC.UI.CreateButton(AddBar, "Add", function()
					local NewKey = string.Trim(KeyInput:GetText())

					if #NewKey == 0 then
						return
					end

					local ValEntry = (Key == "Packages") and { T = "number", V = 1 } or { T = "bool", V = 1 }
					SendUpdate(ClonePath(FullPath, NewKey), ValEntry)
					KeyInput:SetText("")
				end, "accent")
				AddBtn:Dock(RIGHT)
				AddBtn:SetWide(54)
				AddBtn:DockMargin(4, 0, 0, 0)
			end

			RenderFields(Scroll, Entry.V, FullPath, Depth + 1)
			continue
		end

		local IsMapChild = ParentKey and MAP_SECTIONS[ParentKey]

		local Row = Scroll:Add("DPanel")
		Row:Dock(TOP)
		Row:SetTall(30)
		Row:DockMargin(Depth * 10 + 4, 2, 4, 2)
		Row:SetTooltip(Tooltip)

		local RowLabel = IsMapChild and Key or DisplayName

		function Row:Paint(W, H)
			local Border = self:IsHovered() and TAC.Theme.Get("Accent", 160) or TAC.Theme.Get("Border")
			TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Surface"), Border)
			draw.SimpleText(RowLabel, "TAC.Body", 8, H * 0.5, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		local RightOffset = 6

		if IsMapChild then
			local DelBtn = TAC.UI.CreateButton(Row, "X", function()
				SendUpdate(FullPath, { T = "nil" })
			end, "danger")
			DelBtn:SetSize(22, 20)
			DelBtn:Dock(RIGHT)
			DelBtn:DockMargin(4, 5, 5, 5)
			DelBtn:SetTooltip("Remove entry")
			RightOffset = 0
		end

		if Entry.T == "bool" then
			local Toggle = TAC.UI.CreateToggle(Row, tonumber(Entry.V) == 1, function(Val)
				SendUpdate(FullPath, { T = "bool", V = Val and 1 or 0 })
			end)
			Toggle:Dock(RIGHT)
			Toggle:DockMargin(4, 6, RightOffset, 6)
			Toggle:SetTooltip(Tooltip)
		elseif Entry.T == "number" and ENUM_OPTIONS[Key] and (Key == "Method" or ParentKey == "Alerts") then
			local Combo = vgui.Create("DComboBox", Row)
			Combo:Dock(RIGHT)
			Combo:SetWide(140)
			Combo:DockMargin(4, 3, RightOffset, 3)
			Combo:SetFont("TAC.Small")
			Combo:SetTextColor(TAC.Theme.Get("Text"))
			Combo:SetTooltip(Tooltip)

			function Combo:Paint(W, H)
				TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
			end

			local CurrentVal = tonumber(Entry.V) or 0

			for idx, Opt in ipairs(ENUM_OPTIONS[Key]) do
				Combo:AddChoice(Opt.Label, Opt.Value)

				if Opt.Value == CurrentVal then
					Combo:ChooseOptionID(idx)
				end
			end

			function Combo:OnSelect(_, _, Val)
				SendUpdate(FullPath, { T = "number", V = tonumber(Val) or 0 })
			end
		elseif Entry.T == "string" and Key == "Backend" then
			local Combo = vgui.Create("DComboBox", Row)
			Combo:Dock(RIGHT)
			Combo:SetWide(140)
			Combo:DockMargin(4, 3, RightOffset, 3)
			Combo:SetFont("TAC.Small")
			Combo:SetTextColor(TAC.Theme.Get("Text"))
			Combo:SetTooltip(Tooltip)

			function Combo:Paint(W, H)
				TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
			end

			local CurrentVal = string.lower(tostring(Entry.V or ""))

			for idx, Core in ipairs(State.Backends) do
				Combo:AddChoice(Core, Core)

				if string.lower(Core) == CurrentVal then
					Combo:ChooseOptionID(idx)
				end
			end

			if #Combo:GetValue() == 0 then
				Combo:SetValue(tostring(Entry.V or "default"))
			end

			function Combo:OnSelect(_, _, Val)
				SendUpdate(FullPath, { T = "string", V = tostring(Val or "default") })
			end
		else
			local Input = TAC.UI.CreateInput(Row, "")
			Input:Dock(RIGHT)
			Input:SetWide(210)
			Input:DockMargin(4, 3, RightOffset, 3)
			Input:SetText(tostring(Entry.V or ""))
			Input:SetTooltip(Tooltip)

			local function Commit()
				local Raw = Input:GetText()

				if Entry.T == "number" then
					local Num = tonumber(Raw)

					if not Num then
						TAC.UI.Toast("Expected a numeric value for " .. DisplayName, "error")
						Input:SetText(tostring(Entry.V or 0))
						return
					end

					if Num ~= tonumber(Entry.V) then
						SendUpdate(FullPath, { T = "number", V = Num })
					end
				else
					if Raw ~= tostring(Entry.V or "") then
						SendUpdate(FullPath, { T = "string", V = Raw })
					end
				end
			end

			function Input:OnEnter()
				Commit()
			end

			function Input:OnLoseFocus()
				Commit()
			end
		end
	end
end

local function RenderEditor()
	local Panel = State.Panel

	if not IsValid(Panel) or not IsValid(Panel.EditorScroll) then
		return
	end

	local Scroll = Panel.EditorScroll
	Scroll:Clear()

	local ScopeData = State.Data[State.Scope] or { }
	local Order, Categories, Primitives = BuildCategoryMap(State.Scope, ScopeData)
	local ActiveList = Categories[State.Category] or { }

	if not State.SelectedSection then
		State.SelectedSection = ActiveList[1]
	end

	local Sec = State.SelectedSection

	if not Sec then
		local Empty = Scroll:Add("DPanel")
		Empty:Dock(TOP)
		Empty:SetTall(36)
		Empty:DockMargin(6, 6, 6, 4)

		function Empty:Paint(W, H)
			draw.SimpleText("Loading configuration...", "TAC.Body", 4, H * 0.5, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		return
	end

	local DisplaySec = FormatOptionName(Sec)

	local Header = Scroll:Add("DPanel")
	Header:Dock(TOP)
	Header:SetTall(30)
	Header:DockMargin(4, 4, 4, 4)

	function Header:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
		draw.SimpleText(string.format("%s  —  %s", string.upper(State.Category or State.Scope), DisplaySec), "TAC.Header", 10, H * 0.5, TAC.Theme.Get("Accent"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	if Sec ~= "General" then
		local ResetSecBtn = TAC.UI.CreateButton(Header, "Reset Section", function()
			TAC.Atlas:Send("UI.Config.Reset", {
				Scope = State.Scope,
				Path = { Sec }
			})
		end)
		ResetSecBtn:Dock(RIGHT)
		ResetSecBtn:SetWide(96)
		ResetSecBtn:DockMargin(4, 3, 4, 3)
		ResetSecBtn:SetTooltip("Restore all options in this section to their default values.")
	end

	if Sec == "General" then
		RenderFields(Scroll, Primitives, { }, 0)
	else
		local Node = ScopeData[Sec]

		if istable(Node) and Node.T == "table" and istable(Node.V) then
			local DescEntry = Node.V.Description

			if istable(DescEntry) and DescEntry.T == "string" and isstring(DescEntry.V) and #DescEntry.V > 0 then
				local DescPanel = Scroll:Add("DPanel")
				DescPanel:Dock(TOP)
				DescPanel:SetTall(34)
				DescPanel:DockMargin(4, 0, 4, 4)
				DescPanel:DockPadding(8, 5, 8, 5)

				function DescPanel:Paint(W, H)
					TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
				end

				local DescText = vgui.Create("DLabel", DescPanel)
				DescText:Dock(FILL)
				DescText:SetFont("TAC.Small")
				DescText:SetTextColor(TAC.Theme.Get("TextMuted"))
				DescText:SetWrap(true)
				DescText:SetText(DescEntry.V)
			end

			RenderFields(Scroll, Node.V, { Sec }, 0)
		end
	end
end

local function RenderSections()
	local Panel = State.Panel

	if not IsValid(Panel) or not IsValid(Panel.SectionScroll) then
		return
	end

	local Scroll = Panel.SectionScroll
	Scroll:Clear()

	local ScopeData = State.Data[State.Scope] or { }
	local Order, Categories = BuildCategoryMap(State.Scope, ScopeData)
	local Query = IsValid(Panel.Search) and string.lower(string.Trim(Panel.Search:GetText())) or ""

	if not Categories[State.Category] then
		State.Category = Order[1] or "Core"
	end

	local List = { }

	if #Query > 0 then
		for _, Cat in ipairs(Order) do
			for _, Name in ipairs(Categories[Cat] or { }) do
				local MatchRaw = string.find(string.lower(Name), Query, 1, true)
				local MatchFmt = string.find(string.lower(FormatOptionName(Name)), Query, 1, true)

				if MatchRaw or MatchFmt then
					table.insert(List, Name)
				end
			end
		end
	else
		List = Categories[State.Category] or { }
	end

	local FoundSelected = false

	for _, Name in ipairs(List) do
		if Name == State.SelectedSection then
			FoundSelected = true
			break
		end
	end

	if not FoundSelected then
		State.SelectedSection = List[1]
	end

	for _, Name in ipairs(List) do
		local Btn = Scroll:Add("DButton")
		Btn:Dock(TOP)
		Btn:SetTall(26)
		Btn:DockMargin(3, 3, 3, 0)
		Btn:SetText("")
		Btn.HoverFrac = 0

		local Node = ScopeData[Name]
		local Desc = (istable(Node) and istable(Node.V) and istable(Node.V.Description) and Node.V.Description.V) or ""

		if #Desc > 0 then
			Btn:SetTooltip(Desc)
		end

		local Display = FormatOptionName(Name)

		function Btn:Paint(W, H)
			local Active = State.SelectedSection == Name
			self.HoverFrac = TAC.Theme.Lerp(self.HoverFrac, (self:IsHovered() or Active) and 1 or 0, 14)

			local Fill = TAC.Theme.LerpColor(self.HoverFrac, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
			local Border = Active and TAC.Theme.Get("Accent") or TAC.Theme.Get("Border")

			TAC.Theme.DrawBox(0, 0, W, H, Fill, Border)
			draw.SimpleText(Display, "TAC.Body", 8, H * 0.5, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		function Btn:DoClick()
			State.SelectedSection = Name
			RenderEditor()
		end
	end
end

local function RenderCategoryTabs()
	local Panel = State.Panel

	if not IsValid(Panel) or not IsValid(Panel.CatBar) then
		return
	end

	local Bar = Panel.CatBar
	Bar:Clear()

	local ScopeData = State.Data[State.Scope] or { }
	local Order, Categories = BuildCategoryMap(State.Scope, ScopeData)

	if not Categories[State.Category] then
		State.Category = Order[1] or "Core"
	end

	surface.SetFont("TAC.Small")

	for _, Cat in ipairs(Order) do
		local Count = #(Categories[Cat] or { })
		local Label = string.format("%s (%i)", Cat, Count)
		local TextW = surface.GetTextSize(Label)

		local Btn = vgui.Create("DButton", Bar)
		Btn:Dock(LEFT)
		Btn:SetWide(math.max(66, TextW + 16))
		Btn:DockMargin(0, 0, 4, 0)
		Btn:SetText("")
		Btn.HoverFrac = 0

		function Btn:Paint(W, H)
			local Active = State.Category == Cat
			self.HoverFrac = TAC.Theme.Lerp(self.HoverFrac, (self:IsHovered() or Active) and 1 or 0, 14)

			local Fill = Active and TAC.Theme.Get("Accent", 200) or TAC.Theme.LerpColor(self.HoverFrac, TAC.Theme.Get("Well"), TAC.Theme.Get("Surface"))
			local Border = Active and TAC.Theme.Get("Accent") or TAC.Theme.Get("Border")

			TAC.Theme.DrawBox(0, 0, W, H, Fill, Border)
			draw.SimpleText(Label, "TAC.Small", W * 0.5, H * 0.5, TAC.Theme.Get("Text"), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end

		function Btn:DoClick()
			State.Category = Cat
			State.SelectedSection = nil
			RenderSections()
			RenderEditor()
		end
	end
end

local function ApplyLocalPatch(Scope, Path, Entry)
	local Root = State.Data[Scope]

	if not istable(Root) or not istable(Path) or #Path == 0 then
		return
	end

	local Current = Root

	for i = 1, #Path - 1 do
		local Node = Current[Path[i]]

		if not istable(Node) or Node.T ~= "table" or not istable(Node.V) then
			return
		end

		Current = Node.V
	end

	local Leaf = Path[#Path]

	if istable(Entry) and Entry.T == "nil" then
		Current[Leaf] = nil
	else
		Current[Leaf] = Entry
	end
end

TAC.UI.RegisterTab("configurations", function(Parent)
	State.Panel = Parent

	-- Top bar
	local TopBar = vgui.Create("DPanel", Parent)
	TopBar:Dock(TOP)
	TopBar:SetTall(26)
	TopBar:DockMargin(0, 0, 0, 5)
	TopBar.Paint = function() end

	local ServerBtn = TAC.UI.CreateButton(TopBar, "Server Config", function()
		State.Scope = "server"
		State.Category = "Core"
		State.SelectedSection = nil
		RenderCategoryTabs()
		RenderSections()
		RenderEditor()
	end)
	ServerBtn:Dock(LEFT)
	ServerBtn:SetWide(106)
	ServerBtn:DockMargin(0, 0, 4, 0)

	local OrigServerPaint = ServerBtn.Paint
	function ServerBtn:Paint(W, H)
		self.Variant = (State.Scope == "server") and "accent" or "default"
		OrigServerPaint(self, W, H)
	end

	local ClientBtn = TAC.UI.CreateButton(TopBar, "Client Config", function()
		State.Scope = "client"
		State.Category = "Core"
		State.SelectedSection = nil
		RenderCategoryTabs()
		RenderSections()
		RenderEditor()
	end)
	ClientBtn:Dock(LEFT)
	ClientBtn:SetWide(106)
	ClientBtn:DockMargin(0, 0, 6, 0)

	local OrigClientPaint = ClientBtn.Paint
	function ClientBtn:Paint(W, H)
		self.Variant = (State.Scope == "client") and "accent" or "default"
		OrigClientPaint(self, W, H)
	end

	local ResetAllBtn = TAC.UI.CreateButton(TopBar, "Reset Scope", function()
		TAC.Atlas:Send("UI.Config.Reset", {
			Scope = State.Scope
		})
	end, "danger")
	ResetAllBtn:Dock(RIGHT)
	ResetAllBtn:SetWide(88)
	ResetAllBtn:DockMargin(4, 0, 0, 0)
	ResetAllBtn:SetTooltip("Restore every option in the active scope back to defaults.")

	local SyncBtn = TAC.UI.CreateButton(TopBar, "Reload", function()
		TAC.Atlas:Send("UI.Config.Get")
	end)
	SyncBtn:Dock(RIGHT)
	SyncBtn:SetWide(62)
	SyncBtn:DockMargin(4, 0, 0, 0)

	local Search = TAC.UI.CreateInput(TopBar, "Search all checks & sections...")
	Search:Dock(FILL)

	function Search:OnChange()
		RenderSections()
		RenderEditor()
	end

	Parent.Search = Search

	-- Category sub-sub tabs bar
	local CatBar = vgui.Create("DPanel", Parent)
	CatBar:Dock(TOP)
	CatBar:SetTall(24)
	CatBar:DockMargin(0, 0, 0, 6)
	CatBar.Paint = function() end
	Parent.CatBar = CatBar

	-- Left sections list
	local Left = vgui.Create("DPanel", Parent)
	Left:Dock(LEFT)
	Left:SetWide(215)
	Left:DockMargin(0, 0, 6, 0)
	Left:DockPadding(2, 2, 2, 2)

	function Left:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
	end

	local SectionScroll = vgui.Create("DScrollPanel", Left)
	SectionScroll:Dock(FILL)
	TAC.Theme.StyleScrollBar(SectionScroll:GetVBar())
	Parent.SectionScroll = SectionScroll

	-- Right editor panel
	local Right = vgui.Create("DPanel", Parent)
	Right:Dock(FILL)
	Right:DockPadding(2, 2, 2, 2)

	function Right:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
	end

	local EditorScroll = vgui.Create("DScrollPanel", Right)
	EditorScroll:Dock(FILL)
	TAC.Theme.StyleScrollBar(EditorScroll:GetVBar())
	Parent.EditorScroll = EditorScroll

	function Parent:OnTabSelected()
		TAC.Atlas:Send("UI.Config.Get")
	end
end)

TAC.Atlas:Listen("UI.Config.Data", "TAC.UI.Config.Data", MODE_DONE, function(Stage, Payload)
	if not istable(Payload) then
		return
	end

	State.Data.server = istable(Payload.Server) and Payload.Server or { }
	State.Data.client = istable(Payload.Client) and Payload.Client or { }

	if istable(Payload.Backends) and #Payload.Backends > 0 then
		State.Backends = Payload.Backends
	end

	State.CanEdit = tonumber(Payload.CanEdit) == 1

	RenderCategoryTabs()
	RenderSections()
	RenderEditor()
end)

TAC.Atlas:Listen("UI.Config.Changed", "TAC.UI.Config.Changed", MODE_DONE, function(Stage, Change)
	if not istable(Change) then
		return
	end

	ApplyLocalPatch(Change.Scope, Change.Path, Change.Entry)

	if IsValid(State.Panel) and State.Scope == Change.Scope then
		RenderEditor()
	end
end)

TAC.Atlas:Listen("UI.Config.Result", "TAC.UI.Config.Result", MODE_DONE, function(Stage, Res)
	if not istable(Res) then
		return
	end

	TAC.UI.Toast(Res.Message or "Updated", tonumber(Res.Ok) == 1 and "success" or "error")
end)
