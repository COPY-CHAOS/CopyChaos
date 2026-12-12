--!strict
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Coins = require(script.Parent.Coins)
local Course = {}
type Attempt = {character: Model, step: number, time: number, last: Vector3, receipt: number, airborne: number, offCourse: number, travel: number, peak: number, takeoff: number}
local attempts: {[Player]: Attempt} = {}
local serial = 0

function Course.start()
	local steps = workspace.Lobby.PracticeSteps
	local pads: {BasePart} = {}
	local order: {[Instance]:number} = {}
	for _,pad in steps:GetChildren() do
		if pad:IsA("BasePart") and pad.Name:match("^Pad%d%d$") then table.insert(pads,pad) end
	end
	table.sort(pads,function(a,b) return a.Name<b.Name end)
	for i,pad in pads do order[pad]=i end
	-- Servo carries riders by friction. Never pivot an avatar during takeoff.
	for _,i in {8,13,17} do
		local pad = pads[i]
		local base = Instance.new("Part")
		base.Name = "CloudGuide"..i
		base.Anchored = true
		base.CanCollide = false
		base.CanQuery = false
		base.CanTouch = false
		base.Transparency = 1
		base.CFrame = pad.CFrame
		base.Parent = steps
		local guide = Instance.new("Attachment",base)
		local rider = Instance.new("Attachment",pad)
		if i~=13 then
			guide.Orientation = Vector3.new(0,90,0)
			rider.Orientation = guide.Orientation
		end
		local rail = Instance.new("PrismaticConstraint")
		rail.Attachment0 = guide
		rail.Attachment1 = rider
		rail.ActuatorType = Enum.ActuatorType.Servo
		rail.ServoMaxForce = 100000
		rail.Speed = 1.25
		rail.LimitsEnabled = true
		rail.LowerLimit = -1.45
		rail.UpperLimit = 1.45
		rail.Parent = base
		pad.Anchored = false
		pad:SetNetworkOwner(nil)
		task.spawn(function()
			while rail.Parent do
				rail.TargetPosition = 1.4
				task.wait(2.7)
				if not rail.Parent then break end
				rail.TargetPosition = -1.4
				task.wait(2.7)
			end
		end)
	end
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = {workspace.Lobby}
	local function clear(player: Player)
		if attempts[player] then player:SetAttribute("CloudStep",nil) end
		attempts[player]=nil
	end
	Players.PlayerRemoving:Connect(clear)
	local function recover(player: Player,character: Model,root: BasePart)
		clear(player)
		character:PivotTo(pads[1].CFrame+Vector3.yAxis*4)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	local back = Instance.new("ProximityPrompt")
	back.ActionText = "Return to start"
	back.ObjectText = "Cloud Summit"
	back.MaxActivationDistance = 8
	back.RequiresLineOfSight = false
	back.Parent = pads[#pads]
	back.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") and player:GetAttribute("InCopyChaosLobby")
			and (root.Position-pads[#pads].Position).Magnitude<10 then recover(player,character,root) end
	end)
	local function check(player: Player,dt: number, now: number)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local human = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not root or not root:IsA("BasePart") or not human or human.Health<=0 or human.Sit
			or not player:GetAttribute("InCopyChaosLobby") or player:GetAttribute("Queued") then
			clear(player)
			return
		end
		local attempt = attempts[player]
		local pos = root.Position
		if attempt then
			if character~=attempt.character or now-attempt.time>40 then
				clear(player)
				return
			end
			if attempt.step>=3 and pos.Y < pads[attempt.step].Position.Y-2 then
				recover(player,character,root)
				return
			end
			local delta = pos-attempt.last
			-- One shared jitter margin, replenished only at the allowed run speed
			-- plus moving cloud velocity. Repeated large steps exhaust it.
			attempt.travel = math.min(4,attempt.travel+dt*27-(delta*Vector3.new(1,0,1)).Magnitude)
			attempt.peak = math.max(attempt.peak,pos.Y)
			if attempt.travel<0 or attempt.peak-attempt.takeoff>11
				or delta.Y>4+dt*60 or pos.Y<pads[attempt.step].Position.Y-3 then
				clear(player)
				return
			end
			attempt.last = pos
		elseif (pos-pads[1].Position).Magnitude>12 then return end
		local hit = workspace:Raycast(pos,-Vector3.yAxis*(math.max(3,human.HipHeight+root.Size.Y/2)+0.85),params)
		local index = if hit and hit.Normal.Y>0.8 then order[hit.Instance] else nil
		-- Check the current physical footprint too. The moving rail can advance
		-- between a landing and the spatial query on the next server frame.
		if not index and attempt then
			for i=attempt.step,math.min(#pads,attempt.step+1) do
				local pad = pads[i]
				local offset = pad.CFrame:PointToObjectSpace(pos)
				local feet = offset.Y-pad.Size.Y/2-math.max(2.7,human.HipHeight+root.Size.Y/2)
				if math.abs(feet)<1 and math.abs(offset.X)<=pad.Size.X/2 and math.abs(offset.Z)<=pad.Size.Z/2 then
					index = i
					break
				end
			end
		end
		if human.FloorMaterial==Enum.Material.Air or not index then
			if attempt then
				attempt.airborne += dt
				-- FloorMaterial can lag a takeoff by one physics sample.
				attempt.offCourse = if human.FloorMaterial~=Enum.Material.Air then attempt.offCourse+dt else 0
				if attempt.airborne>1.6 or attempt.offCourse>0.4 then
					if attempt.step>=3 then recover(player,character,root) else clear(player) end
				end
			end
			return
		end
		if attempt then attempt.offCourse = 0 end
		if attempt and index==attempt.step then
			attempt.takeoff = pos.Y
			attempt.peak = pos.Y
			attempt.airborne = 0
			return
		end
		if index==1 then
			player:SetAttribute("CloudStep",1)
			serial += 1
			attempts[player]={character=character,step=1,time=now,last=pos,receipt=serial,airborne=0,offCourse=0,travel=4,peak=pos.Y,takeoff=pos.Y}
		elseif attempt then
			local offset = pads[index].Position-pads[attempt.step].Position
			local distance = (offset*Vector3.new(1,0,1)).Magnitude
			if index~=attempt.step+1 or attempt.peak-attempt.takeoff<3 or now-attempt.time<math.max(0.32,(distance-4)/28) then
				clear(player)
				return
			end
			attempt.step = index
			attempt.takeoff = pos.Y
			attempt.peak = pos.Y
			player:SetAttribute("CloudStep",index)
			attempt.time = now
			attempt.airborne = 0
			if index==#pads then
				clear(player)
				Coins.award(player,"Parkour",attempt.receipt)
			end
		end
	end
	local elapsed = 0
	Run.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed<0.06 then return end
		for _,player in Players:GetPlayers() do check(player,elapsed,os.clock()) end
		elapsed = 0
	end)
end
return Course
