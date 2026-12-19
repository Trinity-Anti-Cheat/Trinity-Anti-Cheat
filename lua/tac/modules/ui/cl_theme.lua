--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

local surface = _G.surface
local draw = _G.draw
local vgui = _G.vgui
local file = _G.file
local util = _G.util
local Color = _G.Color
local Lerp = _G.Lerp
local FrameTime = _G.FrameTime

TAC.Theme = {
	File = "trinity/ui_theme.json",
	Animations = true,
	ActivePreset = "Trinity Crimson",

	Keys = {
		{ Key = "Accent", Label = "Accent" },
		{ Key = "Background", Label = "Frame Background" },
		{ Key = "Surface", Label = "Panel Surface" },
		{ Key = "Well", Label = "Inset Well" },
		{ Key = "Border", Label = "Border" },
		{ Key = "Text", Label = "Primary Text" },
		{ Key = "TextMuted", Label = "Muted Text" }
	},

	Presets = {
		["Trinity Crimson"] = {
			Accent = { 225, 1, 26 },
			Background = { 22, 22, 22 },
			Surface = { 32, 32, 32 },
			Well = { 16, 16, 16 },
			Border = { 50, 50, 50 },
			Text = { 235, 235, 235 },
			TextMuted = { 155, 155, 155 }
		},
		["Ocean Blue"] = {
			Accent = { 51, 153, 255 },
			Background = { 18, 22, 28 },
			Surface = { 26, 32, 42 },
			Well = { 13, 16, 22 },
			Border = { 46, 56, 72 },
			Text = { 235, 240, 248 },
			TextMuted = { 145, 160, 180 }
		},
		["Emerald Matrix"] = {
			Accent = { 46, 204, 113 },
			Background = { 18, 24, 20 },
			Surface = { 26, 35, 29 },
			Well = { 13, 18, 15 },
			Border = { 44, 62, 50 },
			Text = { 232, 245, 236 },
			TextMuted = { 145, 170, 152 }
		},
		["Amber Gold"] = {
			Accent = { 245, 178, 45 },
			Background = { 24, 22, 19 },
			Surface = { 34, 31, 26 },
			Well = { 17, 15, 13 },
			Border = { 58, 52, 42 },
			Text = { 242, 238, 228 },
			TextMuted = { 168, 158, 140 }
		},
		["Violet"] = {
			Accent = { 162, 89, 255 },
			Background = { 22, 19, 28 },
			Surface = { 32, 27, 41 },
			Well = { 15, 13, 20 },
			Border = { 54, 46, 70 },
			Text = { 240, 235, 248 },
			TextMuted = { 160, 150, 178 }
		},
		["Monochrome"] = {
			Accent = { 210, 210, 210 },
			Background = { 20, 20, 20 },
			Surface = { 30, 30, 30 },
			Well = { 14, 14, 14 },
			Border = { 52, 52, 52 },
			Text = { 240, 240, 240 },
			TextMuted = { 150, 150, 150 }
		}
	},

	Colors = { },

	Status = {
		Success = Color(66, 205, 108),
		Warning = Color(245, 184, 58),
		Danger = Color(225, 45, 58),
		Info = Color(72, 162, 255)
	}
}

local function ToColor(Tuple)
	if istable(Tuple) then
		return Color(
			tonumber(Tuple[1] or Tuple.r) or 255,
			tonumber(Tuple[2] or Tuple.g) or 255,
			tonumber(Tuple[3] or Tuple.b) or 255,
			255
		)
	end

	return Color(255, 255, 255)
end

function TAC.Theme.ApplyPreset(Name, Save)
	local Preset = TAC.Theme.Presets[Name]

	if not Preset then
		return false
	end

	TAC.Theme.ActivePreset = Name

	for Key, Tuple in pairs(Preset) do
		TAC.Theme.Colors[Key] = ToColor(Tuple)
	end

	if Save then
		TAC.Theme.Save()
	end

	return true
end

function TAC.Theme.Get(Key, Alpha)
	local Base = TAC.Theme.Colors[Key] or Color(255, 255, 255)

	if Alpha then
		return Color(Base.r, Base.g, Base.b, Alpha)
	end

	return Base
end

function TAC.Theme.SetColor(Key, Col)
	if not Col then
		return
	end

	TAC.Theme.Colors[Key] = Color(Col.r, Col.g, Col.b, 255)
	TAC.Theme.ActivePreset = "Custom"
end

function TAC.Theme.Save()
	local Serialized = {
		Preset = TAC.Theme.ActivePreset,
		Animations = TAC.Theme.Animations,
		Colors = { }
	}

	for _, Item in ipairs(TAC.Theme.Keys) do
		local Col = TAC.Theme.Colors[Item.Key]

		if Col then
			Serialized.Colors[Item.Key] = { Col.r, Col.g, Col.b }
		end
	end

	file.CreateDir(string.GetPathFromFilename(TAC.Theme.File))
	file.Write(TAC.Theme.File, util.TableToJSON(Serialized, true) or "{}")
end

function TAC.Theme.Load()
	TAC.Theme.ApplyPreset("Trinity Crimson", false)

	if not file.Exists(TAC.Theme.File, "DATA") then
		return
	end

	local Raw = file.Read(TAC.Theme.File, "DATA")

	if not Raw or #Raw == 0 then
		return
	end

	local Parsed = util.JSONToTable(Raw)

	if not istable(Parsed) then
		return
	end

	if Parsed.Animations ~= nil then
		TAC.Theme.Animations = tobool(Parsed.Animations)
	end

	if isstring(Parsed.Preset) then
		TAC.Theme.ActivePreset = Parsed.Preset
	end

	if istable(Parsed.Colors) then
		for _, Item in ipairs(TAC.Theme.Keys) do
			if Parsed.Colors[Item.Key] then
				TAC.Theme.Colors[Item.Key] = ToColor(Parsed.Colors[Item.Key])
			end
		end
	end
end

function TAC.Theme.Reset()
	TAC.Theme.Animations = true
	TAC.Theme.ApplyPreset("Trinity Crimson", true)
end

function TAC.Theme.Lerp(Current, Target, Speed)
	if not TAC.Theme.Animations then
		return Target
	end

	return Lerp(math.min(1, FrameTime() * (Speed or 12)), Current, Target)
end

function TAC.Theme.LerpColor(Fraction, From, To)
	return Color(
		Lerp(Fraction, From.r, To.r),
		Lerp(Fraction, From.g, To.g),
		Lerp(Fraction, From.b, To.b),
		Lerp(Fraction, From.a or 255, To.a or 255)
	)
end

function TAC.Theme.CreateFonts()
	surface.CreateFont("TAC.Title", {
		font = "Tahoma",
		size = 15,
		weight = 700,
		antialias = true
	})

	surface.CreateFont("TAC.Tab", {
		font = "Tahoma",
		size = 13,
		weight = 600,
		antialias = true
	})

	surface.CreateFont("TAC.Header", {
		font = "Tahoma",
		size = 15,
		weight = 700,
		antialias = true
	})

	surface.CreateFont("TAC.Body", {
		font = "Tahoma",
		size = 13,
		weight = 500,
		antialias = true
	})

	surface.CreateFont("TAC.Small", {
		font = "Tahoma",
		size = 11,
		weight = 500,
		antialias = true
	})

	surface.CreateFont("TAC.Mono", {
		font = "Consolas",
		size = 12,
		weight = 400,
		antialias = true
	})
end

function TAC.Theme.DrawBox(X, Y, W, H, Fill, Border)
	surface.SetDrawColor(Fill)
	surface.DrawRect(X, Y, W, H)

	if Border then
		surface.SetDrawColor(Border)
		surface.DrawOutlinedRect(X, Y, W, H, 1)
	end
end

function TAC.Theme.StyleScrollBar(VBar)
	if not IsValid(VBar) then
		return
	end

	VBar:SetWide(10)
	VBar:SetHideButtons(true)

	function VBar:Paint(W, H)
		surface.SetDrawColor(TAC.Theme.Get("Well"))
		surface.DrawRect(2, 0, W - 4, H)
	end

	function VBar.btnGrip:Paint(W, H)
		local Col = self:IsHovered() and TAC.Theme.Get("Accent") or TAC.Theme.Get("Accent", 215)
		surface.SetDrawColor(Col)
		surface.DrawRect(2, 2, W - 4, math.max(12, H - 4))
	end
end

TAC.Theme.Load()
TAC.Theme.CreateFonts()
