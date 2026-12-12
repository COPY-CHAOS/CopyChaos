--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local config = require(game:GetService("ReplicatedStorage").CopyChaos.Shared.LobbyConfig)

local LobbyService = {}
local cleanup: { () -> () } = {}
local active = false
local ownsSpawns = false

function LobbyService.start(): boolean
	if active then return ownsSpawns end
	local root = workspace:FindFirstChild(config.RootName)
	if not config.Enabled or not root or not root:IsA("Model") then return false end
	local pads = root:FindFirstChild("SpawnPoints")
	local pad = pads and pads:FindFirstChild("Spawn01")
	local recovery = root:FindFirstChild("PracticeSteps")
	local catch = recovery and recovery:FindFirstChild("Recovery")
	if config.UseLobbySpawns and pad and pad:IsA("SpawnLocation") then
		-- Keep the island clear of the arena floor in the Play data model.
		local original = root:GetPivot()
		root:PivotTo(original + config.IslandOffset)
		pad.Enabled = true
		local function assign(player: Player)
			player:SetAttribute("InCopyChaosLobby", true)
			player.RespawnLocation = pad
			if player.Character then player.Character:PivotTo(pad.CFrame + Vector3.new(0, 4, 0)) end
		end
		local joined = Players.PlayerAdded:Connect(assign)
		for _, player in Players:GetPlayers() do assign(player) end
		table.insert(cleanup, function()
			joined:Disconnect()
			for _, player in Players:GetPlayers() do
				player:SetAttribute("InCopyChaosLobby", nil)
				if player.RespawnLocation == pad then player.RespawnLocation = nil end
			end
			pad.Enabled = false
			root:PivotTo(original)
		end)
		ownsSpawns = true
	end
	if pad and pad:IsA("SpawnLocation") then
		local recoveryClock = 0
		local recoveryConnection = RunService.Heartbeat:Connect(function(deltaTime)
			recoveryClock += deltaTime
			if recoveryClock < 0.25 then return end
			recoveryClock = 0
			for _, player in Players:GetPlayers() do
				if player:GetAttribute("InCopyChaosLobby") ~= true then continue end
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local rootPart = character and character:FindFirstChild("HumanoidRootPart")
				if humanoid and humanoid.Health > 0 and rootPart and rootPart:IsA("BasePart")
					and rootPart.Position.Y < config.RecoveryY then
					character:PivotTo(pad.CFrame + Vector3.new(0, 4, 0))
					rootPart.AssemblyLinearVelocity = Vector3.zero
					rootPart.AssemblyAngularVelocity = Vector3.zero
				end
			end
		end)
		table.insert(cleanup, function() recoveryConnection:Disconnect() end)
	end
	if catch and catch:IsA("BasePart") and pad and pad:IsA("SpawnLocation") then
		local touched = catch.Touched:Connect(function(hit)
			local character = hit:FindFirstAncestorOfClass("Model")
			local owner = character and Players:GetPlayerFromCharacter(character)
			if character and owner and owner:GetAttribute("InCopyChaosLobby") == true then
				character:PivotTo(pad.CFrame + Vector3.new(0, 4, 0))
			end
		end)
		table.insert(cleanup, function() touched:Disconnect() end)
	end
	local portal = root:FindFirstChild("PortalField")
	if portal and portal:IsA("BasePart") then
		local attachment = Instance.new("Attachment")
		attachment.Name = "PortalEnergyAttachment"
		attachment.Parent = portal
		local particles = Instance.new("ParticleEmitter")
		particles.Name = "PortalSparks"
		particles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		particles.Rate = 4
		particles.Lifetime = NumberRange.new(1.4, 2.2)
		particles.Speed = NumberRange.new(1.2, 2.6)
		particles.SpreadAngle = Vector2.new(180, 180)
		particles.LightEmission = 0.35
		particles.Color = ColorSequence.new(Color3.fromRGB(48, 205, 255), Color3.fromRGB(161, 92, 255))
		particles.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0)})
		particles.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1)})
		particles.Parent = attachment
		table.insert(cleanup, function() attachment:Destroy() end)
	end
	active = true
	return ownsSpawns
end

function LobbyService.destroy()
	for i = #cleanup, 1, -1 do cleanup[i]() end
	table.clear(cleanup)
	active = false
	ownsSpawns = false
end

return LobbyService
