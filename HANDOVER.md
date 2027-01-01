# Copy the Move handover

Updated 2027-01-01. Read this first, then the December entry.

- **GitHub is unchanged.** Everything from 2027-01-01 exists only as uncommitted working-tree files on this branch (top commit is still `198e709`). Do not assume any of it is on the remote.
- **Rebuild before any Studio session:** `rojo build v4.project.json --output CopyTheMove_V4_Studio.rbxl`. The committed `.rbxl` predates all of this work.
- New docs index in `docs/`: [EVENTS](docs/EVENTS.md), [KNOWN_ISSUES](docs/KNOWN_ISSUES.md), [AUDIO_UPLOAD](docs/AUDIO_UPLOAD.md), [BADGES](docs/BADGES.md), [CI](docs/CI.md), [LAUNCH](docs/LAUNCH.md), [PLAYTEST](docs/PLAYTEST.md). Start with KNOWN_ISSUES.
- In-round events shipped (Copy Frenzy, Lightning, Wind Gust, Lava Surge, Sudden Death, Low Gravity, Coin Ring) — **never run in Studio**. New unrun Studio spec: `lune run tests/studio/run events`. Unit rules: 13/13. Everything else from 2027-01-01 (audio, juice, credits, leaderboard, badges, CI) is likewise parse-checked and unverified at runtime.
- The 469-check Windows evidence at the bottom covers **only** the 2026-12-31 build. That is the last code anyone has seen run.

Updated 2026-12-23. Start here for V4. The original prototype handover is kept below.

## Current state

- PR 2 and PR 3 are merged, so `main` holds the V4 beta. Release readiness work is on `feature/v4-release-readiness`.
- Playable file: `CopyTheMove_V4_Studio.rbxl`, built from `v4.project.json`.
- What works and what was tested: [DEVELOPMENT.md](DEVELOPMENT.md#release-readiness--2026-12-31). Rules and module map: [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md#v4-playable-beta-current).
- `AGENTS.md` still describes the prototype-only scope. The owner approved the V4 scope on 2026-12-23; its security, Luau, git and testing rules still apply.

## Open and play

1. Open `CopyTheMove_V4_Studio.rbxl` in Roblox Studio and press **Play**. Choose PRACTICE for the guided introduction, or SKIP and then PLAY for a solo round with the Noob.
2. For a real round, open the **Test** tab, choose **Server & Clients** with 2 or more players, start it, and tap PLAY in each client window.
3. **End test** (Studio only) finishes a round early.

## Continue development

1. `rokit install` in the repository folder installs the pinned Rojo, Lune and luau-lsp.
2. Edit files under `v4/`. Rebuild with `rojo build v4.project.json --output CopyTheMove_V4_Studio.rbxl`, or run `rojo serve v4.project.json` and connect the Rojo plugin.
3. Run the tests listed in the README before pushing. `tests/studio/specs/` holds one file per scenario. Timers are shortened only in the opened test copy.
4. `lune run tests/studio/run lookarena` (or `lookneon`, `looksky`) holds a map on screen for about a minute so you can look at it.

## Private test: the last step before a public beta

Publishing is the owner's decision and needs their Roblox account.

1. Open `CopyTheMove_V4_Studio.rbxl` in Studio and choose **File > Publish to Roblox As**. Create a new experience and keep it **private**.
2. In Creator Hub, set the place's maximum players to **12** and enable phone and tablet.
3. Give your testers access, then join from the Roblox app, not from Studio. Studio uses a separate save store.
4. **Saving:** earn coins, collect the daily gift, buy and wear a trail, leave, wait half a minute and rejoin. Everything should still be there, and the welcome panel should not return.
5. **Phone:** play a whole round. Try RUN, Copy, Disconnect while holding the stick, and spectating.
6. **Group:** play five or more rounds with 4 to 8 people. Note who goes out before 30 seconds, whether rounds reach the shrinking stage, and what people misunderstand.
7. Tune `v4/shared/MatchConfig.luau`: `Floor.ShareStart` and `ShareEnd` for difficulty, `ShrinkFrom` for length, `WarningStart` and `WarningEnd` for fairness.

---

# COPY CHAOS teammate handover

Updated 2026-12-11. This document distinguishes source implementation from behavior verified in Roblox Studio. Read `AGENTS.md` for working rules, `README.md` for the overview, and `DEVELOPMENT.md` for verification evidence.

## Branches and commits

- Stable arena/selection checkpoint: `c6e1286` (`Merge verified arena and selection prototype`).
- Movement implementation: `f471f73`; handover documentation: `411ac61`.
- At the owner's explicit request, the movement branch was merged into local `main` at `1d035e5` before multiplayer verification. Manual multiplayer testing is deferred until after two further implementation tasks.
- GitHub `origin/main` was verified at `2badb8d`; the repository is private. Current movement behavior on `main` remains unverified in a two-client Studio session. The original development branch is preserved at `origin/codex/movement-copying` (`411ac61`).
- For new work, create a feature branch from the updated `main`. Push only the named feature branch. Do not push local backup branches or refs containing private email metadata.

## Implemented functionality

- Floating arena and 12 distinct spawn pads are authored/mapped in Edit mode.
- Nearby player selection, selecting-client-only highlight, target HUD, and selection clearing are implemented. The owner confirmed the arena/spawns and manually verified WASD, Space, camera orbit, and zoom in Studio.
- The movement branch implements server-validated copy/disconnect/switch state; direction and walk/run sample handling; follower control suppression; immediate local Disconnect response; follower count; colored beams to immediate targets; chain source resolution; stale movement stop; and death/reset/exit cleanup.
- Movement is applied using `Humanoid:Move()` at the follower's own position; no target position is copied.

## Jump timing fix

The original code held a new jump ID while a follower was airborne. The client also kept retransmitting the cumulative ID, so it could trigger much later when the follower landed.

The fix keeps a monotonic counter but sends a distinct jump event ID only for the configured three samples. The server rejects reordered sequence values and event IDs outside the short sequence-gap window, applies a server cooldown, and consumes a new event on first observation even if the follower is airborne. That airborne event is discarded, so it cannot fire on a later landing. A separate acknowledgement watermark fix prevents an old Copy acknowledgement from undoing a pending Disconnect.

## Verification status and limitations

| Area | Status |
| --- | --- |
| Arena, separate spawns, selection/HUD | Owner-confirmed in Studio on the stable prototype. |
| Basic controls | Owner manually passed WASD, Space, right-click camera orbit, and mouse-wheel zoom in both clients. |
| Rojo build | `rojo build --output build/CopyChaos-prototype.rbxlx` passed on the implementation. |
| Static/review checks | `git diff --check` passed; independent code review examined jump handling, request validation, and Disconnect state races. No Luau CLI/analyzer or test runner was available. |
| Copy and Disconnect buttons | Exercised in an earlier two-client Studio session before the latest jump fix. Do not treat it as proof of the final movement implementation. |
| Current movement behavior | Direction/run/jump mirroring, follower position, target switching, beam visibility, follower count, and Disconnect during motion remain unverified in a two-client session. |
| Jump edge cases | Normal/moving/repeated jump, follower already airborne, switch/disconnect during a jump, delayed/dropped packets, and stale/duplicate protection remain unverified in Studio. |
| Copy graph/lifecycle | Chains, cycle rejection, death/reset/player-removal cleanup, and ownership restoration are implemented but need runtime verification. |
| Studio limitation on prior machine | A fresh Server & Clients attempt opened the server but did not create client windows. It is unknown whether that was machine resource contention or a Studio issue. The teammate should retry on the clean machine and report actual results. |
| Known Studio warning | An existing asset warning was observed for `rbxassetid://203785492` (asset type does not match request). No CopyService-specific runtime error was observed in the visible Output panel. |
| Counter hardening | The server accepts a forward `jumpId` even when `jumpEventId` is zero. A modified client could advance its counter far ahead and suppress later legitimate mirrored jumps. The normal client increments by one; harden the server counter progression in a focused review before broader adversarial testing. |

The existing movement implementation was merged to local `main` by explicit owner direction before multiplayer checks. Do not treat that exception as approval to merge future feature branches. The next two implementation tasks should proceed without manual multiplayer testing; record the remaining Studio checks accurately and do not claim they passed.

## Fresh Windows setup

Install Roblox Studio from the [official Studio setup page](https://create.roblox.com/docs/studio/setup) and Git from [git-scm.com](https://git-scm.com/download/win). In PowerShell, install Rokit using its [official Windows installer](https://github.com/rojo-rbx/rokit#installation):

```powershell
Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression
```

Close and reopen PowerShell so PATH changes are loaded. Then clone the private repository (the teammate needs organization/repository access):

```powershell
git clone https://github.com/COPY-CHAOS/CopyChaos.git
Set-Location CopyChaos
git fetch origin
git switch main
git pull --ff-only origin main
git switch --create feature/copy-chains
```

If cloning prompts for credentials, authenticate with GitHub's supported browser flow or Git Credential Manager. Never paste credentials into project files or command history. If the branch does not yet exist on origin, clone `main` and wait for the branch push before switching.

## Install pinned Rojo and its Studio plugin

`rokit.toml` pins Rojo 7.7.1. From the repository directory:

```powershell
rokit trust rojo-rbx/rojo
rokit install
rokit --version
rojo --version
rojo plugin install
```

Rojo needs both the CLI and the Studio plugin. These commands follow the [official Rojo installation guide](https://rojo.space/docs/v7/getting-started/installation/). If `rojo plugin install` cannot find Studio, use Studio's **Plugins Folder** button and install the Rojo 7 plugin from the [official 7.7.1 release](https://github.com/rojo-rbx/rojo/releases/tag/v7.7.1).

## Build and open the prototype

Run from the repository root:

```powershell
New-Item -ItemType Directory -Force build | Out-Null
rojo build --output build/CopyChaos-prototype.rbxlx
Invoke-Item .\build\CopyChaos-prototype.rbxlx
```

The `build/` folder is generated and ignored. Rebuild it from source after Studio saves or any source change. To live-sync source instead, run `rojo serve` in one PowerShell window, then connect the Studio Rojo plugin to `127.0.0.1:34872`.

For runtime verification, use **Test → Server & Clients** with two clients. Follow the full check list in `DEVELOPMENT.md`. Do not claim movement copying passed unless the clients actually ran the scenarios.

## Next implementation assignment: copy chains and lifecycle handling

The code already contains chain resolution and lifecycle cleanup; the next assignment is to verify, correct, and harden those paths rather than replace the architecture:

1. With four clients, verify A follows B, B follows C, and each follower copies the independent source's direction/run/jump while retaining its own position.
2. Attempt a cycle and confirm the server rejects it without disturbing valid links. Confirm each colored line goes to the immediate target.
3. Test switching and Disconnect at each chain position. An intermediate player disconnecting should stop following while downstream players continue following that player's own independent input.
4. Reset/kill/leave every chain position. Check follower counts, beams, input reset, network ownership restoration, and stale movement stop.
5. Add small reproducible regression coverage for any failure found. Update all three technical docs with exact test evidence.
6. Keep new feature work on its own branch. Do not merge it without explicit owner direction and the agreed review/testing gates. Movement copying on `main` still needs two-client checks; chain behavior needs a four-client check after the planned implementation tasks.
