-- Four clients: chains, loops, leaving links, spectating.
local T = require(script.Parent.TestLibrary)
T.run(function()
	local players = T.players(4)
	if not T.check("four clients joined", #players == 4, #players) then return end
	local a, b, c, d = unpack(players)
	local Copy = require(game.ServerScriptService.CopyChaos.CopyService)
	if not T.check("round prepares with four players", T.launch(players, "NeonCity")) then return end
	task.wait(1)
	local origin = workspace.NeonCity.SpawnPoints.Spawn01.CFrame
	local function place() for i, player in players do T.place(player, origin + Vector3.new(8 - i * 7, 4, -10)) end task.wait(0.6) end
	local function link(from, to) task.wait(0.2) T.bot(from, "copy", "Copy", to.UserId) return T.wait(2, function() return Copy.link(from) == to end) end
	place()
	T.check("A copies B", link(a, b)) T.check("B copies C", link(b, c)) T.check("C copies D", link(c, d))
	local beams = workspace.CopyChaosConnections
	local function beamTarget(player)
		local beam = beams:FindFirstChild("CopyLine_" .. player.UserId)
		return beam and beam.Attachment1 and beam.Attachment1:FindFirstAncestorOfClass("Model")
	end
	T.check("beams join each player to their immediate target",
		beamTarget(a) == b.Character and beamTarget(b) == c.Character and beamTarget(c) == d.Character)
	task.wait(0.3)
	T.check("each target counts one follower", T.bot(b, "state").followerCount == 1 and T.bot(c, "state").followerCount == 1 and T.bot(d, "state").followerCount == 1)
	local function moved(leader, followers, direction)
		local starts = {}
		for _, player in players do starts[player] = T.root(player).Position end
		T.bot(leader, "move", direction) task.wait(0.8) T.bot(leader, "move", Vector3.zero) task.wait(0.45)
		local lead = T.root(leader).Position - starts[leader]
		for _, player in followers do
			if ((T.root(player).Position - starts[player]) - lead).Magnitude > 3.5 then return false, player.Name end
		end
		return lead.Magnitude > 6, lead.Magnitude
	end
	T.check("the whole chain follows D", moved(d, { a, b, c }, Vector3.new(0, 0, 1)))
	T.bot(d, "jump")
	local peak = { 0, 0, 0 }
	local base = { T.root(a).Position.Y, T.root(b).Position.Y, T.root(c).Position.Y }
	T.wait(0.8, function() for i, player in { a, b, c } do peak[i] = math.max(peak[i], T.root(player).Position.Y - base[i]) end return false end)
	T.check("the whole chain jumps with D", peak[1] > 4 and peak[2] > 4 and peak[3] > 4, table.concat(peak, " "))

	T.bot(d, "copy", "Copy", a.UserId) task.wait(0.35)
	T.check("closing the loop is rejected", Copy.link(d) == nil and T.bot(d, "state").accepted == false)
	T.check("the valid links survive the rejection", Copy.link(a) == b and Copy.link(b) == c and Copy.link(c) == d)
	T.check("switching targets works", link(a, c) and T.wait(2, function() return T.bot(c, "state").followerCount == 2 end))
	T.check("back to a straight chain", link(a, b))

	T.bot(b, "copy", "Disconnect") task.wait(0.4)
	T.check("a middle player can leave", Copy.link(b) == nil and Copy.link(a) == b and Copy.link(c) == d)
	T.check("players behind now follow the middle player", moved(b, { a }, Vector3.new(0, 0, -1)))
	T.check("the chain rejoins", link(b, c))

	T.bot(c, "reset")
	T.check("a death frees the player behind", T.wait(3, function() return Copy.link(b) == nil end))
	T.check("links in front and behind are correct", Copy.link(a) == b and Copy.link(c) == nil)
	T.check("dead player is out, round goes on", T.wait(3, function() return c:GetAttribute("Eliminated") end) and T.match():GetAttribute("Alive") == 3)
	T.bot(c, "copy", "Copy", d.UserId) task.wait(0.3)
	T.check("eliminated players cannot copy", Copy.link(c) == nil)
	T.bot(d, "copy", "Copy", c.UserId) task.wait(0.3)
	T.check("eliminated players cannot be copied", Copy.link(d) == nil)

	-- Spectating.
	local names = { [a.UserId] = a, [b.UserId] = b, [d.UserId] = d }
	local seen, count = {}, 0
	for _ = 1, 3 do
		local target = names[c:GetAttribute("SpectatorTargetUserId")]
		T.wait(1.5, function() return target and T.bot(c, "camera") == target.Name end)
		if target and T.bot(c, "camera") == target.Name and not seen[target] then seen[target] = true count += 1 end
		T.act(c, "SpectateNext")
	end
	T.check("Next cycles the camera through all survivors", count == 3, count)
	local current = c:GetAttribute("SpectatorTargetUserId")
	T.act(c, "SpectateNext") T.act(c, "SpectatePrevious")
	T.check("Previous goes back", c:GetAttribute("SpectatorTargetUserId") == current)
	local watched = names[current]
	T.bot(watched, "reset")
	T.check("camera moves on when the watched player goes out", T.wait(3, function()
		local now = names[c:GetAttribute("SpectatorTargetUserId")]
		return now and now ~= watched and now.Character.Humanoid.Health > 0
	end))
	T.check("respawned eliminated players wait on the overlook, not the arena", T.wait(9, function()
		local part = T.root(c)
		return part and part.Anchored and (part.Position - workspace.Lobby.SpectatorDeck.Gallery.Position).Magnitude < 50
	end))
	T.act(c, "Join") T.act(c, "Vote", "Arena")
	T.check("eliminated players cannot rejoin the round", c:GetAttribute("Eliminated") == true and not c:GetAttribute("Queued"))
	T.act(c, "SpectateLeave")
	T.check("a spectator can go back to the lobby early", c:GetAttribute("InCopyChaosLobby") == true and not c:GetAttribute("Eliminated") and not T.root(c).Anchored)

	-- A player leaving the game mid-round.
	local rest = {}
	for _, player in { a, b, d } do if player ~= watched then table.insert(rest, player) end end
	link(rest[1], rest[2]) task.wait(0.2)
	rest[2]:Kick("test")
	T.check("a leaver frees their follower and ends the round", T.phase("Intermission", 6) and Copy.link(rest[1]) == nil)
	task.wait(0.5)
	local shown = T.bot(rest[1], "results")
	T.check("results rank all four players", shown and #shown.rows == 4 and shown.rows[1].id == rest[1].UserId and shown.rows[1].winner)
	T.check("the early leaver still gets results", T.bot(c, "results") ~= nil)
	T.check("nobody is left in a round state", T.wait(3, function()
		for _, player in game.Players:GetPlayers() do if player:GetAttribute("MatchId") or not player:GetAttribute("InCopyChaosLobby") then return false end end
		return true
	end))
end)
