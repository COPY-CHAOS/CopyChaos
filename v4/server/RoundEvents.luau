--!strict
-- Seven in-round events on top of the existing floor/fixture hazards. Everything here is
-- server-driven and telegraphed; the client only ever displays an announcement. No threads:
-- MatchService calls step() every fifth of a second with the same clock FloorHazard uses.
local Players = game:GetService("Players")
local root = game:GetService("ReplicatedStorage").CopyChaos
local config = require(root.Shared.MatchConfig)
local Coins = require(script.Parent.Coins)

local EVENTS = config.Events

local Events = {}

type State = {
	arena: any,
	remote: RemoteEvent,
	random: Random,
	lightningAt: number,
	windAt: number,
	coinRingAt: number,
	frenzyUntil: number,
	frenzyFired: { [number]: boolean },
	surgeUntil: number,
	surgeFired: { [number]: boolean },
	lavaFired: boolean,
	suddenDeathFired: boolean,
	windForces: { Attachment },
	surgeLifts: { Attachment },
	windUntil: number,
	eventSeq: number,
	coinRing: any?,
	ringReceipt: number,
}

local state: State? = nil
local ringReceiptCounter = 0

local function announce(s: State, text: string, soundKey: string)
	s.eventSeq += 1
	s.remote:SetAttribute("Event", text)
	s.remote:SetAttribute("EventSound", soundKey)
	s.remote:SetAttribute("EventId", s.eventSeq)
	s.remote:SetAttribute("EventUntil", workspace:GetServerTimeNow() + 2.6)
end

local function liveEntrants(current: any): { { player: Player, entrant: any, root: BasePart } }
	local list = {}
	for player, entrant in current.entrants do
		if entrant.order then continue end
		local character = entrant.character
		local part = character and character:FindFirstChild("HumanoidRootPart")
		if part and part:IsA("BasePart") then
			table.insert(list, { player = player, entrant = entrant, root = part })
		end
	end
	return list
end

local function destroyForces(list: { Attachment })
	for _, attachment in list do
		if attachment.Parent then
			local force = attachment:FindFirstChildWhichIsA("VectorForce")
			if force then force:Destroy() end
			attachment:Destroy()
		end
	end
	table.clear(list)
end

local function addForce(part: BasePart, direction: Vector3, strength: number): Attachment?
	if not part.Parent then return nil end
	local attachment = Instance.new("Attachment")
	attachment.Name = "RoundEventForce"
	local force = Instance.new("VectorForce")
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Attachment0 = attachment
	force.Force = direction * part.AssemblyMass * strength
	force.Parent = attachment
	attachment.Parent = part
	return attachment
end

local function clearEventAttributes(remote: RemoteEvent)
	for _, name in { "Event", "EventSound", "EventId", "EventUntil" } do remote:SetAttribute(name, nil) end
end

function Events.roundStart(current: any, remote: RemoteEvent)
	Events.roundEnd(current)
	state = {
		arena = current.arena,
		remote = remote,
		random = Random.new(),
		lightningAt = EVENTS.LightningInterval, -- first strike lands one interval after GO, and only in range
		windAt = 10 + EVENTS.WindIntervalMin,
		coinRingAt = 20,
		frenzyUntil = 0,
		frenzyFired = {},
		surgeUntil = 0,
		surgeFired = {},
		lavaFired = false,
		suddenDeathFired = false,
		windForces = {},
		surgeLifts = {},
		windUntil = 0,
		eventSeq = 0,
		coinRing = nil,
		ringReceipt = 0,
	}
	clearEventAttributes(remote)
end

function Events.roundEnd(_current: any)
	local s = state
	if not s then return end
	state = nil
	destroyForces(s.windForces)
	destroyForces(s.surgeLifts)
	local ring = s.coinRing
	if ring then
		if ring.connection then ring.connection:Disconnect() end
		if ring.part.Parent then ring.part:Destroy() end
	end
	clearEventAttributes(s.remote)
end

function Events.frenzyActive(_current: any): boolean
	local s = state
	return s ~= nil and os.clock() < s.frenzyUntil
end

local function fireLightning(current: any, elapsed: number)
	local s = state
	assert(s)
	local candidates = liveEntrants(current)
	for i = #candidates, 2, -1 do
		local j = s.random:NextInteger(1, i)
		candidates[i], candidates[j] = candidates[j], candidates[i]
	end
	local struck = 0
	for _, candidate in candidates do
		if struck >= EVENTS.LightningTargets then break end
		if s.arena.WarnCellAt and s.arena.WarnCellAt(candidate.root.Position, elapsed, EVENTS.LightningLead, EVENTS.LightningGone) then
			struck += 1
		end
	end
	if struck > 0 then announce(s, "LIGHTNING!", "Warn") end
end

local function startWind(current: any, now: number)
	local s = state
	assert(s)
	local angle = s.random:NextNumber(0, math.pi * 2)
	local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
	for _, candidate in liveEntrants(current) do
		local attachment = addForce(candidate.root, direction, EVENTS.WindAccel)
		if attachment then
			table.insert(s.windForces, attachment)
			candidate.entrant.windUntil = now + EVENTS.WindLength
		end
	end
	s.windUntil = now + EVENTS.WindLength
	announce(s, "WIND GUST!", "Warn")
end

local function startCoinRing(current: any, now: number)
	local s = state
	assert(s)
	if s.coinRing then return end
	local position = s.arena.RandomSolidPosition and s.arena.RandomSolidPosition(s.random)
	if not position then return end
	ringReceiptCounter += 1
	local receipt = ringReceiptCounter
	s.ringReceipt = receipt
	local part = Instance.new("Part")
	part.Name = "CoinRingPickup"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = true
	part.Size = Vector3.new(4.2, 0.35, 4.2)
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 198, 41)
	part.CFrame = CFrame.new(position + Vector3.yAxis * 2.2)
	-- A soft beacon column so the ring reads from across the arena, plus sparkles.
	local pillar = Instance.new("Part")
	pillar.Name = "CoinRingBeacon"
	pillar.Anchored = true
	pillar.CanCollide = false
	pillar.CanQuery = false
	pillar.CanTouch = false
	pillar.Massless = true
	pillar.Size = Vector3.new(1.4, 26, 1.4)
	pillar.Material = Enum.Material.Neon
	pillar.Color = Color3.fromRGB(255, 214, 110)
	pillar.Transparency = 0.55
	pillar.CFrame = CFrame.new(position + Vector3.yAxis * 13)
	pillar.Parent = part
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "Sparkle"
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Rate = 14
	sparkles.Lifetime = NumberRange.new(0.6, 1.1)
	sparkles.Speed = NumberRange.new(1.5, 3.5)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.LightEmission = 0.9
	sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 222, 130))
	sparkles.Size = NumberSequence.new(0.5, 0)
	sparkles.Parent = part
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 214, 110)
	light.Range = 12
	light.Brightness = 2.4
	light.Parent = part
	part.Parent = current.arena.Model
	local ring = {
		part = part,
		baseY = part.Position.Y,
		spin = 0,
		claims = {},
		claimed = 0,
		expiresAt = now + EVENTS.CoinRingLength,
		receipt = receipt,
		connection = nil :: RBXScriptConnection?,
	}
	ring.connection = part.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorWhichIsA("Model")
		if not character then return end
		local player = Players:GetPlayerFromCharacter(character)
		if not player then return end
		local entrant = current.entrants[player]
		if not entrant or entrant.order then return end
		if ring.claims[player] then return end
		ring.claims[player] = true
		ring.claimed += 1
		Coins.award(player, "CoinRing", ring.receipt, EVENTS.CoinRingPay, EVENTS.CoinRingXp)
		if ring.claimed >= EVENTS.CoinRingMaxClaims then
			if ring.part.Parent then ring.part:Destroy() end
			s.coinRing = nil
			if ring.connection then ring.connection:Disconnect() end
		end
	end)
	s.coinRing = ring
	announce(s, "COIN RING!", "Coin")
end

function Events.step(current: any, elapsed: number, progress: number, now: number, dt: number)
	local s = state
	if not s then return end

	-- Coin ring lifetime and idle spin.
	local ring = s.coinRing
	if ring then
		if now >= ring.expiresAt or not ring.part.Parent then
			if ring.connection then ring.connection:Disconnect() end
			if ring.part.Parent then ring.part:Destroy() end
			s.coinRing = nil
		else
			ring.spin += dt * 1.8
			ring.part.CFrame = CFrame.new(ring.part.Position.X, ring.baseY + math.sin(now * 2) * 0.35, ring.part.Position.Z)
				* CFrame.Angles(0, ring.spin, 0)
		end
	end

	-- Wind gust lifetime.
	if s.windUntil > 0 and now >= s.windUntil then
		destroyForces(s.windForces)
		s.windUntil = 0
		for _, candidate in liveEntrants(current) do
			candidate.entrant.windUntil = 0
		end
	end

	-- Lightning from 25% on, every few seconds.
	if progress >= EVENTS.LightningFrom and elapsed >= s.lightningAt then
		s.lightningAt = elapsed + EVENTS.LightningInterval
		fireLightning(current, elapsed)
	end

	-- Wind from 15% on, loosely periodic.
	if progress >= EVENTS.WindFrom and elapsed >= s.windAt then
		s.windAt = elapsed + s.random:NextNumber(EVENTS.WindIntervalMin, EVENTS.WindIntervalMax)
		startWind(current, now)
	end

	-- Lava Surge: one permanent outer ring at 55%.
	if not s.lavaFired and progress >= EVENTS.LavaSurgeAt then
		s.lavaFired = true
		if s.arena.CollapseOuterRing and s.arena.CollapseOuterRing(elapsed, EVENTS.LavaSurgeWarn) then
			announce(s, "LAVA SURGE!", "Collapse")
		end
	end

	-- Sudden Death: the last outer ring goes at 85%.
	if not s.suddenDeathFired and progress >= EVENTS.SuddenDeathAt then
		s.suddenDeathFired = true
		if s.arena.CollapseOuterRing and s.arena.CollapseOuterRing(elapsed, EVENTS.SuddenDeathWarn) then
			announce(s, "SUDDEN DEATH!", "Collapse")
		end
	end

	-- Copy Frenzy windows.
	for index, at in ipairs(EVENTS.FrenzyWindows) do
		if not s.frenzyFired[index] and progress >= at then
			s.frenzyFired[index] = true
			s.frenzyUntil = now + EVENTS.FrenzyLength
			announce(s, "COPY FRENZY!", "Gift")
		end
	end

	-- Low gravity surges.
	for index, at in ipairs(EVENTS.SkySurgeAt) do
		if not s.surgeFired[index] and progress >= at then
			s.surgeFired[index] = true
			for _, candidate in liveEntrants(current) do
				local direction = Vector3.yAxis
				local attachment = addForce(candidate.root, direction, workspace.Gravity * EVENTS.SkySurgeLift)
				if attachment then table.insert(s.surgeLifts, attachment) end
			end
			s.surgeUntil = now + EVENTS.SkySurgeLength
			announce(s, "LOW GRAVITY!", "Gift")
		end
	end
	if s.surgeUntil > 0 and now >= s.surgeUntil then
		destroyForces(s.surgeLifts)
		s.surgeUntil = 0
	end

	-- Coin ring spawns.
	if progress >= EVENTS.CoinRingFrom and elapsed >= s.coinRingAt then
		s.coinRingAt = elapsed + EVENTS.CoinRingInterval
		startCoinRing(current, now)
	end
end

return Events
