--!strict

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local ARENA_CAPACITY = 12

local function getSpawnPoints(): { SpawnLocation }
	local arena = Workspace:FindFirstChild("Arena")
	assert(arena and arena:IsA("Model"), "Copy Chaos requires Workspace.Arena. Rebuild the prototype with Rojo.")

	local platform = arena:FindFirstChild("Platform")
	assert(
		platform and platform:IsA("BasePart") and platform.Anchored and platform.CanCollide,
		"Workspace.Arena.Platform must be anchored and collidable."
	)

	local spawnPoints = arena:FindFirstChild("SpawnPoints")
	assert(spawnPoints and spawnPoints:IsA("Folder"), "Copy Chaos requires Workspace.Arena.SpawnPoints.")
	local spawns: { SpawnLocation } = {}
	for slot = 1, ARENA_CAPACITY do
		local name = string.format("Spawn%02d", slot)
		local spawnPoint = spawnPoints:FindFirstChild(name)
		assert(
			spawnPoint and spawnPoint:IsA("SpawnLocation") and spawnPoint.Enabled and spawnPoint.Neutral and spawnPoint.Anchored,
			"Workspace.Arena.SpawnPoints." .. name .. " must be an enabled, neutral, anchored SpawnLocation."
		)
		spawns[slot] = spawnPoint
	end
	return spawns
end

local ArenaService = {}

function ArenaService.start()
	local spawns = getSpawnPoints()
	local slotByPlayer: { [Player]: number? } = {}
	local occupied: { [number]: boolean? } = {}

	local function assignSpawn(player: Player)
		if player.Parent ~= Players or slotByPlayer[player] then
			return
		end

		for slot, spawnPoint in ipairs(spawns) do
			if not occupied[slot] then
				occupied[slot] = true
				slotByPlayer[player] = slot
				player.RespawnLocation = spawnPoint

				-- Studio can start this script after a test player's character has loaded.
				local character = player.Character
				if character and character:IsDescendantOf(Workspace) then
					character:PivotTo(spawnPoint.CFrame + Vector3.new(0, 5, 0))
				end
				return
			end
		end

		player:Kick("This Copy Chaos arena is full. Join another server to play.")
	end

	Players.PlayerRemoving:Connect(function(player)
		local slot = slotByPlayer[player]
		if slot then
			slotByPlayer[player] = nil
			occupied[slot] = nil
		end
	end)
	Players.PlayerAdded:Connect(assignSpawn)
	for _, player in Players:GetPlayers() do
		assignSpawn(player)
	end
end

return ArenaService
