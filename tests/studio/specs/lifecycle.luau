-- Two clients: queue, votes, leaving, time limit, simultaneous falls, rewards, repeated rounds, shop.
local T = require(script.Parent.TestLibrary)
T.run(function()
	local players = T.players(2)
	local one, two = players[1], players[2]
	local match = T.match()
	local Match = require(game.ServerScriptService.CopyChaos.MatchService)
	T.check("waits below the minimum", T.phase("Waiting", 5))
	T.act(one, "Join")
	T.check("one player is not enough", one:GetAttribute("Queued") and match:GetAttribute("Phase") == "Waiting", match:GetAttribute("Summary"))
	T.act(two, "Join")
	T.check("two players start the vote", T.phase("Countdown", 2))
	T.act(one, "Vote", "SkyIslands")
	T.check("a vote is counted", T.wait(1, function() return match:GetAttribute("SkyIslands") == 1 end))
	T.act(two, "Vote", "NoSuchMap")
	T.check("a made-up map is ignored", two:GetAttribute("Vote") == nil)
	T.act(two, "Leave")
	T.check("leaving during the vote cancels it", T.phase("Waiting", 2) and one:GetAttribute("Vote") == nil)
	T.act(two, "Join") T.phase("Countdown", 3)
	T.act(one, "Vote", "Arena") T.act(two, "Vote", "NeonCity")
	T.check("round starts", T.phase("Prepare", 8))
	local map = match:GetAttribute("Map")
	T.check("a tie picks one of the tied maps", map == "Arena" or map == "NeonCity", map)
	T.check("round card is shown", T.wait(2, function() return T.bot(one, "shown", "Match/RoundCard") end))
	local round = Match.inspect()

	T.place(one, CFrame.new(round.entrants[one].spawn.Position - Vector3.new(0, 60, 0)))
	T.check("falling before GO puts you back on your pad", T.wait(2, function()
		return T.root(one).Position.Y > round.entrants[one].spawn.Position.Y and not one:GetAttribute("Eliminated")
	end))
	T.phase("Active", 6)
	T.act(one, "Join") T.act(one, "Practice") T.act(one, "SpectateLeave")
	T.check("lobby actions do nothing mid-round", one:GetAttribute("MatchId") ~= nil and not one:GetAttribute("Practicing") and not one:GetAttribute("InCopyChaosLobby"))
	T.check("game HUD is visible in play", T.bot(one, "shown", "CopyChaosHUD/CopyPanel") and T.bot(one, "shown", "Match/Clock"))
	-- A modified client hopping across the map is put back; ordinary running is not.
	local from = T.root(one).Position
	-- A hop may be caught halfway, so what is left of it is at most the lag allowance plus one server step.
	local rules = require(game.ReplicatedStorage.CopyChaos.Shared.MatchConfig)
	local side = if from.X > 0 then -1 else 1
	T.bot(one, "hop", Vector3.new(48 * side, 0, 0))
	task.wait(0.5)
	local gained = (T.root(one).Position - from).Magnitude
	T.check("a client-side teleport is cut off", gained < rules.TravelBurst + rules.TravelSpeed * 0.15, gained)
	from = T.root(one).Position
	local began = os.clock()
	for index = 1, 5 do T.bot(one, "hop", Vector3.new(0, 0, if index % 2 == 0 then 48 else -48)) task.wait(0.15) end
	task.wait(0.3)
	gained = (T.root(one).Position - from).Magnitude
	T.check("repeated hops stay within the speed limit", gained < rules.TravelBurst + rules.TravelSpeed * (os.clock() - began), gained)
	T.check("and do not put an honest player out", one:GetAttribute("Eliminated") == nil)
	from = T.root(two).Position
	T.bot(two, "run", true) T.bot(two, "move", Vector3.new(0, 0, if from.Z > 0 then -1 else 1)) task.wait(1)
	T.bot(two, "move", Vector3.zero) T.bot(two, "run", false)
	T.check("running at full speed is left alone", math.abs(T.root(two).Position.Z - from.Z) > 17, math.abs(T.root(two).Position.Z - from.Z))
	-- Back to their pads. Standing still in the rotor's path means being scooped up and, after eight
	-- seconds of riding it, being put out for staying off the floor.
	for _, player in players do T.place(player, round.entrants[player].spawn + Vector3.new(0, 4, 0)) end
	-- Hold both on solid cells until time runs out.
	local function dodge()
		local folder = round.arena.Model:FindFirstChild("HazardFloorSegments")
		if not folder then return end
		for _, player in players do
			local part = T.root(player)
			for _, cell in folder:GetChildren() do
				if cell.Name == "FloorCell" and math.abs(cell.Position.X - part.Position.X) < 4.2 and math.abs(cell.Position.Z - part.Position.Z) < 4.2
					and (cell:GetAttribute("Falling") or not cell.CanCollide) then
					for _, other in folder:GetChildren() do
						if other.Name == "FloorCell" and other.CanCollide and not other:GetAttribute("Falling") then
							T.place(player, CFrame.new(other.Position + Vector3.yAxis * (other.Size.Y / 2 + 4)))
							break
						end
					end
				end
			end
		end
	end
	local lastSeen = {}
	local centre = round.arena.Model.Platform.Position
	T.wait(20, function()
		for _, player in players do
			local entrant = round.entrants[player]
			local part = T.root(player)
			if entrant and not entrant.order and part then
				local ray = RaycastParams.new()
				ray.RespectCanCollide = true
				ray.FilterDescendantsInstances = { one.Character, two.Character }
				local under = workspace:Raycast(part.Position, -Vector3.yAxis * 8, ray)
				lastSeen[player] = `{part.Position - centre} on {if under then under.Instance.Name else "nothing"}`
			end
		end
		dodge()
		return match:GetAttribute("Phase") ~= "Active" end)
	T.check("the time limit ends the round", match:GetAttribute("Phase") == "Intermission")
	task.wait(0.4)
	local first, second = T.bot(one, "results"), T.bot(two, "results")
	local rows = first and first.rows or {}
	T.check("survivors at time-up share first place", #rows == 2 and rows[1].place == 1 and rows[2].place == 1 and rows[1].winner and rows[2].winner,
		`{map}: P1 {round.entrants[one].reason} at {round.entrants[one].seconds} s, P2 {round.entrants[two].reason} at {round.entrants[two].seconds} s, last seen {lastSeen[one]} and {lastSeen[two]}`)
	T.check("results panel is shown", T.bot(one, "shown", "Match/Results"))
	T.check("coins match the results exactly once", first and second and T.wait(3, function() return one:GetAttribute("Coins") == rows[1].coins and two:GetAttribute("Coins") == rows[1].coins end),
		`{one:GetAttribute("Coins")} vs {rows[1] and rows[1].coins}`)
	T.check("no duplicate results", T.bot(one, "results") == nil)
	T.check("joins open again after the intermission", T.wait(5, function() return match:GetAttribute("Phase") == "Waiting" end))

	-- Second round: Copy Challenge, then both fall in the same step.
	local coins = one:GetAttribute("Coins")
	T.check("a second round starts", T.launch(players, "Arena") and match:GetAttribute("Map") == "Arena")
	T.check("the variation rotates", match:GetAttribute("Variation") == "CopyChallenge", match:GetAttribute("Variation"))
	T.phase("Active", 6)
	round = Match.inspect()
	for i = 1, 12 do T.bot(one, "copy", if i % 2 == 1 then "Copy" else "Disconnect", if i % 2 == 1 then two.UserId else nil) task.wait(0.16) end
	T.check("spamming Copy earns no points", round.entrants[one].copySeconds == 0, round.entrants[one].copySeconds)
	T.bot(one, "copy", "Copy", two.UserId) task.wait(1.7)
	T.bot(two, "move", Vector3.new(0, 0, 1)) task.wait(1) T.bot(two, "move", Vector3.new(0, 0, -1)) task.wait(1) T.bot(two, "move", Vector3.zero)
	T.check("moving while copying earns Copy Challenge time", round.entrants[one].copySeconds > 1 and round.entrants[two].copySeconds == 0, round.entrants[one].copySeconds)
	for _, player in players do T.root(player):SetNetworkOwner(nil) end -- Same step, whatever the ping.
	task.wait(0.4)
	for _, player in players do T.place(player, CFrame.new(player.Character:GetPivot().Position + Vector3.new(0, -70, 0))) end
	T.check("everyone out ends the round", T.phase("Intermission", 3))
	task.wait(0.4)
	first = T.bot(one, "results")
	T.check("falling together is a draw", first and first.rows[1].place == 1 and first.rows[2].place == 1 and not first.rows[1].survived,
		first and `{first.rows[1].place} {first.rows[2].place} {round.entrants[one].reason} {round.entrants[two].reason}`)
	T.check("a draw pays no placement coins", first and first.rows[1].placePoints == 0)
	T.check("no payment under the minimum survival time", T.wait(1, function() return one:GetAttribute("Coins") ~= coins end) == (first.rows[1].coins > 0))

	-- Shop: server prices, no negative balance.
	T.wait(3, function() return one:GetAttribute("InCopyChaosLobby") end)
	local before = one:GetAttribute("Coins")
	local shop = game.ReplicatedStorage.CopyChaos.TrailShop
	T.bot(one, "shop", "Lagoon") task.wait(0.9)
	T.check("an unaffordable item is refused", before >= 100 or (one:GetAttribute("Coins") == before and not one:GetAttribute("OwnsLagoon")))
	T.bot(one, "shop", "FreeStuff") T.bot(one, "shop", { 1 }) task.wait(0.9)
	T.check("unknown items are ignored", one:GetAttribute("Coins") == before)
	T.bot(one, "shop", "Claim") task.wait(0.9)
	T.check("daily gift pays once", one:GetAttribute("Coins") == before + 100)
	T.bot(one, "shop", "Claim") task.wait(0.9)
	T.check("a second claim is refused", one:GetAttribute("Coins") == before + 100)
	T.bot(one, "shop", "Lagoon") task.wait(0.9)
	T.check("a purchase takes the server price and equips", one:GetAttribute("Coins") == before and one:GetAttribute("EquippedTrail") == "Lagoon")
end)
