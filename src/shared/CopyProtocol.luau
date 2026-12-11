--!strict

export type Action = "Copy" | "Disconnect" | "Sync"
export type MovementMode = "Walk" | "Run"

-- CopyAction client -> server:
--   requestId: positive integer, monotonic per client session
--   action: "Copy", "Disconnect", or "Sync" (requests current state without changing links)
--   targetUserId: required only for "Copy"
export type CopyActionRequest = {
	requestId: number,
	action: Action,
	targetUserId: number?,
}

-- CopyState server -> client. Updates with no requestId are unsolicited state changes.
-- followerCount is the number of players currently copying the recipient.
export type CopyStateMessage = {
	requestId: number?,
	accepted: boolean?,
	reason: string?,
	targetUserId: number?,
	followerCount: number,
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
}

return table.freeze({
	ActionRemoteName = "CopyAction",
	StateRemoteName = "CopyState",
	MovementRemoteName = "MovementSample",
})
