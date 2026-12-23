-- Not a pass/fail test. Holds each arena on screen so a person can look at it. Uses GetTestArgs().map.
local T = require(script.Parent.TestLibrary)
T.run(function()
	local players = T.players(1)
	local player = players[1]
	task.wait(1)
	T.act(player, "SkipTutorial")
	T.launch(players, game:GetService("StudioTestService"):GetTestArgs().map)
	T.phase("Active", 20)
	local round = require(game.ServerScriptService.CopyChaos.MatchService).inspect()
	local folder = round.arena.Model.HazardFloorSegments
	T.wait(55, function()
		local part = T.root(player)
		if not part or T.match():GetAttribute("Phase") ~= "Active" then return true end
		local best, nearest
		for _, cell in folder:GetChildren() do
			if cell.Name ~= "FloorCell" then continue end
			local away = ((cell.Position - part.Position) * Vector3.new(1, 0, 1)).Magnitude
			if not nearest or away < nearest[2] then nearest = { cell, away } end
			if cell.CanCollide and not cell:GetAttribute("Falling") and (not best or away < best[2]) then best = { cell, away } end
		end
		if nearest and best and nearest[1] ~= best[1] and nearest[1]:GetAttribute("Falling") then
			T.place(player, player.Character:GetPivot() + (best[1].Position - part.Position) * Vector3.new(1, 0, 1))
		end
		return false
	end)
end)
