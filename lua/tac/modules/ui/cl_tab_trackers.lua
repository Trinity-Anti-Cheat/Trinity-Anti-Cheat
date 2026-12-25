--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

local vgui = _G.vgui
local surface = _G.surface
local draw = _G.draw
local player = _G.player
local util = _G.util
local CurTime = _G.CurTime
local SetClipboardText = _G.SetClipboardText

local CHUNK_LIMIT = 32768
local EDITOR_URL = "https://metastruct.github.io/lua_editor/"

local State = {
	Panel = nil,
	TargetSID = nil,
	NodeMap = { },
	CurrentFile = nil,
	CurrentScope = "GAME",
	Buffer = "",
	LoadedBytes = 0,
	TotalSize = 0,
	HasMore = false,
	Fetching = false,
	FetchStarted = 0,
	CopyWhenComplete = false,
	EditorReady = false,
	StatusText = "Select a player and Lua file from the node tree"
}

local function FormatSize(Bytes)
	Bytes = tonumber(Bytes) or 0

	if Bytes >= 1024 then
		return string.format("%.1f KB", Bytes / 1024)
	end

	return string.format("%i B", Bytes)
end

local function SetStatus(Message)
	State.StatusText = tostring(Message or "")
end

local function InitEditorBridge(HTML)
	if not IsValid(HTML) then
		return
	end

	HTML:QueueJavascript([[
		(function() {
			if (window.__tacHooked || !window.editor) return;
			window.__tacHooked = true;
			window.__tacHasMore = false;
			window.__tacLoadingMore = false;

			editor.setReadOnly(true);
			editor.setOption("scrollPastEnd", false);

			window.tacSetCode = function(payload) {
				if (!window.editor || !payload) return;
				window.__tacLoadingMore = false;
				window.__tacHasMore = !!payload.hasMore;

				var session = editor.getSession();
				var doc = session.getDocument();

				if (payload.append) {
					var lastRow = Math.max(0, doc.getLength() - 1);
					var lastLine = doc.getLine(lastRow) || "";
					doc.insert({ row: lastRow, column: lastLine.length }, payload.chunk || "");
				} else {
					doc.setValue(payload.chunk || "");
					editor.clearSelection();
					editor.gotoLine(1, 0, false);
					session.setScrollTop(0);
				}
			};

			editor.getSession().on("changeScrollTop", function() {
				if (!window.__tacHasMore || window.__tacLoadingMore) return;
				var lastVisible = editor.renderer.getLastVisibleRow();
				var totalRows = editor.getSession().getLength();
				if (totalRows > 0 && lastVisible >= totalRows - 6) {
					window.__tacLoadingMore = true;
					if (window.tacBridge && window.tacBridge.fetchMore) {
						window.tacBridge.fetchMore();
					}
				}
			});
		})();
	]])
end

local function PushEditorPayload(Chunk, Append)
	local Panel = State.Panel

	if not IsValid(Panel) or not IsValid(Panel.HTML) or not State.EditorReady then
		return
	end

	InitEditorBridge(Panel.HTML)

	local Payload = util.TableToJSON({
		chunk = Chunk or "",
		hasMore = State.HasMore,
		append = Append and true or false
	})

	if Payload then
		Payload = string.gsub(Payload, "\226\128\168", "\\u2028")
		Payload = string.gsub(Payload, "\226\128\169", "\\u2029")
		Panel.HTML:QueueJavascript("if (window.tacSetCode) { window.tacSetCode(" .. Payload .. "); }")
	end
end

local function RequestDirectory(Path, Scope, Node)
	if not State.TargetSID then
		return
	end

	State.NodeMap[Path] = Node

	TAC.Atlas:Send("UI.Tracker.List", {
		TargetSID = State.TargetSID,
		Path = Path,
		Scope = Scope or "GAME"
	})
end

local function RequestFileChunk(Path, Scope, Offset)
	if not State.TargetSID then
		return
	end

	if State.Fetching and (CurTime() - (State.FetchStarted or 0)) < 10 then
		return
	end

	State.Fetching = true
	State.FetchStarted = CurTime()

	if Offset == 0 then
		State.CurrentFile = Path
		State.CurrentScope = Scope or "GAME"
		State.Buffer = ""
		State.LoadedBytes = 0
		State.TotalSize = 0
		State.HasMore = false
		State.CopyWhenComplete = false
	end

	SetStatus(string.format("Fetching %s (offset %s) via Atlas...", Path, FormatSize(Offset)))

	TAC.Atlas:Send("UI.Tracker.Fetch", {
		TargetSID = State.TargetSID,
		Path = Path,
		Scope = Scope or "GAME",
		Offset = Offset,
		Limit = CHUNK_LIMIT
	})
end

local function StyleTreeNode(Node)
	if not IsValid(Node) then
		return
	end

	if IsValid(Node.Label) then
		Node.Label:SetFont("TAC.Small")
		Node.Label:SetTextColor(TAC.Theme.Get("Text"))
	end
end

local function PopulateTree(ParentNode, BasePath, Scope, Folders, Files)
	if not IsValid(ParentNode) then
		return
	end

	ParentNode:Clear()

	table.sort(Folders, function(A, B)
		return string.lower(A) < string.lower(B)
	end)

	table.sort(Files, function(A, B)
		return string.lower(A.Name or "") < string.lower(B.Name or "")
	end)

	for _, Dir in ipairs(Folders) do
		local FullPath = (#BasePath > 0) and (BasePath .. "/" .. Dir) or Dir
		local NodeScope = Scope

		if Dir == "[Runtime]" then
			NodeScope = "RUNTIME"
		elseif Dir == "[LUA VFS]" then
			NodeScope = "LUA"
		end

		local FolderNode = ParentNode:AddNode(Dir, "icon16/folder.png")
		StyleTreeNode(FolderNode)

		local Placeholder = FolderNode:AddNode("Loading...", "icon16/hourglass.png")
		StyleTreeNode(Placeholder)

		FolderNode.LoadedChildren = false
		FolderNode.DirPath = FullPath
		FolderNode.DirScope = NodeScope

		function FolderNode:DoClick()
			self:SetExpanded(not self:GetExpanded(), true)
		end

		local OrigExpand = FolderNode.SetExpanded
		function FolderNode:SetExpanded(Expand, Animated)
			OrigExpand(self, Expand, Animated)

			if Expand and not self.LoadedChildren then
				self.LoadedChildren = true
				RequestDirectory(self.DirPath, self.DirScope, self)
			end
		end
	end

	for _, FileEntry in ipairs(Files) do
		local Name = tostring(FileEntry.Name or "unknown.lua")
		local Size = tonumber(FileEntry.Size) or 0
		local FullPath = (#BasePath > 0) and (BasePath .. "/" .. Name) or Name

		local Label = string.format("%s  (%s)", Name, FormatSize(Size))
		local FileNode = ParentNode:AddNode(Label, "icon16/page_white_code.png")
		StyleTreeNode(FileNode)

		local function OpenThisFile()
			RequestFileChunk(FullPath, Scope, 0)
		end

		function FileNode:DoClick()
			OpenThisFile()
		end

		function FileNode:DoDoubleClick()
			OpenThisFile()
		end
	end

	ParentNode:SetExpanded(true, true)
end

local function ResetTree()
	local Panel = State.Panel

	if not IsValid(Panel) or not IsValid(Panel.Tree) then
		return
	end

	Panel.Tree:Clear()
	State.NodeMap = { }

	if not State.TargetSID then
		return
	end

	local Root = Panel.Tree:AddNode("Client ./lua/ (GAME)", "icon16/computer.png")
	StyleTreeNode(Root)
	Root:AddNode("Loading directories...", "icon16/hourglass.png")

	RequestDirectory("", "GAME", Root)
end

local function PopulatePlayerDropdown()
	local Panel = State.Panel

	if not IsValid(Panel) or not IsValid(Panel.PlayerSelect) then
		return
	end

	local Combo = Panel.PlayerSelect
	Combo:Clear()

	local SelectedIndex;
	local Index = 0

	for _, Ply in ipairs(player.GetAll()) do
		if IsValid(Ply) and not Ply:IsBot() then
			Index = Index + 1
			local SID = Ply:SteamID64()
			Combo:AddChoice(string.format("%s (%s)", Ply:Name(), SID), SID)

			if State.TargetSID == SID then
				SelectedIndex = Index
			end
		end
	end

	if SelectedIndex then
		Combo:ChooseOptionID(SelectedIndex)
	elseif Index == 0 then
		Combo:SetValue("No human players online")
	end
end

TAC.UI.RegisterTab("trackers", function(Parent)
	State.Panel = Parent
	State.EditorReady = false

	-- Top toolbar
	local Toolbar = vgui.Create("DPanel", Parent)
	Toolbar:Dock(TOP)
	Toolbar:SetTall(28)
	Toolbar:DockMargin(0, 0, 0, 6)
	Toolbar.Paint = function() end

	local PlayerSelect = vgui.Create("DComboBox", Toolbar)
	PlayerSelect:Dock(LEFT)
	PlayerSelect:SetWide(240)
	PlayerSelect:SetValue("Select target player...")
	PlayerSelect:SetFont("TAC.Body")
	PlayerSelect:SetTextColor(TAC.Theme.Get("Text"))

	function PlayerSelect:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
	end

	function PlayerSelect:OnSelect(_, _, Data)
		if Data and Data ~= State.TargetSID then
			State.TargetSID = Data
			ResetTree()
		end
	end

	Parent.PlayerSelect = PlayerSelect

	local RefreshBtn = TAC.UI.CreateButton(Toolbar, "Refresh", function()
		PopulatePlayerDropdown()
		ResetTree()
	end)
	RefreshBtn:Dock(LEFT)
	RefreshBtn:SetWide(66)
	RefreshBtn:DockMargin(4, 0, 0, 0)

	local CopyAllBtn = TAC.UI.CreateButton(Toolbar, "Copy All", function()
		if not State.CurrentFile or #State.Buffer == 0 then
			TAC.UI.Toast("No Lua file loaded yet", "error")
			return
		end

		if not State.HasMore then
			SetClipboardText(State.Buffer)
			TAC.UI.Toast(string.format("Copied entire file (%s) to clipboard", FormatSize(#State.Buffer)), "success")
			return
		end

		State.CopyWhenComplete = true
		TAC.UI.Toast("Fetching remaining chunks before copying...", "info")
		RequestFileChunk(State.CurrentFile, State.CurrentScope, State.LoadedBytes)
	end, "accent")
	CopyAllBtn:Dock(RIGHT)
	CopyAllBtn:SetWide(78)
	CopyAllBtn:DockMargin(4, 0, 0, 0)

	local LoadMoreBtn = TAC.UI.CreateButton(Toolbar, "Fetch +32KB", function()
		if not State.CurrentFile then
			TAC.UI.Toast("Select a Lua file first", "error")
			return
		end

		if not State.HasMore then
			TAC.UI.Toast("Entire file is already loaded", "info")
			return
		end

		RequestFileChunk(State.CurrentFile, State.CurrentScope, State.LoadedBytes)
	end)
	LoadMoreBtn:Dock(RIGHT)
	LoadMoreBtn:SetWide(88)
	LoadMoreBtn:DockMargin(4, 0, 0, 0)

	-- Left pane: Node-based folder system
	local Left = vgui.Create("DPanel", Parent)
	Left:Dock(LEFT)
	Left:SetWide(245)
	Left:DockMargin(0, 0, 6, 0)
	Left:DockPadding(3, 3, 3, 3)

	function Left:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
	end

	local Tree = vgui.Create("DTree", Left)
	Tree:Dock(FILL)
	Tree:SetIndentSize(12)
	Tree.Paint = function() end
	TAC.Theme.StyleScrollBar(Tree:GetVBar())
	Parent.Tree = Tree

	-- Right pane: MetaStruct lua_editor DHTML shell + status bar
	local Right = vgui.Create("DPanel", Parent)
	Right:Dock(FILL)
	Right:DockPadding(1, 1, 1, 1)

	function Right:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
	end

	local StatusBar = vgui.Create("DPanel", Right)
	StatusBar:Dock(BOTTOM)
	StatusBar:SetTall(22)

	function StatusBar:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Surface"), TAC.Theme.Get("Border"))
		draw.SimpleText(State.StatusText, "TAC.Small", 8, H * 0.5, TAC.Theme.Get("Text"), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		local RightLabel = "GLua  |  32KB chunk limit"

		if State.CurrentFile then			
			local MoreHint = "  (complete)"
			
			if State.Fetching then
				MoreHint = "  (fetching...)"
			elseif State.HasMore then
				MoreHint = "  (scroll bottom for more)"
			end
			
			RightLabel = string.format("%s / %s%s", FormatSize(State.LoadedBytes), FormatSize(State.TotalSize), MoreHint)
		end

		draw.SimpleText(RightLabel, "TAC.Small", W - 8, H * 0.5, TAC.Theme.Get("TextMuted"), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	local HTML = vgui.Create("DHTML", Right)
	HTML:Dock(FILL)

	HTML:AddFunction("tacBridge", "fetchMore", function()
		if State.CurrentFile and State.HasMore and not State.Fetching then
			RequestFileChunk(State.CurrentFile, State.CurrentScope, State.LoadedBytes)
		end
	end)

	function HTML:OnFinishLoadingDocument()
		State.EditorReady = true
		InitEditorBridge(self)

		if State.CurrentFile and #State.Buffer > 0 then
			PushEditorPayload(State.Buffer, false)
		else
			PushEditorPayload("-- Trinity Anti-Cheat Lua Tracker\n-- Expand a folder on the left and click any Lua file to inspect it.\n", false)
		end
	end

	HTML:OpenURL(EDITOR_URL)

	Parent.HTML = HTML

	function Parent:SelectPlayer(SID)
		State.TargetSID = SID
		PopulatePlayerDropdown()
		ResetTree()
	end

	function Parent:OnTabSelected()
		PopulatePlayerDropdown()
	end

	PopulatePlayerDropdown()
end)

TAC.Atlas:Listen("UI.Tracker.List.Result", "TAC.UI.Tracker.ListResult", MODE_DONE, function(Stage, Res)
	if not istable(Res) then
		return
	end

	if Res.Error then
		TAC.UI.Toast(Res.Error, "error")
		return
	end

	local Path = tostring(Res.Path or "")
	local Node = State.NodeMap[Path]

	if IsValid(Node) then
		PopulateTree(Node, Path, Res.Scope or "GAME", Res.Folders or { }, Res.Files or { })
	end
end)

TAC.Atlas:Listen("UI.Tracker.Fetch.Result", "TAC.UI.Tracker.FetchResult", MODE_DONE, function(Stage, Res)
	State.Fetching = false

	if not istable(Res) then
		return
	end

	if Res.Error then
		State.CopyWhenComplete = false
		SetStatus("Error: " .. tostring(Res.Error))
		TAC.UI.Toast(Res.Error, "error")
		return
	end

	local Chunk = tostring(Res.Chunk or "")
	local Offset = tonumber(Res.Offset) or 0
	local Append = Offset > 0

	if Append then
		State.Buffer = State.Buffer .. Chunk
	else
		State.Buffer = Chunk
	end

	State.LoadedBytes = #State.Buffer
	State.TotalSize = tonumber(Res.TotalSize) or State.LoadedBytes
	State.HasMore = tonumber(Res.HasMore) == 1

	SetStatus(State.CurrentFile or "Loaded")
	PushEditorPayload(Chunk, Append)

	if State.CopyWhenComplete then
		if State.HasMore and #Chunk > 0 and State.LoadedBytes < State.TotalSize then
			RequestFileChunk(State.CurrentFile, State.CurrentScope, State.LoadedBytes)
		else
			State.CopyWhenComplete = false
			SetClipboardText(State.Buffer)
			TAC.UI.Toast(string.format("Copied entire file (%s) to clipboard", FormatSize(#State.Buffer)), "success")
		end
	end
end)
