--!strict
-- Owned clones and a borrowed original share the same session lifecycle.
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local HazardControllers = require(script.Parent.HazardControllers)
local templates = ServerStorage:FindFirstChild("CopyChaosArenaTemplates")

local ArenaTemplateService = {}

local FLOOR_CELL_SIZE = 8
local DISAPPEARING_TILE_SIZE = 7
local MOVING_PLATFORM_SIZE = 11
local ROTOR_SIZE = Vector3.new(18, 1.5, 2.5)

local function buildCenters(length: number): { number }
	local count = math.floor(length / FLOOR_CELL_SIZE)
	local centers = {}
	for index = 1, count do
		table.insert(centers, (index - (count + 1) / 2) * FLOOR_CELL_SIZE)
	end
	return centers
end

local function distance2D(a: Vector2, b: Vector2): number
	return (a - b).Magnitude
end

local function localPosition(floor: BasePart, point: Vector3): Vector2
	local localPoint = floor.CFrame:PointToObjectSpace(point)
	return Vector2.new(localPoint.X, localPoint.Z)
end

local function makeSegmentedFloor(arena: Model, floor: BasePart, spawns: { SpawnLocation }, hazardRoot: Folder): (() -> ())
	-- Validate the full fixture structure before touching the source floor. A bad
	-- template must fail without leaving the Classic Arena invisible or non-solid.
	local tileFolder = hazardRoot:FindFirstChild("DisappearingTiles")
	assert(tileFolder and tileFolder:IsA("Folder"), "Hazard set needs a DisappearingTiles folder")
	local tileItems = tileFolder:GetChildren()
	assert(#tileItems == 4, "Hazard set needs four disappearing tiles")
	for _, item in ipairs(tileItems) do
		assert(item:IsA("BasePart"), "Disappearing tile fixture must be a BasePart")
	end

	local movingFolder = hazardRoot:FindFirstChild("MovingPlatform01")
	assert(movingFolder and movingFolder:IsA("Model"), "Hazard set needs a moving platform model")
	local movingPlatform = movingFolder:FindFirstChild("Platform", true)
	local waypoints = movingFolder:FindFirstChild("Waypoints")
	assert(movingPlatform and movingPlatform:IsA("BasePart") and waypoints, "Hazard set needs a moving platform and waypoints")
	local markerItems = waypoints:GetChildren()
	local markerCount = 0
	for _, marker in ipairs(markerItems) do
		if marker:IsA("BasePart") then markerCount += 1 end
	end
	assert(markerCount >= 2, "Moving platform needs at least two waypoint parts")

	local rotorFolder = hazardRoot:FindFirstChild("RotatingObstacle01")
	assert(rotorFolder and rotorFolder:IsA("Model"), "Hazard set needs a rotating obstacle model")
	local rotor = rotorFolder:FindFirstChild("Rotor", true)
	assert(rotor and rotor:IsA("BasePart"), "Hazard set needs a rotating obstacle part")

	local original = {
		Transparency = floor.Transparency,
		CanCollide = floor.CanCollide,
		CanQuery = floor.CanQuery,
		CanTouch = floor.CanTouch,
	}
	local xCenters = buildCenters(floor.Size.X)
	local zCenters = buildCenters(floor.Size.Z)
	assert(#xCenters >= 8 and #zCenters >= 8, "Arena floor is too small for the hazard layout")

	local spawnPositions = {}
	for _, spawn in ipairs(spawns) do
		table.insert(spawnPositions, localPosition(floor, spawn.Position))
	end

	local tilePositions = {
		Vector2.new(xCenters[1], zCenters[1]),
		Vector2.new(xCenters[#xCenters], zCenters[1]),
		Vector2.new(xCenters[1], zCenters[#zCenters]),
		Vector2.new(xCenters[#xCenters], zCenters[#zCenters]),
	}

	local function clearance(point: Vector2, obstacles: { Vector2 }): number
		local result = math.huge
		for _, obstacle in ipairs(obstacles) do
			result = math.min(result, distance2D(point, obstacle))
		end
		return result
	end

	local movingSlot: Vector2? = nil
	local movingScore = -math.huge
	for _, x in ipairs(xCenters) do
		for _, z in ipairs(zCenters) do
			local candidate = Vector2.new(x, z)
			if math.abs(x) >= floor.Size.X * 0.5 - 20 or math.abs(z) >= floor.Size.Z * 0.5 - 20 then
				local spawnClearance = clearance(candidate, spawnPositions)
				local tileClearance = clearance(candidate, tilePositions)
				local spawnInGap = false
				for _, spawn in ipairs(spawnPositions) do
					if math.abs(spawn.X - candidate.X) <= FLOOR_CELL_SIZE * 1.5
						and math.abs(spawn.Y - candidate.Y) <= FLOOR_CELL_SIZE * 1.5 then
						spawnInGap = true
						break
					end
				end
				if not spawnInGap and spawnClearance >= 12 and tileClearance >= 20 then
					local edgePreference = math.abs(x) / floor.Size.X + math.abs(z) / floor.Size.Z
					local score = spawnClearance + edgePreference * 6
					if score > movingScore then
						movingSlot = candidate
						movingScore = score
					end
				end
			end
		end
	end
	if not movingSlot then
		local bestClearance = -math.huge
		for _, x in ipairs(xCenters) do
			for _, z in ipairs(zCenters) do
				local candidate = Vector2.new(x, z)
				local score = clearance(candidate, spawnPositions) + clearance(candidate, tilePositions) * 0.5
				if score > bestClearance then
					movingSlot = candidate
					bestClearance = score
				end
			end
		end
	end
	assert(movingSlot, "Unable to place moving-platform gap")

	local rotorSlot: Vector2? = nil
	local rotorScore = -math.huge
	for _, x in ipairs(xCenters) do
		for _, z in ipairs(zCenters) do
			local candidate = Vector2.new(x, z)
			local spawnClearance = clearance(candidate, spawnPositions)
			local tileClearance = clearance(candidate, tilePositions)
			local movingClearance = distance2D(candidate, movingSlot)
			if spawnClearance >= 10 and tileClearance >= 14 and movingClearance >= 20 then
				local score = spawnClearance + tileClearance * 0.35 + movingClearance * 0.25
				if score > rotorScore then
					rotorSlot = candidate
					rotorScore = score
				end
			end
		end
	end
	if not rotorSlot then rotorSlot = movingSlot end

	local floorCells = Instance.new("Folder")
	floorCells.Name = "HazardFloorSegments"
	floorCells.Parent = arena
	local top = floor.Size.Y * 0.5
	local function isTileHole(point: Vector2): boolean
		for _, tilePoint in ipairs(tilePositions) do
			if distance2D(point, tilePoint) < 0.1 then return true end
		end
		return false
	end
	local function isMovingGap(point: Vector2): boolean
		return math.abs(point.X - movingSlot.X) <= FLOOR_CELL_SIZE + 0.1
			and math.abs(point.Y - movingSlot.Y) <= FLOOR_CELL_SIZE + 0.1
	end

	floor.Transparency = 1
	floor.CanCollide = false
	floor.CanQuery = false
	floor.CanTouch = false
	for _, x in ipairs(xCenters) do
		for _, z in ipairs(zCenters) do
			local center = Vector2.new(x, z)
			if not isTileHole(center) and not isMovingGap(center) then
				local cell = Instance.new("Part")
				cell.Name = "FloorCell"
				cell.Anchored = true
				cell.Size = Vector3.new(FLOOR_CELL_SIZE, floor.Size.Y, FLOOR_CELL_SIZE)
				cell.CFrame = floor.CFrame * CFrame.new(x, 0, z)
				cell.Color = floor.Color
				cell.Material = floor.Material
				cell.Transparency = original.Transparency
				cell.Reflectance = floor.Reflectance
				cell.CastShadow = floor.CastShadow
				cell.CanCollide = true
				cell.CanQuery = true
				cell.CanTouch = true
				cell.Parent = floorCells
			end
		end
	end

	local tiles = {}
	table.sort(tileItems, function(a, b) return a.Name < b.Name end)
	for index, item in ipairs(tileItems) do
		if item:IsA("BasePart") and tilePositions[index] then
			local point = tilePositions[index]
			item.Size = Vector3.new(DISAPPEARING_TILE_SIZE, 0.8, DISAPPEARING_TILE_SIZE)
			item.CFrame = floor.CFrame * CFrame.new(point.X, top + 0.45, point.Y)
			item.Anchored = true
			item.Material = Enum.Material.Neon
			item.Transparency = 0
			item.CanCollide = true
			item.CanQuery = true
			item.CanTouch = true
			table.insert(tiles, item)
		end
	end
	movingPlatform.Size = Vector3.new(MOVING_PLATFORM_SIZE, 1.5, MOVING_PLATFORM_SIZE)
	movingPlatform.Anchored = true
	movingPlatform.CanCollide = true
	movingPlatform.CanQuery = true
	movingPlatform.CanTouch = true
	table.sort(markerItems, function(a, b) return a.Name < b.Name end)
	for index, marker in ipairs(markerItems) do
		if marker:IsA("BasePart") then
			local offset = if index == 1 then -5 else 5
			marker.CFrame = floor.CFrame * CFrame.new(movingSlot.X + offset, top + 1.25, movingSlot.Y)
		end
	end
	local platformMarker = waypoints:FindFirstChild("Waypoint01")
	if platformMarker and platformMarker:IsA("BasePart") then
		movingPlatform.CFrame = platformMarker.CFrame
	end

	rotor.Size = ROTOR_SIZE
	rotor.CFrame = floor.CFrame * CFrame.new(rotorSlot.X, top + 1.1, rotorSlot.Y)
	rotor.Anchored = true
	rotor.Material = Enum.Material.Neon
	rotor.Color = Color3.fromRGB(255, 102, 43)
	rotor.Transparency = 0
	rotor.CanCollide = true
	rotor.CanQuery = true
	rotor.CanTouch = true

	return function()
		floorCells:Destroy()
		if floor.Parent then
			floor.Transparency = original.Transparency
			floor.CanCollide = original.CanCollide
			floor.CanQuery = original.CanQuery
			floor.CanTouch = original.CanTouch
		end
	end
end

local function collectSpawnPoints(model: Model): { SpawnLocation }
	local folder = model:FindFirstChild("SpawnPoints")
	assert(folder and folder:IsA("Folder"), "Arena template must contain a SpawnPoints folder")
	local spawnPoints = {}
	for _, item in ipairs(folder:GetChildren()) do
		assert(item:IsA("SpawnLocation"), "SpawnPoints may only contain SpawnLocation instances")
		table.insert(spawnPoints, item)
	end
	table.sort(spawnPoints, function(a, b)
			return a.Name < b.Name
		end)
	assert(#spawnPoints > 0, "Arena template must define at least one spawn point")
	return spawnPoints
end

function ArenaTemplateService.create(templateName: string, targetPivot: CFrame, parent: Instance?): any
	local original = templateName == "Arena"
	local source = if original then Workspace:FindFirstChild("Arena") else templates and templates:FindFirstChild(templateName)
	assert(source and source:IsA("Model"), `Unknown arena template: {templateName}`)
	local destination = parent or Workspace
	assert(destination == Workspace or destination:IsDescendantOf(Workspace), "Arena session parent must be inside Workspace")

	local clone = if original then source else source:Clone()
	local ownedHazards: Instance? = nil
	local addedHazardItems: { Instance } = {}
	local restoreFloor: (() -> ())? = nil
	-- Reuse the existing fixture models, including maps whose generator adds an
	-- intentionally empty Hazards folder. Transform the fixtures, then place them
	-- against the real map floor so they cannot end up outside the playable area.
	local hazardSourceName = if templateName == "SkyIslands" then "FracturedSky" else "ChaosRing"
	local hazardSource = templates and templates:FindFirstChild(hazardSourceName)
	local sourceHazards = hazardSource and hazardSource:FindFirstChild("Hazards")
	local hazardFolder = clone:FindFirstChild("Hazards")
	if not hazardFolder then
		hazardFolder = Instance.new("Folder")
		hazardFolder.Name = "Hazards"
		hazardFolder.Parent = clone
		ownedHazards = hazardFolder
	end
	if hazardFolder:IsA("Folder") and #hazardFolder:GetChildren() == 0
		and sourceHazards and sourceHazards:IsA("Folder") and hazardSource and hazardSource:IsA("Model") then
		local delta = clone:GetPivot() * hazardSource:GetPivot():Inverse()
		for _, fixture in ipairs(sourceHazards:GetChildren()) do
			local copy = fixture:Clone()
			for _, item in ipairs(copy:GetDescendants()) do
				if item:IsA("BasePart") then item.CFrame = delta * item.CFrame end
			end
			copy.Parent = hazardFolder
			table.insert(addedHazardItems, copy)
		end
	end
	local spawnPoints = collectSpawnPoints(clone)
	local foundation = clone:FindFirstChild("Platform") or clone:FindFirstChild("RingCore") or clone:FindFirstChild("CentralPlatform")
	if hazardFolder:IsA("Folder") and #hazardFolder:GetChildren() > 0 and foundation and foundation:IsA("BasePart") then
		restoreFloor = makeSegmentedFloor(clone, foundation, spawnPoints, hazardFolder)
	end
	if not original then
		clone:PivotTo(targetPivot)
		clone.Parent = destination
	end

	local spawnSet: { [SpawnLocation]: boolean } = {}
	for _, spawnPoint in ipairs(spawnPoints) do
		spawnSet[spawnPoint] = true
	end
	local attachment: any = nil
	local destroyed = false
	local session = { Model = clone }

	function session.GetSpawnPoints(): { SpawnLocation }
		return table.clone(spawnPoints)
	end

	function session.AssignPlayer(player: Player, index: number?): number
		assert(not destroyed, "Cannot assign a player to a destroyed arena session")
		local selectedIndex = index or (player.UserId % #spawnPoints) + 1
		assert(selectedIndex >= 1 and selectedIndex <= #spawnPoints, "Spawn index is out of range")
		local spawnPoint = spawnPoints[selectedIndex]
		player.RespawnLocation = spawnPoint
		if player.Character then
			player.Character:PivotTo(spawnPoint.CFrame + Vector3.new(0, 4, 0))
		end
		return selectedIndex
	end

	function session.AssignPlayers(players: { Player }): number
		assert(not destroyed, "Cannot assign players to a destroyed arena session")
		for index, player in ipairs(players) do
			session.AssignPlayer(player, ((index - 1) % #spawnPoints) + 1)
		end
		return #players
	end

	function session.StartHazards()
		assert(not destroyed, "Cannot start hazards for a destroyed arena session")
		if attachment then return end
		attachment = HazardControllers.startForArena(clone)
	end

	function session.ResetHazards()
		if attachment then attachment.reset() end
	end

	function session.Destroy()
		if destroyed then return end
		destroyed = true
		if attachment then
			attachment.destroy()
			attachment = nil
		end
		if restoreFloor then
			restoreFloor()
			restoreFloor = nil
		end
		if ownedHazards then ownedHazards:Destroy(); ownedHazards = nil end
		for _, item in ipairs(addedHazardItems) do item:Destroy() end
		table.clear(addedHazardItems)
		for _, player in ipairs(Players:GetPlayers()) do
			if not original and player.RespawnLocation and spawnSet[player.RespawnLocation] then
				player.RespawnLocation = nil
			end
		end
		if not original then clone:Destroy() end
	end

	return session
end

return ArenaTemplateService
