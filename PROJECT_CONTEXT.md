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

## V4 playable beta (current)

The owner approved competitive scoring, hazards, round variations and progression for V4 on 2026-12-23, which replaces the earlier prototype-only limits for this version. Out of scope: V5 environments, paid products, new maps.

`v4.project.json` is a self-contained project under `v4/`. It uses the hazard fixtures in `src/arena/templates/`.

| Module (`v4/server/`) | Responsibility |
| --- | --- |
| `MatchService` | Round lifecycle: Waiting, Countdown, Prepare, Active, Intermission. All state for a round is one `Round` record. Elimination, perch rule, movement plausibility, results, `MatchAction` requests. |
| `ArenaTemplateService` | Creates an arena session: splits the floor into cells, places the fixtures, restores Classic Arena afterwards. |
| `FloorHazard`, `FloorPlan` | Floor waves and ring collapse. `FloorPlan` is pure and unit tested: a dropped cell always keeps a safe neighbour. |
| `HazardControllers` | Corner tiles, moving platform (servo rail), rotor. |
| `Scoring` | Pure placement, score and reward rules. Unit tested. |
| `CopyService` | The only copying system: validation, copy graph, follower movement, beams, Copy Me. |
| `Placement` | Moves players between lobby, arena and the spectator overlook. |
| `Practice`, `PracticeArena` | The Noob, and the private guided practice platform. |
| `Coins` | Profiles: coins, XP, trails, emotes, daily gifts, tutorial completion. |
| `MatchQueue`, `QueueZone`, `LobbyService`, `Course`, `Worlds` | Queue and vote, launch pad, lobby, Cloud Run, generated maps. |

Client scripts only present state and send requests. `Match` owns the round HUD, `CopyController` and `CopyHud` the copy controls, `LobbyMenu` the lobby, `Feedback` sounds and banners.

### Design decisions

- **Last player standing wins.** Survivors at the time limit share first place. Players who go out in the same server step share a place.
- **The floor decides rounds.** The four corner tiles alone never reached players who stayed in the middle, so floor cells now drop everywhere and the arena shrinks to a core.
- **Perches are temporary.** Neon City decks and Sky Islands bridges would otherwise be permanent safe spots. Map geometry is unchanged.
- **No points for copying as such.** The old bonus paid for any time spent linked. Copy Challenge pays only for moving while linked to another player for at least 1.5 seconds, up to 40 points.
- **Cloud Run pays 100 coins once per UTC day, then 10.** It used to out-earn playing rounds.
- **Copied movement uses each follower's own body.** Nothing teleports to a target. A jump received in the air is dropped, never saved.

### Data rules

Every write is an `UpdateAsync` on the stored value, so a failed load can never overwrite a profile with defaults. Rewards carry a receipt and are retried every 30 seconds while the player stays, without paying twice. Unpublished Studio files use memory only, and published Studio sessions use a separate `_Studio` store. Never use the production store for test grants.

## 2027-01-01 — Local polish pass (working tree only)

An owner-requested pass added: original CC0 chiptune audio + `SoundBank`, a `Juice.client` screen-feel module, a lobby CREDITS screen, a `CopyChaos` variation (fast hazards + capped copy rewards), award-on-settle badges (`BadgeConfig`, no-op until ids are set), a top-wins OrderedDataStore leaderboard with a lobby panel, GitHub Actions CI plus `scripts/check.*`, and launch/audit docs under `docs/`. **None of this is committed or pushed; the GitHub repository is unchanged.** The `.reference/` upstream checkouts are excluded locally and are not part of the game. SoundBank falls back to engine files until Creator Hub uploads happen. See the DEVELOPMENT.md entry for exact verification status — Studio runtime behavior of the new modules is unverified. The committed `CopyTheMove_V4_Studio.rbxl` predates the pass; rebuild before any Studio session.

Same pass also added seven in-round events (`docs/EVENTS.md`): Copy Frenzy, Lightning, Wind Gust, Lava Surge, Sudden Death, Low Gravity, Coin Ring — server-driven, telegraphed, untested in Studio. Still all uncommitted working-tree files.
