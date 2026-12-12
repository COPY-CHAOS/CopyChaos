--!strict

local LobbyConfig = {
	Enabled = true,
	UseLobbySpawns = true,
	RootName = "Lobby",
	-- The harbor is authored at its final world coordinates.
	IslandOffset = Vector3.zero,
	TemplatePosition = Vector3.new(525,128,0),
	RecoveryY = -20,
	PulsePeriod = 2.4,
	PortalPeriod = 3.2,
}

return LobbyConfig
