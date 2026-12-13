--!strict
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local root = game:GetService("ReplicatedStorage").CopyChaos
local config = require(root.Shared.MatchConfig)
local layout = require(root.Shared.LobbyConfig)
local Queue = require(script.Parent.MatchQueue)
local Zone = require(script.Parent.QueueZone)
local Templates = require(script.Parent.ArenaTemplateService)
local Copy = require(script.Parent.CopyService)
local Practice = require(script.Parent.Practice)
local Match = {}
local studio = Run:IsStudio()
local minimum = if studio then config.StudioMinimum else math.max(2,config.Minimum)
local roster: {[Player]: Model} = {}
local eliminated: {[Player]: boolean} = {}
local arena: any = nil
local endsAt = 0
local fallThreshold = -math.huge
local serial = 0
local Coins=require(script.Parent.Coins)
local results=Instance.new("RemoteEvent")
results.Name="Results"
local scores={}
local flying={}
local function float(character)
 local root=character:FindFirstChild("HumanoidRootPart")
 if not root or flying[character] then return end
 local a=Instance.new("Attachment",root)
 a.Name="SkyLift"
 local f=Instance.new("VectorForce")
 f.RelativeTo=Enum.ActuatorRelativeTo.World
 f.ApplyAtCenterOfMass=true
 f.Attachment0=a
 f.Force=Vector3.yAxis*root.AssemblyMass*workspace.Gravity*.53
 f.Parent=a
 flying[character]=a
end
local function land(character)
 local a=flying[character]
 if a then a:Destroy() flying[character]=nil end
end
local function settle()
 local list={}
 local high=-1
 for player,row in scores do
  if player.Parent==Players then
   local score=math.floor(row.seconds+row.linked*2)
   table.insert(list,{id=player.UserId,name=player.DisplayName,score=score})
   high=math.max(high,score)
  end
 end
 table.sort(list,function(a,b) return a.score>b.score end)
 for _,row in list do
  row.winner=row.score==high
  row.coins=if row.score<3 then 0 else 10+(if row.winner then 25 else 0)
  row.xp=math.floor(row.score/3)
 end
 for _,row in list do
  local player=Players:GetPlayerByUserId(row.id)
  if player then
   local ticket=if row.coins>0 then Coins.award(player,"Round",serial,row.coins,row.xp) else nil
   results:FireClient(player,list,ticket)
  end
 end
 table.clear(scores)
end

local function live(player: Player): BasePart?
	local character = player.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	local part = character and character:FindFirstChild("HumanoidRootPart")
	if player.Parent == Players and human and human.Health > 0 and part and part:IsA("BasePart")
		and part:IsDescendantOf(workspace) and not part.Anchored then return part end
	return nil
end

local function move(player: Player, frame: CFrame)
	local part = live(player)
	if not part then return end
	local human = (player.Character :: Model):FindFirstChildOfClass("Humanoid")
	if human and human.SeatPart then
		local weld = human.SeatPart:FindFirstChild("SeatWeld")
		if weld then weld:Destroy() end
		human.Sit = false
	end
	(player.Character :: Model):PivotTo(frame + Vector3.new(0,4,0))
	part.AssemblyLinearVelocity = Vector3.zero
	part.AssemblyAngularVelocity = Vector3.zero
end

local function home(player: Player)
	if roster[player] then land(roster[player]) end
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if rootPart and rootPart:IsA("BasePart") then rootPart.Anchored = false end
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.WalkSpeed = 16
		humanoid.JumpPower = 50
		humanoid.AutoRotate = true
	end
	roster[player] = nil
	eliminated[player] = nil
	player:SetAttribute("Eliminated", false)
	player:SetAttribute("SpectatorTargetUserId", nil)
	player:SetAttribute("MatchId",nil)
	player:SetAttribute("InCopyChaosLobby",true)
	local pad = workspace.Lobby.SpawnPoints.Spawn01
	player.RespawnLocation = pad
	local detached,reason = pcall(Copy.detach,player)
	if not detached then warn("Copy detach failed",reason) end
	move(player,pad.CFrame)
end

local function pickSpectatorTarget(player: Player, direction: number?): Player?
	local survivors = {}
	for candidate in roster do
		if candidate ~= player and live(candidate) then table.insert(survivors, candidate) end
	end
	table.sort(survivors, function(a,b) return a.UserId < b.UserId end)
	if #survivors == 0 then player:SetAttribute("SpectatorTargetUserId", nil); return nil end
	local current = player:GetAttribute("SpectatorTargetUserId")
	local index = 0
	for i,candidate in survivors do if candidate.UserId == current then index = i; break end end
	index = ((index - 1 + (direction or 1)) % #survivors) + 1
	player:SetAttribute("SpectatorTargetUserId", survivors[index].UserId)
	return survivors[index]
end

local function eliminate(player: Player)
	if not roster[player] then return end
	local character = roster[player]
	land(character)
	roster[player] = nil
	eliminated[player] = true
	scores[player] = nil
	player:SetAttribute("Eliminated", true)
	player:SetAttribute("Queued", nil)
	player:SetAttribute("Vote", nil)
	player.RespawnLocation = nil
	local characterNow = player.Character
	local rootPart = characterNow and characterNow:FindFirstChild("HumanoidRootPart")
	local humanoid = characterNow and characterNow:FindFirstChildOfClass("Humanoid")
	if rootPart and rootPart:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		rootPart.Anchored = true
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.AutoRotate = false
	end
	local detached, reason = pcall(Copy.detach, player)
	if not detached then warn("Copy detach failed during elimination", reason) end
	for spectator in eliminated do pickSpectatorTarget(spectator, 0) end
end

local function safely(callback: () -> ())
	local ok,reason = pcall(callback)
	if not ok then warn("Match cleanup",reason) end
end

function Match.finish()
	local session = arena
	if not session then return end
	arena = nil
	fallThreshold = -math.huge
	for char in flying do land(char) end
	for player in roster do safely(function() home(player) end) end
	for player in eliminated do safely(function() home(player) end) end
	table.clear(roster)
	table.clear(eliminated)
	safely(Practice.stop)
	safely(settle)
	safely(session.Destroy)
	if session.Model.Name ~= "Arena" and session.Model.Parent then session.Model:Destroy() end
end

local function launch(id: string, participants: {Player})
	assert(not arena)
	local pivot = CFrame.new(layout.TemplatePosition)
	-- Imported model pivots may inherit a rotated cylinder frame.
	if id ~= "Arena" then
		local source = game.ServerStorage.CopyChaosArenaTemplates:FindFirstChild(id)
		assert(source and source:IsA("Model"),"Missing template")
		pivot *= source:GetPivot().Rotation
	end
	arena = Templates.create(id,pivot)
	local pads = arena.GetSpawnPoints()
	assert(#pads >= #participants,"Insufficient spawns")
	local filter = RaycastParams.new()
	filter.FilterType = Enum.RaycastFilterType.Include
	filter.FilterDescendantsInstances = {arena.Model}
	filter.RespectCanCollide = true
	local foundation = arena.Model:FindFirstChild("Platform") or arena.Model:FindFirstChild("RingCore") or arena.Model:FindFirstChild("CentralPlatform")
	local floorSegments = arena.Model:FindFirstChild("HazardFloorSegments")
	local segmentedFloor = floorSegments and floorSegments:IsA("Folder") and #floorSegments:GetChildren() > 0
	assert(foundation and foundation:IsA("BasePart") and foundation.Anchored
		and (foundation.CanCollide or segmentedFloor), "Missing arena floor")
	local floorThickness = if foundation.Name == "RingCore" then foundation.Size.X else foundation.Size.Y
	fallThreshold = foundation.Position.Y - floorThickness * 0.5 - 18
	local floorOnly = RaycastParams.new()
	floorOnly.FilterType = Enum.RaycastFilterType.Include
	floorOnly.FilterDescendantsInstances = {if segmentedFloor then floorSegments else foundation}
	for i,player in participants do
		local pad = pads[i]
		assert(live(player) and pad.Anchored and pad.Enabled and pad.Neutral,"Invalid participant or spawn")
		local hit = workspace:Raycast(pad.Position+Vector3.yAxis*5,-Vector3.yAxis*8,filter)
		assert(hit and math.abs(hit.Position.Y-pad.Position.Y)<2,"Unsupported or obstructed spawn")
		local support = workspace:Raycast(pad.Position+Vector3.yAxis*2,-Vector3.yAxis*4,floorOnly)
		assert(support and support.Normal.Y>0.9,"Spawn off floor")
		for j = 1,i-1 do assert((pads[j].Position-pad.Position).Magnitude >= 5,"Overlapping spawns") end
	end
	serial += 1
	for i,player in participants do
		roster[player] = player.Character :: Model
		local spawnFrame = pads[i].CFrame
		-- Keep enough room for a full mirrored stride in either direction.
		if studio and config.StudioPractice and #participants==1 and id=="ChaosRing" then
			spawnFrame += Vector3.new(-5,0,0)
		end
		move(player,spawnFrame)
		local part = live(player)
		assert(part and (part.Position-spawnFrame.Position).Magnitude < 7,"Placement failed")
		player:SetAttribute("InCopyChaosLobby",false)
		player:SetAttribute("MatchId",serial)
		player:SetAttribute("Eliminated", false)
	end
	arena.StartHazards()
	if studio and config.StudioPractice and #participants==1 then Practice.start(arena.Model,serial) end
	for player,char in roster do
  scores[player]={seconds=0,linked=0}
  if id=="SkyIslands" then float(char) end
 end
 if id=="SkyIslands" and workspace:FindFirstChild("PracticeTargets") then
  for _,npc in workspace.PracticeTargets:GetChildren() do float(npc) end
 end
 endsAt = os.clock()+config.Duration
end

function Match.start()
	results.Parent=root
	local zone,title = Zone.create(workspace.Lobby)
	local maps = {}
	local folder = game.ServerStorage:FindFirstChild("CopyChaosArenaTemplates")
	for _,id in config.Maps do
		local source = if id=="Arena" then workspace else folder
		if source and source:FindFirstChild(id) then table.insert(maps,id) end
	end
	local queue = Queue.new(minimum,maps)
	local remote = Instance.new("RemoteEvent")
	remote.Name = "MatchAction"
	remote:SetAttribute("Voting",#maps>1)
	local last: {[Player]: number} = {}
	local function inside(part: BasePart): boolean
		local p = zone.CFrame:PointToObjectSpace(part.Position)
		return math.abs(p.X)<=zone.Size.X/2 and math.abs(p.Z)<=zone.Size.Z/2 and p.Y>=0 and p.Y<=13
	end
	local function eligible(player: Player): BasePart?
		if player:GetAttribute("InCopyChaosLobby") ~= true then return nil end
		return live(player)
	end
	local function remove(player: Player)
		queue.leave(player)
		if roster[player] then home(player) end
	end
	local function bind(player: Player)
		player.CharacterRemoving:Connect(function()
			if roster[player] then eliminate(player) else remove(player) end
		end)
		player.CharacterAdded:Connect(function(character)
			if not eliminated[player] then return end
			task.spawn(function()
				local rootPart = character:WaitForChild("HumanoidRootPart", 10)
				local humanoid = character:WaitForChild("Humanoid", 10)
				if not eliminated[player] or player.Character ~= character then return end
				if rootPart and rootPart:IsA("BasePart") and humanoid and humanoid:IsA("Humanoid") then
					rootPart.Anchored = true
					humanoid.WalkSpeed = 0
					humanoid.JumpPower = 0
					humanoid.AutoRotate = false
				end
			end)
		end)
	end
	Players.PlayerAdded:Connect(bind)
	for _,player in Players:GetPlayers() do bind(player) end
	Players.PlayerRemoving:Connect(function(player)
		remove(player)
		eliminated[player] = nil
		scores[player]=nil
		last[player] = nil
	end)
	remote.OnServerEvent:Connect(function(player: Player, action: unknown, id: unknown)
		local now = os.clock()
		if now-(last[player] or -math.huge)<0.15 then return end
		last[player] = now
		if arena then
			if studio and action=="Finish" and roster[player] then Match.finish()
			elseif eliminated[player] and (action=="SpectateNext" or action=="SpectatePrevious") then
				pickSpectatorTarget(player, if action=="SpectateNext" then 1 else -1)
			end
			return
		end
		local part = eligible(player)
		if not part then return end
		if action=="Join" then
			local slot = queue.join(player,now)
			if slot then
				move(player,zone.CFrame*CFrame.new(((slot-1)%4-1.5)*4,0,(math.floor((slot-1)/4)-1)*4))
			end
		elseif action=="Leave" and queue.contains(player) then
			queue.leave(player)
			move(player,zone.CFrame*CFrame.new(0,0,zone.Size.Z/2+5))
		elseif action=="Vote" and typeof(id)=="string" and #id<=32 and inside(part) then
			queue.vote(player,id,now)
		end
	end)
	remote.Parent = root
	local elapsed = 0
	Run.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed<0.1 then return end
		local tickTime=math.min(.5,elapsed)
		elapsed = 0
		local now = os.clock()
		if arena then
			for player,character in roster do
				local part = live(player)
				if character~=player.Character or not part or part.Position.Y<fallThreshold then
						eliminate(player)
    else
     local row=scores[player]
     if row then
      row.seconds+=tickTime
      local links=workspace:FindFirstChild("CopyChaosConnections")
      if links and links:FindFirstChild("CopyLine_"..player.UserId) and Vector3.new(part.AssemblyLinearVelocity.X,0,part.AssemblyLinearVelocity.Z).Magnitude>2 then row.linked+=tickTime end
     end
    end
			end
			for spectator in eliminated do pickSpectatorTarget(spectator, 0) end
			if not next(roster) or now>=endsAt or not arena.Model.Parent then Match.finish() end
			if arena then return end
		end
		for _,player in Players:GetPlayers() do
			local part = eligible(player)
			if part and inside(part) then queue.join(player,now) else queue.leave(player) end
		end
		local people,counts,seconds = queue.snapshot(now)
		for _,id in maps do remote:SetAttribute(id,counts[id] or 0) end
		local summary = string.format("%d/%d  /  %s",#people,config.Capacity,if seconds then tostring(seconds).."s" else "Need "..minimum)
		remote:SetAttribute("Map",nil)
		remote:SetAttribute("Phase",if seconds then "Countdown" else "Waiting")
		remote:SetAttribute("Seconds",seconds)
		remote:SetAttribute("Summary",summary)
		title.Text = "JOIN MATCH\n"..summary
		if seconds~=0 then return end
		-- No yields from the final occupancy check through commit or rollback.
		local id = Queue.winner(maps,counts)
		for _,player in people do queue.leave(player) end
		remote:SetAttribute("Phase","Initializing")
		local ok,reason = pcall(launch,id,people)
		if not ok then
			table.clear(scores)
			warn("Match initialization failed",reason)
			for _,player in people do roster[player] = player.Character end
			if arena then Match.finish() else
				for _,player in people do safely(function() home(player) end) end
			end
			return
		end
		remote:SetAttribute("Map",id)
		remote:SetAttribute("EndsAt",workspace:GetServerTimeNow()+config.Duration)
		remote:SetAttribute("Phase","Active")
		title.Text = config.Names[id].."\nMatch in progress"
	end)
end
return Match
