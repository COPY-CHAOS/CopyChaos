# Known issues ledger

Everything on this list is known, real, and nobody should have to rediscover it. Severity: **A** = blocks play/release, **B** = visible bug or misleading artifact, **C** = cleanup.

| # | Sev | Issue | Detail / next step |
| --- | --- | --- | --- |
| 1 | A | `CopyTheMove_V4_Studio.rbxl` is stale | Committed before the 2027-01-01 pass. Rebuild with `rojo build v4.project.json --output CopyTheMove_V4_Studio.rbxl` before any Studio session. Until then the place has no events/sounds/leaderboard/credits. |
| 2 | A | New code never ran in Studio | Events, Juice, SoundBank wiring, Credits, Leaderboard, Badges, Feed cue changes — parse-checked and unit-rules-passing only. Run `docs/PLAYTEST.md` section B on Windows. |
| 3 | B | Targeted lightning has no escape guarantee | Wave-dropped cells keep a safe neighbour; a lightning strike under you may not. Mitigation: `LightningLead` in `MatchConfig.Events` or add escape validation before `warnAt`. |
| 4 | B | Wind force tuning unverified | `WindAccel` 18 u/s² + `WindTravelBonus` 22 u/s are starting points; strong gusts vs Humanoid friction unknown. Watch for speed snap-back via the anti-cheat. |
| 5 | B | Icon art id mismatch | `UI.art` references image ids `170813352` (Music) and `6824924955` (SFX); `credits.json` lists `…353` and `…479` for the same two icons. Either the UI icons point at wrong/deleted assets or the credits name the wrong assets. Verify against the Creator Store and align ids + `credits.json`. |
| 6 | B | `rbxassetid://203785492` asset-type warning | Predates all 2027 pass work; shows in Studio Play. Identify the referencing instance (likely a leftover in Lobby/Coast) and replace or remove. |
| 7 | C | `v4/Coast.rbxm` unused as a playable map | It's authored scenery mapped into Workspace; no `MatchConfig.Maps` entry. Either design it as "Harbor" (needs WaveCells/spawns/FloorHazard integration + Studio verification) or leave it as scenery. Not wired on purpose. |
| 8 | C | CI never executed | `.github/workflows/ci.yml` passes `bash -n` logic review only; first real run happens on GitHub Actions. `scripts/check.*` likewise only shell-syntax-checked (`.ps1` never executed — no PowerShell here). |
| 9 | C | `events` Studio spec unrun | `tests/studio/specs/events.luau` — written blind; expect to fix assertions after the first run, like the 2026-12-23 `lifecycle` flake. |
| 10 | C | `.reference/` upstream clones | Local-only (sandbox `.git/info/exclude`); ~25 MB of agent skill repos. Not part of the game; delete them once the team is done consulting them. |
| 11 | C | Badges/leaderboard need owner setup | Creator Hub badges + `_BadgeConfig.luau` ids; OrderedDataStore API access on the live place; otherwise panels show "unavailable" / no-op silently. |
| 12 | C | `harbor-credits.json` naming | Two credit files (`credits.json` 4 UI assets, `harbor-credits.json` 15 scenery/icons). Credits screen embeds both; if assets change, update `v4/client/Credits.client.luau` too — it is a manual copy, not a live parse of the JSON. |
| 13 | B | Copying award double counting | `RoundEvents` accrue copySeconds at 2× during Frenzy; the existing 40-point cap still applies (`Scoring` clamps by variation cap), so Frenzy only helps reach the cap faster — that is the intended design, documented so nobody "fixes" it. |
| 14 | A | Roblox cannot play the repo's WAVs | `assets/audio/*.wav` are local files; until they are uploaded per `docs/AUDIO_UPLOAD.md`, cues use engine fallbacks (identical to pre-pass behavior) and the lobby keeps the chiptune-test loop. |
