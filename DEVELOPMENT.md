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
