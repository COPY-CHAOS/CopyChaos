--!strict
-- Pure grid rules for the collapsing floor. No Roblox services, so tests/unit can run it directly.
-- Cells are numbered row by row from 1.
local FloorPlan = {}

export type Tuning = {
	IntervalStart: number,
	IntervalEnd: number,
	ShareStart: number,
	ShareEnd: number,
	WarningStart: number,
	WarningEnd: number,
	MinimumWarning: number,
	GoneStart: number,
	GoneEnd: number,
	ShrinkFrom: number,
	ShrinkTo: number,
	CoreRings: number,
}

export type Timing = { interval: number, share: number, warning: number, gone: number }

local function lerp(from: number, to: number, alpha: number): number
	return from + (to - from) * alpha
end

-- Whole cells that exactly cover the length, so no sliver of missing floor is left at the edge.
function FloorPlan.divide(length: number, cellSize: number): (number, number)
	local count = math.max(1, math.floor(length / cellSize))
	return count, length / count
end

function FloorPlan.index(column: number, row: number, columns: number): number
	return (row - 1) * columns + column
end

-- Ring 0 is the outside edge.
function FloorPlan.ring(column: number, row: number, columns: number, rows: number): number
	return math.min(column - 1, row - 1, columns - column, rows - row)
end

function FloorPlan.ringCount(columns: number, rows: number): number
	return math.ceil(math.min(columns, rows) / 2)
end

function FloorPlan.timing(progress: number, rate: number, tuning: Tuning): Timing
	local alpha = math.clamp(progress, 0, 1)
	return {
		interval = lerp(tuning.IntervalStart, tuning.IntervalEnd, alpha) / rate,
		share = lerp(tuning.ShareStart, tuning.ShareEnd, alpha),
		warning = math.max(tuning.MinimumWarning, lerp(tuning.WarningStart, tuning.WarningEnd, alpha) / rate),
		gone = lerp(tuning.GoneStart, tuning.GoneEnd, alpha),
	}
end

-- How many outer rings should have collapsed for good at this point in the round.
function FloorPlan.collapsedRings(progress: number, rings: number, tuning: Tuning): number
	local removable = math.max(0, rings - tuning.CoreRings)
	if removable == 0 or progress < tuning.ShrinkFrom then return 0 end
	local alpha = math.clamp((progress - tuning.ShrinkFrom) / (tuning.ShrinkTo - tuning.ShrinkFrom), 0, 1)
	return math.min(removable, 1 + math.floor(alpha * (removable - 1) + 1e-6))
end

local function neighbours(index: number, columns: number): { number }
	local column = (index - 1) % columns + 1
	local result = { index - columns, index + columns }
	if column > 1 then table.insert(result, index - 1) end
	if column < columns then table.insert(result, index + 1) end
	return result
end

-- Picks cells to drop. Every picked cell keeps at least one safe neighbour, so nobody standing on a
-- warned cell is ever without a one-cell escape. pick(n) returns an integer from 1 to n.
function FloorPlan.choose(available: { [number]: boolean }, columns: number, count: number, pick: (number) -> number): { number }
	local order: { number } = {}
	for index, solid in available do
		if solid then table.insert(order, index) end
	end
	table.sort(order)
	for i = #order, 2, -1 do
		local j = pick(i)
		order[i], order[j] = order[j], order[i]
	end

	local chosen: { [number]: boolean } = {}
	local result: { number } = {}
	local function escapes(index: number, without: number?): boolean
		for _, other in neighbours(index, columns) do
			if other ~= without and available[other] and not chosen[other] then return true end
		end
		return false
	end
	for _, index in order do
		if #result >= count then break end
		local allowed = escapes(index)
		if allowed then
			for _, other in neighbours(index, columns) do
				if chosen[other] and not escapes(other, index) then
					allowed = false
					break
				end
			end
		end
		if allowed then
			chosen[index] = true
			table.insert(result, index)
		end
	end
	return result
end

return FloorPlan
