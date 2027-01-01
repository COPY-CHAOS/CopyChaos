-- Boot smoke test: the match remotes must exist and the lobby must reach a phase.
-- Exists because merged main once shipped with Match.start() dead on arrival
-- (MATCHACTION nil on the client) and nothing noticed. Written 2027-01-01; unrun.
local T = require(script.Parent.TestLibrary)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
T.run(function()
	local folder = ReplicatedStorage:WaitForChild("CopyChaos", 15)
	T.check("CopyChaos folder replicates", folder ~= nil)
	if not folder then return end
	T.check("MatchAction remote exists", folder:FindFirstChild("MatchAction") ~= nil)
	T.check("Results remote exists", folder:FindFirstChild("Results") ~= nil)
	T.check("MatchNotice remote exists", folder:FindFirstChild("MatchNotice") ~= nil)
	local phase = T.match():GetAttribute("Phase")
	T.note("phase at boot: " .. tostring(phase))
	T.check("queue reaches Waiting", T.wait(25, function()
		local p = T.match():GetAttribute("Phase")
		return p == "Waiting" or p == "Countdown" or p == "Prepare" or p == "Active" or p == "Intermission"
	end))
end)
