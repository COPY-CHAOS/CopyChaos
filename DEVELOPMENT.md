# Development log

## Task 2 — Development Environment Setup

| Check | Result |
| --- | --- |
| Project access | Workspace file creation, read-back, and cleanup were verified. |
| Roblox Studio | Editor executable found and product metadata verified. |
| Developer tools | Git 2.54.0 and GitHub CLI 2.106.1 available. VS Code installed. |
| Rokit and Rojo | Rokit 1.2.0 and pinned Rojo 7.7.1 run from the Rokit tool directory. The directory is in the Windows user PATH. |
| Rojo Studio plugin | The official 7.7.1 plugin connected to the running `CopyChaos` server at `127.0.0.1:34872`. A temporary `CopyConfig` change to `SelectionRange = 31`, followed by its reversion to `30`, appeared in Studio Output. Live file updates and reversion were verified. |
| Git | `main` tracks `origin/main`. The repository uses the authenticated GitHub account's `noreply` commit email. The first two commits were recreated with both file trees and commit messages verified byte for byte. The original history is backed up locally and was excluded from the push. |
| Rojo build | `rojo build --output build/CopyChaos.rbxlx` succeeded. The place contains the expected shared, server, and client folders. |
| Rojo serve | `http://127.0.0.1:34872/api/rojo` returned HTTP 200 with `CopyChaos` and Rojo 7.7.1 in its metadata. A persistent shell session responded after the launcher command returned. |
| GitHub CLI | The configured account authenticated successfully against the GitHub API. |
| GitHub organization | The private [COPY-CHAOS/CopyChaos](https://github.com/COPY-CHAOS/CopyChaos) repository was verified. The owner reported the teammate invitation is already sent. |

### Setup issue

The Rojo plugin install command could not find the Studio registry entry on this machine. The release file was installed using Rojo's documented manual method. A terminal launched before Rokit installation can still use its old PATH. The first Studio connection attempt failed after the short-lived server process ended; the persistent server and Studio plugin connection now work.

## Task 3 — Build Basic Arena and Player Controls

### Implemented

- Rojo builds an 80 × 64 stud floating platform with visible edges and 12 separate spawn pads into `Workspace > Arena`. Earlier prototype builds created the arena at runtime, so it was absent in Edit mode. The older `CopyChaos.rbxlx` used in prior Studio sessions contained neither the arena nor the game scripts.
- `Bootstrap` starts `ArenaService`, which validates the authored arena and assigns a spawn pad to each player. It retains the reservation through respawns and releases it when the player leaves. The first two pads are 16 studs apart.
- The client lists nearby living players within a configurable 30 studs. Selecting a username shows the target in the HUD and applies a client-only highlight. Clear, death, respawn, leaving, and moving out of range invalidate the selection.
- The prototype uses Roblox's default walking, jumping, and camera controls. The HUD accepts mouse and touch activation. Avatar collisions retain the Studio defaults in this slice.

### Verification and pending work

| Check | Result |
| --- | --- |
| Luau compilation | The five prototype scripts compiled with the official standalone Luau 0.749 compiler. This check covers compilation and does not validate Roblox engine behavior. |
| Rojo build | `build/CopyChaos-prototype.rbxlx` rebuilt with Rojo 7.7.1. Verified the collidable floor, all 12 distinct enabled neutral pads within the platform footprint, and all five embedded scripts against the latest source. |
| Spawn logic | A standalone Luau check with mocked Roblox services verified reservations, reuse on exit, and clear startup errors for an incomplete arena. |
| Code review | A separate review checked spawn assignment, target invalidation, client isolation, and GUI lifetime. No blocking issue was found. |
| Studio arena and spawns | Opened the rebuilt prototype in Studio and framed the arena in Edit mode. In a **Server & Clients** session, Player1 landed at `Spawn01` and Player2 at `Spawn02`. A downward raycast from each avatar hit `Workspace.Arena.Platform`. No arena startup error appeared in the server log. |
| Two-client mutual selection and HUD | In **Server & Clients** with two players, each client selected the other. Each HUD showed the selected username. The selecting client saw the selected avatar's highlight while the other client did not. Clear restored `No player selected`. |
| Selection invalidation | In Studio, moving the selected target beyond 30 studs, resetting them, and having them leave each cleared the other client's target. |
| Camera | The owner manually verified right-click orbit and mouse-wheel zoom in both Studio clients. |
| Walking and jumping | The owner manually verified WASD movement and Spacebar jumping in both Studio clients. |
| Rojo live sync | Connected Studio to `rojo serve`. A temporary `CopyConfig` edit to `SelectionRange = 31` was read from Studio's Command Bar Output, then the restored value `30` arrived live. |
| Remaining Studio checks | Touch layout and movement-copying behavior. |

The arena supports 12 players. Set the place capacity accordingly for a shared playtest. Use the generated place to check falling, since syncing into a Studio Baseplate preserves its stock floor and spawn.

## Multiplayer verification

The owner confirmed both clients passed WASD movement, Spacebar jumping, right-click camera orbit, and mouse-wheel zoom. Selection is client-local and clears on explicit Clear, range loss, reset, and target exit. Rojo live updates and reversion passed. Touch layout remains unchecked.

## Task 4 — Real-time movement copying (prototype)

### Implemented

- `CopyProtocol` defines reliable `CopyAction` and `CopyState` messages plus an `UnreliableRemoteEvent` for movement samples. `CopyConfig` centralizes copy range, 20 Hz sampling, the 30 samples/second cap, stale timeout, walk/run speeds, copy cooldown, three-sample jump retransmission, and a server-side jump-event cooldown.
- `CopyService` validates monotonic request IDs, action types, live target identity, self-copy, character health, range, direction bounds, movement mode, sample generation/sequence, jump counters/events, and movement sample rate. It owns the one-target graph and refuses cycles. It resolves chains to their independent movement source and applies direction with `Humanoid:Move()` without copying position. The server sets follower network ownership, clears stale direction, discards jump edges first observed while airborne, rejects event packets outside the retransmit sequence window, rate-limits new jump IDs, and clears links on death, reset, or player exit. Sync and idle Disconnect acknowledgements are throttled; connected detach remains immediate.
- The client reports horizontal world movement direction, walk/run state, a monotonic jump counter, and a jump event ID for only the configured retransmit samples. It suppresses local movement/jump input while copying, adds Left Shift run, and restores controls immediately when Disconnect is pressed. Detached unsolicited state resolves a pending Disconnect without allowing older acknowledgements to restore stale links. The HUD includes Copy/Switch Target, Disconnect, selected/current target, follower count, and validation feedback. `CopyService` adds a colored Beam between each follower and their direct target.
- Studio test players may have zero or negative UserIds. Target resolution therefore accepts only a bounded integral ID that matches a different currently registered Player; it does not trust a client-supplied Player instance.

### Verification and pending work

| Check | Result |
| --- | --- |
| Rojo build | `rojo build --output build/CopyChaos-prototype.rbxlx` succeeded after the jump, cooldown, and acknowledgement fixes. Rojo packages the current source but does not compile Luau. |
| Diff hygiene | `git diff --check` passed. |
| Jump review | Independent debug, server, client, test, and final-review passes traced the delayed jump to the server leaving a jump ID pending while the follower was airborne, combined with the client repeating that ID indefinitely. The fix separates the monotonic counter from a three-sample event ID, consumes each event on first observation, rejects event packets whose sequence gap exceeds the retry window, and applies a 0.2-second server cooldown. The final reviewer also identified and we fixed a disconnect-ack race by advancing the ack watermark when detached unsolicited state clears a pending disconnect. |
| Two-client Studio launch | An earlier fresh build containing the primary jump-event fix opened in Studio and Server & Clients mode was selected. Studio created a server window but did not create either client after roughly 20 seconds; no gameplay cases ran. The final acknowledgement and cooldown edits were subsequently rebuilt but not launched in Studio. |
| Earlier Copy/Disconnect UI check | An earlier pre-fix two-client session showed `Copying: Player1`; pressing Disconnect immediately changed the HUD to `Not copying`. This evidence does not validate the current jump fix or movement behavior. |
| Jump and movement cases | Normal jump, moving jump, repeated jump, airborne follower, Disconnect during jump, target switch during jump, packet drop/delay, and duplicate/stale jump cases remain unverified in Studio. The local two-client launch did not produce client windows. |
| Direction/run, beam, chains, cycles, lifecycle | Not verified in Studio on the current source. Static inspection confirms the intended paths, but actual gameplay remains required. |
| Runtime logs | Studio displayed the existing asset-type warning (`rbxassetid://203785492`); no CopyService-specific runtime error was captured in the visible Output panel. |
| Toolchain | Rojo 7.7.1 is available; Luau CLI/analyzer and a test runner were not found. `rojo build` is a packaging check, not a Luau compilation or runtime test. |
| Remote hardening note | A read-only review found that a modified client can advance `jumpId` far ahead with samples whose `jumpEventId` is zero, suppressing later mirrored jumps from that client. The normal client increments by one. Bound server counter advancement before adversarial or public testing. |

Before treating movement copy as playable, run two clients on the latest build. Check all cases above, hold WASD/Left Shift/Space on the leader while confirming the follower retains its position, inspect Disconnect restoration and direct-target Beam, then run four clients for a chain and attempted loop. No latest-build multiplayer movement-copy pass is claimed.

## Handover checkpoint — 2026-12-11

- Stable arena/selection checkpoint: `c6e1286`.
- Movement implementation: `f471f73`; handover documentation: `411ac61`.
- At the owner's explicit request, `codex/movement-copying` was merged into `main` in merge commit `1d035e5` before multiplayer verification. Manual multiplayer tests are deferred until after two further implementation tasks.
- The source tree passed `rojo build --output build/CopyChaos-prototype.rbxlx` and `git diff --check` before the merge. The local Studio session on the prior machine did not start client windows, so movement copying remains unverified in multiplayer.
- `AGENTS.md` records project rules. `HANDOVER.md` contains fresh machine setup, cloning, build, launch, and next assignment instructions.

## Post-merge verification — 2026-12-11

- Local `main` includes the complete `codex/movement-copying` branch. The merge base was `c6e1286`, the feature tip was `411ac61`, and the local merge commit is `1d035e5`.
- `rojo build --output build/CopyChaos-prototype.rbxlx` passed on the merged source. `git diff --check main..codex/movement-copying` passed before merge.
- GitHub now reports `origin/main` at `2badb8d`, equal to local `main`; the repository is private. The source branch remains available at `origin/codex/movement-copying` commit `411ac61`.
- No Roblox Studio or multiplayer test was run during this merge. Direction/run/jump copying, switching, Disconnect during motion, chain behavior, and lifecycle cases remain unverified. The known jump-counter hardening issue is still open.

## V4 test notes

Build with `rojo build v4.project.json --output build/CopyTheMove_V4.rbxl` and generate a map with `rojo sourcemap v4.project.json --output build/v4-map.json`. Avoid syncing the default or harbor project into a V4 session.

Solo Studio checks covered three vote selections, launches, Noob Copy and Copy Me, return to lobby, lift cleanup, reward credit, shop equip, and mobile settings, visibility and voting controls. The economy transaction tests checked all seven days, repeat claims, rollover and duplicate grant protection. Studio captures showed UI but no 3D scene. Visually inspect each map on a rendering device and verify audio, performance and saving across reconnects in a published private test experience before release. Still run the two-client copy, switch, jump and disconnect checks and four-client chain and cycle tests in AGENTS.md. The solo test is not evidence of multiplayer replication.

## V4 hazard, elimination and spectator update

- `ArenaTemplateService` now attaches the existing hazard fixture set to every active V4 map session. Classic Arena uses the ChaosRing layout; Neon City uses ChaosRing; Sky Islands uses FracturedSky. Fixtures are transformed from source-map pivot space and owned by the match session, so controller stop/reset/destroy cleanup also covers Classic Arena.
- Falling, dead or otherwise non-live roster characters are eliminated from the active roster. Elimination detaches Copy state, freezes a living eliminated character, excludes them from scores/rewards, and marks them with `Eliminated`. Eliminated players can request Next/Previous survivor selection; the client follows `SpectatorTargetUserId` with the camera and restores its own camera on return to lobby. Copy actions and movement samples from eliminated players are rejected.
- Existing server `CopyService` chain resolution and cycle rejection were preserved; no second copy implementation was added.
- Verification on this branch: `rojo build v4.project.json --output build/CopyTheMove_V4.rbxl` passed; `git diff --check` passed. Source review only; Roblox Studio was not run. No three-map hazard run, elimination/spectator run, two-player copy run or four-player chain run is claimed. Latency and packet-loss behavior remain unverified in Studio.

## V4 visual hazard follow-up — 2026-12-13

- Root cause: `Worlds.venue()` creates an empty `Hazards` folder for generated Neon City and Sky Islands, while `ArenaTemplateService` previously skipped fixtures whenever any `Hazards` folder existed. All active maps also retained a solid foundation beneath disappearing tiles, preventing a fall through those tiles. Falling detection used world Y=0 although V4 arenas are elevated.
- `ArenaTemplateService` now populates empty hazard folders with the existing fixtures, positions them relative to each active map floor, segments the floor into matching 8-stud cells, removes four corner cells and a 3×3 cell gap beneath the moving platform, and avoids spawn pads when placing the hazards. It restores the Classic Arena collider during cleanup. `MatchService` now uses a fall threshold 18 studs below the active arena floor and validates/raycasts against the segmented floor.
- Fixture folders and required tile/platform/waypoint/rotor parts are validated before the Classic Arena floor is made transparent and non-collidable. This prevents malformed hazard templates from leaving the original floor disabled. Actual failure-injection testing of malformed templates has not been performed.
- Updated build `CopyTheMove_V4_Studio.rbxl` was opened in Roblox Studio. One-client playtests loaded Classic Arena and Neon City. Classic Arena showed the Noob HUD, Copy and Copy Me UI, a visible rotor and the arena floating above the void; a corner floor notch was visible at a zoomed-out angle. Neon City loaded with its themed geometry, arena floor and Copy HUD. The one-client session reached the lobby/results screen. In the solo Classic test, Copy Me changed follower count to 1 with the Noob target; Copy showed `Copying: Noob`, and clicking it again returned to `Not copying`.
- The visible Output pane contained an asset warning: `rbxassetid://203785492 failed due to: Asset type does not match requested type`. No other runtime errors were visible in the inspected pane during those launches. An earlier `Missing arena floor` startup error was fixed by accepting non-empty `HazardFloorSegments` as the active floor and including those cells in spawn validation.
- These are partial visual/solo observations, not successful hazard-cycle or multiplayer verification. This session did not confirm a tile warning/disappearance/restoration cycle, moving-platform motion, rotor motion across a timed comparison, falling elimination, hazard reset, spectator controls, two-player copying, four-player chains, cycle rejection, lifecycle cleanup, latency/packet loss, or Sky Islands low-gravity restoration. No screenshot image files were saved from Studio. These checks remain required before merge/release.
- A later Test > Start Server and Clients attempt launched the V4 round and displayed the Noob target, the `Tap Copy again to stop` indicator and a visible connection beam after pressing Copy. The Roblox pause roster contained only `Player1`, so this did not establish a two-client test. The session reached the Results panel showing a one-player `Player1` victory; movement synchronization and disconnect behavior were not verified in this run. Studio Output also showed the Roblox default `ChatScript` `CoreGuiChatConnections` registration error and the asset type warning above. This does not change the unverified multiplayer status.

## V4 playable beta — 2026-12-23

Branch `feature/v4-playable-beta`, based on `codex/v4-hazards-spectator-chains` (`cc7d046`, PR 2, open at the time).

### Gaps found in the existing build and fixed

| Problem | Fix |
| --- | --- |
| A round did not end when one player was left | Ends on the last survivor |
| Players who went out got no results, score or reward | Everyone who took part is ranked and shown results |
| An eliminated player who respawned could land on the live arena, frozen in the way | Bodies wait on the lobby overlook and collide with nothing |
| Hazards existed only at the corners, so the middle was safe forever | Floor waves and ring collapse |
| Floor cells left a 2-stud hole along the walls on two maps | Cells now divide the floor exactly |
| The moving platform teleported riders every frame; the rotor's half-turn tween could reverse | Servo rail and steady rotation |
| The Noob worked only in Studio, so live players could not practise | One Noob per practice session, live servers included |
| Disconnect returned control by automatic ownership, which can choose a nearby player | Ownership goes to the player explicitly |
| `JumpRequest` repeats while the key is held; a forged jump counter could mute a leader | One event per real takeoff, and a bounded counter |
| Touch players could not run | RUN button |
| One dead or leaving player could cancel a launch, and tapping PLAY could wipe the votes | Rollback and a 0.7 second grace period |
| The Copy panel covered the player's own character | Docked left, sized to its content |

### Tuning

Every value is in `v4/shared/MatchConfig.luau` or `CopyConfig.luau`. Starting points: 180 second rounds (120 in Hazard Rush); floor warnings 2.2 falling to 1.5 seconds and never below 1.2, against about 0.8 seconds to walk a full cell diagonal; waves every 6 falling to 3.4 seconds dropping 7% rising to 30% of the floor; rings collapse from 40% to 90% of the round; hazard rate 0.85, 1 or 1.35 by variation. These numbers come from calculation and scripted sessions, not from groups of people playing. Expect to adjust them after a playtest.

### Test evidence

Real Roblox Studio 0.751 sessions with separate local clients, driven by `tests/studio`. Every check below passed on the final source (212 checks, no server or client script errors).

| Spec | Clients | Checks | Covers |
| --- | --- | --- | --- |
| `lifecycle` | 2 | 36 | Minimum players, joining and leaving the queue, votes, ties, prepare phase, time limit, shared first place, simultaneous falls, second round, variation rotation, copy-spam farming, client teleport undone, coins paid once, shop and daily gift |
| `copy` | 2 | 37 | Walking, running, turning, stopping, single and repeated jumps, airborne jumps, disconnecting while moving and jumping, ownership return, range break, target death, invalid requests, forged samples |
| `chain` | 4 | 35 | Four-player chain movement and jumps, beams, follower counts, loop rejection, switching, leaving from the middle, death, spectating Next and Previous, watched player going out, respawn, a player leaving the game |
| `solo` | 1 | 31 | First-visit offer, every practice step, falling and resetting in practice, saved completion, solo round with the Noob, perch rule, profile rules on sample records |
| `arena`, `neon`, `sky` | 2 each | 21 each | Voted map, separate spawns, floor opening and returning, nothing solid inside gaps, corner tiles, platform and rotor motion, a real fall through dropped floor, results, gravity, cleanup |
| `shrink` | 1 | 10 | A compressed full round: rings collapse in order, fixtures retire, the core stays playable |

Bots moved the real characters and sent the real remote requests. Rounds and timers were shortened for these runs. `lune run tests/unit/run` passed 13 rule tests, `rojo build` succeeded, and the scripts in the built place were compared with `v4/` and match. luau-lsp reports no undefined names; it still lists type-inference warnings, mostly in untyped older modules.

Neon City and Sky Islands were also checked by eye in Studio: warnings, open gaps, HUD, vote screen and welcome panel. Classic Arena was covered by the scripted checks only.

### Not tested

See the release readiness section below, which covered most of the gaps this first round of testing left.

### Independent review

A separate read-only review of validation, lifecycle and persistence found no high-severity defects. Its findings are fixed: lost rewards after a failed save, a profile stuck as unavailable, shop request flooding, missing speed checks in rounds, and missing cooldowns on practice and rejected copy requests.

### Known limits

- Players simulate their own characters. The server undoes impossible horizontal speed, eliminates long hovering and limits perches, but a modified client can still react to warnings perfectly.
- The `rbxassetid://203785492` asset type warning predates this work.
- Older sections of this file describe earlier builds and are kept as history.

## Release readiness — 2026-12-31

PR 2 and PR 3 are merged. This work is on `feature/v4-release-readiness`, based on `main`.

### Followers were slower than their leader

Copied players moved about 5 studs per second slower than the player they copied (11 against 16 walking, 20 against 24 running), on an idle server at 60 frames per second. Earlier specs allowed enough difference to miss it.

A controlled comparison found the cause. The same avatar run by the server moved at exactly 16, and so did a follower whose client controls were off. With controls on, Roblox's control script told the character to stand still every frame, and that replaced the copied movement in about one physics step in five. `CopyController` now drops that output while a link lasts, but lets the script keep tracking keys and the touch stick, so a direction held through Disconnect works immediately. The `speed` spec now requires both speeds to match within 8%.

### Also fixed

- A reward still waiting to be saved when its player left was lost. It is now saved on leaving.
- On phones, the RUN button covered the practice Leave button, and Settings switches were 19 pixels tall.
- Studio showed a lighting migration dialog to everyone opening the file. The project now states the mode Studio was choosing.

### Evidence

Roblox Studio 0.751.0.7511608.

The latest run of every spec passed on the final game code: 469 checks in 19 specs, with no server or client script errors. The lifecycle spec first failed intermittently because of the test, not the game: idle bots were caught by a floor wave or carried off by the rotor, and the limit for an undone teleport ignored one server step. Those runs were traced, the test corrected, and it then passed twice normally and once with lag.

| Spec | Clients | Checks |
| --- | --- | --- |
| `lifecycle` | 2 | 38 |
| `copy` | 2 | 37 |
| `chain` | 4 | 35 |
| `solo` | 1 | 31 |
| `arena` | 2 | 21 |
| `neon` | 2 | 21 |
| `sky` | 2 | 21 |
| `shrink` | 1 | 10 |
| `saving` | 2 | 17 |
| `taps` | 1 | 37 |
| `clicks` | 2 | 21 |
| `speed` | 2 | 8 |
| `phone` | 1 | 17 |
| `bigphone` | 1 | 17 |
| `tablet` | 1 | 17 |
| `copylag` | 2 | 37 |
| `chainlag` | 4 | 35 |
| `lifecyclelag` | 2 | 38 |
| `fullround` | 4 | 11 |

What each new spec covers:

| Spec | Covers |
| --- | --- |
| `copylag`, `chainlag`, `lifecyclelag` | The copy, chain and lifecycle checks with 30 ms delay and up to 10 ms jitter in each direction and 0.5% loss, the most Studio will simulate. Measured ping was about 72 ms, against 0 to 1 ms without it. |
| `saving` | The real profile code against a stand-in DataStore: failed loads, failed saves, saves whose reply is lost, purchases, daily gift, leaving while a reward is owed |
| `phone`, `bigphone`, `tablet` | iPhone 7, iPhone 16 Pro Max and iPad 9 simulation: every screen checked for overlapping, off-screen or tiny buttons |
| `taps` | A phone player taps every main button through practice, shop, daily gift, settings, voting, a round and Play Again |
| `clicks` | Two desktop players with real mouse and keyboard input |
| `speed` | Follower speed against leader speed |
| `fullround` | One full-length round at the shipped tuning, played by four self-steering clients with 0.25 to 0.55 second reactions |

Two full-length rounds at the shipped tuning gave a decided round (players out at 98, 114 and 163 seconds) and a time-limit round (one out at 83 seconds, three sharing first place). The slowest server frame was 154 ms.

### Still needs people or a published place

- Saving and reloading through Roblox's real DataStores.
- A real phone: comfort, frame rate, sound.
- Whether it is fun and fair for a group. Self-steering clients show that rounds last and end, not how they feel.
- More than four players at once. This PC does not have the memory for more clients.
- Heavier packet loss than 0.5%.

## 2027-01-01 — Local working-tree pass (nothing committed, nothing on GitHub)

Requested by the owner: reference-repo downloads plus a large polish pass (audio, juice, CI, content). The `.reference/` clones of the five upstream repos are excluded via the sandbox-local `.git/info/exclude` (never committed). A stray local `.gitignore` commit `13fc66f` from earlier the same day was reverted; the branch was reset to `198e709` and every change below exists **only as uncommitted working-tree files**. GitHub is untouched.

### Implemented (code-complete, untested in Studio)

| Area | Change |
| --- | --- |
| Audio | Original CC0 chiptune SFX + 17 s loopable lobby theme synthesized with pure Python (`assets/audio/synth.py`, 12 WAVs). `v4/shared/SoundBank.luau` maps cue keys to asset ids with engine-file fallbacks. `Feedback.client.luau` routes Coin/Gift/CopyOn/CopyOff/Warn/Out/Win/UiClick/Countdown cues through it; lobby music switches to `MusicVolume` setting once a theme id is uploaded; 16-note test loop kept as fallback. Upload steps: `docs/AUDIO_UPLOAD.md`. |
| Juice | New `v4/client/Juice.client.luau`: elimination red flash + FOV punch, win FOV kick + gold flash + GUI confetti (46 sprite particles), pulsing danger vignette driven by the existing `InDanger` attribute, GO! punch. `ReducedFX` respected throughout. |
| Credits | New `v4/client/Credits.client.luau`: lobby-only CREDITS button + scrolling attribution panel covering the 4 UI-icon and 15 harbor-scenery assets plus original audio and platform fonts. |
| New variation | `CopyChaos` in `MatchConfig` (150 s, hazardRate 1.2, copy points capped at 60); added to `Rotation`. Unit rules still pass and the warnings test now covers 4 variations. |
| Badges | `v4/shared/BadgeConfig.luau` (all ids nil by default) + `v4/server/Badges.luau`; hooked into `MatchService.settle()` for FirstWin / Survivor / Podium. No-op until ids are set. `docs/BADGES.md`. |
| Leaderboard | `v4/server/Leaderboard.luau` (OrderedDataStore `CopyChaosWinsV1`, pcall-guarded, 60 s cache, publishes top-5 into a `ReplicatedStorage.CopyChaosLeaderboard` folder) + lobby-only `TOP WINS` panel (`v4/client/Leaderboard.client.luau`). Hooked into `settle()`. |
| CI | `.github/workflows/ci.yml` (ubuntu-latest: rokit install, lune unit rules, rojo build, artifact, Studio specs honestly skipped) + `scripts/check.sh` / `scripts/check.ps1`. `docs/CI.md`. |
| Docs | `docs/AUDIO_UPLOAD.md`, `docs/BADGES.md`, `docs/CI.md`, `docs/LAUNCH.md`, `docs/PLAYTEST.md`. |

### Verification evidence for this pass (honest)

- `luau-compile --only-parse` (real Luau 0.751 built from source): **all 69 files parse clean**.
- `luau-analyze --mode=strict` on the three new shared modules: **clean**.
- `tests/unit/run` executed on the Luau VM via a shimmed `require`: **13/13 pass** (includes the CopyChaos variation).
- `rojo build` **NOT run** (release binaries blocked in this sandbox); Studio integration specs **NOT run**. Nothing claims runtime behavior of the new client modules — they are parse-checked and hand-reviewed only. The committed `CopyTheMove_V4_Studio.rbxl` does NOT contain any of this; rebuild before Studio testing.
- `ci.yml` cannot be executed here; the Rokit 1.2.0 asset names were verified via the GitHub API.

### In-round events pass (same day, also uncommitted)

Seven server-driven, telegraphed events (see [docs/EVENTS.md](docs/EVENTS.md)): Copy Frenzy (2x copy accrual), Lightning (targeted cell warn→drop), Wind Gust (world-space push + anti-cheat relax), Lava Surge (permanent outer-ring collapse at 55%), Sudden Death (same at 85%), Low Gravity surge, and a Coin Ring pickup (+15 coins for up to 3 players). Implementation: new `v4/server/RoundEvents.luau` (no threads; driven by the match loop), three new session methods (`WarnCellAt`, `CollapseOuterRing`, `RandomSolidPosition`) added to `ArenaTemplateService` delegating to new `FloorHazard` cells methods, `Events` tuning block in `MatchConfig`, `Coins.award` accepts the `CoinRing` kind, `MatchService` wires `Events.roundStart/roundEnd/step` and the frenzy multiplier + wind-aware travel refill, `Juice.client.luau` renders the banner and plays the mapped cue. A new Studio spec `tests/studio/specs/events.luau` (registered as `lune run tests/studio/run events`, 40 s compressed round, Solo) asserts the announcement pipeline and both permanent-collapse events; written but **never run**. Verification: Luau 0.751 parse-check of all 71 files clean; unit rules 13/13 pass; **no Studio/rojo run — behavior unverified**, including the targeted-lightning escape rule and wind force tuning. See docs/KNOWN_ISSUES.md for the full ledger.

### Event & coin-ring presentation polish (same branch, same pass, unverified)

On top of the startup fix: the event banner system now queues announcements so a Sudden Death beat can't be swallowed by simultaneous events, critical events hold 3.4 s (critical = LAVA/SUDDEN/LIGHTNING/WIND), a colored accent line pulses across the top edge, and each cue type has a distinct color. The coin ring is now visible from across the arena (beacon pillar + sparkles + pulsing gold). Juice/RoundEvents changed additively; parse-checked clean. **Still nothing ran in Studio.**

### Startup dead-stop fix (arena/22b5a1ca-copychaos, 2027-01-01)

Owner-reported show-stopper on merged `main`: PLAY dead, HUD rail missing, `MATCHACTION: nil` on the command bar. Root cause: `v4/server/Badges.luau` required `script.Parent.Parent.Shared.BadgeConfig`, which resolves to `ServerScriptService.Shared.BadgeConfig` (nonexistent). The throw happened while `MatchService` was being required at module scope, so `Match.start()` never executed and the three match remotes were never parented — every client script that waits on `MatchAction` (LobbyMenu rails, Match HUD, Juice, Feedback) stalled. Fix: correct path to ReplicatedStorage; `MatchService.start()` now parents `Results`, `MatchNotice` and `MatchAction` BEFORE any risky init so a later failure can never blank the HUD again; `QueueZone.create` waits at most 10 s for `LaunchCourt.Mat` and returns nil with a warning instead of hanging forever at 5+ minutes of WaitForChild; `Bootstrap` pcall-wraps every stage and prints a one-line boot summary; new `scripts/check-requires.py` fail the build on any literal require that does not resolve, wired into `scripts/check.*` and CI. Verification here: luau parse clean (71 files), require-graph lint 55/55 + negative control, unit rules untouched. **Not Studio-verified — rebuild the place and test on Windows.**

### Not done / needs the owner

- Upload `assets/audio/*.wav` to Creator Hub and fill in `SoundBank.luau` (docs/AUDIO_UPLOAD.md). Until then the build sounds exactly as it did before.
- Create the three badges and fill in `BadgeConfig.luau` (docs/BADGES.md).
- Enable API access for OrderedDataStore on the live place (leaderboard panel shows "unavailable" otherwise).
- Rebuild, then walk `docs/PLAYTEST.md` on Windows: open, 2-client Server & Clients, lobby CREDITS + TOP WINS buttons, GO!/OUT!/results feel, then a real private group playtest before any public flip.
- `assets/store/` holds owner-selected concept art: `copychaos-icon.png`, `copychaos-thumbnail.png`, `copychaos-keyart.png` (picked 2027-01-01). They are concepts, not final marketing assets; see `docs/LAUNCH.md`.

