--!strict

return table.freeze({
	CopyRange = 30,
	BreakRange = 80, -- A link ends once the pair drifts this far apart.
	MovementSampleRate = 20,
	MaxMovementSamplesPerSecond = 30,
	StaleMovementTimeout = 0.35,
	WalkSpeed = 16,
	RunSpeed = 24,
	CopyRequestCooldown = 0.15,
	JumpRetransmitSamples = 3,
	JumpEventCooldown = 0.2,
	MaxDirectionMagnitude = 1.05,
})
