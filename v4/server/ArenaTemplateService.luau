--!strict
-- Owned clones and a borrowed original share the same session lifecycle.
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local HazardControllers = require(script.Parent.HazardControllers)
local FloorHazard = require(script.Parent.FloorHazard)
local FloorPlan = require(script.Parent.FloorPlan)
local config = require(game:GetService("ReplicatedStorage").CopyChaos.Shared.MatchConfig)
local templates = ServerStorage:FindFirstChild("CopyChaosArenaTemplates")

local ArenaTemplateService = {}

local MOVING_PLATFORM_SIZE = 11
local MOVING_PLATFORM_TRAVEL = 10
local ROTOR_SIZE = Vector3.new(18, 1.5, 2.5)
-- Sky Islands has a rocky underside just below its floor, so open cells get a dark cap above it.
local CAP_DEPTH: { [string]: number } = { SkyIslands = 1.9 }

export type HazardOptions = { rate: number, random: Random }
type Fixture = { ring: number, controller: HazardControllers.Controller }
type Layout = {
	grid: FloorHazard.Grid,
	tiles: { BasePart },
	platform: BasePart,
	waypoints: { BasePart },
	platformRing: number,
	rotor: BasePart,
	rotorRing: number,
	restore: () -> (),
}

local function localPosition(floor: BasePart, point: Vector3): Vector2
	local localPoint = floor.CFrame:PointToObjectSpace(point)
	return Vector2.new(localPoint.X, localPoint.Z)
end

local function clearance(point: Vector2, obstacles: { Vector2 }): number
	local result = math.huge
	for _, obstacle in obstacles do result = math.min(result, (point - obstacle).Magnitude) end
	return result
end

local function makeSegmentedFloor(arena: Model, floor: BasePart, spawns: { SpawnLocation }, hazardRoot: Folder): Layout
	-- Validate the full fixture structure before touching the source floor. A bad
	-- template must fail without leaving the Classic Arena invisible or non-solid.
	local tileFolder = hazardRoot:FindFirstChild("DisappearingTiles")
	assert(tileFolder and tileFolder:IsA("Folder"), "Hazard set needs a DisappearingTiles folder")
	local tiles: { BasePart } = {}
	for _, item in tileFolder:GetChildren() do
		assert(item:IsA("BasePart"), "Disappearing tile fixture must be a BasePart")
		table.insert(tiles, item)
	end
	assert(#tiles == 4, "Hazard set needs four disappearing tiles")
	table.sort(tiles, function(a, b) return a.Name < b.Name end)

	local movingModel = hazardRoot:FindFirstChild("MovingPlatform01")
	assert(movingModel and movingModel:IsA("Model"), "Hazard set needs a moving platform model")
	local platform = movingModel:FindFirstChild("Platform", true)
	local waypointFolder = movingModel:FindFirstChild("Waypoints")
	assert(platform and platform:IsA("BasePart") and waypointFolder, "Hazard set needs a moving platform and waypoints")
	local waypoints: { BasePart } = {}
	for _, marker in waypointFolder:GetChildren() do
		if marker:IsA("BasePart") then table.insert(waypoints, marker) end
	end
	assert(#waypoints == 2, "Moving platform needs two waypoint parts")
	table.sort(waypoints, function(a, b) return a.Name < b.Name end)

	local rotorModel = hazardRoot:FindFirstChild("RotatingObstacle01")
	assert(rotorModel and rotorModel:IsA("Model"), "Hazard set needs a rotating obstacle model")
	local rotor = rotorModel:FindFirstChild("Rotor", true)
	assert(rotor and rotor:IsA("BasePart"), "Hazard set needs a rotating obstacle part")

	local columns, width = FloorPlan.divide(floor.Size.X, config.Floor.CellSize)
	local rows, depth = FloorPlan.divide(floor.Size.Z, config.Floor.CellSize)
	assert(columns >= 8 and rows >= 8, "Arena floor is too small for the hazard layout")
	local function center(column: number, row: number): Vector2
		return Vector2.new((column - (columns + 1) / 2) * width, (row - (rows + 1) / 2) * depth)
	end

	local spawnPositions: { Vector2 } = {}
	for _, spawn in spawns do table.insert(spawnPositions, localPosition(floor, spawn.Position)) end
	local corners = { { 1, 1 }, { columns, 1 }, { 1, rows }, { columns, rows } }
	local tilePositions: { Vector2 } = {}
	for _, corner in corners do table.insert(tilePositions, center(corner[1], corner[2])) end

	-- Fixtures sit at least one ring in, so neither one can reach past the edge of the map.
	local function bestSlot(score: (Vector2, number) -> number?): (number, number)
		local bestColumn, bestRow, best = 0, 0, -math.huge
		for column = 2, columns - 1 do
			for row = 2, rows - 1 do
				local value = score(center(column, row), FloorPlan.ring(column, row, columns, rows))
				if value and value > best then bestColumn, bestRow, best = column, row, value end
			end
		end
		assert(best > -math.huge, "Unable to place a hazard fixture")
		return bestColumn, bestRow
	end
	local movingColumn, movingRow = bestSlot(function(point, ring)
		for _, spawn in spawnPositions do
			if math.abs(spawn.X - point.X) <= width * 1.5 + 3 and math.abs(spawn.Y - point.Y) <= depth * 1.5 + 3 then return nil end
		end
		if ring > 2 or clearance(point, tilePositions) < 20 then return nil end
		return clearance(point, spawnPositions)
	end)
	local movingSlot = center(movingColumn, movingRow)
	local rotorColumn, rotorRow = bestSlot(function(point)
		local spawnGap, tileGap = clearance(point, spawnPositions), clearance(point, tilePositions)
		local movingGap = (point - movingSlot).Magnitude
		-- Half the rotor plus a body width, so it can never sweep a spawn.
		if spawnGap < ROTOR_SIZE.X / 2 + 3 or tileGap < 14 or movingGap < 24 then return nil end
		-- Prefer the inside of the map, where players actually go.
		return -spawnGap + math.min(tileGap, movingGap) * 0.1
	end)
	local rotorSlot = center(rotorColumn, rotorRow)

	local original = {
		Transparency = floor.Transparency,
		CanCollide = floor.CanCollide,
		CanQuery = floor.CanQuery,
		CanTouch = floor.CanTouch,
	}
	local folder = Instance.new("Folder")
	folder.Name = "HazardFloorSegments"
	folder.Parent = arena
	floor.Transparency = 1
	floor.CanCollide = false
	floor.CanQuery = false
	floor.CanTouch = false

	local top = floor.Size.Y * 0.5
	local cells: { [number]: Part } = {}
	for column = 1, columns do
		for row = 1, rows do
			local corner = (column == 1 or column == columns) and (row == 1 or row == rows)
			local gap = math.abs(column - movingColumn) <= 1 and math.abs(row - movingRow) <= 1
			if corner or gap then continue end
			local point = center(column, row)
			local cell = Instance.new("Part")
			cell.Name = "FloorCell"
			cell.Anchored = true
			cell.Size = Vector3.new(width, floor.Size.Y, depth)
			cell.CFrame = floor.CFrame * CFrame.new(point.X, 0, point.Y)
			cell.Color = floor.Color
			cell.Material = floor.Material
			cell.Transparency = original.Transparency
			cell.Reflectance = floor.Reflectance
			cell.CastShadow = floor.CastShadow
			cell.TopSurface = Enum.SurfaceType.Smooth
			cell.BottomSurface = Enum.SurfaceType.Smooth
			cell.Parent = folder
			cells[FloorPlan.index(column, row, columns)] = cell
		end
	end

	local function solid(part: BasePart)
		part.Anchored = true
		part.CanCollide = true
		part.CanQuery = true
		part.CanTouch = true
		part.Transparency = 0
	end
	for index, tile in tiles do
		local point = tilePositions[index]
		solid(tile)
		tile.Size = Vector3.new(width - 0.5, 1, depth - 0.5)
		tile.CFrame = floor.CFrame * CFrame.new(point.X, top - 0.45, point.Y)
		tile.Material = Enum.Material.Neon
	end
	-- Flush with the floor, so copying players can walk on and off without needing to jump.
	solid(platform)
	platform.Size = Vector3.new(MOVING_PLATFORM_SIZE, 1.5, MOVING_PLATFORM_SIZE)
	for index, marker in waypoints do
		local offset = (if index == 1 then -0.5 else 0.5) * MOVING_PLATFORM_TRAVEL
		marker.CFrame = floor.CFrame * CFrame.new(movingSlot.X + offset, top - 0.75, movingSlot.Y)
		marker.Transparency = 1
		marker.CanCollide = false
		marker.CanQuery = false
	end
	platform.CFrame = floor.CFrame * CFrame.new(movingSlot.X, top - 0.75, movingSlot.Y)
	-- Low enough to jump over.
	solid(rotor)
	rotor.Size = ROTOR_SIZE
	rotor.CFrame = floor.CFrame * CFrame.new(rotorSlot.X, top + 1.1, rotorSlot.Y)
	rotor.Material = Enum.Material.Neon
	rotor.Color = Color3.fromRGB(255, 102, 43)

	return {
		grid = { columns = columns, rows = rows, top = top, cells = cells, folder = folder, capDepth = CAP_DEPTH[arena.Name] },
		tiles = tiles,
		platform = platform,
		waypoints = waypoints,
		platformRing = FloorPlan.ring(movingColumn, movingRow, columns, rows),
		rotor = rotor,
		rotorRing = FloorPlan.ring(rotorColumn, rotorRow, columns, rows),
		restore = function()
			folder:Destroy()
			if floor.Parent then
				floor.Transparency = original.Transparency
				floor.CanCollide = original.CanCollide
				floor.CanQuery = original.CanQuery
				floor.CanTouch = original.CanTouch
			end
		end,
	}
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
	local layout: Layout? = nil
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
		layout = makeSegmentedFloor(clone, foundation, spawnPoints, hazardFolder)
	end
	if not original then
		clone:PivotTo(targetPivot)
		clone.Parent = destination
	end

	local spawnSet: { [SpawnLocation]: boolean } = {}
	for _, spawnPoint in ipairs(spawnPoints) do
		spawnSet[spawnPoint] = true
	end
	local fixtures: { Fixture } = {}
	local floorHazard: any = nil
	local destroyed = false
	local session = { Model = clone }

	function session.GetSpawnPoints(): { SpawnLocation }
		return table.clone(spawnPoints)
	end

	function session.StartHazards(options: HazardOptions)
		assert(not destroyed, "Cannot start hazards for a destroyed arena session")
		local ready = assert(layout, "Arena has no hazard layout")
		if floorHazard then return end
		local tuning = config.Hazards
		-- Two tiles at a time, on opposite corners.
		for index = 1, 2 do
			local controller = HazardControllers.createDisappearingTiles({ ready.tiles[index], ready.tiles[5 - index] }, {
				warningSeconds = math.max(config.Floor.MinimumWarning, tuning.TileWarning / options.rate),
				disappearedSeconds = tuning.TileGone,
				restSeconds = tuning.TileRest / options.rate,
			})
			table.insert(fixtures, { ring = 0, controller = controller })
		end
		table.insert(fixtures, {
			ring = ready.platformRing,
			controller = HazardControllers.createMovingPlatform(ready.platform, {
				waypoints = { ready.waypoints[1].CFrame, ready.waypoints[2].CFrame },
				speed = tuning.PlatformSpeed,
			}),
		})
		table.insert(fixtures, {
			ring = ready.rotorRing,
			controller = HazardControllers.createRotatingObstacle(ready.rotor, tuning.RotorDegrees * options.rate),
		})
		floorHazard = FloorHazard.new(clone, ready.grid, config.Floor, options.rate, options.random)
		for _, fixture in fixtures do fixture.controller.start() end
	end

	-- Advances floor waves. Returns true when a new warning has just started.
	function session.Step(elapsed: number, progress: number): boolean
		if destroyed or not floorHazard then return false end
		return floorHazard.step(elapsed, progress, function(ring: number)
			for _, fixture in fixtures do
				if fixture.ring == ring then fixture.controller.retire() end
			end
		end)
	end

	-- True for floor cells and corner tiles. Decks, bridges and the moving platform are temporary perches.
	function session.IsFloor(part: Instance): boolean
		if not layout then return false end
		return part.Parent == layout.grid.folder or table.find(layout.tiles, part :: BasePart) ~= nil
	end

	-- Aimed events (lightning): warn the solid cell under a world point, if any.
	function session.WarnCellAt(point: Vector3, elapsed: number, leadSeconds: number, goneFor: number): boolean
		if destroyed or not floorHazard then return false end
		return floorHazard.warnAt(point, elapsed, leadSeconds, goneFor)
	end

	-- Flatten the outermost remaining solid ring for good (Lava Surge, Sudden Death).
	function session.CollapseOuterRing(elapsed: number, warnSeconds: number): boolean
		if destroyed or not floorHazard then return false end
		return floorHazard.collapseOuterRing(elapsed, warnSeconds)
	end

	-- Surface position of a random solid cell, for the Coin Ring event.
	function session.RandomSolidPosition(random: Random): Vector3?
		if destroyed or not floorHazard then return nil end
		return floorHazard.randomSolidPosition(random)
	end

	function session.FloorCounts(): { [string]: number }?
		return if floorHazard then floorHazard.counts() else nil
	end

	function session.Destroy()
		if destroyed then return end
		destroyed = true
		for _, fixture in fixtures do fixture.controller.destroy() end
		table.clear(fixtures)
		if floorHazard then floorHazard.destroy(); floorHazard = nil end
		if layout then layout.restore(); layout = nil end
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
