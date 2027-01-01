--!strict
-- Awards Roblox badges after a finished round. Every path is defensive:
-- Studio without API access, missing badge ids, or a full DataStore queue
-- must never break results, so each call is pcall'd and nil ids no-op.
local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local root = game:GetService("ReplicatedStorage").CopyChaos
local ids = require(root.Shared.BadgeConfig)

local Badges = {}

local function award(player: Player, key: string)
	local id = ids[key]
	if id == nil then
		return -- Not configured yet. docs/BADGES.md explains how to enable.
	end
	local ok, has = pcall(function()
		return BadgeService:UserHasBadgeAsync(player.UserId, id)
	end)
	if ok and has then
		return -- Already owns it.
	end
	local granted, problem = pcall(function()
		BadgeService:AwardBadge(player.UserId, id)
	end)
	if not granted then
		warn("Badge award failed", key, problem)
	end
end

-- row is one entry from Scoring.results. Server-side truth only.
function Badges.consider(player: Player, row: any)
	if not player or player.Parent ~= Players then return end
	if row.winner then
		award(player, "FirstWin")
	end
	if row.survived then
		award(player, "Survivor")
	end
	if row.place and row.place <= 3 and not row.left then
		award(player, "Podium")
	end
end

return Badges
