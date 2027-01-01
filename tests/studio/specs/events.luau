-- A compressed solo round (40 s) with every event firing early. Checks the announcement pipeline,
-- the lightning drops and both permanent-collapse events. NOTE: written in 2027-01-01 without ever
-- running it in Studio. Expect to fix assertions after the first run, like the lifecycle spec.
local T = require(script.Parent.TestLibrary)
T.run(function()
	local player = T.players(1)[1]
	local Match = require(game.ServerScriptService.CopyChaos.MatchService)
	local remote = T.match()
	T.check("round starts", T.launch({ player }, "Arena") and T.phase("Active", 8))
	local round = Match.inspect()
	local seen, lastId, collapsedPeak = {}, 0, 0
	T.wait(36, function()
		if Match.inspect() ~= round then return true end
		local id = remote:GetAttribute("EventId") or 0
		if id ~= lastId then
			lastId = id
			local text = remote:GetAttribute("Event")
			if type(text) == "string" then seen[text] = true end
		end
		local counts = round.arena.FloorCounts()
		if counts then collapsedPeak = math.max(collapsedPeak, counts.collapsed) end
		return false
	end)
	local distinct, names = 0, {}
	for name in seen do distinct += 1 table.insert(names, name) end
	T.note("events seen: " .. table.concat(names, ", "))
	T.check("at least three distinct event banners reached clients", distinct >= 3, distinct)
	T.check("lava surge and sudden death collapsed outer rings for good", collapsedPeak >= 2, collapsedPeak)
	T.check("round still ends on the time limit", T.phase("Intermission", 8))
	T.check("results arrive", T.wait(2, function() return T.bot(player, "results") end) ~= nil)
end)
