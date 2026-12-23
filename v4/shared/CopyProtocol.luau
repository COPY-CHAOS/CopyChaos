--!strict

export type Action = "Copy" | "CopyMe" | "Disconnect" | "Sync"
export type MovementMode = "Walk" | "Run"

-- CopyAction client -> server:
--   requestId: positive integer, monotonic per client session
--   action: "Copy", "CopyMe", "Disconnect", or "Sync" (requests current state without changing links)
--   targetUserId: real player ID or server-registered practice Noob key below -2147483647
export type CopyActionRequest = {
	requestId: number,
	action: Action,
	targetUserId: number?,
}

-- CopyState server -> client. Updates with no requestId are unsolicited state changes.
-- An unsolicited reason explains why the server ended the recipient's own link.
-- followerCount is the number of followers currently copying the recipient.
export type CopyStateMessage = {
	requestId: number?,
	accepted: boolean?,
	reason: string?,
	targetUserId: number?,
	followerCount: number,
	noobFollowing: boolean,
	characterGeneration: number,
}

-- MovementSample client -> server. Do not send client timestamps; server receive time
-- determines freshness. Counters are monotonic within a character generation.
export type MovementSample = {
	characterGeneration: number,
	sequence: number,
	direction: Vector3,
	mode: MovementMode,
	jumpId: number,
	jumpEventId: number,
	matchId: number?,
}

return table.freeze({
	ActionRemoteName = "CopyAction",
	StateRemoteName = "CopyState",
	MovementRemoteName = "MovementSample",
})
