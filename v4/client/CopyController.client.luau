--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")

local CopyHud = require(script.Parent.CopyHud)
local shared = ReplicatedStorage:WaitForChild("CopyChaos"):WaitForChild("Shared")
local Targets = require(shared.CopyTargets)
type Target = Targets.Target
local CopyConfig = require(shared:WaitForChild("CopyConfig") :: ModuleScript)
local CopyProtocol = require(shared:WaitForChild("CopyProtocol") :: ModuleScript)
local remotes = ReplicatedStorage:WaitForChild("CopyChaos"):WaitForChild("Remotes")
local copyAction = remotes:WaitForChild(CopyProtocol.ActionRemoteName) :: RemoteEvent
local copyState = remotes:WaitForChild(CopyProtocol.StateRemoteName) :: RemoteEvent
local movementSample = remotes:WaitForChild(CopyProtocol.MovementRemoteName) :: UnreliableRemoteEvent

local REFRESH_INTERVAL = 0.15
local MOVEMENT_INTERVAL = 1 / CopyConfig.MovementSampleRate
local COPY_LOCK_ACTION = "CopyChaosSuppressMovement"
local COPY_LOCK_PRIORITY = 3000
local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
local hud = CopyHud.mount(playerGui)

local highlight = Instance.new("Highlight")
highlight.Name = "CopyChaosSelection"
highlight.FillColor = Color3.fromRGB(90, 238, 221)
highlight.FillTransparency = 0.68
highlight.OutlineColor = Color3.fromRGB(204, 255, 249)
highlight.DepthMode = Enum.HighlightDepthMode.Occluded
highlight.Enabled = false
highlight.Parent = workspace

local selectedPlayer: Target? = nil
local selectedCharacter: Model? = nil
local currentTargetUserId: number? = nil
local followerCount = 0
local noobFollowing = false
local pendingReverseId: number? = nil
local characterGeneration: number? = nil
local sequence = 0
local jumpId = 0
local jumpRepeatsRemaining = 0
local sampleElapsed = 0
local refreshElapsed = 0
local requestId = 0
local latestAppliedAck = 0
local pendingCopyTargetId: number? = nil
local pendingCopyRequestId: number? = nil
local pendingDisconnectId: number? = nil
local notice: string? = nil
local movementLocked = false
local lastMode: string? = nil

local getLiveCharacter = Targets.live
local function candidates(): {Target}
	local result: {Target} = {}
	for _,player in Players:GetPlayers() do table.insert(result,player) end
	local practice = workspace:FindFirstChild("PracticeTargets")
	if practice then
		for _,model in practice:GetChildren() do
			if model:IsA("Model") and model:GetAttribute("PracticeId") then table.insert(result,model) end
		end
	end
	return result
end

local function getNearbyCharacter(player: Target, origin: Vector3): Model?
	if player == localPlayer or not Targets.sameMatch(localPlayer,player) then
		return nil
	end
	local character, _, root = getLiveCharacter(player)
	if root and (root.Position - origin).Magnitude <= CopyConfig.CopyRange then
		return character
	end
	return nil
end

local function setSelection(player: Target?, character: Model?)
	selectedPlayer = player
	selectedCharacter = character
	highlight.Adornee = character
	highlight.Enabled = character ~= nil
end

-- Shift on keyboards, the RUN button on touch screens.
local function wantsRun(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or localPlayer:GetAttribute("Running") == true
end

-- Lobby visitors and spectators never send movement or start links.
local function inPlay(): boolean
	return localPlayer:GetAttribute("InCopyChaosLobby") ~= true and localPlayer:GetAttribute("Eliminated") ~= true
end

-- Roblox's control script sends the player's input to the character every frame, including "stand still".
-- While the server drives a follower, those calls overwrite about one physics step in five and make the
-- follower visibly slower than the player they copy. So the script keeps running, and keeps track of held
-- keys and the touch stick, but its output is dropped until the link ends. Breaking away is then instant.
local controls: any = nil
local sendInput: any = nil
local function dropInput() end
local function holdControls(held: boolean)
	if not controls then return end
	if sendInput then
		controls.moveFunction = if held then dropInput else sendInput
	elseif held then
		controls:Disable() -- A future control script without moveFunction. Held keys need a second press.
	else
		controls:Enable()
	end
end
task.spawn(function()
	local module = localPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 15)
	if not module or not module:IsA("ModuleScript") then return end
	local ok, result = pcall(function() return (require(module) :: any):GetControls() end)
	if not ok or type(result) ~= "table" then return end
	controls = result
	if type(result.moveFunction) == "function" then sendInput = result.moveFunction end
	holdControls(movementLocked)
end)

local function setMovementLocked(locked: boolean)
	if movementLocked == locked then
		return
	end
	movementLocked = locked
	holdControls(locked)
	if locked then
		ContextActionService:BindActionAtPriority(
			COPY_LOCK_ACTION,
			function()
				return Enum.ContextActionResult.Sink
			end,
			false,
			COPY_LOCK_PRIORITY,
			Enum.PlayerActions.CharacterJump
		)
	else
		ContextActionService:UnbindAction(COPY_LOCK_ACTION)
	end
	local _, humanoid = getLiveCharacter(localPlayer)
	if humanoid and not locked then
		humanoid.WalkSpeed = if wantsRun() then CopyConfig.RunSpeed else CopyConfig.WalkSpeed
	end
end

local function refreshHud(nearby: { Target })
	local targetName: string? = nil
	if currentTargetUserId then
		targetName = "Linked"
		for _,target in candidates() do
			if Targets.id(target) == currentTargetUserId then targetName = target.Name break end
		end
	end
	if pendingCopyTargetId and not currentTargetUserId then
		targetName = "Connecting..."
	end
	-- Other interface scripts read this local attribute for sounds and hints.
	localPlayer:SetAttribute("Copying", if currentTargetUserId then targetName else nil)
	hud.render(nearby, selectedPlayer, targetName, followerCount, notice, noobFollowing)
end

local function collectNearby(): { Target }
	local nearby: { Target } = {}
	local _, _, localRoot = getLiveCharacter(localPlayer)
	local selectionIsCurrent = false
	if localRoot and inPlay() then
		for _, player in candidates() do
			local character = getNearbyCharacter(player, localRoot.Position)
			if character then
				table.insert(nearby, player)
				if player == selectedPlayer and character == selectedCharacter then
					selectionIsCurrent = true
				end
			end
		end
	end
	if #nearby == 1 and nearby[1]:IsA("Model") and not selectionIsCurrent then
		setSelection(nearby[1], (getLiveCharacter(nearby[1])))
	elseif selectedPlayer and not selectionIsCurrent then
		setSelection(nil, nil)
	end
	table.sort(nearby, function(first, second)
		return first.Name < second.Name
	end)
	return nearby
end

local function nextRequestId(): number
	requestId += 1
	return requestId
end

local function sendAction(action: string, targetUserId: number?): number
	local id = nextRequestId()
	copyAction:FireServer(id, action, targetUserId)
	return id
end

local function requestCopy()
	local target = selectedPlayer
	local _, _, localRoot = getLiveCharacter(localPlayer)
	if not target or not localRoot then
		notice = "Select a nearby player first"
		return
	end
	local character = getNearbyCharacter(target, localRoot.Position)
	if not character then
		setSelection(nil, nil)
		notice = "That player is out of range"
		return
	end
	if target == localPlayer then
		return
	end
	notice = nil
	pendingCopyTargetId = Targets.id(target)
	if not currentTargetUserId then
		setMovementLocked(true)
	end
	pendingCopyRequestId = sendAction("Copy", Targets.id(target))
	refreshHud(collectNearby())
end

local function disconnectImmediately()
	if not currentTargetUserId and not pendingCopyTargetId and not noobFollowing and not pendingReverseId then
		return
	end
	pendingReverseId = nil
	noobFollowing = false
	-- Restore local controls and the HUD before the reliable request reaches the server.
	currentTargetUserId = nil
	pendingCopyTargetId = nil
	pendingCopyRequestId = nil
	setMovementLocked(false)
	local id = nextRequestId()
	pendingDisconnectId = id
	copyAction:FireServer(id, "Disconnect", nil)
	notice = nil
	refreshHud(collectNearby())
end

hud.onSelect(function(player: Target)
	local _, _, localRoot = getLiveCharacter(localPlayer)
	if localRoot then
		local character = getNearbyCharacter(player, localRoot.Position)
		if character then
			setSelection(player, character)
			notice = nil
		end
	end
	refreshHud(collectNearby())
end)

hud.onClear(function()
	setSelection(nil, nil)
	notice = nil
	refreshHud(collectNearby())
end)

hud.onCopy(function()
	if selectedPlayer and selectedPlayer:IsA("Model") and currentTargetUserId == Targets.id(selectedPlayer) then
		disconnectImmediately()
	else
		requestCopy()
	end
end)
hud.onCopyMe(function()
	if noobFollowing or pendingReverseId then
		disconnectImmediately()
	elseif selectedPlayer and selectedPlayer:IsA("Model") then
		pendingReverseId = sendAction("CopyMe", Targets.id(selectedPlayer))
	end
end)
hud.onDisconnect(disconnectImmediately)

copyState.OnClientEvent:Connect(function(message: CopyProtocol.CopyStateMessage)
	if typeof(message) ~= "table" then
		return
	end
	if pendingDisconnectId and message.requestId == nil and (message.targetUserId ~= nil or message.noobFollowing) then
		-- Ignore stale connected snapshots while a Disconnect request is in flight.
		return
	end
	if pendingDisconnectId and message.requestId == nil and message.targetUserId == nil then
		-- A server-side death/removal may have already detached us and sent this state.
		latestAppliedAck = math.max(latestAppliedAck, pendingDisconnectId)
		pendingDisconnectId = nil
	end
	if pendingDisconnectId and message.requestId and message.requestId < pendingDisconnectId then
		-- A prior switch acknowledgement must not undo an immediate local disconnect.
		return
	end
	if message.requestId then
		if message.requestId < latestAppliedAck then
			return
		end
		latestAppliedAck = message.requestId
		if pendingReverseId and message.requestId >= pendingReverseId then pendingReverseId = nil end
		if pendingDisconnectId and message.requestId >= pendingDisconnectId then
			pendingDisconnectId = nil
		end
		if pendingCopyRequestId and message.requestId >= pendingCopyRequestId then
			pendingCopyTargetId = nil
			pendingCopyRequestId = nil
		end
		if message.accepted == false then
			notice = message.reason or "Copy request rejected"
		else
			notice = nil
		end
	elseif type(message.reason) == "string" then
		notice = message.reason
	end
	if type(message.followerCount) == "number" then
		followerCount = math.max(0, math.floor(message.followerCount))
	end
	if type(message.characterGeneration) == "number" and message.characterGeneration ~= characterGeneration then
		characterGeneration = message.characterGeneration
		sequence = 0
		jumpId = 0
		jumpRepeatsRemaining = 0
	end
	noobFollowing = message.noobFollowing == true
	currentTargetUserId = message.targetUserId
	if currentTargetUserId then
		pendingCopyTargetId = nil
	end
	setMovementLocked(currentTargetUserId ~= nil or pendingCopyTargetId ~= nil)
	refreshHud(collectNearby())
end)

local function onTakeoff()
	if not inPlay() or currentTargetUserId or pendingCopyTargetId or not characterGeneration then return end
	jumpId += 1
	jumpRepeatsRemaining = CopyConfig.JumpRetransmitSamples
end

local function onCharacterAdded(character: Model)
	pendingReverseId = nil
	noobFollowing = false
	setSelection(nil, nil)
	lastMode = nil
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		-- One event per real takeoff. JumpRequest repeats while the key is held, which would run the
		-- counter ahead of the jumps other players can actually see.
		humanoid.StateChanged:Connect(function(_, state)
			if state == Enum.HumanoidStateType.Jumping then onTakeoff() end
		end)
		if currentTargetUserId or pendingCopyTargetId then
			setMovementLocked(true)
		else
			humanoid.WalkSpeed = CopyConfig.WalkSpeed
		end
	end
	refreshHud(collectNearby())
end

localPlayer.CharacterRemoving:Connect(function()
	setSelection(nil, nil)
	currentTargetUserId = nil
	pendingCopyTargetId = nil
	pendingCopyRequestId = nil
	pendingDisconnectId = nil
	lastMode = nil
	setMovementLocked(false)
	refreshHud(collectNearby())
end)
localPlayer.CharacterAdded:Connect(onCharacterAdded)
if localPlayer.Character then
	task.spawn(onCharacterAdded, localPlayer.Character)
end

-- A lobby jump must never be retransmitted on entry to the next arena.
localPlayer:GetAttributeChangedSignal("MatchId"):Connect(function()
	jumpRepeatsRemaining = 0
	lastMode = nil
end)

local function sendMovementSample()
	if not inPlay() then return end
	local generation = characterGeneration
	if not generation or currentTargetUserId or pendingCopyTargetId then
		return
	end
	local _, humanoid = getLiveCharacter(localPlayer)
	if not humanoid then
		return
	end
	local mode = if wantsRun() then "Run" else "Walk"
	if mode ~= lastMode then
		humanoid.WalkSpeed = if mode == "Run" then CopyConfig.RunSpeed else CopyConfig.WalkSpeed
		lastMode = mode
	end
	local direction = humanoid.MoveDirection
	direction = Vector3.new(direction.X, 0, direction.Z)
	if direction.Magnitude > 1 then
		direction = direction.Unit
	end
	sequence += 1
	local repeatedJumpId = jumpId
	local jumpEventId = if jumpRepeatsRemaining > 0 then jumpId else 0
	if jumpRepeatsRemaining > 0 then
		jumpRepeatsRemaining -= 1
	end
	movementSample:FireServer(generation, sequence, direction, mode, repeatedJumpId, jumpEventId, localPlayer:GetAttribute("MatchId"))
end

local function requestInitialState()
	local id = nextRequestId()
	copyAction:FireServer(id, "Sync", nil)
end

requestInitialState()
RunService.Heartbeat:Connect(function(deltaTime)
	refreshElapsed += deltaTime
	if refreshElapsed >= REFRESH_INTERVAL then
		refreshElapsed %= REFRESH_INTERVAL
		refreshHud(collectNearby())
	end
	sampleElapsed += deltaTime
	if sampleElapsed >= MOVEMENT_INTERVAL then
		sampleElapsed %= MOVEMENT_INTERVAL
		sendMovementSample()
	end
end)
