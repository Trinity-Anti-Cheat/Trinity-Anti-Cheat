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
	CopyWhenComplete = false,
	VSCodeWebMode = false
}

local VSCODE_SHELL_HTML = [[
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8" />
<style>
* { box-sizing: border-box; margin: 0; padding: 0; }
html, body {
	width: 100%; height: 100%; overflow: hidden;
	background: #1e1e1e; color: #d4d4d4;
	font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
	display: flex; flex-direction: column;
}
.vsc-tabs {
	height: 30px; background: #252526; border-bottom: 1px solid #141414;
	display: flex; align-items: center; padding: 0 8px; gap: 8px; flex-shrink: 0;
}
.vsc-tab {
	height: 30px; padding: 0 12px; background: #1e1e1e;
	border-top: 2px solid #e1011a; color: #ffffff;
	font-size: 12px; display: flex; align-items: center; gap: 6px;
}
.vsc-badge {
	font-size: 10px; color: #9cdcfe; background: #2d2d30;
	padding: 1px 5px; border-radius: 2px;
}
.vsc-crumb {
	height: 22px; background: #1e1e1e; border-bottom: 1px solid #2b2b2b;
	padding: 0 12px; font-size: 11px; color: #969696;
	display: flex; align-items: center; justify-content: space-between; flex-shrink: 0;
}
.vsc-body {
	flex: 1; display: flex; overflow: hidden; position: relative;
}
.vsc-activity {
	width: 34px; background: #252526; border-right: 1px solid #141414;
	display: flex; flex-direction: column; align-items: center; padding-top: 8px; gap: 12px;
	color: #858585; font-size: 13px; user-select: none; flex-shrink: 0;
}
.vsc-activity .active { color: #ffffff; border-left: 2px solid #e1011a; width: 100%; text-align: center; }
.vsc-editor {
	flex: 1; overflow: auto; font-family: Consolas, "Courier New", monospace;
	font-size: 12px; line-height: 18px; padding: 6px 0;
}
.vsc-editor::-webkit-scrollbar { width: 10px; height: 10px; }
.vsc-editor::-webkit-scrollbar-track { background: #1a1a1a; }
.vsc-editor::-webkit-scrollbar-thumb { background: #e1011a; }
.vsc-line { display: flex; padding: 0 12px 0 0; white-space: pre; }
.vsc-line:hover { background: #262626; }
.vsc-ln {
	width: 48px; text-align: right; padding-right: 12px;
	color: #6e7681; user-select: none; flex-shrink: 0;
}
.vsc-code { flex: 1; tab-size: 4; }
.vsc-more {
	margin: 10px 16px; padding: 6px 12px; background: #252526;
	border: 1px solid #3c3c3c; color: #cccccc; font-size: 11px;
	cursor: pointer; display: inline-block;
}
.vsc-more:hover { border-color: #e1011a; color: #ffffff; }
.vsc-status {
	height: 22px; background: #181818; border-top: 1px solid #2b2b2b;
	display: flex; align-items: center; justify-content: space-between;
	padding: 0 10px; font-size: 11px; color: #bbbbbb; flex-shrink: 0;
}
.vsc-status .accent { color: #ff4d5a; font-weight: 600; }
.tok-kw { color: #c586c0; }
.tok-str { color: #ce9178; }
.tok-com { color: #6a9955; }
.tok-num { color: #b5cea8; }
.tok-fn { color: #dcdcaa; }
</style>
</head>
<body>
	<div class="vsc-tabs">
		<div class="vsc-tab"><span class="vsc-badge">LUA</span><span id="tabName">vscode.dev shell</span></div>
	</div>
	<div class="vsc-crumb">
		<span id="crumbPath">Select a player and Lua file from the node tree</span>
		<span id="chunkBadge">32KB max chunk</span>
	</div>
	<div class="vsc-body">
		<div class="vsc-activity">
			<div class="active" title="Explorer">{}</div>
			<div title="Search">?</div>
		</div>
		<div id="editor" class="vsc-editor">
			<div style="padding:18px;color:#858585;font-family:Segoe UI,sans-serif;font-size:12px;">
				Trinity Anti-Cheat — VS Code Inspector Shell (vscode.dev)<br/><br/>
				Expand any folder node on the left to browse a player's Lua files.<br/>
				Files stream in 32KB chunks via Atlas; scroll to the bottom to fetch the next chunk.
			</div>
		</div>
	</div>
	<div class="vsc-status">
		<span id="statusLeft"><span class="accent">vscode.dev</span> &nbsp;|&nbsp; Ready</span>
		<span id="statusRight">Lua &nbsp;|&nbsp; UTF-8</span>
	</div>
<script>
var currentLine = 0;
var hasMore = false;
var loadingMore = false;
var kwSet = {
	"and":1,"break":1,"do":1,"else":1,"elseif":1,"end":1,"false":1,"for":1,
	"function":1,"goto":1,"if":1,"in":1,"local":1,"nil":1,"not":1,"or":1,
	"repeat":1,"return":1,"then":1,"true":1,"until":1,"while":1,"continue":1
};

function esc(s) {
	return s.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;");
}

function highlightLua(line) {
	var commentIdx = line.indexOf("--");
	var code = commentIdx >= 0 ? line.slice(0, commentIdx) : line;
	var comment = commentIdx >= 0 ? line.slice(commentIdx) : "";
	var out = esc(code).replace(/"([^"\\]|\\.)*"|'([^'\\]|\\.)*'/g, function(m) {
		return '<span class="tok-str">' + m + '</span>';
	});
	out = out.replace(/\b(\d+(?:\.\d+)?)\b/g, '<span class="tok-num">$1</span>');
	out = out.replace(/\b([A-Za-z_][A-Za-z0-9_]*)\b/g, function(m) {
		return kwSet[m] ? '<span class="tok-kw">' + m + '</span>' : m;
	});
	if (comment) {
		out += '<span class="tok-com">' + esc(comment) + '</span>';
	}
	return out;
}

function renderLines(text, append) {
	var ed = document.getElementById("editor");
	var prevBtn = document.getElementById("loadMoreBanner");
	if (prevBtn) prevBtn.remove();
	if (!append) {
		ed.innerHTML = "";
		currentLine = 0;
		ed.scrollTop = 0;
	}
	var lines = text.split("\n");
	var frag = document.createDocumentFragment();
	for (var i = 0; i < lines.length; i++) {
		currentLine++;
		var row = document.createElement("div");
		row.className = "vsc-line";
		row.innerHTML = '<span class="vsc-ln">' + currentLine + '</span><span class="vsc-code">' + highlightLua(lines[i]) + '</span>';
		frag.appendChild(row);
	}
	ed.appendChild(frag);
	if (hasMore) {
		var btn = document.createElement("div");
		btn.id = "loadMoreBanner";
		btn.className = "vsc-more";
		btn.textContent = "Scroll to bottom or click to fetch next 32KB chunk via Atlas...";
		btn.onclick = function() { triggerFetchMore(); };
		ed.appendChild(btn);
	}
}

function triggerFetchMore() {
	if (!hasMore || loadingMore) return;
	loadingMore = true;
	document.getElementById("statusLeft").innerHTML = '<span class="accent">Atlas</span> &nbsp;|&nbsp; Fetching next 32KB chunk...';
	if (window.tacBridge && window.tacBridge.fetchMore) {
		window.tacBridge.fetchMore();
	}
}

window.tacSetCode = function(payload) {
	loadingMore = false;
	hasMore = !!payload.hasMore;
	var parts = (payload.path || "").split("/");
	document.getElementById("tabName").textContent = parts[parts.length - 1] || "file.lua";
	document.getElementById("crumbPath").textContent = payload.path || "";
	var kbLoaded = (payload.loaded / 1024).toFixed(1);
	var kbTotal = (payload.total / 1024).toFixed(1);
	document.getElementById("chunkBadge").textContent = kbLoaded + " / " + kbTotal + " KB";
	document.getElementById("statusLeft").innerHTML = '<span class="accent">vscode.dev</span> &nbsp;|&nbsp; Loaded ' + kbLoaded + ' KB of ' + kbTotal + ' KB';
	renderLines(payload.chunk || "", !!payload.append);
};

window.tacSetStatus = function(payload) {
	loadingMore = false;
	var msg = (payload && typeof payload === "object") ? (payload.msg || "") : String(payload || "");
	document.getElementById("statusLeft").innerHTML = '<span class="accent">vscode.dev</span> &nbsp;|&nbsp; ' + esc(msg);
};

document.getElementById("editor").addEventListener("scroll", function(e) {
	var el = e.target;
	if (hasMore && !loadingMore && (el.scrollTop + el.clientHeight >= el.scrollHeight - 48)) {
		triggerFetchMore();
	}
});
</script>
</body>
</html>
]]

local function FormatSize(Bytes)
	Bytes = tonumber(Bytes) or 0

	if Bytes >= 1024 then
		return string.format("%.1f KB", Bytes / 1024)
	end

	return string.format("%i B", Bytes)
end

local function PushEditorPayload(Chunk, Append)
	local Panel = State.Panel

	if not IsValid(Panel) or not IsValid(Panel.HTML) or State.VSCodeWebMode then
		return
	end

	local Payload = util.TableToJSON({
		path = State.CurrentFile or "",
		chunk = Chunk or "",
		loaded = State.LoadedBytes,
		total = State.TotalSize,
		hasMore = State.HasMore,
		append = Append and true or false
	})

	if Payload then
		Panel.HTML:Call("window.tacSetCode(" .. Payload .. ");")
	end
end

local function PushEditorStatus(Message)
	local Panel = State.Panel

	if not IsValid(Panel) or not IsValid(Panel.HTML) or State.VSCodeWebMode then
		return
	end

	local Encoded = util.TableToJSON({
		msg = tostring(Message or "")
	})

	if Encoded then
		Panel.HTML:Call("window.tacSetStatus(" .. Encoded .. ");")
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

	PushEditorStatus(string.format("Requesting %s (offset %s)...", Path, FormatSize(Offset)))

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
			if State.VSCodeWebMode and IsValid(State.Panel) and IsValid(State.Panel.HTML) then
				State.VSCodeWebMode = false
				State.Panel.HTML:SetHTML(VSCODE_SHELL_HTML)
			end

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

	local VSCodeBtn = TAC.UI.CreateButton(Toolbar, "vscode.dev", function(Btn)
		if not IsValid(Parent.HTML) then
			return
		end

		State.VSCodeWebMode = not State.VSCodeWebMode

		if State.VSCodeWebMode then
			Btn.Label = "Live Shell"
			Parent.HTML:OpenURL("https://vscode.dev/")
			TAC.UI.Toast("Opened https://vscode.dev/ shell", "info")
		else
			Btn.Label = "vscode.dev"
			Parent.HTML:SetHTML(VSCODE_SHELL_HTML)
			timer.Simple(0.15, function()
				if State.CurrentFile and #State.Buffer > 0 then
					PushEditorPayload(State.Buffer, false)
				end
			end)
		end
	end)
	VSCodeBtn:Dock(RIGHT)
	VSCodeBtn:SetWide(84)
	VSCodeBtn:DockMargin(4, 0, 0, 0)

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

	-- Right pane: VS Code (vscode.dev) DHTML shell
	local Right = vgui.Create("DPanel", Parent)
	Right:Dock(FILL)
	Right:DockPadding(1, 1, 1, 1)

	function Right:Paint(W, H)
		TAC.Theme.DrawBox(0, 0, W, H, TAC.Theme.Get("Well"), TAC.Theme.Get("Border"))
	end

	local HTML = vgui.Create("DHTML", Right)
	HTML:Dock(FILL)
	HTML:SetHTML(VSCODE_SHELL_HTML)

	HTML:AddFunction("tacBridge", "fetchMore", function()
		if State.CurrentFile and State.HasMore and not State.Fetching then
			RequestFileChunk(State.CurrentFile, State.CurrentScope, State.LoadedBytes)
		end
	end)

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
		PushEditorStatus("Error: " .. tostring(Res.Error))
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

	PushEditorPayload(Chunk, Append)

	if State.CopyWhenComplete then
		if State.HasMore then
			RequestFileChunk(State.CurrentFile, State.CurrentScope, State.LoadedBytes)
		else
			State.CopyWhenComplete = false
			SetClipboardText(State.Buffer)
			TAC.UI.Toast(string.format("Copied entire file (%s) to clipboard", FormatSize(#State.Buffer)), "success")
		end
	end
end)
