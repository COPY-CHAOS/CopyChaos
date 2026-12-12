--!strict
local config = require(game.ReplicatedStorage.CopyChaos.Shared.MatchConfig)
local Queue = {}
local random = Random.new()

function Queue.winner(maps: {string}, counts: {[string]: number}): string
	local high = -1
	local tied = {}
	for _,id in maps do
		local count = counts[id] or 0
		if count > high then
			high = count
			table.clear(tied)
		end
		if count == high then table.insert(tied,id) end
	end
	return tied[random:NextInteger(1,#tied)]
end

function Queue.new(minimum: number, maps: {string})
	local members: {[Player]: number} = {}
	local votes: {[Player]: string} = {}
	local size = 0
	local deadline: number? = nil
	local queue = {}
	function queue.join(player: Player, now: number): number?
		if members[player] or size >= config.Capacity or #maps == 0 or (deadline and now >= deadline) then return nil end
		local slot = 1
		local used: {[number]: boolean} = {}
		for _,taken in members do used[taken] = true end
		while used[slot] do slot += 1 end
		members[player] = slot
		player:SetAttribute("Queued",true)
		size += 1
		if size >= minimum and not deadline then deadline = now+config.Countdown end
		return slot
	end
	function queue.leave(player: Player)
		if not members[player] then return end
		members[player] = nil
		votes[player] = nil
		player:SetAttribute("Queued",nil)
		player:SetAttribute("Vote",nil)
		size -= 1
		if size < minimum and deadline then
			deadline = nil
			for voter in votes do voter:SetAttribute("Vote",nil) end
			table.clear(votes)
		end
	end
	function queue.vote(player: Player, id: string, now: number)
		if not deadline or now >= deadline or not members[player] or #maps < 2 or not table.find(maps,id) then return end
		votes[player] = id
		player:SetAttribute("Vote",id)
	end
	function queue.contains(player: Player): boolean
		return members[player] ~= nil
	end
	function queue.snapshot(now: number): ({Player}, {[string]:number}, number?)
		local roster,counts = {},{} :: {[string]:number}
		for player in members do table.insert(roster,player) end
		table.sort(roster,function(a,b) return members[a] < members[b] end)
		for _,id in votes do counts[id] = (counts[id] or 0)+1 end
		return roster,counts,if deadline then math.max(0,math.ceil(deadline-now)) else nil
	end
	return queue
end
return Queue
