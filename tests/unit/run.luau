--!strict
-- Deterministic rules tests. Run from the repository root: lune run tests/unit/run
local FloorPlan = require("../../v4/server/FloorPlan")
local Scoring = require("../../v4/server/Scoring")
local config = require("../../v4/shared/MatchConfig")

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	local ok, reason = pcall(body)
	if ok then passed += 1 else failed += 1 end
	print((if ok then "PASS  " else "FAIL  ") .. name .. (if ok then "" else "\n      " .. tostring(reason)))
end
local function equal(actual: any, expected: any, label: string?)
	if actual ~= expected then error(`{label or "value"}: expected {expected}, got {actual}`, 2) end
end

local standard = config.Variations.Standard
local challenge = config.Variations.CopyChallenge
local function entry(id: number, seconds: number, order: number?, copySeconds: number?, left: boolean?): any
	return { id = id, name = "P" .. id, seconds = seconds, copySeconds = copySeconds or 0, order = order, left = left }
end
local function byId(rows: { any }): { [number]: any }
	local map = {}
	for _, row in rows do map[row.id] = row end
	return map
end

test("last survivor wins and elimination order sets places", function()
	local rows = byId(Scoring.results({ entry(1, 30, 1), entry(2, 90), entry(3, 60, 2), entry(4, 80, 3) }, 90, standard, config))
	equal(rows[2].place, 1) equal(rows[2].winner, true)
	equal(rows[4].place, 2) equal(rows[3].place, 3) equal(rows[1].place, 4)
	equal(rows[1].winner, false)
	equal(rows[2].score, 90 + 60) equal(rows[4].score, 80 + 30) equal(rows[1].score, 30)
	equal(rows[2].coins, 35) equal(rows[1].coins, 10)
end)
test("survivors at the time limit share first place", function()
	local rows = byId(Scoring.results({ entry(1, 180), entry(2, 180), entry(3, 40, 1) }, 180, standard, config))
	equal(rows[1].place, 1) equal(rows[2].place, 1) equal(rows[3].place, 3)
	equal(rows[1].winner and rows[2].winner, true)
end)
test("final players falling together tie", function()
	local rows = byId(Scoring.results({ entry(1, 50, 2), entry(2, 50, 2), entry(3, 20, 1) }, 50, standard, config))
	equal(rows[1].place, 1) equal(rows[2].place, 1) equal(rows[3].place, 3)
end)
test("everyone falling at once earns no placement coins", function()
	for _, row in Scoring.results({ entry(1, 50, 1), entry(2, 50, 1) }, 50, standard, config) do
		equal(row.place, 1) equal(row.placePoints, 0) equal(row.coins, 10)
	end
end)
test("solo rounds have no winner or placement reward", function()
	local row = Scoring.results({ entry(1, 100) }, 100, standard, config)[1]
	equal(row.winner, false) equal(row.placePoints, 0) equal(row.coins, 10)
end)
test("very short rounds and early exits cannot be farmed", function()
	local rows = byId(Scoring.results({ entry(1, 12), entry(2, 4, 1) }, 12, standard, config))
	equal(rows[1].coins, 10, "winner of a short round") equal(rows[2].coins, 0) equal(rows[2].xp, 0)
end)
test("leavers are ranked but never paid", function()
	local rows = byId(Scoring.results({ entry(1, 60), entry(2, 40, 1, 0, true) }, 60, standard, config))
	equal(rows[2].coins, 0) equal(rows[2].xp, 0) equal(rows[2].left, true) equal(rows[1].winner, true)
end)
test("copy points exist only in Copy Challenge and are capped", function()
	equal(Scoring.results({ entry(1, 60, nil, 500), entry(2, 9, 1) }, 60, standard, config)[1].copyPoints, 0)
	equal(Scoring.results({ entry(1, 60, nil, 500), entry(2, 9, 1) }, 60, challenge, config)[1].copyPoints, 40)
	equal(Scoring.results({ entry(1, 60, nil, 12.9), entry(2, 9, 1) }, 60, challenge, config)[1].copyPoints, 12)
end)
test("rewards are always whole and never negative", function()
	for seconds = -1, 200, 7 do
		for _, row in Scoring.results({ entry(1, seconds + 0.6, nil, seconds / 2), entry(2, seconds / 3, 1) }, seconds, challenge, config) do
			assert(row.coins >= 0 and row.coins % 1 == 0 and row.xp >= 0 and row.xp % 1 == 0)
		end
	end
end)

test("cells cover the floor exactly on all three maps", function()
	for _, length in { 152, 128, 132, 116 } do
		local count, size = FloorPlan.divide(length, config.Floor.CellSize)
		assert(math.abs(count * size - length) < 1e-6 and size >= 8 and size < 9.2)
	end
end)
test("rings collapse one at a time and always leave the core", function()
	for _, rings in { 7, 8 } do
		local previous = 0
		for step = 0, 2000 do
			local now = FloorPlan.collapsedRings(step / 2000, rings, config.Floor)
			assert(now >= previous and now - previous <= 1, "skipped a ring")
			previous = now
		end
		equal(previous, rings - config.Floor.CoreRings)
		equal(FloorPlan.collapsedRings(config.Floor.ShrinkFrom - 0.01, rings, config.Floor), 0)
	end
end)
test("warnings stay reactable in every variation", function()
	for name, variation in config.Variations do
		for step = 0, 20 do
			local timing = FloorPlan.timing(step / 20, variation.hazardRate, config.Floor)
			assert(timing.warning >= config.Floor.MinimumWarning, name)
			-- One full cell diagonal at walking speed has to fit inside the warning.
			assert(9.2 * math.sqrt(2) / 16 < timing.warning, name .. " is faster than a walk")
			assert(timing.interval > timing.warning, name .. " waves overlap their warnings")
		end
	end
end)
test("every dropped cell keeps a safe neighbour (3000 random waves)", function()
	math.randomseed(7)
	for trial = 1, 3000 do
		local columns, rows = math.random(4, 19), math.random(4, 16)
		local available: { [number]: boolean } = {}
		for index = 1, columns * rows do available[index] = math.random() > 0.35 end
		local before = table.clone(available)
		local chosen = FloorPlan.choose(available, columns, math.random(1, columns * rows), function(n) return math.random(n) end)
		for _, index in chosen do available[index] = false end
		for _, index in chosen do
			assert(before[index], "picked a missing cell")
			local column = (index - 1) % columns + 1
			local safe = available[index - columns] or available[index + columns]
				or (column > 1 and available[index - 1]) or (column < columns and available[index + 1])
			assert(safe, `trial {trial}: cell {index} has no escape`)
		end
	end
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then error("unit tests failed") end
