# COPY CHAOS

COPY CHAOS is a Roblox multiplayer party game. Copy another player's movement from where you stand, then disconnect before they lead you off The arena.

## Local setup on Windows

1. Install and sign in to [Roblox Studio](https://create.roblox.com/docs/studio/setup). Install [Git](https://git-scm.com/install/windows) and [Rokit](https://github.com/rojo-rbx/rokit#installation).
2. Open PowerShell in the repository. Run the commands below. `rokit.toml` pins Rojo 7.7.1 so both developers use the same CLI.

   ```powershell
   rokit trust rojo-rbx/rojo
   rokit install
   rokit --version
   rojo --version
   rojo plugin install
   ```

3. If PowerShell cannot find the tools immediately after installing Rokit, reopen the terminal. If the terminal host is still using its old PATH, restart the host or run `$env:Path = "$env:USERPROFILE\.rokit\bin;$env:Path"` for that PowerShell session.
4. If the plugin command cannot find Studio, use Studio's **Plugins Folder** button and place `Rojo.rbxm` from the [Rojo 7.7.1 release](https://github.com/rojo-rbx/rojo/releases/tag/v7.7.1) in that folder. Use one copy of the plugin and restart Studio if it was open. See the [official plugin installation steps](https://rojo.space/docs/installation/#installing-the-plugin).

## Build and sync

Generate the local prototype place, then open `build/CopyChaos-prototype.rbxlx` in Studio. The build directory is ignored by Git.

```powershell
New-Item -ItemType Directory -Force build | Out-Null
rojo build --output build/CopyChaos-prototype.rbxlx
```

### Verify the Rojo plugin in Studio

1. Run `rojo serve` in the repository and leave it running. The project listens at `127.0.0.1:34872`.
2. In Roblox Studio, open a fresh Baseplate for this check. On the **Plugins** tab, open **Rojo**.
3. Connect to `127.0.0.1` on port `34872`. If Studio shows a preview, confirm it lists `CopyChaos` and apply the changes to the test place.
4. Verify a live update by making a temporary source change, then inspect the mapped instance in Studio. For example, run `print(game.ReplicatedStorage.CopyChaos.Shared.CopyConfig.Source)` from the Command Bar and check the **Output** panel. Restore the temporary change and confirm the restored source arrives too. On 2026-12-11, the plugin connected to `127.0.0.1:34872`; Studio showed `SelectionRange = 31` and then `SelectionRange = 30` after the source edit and reversion.
5. Disconnect Rojo and close the test place. Stop the terminal server with Ctrl+C when finished. [Rojo build and sync guide](https://rojo.space/docs/v7/getting-started/new-game/)

### Try the arena prototype

1. In Studio press **Ctrl+O** and open `build/CopyChaos-prototype.rbxlx` from the repository folder. Use this build for arena checks. The older `CopyChaos.rbxlx` was the setup scaffold.
2. In **Explorer**, expand **Workspace**, select **Arena**, and press **F** to frame the platform. Expand **Arena → SpawnPoints** to see `Spawn01` through `Spawn12`. The arena is present in Edit mode.
3. Use the test mode dropdown to select **Server & Clients**, set the player count to **2**, then click the blue Play button. The two avatars should stand on different central pads. The first two spawn pads are 16 studs apart.
4. In the client windows, check walking and jumping with default Roblox controls. Select the other player's username under **Nearby players**. The selected name and highlight should appear only in the selecting client. Press **Clear**, move beyond the 30-stud range, reset the selected player, or have them leave to check that the selection disappears. The owner verified WASD, Space, right-click camera orbit, and mouse-wheel zoom in both clients on 2026-12-11.
5. Use **Test → End Session** to return to Edit mode.

### Try movement copying (prototype)

1. Rebuild `build/CopyChaos-prototype.rbxlx` with `rojo build --output build/CopyChaos-prototype.rbxlx`, then open that generated place in Studio. Do not use a stale Studio tab or the older scaffold place.
2. Start **Test → Server and Clients** with two clients. Select the other nearby player and press **Copy Selected**. The HUD should show `Copying: <target>` and offer **Disconnect**.
3. Move, hold Left Shift to run, and jump on the independent player. The follower should copy direction, walk/run speed, and jumps while staying at its own position. Press **Disconnect** on the follower; its HUD should change immediately to `Not copying` and its controls should return. Re-select a different nearby player and use **Switch Target** to verify target switching.
4. Confirm the server creates a colored beam from the follower to its immediate target. Repeat later with four clients to check a three-edge chain and cycle rejection.

The Copy and Disconnect buttons were exercised in an earlier local two-client Studio session on 2026-12-11, before the latest jump-edge fix. A fresh build containing the primary jump fix opened in Studio, but its Server & Clients test started only a server window; Studio did not launch client windows. The final acknowledgement and cooldown edits were rebuilt afterward. Sustained movement, running, jumps, target switching, beam visibility, and the four-client chain remain unverified against the latest source. See [DEVELOPMENT.md](DEVELOPMENT.md) for the current evidence and remaining checks.

The arena and selection checks are verified. The movement-copying implementation has been merged into `main` at the owner's request before multiplayer testing; it remains unverified in a two-client Studio session. Manual multiplayer checks are deferred until after two further implementation tasks. See [DEVELOPMENT.md](DEVELOPMENT.md) for evidence and remaining checks. [Roblox Studio testing modes](https://create.roblox.com/docs/studio/testing-modes)

## Structure

| Disk path | Location in Studio | Responsibility |
| --- | --- | --- |
| `src/arena/Arena.model.json` | `Workspace > Arena` | Platform, edge markings, and 12 authored spawn pads available in Edit mode |
| `src/shared/` | `ReplicatedStorage > CopyChaos > Shared` | `CopyConfig` provides copy range, speeds, update rate and stale sample settings; `CopyProtocol` defines the remote payloads |
| `src/server/` | `ServerScriptService > CopyChaos` | `Bootstrap` starts `ArenaService` and `CopyService`. `CopyService` validates links, owns the graph, runs copied movement and creates connection beams |
| `src/client/` | `StarterPlayer > StarterPlayerScripts > CopyChaos` | `CopyController` owns nearby selection, local highlighting, input samples and movement suppression while following. `CopyHud` builds the roster and actions. |

`default.project.json` maps the arena and code folders into Studio. Other Workspace content and `StarterGui` remain Studio-owned. At runtime, `CopyService` creates remotes under `ReplicatedStorage > CopyChaos > Remotes`, and the client creates `PlayerGui > CopyChaosHUD`. Set the Roblox place capacity to 12 before sharing this arena as a playtest.

## Team workflow

The team repository is [COPY-CHAOS/CopyChaos](https://github.com/COPY-CHAOS/CopyChaos) on GitHub. It is private. Use short branches and pull requests for code changes. Each developer tests their branch in a local place. One developer syncs reviewed `main` into the shared private Studio place for Team Test. Manage place access under **Collaborate** in Studio and repository access through the organization. [GitHub repository access](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/managing-repository-settings/managing-teams-and-people-with-access-to-your-repository) · [Roblox collaboration](https://create.roblox.com/docs/projects/collaboration)

Use your GitHub `noreply` email for commits if you keep your personal email private. Set it in this repository with `git config --local user.email <your-GitHub-noreply-address>`. [GitHub commit email settings](https://docs.github.com/en/account-and-profile/concepts/email-addresses)

See [DEVELOPMENT.md](DEVELOPMENT.md) for verification results and current blockers. [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md) captures the game design, architecture, and roadmap for future development sessions.

For teammate setup, current branch state, and the next assignment, see [HANDOVER.md](HANDOVER.md) and [AGENTS.md](AGENTS.md).

## Copy the Move V4 (playable beta)

V4 is the current game. Build it, open it in Studio and press Play:

```powershell
rojo build v4.project.json --output CopyTheMove_V4_Studio.rbxl
```

Everything above this section describes the original prototype in `src/`, kept for older branches.

### How a round works

1. **Queue.** Tap PLAY or stand on the launch pad. Two players start a 30 second map vote (one is enough in Studio).
2. **Get ready.** Six seconds on your pad. Nobody can go out yet.
3. **Survive.** Orange floor is about to drop. From 40% of the round the outer rings turn red and never come back. Decks, bridges, crates and the moving platform are safe for 8 seconds only.
4. **Events.** Mid-round chaos, announced on screen: **Lightning** strikes the cells you're standing on (1.6 s warning), **Wind Gusts** shove everyone sideways, **Low Gravity** surges, **Copy Frenzy** pays double copy points, **Lava Surge** and **Sudden Death** collapse outer rings for good, and a **Coin Ring** spawns for fast hands (+15 coins each for the first 3). Full spec: [docs/EVENTS.md](docs/EVENTS.md).
5. **Copy.** Pick a player within 30 studs and tap Copy to mirror their steps, running and jumps from your own spot. Disconnect at any time.
6. **Finish.** The last player standing wins. If time runs out, everybody left shares first place. Players who are out can watch the survivors or return to the lobby.

### Scoring and rewards

| | Points | Coins |
| --- | --- | --- |
| Surviving | 1 per second | 10 for lasting at least 10 seconds |
| 1st / 2nd / 3rd | 60 / 30 / 15 | 25 / 12 / 6, in rounds of at least 20 seconds |
| Moving while copying a player (Copy Challenge only) | 1 per second, up to 40 | 1 per 4 points |

Three points make one XP. Placement pays only if somebody finished below you. Copying itself never earns anything.

Rounds rotate through Standard Survival, Copy Challenge (slower hazards), Standard Survival, Copy Chaos (faster hazards, copy points capped at 60) and Hazard Rush (faster hazards, 2 minutes). The vote screen shows which is next.

### Tests

```powershell
rokit install
lune run tests/unit/run
lune run tests/studio/run lifecycle copy chain solo arena neon sky shrink saving taps clicks speed events
lune run tests/studio/run phone bigphone tablet copylag chainlag lifecyclelag
lune run tests/studio/run fullround
```

The first is instant. The others open real Roblox Studio sessions with one, two or four clients, one after another: about 11, 7 and 5 minutes. Leave Studio closed while they run. The lag specs change your Studio network simulation settings and put them back at the end; if a run is interrupted, the next run restores them first. See [DEVELOPMENT.md](DEVELOPMENT.md#v4-playable-beta--2026-12-23) for results and [HANDOVER.md](HANDOVER.md) to continue development. The `events` spec was added on 2027-01-01 together with the in-round events system and has **not been run yet**.

Continuous integration lives in `.github/workflows/ci.yml`: the Linux runner does the unit rules and a place build, and it prints a notice that the Studio specs are skipped rather than claiming they pass. `scripts/check.ps1` / `scripts/check.sh` do the same locally. See [docs/CI.md](docs/CI.md). Design docs, the launch checklist, audio upload, badges and the events specification live in `docs/`: [EVENTS](docs/EVENTS.md) · [LAUNCH](docs/LAUNCH.md) · [PLAYTEST](docs/PLAYTEST.md) · [AUDIO_UPLOAD](docs/AUDIO_UPLOAD.md) · [BADGES](docs/BADGES.md) · [KNOWN_ISSUES](docs/KNOWN_ISSUES.md).
