-- A whole round in 40 seconds: rings collapse in order, fixtures retire, the core stays playable.
local T = require(script.Parent.TestLibrary)
T.run(function()
	local player = T.players(1)[1]
	local Match = require(game.ServerScriptService.CopyChaos.MatchService)
	T.check("round starts", T.launch({ player }, "NeonCity") and T.phase("Active", 8))
	local round = Match.inspect()
	local model = round.arena.Model
	local folder = model.HazardFloorSegments
	local started = os.clock()
	local previous, shrinking, strandedFor, longest = 0, true, 0, 0
	local last = os.clock()
	T.wait(37, function()
		if Match.inspect() ~= round then return true end
		local counts = round.arena.FloorCounts()
		if counts.collapsed < previous then shrinking = false end
		previous = math.max(previous, counts.collapsed)
		-- Move to the safe cell nearest the middle whenever our own is falling.
		local part = T.root(player)
		local best, own
		for _, cell in folder:GetChildren() do
			if cell.Name ~= "FloorCell" then continue end
			local offset = cell.Position - part.Position
			if math.abs(offset.X) < 4.2 and math.abs(offset.Z) < 4.2 then own = cell end
			if cell.CanCollide and not cell:GetAttribute("Falling") then
				local far = ((cell.Position - model.Platform.Position) * Vector3.new(1, 0, 1)).Magnitude
				if not best or far < best[2] then best = { cell, far } end
			end
		end
		strandedFor = if best then 0 else strandedFor + (os.clock() - last)
		longest = math.max(longest, strandedFor)
		last = os.clock()
		if best and (not own or not own.CanCollide or own:GetAttribute("Falling")) then
			T.place(player, CFrame.new(best[1].Position + Vector3.yAxis * (best[1].Size.Y / 2 + 4)))
		end
		return false
	end)
	T.check("survives to the end of the round", Match.inspect() == round and os.clock() - started > 34)
	if Match.inspect() ~= round then return end
	local solidOuter, solidCore = 0, 0
	for _, cell in folder:GetChildren() do
		if cell.Name ~= "FloorCell" then continue end
		local offset = cell.Position - model.Platform.Position
		local core = math.abs(offset.X) < 25 and math.abs(offset.Z) < 17
		if cell.CanCollide then if core then solidCore += 1 else solidOuter += 1 end end
	end
	T.check("collapsed floor never comes back", shrinking and previous > 150, previous)
	T.check("everything outside the core is gone", solidOuter == 0, solidOuter)
	T.check("the core still has floor to stand on", solidCore >= 8 and longest == 0, `{solidCore} {longest}`)
	T.check("corner tiles and moving platform are retired", not model.Hazards.MovingPlatform01.Platform.CanCollide
		and not model.Hazards.DisappearingTiles.Tile01.CanCollide)
	T.check("time limit ends it", T.phase("Intermission", 8))
	T.check("results arrive", T.wait(2, function() return T.bot(player, "results") end) ~= nil)
end)
