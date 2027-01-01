--!strict
-- Top-wins leaderboard. Uses an OrderedDataStore, so it only does real work
-- on live servers; every DataStore call is pcall'd and the lobby shows a
-- friendly "unavailable" state in Studio without API access instead of
-- erroring. Results and rewards never depend on this module.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TOP = 5
local CACHE_SECONDS = 60

local store = nil
local storeOk = pcall(function()
	store = DataStoreService:GetOrderedDataStore("CopyChaosWinsV1")
end)

local folder = Instance.new("Folder")
folder.Name = "CopyChaosLeaderboard"
folder.Parent = ReplicatedStorage

local function publish(data, available)
	folder:SetAttribute("Available", available)
	folder:SetAttribute("Updated", os.time())
	for i = 1, TOP do
		local entry = data and data[i] or nil
		folder:SetAttribute("Top" .. i .. "Name", entry and entry.name or nil)
		folder:SetAttribute("Top" .. i .. "Wins", entry and entry.wins or nil)
	end
end

local cache = nil
local cacheAt = 0
local names: { [number]: string } = {}

local function displayName(userId: number): string
	if names[userId] then return names[userId] end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local resolved = if ok then name else "Player " .. userId
	names[userId] = resolved
	return resolved
end

local Leaderboard = {}

function Leaderboard.refresh()
	if not storeOk or not store then
		publish(nil, false)
		return
	end
	if cache and os.clock() - cacheAt < CACHE_SECONDS then
		return
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, TOP)
	end)
	if not ok then
		publish(nil, false)
		return
	end
	local okItems, items = pcall(function()
		return pages:GetCurrentPage()
	end)
	if not okItems then
		publish(nil, false)
		return
	end
	local data = {}
	for i, item in items do
		local userId = tonumber(item.key)
		if userId then
			data[i] = { userId = userId, name = displayName(userId), wins = item.value }
		end
	end
	cache = data
	cacheAt = os.clock()
	publish(data, true)
end

function Leaderboard.recordWin(userId: number)
	if not storeOk or not store then return end
	local ok = pcall(function()
		store:IncrementAsync(tostring(userId), 1)
	end)
	if ok then
		cacheAt = 0 -- Force the next refresh to see the new total.
		pcall(Leaderboard.refresh)
	end
end

-- Publish a first snapshot shortly after boot without blocking startup.
task.delay(10, function()
	pcall(Leaderboard.refresh)
end)

return Leaderboard
