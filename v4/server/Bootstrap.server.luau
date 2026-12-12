--!strict

local ArenaService = require(script.Parent.ArenaService)
local CopyService = require(script.Parent.CopyService)

local LobbyService = require(script.Parent.LobbyService)
require(script.Parent.Worlds).build()
local matchmaking = LobbyService.start()
if not matchmaking then
	ArenaService.start()
end
CopyService.start()
if matchmaking then
	require(script.Parent.MatchService).start()
	require(script.Parent.Coins).start()
	require(script.Parent.Course).start()
end
