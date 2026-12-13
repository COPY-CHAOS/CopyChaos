# COPY CHAOS project context

This file records the approved game design and engineering decisions for future contributors and AI sessions. Use [README.md](README.md) for setup and [DEVELOPMENT.md](DEVELOPMENT.md) for the latest progress and verification evidence. Confirm current repository and Studio state before acting on an older status entry.

## Game concept

COPY CHAOS is an original Roblox multiplayer survival party game for a two-person team. The initial match design is 8–12 players, a floating arena, and 2–3 minute rounds. The central rule is simple: pick a nearby player and your avatar copies their moves from wherever you are standing. Copying can earn points, but a leader can bait followers into falling while staying safe themselves. A fast, visible Disconnect action makes that risk a player decision.

Tagline: **Copy your friends. Betray your followers. Survive the chaos.**

- A player can copy one target and have multiple followers. A target may themselves be following someone. Each follower sees a colored line to their immediate target and a HUD with Copy, Disconnect, current target, and follower count.
- Copying follows world direction, walk or run, and jump. Each avatar keeps its own position, physics, and animations. Equivalent movement on flat ground can have different results at edges or obstacles.
- Design idea awaiting a decision: explore a rope-like spacing rule where following movement responds to changes in the distance between the two players. Review this idea after the direction-copy prototype is tested.
- Later rounds run lobby → intermission → arena countdown → play → results → lobby. Eliminated players spectate. Time expiry or one remaining survivor ends the round.
- Later scoring rewards moving while copying, uninterrupted copying streaks, strategic betrayals, and survival. Use capped multipliers and repeat-pair rewards to limit farming. Switching or disconnecting resets the streak. Tune scoring only after the movement loop is fun.

## Phase 1 architecture

| Area | Approved approach |
| --- | --- |
| Targeting and HUD | The client highlights an eligible nearby player. The server validates the sender, character state, same-arena participation, range, and copy graph before accepting a link. Recheck range on a new link or switch. A rejected switch keeps the existing link. |
| Movement input | An independent player's client samples horizontal world direction, walk or run mode, and a numbered jump. The initial tuning targets are 20 updates per second and a 30-stud connection range. `CopyConfig` now keeps walk/run speed, range, update rate, stale timeout, and copy cooldown configurable. |
| Transport | Use an `UnreliableRemoteEvent` for replaceable movement samples and a reliable `RemoteEvent` for copy, switch, disconnect, and confirmed link changes. Drop out-of-order or expired samples, validate inputs and rates, and repeat jump IDs briefly so packet loss and duplicates do not create extra jumps. |
| Chains and physics | The server owns the copy graph and rejects self links and cycles. Resolve each chain to its independent leader in the same server simulation step. Give the server network ownership of followers while copying. Use `Humanoid:Move()` and a grounded jump check so each follower responds from its own location. Turn off avatar-to-avatar collisions for the prototype arena. |
| Disconnect and cleanup | Keep the button visible and give disconnect priority over link and switch cooldowns. Clear copied movement and restore automatic ownership when the server processes it. If an intermediate follower disconnects, their own followers can keep copying them. A death or exit clears links directly targeting that player. Reset old input and jump state on switches and respawns. |

Test responsiveness and animations with two Studio clients before relying on chains. Check disconnect while moving or airborne, stale inputs, switches, reordered or missing jump samples, and ownership handoffs. Use Studio Network Simulator to measure behavior under latency and packet loss. Default independent player physics is suitable for the prototype. Competitive scoring will need server-side movement validation. See the [Roblox Humanoid API](https://create.roblox.com/docs/reference/engine/classes/Humanoid), [network ownership](https://create.roblox.com/docs/physics/network-ownership), and [Studio testing modes](https://create.roblox.com/docs/studio/testing-modes).

## Project and collaboration boundaries

| Repository path | Roblox Studio location |
| --- | --- |
| `src/shared/` | `ReplicatedStorage > CopyChaos > Shared` |
| `src/server/` | `ServerScriptService > CopyChaos` |
| `src/client/` | `StarterPlayer > StarterPlayerScripts > CopyChaos` |

- `default.project.json` declares the Rojo mappings. The authored arena lives in `src/arena/Arena.model.json` and maps to `Workspace > Arena`. Other Workspace content and `StarterGui` remain Studio-owned. Future runtime events belong under `ReplicatedStorage > CopyChaos > Remotes`.
- Git is the source for scripts and docs. Use the team's private GitHub organization repository, short branches, and pull requests. Test branch changes in local places and sync reviewed `main` into the shared private Studio place for Team Test.
- Use Roblox Studio, Luau, and free dependencies. Jev/Typesafe is waived for Copy Chaos by the owner unless mandatory workspace policy requires it. Preserve planned scope and report only checks that ran. Never put credentials in repository files.

## Development roadmap

1. **Phase 1, prototype.** Set up the toolchain. Build the floating arena and basic controls with separate spawn positions. Then add nearby selection, copying, jumping, disconnecting, switching, visuals, and safe chains. Verify the two-player loop before the four-player chain check.
2. **Phase 2, survival.** Add falling and elimination, betrayal attribution, simple hazards, and spectators.
3. **Phase 3, complete match flow.** Add lobby, intermission, countdown, timed rounds, multipliers, scores, results, and return to lobby.
4. **Phase 4, polish.** Improve UI, touch controls, feedback, audio, performance, and multiplayer coverage.
5. **Phase 5, progression after core gameplay is proven.** Add persistent stats, cosmetic inventory, leaderboards, and achievements.
6. **Phase 6, release.** Add fair cosmetic monetization, analytics, store art, release checks, and publishing.

## Verified local baseline and pending work

- Workspace writes were verified. Roblox Studio's editor is installed. Rokit 1.2.0 and pinned Rojo 7.7.1 run, and the Rokit directory is in Windows user PATH. The official Rojo Studio plugin file was installed and checked against the release download.
- The prototype builds to `build/CopyChaos-prototype.rbxlx`. Open this file in Studio. The older `build/CopyChaos.rbxlx` was the setup scaffold. The local Rojo endpoint returned HTTP 200 and identified `CopyChaos` and Rojo 7.7.1.
- Historical setup note: local and remote `main` matched at the first verified push, `911bb54`; the stable arena/selection checkpoint was `c6e1286`. At the owner's explicit request, movement-copying implementation commit `f471f73` and handover docs commit `411ac61` were merged into local `main` by merge commit `1d035e5`, before multiplayer verification. The private repository is [COPY-CHAOS/CopyChaos](https://github.com/COPY-CHAOS/CopyChaos). Repository-local Git configuration uses a GitHub `noreply` address. The owner has already invited the teammate.
- Studio loaded the official Rojo 7.7.1 plugin and connected to the persistent server at `127.0.0.1:34872`. Live sync was verified by observing a temporary `CopyConfig.SelectionRange` change from `30` to `31` in Studio Output and then observing the restored `30` value.
- **Task 3 — Build Basic Arena and Player Controls** has the floating platform, 12 reserved spawn pads, a 30-stud nearby-player roster, a selected-player highlight, and a basic HUD. The owner personally confirmed the arena and distinct spawns in Studio. A two-client Studio check confirmed mutual target selection, correct HUD names, client-only highlights, and selection cleanup on range loss, reset, clear, and exit. The owner manually passed WASD movement, Spacebar jumping, right-click camera orbit, and mouse-wheel zoom in both clients. Touch layout remains untested.
- Current `main` contains the movement-copying branch through merge commit `1d035e5`; the documentation follow-up is `2badb8d`. GitHub confirmed `origin/main` equals local `main`, and the repository visibility is private. Movement-copy behavior has not passed multiplayer Studio verification; manual tests are deferred until after two further implementation tasks.
- **Task 4 — Movement-copying implementation** is on `codex/movement-copying`, based on `c6e1286`. The server validates links, rejects cycles, copies server-received world direction and walk/run mode without teleporting, handles stale input, and clears links on character lifecycle changes. The client suppresses movement while following and restores controls immediately on Disconnect. The HUD supports copy/switch/disconnect and follower counts; a colored beam links each follower to its direct target. Jump review found that an airborne follower could retain a jump ID and execute it much later because the client retransmitted that ID indefinitely. The fix separates the monotonic jump counter from a three-sample jump event, consumes the edge at first observation even if airborne, rejects stale event sequence gaps, and enforces a 0.2-second server cooldown. A disconnect acknowledgement watermark race was also fixed. The final source builds with Rojo and passed independent code review. A prior fresh Studio launch opened the server but did not launch client windows. All jump and movement-copy scenarios remain unverified in multiplayer.

## V4 world and progression

The separate `v4.project.json` entry point keeps the V3 place snapshot and all matchmaking, movement, shop and course code together under `v4/`. Edit this source when working on V4. Existing V3 meshes and the additional icons are listed in `v4/harbor-credits.json` and `v4/credits.json`. No downloaded scripts are required.

Worlds builds the marina and the two arena templates on startup. MatchService uses MatchQueue and ArenaTemplateService for all three maps. Sky Islands applies character-local lift and removes it on cleanup. Movement input and the copy graph still use the original controllers. The server awards points for active time and extra points for moving as a follower. Top scores share first place. A minimum of three points earns ten coins, plus 25 for first, and every three points earns one XP. A level spans 500 XP.

Coins serializes wallet, inventory and reward writes through UpdateAsync. Claims use the server UTC day, proceed in order even after missed days and cycle after day seven. Wave and Cheer are in Guide, Aurora is in Shop. Studio on an unpublished file uses session memory. Published Studio tests use a separate datastore suffix. Never use a production datastore for test grants.

## V4 hazard and spectator integration status

The active V4 arena session reuses the hazard fixtures authored in `src/arena/templates/ChaosRing.model.json` and `FracturedSky.model.json`. `ArenaTemplateService` populates the empty `Hazards` folders generated for Neon City and Sky Islands and attaches fixtures to Classic Arena. At round start it replaces each active solid floor collider with same-material segmented floor cells, leaves four corner cells and a 3×3 moving-platform gap unsupported, and places the existing moving platform, disappearing tiles and rotor against the actual map floor. The source Classic Arena floor is restored at session cleanup; cloned maps and their segment cells are destroyed. Falling checks use a threshold relative to the active arena floor. Eliminated players remain detached from Copy, excluded from scores/rewards and can cycle through survivors using spectator controls. Existing V4 CopyService chain resolution and cycle rejection are preserved. The updated Studio build loaded Classic Arena and Neon City in solo sessions; Classic showed the rotor, one corner notch, the HUD and Noob Copy/Copy Me responses. Hazard timing, falling/elimination, spectator behavior, Sky Islands and all multiplayer behaviors still need verification. The prior continuous-floor defect led to the segmented floor change, and the updated code has not yet been tested in a two-client or four-client session. See `DEVELOPMENT.md` for exact evidence and limitations.
