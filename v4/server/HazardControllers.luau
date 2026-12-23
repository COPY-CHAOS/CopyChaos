--!strict
-- Server-side controllers for the authored hazard fixtures. ArenaTemplateService starts them with a
-- round and destroys them with it.
local RunService = game:GetService("RunService")

local HazardControllers = {}

export type Controller = {
	start: () -> (),
	stop: () -> (),
	destroy: () -> (),
	-- Removes the hazard from play once the floor around it has collapsed for good.
	retire: () -> (),
}

export type TileOptions = {
	warningSeconds: number?,
	disappearedSeconds: number?,
	restSeconds: number?,
	warningColor: Color3?,
}

export type MovingOptions = {
	waypoints: { CFrame },
	speed: number?,
}

local function hide(part: BasePart)
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

function HazardControllers.createDisappearingTiles(tiles: { BasePart }, options: TileOptions?): Controller
	local settings: TileOptions = options or {}
	local warningSeconds = settings.warningSeconds or 1.6
	local disappearedSeconds = settings.disappearedSeconds or 2.5
	local restSeconds = settings.restSeconds or 1
	local warningColor = settings.warningColor or Color3.fromRGB(255, 136, 45)
	local originals: { [BasePart]: { color: Color3, transparency: number, canCollide: boolean } } = {}
	for _, tile in tiles do
		originals[tile] = { color = tile.Color, transparency = tile.Transparency, canCollide = tile.CanCollide }
	end
	local generation = 0
	local running = false
	local function restore(tile: BasePart)
		local state = originals[tile]
		if not state or not tile.Parent then return end
		tile.Color = state.color
		tile.Transparency = state.transparency
		tile.CanCollide = state.canCollide
		tile.CanQuery = state.canCollide
		tile:SetAttribute("Falling", nil)
	end

	local controller = {}
	function controller.start()
		if running or #tiles == 0 then return end
		running = true
		generation += 1
		local token = generation
		-- Any stop or restart changes the token, so an old loop can never touch a later round.
		local function current(): boolean
			return running and generation == token
		end
		task.spawn(function()
			while current() do
				for _, tile in tiles do
					task.wait(restSeconds)
					if not current() then return end
					tile.Color = warningColor
					tile:SetAttribute("Falling", true)
					task.wait(warningSeconds)
					if not current() then return end
					tile:SetAttribute("Falling", nil)
					hide(tile)
					task.wait(disappearedSeconds)
					if not current() then return end
					restore(tile)
				end
			end
		end)
	end
	function controller.stop()
		running = false
		generation += 1
		for _, tile in tiles do restore(tile) end
	end
	function controller.retire()
		controller.stop()
		for _, tile in tiles do hide(tile) end
	end
	function controller.destroy()
		controller.stop()
		table.clear(originals)
	end
	return controller
end

-- A servo rail like the lobby's Cloud Run pads: riders are carried by friction on whichever machine
-- simulates them, so the server never has to teleport a player who is standing on it.
function HazardControllers.createMovingPlatform(platform: BasePart, options: MovingOptions): Controller
	assert(#options.waypoints >= 2, "Moving platform needs at least two waypoints")
	local from = options.waypoints[1].Position
	local to = options.waypoints[#options.waypoints].Position
	local travel = (to - from).Magnitude
	assert(travel > 0.1, "Moving platform waypoints must be apart")
	local middle = (from + to) / 2
	local axis = CFrame.fromMatrix(middle, (to - from).Unit, Vector3.yAxis)
	local speed = options.speed or 4

	local base = Instance.new("Part")
	base.Name = "Rail"
	base.Anchored = true
	base.CanCollide = false
	base.CanQuery = false
	base.CanTouch = false
	base.Transparency = 1
	base.Size = Vector3.one
	base.CFrame = axis
	base.Parent = platform.Parent

	platform.CFrame = options.waypoints[1].Rotation + middle
	platform.CustomPhysicalProperties = PhysicalProperties.new(2, 1, 0, 100, 1)
	local guide = Instance.new("Attachment")
	guide.Parent = base
	local rider = Instance.new("Attachment")
	rider.CFrame = platform.CFrame:ToObjectSpace(axis)
	rider.Parent = platform
	local rail = Instance.new("PrismaticConstraint")
	rail.Attachment0 = guide
	rail.Attachment1 = rider
	rail.ActuatorType = Enum.ActuatorType.Servo
	rail.ServoMaxForce = 10_000_000
	rail.Speed = speed
	rail.LimitsEnabled = true
	rail.LowerLimit = -travel / 2
	rail.UpperLimit = travel / 2
	rail.TargetPosition = 0
	rail.Parent = base

	local generation = 0
	local running = false
	local controller = {}
	function controller.start()
		if running or not platform:IsDescendantOf(workspace) then return end
		running = true
		generation += 1
		local token = generation
		platform.Anchored = false
		platform:SetNetworkOwner(nil)
		task.spawn(function()
			local target = travel / 2
			while running and generation == token and rail.Parent do
				rail.TargetPosition = target
				target = -target
				task.wait(travel / speed + 0.6)
			end
		end)
	end
	function controller.stop()
		running = false
		generation += 1
		if platform.Parent then platform.Anchored = true end
	end
	function controller.retire()
		controller.stop()
		hide(platform)
	end
	function controller.destroy()
		controller.stop()
		base:Destroy()
	end
	return controller
end

function HazardControllers.createRotatingObstacle(part: BasePart, degreesPerSecond: number?): Controller
	local startCFrame = part.CFrame
	local speed = math.rad(degreesPerSecond or 45)
	local connection: RBXScriptConnection? = nil
	local angle = 0
	local controller = {}
	function controller.start()
		if connection then return end
		-- An anchored part's velocity still pushes whoever it touches, which plain CFrame steps do not.
		part.AssemblyAngularVelocity = startCFrame.UpVector * speed
		connection = RunService.Heartbeat:Connect(function(deltaTime)
			angle = (angle + speed * deltaTime) % (2 * math.pi)
			part.CFrame = startCFrame * CFrame.Angles(0, angle, 0)
		end)
	end
	function controller.stop()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		part.AssemblyAngularVelocity = Vector3.zero
	end
	function controller.retire()
		controller.stop()
		hide(part)
	end
	function controller.destroy()
		controller.stop()
	end
	return controller
end

return HazardControllers
