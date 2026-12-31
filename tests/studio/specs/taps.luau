-- A phone player taps through the whole game. Every step presses the real button and checks the effect.
local T = require(script.Parent.TestLibrary)
T.run(function()
	local player = T.players(1)[1]
	local Copy = require(game.ServerScriptService.CopyChaos.CopyService)
	local match = T.match()
	local function tap(name, path, effect, timeout)
		local blocked = T.bot(player, "tap", path)
		T.check(name, blocked == nil and T.wait(timeout or 2.5, effect), blocked or "nothing happened")
		task.wait(0.35)
	end
	local function shown(path) return function() return T.bot(player, "shown", path) end end
	local function hidden(path) return function() return not T.bot(player, "shown", path) end end
	T.wait(8, shown("Harbor/Welcome")) task.wait(0.5)

	tap("Practice starts from the welcome screen", "Harbor/Welcome/Start", function() return player:GetAttribute("PracticeStep") == 1 end)
	task.wait(1)
	tap("Copy", "CopyChaosHUD/CopyPanel/Copy", function() return Copy.link(player) ~= nil end)
	T.check("copying completes step 1", T.wait(5, function() return player:GetAttribute("PracticeStep") == 2 end))
	tap("Copy again disconnects", "CopyChaosHUD/CopyPanel/Copy", function() return Copy.link(player) == nil and player:GetAttribute("PracticeStep") == 3 end)
	tap("Copy Me", "CopyChaosHUD/CopyPanel/CopyMe", function() return Copy.isLeading(player) end)
	for _ = 1, 4 do
		T.bot(player, "move", Vector3.new(0, 0, 1)) task.wait(0.45)
		T.bot(player, "move", Vector3.new(0, 0, -1)) task.wait(0.45)
	end
	T.bot(player, "move", Vector3.zero)
	T.check("leading completes step 3", T.wait(3, function() return (player:GetAttribute("PracticeStep") or 0) >= 4 end))
	tap("Copy Me again lets the Noob go", "CopyChaosHUD/CopyPanel/CopyMe", function() return not Copy.isLeading(player) end)
	tap("RUN turns on", "CopyChaosHUD/Run", function() return T.bot(player, "attribute", "Running") == true end)
	tap("RUN turns off", "CopyChaosHUD/Run", function() return not T.bot(player, "attribute", "Running") end)
	T.check("practice finishes", T.wait(9, function() return player:GetAttribute("PracticeStep") == 5 end))
	tap("Lobby button ends practice", "Match/Coach/LeavePractice", function() return player:GetAttribute("InCopyChaosLobby") == true end)
	task.wait(0.6)

	for _, name in { "Guide", "Shop", "Clouds" } do
		tap(name .. " opens", "Harbor/Left/" .. name, shown("Harbor/" .. name))
		if name == "Shop" then
			tap("an item you cannot afford is refused", "Harbor/Shop/LagoonRow/Lagoon", function() return (T.bot(player, "textof", "Harbor/Shop") or ""):find("Earn 100") ~= nil end)
		end
		tap(name .. " closes", "Harbor/" .. name .. "/Close", hidden("Harbor/" .. name))
	end
	tap("Daily opens", "Harbor/Right/Daily", shown("Harbor/Daily"))
	tap("the daily gift is collected", "Harbor/Daily/Gifts/Day1/Claim1", function() return player:GetAttribute("Coins") == 100 end, 4)
	tap("Daily closes", "Harbor/Daily/Close", hidden("Harbor/Daily"))
	task.wait(0.7)
	tap("Shop opens again", "Harbor/Left/Shop", shown("Harbor/Shop"))
	tap("a trail is bought and worn", "Harbor/Shop/LagoonRow/Lagoon", function() return player:GetAttribute("EquippedTrail") == "Lagoon" and player:GetAttribute("Coins") == 0 end)
	tap("Shop closes again", "Harbor/Shop/Close", hidden("Harbor/Shop"))
	tap("Settings opens", "Harbor/Right/Settings", shown("Harbor/Settings"))
	tap("a setting switches", "Harbor/Settings/RowTrails/Trails", function() return T.bot(player, "attribute", "Trails") == false end)
	tap("Hide UI hides everything", "Harbor/Settings/RowHideUI/HideUI", hidden("Harbor/Left"))
	tap("Show UI brings it back", "RestoreUI/ShowUI", shown("Harbor/Left"))

	tap("PLAY joins the queue", "Harbor/Right/Play", function() return player:GetAttribute("Queued") == true end)
	tap("LEAVE leaves it", "Match/Ballot/Leave", function() return not player:GetAttribute("Queued") end)
	task.wait(0.4)
	tap("PLAY again", "Harbor/Right/Play", function() return player:GetAttribute("Queued") == true end)
	tap("a map card votes", "Match/Ballot/SkyIslands", function() return player:GetAttribute("Vote") == "SkyIslands" end)
	T.check("the round starts there", T.phase("Active", 14) and match:GetAttribute("Map") == "SkyIslands")
	tap("End test", "Match/Finish", function() return match:GetAttribute("Phase") == "Intermission" end)
	T.wait(2, shown("Match/Results")) task.wait(0.5)
	tap("PLAY AGAIN queues for the next match", "Match/Results/PlayAgain", function() return player:GetAttribute("Queued") == true end, 6)
end)
