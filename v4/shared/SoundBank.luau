--!strict
-- Single place that maps logical sound keys to Roblox asset ids.
--
-- Why: Feedback.client.luau used to pitch-shift one built-in sound for every
-- cue. Upload the synthesized WAVs in assets/audio/ to the Creator Hub audio
-- library (see docs/AUDIO_UPLOAD.md), paste the ids below, and every cue in
-- the game plays the real thing. Until then each entry falls back to the
-- engine-bundled sound that has always shipped, so the build keeps working.
--
-- Leave a value as `nil` to keep the fallback. The fallbacks are engine
-- files (guaranteed to exist): no invented asset ids anywhere.

export type Entry = {
	id: string?, -- "rbxassetid://..." once uploaded. nil = engine fallback.
	volume: number?, -- multiplier of the player's SFX volume setting
	pitch: number?, -- PlaybackSpeed
}

local SoundBank = {
	-- UI and rewards
	UiClick = { id = nil, pitch = 1 },
	Coin = { id = nil, pitch = 1 },
	Gift = { id = nil, pitch = 1 },
	-- Copying
	CopyOn = { id = nil, pitch = 1 },
	CopyOff = { id = nil, pitch = 1 },
	Jump = { id = nil, pitch = 1 },
	-- Hazards
	Warn = { id = nil, pitch = 1 },
	Collapse = { id = nil, pitch = 1 },
	Countdown = { id = nil, pitch = 1 },
	-- Outcomes
	Out = { id = nil, pitch = 1 },
	Win = { id = nil, pitch = 1 },
	-- Looping lobby theme (separate from SFX on purpose)
	LobbyTheme = { id = nil, pitch = 1 },
}

-- Engine fallbacks. These always exist because they ship inside the engine.
local FALLBACK: { [string]: { SoundId: string, PlaybackSpeed: number } } = {
	_default = { SoundId = "rbxasset://sounds/volume_slider.ogg", PlaybackSpeed = 1 },
	Collapse = { SoundId = "rbxasset://sounds/action_falling.ogg", PlaybackSpeed = 0.55 },
	_lobbyAmbience = { SoundId = "rbxasset://sounds/action_falling.ogg", PlaybackSpeed = 0.68 },
}

function SoundBank.resolve(key: string, music: boolean?): (string, number)
	local entry = SoundBank[key]
	if entry and entry.id then
		return entry.id, entry.pitch or 1
	end
	local fallback = FALLBACK[key] or FALLBACK._default
	return fallback.SoundId, fallback.PlaybackSpeed
end

function SoundBank.ambience(): (string, number)
	local theme = SoundBank.LobbyTheme
	if theme and theme.id then
		return theme.id, theme.pitch or 1
	end
	local fallback = FALLBACK._lobbyAmbience
	return fallback.SoundId, fallback.PlaybackSpeed
end

return SoundBank
