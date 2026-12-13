--!strict
-- Owned clones and a borrowed original share the same session lifecycle.
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local HazardControllers = require(script.Parent.HazardControllers)
local templates = ServerStorage:FindFirstChild("CopyChaosArenaTemplates")

local ArenaTemplateService = {}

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
	-- Reuse the authored hazard fixture sets on every V4 map. Their authored
	-- coordinates are transformed from the source map pivot to the destination.
	local hazardSourceName = if templateName == "SkyIslands" then "FracturedSky" else "ChaosRing"
	local hazardSource = templates and templates:FindFirstChild(hazardSourceName)
	local sourceHazards = hazardSource and hazardSource:FindFirstChild("Hazards")
	if not clone:FindFirstChild("Hazards") and sourceHazards and sourceHazards:IsA("Folder") and hazardSource and hazardSource:IsA("Model") then
		local hazards = sourceHazards:Clone()
		local delta = clone:GetPivot() * hazardSource:GetPivot():Inverse()
		for _, item in hazards:GetDescendants() do
			if item:IsA("BasePart") then item.CFrame = delta * item.CFrame end
		end
		hazards.Parent = clone
		ownedHazards = hazards
	end
	local spawnPoints = collectSpawnPoints(clone)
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
		if ownedHazards then ownedHazards:Destroy(); ownedHazards = nil end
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
