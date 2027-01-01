--!strict
-- In-game attribution for the free community assets used in the lobby UI and
-- the harbor scenery, plus the original audio made for this game. Required by
-- the Creator Store licenses of those assets. Lobby only.
local Players = game:GetService("Players")
local p = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "Credits"
gui.DisplayOrder = 6
gui.ResetOnSpawn = false
gui.Parent = p:WaitForChild("PlayerGui")
local U = require(script.Parent.Style)

local panel
local trigger

local function refresh()
	if not trigger or not panel then return end
	local inLobby = p:GetAttribute("InCopyChaosLobby") == true
	trigger.Visible = inLobby and not panel.Visible
	if not inLobby then panel.Visible = false end
end

local function closePanel()
	if panel then panel.Visible = false end
	refresh()
end

local function openPanel()
	if panel then panel.Visible = true end
	if trigger then trigger.Visible = false end
end

panel = U.panel(gui, "CreditsPanel", "Credits", 520, 400, closePanel)
panel.Visible = false

local scroll = Instance.new("ScrollingFrame")
scroll.Name = "Body"
scroll.Position = UDim2.fromOffset(16, 52)
scroll.Size = UDim2.fromOffset(488, 328)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 5
scroll.Parent = panel

local lines = table.concat({
	"COPY CHAOS — an original Roblox party game.",
	"Built with Roblox Studio. All game systems are written by the team.",
	"",
	"AUDIO",
	"Original chiptune SFX and lobby theme, written and synthesized for this game (CC0).",
	"Engine-bundled sounds used until the uploaded ids are in SoundBank.luau.",
	"",
	"THIRD-PARTY FREE ASSETS (ROBLOX CREATOR STORE)",
	"",
	"UI ICONS",
	"Cartoon Red Gift Box Icon — ClermontPixelCo",
	"Gold Cup — BubbleDevelopment",
	"Music Note Icon — TwentyTwoPilots",
	"Speaker 3 Volume icon, transparent and paintable — Czlopek",
	"Guide — Tigrin_adm",
	"Clouds — Djshe068",
	"Play — Pedruu18gk",
	"Shop — GBGBI1",
	"Settings — sunt_Iulian6",
	"Coin — ClermontPixelCo",
	"",
	"HARBOR SCENERY",
	"Fountain and greenery — NatePlayzlm",
	"Shop canopies — ub_bey07",
	"Palm trees — MortySmith609",
	"Cafe tables — plzcometobrasil",
	"Gate trophies — FlashmWBlitz31403",
	"Potted plants — ulrichnathanowen",
	"Streetlights — ItsLassie",
	"Trees — Blank_Block1",
	"Bench meshes — dvwadgawjdwad",
	"",
	"Fonts: Roblox platform fonts. Thank you to every creator above.",
}, "\n")

local body = U.label(scroll, lines, 0, 0, 476, 100, 15)
body.TextXAlignment = Enum.TextXAlignment.Left
body.TextYAlignment = Enum.TextYAlignment.Top
local lineCount = select(2, lines:gsub("\n", "\n")) + 1
local textHeight = lineCount * 21 + 12
body.Size = UDim2.fromOffset(476, textHeight)
scroll.CanvasSize = UDim2.fromOffset(0, textHeight + 10)

trigger = U.button(gui, "CreditsButton", "CREDITS", 16, 0, 110, 32, U.blue, openPanel)
trigger.AnchorPoint = Vector2.new(0, 1)
trigger.Position = UDim2.new(0, 16, 1, -16)
trigger.Visible = false

p:GetAttributeChangedSignal("InCopyChaosLobby"):Connect(refresh)
refresh()
