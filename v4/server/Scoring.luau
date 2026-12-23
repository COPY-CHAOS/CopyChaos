--!strict
-- Pure placement, score and reward rules. No Roblox services, so tests/unit can run it directly.
local Scoring = {}

export type Entry = {
	id: number,
	name: string,
	seconds: number,
	copySeconds: number,
	-- Players eliminated in the same server step share an order. Survivors have none.
	order: number?,
	left: boolean?,
}

export type Row = {
	id: number,
	name: string,
	place: number,
	winner: boolean,
	survived: boolean,
	left: boolean,
	seconds: number,
	survivalPoints: number,
	placePoints: number,
	copyPoints: number,
	score: number,
	coins: number,
	xp: number,
}

type Rules = {
	Scoring: { PointsPerSecond: number, PlacePoints: { number } },
	RoundRewards: {
		MinimumSeconds: number,
		MinimumRoundSeconds: number,
		Participation: number,
		PlaceCoins: { number },
		CopyPointsPerCoin: number,
		ScorePerXP: number,
	},
}
type VariationRules = { copyPoints: number, copyPointCap: number }

-- Survivors share first place. After that, later eliminations place higher and simultaneous ones tie.
-- Ties use competition ranking: 1, 1, 3.
function Scoring.results(entries: { Entry }, roundSeconds: number, variation: VariationRules, rules: Rules): { Row }
	local sorted = table.clone(entries)
	local function rank(entry: Entry): number
		return entry.order or math.huge
	end
	table.sort(sorted, function(a, b)
		if rank(a) ~= rank(b) then return rank(a) > rank(b) end
		return a.id < b.id
	end)

	local contested = #entries >= 2
	local rows: { Row } = {}
	local place = 1
	for position, entry in sorted do
		if position > 1 and rank(entry) ~= rank(sorted[position - 1]) then place = position end
		local seconds = math.max(0, entry.seconds)
		-- Placement only pays when somebody finished below you.
		local beaten = false
		for _, other in entries do
			if rank(other) < rank(entry) then
				beaten = true
				break
			end
		end
		local survived = entry.order == nil
		local placed = contested and (beaten or (place == 1 and survived))
		local survivalPoints = math.floor(seconds * rules.Scoring.PointsPerSecond)
		local placePoints = if placed then rules.Scoring.PlacePoints[place] or 0 else 0
		local copyPoints = math.min(variation.copyPointCap, math.floor(math.max(0, entry.copySeconds) * variation.copyPoints))
		local score = survivalPoints + placePoints + copyPoints

		local rewards = rules.RoundRewards
		local coins = 0
		local xp = 0
		if not entry.left and seconds >= rewards.MinimumSeconds then
			coins = rewards.Participation + math.floor(copyPoints / rewards.CopyPointsPerCoin)
			if placed and roundSeconds >= rewards.MinimumRoundSeconds then
				coins += rewards.PlaceCoins[place] or 0
			end
			xp = math.floor(score / rewards.ScorePerXP)
		end
		table.insert(rows, {
			id = entry.id,
			name = entry.name,
			place = place,
			winner = contested and place == 1,
			survived = survived,
			left = entry.left == true,
			seconds = math.floor(seconds),
			survivalPoints = survivalPoints,
			placePoints = placePoints,
			copyPoints = copyPoints,
			score = score,
			coins = coins,
			xp = xp,
		})
	end
	return rows
end

return Scoring
