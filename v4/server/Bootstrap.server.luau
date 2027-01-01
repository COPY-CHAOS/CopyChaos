--!strict
-- Every stage is optional-ish to the SERVER SCRIPT RUNTIME: a failure prints the reason
-- and never deadlocks the other stages. The match remote is parented inside MatchService,
-- so the clients always see something and can report the failure instead of a black screen.

local ArenaService = require(script.Parent.ArenaService)
local CopyService = require(script.Parent.CopyService)
local LobbyService = require(script.Parent.LobbyService)

local worldsOk, worldsReason = pcall(function()
	require(script.Parent.Worlds).build()
end)
if not worldsOk then warn("Bootstrap: Worlds.build failed", worldsReason) end

local matchmaking = false
local lobbyOk, lobbyReason = pcall(function()
	matchmaking = LobbyService.start()
end)
if not lobbyOk then warn("Bootstrap: LobbyService.start failed", lobbyReason) end

if not matchmaking then
	local arenaOk, arenaReason = pcall(ArenaService.start)
	if not arenaOk then warn("Bootstrap: ArenaService.start failed", arenaReason) end
end

local copyOk, copyReason = pcall(CopyService.start)
if not copyOk then warn("Bootstrap: CopyService.start failed", copyReason) end

if matchmaking then
	local matchOk, matchReason = pcall(function()
		require(script.Parent.MatchService).start()
	end)
	if not matchOk then warn("Bootstrap: MatchService.start failed", matchReason) end
	local coinsOk, coinsReason = pcall(function()
		require(script.Parent.Coins).start()
	end)
	if not coinsOk then warn("Bootstrap: Coins.start failed", coinsReason) end
	local courseOk, courseReason = pcall(function()
		require(script.Parent.Course).start()
	end)
	if not courseOk then warn("Bootstrap: Course.start failed", courseReason) end
end

print(string.format("[COPY CHAOS] Bootstrap done. worlds=%s matchmaking=%s", tostring(worldsOk), tostring(matchmaking)))
