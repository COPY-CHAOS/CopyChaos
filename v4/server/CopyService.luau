--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local shared = ReplicatedStorage:WaitForChild("CopyChaos"):WaitForChild("Shared")
local CopyConfig = require(shared:WaitForChild("CopyConfig") :: ModuleScript)
local CopyProtocol = require(shared:WaitForChild("CopyProtocol") :: ModuleScript)

local Targets = require(shared.CopyTargets)
type Target = Targets.Target

type MovementSample = {
	characterGeneration: number,
	sequence: number,
	direction: Vector3,
	mode: "Walk" | "Run",
	jumpId: number,
	jumpEventId: number?,
	receivedAt: number,
}

type PlayerState = {
	target: Target?,
	generation: number,
	sequence: number,
	jumpId: number,
	lastSeenJumpEventId: number,
	acceptedJumpEventId: number,
	lastJumpEventAt: number,
	sample: MovementSample?,
	lastCopyAt: number,
	lastRequestId: number,
	lastSyncAt: number,
	lastDisconnectAckAt: number,
	lastRejectAt: number,
	windowStartedAt: number,
	samplesInWindow: number,
	connections: { RBXScriptConnection },
	characterDeathConnection: RBXScriptConnection?,
	lastAppliedJumpId: number,
	resolvedLeaderUserId: number?,
	linkedAt: number,
}

local CopyService = {}

local states: { [Player]: PlayerState } = {}
local actionRemote: RemoteEvent
local stateRemote: RemoteEvent
local movementRemote: UnreliableRemoteEvent
local beamsFolder: Folder

local function isFinite(value: number): boolean
	return value == value and value > -math.huge and value < math.huge
end

local function isPositiveInteger(value: any): boolean
	return typeof(value) == "number" and isFinite(value) and value % 1 == 0 and value > 0 and value <= 2147483647
end

local function isValidUserId(value: any): boolean
	-- Studio can assign zero or negative UserIds to local test players. A value is
	-- accepted only if it resolves to a different live Player below.
	return typeof(value) == "number" and isFinite(value) and value % 1 == 0 and value >= -2147483647 and value <= 9007199254740991
end

local getLiveCharacter = Targets.live

local function targetId(state: PlayerState): number?
	return if state.target then Targets.id(state.target) else nil
end

type Playback = {lastAppliedJumpId: number, resolvedLeaderUserId: number?}
-- "Copy Me": practice Noobs that currently follow a player. Each Noob belongs to one match or
-- practice session, so a player can lead at most one.
type Lead = {model: Model, playback: Playback}
local leads: {[Player]: Lead} = {}

local function leaderOf(model: Model): Player?
	for player, lead in leads do
		if lead.model == model then return player end
	end
	return nil
end

-- Accepts either side of the link. Returns the player who was leading, if any.
local function releaseNoob(target: Target): Player?
	local player: Player? = if target:IsA("Player") then target else leaderOf(target)
	local lead = if player then leads[player] else nil
	if not player or not lead then return nil end
	leads[player] = nil
	local _, human = getLiveCharacter(lead.model)
	if human then
		human:Move(Vector3.zero, false)
		human.WalkSpeed = CopyConfig.WalkSpeed
	end
	return player
end

function CopyService.isFollowing(model: Model): boolean
	return leaderOf(model) ~= nil
end

local function followerCount(player: Player): number
	local count = if leads[player] then 1 else 0
	for _, state in states do
		if state.target == player then count += 1 end
	end
	return count
end

local function sendState(player: Player, requestId: number?, accepted: boolean?, reason: string?)
	local state = states[player]
	if not state or player.Parent ~= Players then return end
	stateRemote:FireClient(player, {
		requestId = requestId,
		accepted = accepted,
		reason = reason,
		targetUserId = targetId(state),
		followerCount = followerCount(player),
		noobFollowing = leads[player] ~= nil,
		characterGeneration = state.generation,
	})
end

-- A reason is only given when the server ended the player's own link.
local function sendUnsolicited(player: Player, reason: string?)
	sendState(player, nil, nil, reason)
end

local function destroyBeam(follower: Player)
	local beamName = "CopyLine_" .. tostring(follower.UserId)
	local beam = beamsFolder:FindFirstChild(beamName)
	if beam then
		local typedBeam = beam :: Beam
		local first = typedBeam.Attachment0
		local second = typedBeam.Attachment1
		typedBeam:Destroy()
		if first then first:Destroy() end
		if second then second:Destroy() end
	end
	local _, _, root = getLiveCharacter(follower)
	if root then
		for _, suffix in { "Follower_", "Target_" } do
			local orphan = root:FindFirstChild("CopyLine" .. suffix .. tostring(follower.UserId))
			if orphan then orphan:Destroy() end
		end
	end
end

local function createBeam(follower: Player, target: Target)
	local _, _, followerRoot = getLiveCharacter(follower)
	local _, _, targetRoot = getLiveCharacter(target)
	if not followerRoot or not targetRoot then return end

	destroyBeam(follower)
	local attachment0 = Instance.new("Attachment")
	attachment0.Name = "CopyLineFollower_" .. tostring(follower.UserId)
	attachment0.Parent = followerRoot
	local attachment1 = Instance.new("Attachment")
	attachment1.Name = "CopyLineTarget_" .. tostring(follower.UserId)
	attachment1.Parent = targetRoot
	local beam = Instance.new("Beam")
	beam.Name = "CopyLine_" .. tostring(follower.UserId)
	beam.Attachment0 = attachment0
	beam.Attachment1 = attachment1
	beam.Width0 = 0.16
	beam.Width1 = 0.16
	beam.FaceCamera = true
	beam.LightEmission = 0.65
	beam.Color = ColorSequence.new(Color3.fromHSV((follower.UserId % 360) / 360, 0.9, 1))
	beam.Parent = beamsFolder
end

-- Name the owner explicitly. Automatic ownership can pick whichever player stands nearest, which
-- would leave a disconnecting follower without control of their own character.
local function returnOwnership(player: Player)
	local _, _, root = getLiveCharacter(player)
	if root and not root.Anchored then
		pcall(function() root:SetNetworkOwner(player) end)
	end
end

local function setServerOwnership(player: Player)
	local _, _, root = getLiveCharacter(player)
	if root then
		pcall(function() root:SetNetworkOwner(nil) end)
	end
end

local function clearEdge(follower: Player): Target?
	local state = states[follower]
	if not state or not state.target then return nil end
	local oldTarget = state.target
	state.target = nil
	state.sample = nil
	state.resolvedLeaderUserId = nil
	state.lastAppliedJumpId = state.jumpId
	destroyBeam(follower)
	local _, humanoid = getLiveCharacter(follower)
	if humanoid then
		humanoid:Move(Vector3.zero, false)
		humanoid.WalkSpeed = CopyConfig.WalkSpeed
	end
	returnOwnership(follower)
	return oldTarget
end

local function sendCount(player: Target?)
	if player and player:IsA("Player") then sendUnsolicited(player) end
end

local function wouldCreateCycle(follower: Player, candidate: Target): boolean
	local current: Target? = candidate
	local seen: { [Player]: boolean } = {}
	while current and current:IsA("Player") do
		if current == follower or seen[current] then return true end
		seen[current] = true
		local state = states[current]
		current = if state then state.target else nil
	end
	return false
end

local function setTarget(follower: Player, candidate: Target?): Target?
	local state = states[follower]
	if not state then return nil end
	local oldTarget = state.target
	if oldTarget == candidate then return oldTarget end
	if oldTarget then destroyBeam(follower) end
	state.target = candidate
	state.sample = nil
	state.resolvedLeaderUserId = nil
	state.lastAppliedJumpId = state.jumpId
	state.linkedAt = os.clock()
	if candidate then
		setServerOwnership(follower)
		createBeam(follower, candidate)
	else
		returnOwnership(follower)
	end
	return oldTarget
end

local practice: {[number]: Model} = {}
local sources: {[Model]: {generation: number, sample: MovementSample?}} = {}

local function validateCopyRequest(follower: Player, targetUserId: any): (Target?, string?)
	local candidate: Target? = nil
	if isValidUserId(targetUserId) then
		for _, player in Players:GetPlayers() do
			if player.UserId == targetUserId then
				candidate = player
				break
			end
		end
	elseif typeof(targetUserId) == "number" and isFinite(targetUserId) then
		-- sameMatch below limits a Noob to the players in its own session.
		candidate = practice[targetUserId]
	end
	if follower:GetAttribute("Eliminated") == true or not candidate or candidate == follower
		or candidate:IsA("Player") and candidate:GetAttribute("Eliminated") == true
		or not Targets.sameMatch(follower,candidate) then
		return nil, "Invalid target."
	end
	local _, _, followerRoot = getLiveCharacter(follower)
	local _, _, targetRoot = getLiveCharacter(candidate)
	if not followerRoot or not targetRoot then return nil, "Both players must be alive." end
	if (followerRoot.Position - targetRoot.Position).Magnitude > CopyConfig.CopyRange then
		return nil, "Target is out of range."
	end
	if wouldCreateCycle(follower, candidate) then return nil, "Copying would create a loop." end
	return candidate, nil
end

-- Malformed requests never come from the real client, so answering a few of them is enough.
local function rejectMalformed(player: Player, state: PlayerState, requestId: number, reason: string)
	local now = os.clock()
	if now - state.lastRejectAt < 0.25 then return end
	state.lastRejectAt = now
	sendState(player, requestId, false, reason)
end

local function onAction(player: Player, requestId: any, action: any, requestedTargetUserId: any)
	local state = states[player]
	if not state then return end
	if not isPositiveInteger(requestId) or requestId <= state.lastRequestId then return end
	state.lastRequestId = requestId
	if action ~= "CopyMe" and action ~= "Copy" and action ~= "Disconnect" and action ~= "Sync" then
		rejectMalformed(player, state, requestId, "Invalid action.")
		return
	end
	if action == "Sync" then
		if requestedTargetUserId ~= nil then
			rejectMalformed(player, state, requestId, "Invalid sync request.")
			return
		end
		local now = os.clock()
		if now - state.lastSyncAt < 0.25 then return end
		state.lastSyncAt = now
		sendState(player, requestId, true, nil)
		return
	end
	if action == "Disconnect" then
		if requestedTargetUserId ~= nil then
			rejectMalformed(player, state, requestId, "Invalid disconnect request.")
			return
		end
		local hadTarget = state.target ~= nil or leads[player] ~= nil
		releaseNoob(player)
		local oldTarget = clearEdge(player)
		local now = os.clock()
		-- Always acknowledge a real detach immediately. Idle repeated requests need
		-- no response every packet, which bounds reliable acknowledgement spam.
		if hadTarget or now - state.lastDisconnectAckAt >= 0.25 then
			state.lastDisconnectAckAt = now
			sendState(player, requestId, true, nil)
		end
		sendCount(oldTarget)
		return
	end

	local now = os.clock()
	if now - state.lastCopyAt < CopyConfig.CopyRequestCooldown then
		sendState(player, requestId, false, "Please wait before switching targets.")
		return
	end
	state.lastCopyAt = now
	local candidate, reason = validateCopyRequest(player, requestedTargetUserId)
	if not candidate then
		sendState(player, requestId, false, reason)
		return
	end
	if candidate:IsA("Model") then
		local leader = leaderOf(candidate)
		if leader and leader ~= player then
			sendState(player, requestId, false, "Noob is busy.")
			return
		end
	end
	if action == "CopyMe" then
		if not candidate:IsA("Model") or not candidate:GetAttribute("ClassicNoob") or not sources[candidate] then
			sendState(player, requestId, false, "Select the Noob.")
			return
		end
		for other, link in states do
			if other ~= player and link.target == candidate then
				sendState(player, requestId, false, "Noob is busy.")
				return
			end
		end
		-- Reverse atomically. A player leading the Noob never has an outgoing link.
		local previous = clearEdge(player)
		sources[candidate].sample = nil
		leads[player] = {model = candidate, playback = {resolvedLeaderUserId = player.UserId, lastAppliedJumpId = state.jumpId}}
		sendCount(previous)
		sendState(player, requestId, true, nil)
		return
	end
	releaseNoob(player)
	local oldTarget = setTarget(player, candidate)
	sendState(player, requestId, true, nil)
	sendCount(oldTarget)
	sendCount(candidate)
end

local function validDirection(value: any): Vector3?
	if typeof(value) ~= "Vector3" or not isFinite(value.X) or not isFinite(value.Y) or not isFinite(value.Z) then
		return nil
	end
	if math.abs(value.Y) > 0.1 then return nil end
	local horizontal = Vector3.new(value.X, 0, value.Z)
	if horizontal.Magnitude > CopyConfig.MaxDirectionMagnitude then return nil end
	return if horizontal.Magnitude > 1 then horizontal.Unit else horizontal
end

local function onMovement(player: Player, generation: any, sequence: any, direction: any, mode: any, jumpId: any, jumpEventId: any, matchId: unknown)
	local state = states[player]
	if not state or state.target then return end
	if player:GetAttribute("InCopyChaosLobby") == true or player:GetAttribute("Eliminated") == true
		or player:GetAttribute("MatchId") ~= matchId then return end
	if not isPositiveInteger(generation) or generation ~= state.generation then return end
	if not isPositiveInteger(sequence) or sequence <= state.sequence then return end
	if typeof(jumpId) ~= "number" or not isFinite(jumpId) or jumpId % 1 ~= 0 or jumpId < 0 or jumpId > 2147483647 then return end
	if typeof(jumpEventId) ~= "number" or not isFinite(jumpEventId) or jumpEventId % 1 ~= 0 or jumpEventId < 0 or jumpEventId > 2147483647 then return end
	if jumpId < state.jumpId or (mode ~= "Walk" and mode ~= "Run") then return end
	if jumpEventId ~= 0 and (jumpEventId ~= jumpId or jumpEventId < state.lastSeenJumpEventId) then return end
	-- A client counts at most one takeoff per sample. A bigger step would push the counter past every
	-- later legitimate jump and mute it for followers.
	if jumpId - state.jumpId > sequence - state.sequence then return end
	local horizontal = validDirection(direction)
	if not horizontal then return end
	local _, humanoid = getLiveCharacter(player)
	if not humanoid then return end

	local now = os.clock()
	if now - state.windowStartedAt >= 1 then
		state.windowStartedAt = now
		state.samplesInWindow = 0
	end
	state.samplesInWindow += 1
	if state.samplesInWindow > CopyConfig.MaxMovementSamplesPerSecond then return end
	local sequenceGap = sequence - state.sequence
	state.sequence = sequence
	state.jumpId = jumpId
	if jumpEventId > state.lastSeenJumpEventId then
		state.lastSeenJumpEventId = jumpEventId
		local maxJumpSequenceGap = CopyConfig.JumpRetransmitSamples + 1
		if sequenceGap <= maxJumpSequenceGap and now - state.lastJumpEventAt >= CopyConfig.JumpEventCooldown then
			state.acceptedJumpEventId = jumpEventId
			state.lastJumpEventAt = now
		end
	end
	humanoid.WalkSpeed = if mode == "Run" then CopyConfig.RunSpeed else CopyConfig.WalkSpeed
	state.sample = {
		characterGeneration = generation,
		sequence = sequence,
		direction = horizontal,
		mode = mode,
		jumpId = jumpId,
		jumpEventId = if jumpEventId > 0 and state.acceptedJumpEventId == jumpEventId then jumpEventId else nil,
		receivedAt = now,
	}
end

local function resolveLeader(start: Player): Target?
	local current = start
	local seen: { [Player]: boolean } = {}
	for _ = 1, #Players:GetPlayers() + 1 do
		if seen[current] then return nil end
		seen[current] = true
		local state = states[current]
		if not state then return nil end
		if not state.target then return current end
		if not Targets.sameMatch(current,state.target) or not getLiveCharacter(state.target) then return nil end
		if state.target:IsA("Model") then return state.target end
		current = state.target
	end
	return nil
end

local function applyMovement(humanoid: Humanoid, state: Playback, leader: Target?, now: number)
	local leaderState = if not leader then nil elseif leader:IsA("Model") then sources[leader] else states[leader]
	local sample = if leaderState then leaderState.sample else nil
	if not leader or not leaderState or not sample or sample.characterGeneration ~= leaderState.generation or now - sample.receivedAt > CopyConfig.StaleMovementTimeout then
		humanoid:Move(Vector3.zero, false)
		if leaderState and leaderState.sample then state.lastAppliedJumpId = leaderState.sample.jumpId end
		return
	end

	if state.resolvedLeaderUserId ~= Targets.id(leader) then
		state.resolvedLeaderUserId = Targets.id(leader)
		state.lastAppliedJumpId = sample.jumpId
	end
	humanoid.WalkSpeed = if sample.mode == "Run" then CopyConfig.RunSpeed else CopyConfig.WalkSpeed
	humanoid:Move(sample.direction, false)
	local jumpEventId = sample.jumpEventId
	if jumpEventId and jumpEventId > state.lastAppliedJumpId then
		-- Consume at first observation. If the follower is airborne, discard this
		-- edge so a retransmitted ID cannot fire much later on landing.
		state.lastAppliedJumpId = jumpEventId
		if humanoid.FloorMaterial ~= Enum.Material.Air then
			humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end
end

local function onStep()
	local now = os.clock()
	for follower, state in states do
		if not state.target then continue end
		local _, humanoid = getLiveCharacter(follower)
		if not humanoid then continue end
		local _, _, targetRoot = getLiveCharacter(state.target)
		local _, _, followerRoot = getLiveCharacter(follower)
		local reason: string? = nil
		if not targetRoot or not Targets.sameMatch(follower,state.target) then
			reason = "Your target is gone. You have control."
		elseif followerRoot and (followerRoot.Position - targetRoot.Position).Magnitude > CopyConfig.BreakRange then
			reason = "Too far apart. You have control."
		end
		if reason then
			sendCount(clearEdge(follower))
			sendUnsolicited(follower, reason)
			continue
		end
		local leader = resolveLeader(follower)
		applyMovement(humanoid, state, leader, now)
	end
	for player, lead in leads do
		local _, human = getLiveCharacter(lead.model)
		if human and states[player] and not states[player].target and Targets.sameMatch(player, lead.model) and getLiveCharacter(player) then
			applyMovement(human, lead.playback, player, now)
		else
			releaseNoob(player)
			sendCount(player)
		end
	end
end

local function clearRelations(player: Player)
	releaseNoob(player)
	local oldTarget = clearEdge(player)
	sendCount(oldTarget)
	for follower, state in states do
		if state.target == player then
			clearEdge(follower)
			sendUnsolicited(follower, "Your target is gone. You have control.")
		end
	end
	local state = states[player]
	if state then
		state.sample = nil
		state.sequence = 0
		state.jumpId = 0
		state.lastSeenJumpEventId = 0
		state.acceptedJumpEventId = 0
		state.lastJumpEventAt = -math.huge
		state.resolvedLeaderUserId = nil
	end
	if player.Parent == Players then sendUnsolicited(player) end
end

-- Session boundaries detach links without resetting packet counters on a live character.
function CopyService.detach(target: Target)
	sendCount(releaseNoob(target))
	if target:IsA("Player") then
		sendCount(clearEdge(target))
		local state = states[target]
		if state then state.sample = nil end
	else
		practice[Targets.id(target)] = nil
		sources[target] = nil
	end
	for follower,state in states do
		if state.target == target then
			clearEdge(follower)
			sendUnsolicited(follower, "Your target is out. You have control.")
		end
	end
	if target:IsA("Player") then sendUnsolicited(target) end
end

function CopyService.practiceSource(model: Model): (Vector3, boolean) -> ()
	local id = Targets.id(model)
	assert(id < -2147483647 and not practice[id])
	practice[id] = model
	local source: {generation: number, sample: MovementSample?} = {generation=1, sample=nil}
	sources[model] = source
	local sequence, jump = 0, 0
	return function(direction: Vector3, jumped: boolean)
		sequence += 1
		if jumped then jump += 1 end
		source.sample = {
			characterGeneration=1, sequence=sequence, direction=direction, mode="Walk",
			jumpId=jump, jumpEventId=if jumped then jump else nil, receivedAt=os.clock(),
		}
	end
end

-- The immediate target and how long the link has lasted.
function CopyService.link(player: Player): (Target?, number)
	local state = states[player]
	if not state or not state.target then return nil, 0 end
	return state.target, os.clock() - state.linkedAt
end

function CopyService.isLeading(player: Player): boolean
	return leads[player] ~= nil
end

-- True while the player is linked and the movement they mirror is fresh and non-zero.
function CopyService.isMirroring(player: Player): boolean
	local state = states[player]
	if not state or not state.target then return false end
	local leader = resolveLeader(player)
	local leaderState = if not leader then nil elseif leader:IsA("Model") then sources[leader] else states[leader]
	local sample = if leaderState then leaderState.sample else nil
	return sample ~= nil and sample.direction.Magnitude > 0.1
		and os.clock() - sample.receivedAt <= CopyConfig.StaleMovementTimeout
end

local function bindPlayer(player: Player)
	if states[player] then return end
	local state: PlayerState = {
		target = nil,
		generation = 0,
		sequence = 0,
		jumpId = 0,
		lastSeenJumpEventId = 0,
		acceptedJumpEventId = 0,
		lastJumpEventAt = -math.huge,
		sample = nil,
		lastCopyAt = -math.huge,
		lastRequestId = 0,
		lastSyncAt = -math.huge,
		lastDisconnectAckAt = -math.huge,
		lastRejectAt = -math.huge,
		windowStartedAt = os.clock(),
		samplesInWindow = 0,
		connections = {},
		characterDeathConnection = nil,
		lastAppliedJumpId = 0,
		resolvedLeaderUserId = nil,
		linkedAt = 0,
	}
	states[player] = state

	local function onCharacterAdded(character: Model)
		clearRelations(player)
		if state.characterDeathConnection then
			state.characterDeathConnection:Disconnect()
			state.characterDeathConnection = nil
		end
		state.generation += 1
		state.sequence = 0
		state.jumpId = 0
		state.lastSeenJumpEventId = 0
		state.acceptedJumpEventId = 0
		state.lastJumpEventAt = -math.huge
		state.sample = nil
		state.lastAppliedJumpId = 0
		state.resolvedLeaderUserId = nil
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			state.characterDeathConnection = humanoid.Died:Connect(function()
				clearRelations(player)
			end)
		end
		task.defer(function()
			if player.Parent == Players and player.Character == character then sendUnsolicited(player) end
		end)
	end

	table.insert(state.connections, player.CharacterAdded:Connect(onCharacterAdded))
	table.insert(state.connections, player.CharacterRemoving:Connect(function()
		clearRelations(player)
		if state.characterDeathConnection then
			state.characterDeathConnection:Disconnect()
			state.characterDeathConnection = nil
		end
	end))
	if player.Character then task.spawn(onCharacterAdded, player.Character) end
end

local function unbindPlayer(player: Player)
	clearRelations(player)
	local state = states[player]
	if state then
		for _, connection in state.connections do connection:Disconnect() end
		if state.characterDeathConnection then state.characterDeathConnection:Disconnect() end
		states[player] = nil
	end
	for follower, followerState in states do
		if followerState.target == player then
			clearEdge(follower)
			sendUnsolicited(follower)
		end
	end
end

local function ensureRemote(folder: Folder, name: string, className: string): Instance
	local instance = folder:FindFirstChild(name)
	if instance then
		assert(instance.ClassName == className, "Copy Chaos remote has incorrect class: " .. name)
		return instance
	end
	instance = Instance.new(className)
	instance.Name = name
	instance.Parent = folder
	return instance
end

function CopyService.start()
	local root = ReplicatedStorage:WaitForChild("CopyChaos") :: Folder
	local remotes = root:FindFirstChild("Remotes") :: Folder?
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = root
	end
	local folder = remotes :: Folder
	actionRemote = ensureRemote(folder, CopyProtocol.ActionRemoteName, "RemoteEvent") :: RemoteEvent
	stateRemote = ensureRemote(folder, CopyProtocol.StateRemoteName, "RemoteEvent") :: RemoteEvent
	movementRemote = ensureRemote(folder, CopyProtocol.MovementRemoteName, "UnreliableRemoteEvent") :: UnreliableRemoteEvent

	local existing = Workspace:FindFirstChild("CopyChaosConnections")
	if existing and existing:IsA("Folder") then existing:Destroy() end
	beamsFolder = Instance.new("Folder")
	beamsFolder.Name = "CopyChaosConnections"
	beamsFolder.Parent = Workspace

	actionRemote.OnServerEvent:Connect(onAction)
	movementRemote.OnServerEvent:Connect(onMovement)
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(unbindPlayer)
	for _, player in Players:GetPlayers() do bindPlayer(player) end
	-- Just before physics, so nothing that arrives from a client in between can replace the copied input.
	RunService.PreSimulation:Connect(onStep)
end

return CopyService
