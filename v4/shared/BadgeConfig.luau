--!strict
-- Badge ids from Creator Hub > Badges. Fill these in after creating the
-- badges (see docs/BADGES.md for the exact names and steps). Any id left as
-- nil is skipped silently, so the build never errors before setup.
return table.freeze({
	FirstWin = nil :: number?, -- "Copy or Die" — win your first round
	Survivor = nil :: number?, -- "Still Standing" — survive any round you joined
	Podium = nil :: number?, -- "Medal Chaos" — finish 1st, 2nd or 3rd
})
