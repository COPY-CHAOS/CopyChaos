--!strict
-- Drops floor cells in waves and collapses the outer rings as a round goes on.
-- The match advances it with step(), so it owns no threads that could outlive a round.
local FloorPlan = require(script.Parent.FloorPlan)

local FloorHazard = {}

export type Grid = {
	columns: number,
	rows: number,
	top: number, -- Height of the walking surface above the floor part's centre.
	cells: { [number]: Part },
	folder: Folder,
	-- Depth below the surface at which to draw a dark cap, for maps with scenery under the floor.
	capDepth: number?,
}

type Status = "solid" | "warning" | "gone" | "collapsed"
type Cell = {
	part: Part,
	ring: number,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	status: Status,
	due: number,
	permanent: boolean,
	goneFor: number,
	overlays: { Overlay },
	cap: Part?,
}
type Overlay = { part: BasePart, transparency: number, missing: number }

-- Darker than they look on screen: Neon with bloom shifts a plain orange to yellow.
local WARNING_COLOR = Color3.fromRGB(255, 78, 0)
local COLLAPSE_COLOR = Color3.fromRGB(255, 12, 24)
local CAP_COLOR = Color3.fromRGB(9, 11, 33)

-- Thin, walk-through decoration (spawn pads, centre markings) would make a gap look solid.
local function findOverlays(arena: Model, floorTop: number): { Overlay }
	local result: { Overlay } = {}
	for _, item in arena:GetDescendants() do
		if not item:IsA("BasePart") or item.CanCollide or item.Transparency >= 1 then continue end
		local frame, size = item.CFrame, item.Size
		local function extent(axis: Vector3): number
			return math.abs(frame.RightVector:Dot(axis)) * size.X
				+ math.abs(frame.UpVector:Dot(axis)) * size.Y
				+ math.abs(frame.LookVector:Dot(axis)) * size.Z
		end
		if extent(Vector3.yAxis) < 0.6 and math.abs(item.Position.Y - floorTop) < 0.8
			and extent(Vector3.xAxis) > 1.5 and extent(Vector3.zAxis) > 1.5 then
			table.insert(result, { part = item, transparency = item.Transparency, missing = 0 })
		end
	end
	return result
end

local function overlaps(overlay: BasePart, cell: Part): boolean
	local reach = math.max(overlay.Size.X, overlay.Size.Y, overlay.Size.Z) / 2
	local offset = cell.CFrame:PointToObjectSpace(overlay.Position)
	return math.abs(offset.X) < cell.Size.X / 2 + reach and math.abs(offset.Z) < cell.Size.Z / 2 + reach
end

function FloorHazard.new(arena: Model, grid: Grid, tuning: any, rate: number, random: Random)
	local cells: { [number]: Cell } = {}
	local overlays: { Overlay } = {}
	local ringTotal = FloorPlan.ringCount(grid.columns, grid.rows)
	local ringsStarted = 0
	local collapsing: number? = nil -- Ring currently warning, if any.
	local nextWave = tuning.FirstWave
	local destroyed = false
	local floorTop: number? = nil

	for index, part in grid.cells do
		floorTop = floorTop or part.Position.Y + part.Size.Y / 2
		cells[index] = {
			part = part,
			ring = FloorPlan.ring((index - 1) % grid.columns + 1, math.floor((index - 1) / grid.columns) + 1, grid.columns, grid.rows),
			color = part.Color,
			material = part.Material,
			transparency = part.Transparency,
			status = "solid",
			due = 0,
			permanent = false,
			goneFor = 0,
			overlays = {},
			cap = nil,
		}
	end
	overlays = findOverlays(arena, floorTop or 0)
	for _, overlay in overlays do
		for _, cell in cells do
			if overlaps(overlay.part, cell.part) then table.insert(cell.overlays, overlay) end
		end
	end

	local function showCap(cell: Cell, visible: boolean)
		local depth = grid.capDepth
		if not depth then return end
		local cap = cell.cap
		if not cap then
			if not visible then return end
			cap = Instance.new("Part")
			local created = cap :: Part
			created.Name = "VoidCap"
			created.Anchored = true
			created.CanCollide = false
			created.CanQuery = false
			created.CanTouch = false
			created.CastShadow = false
			created.Material = Enum.Material.SmoothPlastic
			created.Color = CAP_COLOR
			created.Size = Vector3.new(cell.part.Size.X, 0.1, cell.part.Size.Z)
			created.CFrame = cell.part.CFrame * CFrame.new(0, cell.part.Size.Y / 2 - depth, 0)
			created.Parent = grid.folder
			cell.cap = created
		end
		(cell.cap :: Part).Transparency = if visible then 0 else 1
	end

	local function setMissing(cell: Cell, missing: boolean)
		local part = cell.part
		part.Transparency = if missing then 1 else cell.transparency
		part.CanCollide = not missing
		part.CanQuery = not missing
		part.CanTouch = not missing
		part.Color = cell.color
		part.Material = cell.material
		part:SetAttribute("Falling", nil)
		showCap(cell, missing)
		for _, overlay in cell.overlays do
			overlay.missing += if missing then 1 else -1
			overlay.part.Transparency = if overlay.missing > 0 then 1 else overlay.transparency
		end
	end

	local function warn(cell: Cell, elapsed: number, seconds: number, goneFor: number, permanent: boolean)
		cell.permanent = permanent
		if cell.status == "gone" then
			-- Already open when its ring collapses: it simply never comes back.
			if permanent then cell.status = "collapsed" end
			return
		end
		cell.goneFor = goneFor
		cell.due = if cell.status == "warning" then math.min(cell.due, elapsed + seconds) else elapsed + seconds
		cell.status = "warning"
		cell.part.Color = if permanent then COLLAPSE_COLOR else WARNING_COLOR
		cell.part.Material = Enum.Material.Neon
		cell.part:SetAttribute("Falling", true)
	end

	local controller = {}

	-- Returns true when a new warning started. onRing runs once a ring has fully collapsed.
	function controller.step(elapsed: number, progress: number, onRing: ((number) -> ())?): boolean
		if destroyed then return false end
		for _, cell in cells do
			if cell.status == "warning" and elapsed >= cell.due then
				setMissing(cell, true)
				cell.status = if cell.permanent then "collapsed" else "gone"
				cell.due = elapsed + cell.goneFor
			elseif cell.status == "gone" and elapsed >= cell.due then
				setMissing(cell, false)
				cell.status = "solid"
			end
		end

		local started = false
		local ring = collapsing
		if ring then
			local finished = true
			for _, cell in cells do
				if cell.ring == ring and cell.status ~= "collapsed" then finished = false break end
			end
			if finished then
				collapsing = nil
				if onRing then onRing(ring) end
			end
		elseif FloorPlan.collapsedRings(progress, ringTotal, tuning) > ringsStarted then
			collapsing = ringsStarted
			for _, cell in cells do
				if cell.ring == ringsStarted then warn(cell, elapsed, tuning.ShrinkWarning, 0, true) end
			end
			ringsStarted += 1
			started = true
		end

		if elapsed >= nextWave then
			local timing = FloorPlan.timing(progress, rate, tuning)
			nextWave = elapsed + timing.interval
			local available: { [number]: boolean } = {}
			local solid = 0
			for index, cell in cells do
				-- Leave the escape route beside a collapsing ring alone.
				if cell.status == "solid" and cell.ring >= ringsStarted + (if collapsing then 1 else 0) then
					available[index] = true
					solid += 1
				end
			end
			local count = math.max(1, math.floor(solid * timing.share + 0.5))
			local chosen = FloorPlan.choose(available, grid.columns, count, function(n) return random:NextInteger(1, n) end)
			for _, index in chosen do warn(cells[index], elapsed, timing.warning, timing.gone, false) end
			started = started or #chosen > 0
		end
		return started
	end

	-- Warns the solid cell under a point. Used by lightning: one targeted cell, one escape myth.
	function controller.warnAt(point: Vector3, elapsed: number, lead: number, goneFor: number): boolean
		for _, cell in cells do
			local offset = cell.part.CFrame:PointToObjectSpace(point)
			if math.abs(offset.X) <= cell.part.Size.X / 2 and math.abs(offset.Z) <= cell.part.Size.Z / 2 then
				if cell.status ~= "solid" then return false end
				warn(cell, elapsed, lead, goneFor, false)
				return true
			end
		end
		return false
	end

	-- Permanently warns every solid cell in the outermost remaining solid ring.
	-- Returns true when at least one cell was warned. Used by Lava Surge and Sudden Death.
	function controller.collapseOuterRing(elapsed: number, warnSeconds: number): boolean
		local outermost: number? = nil
		for _, cell in cells do
			if cell.status == "solid" and (outermost == nil or cell.ring < outermost) then outermost = cell.ring end
		end
		if outermost == nil then return false end
		local warned = false
		for _, cell in cells do
			if cell.status == "solid" and cell.ring == outermost then
				warn(cell, elapsed, warnSeconds, 0, true)
				warned = true
			end
		end
		return warned
	end

	-- A random solid cell's surface position, for spawning pickup rings. Nil when nothing is solid.
	function controller.randomSolidPosition(random: Random): Vector3?
		local solid: { Part } = {}
		for _, cell in cells do
			if cell.status == "solid" then table.insert(solid, cell.part) end
		end
		if #solid == 0 then return nil end
		local pick = solid[random:NextInteger(1, #solid)]
		return pick.Position + Vector3.yAxis * (pick.Size.Y / 2)
	end

	function controller.isFloor(part: Instance): boolean
		return part.Parent == grid.folder
	end

	function controller.counts(): { [string]: number }
		local result = { solid = 0, warning = 0, gone = 0, collapsed = 0 }
		for _, cell in cells do result[cell.status] += 1 end
		return result
	end

	function controller.destroy()
		if destroyed then return end
		destroyed = true
		for _, overlay in overlays do
			if overlay.part.Parent then overlay.part.Transparency = overlay.transparency end
		end
		table.clear(cells)
		table.clear(overlays)
	end

	return controller
end

return FloorHazard
