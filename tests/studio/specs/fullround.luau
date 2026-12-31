-- Four self-playing clients, one full round at the shipped speed and difficulty.
local T = require(script.Parent.TestLibrary)
T.run(function()
	local players = T.players(4)
	if not T.check("four clients joined", #players == 4, #players) then return end
	local Match = require(game.ServerScriptService.CopyChaos.MatchService)
	T.check("the round prepares", T.launch(players, "NeonCity"))
	local round = Match.inspect()
	T.check("all four are in", round and round.total == 4, round and round.total)
	T.phase("Active", 10)
	-- From quick to slow reactions.
	for index, player in players do T.bot(player, "autoplay", 0.15 + index * 0.1) end
	-- Some copy others now and then, which is the point of the game.
	local began, nextCopy = os.clock(), 0
	local worst, last = 0, os.clock()
	while Match.inspect() == round and os.clock() - began < 200 do
		local now = os.clock()
		worst = math.max(worst, now - last)
		last = now
		if now > nextCopy then
			nextCopy = now + 6
			local a, b = players[math.random(#players)], players[math.random(#players)]
			if a ~= b and a:GetAttribute("MatchId") and not a:GetAttribute("Eliminated") then
				task.spawn(function()
					T.bot(a, "copy", "Copy", b.UserId)
					task.wait(3)
					T.bot(a, "copy", "Disconnect")
				end)
			end
		end
		task.wait()
	end
	local seconds = os.clock() - began
	T.check("the round ends by itself", T.phase("Intermission", 3))
	T.note(string.format("round lasted %.0f s, longest server frame %.0f ms", seconds, worst * 1000))
	local reasons = {}
	for player, entrant in round.entrants do reasons[player.UserId] = entrant.reason end
	task.wait(0.6)
	local shown = T.bot(players[1], "results")
	T.check("everybody is ranked", shown and #shown.rows == 4)
	for _, row in if shown then shown.rows else {} do
		T.note(string.format("%d. %s  %d s  %d pts  %d coins  %s", row.place, row.name, row.seconds, row.score, row.coins, reasons[row.id] or "survived"))
	end
	T.check("the server keeps up", worst < 0.25, worst)
end)
