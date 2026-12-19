--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

local vgui = _G.vgui
local surface = _G.surface
local draw = _G.draw

local State = {
	Panel = nil,
	Scope = "server",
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

local function GetSections(ScopeData)
	local Sections = { }
	local Primitives = { }

	for Key, Entry in pairs(ScopeData or { }) do
		if istable(Entry) and Entry.T == "table" then
			table.insert(Sections, Key)
		elseif istable(Entry) then
			Primitives[Key] = Entry
		end
	end

	table.sort(Sections, function(A, B)
		return string.lower(A) < string.lower(B)
	end)

	if next(Primitives) ~= nil then
		table.insert(Sections, 1, "General")
	end

	return Sections, Primitives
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
		return string.lower(A) < string.lower(B)
	end)

	for _, Key in ipairs(Keys) do
		local Entry = TableData[Key]

		if not istable(Entry) or not Entry.T then
			continue
		end

		local FullPath = ClonePath(BasePath, Key)

		if Entry.T == "table" and istable(Entry.V) then
			local SubHeader = Scroll:Add("DPanel")
			SubHeader:Dock(TOP)
			SubHeader:SetTall(24)
			SubHeader:DockMargin(Depth * 10 + 4, 6, 4, 2)

			function SubHeader:Paint(W, H)
				draw.SimpleText(Key, "TAC.Tab", 2, H * 0.5, TAC.Theme.Get("Accent"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
				surface.SetDrawColor(TAC.Theme.Get("Border"))
				surface.DrawRect(0, H - 1, W, 1)
			end

			if MAP_SECTIONS[Key] then
				local AddBar = Scroll:Add("DPanel")
				AddBar:Dock(TOP)
				AddBar:SetTall(24)
				AddBar:DockMargin(Depth * 10 + 6, 2, 6, 4)
				AddBar.Paint = function() end

				local KeyInput = TAC.UI.CreateInput(AddBar, "Add key to " .. Key .. "...")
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

		local ParentKey = BasePath[#BasePath]
		local IsMapChild = ParentKey and MAP_SECTIONS[ParentKey]

		local Row = Scroll:Add("DPanel")
		Row:Dock(TOP)
		Row:SetTall(30)
		Row:DockMargin(Depth * 10 + 4, 2, 4, 2)

		function Row:Paint(W, H)
			TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
			draw.SimpleText(Key, "TAC.Body", 8, H * 0.5, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		local RightOffset = 6

		if IsMapChild then
			local DelBtn = TAC.UI.CreateButton(Row, "X", function()
				SendUpdate(FullPath, { T = "nil" })
			end, "danger")
			DelBtn:SetSize(22, 20)
			DelBtn:Dock(RIGHT)
			DelBtn:DockMargin(4, 5, 5, 5)
			RightOffset = 0
		end

		if Entry.T == "bool" then
			local Toggle = TAC.UI.CreateToggle(Row, tonumber(Entry.V) == 1, function(Val)
				SendUpdate(FullPath, { T = "bool", V = Val and 1 or 0 })
			end)
			Toggle:Dock(RIGHT)
			Toggle:DockMargin(4, 6, RightOffset, 6)
		elseif Entry.T == "number" and ENUM_OPTIONS[Key] and (Key == "Method" or ParentKey == "Alerts") then
			local Combo = vgui.Create("DComboBox", Row)
			Combo:Dock(RIGHT)
			Combo:SetWide(140)
			Combo:DockMargin(4, 3, RightOffset, 3)
			Combo:SetFont("TAC.Small")
			Combo:SetTextColor(TAC.Theme.Get("Text"))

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

			local function Commit()
				local Raw = Input:GetText()

				if Entry.T == "number" then
					local Num = tonumber(Raw)

					if not Num then
						TAC.UI.Toast("Expected a numeric value for " .. Key, "error")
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
	local Sections, Primitives = GetSections(ScopeData)

	if not State.SelectedSection then
		State.SelectedSection = Sections[1]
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

	local Header = Scroll:Add("DPanel")
	Header:Dock(TOP)
	Header:SetTall(30)
	Header:DockMargin(4, 4, 4, 4)

	function Header:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
		draw.SimpleText(string.format("%s  —  %s", string.upper(State.Scope), Sec), "TAC.Header", 10, H * 0.5, TAC.Theme.Get("Accent"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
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
	end

	if Sec == "General" then
		RenderFields(Scroll, Primitives, { }, 0)
	else
		local Node = ScopeData[Sec]

		if istable(Node) and Node.T == "table" and istable(Node.V) then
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
	local Sections = GetSections(ScopeData)
	local Query = IsValid(Panel.Search) and string.lower(string.Trim(Panel.Search:GetText())) or ""

	for _, Name in ipairs(Sections) do
		if #Query > 0 and not string.find(string.lower(Name), Query, 1, true) then
			continue
		end

		local Btn = Scroll:Add("DButton")
		Btn:Dock(TOP)
		Btn:SetTall(26)
		Btn:DockMargin(3, 3, 3, 0)
		Btn:SetText("")
		Btn.HoverFrac = 0

		function Btn:Paint(W, H)
			local Active = State.SelectedSection == Name
			self.HoverFrac = TAC.Theme.Lerp(self.HoverFrac, (self:IsHovered() or Active) and 1 or 0, 14)

			local Fill = TAC.Theme.LerpColor(self.HoverFrac, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
			local Border = Active and TAC.Theme.Get("Accent") or TAC.Theme.Get("Border")

			TAC.Theme.DrawBox(0, 0, W, H, Fill, Border)
			draw.SimpleText(Name, "TAC.Body", 8, H * 0.5, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		function Btn:DoClick()
			State.SelectedSection = Name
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
	TopBar:SetTall(28)
	TopBar:DockMargin(0, 0, 0, 6)
	TopBar.Paint = function() end

	local ServerBtn = TAC.UI.CreateButton(TopBar, "Server Config", function()
		State.Scope = "server"
		State.SelectedSection = nil
		RenderSections()
		RenderEditor()
	end)
	ServerBtn:Dock(LEFT)
	ServerBtn:SetWide(108)
	ServerBtn:DockMargin(0, 0, 4, 0)

	local OrigServerPaint = ServerBtn.Paint
	function ServerBtn:Paint(W, H)
		self.Variant = (State.Scope == "server") and "accent" or "default"
		OrigServerPaint(self, W, H)
	end

	local ClientBtn = TAC.UI.CreateButton(TopBar, "Client Config", function()
		State.Scope = "client"
		State.SelectedSection = nil
		RenderSections()
		RenderEditor()
	end)
	ClientBtn:Dock(LEFT)
	ClientBtn:SetWide(108)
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

	local SyncBtn = TAC.UI.CreateButton(TopBar, "Reload", function()
		TAC.Atlas:Send("UI.Config.Get")
	end)
	SyncBtn:Dock(RIGHT)
	SyncBtn:SetWide(62)
	SyncBtn:DockMargin(4, 0, 0, 0)

	local Search = TAC.UI.CreateInput(TopBar, "Search config sections...")
	Search:Dock(FILL)

	function Search:OnChange()
		RenderSections()
	end

	Parent.Search = Search

	-- Left sections list
	local Left = vgui.Create("DPanel", Parent)
	Left:Dock(LEFT)
	Left:SetWide(220)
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
