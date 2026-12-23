--!strict
local Run = game:GetService("RunService")
local Copy = require(script.Parent.CopyService)
local speed = require(game.ReplicatedStorage.CopyChaos.Shared.CopyConfig).WalkSpeed
local Practice = {}

-- R6 joint frames, built locally so a test needs no avatar service request.
local nextId = 0
local function rig(name: string, color: Color3, folder: Folder, serial: number): (Model,Humanoid,Part)
	local model = Instance.new("Model")
	model.Name = name
	-- Unique per server, and below every real or Studio test UserId.
	nextId += 1
	model:SetAttribute("PracticeId",-2147483647-nextId)
	model:SetAttribute("MatchId",serial)
	local function limb(label: string, size: Vector3, offset: Vector3): Part
		local part = Instance.new("Part")
		part.Name = label
		part.Size = size
		part.Position = offset
		part.Color = color
		part.CanCollide = label=="Torso" or label=="Head"
		part.Parent = model
		return part
	end
	local root = limb("HumanoidRootPart",Vector3.new(2,2,1),Vector3.zero)
	root.Transparency = 1
	local torso = limb("Torso",root.Size,Vector3.zero)
	local function joint(label: string, a: Part, b: Part, at: Vector3, rotation: CFrame)
		local motor = Instance.new("Motor6D")
		motor.Name = label
		motor.Part0 = a
		motor.Part1 = b
		motor.C0 = CFrame.new(at-a.Position)*rotation
		motor.C1 = CFrame.new(at-b.Position)*rotation
		motor.Parent = a
	end
	local base = CFrame.Angles(-math.pi/2,0,math.pi)
	joint("RootJoint",root,torso,Vector3.zero,base)
	local head = limb("Head",Vector3.new(2,1,1),Vector3.new(0,1.5,0))
	head.Color = Color3.fromRGB(249,211,145)
	joint("Neck",torso,head,Vector3.yAxis,base)
	for _,sign in {-1,1} do
		local side = if sign==-1 then "Left" else "Right"
		local turn = CFrame.Angles(0,sign*math.pi/2,0)
		local arm = limb(side.." Arm",Vector3.new(1,2,1),Vector3.new(sign*1.5,0,0))
		local leg = limb(side.." Leg",arm.Size,Vector3.new(sign*0.5,-2,0))
		leg.Color = Color3.fromRGB(37,43,78)
		joint(side.." Shoulder",torso,arm,Vector3.new(sign,0.5,0),turn)
		joint(side.." Hip",torso,leg,Vector3.new(sign,-1,0),turn)
	end
	model.PrimaryPart = root
	local human = Instance.new("Humanoid")
	human.RigType = Enum.HumanoidRigType.R6
	human.DisplayName = name
	human.WalkSpeed = speed
	human.Parent = model
	model.Parent = folder
	return model,human,root
end

-- Clients look for practice targets here and only show the ones in their own session.
local function targetFolder(): Folder
	local existing = workspace:FindFirstChild("PracticeTargets")
	if existing and existing:IsA("Folder") then return existing end
	local folder = Instance.new("Folder")
	folder.Name = "PracticeTargets"
	folder.Parent = workspace
	return folder
end

export type Noob = {model: Model, stop: () -> ()}

-- Spawns a Noob that walks a small loop and hops until somebody asks it to copy them.
function Practice.spawn(origin: Vector3, serial: number): Noob
	local model,human,root = rig("Noob",Color3.fromRGB(13,105,172),targetFolder(),serial)
	model:SetAttribute("ClassicNoob",true)
	local route = {Vector3.new(-2,0,3),Vector3.new(-2,0,-3),Vector3.new(2,0,-3),Vector3.new(2,0,3),Vector3.new(2,0,-3),Vector3.new(-2,0,-3)}
	local function reset()
		model:PivotTo(CFrame.new(origin+Vector3.yAxis))
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root:SetNetworkOwner(nil)
	end
	reset()
	local sample = Copy.practiceSource(model)
	local step, pause, nextJump = 1,0,os.clock()+2
	local elapsed = 0
	local connection: RBXScriptConnection? = nil
	local noob = {model = model}
	function noob.stop()
		if not connection then return end
		connection:Disconnect()
		connection = nil
		Copy.detach(model)
		model:Destroy()
	end
	connection = Run.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed<0.05 then return end
		elapsed = 0
		local now = os.clock()
		if not model.Parent or human.Health <= 0 or not root.Parent then
			noob.stop()
			return
		end
		if root.Position.Y < origin.Y-9 then reset() end
		if Copy.isFollowing(model) then return end
		if (root.Position-origin).Magnitude>10 then reset() end
		local delta = (origin+route[step]-root.Position)*Vector3.new(1,0,1)
		if delta.Magnitude<1.1 then
			step = step%#route+1
			pause = now+(if step==1 then 1.1 else 0.25)
		end
		local direction = if now<pause then Vector3.zero else delta.Unit
		local jump = now>=nextJump and human.FloorMaterial~=Enum.Material.Air
		if jump then
			human:ChangeState(Enum.HumanoidStateType.Jumping)
			nextJump = now+2.6
		end
		human:Move(direction,false)
		sample(direction,jump)
	end)
	return noob
end

-- Solo Studio rounds get a Noob to copy.
local solo: Noob? = nil
function Practice.start(arena: Model, serial: number): Model
	assert(Run:IsStudio() and not solo)
	local floor = (arena:FindFirstChild("Platform") or arena:FindFirstChild("RingCore") or arena:FindFirstChild("CentralPlatform")) :: BasePart
	local height = if floor.Name=="RingCore" then floor.Size.X else floor.Size.Y
	local x = if arena.Name=="Arena" then -3 else 15
	local noob = Practice.spawn(floor.Position + Vector3.new(x,height/2+3,0), serial)
	solo = noob
	return noob.model
end

function Practice.stop()
	if solo then solo.stop() end
	solo = nil
end
return Practice
