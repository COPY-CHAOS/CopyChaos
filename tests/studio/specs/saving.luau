-- Real profile code, stand-in DataStore: failed loads, failed saves, saves that report an error, leaving.
local T = require(script.Parent.TestLibrary)
local Http = game:GetService("HttpService")
local records, failures, lateErrors, calls = {}, {}, {}, 0
local store = {}
-- Same contract as DataStore:UpdateAsync, including the JSON round trip and the yield.
function store:UpdateAsync(key, transform)
	calls += 1
	task.wait(0.05)
	if (failures[key] or 0) > 0 then
		failures[key] -= 1
		error("stand-in: request failed")
	end
	local current = if records[key] then Http:JSONDecode(records[key]) else nil
	local updated = transform(current)
	records[key] = Http:JSONEncode(updated)
	if (lateErrors[key] or 0) > 0 then
		lateErrors[key] -= 1
		error("stand-in: saved, but the reply was lost")
	end
	return Http:JSONDecode(records[key])
end
local function saved(player) local raw = records["player_" .. player.UserId] return raw and Http:JSONDecode(raw) end

T.run(function()
	-- Player1 is an existing player from an older version whose first load fails completely.
	local one, two = "player_-1", "player_-2"
	records[one] = Http:JSONEncode({ balance = 250, xp = 900, day = 3, lastDay = 5, trails = { Lagoon = true }, emotes = { Wave = true }, equipped = "Lagoon", receipts = { "old" } })
	local original = records[one]
	failures[one] = 3
	_G.TestStore = store
	local players = T.players(2)
	local a, b = players[1], players[2]
	local Coins = require(game.ServerScriptService.CopyChaos.Coins)
	T.check("a failed load never touches the saved record", T.wait(4, function() return (failures[one] or 0) == 0 end) and (records[one] == original or saved(a).balance == 250))
	T.check("the profile loads once the service recovers", T.wait(8, function() return a:GetAttribute("Profile") == "Ready" end), a:GetAttribute("Profile"))
	T.check("coins, items and equipment survive", a:GetAttribute("Coins") == 250 and a:GetAttribute("OwnsLagoon") and a:GetAttribute("OwnsWave") and a:GetAttribute("EquippedTrail") == "Lagoon")
	T.check("a brand-new player starts at zero", b:GetAttribute("Profile") == "Ready" and b:GetAttribute("Coins") == 0 and saved(b) ~= nil)

	failures[one] = 3
	Coins.award(a, "Round", 1, 35, 20)
	T.check("a failed reward is reported, not claimed", T.wait(3, function() return a:GetAttribute("RoundReceipt") == "Failed" end))
	T.check("and is paid by the retry", T.wait(8, function() return saved(a).balance == 285 end), saved(a).balance)
	task.wait(3.5)
	T.check("exactly once", saved(a).balance == 285 and a:GetAttribute("Coins") == 285 and a:GetAttribute("Profile") == "Ready", saved(a).balance)

	lateErrors[one] = 1
	Coins.award(a, "Round", 2, 15, 5)
	task.wait(1)
	T.check("a reward saved with a lost reply is not doubled", saved(a).balance == 300, saved(a).balance)
	lateErrors[one] = 1
	T.bot(a, "shop", "Sunset") task.wait(1.2)
	T.check("a purchase with a lost reply is charged once", saved(a).balance == 200 and saved(a).trails.Sunset and a:GetAttribute("EquippedTrail") == "Sunset", saved(a).balance)
	T.act(a, "SkipTutorial")
	T.check("tutorial completion is saved", T.wait(2, function() return saved(a).tutorial == true end))
	T.bot(a, "shop", "Claim") task.wait(1)
	T.check("the daily gift is saved with its date", saved(a).lastDay == math.floor(os.time() / 86400) and saved(a).day == 4)

	local before = calls
	for _ = 1, 20 do T.bot(b, "shop", "Lagoon") end
	T.check("hopeless purchases cost no DataStore requests", calls == before, calls - before)

	-- Leaving while a reward is still waiting for its retry.
	failures[two] = 3
	Coins.award(b, "Round", 1, 35, 20)
	T.wait(3, function() return b:GetAttribute("RoundReceipt") == "Failed" end)
	b:Kick("test")
	T.check("a reward still owed when the player leaves is saved", T.wait(5, function() local record = Http:JSONDecode(records[two]) return record.balance == 35 end), records[two])
	for text in records do T.check(text .. " stays far below the size limit", #records[text] < 10000) end
end)
