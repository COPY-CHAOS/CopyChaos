--!strict

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local PLATFORM_SIZE = Vector3.new(80, 4, 64)
local FLOOR_Y = 40
local SPAWN_COLUMNS = { -8, 8, -24, 24 }
local SPAWN_ROWS = { 0, -16, 16 }
local EDGE_COLOR = Color3.fromRGB(39, 187, 194)

local function addEdge(parent: Folder, name: string, size: Vector3, position: Vector3)
	local edge = Instance.new("Part")
	edge.Name = name
	edge.Size = size
	edge.Position = position
	edge.Color = EDGE_COLOR
	edge.Material = Enum.Material.Neon
	edge.Anchored = true
	edge.CanCollide = false
	edge.CanTouch = false
	edge.CanQuery = false
	edge.CastShadow = false
	edge.Parent = parent
end

local function buildArena(): { SpawnLocation }
	assert(not Workspace:FindFirstChild("Arena"), "Workspace.Arena is reserved for the Copy Chaos arena")

	local arena = Instance.new("Model")
	arena.Name = "Arena"

	local platform = Instance.new("Part")
	platform.Name = "Platform"
	platform.Size = PLATFORM_SIZE
	platform.Position = Vector3.new(0, FLOOR_Y - PLATFORM_SIZE.Y / 2, 0)
	platform.Color = Color3.fromRGB(40, 52, 79)
	platform.Material = Enum.Material.SmoothPlastic
	platform.Anchored = true
	platform.Parent = arena

	local edges = Instance.new("Folder")
	edges.Name = "Edges"
	edges.Parent = arena
	local xEdge = PLATFORM_SIZE.X / 2 - 0.75
	local zEdge = PLATFORM_SIZE.Z / 2 - 0.75
	local edgeY = FLOOR_Y + 0.04
	local longEdge = Vector3.new(xEdge * 2, 0.08, 0.5)
	local shortEdge = Vector3.new(0.5, 0.08, zEdge * 2 - 0.5)
	addEdge(edges, "North", longEdge, Vector3.new(0, edgeY, -zEdge))
	addEdge(edges, "South", longEdge, Vector3.new(0, edgeY, zEdge))
	addEdge(edges, "West", shortEdge, Vector3.new(-xEdge, edgeY, 0))
	addEdge(edges, "East", shortEdge, Vector3.new(xEdge, edgeY, 0))

	local spawnPoints = Instance.new("Folder")
	spawnPoints.Name = "SpawnPoints"
	spawnPoints.Parent = arena
	local spawns: { SpawnLocation } = {}
	for _, z in SPAWN_ROWS do
		for _, x in SPAWN_COLUMNS do
			local spawnPoint = Instance.new("SpawnLocation")
			local position = Vector3.new(x, FLOOR_Y + 0.08, z)
			spawnPoint.Name = string.format("Spawn%02d", #spawns + 1)
			spawnPoint.Size = Vector3.new(5, 0.16, 5)
			spawnPoint.CFrame = CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
			spawnPoint.Color = Color3.fromRGB(86, 136, 187)
			spawnPoint.Material = Enum.Material.SmoothPlastic
			spawnPoint.Anchored = true
			spawnPoint.CanCollide = false
			spawnPoint.CanTouch = false
			spawnPoint.CanQuery = false
			spawnPoint.CastShadow = false
			spawnPoint.Neutral = true
			spawnPoint.AllowTeamChangeOnTouch = false
			spawnPoint.Duration = 0
			spawnPoint.Parent = spawnPoints
			table.insert(spawns, spawnPoint)
		end
	end

	arena.Parent = Workspace
	return spawns
end

local ArenaService = {}

function ArenaService.start()
	local spawns = buildArena()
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

				-- Studio may already have spawned a character before this script starts.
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
