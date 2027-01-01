--!strict
-- Round lifecycle: Waiting > Countdown > Prepare > Active > Intermission > Waiting.
-- Everything a round owns lives in one Round record, so ending it cannot leave stale state behind.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local root = game:GetService("ReplicatedStorage").CopyChaos
local config = require(root.Shared.MatchConfig)
local layout = require(root.Shared.LobbyConfig)
local Queue = require(script.Parent.MatchQueue)
local Zone = require(script.Parent.QueueZone)
local Templates = require(script.Parent.ArenaTemplateService)
local Copy = require(script.Parent.CopyService)
local Coins = require(script.Parent.Coins)
local Placement = require(script.Parent.Placement)
local Practice = require(script.Parent.Practice)
local PracticeArena = require(script.Parent.PracticeArena)
local Scoring = require(script.Parent.Scoring)
local Badges = require(script.Parent.Badges)
local Leaderboard = require(script.Parent.Leaderboard)
local Events = require(script.Parent.RoundEvents)

type Entrant = {
	player: Player,
	character: Model,
	slot: number,
	spawn: CFrame,
	seconds: number,
	copySeconds: number,
	-- Elimination order. Nil while still in play.
	order: number?,
	reason: string?,
	left: boolean,
	-- Went back to the lobby after being eliminated.
	home: boolean,
	perched: boolean,
	perch: number,
	airborne: number,
	-- Last accepted position. Nil accepts the next one, for example after a server move.
	position: Vector3?,
	checkedAt: number,
	travel: number,
	-- Server Wind Gusts push characters; the anti-cheat allowance relaxes while one blows.
	windUntil: number,
}
type Round = {
	serial: number,
	map: string,
	variation: config.Variation,
	arena: any,
	entrants: { [Player]: Entrant },
	total: number,
	active: boolean,
	goAt: number,
	endsAt: number,
	eliminations: number,
	fallY: number,
}

local Match = {}
local live = Placement.live
local move = Placement.move
local studio = Run:IsStudio()
local minimum = if studio then config.StudioMinimum else math.max(2, config.Minimum)
local round: Round? = nil
local serial = 0
local rotation = 1
local readyAt = 0
local lifts: { [Model]: Attachment } = {}

local remote = Instance.new("RemoteEvent")
remote.Name = "MatchAction"
local results = Instance.new("RemoteEvent")
results.Name = "Results"
-- Server to client only: { kind = "Out", ... }
local notice = Instance.new("RemoteEvent")
notice.Name = "MatchNotice"

local function safely(label: string, callback: () -> ())
	local ok, reason = pcall(callback)
	if not ok then warn("Match " .. label, reason) end
end

-- Sky Islands low gravity is a force on each character, so workspace.Gravity never changes.
local function lift(character: Model)
	local part = character:FindFirstChild("HumanoidRootPart")
	if not part or not part:IsA("BasePart") or lifts[character] then return end
	local attachment = Instance.new("Attachment")
	attachment.Name = "SkyLift"
	local force = Instance.new("VectorForce")
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Attachment0 = attachment
	force.Force = Vector3.yAxis * part.AssemblyMass * workspace.Gravity * config.SkyLift
	force.Parent = attachment
	attachment.Parent = part
	lifts[character] = attachment
end

local function land(character: Model)
	local attachment = lifts[character]
	lifts[character] = nil
	if attachment then attachment:Destroy() end
end

local function survivors(current: Round): { Player }
	local list = {}
	for player, entrant in current.entrants do
		if not entrant.order then table.insert(list, player) end
	end
	table.sort(list, function(a, b) return a.UserId < b.UserId end)
	return list
end

local function spectate(current: Round, player: Player, direction: number)
	local options = survivors(current)
	if #options == 0 then
		player:SetAttribute("SpectatorTargetUserId", nil)
		return
	end
	local watching = player:GetAttribute("SpectatorTargetUserId")
	local index = 0
	for i, candidate in options do
		if candidate.UserId == watching then index = i break end
	end
	-- A target that is no longer in play falls back to the first survivor.
	index = if index == 0 then 1 else (index - 1 + direction) % #options + 1
	player:SetAttribute("SpectatorTargetUserId", options[index].UserId)
end

local function announceCounts(current: Round)
	remote:SetAttribute("Alive", #survivors(current))
	remote:SetAttribute("Total", current.total)
end

-- Everyone passed in went out in the same server step and shares a place.
local function eliminate(current: Round, group: { Entrant }, reason: string?)
	local out: { Entrant } = {}
	for _, entrant in group do
		if not entrant.order and not table.find(out, entrant) then table.insert(out, entrant) end
	end
	if #out == 0 then return end
	current.eliminations += 1
	for _, entrant in out do
		entrant.order = current.eliminations
		entrant.reason = reason or entrant.reason or "Eliminated"
	end
	local remaining = #survivors(current)
	for _, entrant in out do
		local player = entrant.player
		land(entrant.character)
		player:SetAttribute("Eliminated", true)
		player:SetAttribute("PerchLeft", nil)
		safely("spectator hold", function() Placement.hold(player, entrant.slot) end)
		for other in current.entrants do
			if other.Parent == Players then
				notice:FireClient(other, {
					kind = "Out",
					userId = player.UserId,
					name = player.DisplayName,
					reason = entrant.reason,
					place = remaining + 1,
					remaining = remaining,
				})
			end
		end
	end
	for player, entrant in current.entrants do
		if entrant.order and not entrant.home and player.Parent == Players then spectate(current, player, 0) end
	end
	announceCounts(current)
end

local function settle(current: Round, roundSeconds: number)
	local entries: { Scoring.Entry } = {}
	for player, entrant in current.entrants do
		table.insert(entries, {
			id = player.UserId,
			name = player.DisplayName,
			seconds = entrant.seconds,
			copySeconds = entrant.copySeconds,
			order = entrant.order,
			left = entrant.left,
		})
	end
	local rows = Scoring.results(entries, roundSeconds, current.variation, config)
	local info = {
		map = config.Names[current.map],
		variation = current.variation.name,
		copyPoints = current.variation.copyPoints > 0,
	}
	for _, row in rows do
		for player, entrant in current.entrants do
			if player.UserId ~= row.id or entrant.left or player.Parent ~= Players then continue end
			local paid = row.coins > 0 or row.xp > 0
			local ticket = if paid then Coins.award(player, "Round", current.serial, row.coins, row.xp) else nil
			safely("badges", function() Badges.consider(player, row) end)
			safely("leaderboard", function()
				if row.winner then Leaderboard.recordWin(player.UserId) end
			end)
			results:FireClient(player, rows, ticket, info)
		end
	end
	safely("leaderboard refresh", function() Leaderboard.refresh() end)
end

function Match.finish()
	local current = round
	if not current then return end
	-- Cleared first: nothing below can settle or pay the same round twice.
	round = nil
	safely("events cleanup", function() Events.roundEnd(current) end)
	local roundSeconds = if current.active then os.clock() - (current.goAt) else 0
	readyAt = os.clock() + config.Intermission
	for character in lifts do land(character) end
	for player, entrant in current.entrants do
		if not entrant.home and not entrant.left then
			safely("return", function() Placement.home(player) end)
		end
	end
	safely("practice cleanup", Practice.stop)
	safely("results", function() settle(current, roundSeconds) end)
	safely("arena cleanup", current.arena.Destroy)
	for _, name in { "Map", "EndsAt", "Alive", "Total", "Wave" } do remote:SetAttribute(name, nil) end
	remote:SetAttribute("Phase", "Intermission")
	rotation = rotation % #config.Rotation + 1
end

-- Builds the arena and places everyone. Never yields. On error the caller unwinds.
local function launch(map: string, people: { Player })
	assert(not round, "A round is already running")
	local variation = config.Variations[config.Rotation[rotation]]
	local pivot = CFrame.new(layout.TemplatePosition)
	-- Imported model pivots may inherit a rotated cylinder frame.
	if map ~= "Arena" then
		local source = game.ServerStorage.CopyChaosArenaTemplates:FindFirstChild(map)
		assert(source and source:IsA("Model"), "Missing template")
		pivot *= source:GetPivot().Rotation
	end
	serial += 1
	local arena = Templates.create(map, pivot)
	local floor = arena.Model:FindFirstChild("Platform") or arena.Model:FindFirstChild("RingCore") or arena.Model:FindFirstChild("CentralPlatform")
	local current: Round = {
		serial = serial,
		map = map,
		variation = variation,
		arena = arena,
		entrants = {},
		total = 0,
		active = false,
		goAt = os.clock() + config.Prepare,
		endsAt = math.huge,
		eliminations = 0,
		fallY = -math.huge,
	}
	round = current
	assert(floor and floor:IsA("BasePart"), "Missing arena floor")
	local thickness = if floor.Name == "RingCore" then floor.Size.X else floor.Size.Y
	current.fallY = floor.Position.Y - thickness / 2 - config.FallDepth

	local pads = arena.GetSpawnPoints()
	assert(#pads >= #people, "Not enough spawn points")
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = { arena.Model }
	ground.RespectCanCollide = true
	for index, player in people do
		local pad = pads[index]
		local hit = workspace:Raycast(pad.Position + Vector3.yAxis * 5, -Vector3.yAxis * 8, ground)
		assert(hit and arena.IsFloor(hit.Instance) and math.abs(hit.Position.Y - pad.Position.Y) < 2, "Blocked or unsupported spawn " .. pad.Name)
		for other = 1, index - 1 do
			assert((pads[other].Position - pad.Position).Magnitude >= 5, "Overlapping spawns")
		end
		current.entrants[player] = {
			player = player,
			character = player.Character :: Model,
			slot = index,
			spawn = pad.CFrame,
			seconds = 0,
			copySeconds = 0,
			order = nil,
			reason = nil,
			left = false,
			home = false,
			perched = false,
			perch = 0,
			airborne = 0,
			position = nil,
			checkedAt = 0,
			travel = config.TravelBurst,
			windUntil = 0,
		}
		current.total += 1
		player:SetAttribute("InCopyChaosLobby", false)
		player:SetAttribute("Eliminated", nil)
		player:SetAttribute("MatchId", serial)
		move(player, pad.CFrame)
		if map == "SkyIslands" then lift(player.Character :: Model) end
	end
	if studio and config.StudioPractice and #people == 1 then
		local noob = Practice.start(arena.Model, serial)
		if map == "SkyIslands" then lift(noob) end
	end
end

local function begin(current: Round, now: number)
	current.active = true
	current.goAt = now
	current.endsAt = now + current.variation.duration
	current.arena.StartHazards({ rate = current.variation.hazardRate, random = Random.new() })
	Events.roundStart(current, remote)
	remote:SetAttribute("Seconds", nil)
	remote:SetAttribute("EndsAt", workspace:GetServerTimeNow() + current.variation.duration)
	remote:SetAttribute("Phase", "Active")
end

local supportRay = RaycastParams.new()
supportRay.FilterType = Enum.RaycastFilterType.Include
supportRay.RespectCanCollide = true

-- Decks, bridges and crates are short breaks, not hiding places. Returns true when time runs out.
local function updatePerch(current: Round, entrant: Entrant, part: BasePart, dt: number): boolean
	local human = entrant.character:FindFirstChildOfClass("Humanoid")
	local reach = (if human then human.HipHeight else 2) + part.Size.Y / 2 + 1.5
	local hit = workspace:Raycast(part.Position, -Vector3.yAxis * math.max(4.5, reach), supportRay)
	if hit then
		entrant.airborne = 0
		entrant.perched = not current.arena.IsFloor(hit.Instance)
	else
		-- Hopping on a perch keeps its timer running. Hanging in the air counts as one.
		entrant.airborne += dt
		if entrant.airborne > config.AirborneLimit then entrant.perched = true end
	end
	entrant.perch = if entrant.perched then entrant.perch + dt else math.max(0, entrant.perch - dt * 2)
	local remaining = config.PerchLimit - entrant.perch
	entrant.player:SetAttribute("PerchLeft", if entrant.perched and remaining <= config.PerchWarning then math.max(0, math.ceil(remaining)) else nil)
	return remaining <= 0
end

-- Players simulate their own character, so a modified client could hop between safe cells. Spend a
-- horizontal allowance that refills at the fastest legitimate speed, and undo moves that overdraw it.
local function plausible(entrant: Entrant, part: BasePart, now: number): boolean
	local previous = entrant.position
	local position = part.Position
	if previous then
		local step = (position - previous) * Vector3.new(1, 0, 1)
		local refill = config.TravelSpeed + ((if entrant.windUntil and now < entrant.windUntil then config.Events.WindTravelBonus else 0))
		local allowance = math.min(config.TravelBurst, entrant.travel + (now - entrant.checkedAt) * refill)
		entrant.travel = allowance - step.Magnitude
		if entrant.travel < 0 then
			entrant.travel = config.TravelBurst / 2
			entrant.checkedAt = now
			entrant.character:PivotTo(entrant.character:GetPivot() + (previous - position))
			part.AssemblyLinearVelocity = Vector3.zero
			return false
		end
	end
	entrant.position = position
	entrant.checkedAt = now
	return true
end

local function updateCopyBonus(current: Round, entrant: Entrant, part: BasePart, dt: number)
	if current.variation.copyPoints <= 0 then return end
	local target, age = Copy.link(entrant.player)
	if not target or not target:IsA("Player") or age < config.Scoring.MinimumLinkSeconds then return end
	local velocity = part.AssemblyLinearVelocity
	if Vector3.new(velocity.X, 0, velocity.Z).Magnitude < config.Scoring.MinimumCopySpeed then return end
	local frenzy = if Events.frenzyActive(current) then 2 else 1
	if Copy.isMirroring(entrant.player) then entrant.copySeconds += dt * frenzy end
end

local function updateRound(current: Round, now: number, dt: number)
	local group: { Entrant } = {}
	supportRay.FilterDescendantsInstances = { current.arena.Model }
	for player, entrant in current.entrants do
		if entrant.order then continue end
		local part = live(player)
		if player.Character ~= entrant.character or not part then
			entrant.reason = "Reset"
			table.insert(group, entrant)
		elseif part.Position.Y < current.fallY then
			if current.active then
				entrant.reason = "Fell into the void"
				table.insert(group, entrant)
			else
				move(player, entrant.spawn) -- Nobody goes out before GO.
			end
		elseif current.active then
			entrant.seconds += dt
			if plausible(entrant, part, now) then updateCopyBonus(current, entrant, part, dt) end
			if updatePerch(current, entrant, part, dt) then
				entrant.reason = "Stayed off the floor"
				table.insert(group, entrant)
			end
		end
	end
	eliminate(current, group)

	if not current.active then
		local left = math.max(0, math.ceil(current.goAt - now))
		remote:SetAttribute("Seconds", left)
		if now >= current.goAt then begin(current, now) end
	else
		local elapsed = now - current.goAt
		if current.arena.Step(elapsed, elapsed / current.variation.duration) then
			remote:SetAttribute("Wave", (remote:GetAttribute("Wave") or 0) + 1)
		end
		safely("round events", function() Events.step(current, elapsed, elapsed / current.variation.duration, now, dt) end)
	end

	local alive = #survivors(current)
	if alive == 0 or (current.total >= 2 and alive <= 1) or now >= current.endsAt or not current.arena.Model.Parent then
		Match.finish()
	end
end

local function bind(player: Player)
	player.CharacterRemoving:Connect(function(character)
		local current = round
		local entrant = if current then current.entrants[player] else nil
		if current and entrant and entrant.character == character then
			eliminate(current, { entrant }, "Reset")
		end
	end)
	player.CharacterAdded:Connect(function(character)
		-- Eliminated players respawn straight into their spectator spot.
		local current = round
		local entrant = if current then current.entrants[player] else nil
		if not current or not entrant or not entrant.order or entrant.home then return end
		character:WaitForChild("HumanoidRootPart", 10)
		character:WaitForChild("Humanoid", 10)
		-- Roblox moves a new character to its spawn after this event, so wait for that to finish.
		task.wait(0.1)
		if round == current and not entrant.home and player.Character == character then
			safely("spectator hold", function() Placement.hold(player, entrant.slot) end)
		end
	end)
end

function Match.start()
	-- The clients wait for MatchAction, Results and MatchNotice before rendering anything.
	-- Parent them before any of the riskier startup work so a failure below can never
	-- silently blank the whole HUD again.
	results.Parent = root
	notice.Parent = root
	remote.Parent = root
	Placement.start()
	PracticeArena.run()
	local zone, title = Zone.create(workspace.Lobby)
	if not zone then
		warn("MatchService: queue pad missing, match queue disabled. Fix Lobby.LaunchCourt.Mat (see Output).")
	end
	local maps = {}
	local folder = game.ServerStorage:FindFirstChild("CopyChaosArenaTemplates")
	for _, id in config.Maps do
		local source = if id == "Arena" then workspace else folder
		if source and source:FindFirstChild(id) then table.insert(maps, id) end
	end
	local queue = Queue.new(minimum, maps)
	remote:SetAttribute("Voting", #maps > 1)

	local function inside(part: BasePart): boolean
		if not zone then return false end
		local p = zone.CFrame:PointToObjectSpace(part.Position)
		return math.abs(p.X) <= zone.Size.X / 2 and math.abs(p.Z) <= zone.Size.Z / 2 and p.Y >= 0 and p.Y <= 13
	end
	local function eligible(player: Player): BasePart?
		if player:GetAttribute("InCopyChaosLobby") ~= true then return nil end
		return live(player)
	end

	Players.PlayerAdded:Connect(bind)
	for _, player in Players:GetPlayers() do bind(player) end

	local last: { [Player]: number } = {}
	local practiced: { [Player]: number } = {}
	local outside: { [Player]: number } = {} -- When a queued player was first seen off the pad.
	Players.PlayerRemoving:Connect(function(player)
		queue.leave(player)
		PracticeArena.stop(player)
		last[player] = nil
		practiced[player] = nil
		outside[player] = nil
		local current = round
		local entrant = if current then current.entrants[player] else nil
		if current and entrant then
			entrant.left = true
			eliminate(current, { entrant }, "Left the game")
		end
	end)

	remote.OnServerEvent:Connect(function(player: Player, action: unknown, id: unknown)
		local now = os.clock()
		if typeof(action) ~= "string" or now - (last[player] or -math.huge) < 0.15 then return end
		last[player] = now

		if action == "LeavePractice" then
			PracticeArena.stop(player)
			return
		elseif action == "SkipTutorial" then
			Coins.completeTutorial(player)
			return
		elseif action == "Practice" then
			if eligible(player) and now - (practiced[player] or -math.huge) >= 3 then
				practiced[player] = now
				queue.leave(player)
				PracticeArena.start(player)
			end
			return
		end

		local current = round
		if current then
			local entrant = current.entrants[player]
			if studio and action == "Finish" and entrant and not entrant.order then
				Match.finish()
			elseif entrant and entrant.order and not entrant.home then
				if action == "SpectateNext" then
					spectate(current, player, 1)
				elseif action == "SpectatePrevious" then
					spectate(current, player, -1)
				elseif action == "SpectateLeave" then
					entrant.home = true
					Placement.home(player)
				end
			end
			return
		end

		local part = eligible(player)
		if not part then return end
		if action == "Join" and now >= readyAt then
			local slot = queue.join(player, now)
			if slot then
				outside[player] = nil
				if zone then move(player, zone.CFrame * CFrame.new(((slot - 1) % 4 - 1.5) * 4, 0, (math.floor((slot - 1) / 4) - 1) * 4)) end
			end
		elseif action == "Leave" and queue.contains(player) then
			queue.leave(player)
			if zone then move(player, zone.CFrame * CFrame.new(0, 0, zone.Size.Z / 2 + 5)) end
		elseif action == "Vote" and typeof(id) == "string" and #id <= 32 and inside(part) then
			queue.vote(player, id, now)
		end
	end)

	local function updateQueue(now: number)
		remote:SetAttribute("Variation", config.Rotation[rotation])
		if now < readyAt then
			remote:SetAttribute("Seconds", math.ceil(readyAt - now))
			remote:SetAttribute("Summary", "Next round soon")
			if title then title.Text = "ROUND OVER\nNext match in " .. math.ceil(readyAt - now) .. "s" end
			return
		end
		for _, player in Players:GetPlayers() do
			local part = eligible(player)
			if part and inside(part) then
				outside[player] = nil
				queue.join(player, now)
			elseif not part then
				queue.leave(player)
			elseif queue.contains(player) then
				-- Right after a server move the client can still report its old position. Dropping the
				-- player at once would cancel the countdown and wipe everybody's votes.
				outside[player] = outside[player] or now
				if now - outside[player] >= config.QueueGrace then queue.leave(player) end
			end
		end
		local people, counts, seconds = queue.snapshot(now)
		for _, id in maps do remote:SetAttribute(id, counts[id] or 0) end
		local missing = minimum - #people
		local summary = string.format("%d/%d  /  %s", #people, config.Capacity,
			if seconds then seconds .. "s" else "Need " .. missing .. " more")
		remote:SetAttribute("Phase", if seconds then "Countdown" else "Waiting")
		remote:SetAttribute("Seconds", seconds)
		remote:SetAttribute("Summary", summary)
		if title then title.Text = "JOIN MATCH\n" .. summary end
		if seconds ~= 0 then return end

		-- No yields from the final occupancy check through commit or rollback.
		local map = Queue.winner(maps, counts)
		for _, player in people do queue.leave(player) end
		remote:SetAttribute("Phase", "Initializing")
		local ok, reason = pcall(launch, map, people)
		local current = round
		if not ok or not current then
			warn("Match initialization failed", reason)
			round = nil
			readyAt = now + config.Intermission
			for character in lifts do land(character) end
			safely("practice cleanup", Practice.stop)
			for _, player in people do safely("return", function() Placement.home(player) end) end
			if current then safely("arena cleanup", current.arena.Destroy) end
			remote:SetAttribute("Phase", "Intermission")
			return
		end
		remote:SetAttribute("Map", map)
		remote:SetAttribute("Seconds", config.Prepare)
		announceCounts(current)
		remote:SetAttribute("Phase", "Prepare")
		if title then title.Text = config.Names[map] .. "\nMatch in progress" end
	end

	local elapsed = 0
	Run.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.1 then return end
		local step = math.min(0.5, elapsed)
		elapsed = 0
		local now = os.clock()
		if round then updateRound(round, now, step) else updateQueue(now) end
	end)

end

-- Read-only snapshot for Studio tests.
if studio then
	function Match.inspect(): any
		return round, readyAt
	end
end
return Match
