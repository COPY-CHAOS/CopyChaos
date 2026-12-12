--!strict
-- Independent server-side hazard controllers. These are not started by Bootstrap.
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HazardControllers = {}

export type TileOptions = {
	warningSeconds: number?,
	disappearedSeconds: number?,
	warningColor: Color3?,
}

export type MovingOptions = {
	waypoints: { CFrame },
	travelSeconds: number?,
}

function HazardControllers.createDisappearingTiles(tiles: { BasePart }, options: TileOptions?)
	local settings = options or {}
	local warningSeconds = settings.warningSeconds or 1.2
	local disappearedSeconds = settings.disappearedSeconds or 2.5
	local warningColor = settings.warningColor or Color3.fromRGB(255, 136, 45)
	local originals = {}
	for _, tile in tiles do
		originals[tile] = { color = tile.Color, transparency = tile.Transparency, canCollide = tile.CanCollide }
	end
	local generation = 0
	local running = false
	local controller = {}
	function controller.reset()
		running = false
		generation += 1
		for tile, state in originals do
			if tile.Parent then
				tile.Color = state.color
				tile.Transparency = state.transparency
				tile.CanCollide = state.canCollide
			end
		end
	end
	function controller.start()
		if running then return end
		running = true
		generation += 1
		local token = generation
		task.spawn(function()
			while running and generation == token do
				for _, tile in tiles do
					if not running or generation ~= token then break end
					if tile.Parent then
						local color, transparency = tile.Color, tile.Transparency
						tile.Color = warningColor
						task.wait(warningSeconds)
						if not running or generation ~= token then break end
						tile.CanCollide = false
						tile.Transparency = 1
						task.wait(disappearedSeconds)
						if not running or generation ~= token then break end
						tile.Transparency = transparency
						tile.Color = color
						tile.CanCollide = originals[tile].canCollide
					end
				end
			end
		end)
	end
	function controller.stop()
		running = false
		controller.reset()
	end
	function controller.destroy()
		controller.stop()
		table.clear(originals)
	end
	return controller
end

function HazardControllers.createMovingPlatform(platform: BasePart, options: MovingOptions)
	assert(#options.waypoints >= 2, "Moving platform needs at least two waypoints")
	local startCFrame = platform.CFrame
	local seconds = options.travelSeconds or 2
	local currentTween: Tween? = nil
	local running = false
	local destroyed = false
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { platform }

	local function carryStandingCharacters(previousCFrame: CFrame, delta: CFrame)
		local platformSize = platform.Size
		local queryCFrame = previousCFrame * CFrame.new(0, platformSize.Y * 0.5 + 2.5, 0)
		local querySize = Vector3.new(platformSize.X + 0.5, 5, platformSize.Z + 0.5)
		local nearbyParts = Workspace:GetPartBoundsInBox(queryCFrame, querySize, overlapParams)
		local seenCharacters = {}

		for _, part in ipairs(nearbyParts) do
			local character = part:FindFirstAncestorOfClass("Model")
			if character and not seenCharacters[character] then
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				local root = character:FindFirstChild("HumanoidRootPart")
				if humanoid and root and root:IsA("BasePart") and humanoid.Health > 0 then
					local localPosition = previousCFrame:PointToObjectSpace(root.Position)
					local onTop = math.abs(localPosition.X) <= platformSize.X * 0.5 + 1.25
						and math.abs(localPosition.Z) <= platformSize.Z * 0.5 + 1.25
						and localPosition.Y >= platformSize.Y * 0.5 + 0.15
						and localPosition.Y <= platformSize.Y * 0.5 + 5
					if onTop and humanoid.FloorMaterial ~= Enum.Material.Air then
						seenCharacters[character] = true
						character:PivotTo(delta * character:GetPivot())
					end
				end
			end
		end
	end

	local controller = {}
	function controller.start()
		if running or destroyed then return end
		running = true
		task.spawn(function()
			local index = 1
			while running and not destroyed and platform.Parent do
				local tween = TweenService:Create(platform, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = options.waypoints[index] })
				currentTween = tween
				local previousCFrame = platform.CFrame
				local carryConnection = RunService.Heartbeat:Connect(function()
					local nextCFrame = platform.CFrame
					local delta = nextCFrame * previousCFrame:Inverse()
					if delta ~= CFrame.identity then
						carryStandingCharacters(previousCFrame, delta)
					end
					previousCFrame = nextCFrame
				end)
				tween:Play()
				tween.Completed:Wait()
				carryConnection:Disconnect()
				if currentTween == tween then currentTween = nil end
				index = index % #options.waypoints + 1
			end
		end)
	end
	function controller.stop()
		running = false
		if currentTween then
			currentTween:Cancel()
			currentTween = nil
		end
	end
	function controller.reset()
		controller.stop()
		platform.CFrame = startCFrame
	end
	function controller.destroy()
		controller.stop()
		destroyed = true
	end
	return controller
end

function HazardControllers.createRotatingObstacle(part: BasePart, degreesPerSecond: number?)
	local startCFrame = part.CFrame
	local seconds = 2
	local tween: Tween? = nil
	local running = false
	local controller = {}
	function controller.start()
		if running then return end
		running = true
		local speed = math.abs(degreesPerSecond or 45)
		seconds = 360 / math.max(speed, 1)
		task.spawn(function()
			while running and part.Parent do
				local target = part.CFrame * CFrame.Angles(0, math.rad(180), 0)
				tween = TweenService:Create(part, TweenInfo.new(seconds / 2, Enum.EasingStyle.Linear), { CFrame = target })
				tween:Play()
				tween.Completed:Wait()
			end
		end)
	end
	function controller.stop()
		running = false
		if tween then tween:Cancel(); tween = nil end
	end
	function controller.reset()
		controller.stop()
		part.CFrame = startCFrame
	end
	function controller.destroy()
		controller.stop()
	end
	return controller
end

-- Explicit round-service entry point for authored template fixtures. This is
-- deliberately not called by Bootstrap and fails closed for maps without a
-- dedicated Hazards folder (including the original Arena).
function HazardControllers.startForArena(arena: Model)
	local hazardRoot = arena:FindFirstChild("Hazards")
	assert(hazardRoot and hazardRoot:IsA("Folder"), "Arena template must contain a Hazards folder")
	local controllers = {}

	for _, fixture in ipairs(hazardRoot:GetChildren()) do
		if fixture.Name == "DisappearingTiles" and fixture:IsA("Folder") then
			local tiles = {}
			for _, tile in ipairs(fixture:GetChildren()) do
				if tile:IsA("BasePart") then table.insert(tiles, tile) end
			end
			if #tiles > 0 then
				local controller = HazardControllers.createDisappearingTiles(tiles)
				controller.start()
				table.insert(controllers, controller)
			end
		elseif fixture.Name:match("^MovingPlatform") and fixture:IsA("Model") then
			local platform = fixture:FindFirstChild("Platform", true)
			local waypointFolder = fixture:FindFirstChild("Waypoints")
			if platform and platform:IsA("BasePart") and waypointFolder then
				local markers = waypointFolder:GetChildren()
				table.sort(markers, function(a, b) return a.Name < b.Name end)
				local waypoints = {}
				for _, marker in ipairs(markers) do
					if marker:IsA("BasePart") then table.insert(waypoints, marker.CFrame) end
				end
				if #waypoints >= 2 then
					local controller = HazardControllers.createMovingPlatform(platform, { waypoints = waypoints })
					controller.start()
					table.insert(controllers, controller)
				end
			end
		elseif fixture.Name:match("^RotatingObstacle") and fixture:IsA("Model") then
			local rotor = fixture:FindFirstChild("Rotor", true)
			if rotor and rotor:IsA("BasePart") then
				local controller = HazardControllers.createRotatingObstacle(rotor)
				controller.start()
				table.insert(controllers, controller)
			end
		end
	end

	local attachment = {}
	function attachment.stop()
		for _, controller in ipairs(controllers) do controller.stop() end
	end
	function attachment.reset()
		for _, controller in ipairs(controllers) do controller.reset() end
	end
	function attachment.destroy()
		for _, controller in ipairs(controllers) do controller.destroy() end
		table.clear(controllers)
	end
	return attachment
end

return HazardControllers
