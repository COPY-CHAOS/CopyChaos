-- Two desktop players with mouse and keyboard: select, copy, run, jump, disconnect, spectate.
local T = require(script.Parent.TestLibrary)
T.run(function()
	local players = T.players(2)
	local leader, follower = players[1], players[2]
	local Copy = require(game.ServerScriptService.CopyChaos.CopyService)
	local function click(player, name, path, effect)
		local blocked = T.bot(player, "tap", path)
		T.check(name, blocked == nil and T.wait(2.5, effect), blocked or "nothing happened")
		task.wait(0.3)
	end
	for _, player in players do
		T.wait(8, function() return T.bot(player, "shown", "Harbor/Welcome") end) task.wait(0.4)
		click(player, player.Name .. " skips practice", "Harbor/Welcome/Skip", function() return player:GetAttribute("TutorialDone") == true end)
		click(player, player.Name .. " clicks PLAY", "Harbor/Right/Play", function() return player:GetAttribute("Queued") == true end)
	end
	click(leader, "a map card votes", "Match/Ballot/NeonCity", function() return leader:GetAttribute("Vote") == "NeonCity" end)
	if not T.check("the round prepares", T.phase("Prepare", 9)) then return end
	task.wait(1)
	local pads = workspace.NeonCity.SpawnPoints
	leader.Character:PivotTo(pads.Spawn01.CFrame + Vector3.new(0, 4, 0))
	follower.Character:PivotTo(pads.Spawn01.CFrame + Vector3.new(-14, 4, 0))
	task.wait(0.8)
	click(follower, "a player in the list is selected", "CopyChaosHUD/CopyPanel/PlayerList/Player_" .. leader.UserId,
		function() return (T.bot(follower, "text", "CopyChaosHUD/CopyPanel/SelectedPlayer") or ""):find(leader.Name) ~= nil end)
	click(follower, "Copy Selected links", "CopyChaosHUD/CopyPanel/Copy", function() return Copy.link(follower) == leader end)

	local function flat(v) return Vector3.new(v.X, 0, v.Z) end
	local function hold(keys, seconds)
		local a, b = T.root(leader).Position, T.root(follower).Position
		for _, key in keys do T.bot(leader, "key", key, true) end
		task.wait(seconds)
		for _, key in keys do T.bot(leader, "key", key, false) end
		task.wait(0.45)
		return flat(T.root(leader).Position - a), flat(T.root(follower).Position - b)
	end
	local a, b = hold({ "W" }, 0.8)
	T.check("W walks both players", a.Magnitude > 7 and (a - b).Magnitude < 2.5, `{a} {b}`)
	local walked = a.Magnitude
	a, b = hold({ "LeftShift", "S" }, 0.8)
	T.check("Shift runs both players", a.Magnitude > walked * 1.2 and (a - b).Magnitude < 3.5, `{a} {b}`)
	local base, peak = T.root(follower).Position.Y, 0
	T.bot(leader, "key", "Space", true) T.bot(leader, "key", "Space", false)
	T.wait(0.9, function() peak = math.max(peak, T.root(follower).Position.Y - base) return false end)
	T.check("Space makes both jump", peak > 4, peak)
	local start = T.root(follower).Position
	T.bot(follower, "key", "W", true) task.wait(0.6) T.bot(follower, "key", "W", false)
	T.check("a follower's own keys are ignored while copying", flat(T.root(follower).Position - start).Magnitude < 1.5, flat(T.root(follower).Position - start).Magnitude)
	base, peak = T.root(follower).Position.Y, 0
	T.bot(follower, "key", "Space", true) T.bot(follower, "jump") task.wait(0.1) T.bot(follower, "key", "Space", false)
	T.wait(0.8, function() peak = math.max(peak, T.root(follower).Position.Y - base) return false end)
	T.check("and so is their own jump", peak < 1, peak)
	click(follower, "Disconnect", "CopyChaosHUD/CopyPanel/Disconnect", function() return Copy.link(follower) == nil end)
	start = T.root(follower).Position
	task.wait(0.4)
	T.bot(follower, "key", "W", true) task.wait(0.6) T.bot(follower, "key", "W", false)
	T.check("and work again after disconnecting", flat(T.root(follower).Position - start).Magnitude > 5, flat(T.root(follower).Position - start).Magnitude)
	-- Breaking away in a hurry: the key is already down when the link ends.
	T.bot(follower, "tap", "CopyChaosHUD/CopyPanel/PlayerList/Player_" .. leader.UserId) task.wait(0.3)
	click(follower, "copying again", "CopyChaosHUD/CopyPanel/Copy", function() return Copy.link(follower) == leader end)
	T.bot(follower, "key", "S", true) task.wait(0.4)
	click(follower, "disconnecting with a key held", "CopyChaosHUD/CopyPanel/Disconnect", function() return Copy.link(follower) == nil end)
	start = T.root(follower).Position
	task.wait(0.6)
	T.check("a key held through Disconnect works at once", flat(T.root(follower).Position - start).Magnitude > 5, flat(T.root(follower).Position - start).Magnitude)
	T.bot(follower, "key", "S", false)
end)
