-- Server half of the Studio tests.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LogService = game:GetService("LogService")
local Test = {}
local lines, started = {}, os.clock()
local bot = Instance.new("RemoteFunction")
bot.Name = "TestBot"
bot.Parent = ReplicatedStorage

local errors = {}
LogService.MessageOut:Connect(function(text, kind)
	if (kind == Enum.MessageType.MessageError or kind == Enum.MessageType.MessageWarning)
		and not text:find("rbxassetid") and not text:find("TestSpec") and not text:find("stand%-in") and #errors < 12 then
		table.insert(errors, text)
	end
end)

function Test.note(text) table.insert(lines, "      " .. text) end
function Test.check(name, ok, detail)
	table.insert(lines, (if ok then "PASS  " else "FAIL  ") .. name
		.. (if detail ~= nil and not ok then "  [" .. tostring(detail) .. "]" else ""))
	return ok
end
function Test.wait(timeout, condition)
	local limit = os.clock() + timeout
	while os.clock() < limit do
		local value = condition()
		if value then return value end
		task.wait(0.05)
	end
	return condition()
end
function Test.players(count)
	Test.wait(40, function()
		if #Players:GetPlayers() < count then return false end
		for _, player in Players:GetPlayers() do
			if not player.Character or not player.Character:FindFirstChild("HumanoidRootPart") then return false end
		end
		return true
	end)
	local list = Players:GetPlayers()
	table.sort(list, function(a, b) return a.UserId > b.UserId end) -- Test IDs are -1, -2, ...
	for _, player in list do Test.bot(player, "ready") end
	return list
end
function Test.bot(player, command, ...)
	local arguments, done, result = { ... }, false, nil
	task.spawn(function()
		local ok, value = pcall(function() return bot:InvokeClient(player, command, unpack(arguments)) end)
		result, done = if ok then value else "BOT ERROR " .. tostring(value), true
	end)
	Test.wait(12, function() return done end)
	if typeof(result) == "string" and result:sub(1, 9) == "BOT ERROR" then Test.check("bot " .. command, false, result) end
	return result
end
function Test.root(player) return player.Character and player.Character:FindFirstChild("HumanoidRootPart") end
-- A server-side move, which the round must not mistake for a speeding client.
function Test.place(player, frame)
	local round = require(game.ServerScriptService.CopyChaos.MatchService).inspect()
	local entrant = round and round.entrants[player]
	if entrant then entrant.position = nil end
	player.Character:PivotTo(frame)
end
function Test.match() return ReplicatedStorage.CopyChaos:WaitForChild("MatchAction") end
function Test.phase(name, timeout)
	return Test.wait(timeout or 15, function() return Test.match():GetAttribute("Phase") == name end)
end
function Test.act(player, ...) Test.bot(player, "match", ...) task.wait(0.2) end
-- Queue everybody and vote for one map, as real clients would.
function Test.launch(players, map)
	Test.wait(15, function() return table.find({ "Waiting", "Countdown" }, Test.match():GetAttribute("Phase")) end)
	for _, player in players do Test.act(player, "Join") end
	Test.phase("Countdown", 5)
	for _, player in players do Test.act(player, "Vote", map) end
	return Test.phase("Prepare", 15)
end
function Test.run(body)
	local ok, reason = xpcall(body, debug.traceback)
	if not ok then Test.check("spec finished", false, reason) end
	Test.check("no server errors or warnings", #errors == 0, table.concat(errors, " | "):sub(1, 900))
	for _, player in Players:GetPlayers() do
		local found = Test.bot(player, "errors")
		Test.check("no client errors on " .. player.Name, found == "", found)
	end
	for _, player in Players:GetPlayers() do Test.note(string.format("%s ping %.0f ms", player.Name, player:GetNetworkPing() * 1000)) end
	Test.note(string.format("%.0f s in session", os.clock() - started))
	game:GetService("StudioTestService"):EndTest({ lines = lines })
end
return Test
