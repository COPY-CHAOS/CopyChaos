--!strict
-- Every round, hazard, scoring and reward tuning value lives here.

export type Variation = {
	name: string,
	rule: string,
	duration: number,
	-- Above 1 makes waves, tiles and the rotor faster. Warnings never drop below Floor.MinimumWarning.
	hazardRate: number,
	-- Points per second spent moving while linked to another player, up to copyPointCap.
	copyPoints: number,
	copyPointCap: number,
}

local Variations: { [string]: Variation } = {
	Standard = {
		name = "Standard Survival",
		rule = "Orange floor is about to drop. Last player standing wins!",
		duration = 180,
		hazardRate = 1,
		copyPoints = 0,
		copyPointCap = 0,
	},
	HazardRush = {
		name = "Hazard Rush",
		rule = "Everything falls faster. Keep moving to stay alive!",
		duration = 120,
		hazardRate = 1.35,
		copyPoints = 0,
		copyPointCap = 0,
	},
	CopyChallenge = {
		name = "Copy Challenge",
		rule = "Move while copying a player for up to 40 bonus points. Last one standing still wins!",
		duration = 180,
		hazardRate = 0.85,
		copyPoints = 1,
		copyPointCap = 40,
	},
	CopyChaos = {
		name = "Copy Chaos",
		rule = "Faster hazards AND copy rewards. Move while copying a player for up to 60 bonus points!",
		duration = 150,
		hazardRate = 1.2,
		copyPoints = 1,
		copyPointCap = 60,
	},
}

return table.freeze({
	Minimum = 2,
	StudioMinimum = 1,
	StudioPractice = true,
	Capacity = 12,

	-- Round lifecycle, in seconds.
	Countdown = 30,
	QueueGrace = 0.7, -- Time off the queue pad before a player loses their place.
	Prepare = 6,
	Intermission = 8,

	-- Elimination.
	FallDepth = 18,
	PerchLimit = 8, -- Time allowed on decks, bridges, crates and the moving platform.
	PerchWarning = 5, -- Remaining seconds at which the HUD starts warning.
	AirborneLimit = 6, -- Longer than any legitimate jump, including Sky Islands.
	-- Horizontal speed a round allows, with room for running, rotor pushes and lag. Faster is moved back.
	TravelSpeed = 38,
	TravelBurst = 26,
	SkyLift = 0.53, -- Share of gravity cancelled in Sky Islands.

	Maps = { "Arena", "NeonCity", "SkyIslands" },
	Names = { Arena = "Classic Arena", NeonCity = "Neon City", SkyIslands = "Sky Islands" },

	Variations = Variations,
	-- Rounds step through this list so players can see what is coming next.
	Rotation = { "Standard", "CopyChallenge", "Standard", "CopyChaos", "HazardRush" },

	Hazards = {
		TileWarning = 1.6,
		TileGone = 2.5,
		TileRest = 1,
		PlatformSpeed = 4,
		RotorDegrees = 55,
	},

	-- Floor waves ramp from the Start to the End value over the round.
	Floor = {
		CellSize = 8,
		FirstWave = 3,
		IntervalStart = 6,
		IntervalEnd = 3.4,
		ShareStart = 0.07,
		ShareEnd = 0.3,
		WarningStart = 2.2,
		WarningEnd = 1.5,
		MinimumWarning = 1.2,
		GoneStart = 3,
		GoneEnd = 4,
		-- The outer ring starts collapsing for good at ShrinkFrom and only CoreRings remain by ShrinkTo.
		ShrinkFrom = 0.4,
		ShrinkTo = 0.9,
		ShrinkWarning = 3.5,
		CoreRings = 2,
	},

	Scoring = {
		PointsPerSecond = 1,
		PlacePoints = { 60, 30, 15 },
		-- A link only earns Copy Challenge points once it has lasted this long.
		MinimumLinkSeconds = 1.5,
		MinimumCopySpeed = 4,
	},

	RoundRewards = {
		MinimumSeconds = 10, -- Survive this long to be paid at all.
		MinimumRoundSeconds = 20, -- Shorter rounds pay no placement coins.
		Participation = 10,
		PlaceCoins = { 25, 12, 6 },
		CopyPointsPerCoin = 4,
		ScorePerXP = 3,
	},

	-- Lobby parkour. The full amount is paid once per UTC day.
	CloudRun = { Coins = 100, XP = 25, RepeatCoins = 10, RepeatXP = 5 },

	-- Seven-day daily gift track.
	Rewards = {
		{ label = "100 coins", coins = 100 },
		{ label = "150 XP", xp = 150 },
		{ label = "Wave", emote = "Wave", xp = 25 },
		{ label = "Aurora trail", trail = "Aurora", coins = 50 },
		{ label = "300 coins", coins = 300 },
		{ label = "Cheer", emote = "Cheer", xp = 100 },
		{ label = "500 coins + 500 XP", coins = 500, xp = 500 },
	},

	-- In-round events. Every event respects progress (0..1 of the round), never fires before GO,
	-- and always telegraphs before it matters. Lightning warns a real floor cell, so the same
	-- orange-cell escape language applies everywhere else.
	Events = {
		LightningFrom = 0.25,
		LightningInterval = 7.5,
		LightningLead = 1.6,
		LightningGone = 2.5,
		LightningTargets = 2,
		FrenzyWindows = { 0.30, 0.62 },
		FrenzyLength = 8,
		WindFrom = 0.15,
		WindIntervalMin = 22,
		WindIntervalMax = 32,
		WindLength = 2.6,
		-- Acceleration in studs per second squared; well inside the anti-cheat allowance.
		WindAccel = 18,
		WindTravelBonus = 22,
		LavaSurgeAt = 0.55,
		LavaSurgeWarn = 2.4,
		SuddenDeathAt = 0.85,
		SuddenDeathWarn = 3.5,
		SkySurgeAt = { 0.35, 0.70 },
		SkySurgeLength = 5,
		-- Share of gravity cancelled, weaker than Sky Islands so all maps stay playable.
		SkySurgeLift = 0.45,
		CoinRingFrom = 0.20,
		CoinRingInterval = 45,
		CoinRingLength = 12,
		CoinRingPay = 15,
		CoinRingXp = 5,
		CoinRingMaxClaims = 3,
	},
})
