-- One client: first visit, guided practice, then a solo Studio round with the perch rule.
local T = require(script.Parent.TestLibrary)
T.run(function()
	local player = T.players(1)[1]
	local Copy = require(game.ServerScriptService.CopyChaos.CopyService)
	local Match = require(game.ServerScriptService.CopyChaos.MatchService)
	-- Profile rules, on throwaway records.
	local Coins = require(game.ServerScriptService.CopyChaos.Coins)
	local act, data = Coins.inspectTransaction, Coins.sampleProfile()
	act(data, "Award", "r1", 5, 35, 10) act(data, "Award", "r1", 5, 35, 10)
	T.check("the same reward receipt pays once", data.balance == 35 and data.xp == 10, data.balance)
	act(data, "Award", "p1", 5) act(data, "Award", "p2", 5) act(data, "Award", "p3", 6)
	T.check("Cloud Run pays in full once per day", data.balance == 35 + 100 + 10 + 100, data.balance)
	act(data, "Shop", "Lagoon", 5) act(data, "Shop", "Sunset", 5) act(data, "Shop", "Orchid", 5)
	T.check("the balance never goes negative", data.balance == 45 and not data.trails.Orchid, data.balance)
	local old = Coins.repairProfile({ balance = 250, xp = 90, trails = { Aurora = true }, emotes = {}, equipped = "Aurora", day = 3, lastDay = 4 })
	T.check("an older profile keeps its data and gains new fields", old.balance == 250 and old.trails.Aurora and old.day == 3
		and type(old.receipts) == "table" and old.tutorial == false and old.cloudDay == -1)

	T.check("a new player is offered practice", T.wait(6, function() return T.bot(player, "shown", "Harbor/Welcome") end))
	T.act(player, "Practice")
	T.check("practice starts", T.wait(3, function() return player:GetAttribute("PracticeStep") == 1 end))
	T.check("coach and copy controls are shown", T.wait(3, function() return T.bot(player, "shown", "Match/Coach") and T.bot(player, "shown", "CopyChaosHUD/CopyPanel") end))
	task.wait(1)
	local noob = workspace.PracticeTargets:FindFirstChild("Noob")
	if not T.check("a Noob is there", noob ~= nil) then return end
	local id = noob:GetAttribute("PracticeId")
	local start = T.root(player).Position
	T.bot(player, "copy", "Copy", id)
	T.check("copying the Noob links", T.wait(2, function() return Copy.link(player) == noob end))
	local moved = 0
	T.check("step 1 completes by copying", T.wait(6, function() moved = math.max(moved, (T.root(player).Position - start).Magnitude) return player:GetAttribute("PracticeStep") == 2 end))
	T.check("the player really mirrors the Noob", moved > 2, moved)
	T.bot(player, "copy", "Disconnect")
	T.check("step 2 completes by disconnecting", T.wait(3, function() return player:GetAttribute("PracticeStep") == 3 end))
	T.place(player, CFrame.new(noob:GetPivot().Position + Vector3.new(-6, 1, 0)))
	task.wait(0.4)
	T.bot(player, "copy", "CopyMe", id)
	T.check("Copy Me links", T.wait(2, function() return Copy.isLeading(player) end))
	local noobStart = noob:GetPivot().Position
	for _ = 1, 4 do
		T.bot(player, "move", Vector3.new(0, 0, 1)) task.wait(0.5)
		noobStart = noobStart or noob:GetPivot().Position
		T.bot(player, "move", Vector3.new(0, 0, -1)) task.wait(0.5)
	end
	T.bot(player, "move", Vector3.zero)
	T.check("step 3 completes by leading", T.wait(3, function() return player:GetAttribute("PracticeStep") >= 4 end))
	T.bot(player, "copy", "Disconnect")
	local trace = {}
	T.place(player, player.Character:GetPivot() - Vector3.new(0, 40, 0))
	T.check("falling in practice puts you back", T.wait(3, function()
		local part = T.root(player)
		table.insert(trace, `{if part then math.floor(part.Position.Y) else "none"}/{player:GetAttribute("PracticeFalls")}`)
		return player:GetAttribute("PracticeFalls") == 1 and part and part.Position.Y > 138
	end), table.concat(trace, " "))
	T.check("practice completes", T.wait(9, function() return player:GetAttribute("PracticeStep") == 5 end))
	T.check("completion is saved to the profile", T.wait(3, function() return player:GetAttribute("TutorialDone") end))
	T.act(player, "LeavePractice")
	T.check("leaving returns to the lobby and removes the platform", T.wait(3, function()
		return player:GetAttribute("InCopyChaosLobby") and not player:GetAttribute("Practicing") and not workspace:FindFirstChild("PracticeArena")
	end))
	T.check("the Noob is gone", #workspace.PracticeTargets:GetChildren() == 0)
	-- Resetting inside practice must not strand the player.
	T.act(player, "Practice") task.wait(0.8)
	T.bot(player, "reset")
	T.check("dying in practice ends it", T.wait(4, function() return player:GetAttribute("InCopyChaosLobby") and not workspace:FindFirstChild("PracticeArena") end))
	T.check("and the player respawns in the lobby", T.wait(9, function()
		local part = T.root(player)
		return part and player.Character.Humanoid.Health > 0 and (part.Position - workspace.Lobby.SpawnPoints.Spawn01.Position).Magnitude < 60
	end))

	task.wait(0.5)
	T.check("a solo Studio round starts", T.launch({ player }, "NeonCity"))
	T.phase("Active", 6)
	T.check("the solo Noob joins", #workspace.PracticeTargets:GetChildren() == 1)
	local deck
	for _, item in workspace.NeonCity:GetChildren() do if item.Name == "Deck" then deck = item break end end
	T.place(player, CFrame.new(deck.Position + Vector3.new(0, deck.Size.Y / 2 + 4, 0)))
	local began = os.clock()
	T.check("standing on a deck shows a countdown", T.wait(5, function() return player:GetAttribute("PerchLeft") end))
	T.check("the HUD shows it", T.wait(1.5, function() return (T.bot(player, "text", "Match/Alarm") or ""):find("BACK TO THE FLOOR") end))
	T.check("camping on a deck puts you out", T.wait(9, function() return T.match():GetAttribute("Phase") == "Intermission" end))
	local seconds = os.clock() - began
	T.check("after the configured time", seconds > 6.5 and seconds < 10.5, seconds)
	T.check("a solo round has no winner", (function() task.wait(0.4) local shown = T.bot(player, "results") return shown and not shown.rows[1].winner end)())
	T.check("the solo Noob is cleaned up", #workspace.PracticeTargets:GetChildren() == 0)
end)
