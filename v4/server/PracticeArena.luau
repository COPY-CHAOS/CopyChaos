--!strict
-- A private floating platform with a Noob and one disappearing tile. It teaches the game step by step,
-- and the server decides when each step is done.
local Run = game:GetService("RunService")
local config = require(game:GetService("ReplicatedStorage").CopyChaos.Shared.MatchConfig)
local Coins = require(script.Parent.Coins)
local Copy = require(script.Parent.CopyService)
local HazardControllers = require(script.Parent.HazardControllers)
local Placement = require(script.Parent.Placement)
local Practice = require(script.Parent.Practice)

local PracticeArena = {}

-- PracticeStep: 1 copy the Noob, 2 disconnect, 3 Copy Me, 4 watch the orange tile, 5 finished.
local FINISHED = 5
local COPY_SECONDS = 2.5
local LEAD_SECONDS = 2.5
local HAZARD_SECONDS = config.Hazards.TileRest + config.Hazards.TileWarning + config.Hazards.TileGone
local CELL = 8
local GRID = 6
-- Far from the lobby, both arenas and each other.
local ORIGIN = Vector3.new(-1400, 140, 0)
local SPACING = 160

type Session = {
	slot: number,
	model: Model,
	noob: Practice.Noob,
	tile: HazardControllers.Controller,
	spawn: CFrame,
	step: number,
	held: number,
	character: Model,
	recoveredAt: number,
}
local sessions: { [Player]: Session } = {}
local serial = 0

local function build(slot: number): (Model, BasePart, CFrame)
	local model = Instance.new("Model")
	model.Name = "PracticeArena"
	local source = workspace:FindFirstChild("Arena")
	local look = source and source:FindFirstChild("Platform") :: BasePart?
	local origin = ORIGIN + Vector3.new(0, 0, slot * SPACING)
	local tile: BasePart? = nil
	for column = 1, GRID do
		for row = 1, GRID do
			local hole = column == 5 and row == 3
			local part = Instance.new("Part")
			part.Name = if hole then "Tile" else "PracticeFloor"
			part.Anchored = true
			part.Size = Vector3.new(if hole then CELL - 0.5 else CELL, 4, if hole then CELL - 0.5 else CELL)
			part.Position = origin + Vector3.new((column - 3.5) * CELL, -2, (row - 3.5) * CELL)
			part.Color = if hole then Color3.fromRGB(31, 133, 173) elseif look then look.Color else Color3.fromRGB(39, 48, 81)
			part.Material = if hole then Enum.Material.Neon elseif look then look.Material else Enum.Material.SmoothPlastic
			part.TopSurface = Enum.SurfaceType.Smooth
			part.Parent = model
			if hole then tile = part end
		end
	end
	model.Parent = workspace
	return model, tile :: BasePart, CFrame.new(origin + Vector3.new(-8, 0, 8))
end

local function setStep(player: Player, session: Session, step: number)
	session.step = step
	session.held = 0
	player:SetAttribute("PracticeStep", step)
	if step == 4 then session.tile.start() end
	if step == FINISHED then Coins.completeTutorial(player) end
end

function PracticeArena.active(player: Player): boolean
	return sessions[player] ~= nil
end

function PracticeArena.start(player: Player)
	local character = player.Character
	if sessions[player] or not character or not Placement.live(player) then return end
	local used: { [number]: boolean } = {}
	for _, other in sessions do used[other.slot] = true end
	local slot = 1
	while used[slot] do slot += 1 end
	serial += 1
	local id = -serial -- Never collides with the positive match serials.
	local model, tile, spawn = build(slot)
	local session: Session = {
		slot = slot,
		model = model,
		noob = Practice.spawn(spawn.Position + Vector3.new(10, 3, -8), id),
		tile = HazardControllers.createDisappearingTiles({ tile }, {
			warningSeconds = config.Hazards.TileWarning,
			disappearedSeconds = config.Hazards.TileGone,
			restSeconds = config.Hazards.TileRest,
		}),
		spawn = spawn,
		step = 0,
		held = 0,
		character = character,
		recoveredAt = os.clock(), -- Arriving counts as a move, see advance().
	}
	sessions[player] = session
	player:SetAttribute("InCopyChaosLobby", false)
	player:SetAttribute("Practicing", true)
	player:SetAttribute("MatchId", id)
	Placement.move(player, spawn)
	setStep(player, session, 1)
end

function PracticeArena.stop(player: Player)
	local session = sessions[player]
	if not session then return end
	sessions[player] = nil
	session.noob.stop()
	session.tile.destroy()
	session.model:Destroy()
	Placement.home(player)
end

local function advance(player: Player, session: Session, dt: number)
	local part = Placement.live(player)
	if player.Character ~= session.character or not part then
		PracticeArena.stop(player)
		return
	end
	-- The client can report its old position for a moment after the move, so count each fall once.
	if part.Position.Y < session.spawn.Position.Y - 14 and os.clock() - session.recoveredAt > 0.6 then
		session.recoveredAt = os.clock()
		Copy.detach(player)
		Placement.move(player, session.spawn)
		player:SetAttribute("PracticeFalls", (player:GetAttribute("PracticeFalls") or 0) + 1)
	end
	local target = Copy.link(player)
	local leading = Copy.isLeading(player)
	local holding = if session.step == 1 then target ~= nil
		elseif session.step == 2 then target == nil
		elseif session.step == 3 then leading and part.AssemblyLinearVelocity.Magnitude > 2
		else true
	-- Steps 1 and 3 add up over time, so letting go early does not start them again.
	if holding then session.held += dt end
	local needed = if session.step == 1 then COPY_SECONDS
		elseif session.step == 2 then 0
		elseif session.step == 3 then LEAD_SECONDS
		elseif session.step == 4 then HAZARD_SECONDS
		else math.huge
	if holding and session.held >= needed then setStep(player, session, session.step + 1) end
end

function PracticeArena.run()
	local elapsed = 0
	Run.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.1 then return end
		local step = elapsed
		elapsed = 0
		for player, session in sessions do advance(player, session, step) end
	end)
end

return PracticeArena
