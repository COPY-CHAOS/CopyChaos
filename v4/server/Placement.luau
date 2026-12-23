--!strict
-- Moves players between the lobby, arenas and the spectator deck. Shared by matches and practice.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local Copy = require(script.Parent.CopyService)

local Placement = {}

local SPECTATOR_GROUP = "CopySpectator"
local DECK_COLUMNS = 6
local homeSlot = 0

function Placement.start()
	PhysicsService:RegisterCollisionGroup(SPECTATOR_GROUP)
	PhysicsService:CollisionGroupSetCollidable(SPECTATOR_GROUP, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(SPECTATOR_GROUP, SPECTATOR_GROUP, false)
end

-- The player's root part, only while their character can take part in play.
function Placement.live(player: Player): BasePart?
	local character = player.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	local part = character and character:FindFirstChild("HumanoidRootPart")
	if player.Parent == Players and human and human.Health > 0 and part and part:IsA("BasePart")
		and part:IsDescendantOf(workspace) and not part.Anchored then
		return part
	end
	return nil
end

function Placement.move(player: Player, frame: CFrame)
	local part = Placement.live(player)
	if not part then return end
	local character = player.Character :: Model
	local human = character:FindFirstChildOfClass("Humanoid")
	if human and human.SeatPart then
		local weld = human.SeatPart:FindFirstChild("SeatWeld")
		if weld then weld:Destroy() end
		human.Sit = false
	end
	character:PivotTo(frame + Vector3.new(0, 4, 0))
	part.AssemblyLinearVelocity = Vector3.zero
	part.AssemblyAngularVelocity = Vector3.zero
end

function Placement.lobbyPad(): SpawnLocation
	return workspace.Lobby.SpawnPoints.Spawn01
end

local function detach(player: Player)
	local ok, reason = pcall(Copy.detach, player)
	if not ok then warn("Copy detach failed", reason) end
end

local function setGroup(character: Model, group: string)
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") then item.CollisionGroup = group end
	end
end

-- Back to the lobby with every round attribute cleared.
function Placement.home(player: Player)
	detach(player)
	player:SetAttribute("Eliminated", nil)
	player:SetAttribute("SpectatorTargetUserId", nil)
	player:SetAttribute("PerchLeft", nil)
	player:SetAttribute("MatchId", nil)
	player:SetAttribute("Practicing", nil)
	player:SetAttribute("PracticeStep", nil)
	player:SetAttribute("InCopyChaosLobby", true)
	if player.Parent ~= Players then return end
	local pad = Placement.lobbyPad()
	player.RespawnLocation = pad
	local character = player.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	if character and part and part:IsA("BasePart") then
		setGroup(character, "Default")
		if part.Anchored then
			part.Anchored = false
			pcall(function() part:SetNetworkOwner(player) end)
		end
		local human = character:FindFirstChildOfClass("Humanoid")
		if human and human.Health > 0 then human.WalkSpeed = 16 end
	end
	-- Spread a returning group out instead of stacking it on one pad.
	homeSlot = homeSlot % 9 + 1
	local column, row = (homeSlot - 1) % 3 - 1, math.floor((homeSlot - 1) / 3)
	Placement.move(player, pad.CFrame * CFrame.new(column * 4, 0, -row * 4))
end

-- Parks an eliminated player's body on the lobby's match overlook, where it cannot touch the round.
function Placement.hold(player: Player, slot: number)
	detach(player)
	player.RespawnLocation = Placement.lobbyPad()
	local character = player.Character
	local part = Placement.live(player)
	if not character or not part then return end
	local gallery = workspace.Lobby.SpectatorDeck.Gallery :: BasePart
	local column, row = (slot - 1) % DECK_COLUMNS, math.floor((slot - 1) / DECK_COLUMNS)
	local offset = Vector3.new((column - (DECK_COLUMNS - 1) / 2) * 6, gallery.Size.Y / 2, 8 - row * 5)
	Placement.move(player, CFrame.lookAlong(gallery.CFrame * offset, Vector3.zAxis))
	setGroup(character, SPECTATOR_GROUP)
	part.Anchored = true
end

return Placement
