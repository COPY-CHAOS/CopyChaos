-- Does a follower really move as fast as the player they copy?
local T = require(script.Parent.TestLibrary)
local Run = game:GetService("RunService")
T.run(function()
	local players = T.players(2)
	local leader, follower = players[1], players[2]
	local Copy = require(game.ServerScriptService.CopyChaos.CopyService)
	if not T.check("round prepares", T.launch(players, "NeonCity")) then return end
	task.wait(1)
	local origin = workspace.NeonCity.Platform.Position
	local top = origin.Y + workspace.NeonCity.Platform.Size.Y / 2
	local function measure(label, run)
		T.bot(leader, "run", run)
		leader.Character:PivotTo(CFrame.new(origin.X + 6, top + 4, origin.Z + 46))
		follower.Character:PivotTo(CFrame.new(origin.X - 6, top + 4, origin.Z + 46))
		task.wait(0.8)
		T.bot(follower, "copy", "Copy", leader.UserId)
		T.wait(2, function() return Copy.link(follower) == leader end)
		task.wait(0.4)
		T.bot(leader, "move", Vector3.new(0, 0, -1))
		task.wait(0.7) -- Up to speed.
		local a, b, began = T.root(leader).Position, T.root(follower).Position, os.clock()
		local frames, slowest = 0, 0
		while os.clock() - began < 1.6 do slowest = math.max(slowest, Run.Heartbeat:Wait()) frames += 1 end
		local seconds = os.clock() - began
		local lead, follow = (T.root(leader).Position - a).Magnitude / seconds, (T.root(follower).Position - b).Magnitude / seconds
		T.bot(leader, "move", Vector3.zero)
		T.note(string.format("%s: leader %.1f, follower %.1f studs/s, WalkSpeed %.0f, server %.0f fps (slowest frame %.0f ms), physics %.0f fps",
			label, lead, follow, follower.Character.Humanoid.WalkSpeed, frames / seconds, slowest * 1000, workspace:GetRealPhysicsFPS()))
		T.check(label .. ": follower keeps pace", math.abs(lead - follow) < lead * 0.08, `{lead} vs {follow}`)
		T.bot(follower, "copy", "Disconnect")
		task.wait(0.5)
	end
	for _ = 1, 2 do measure("walking", false) measure("running", true) end
end)
