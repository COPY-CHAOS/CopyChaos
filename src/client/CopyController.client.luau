--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CopyHud = require(script.Parent.CopyHud)
local shared = ReplicatedStorage:WaitForChild("CopyChaos"):WaitForChild("Shared")
local CopyConfig = require(shared:WaitForChild("CopyConfig") :: ModuleScript)

local REFRESH_INTERVAL = 0.15
local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local highlight = Instance.new("Highlight")
highlight.Name = "CopyChaosSelection"
highlight.FillColor = Color3.fromRGB(90, 238, 221)
highlight.FillTransparency = 0.68
highlight.OutlineColor = Color3.fromRGB(204, 255, 249)
highlight.DepthMode = Enum.HighlightDepthMode.Occluded
highlight.Enabled = false
highlight.Parent = workspace

local selectedPlayer: Player? = nil
local selectedCharacter: Model? = nil

local function getLiveCharacter(player: Player): (Model?, BasePart?)
	local character = player.Character
	if player.Parent ~= Players or not character or not character:IsDescendantOf(workspace) then
		return nil, nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil, nil
	end

	return character, root
end

local function getNearbyCharacter(player: Player, origin: Vector3): Model?
	if player == localPlayer then
		return nil
	end

	local character, root = getLiveCharacter(player)
	if root and (root.Position - origin).Magnitude <= CopyConfig.SelectionRange then
		return character
	end
	return nil
end

local function setSelection(player: Player?, character: Model?)
	selectedPlayer = player
	selectedCharacter = character
	highlight.Adornee = character
	highlight.Enabled = character ~= nil
end

local function collectNearby(): { Player }
	local nearby: { Player } = {}
	local _, localRoot = getLiveCharacter(localPlayer)
	local selectionIsCurrent = false
	if localRoot then
		for _, player in Players:GetPlayers() do
			local character = getNearbyCharacter(player, localRoot.Position)
			if character then
				table.insert(nearby, player)
				if player == selectedPlayer and character == selectedCharacter then
					selectionIsCurrent = true
				end
			end
		end
	end

	if selectedPlayer and not selectionIsCurrent then
		setSelection(nil, nil)
	end

	-- Keep button positions stable while nearby players move.
	table.sort(nearby, function(first, second)
		return first.Name < second.Name
	end)
	return nearby
end

local hud = CopyHud.mount(playerGui)

local function refresh()
	local nearby = collectNearby()
	hud.render(nearby, selectedPlayer)
end

hud.onSelect(function(player)
	local _, localRoot = getLiveCharacter(localPlayer)
	if localRoot then
		local character = getNearbyCharacter(player, localRoot.Position)
		if character then
			setSelection(player, character)
		end
	end
	refresh()
end)

hud.onClear(function()
	setSelection(nil, nil)
	refresh()
end)

localPlayer.CharacterRemoving:Connect(function()
	setSelection(nil, nil)
end)

local elapsed = 0
RunService.Heartbeat:Connect(function(deltaTime)
	elapsed += deltaTime
	if elapsed >= REFRESH_INTERVAL then
		elapsed %= REFRESH_INTERVAL
		refresh()
	end
end)

refresh()
