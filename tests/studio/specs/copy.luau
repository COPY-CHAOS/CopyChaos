-- Two clients: every movement-copying rule, on Neon City's open floor before hazards start.
local T = require(script.Parent.TestLibrary)
local config = require(game.ReplicatedStorage.CopyChaos.Shared.CopyConfig)
T.run(function()
	local players = T.players(2)
	local leader, follower = players[1], players[2]
	if not T.check("round prepares", T.launch(players, "NeonCity")) then return end
	task.wait(1)
	local Copy = require(game.ServerScriptService.CopyChaos.CopyService)
	local pads = workspace.NeonCity.SpawnPoints
	local function flat(v) return Vector3.new(v.X, 0, v.Z) end
	local function reset(gap)
		T.bot(leader, "move", Vector3.zero) T.bot(leader, "run", false)
		leader.Character:PivotTo(pads.Spawn01.CFrame + Vector3.new(0, 4, 0))
		follower.Character:PivotTo(pads.Spawn01.CFrame + Vector3.new(gap or -14, 4, 0))
		task.wait(0.7)
	end
	local function link() T.bot(follower, "copy", "Copy", leader.UserId) return T.wait(2, function() return Copy.link(follower) == leader end) end
	local function unlink() T.bot(follower, "copy", "Disconnect") return T.wait(2, function() return Copy.link(follower) == nil end) end
	local function travel(direction, seconds)
		local a, b = T.root(leader).Position, T.root(follower).Position
		T.bot(leader, "move", direction) task.wait(seconds) T.bot(leader, "move", Vector3.zero)
		task.wait(0.45)
		return flat(T.root(leader).Position - a), flat(T.root(follower).Position - b)
	end

	reset()
	local before = T.root(follower).Position
	T.check("Copy links to a nearby player", link())
	task.wait(0.3)
	T.check("copying does not teleport the follower", flat(T.root(follower).Position - before).Magnitude < 1.5)
	T.check("beam joins follower and target", workspace.CopyChaosConnections:FindFirstChild("CopyLine_" .. follower.UserId) ~= nil)
	T.check("leader sees one follower", (T.bot(leader, "state") or {}).followerCount == 1)
	T.check("HUD names the target", (T.bot(follower, "text", "CopyChaosHUD/CopyPanel/CurrentTarget") or ""):find(leader.Name) ~= nil)

	local a, b = travel(Vector3.new(0, 0, 1), 1)
	T.check("walking is mirrored from the follower's own position", a.Magnitude > 8 and (a - b).Magnitude < 5, `leader {a} follower {b}`)
	a, b = travel(Vector3.new(0, 0, -1), 0.7)
	T.check("turning around is mirrored", a.Z < -5 and (a - b).Magnitude < 5, `leader {a} follower {b}`)
	T.bot(leader, "run", true)
	a, b = travel(Vector3.new(0, 0, 1), 0.8)
	T.check("running is mirrored at run speed", a.Magnitude > 13 and (a - b).Magnitude < 6, `leader {a} follower {b}`)
	T.bot(leader, "run", false)
	T.check("stopping is mirrored", flat(T.root(follower).AssemblyLinearVelocity).Magnitude < 1.5)

	local function jumps(count)
		local heights = { 0, 0 }
		local rises, up = 0, false
		local floor = { T.root(leader).Position.Y, T.root(follower).Position.Y }
		for _ = 1, count do
			T.bot(leader, "jump")
			local finish = os.clock() + 1.05
			while os.clock() < finish do
				for i, player in { leader, follower } do heights[i] = math.max(heights[i], T.root(player).Position.Y - floor[i]) end
				local high = T.root(follower).Position.Y - floor[2] > 2
				if high and not up then rises += 1 end
				up = high
				task.wait()
			end
		end
		return heights, rises
	end
	reset() link()
	local heights, rises = jumps(1)
	T.check("one jump is mirrored once", heights[1] > 4 and heights[2] > 4 and rises == 1, `{heights[1]} {heights[2]} rises {rises}`)
	heights, rises = jumps(3)
	T.check("three jumps are mirrored three times", rises == 3, rises)
	task.wait(0.8)
	T.check("no stale jump after landing", math.abs(T.root(follower).AssemblyLinearVelocity.Y) < 2)

	-- Airborne follower: the jump is dropped, not saved for later.
	reset() link()
	follower.Character:PivotTo(follower.Character:GetPivot() + Vector3.new(0, 25, 0))
	task.wait(0.1)
	T.bot(leader, "jump")
	local bounced, landed = false, false
	T.wait(2.2, function()
		local part = T.root(follower)
		if follower.Character.Humanoid.FloorMaterial ~= Enum.Material.Air and part.Position.Y < 8 + workspace.NeonCity.Platform.Position.Y then landed = true end
		if landed and part.AssemblyLinearVelocity.Y > 20 then bounced = true end
		return false
	end)
	T.check("a jump received in the air never replays on landing", landed and not bounced, `{landed} {bounced}`)

	reset() link()
	T.bot(leader, "move", Vector3.new(0, 0, 1))
	task.wait(0.5)
	T.check("disconnect while moving is accepted", unlink())
	task.wait(0.35)
	T.check("follower stops after disconnecting", flat(T.root(follower).AssemblyLinearVelocity).Magnitude < 1.5)
	T.check("follower controls their own character again", T.wait(2, function() return T.root(follower):GetNetworkOwner() == follower end))
	T.bot(leader, "move", Vector3.zero)
	local start = T.root(follower).Position
	T.bot(follower, "move", Vector3.new(-1, 0, 0)) task.wait(0.5) T.bot(follower, "move", Vector3.zero)
	T.check("own controls work after disconnecting", T.root(follower).Position.X < start.X - 4)
	T.check("beam removed", workspace.CopyChaosConnections:FindFirstChild("CopyLine_" .. follower.UserId) == nil)

	reset() link()
	T.bot(leader, "jump") task.wait(0.15)
	T.check("disconnect during a jump is accepted", unlink())
	task.wait(1.2)
	T.check("no second jump after that disconnect", math.abs(T.root(follower).AssemblyLinearVelocity.Y) < 2)

	-- Validation. Every one of these must leave the follower unlinked.
	local function rejected(label, ...)
		T.bot(follower, "copy", ...)
		task.wait(0.3)
		local state = T.bot(follower, "state") or {}
		T.check(label, Copy.link(follower) == nil and state.accepted == false, state.reason)
	end
	rejected("copying yourself is rejected", "Copy", follower.UserId)
	rejected("unknown target is rejected", "Copy", 987654321)
	rejected("NaN target is rejected", "Copy", 0 / 0)
	rejected("string target is rejected", "Copy", "Player1")
	rejected("unknown action is rejected", "Steal", leader.UserId)
	reset(-45)
	rejected("out-of-range target is rejected", "Copy", leader.UserId)
	T.bot(follower, "raw", -5, "Copy", leader.UserId) T.bot(follower, "raw", {}, {}, {}) T.bot(follower, "raw")
	task.wait(0.2)
	T.check("malformed requests are ignored", Copy.link(follower) == nil)

	-- Loop of two, then break by distance.
	reset() link()
	T.bot(leader, "copy", "Copy", follower.UserId) task.wait(0.3)
	T.check("copying your own follower is rejected", Copy.link(leader) == nil and (T.bot(leader, "state") or {}).accepted == false)
	follower.Character:PivotTo(pads.Spawn01.CFrame + Vector3.new(-62, 4, -50))
	leader.Character:PivotTo(pads.Spawn01.CFrame + Vector3.new(45, 4, 40))
	T.check("link ends when the pair is too far apart", T.wait(2, function() return Copy.link(follower) == nil end))
	T.check("follower is told why", T.wait(2, function() return ((T.bot(follower, "state") or {}).reason or ""):find("Too far") ~= nil end))

	-- Movement samples: junk values and a jump-counter leap must not poison later movement.
	reset() link()
	for _, bad in { { 1, 0 / 0 }, { 1, 2, "x" }, { 1e9, 1e9, Vector3.new(5, 0, 5), "Walk", 1, 0 } } do T.bot(leader, "sample", unpack(bad)) end
	local state = T.bot(leader, "state")
	T.bot(leader, "sample", state.characterGeneration, 100000, Vector3.zero, "Walk", 5000000, 0, leader:GetAttribute("MatchId"))
	task.wait(0.3)
	heights = jumps(1)
	T.check("a forged jump counter does not mute later jumps", heights[2] > 4, heights[2])

	-- Leader dies: the follower is freed. This also ends the two-player round.
	T.bot(leader, "reset")
	T.check("link ends when the target dies", T.wait(2, function() return Copy.link(follower) == nil end))
	T.check("the round ends with the last survivor", T.phase("Intermission", 5))
end)
