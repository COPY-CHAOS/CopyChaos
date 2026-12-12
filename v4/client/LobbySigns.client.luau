--!strict
local root = game:GetService("ReplicatedStorage"):WaitForChild("CopyChaos")
local match = root:WaitForChild("MatchAction")
local config = require(root.Shared.MatchConfig)
local lobby = workspace:WaitForChild("Lobby")
local gallery = lobby:WaitForChild("SpectatorDeck")
local amber = Color3.fromRGB(255,203,113)
local aqua = Color3.fromRGB(116,255,239)

local function sign(board: Instance, face: Enum.NormalId, text: string, color: Color3): TextLabel
	local surface = Instance.new("SurfaceGui")
	surface.Name = "Wayfinding"
	surface.Face = face
	surface.LightInfluence = 0
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 32
	surface.Parent = board
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(0.93,0.74)
	title.Position = UDim2.fromScale(0.035,0.13)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = color
	title.Text = text
	title.Parent = surface
	return title
end

sign(gallery:WaitForChild("WatchSign"),Enum.NormalId.Front,"MATCH OVERLOOK",amber)
local live = sign(gallery:WaitForChild("LiveSign"),Enum.NormalId.Front,"",amber)
local function refresh()
	local id = match:GetAttribute("Map")
	if match:GetAttribute("Phase")=="Active" and id and config.Names[id] then
		-- Looking down the ramp toward +Z, the original is on the right.
		local name = string.upper(config.Names[id])
		live.Text = if id=="Arena" then "LIVE   /   "..name.."   >>" else "<<   LIVE   /   "..name
	else
		live.Text = "SKYBOX   /   NEXT MATCH SOON"
	end
end
match:GetAttributeChangedSignal("Phase"):Connect(refresh)
match:GetAttributeChangedSignal("Map"):Connect(refresh)
refresh()
local court = lobby:WaitForChild("LaunchCourt")
sign(court:WaitForChild("EntrySign"),Enum.NormalId.Back,"JOIN MATCH",aqua)
sign(court:WaitForChild("EntrySign"),Enum.NormalId.Front,"RETURN TO PLAZA",aqua)
sign(court:WaitForChild("CourtSign"),Enum.NormalId.Back,"MATCHMAKING",aqua)
