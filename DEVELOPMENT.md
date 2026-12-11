# Development log

## Task 2 — Development Environment Setup

| Check | Result |
| --- | --- |
| Project access | Verified local file creation, read-back, and cleanup in `C:\Projects\Copy Chaos`. |
| Roblox Studio | Editor executable found and product metadata verified. |
| Developer tools | Git 2.54.0 and GitHub CLI 2.106.1 available. VS Code installed. |
| Rokit and Rojo | Rokit 1.2.0 and pinned Rojo 7.7.1 run from the Rokit tool directory. The directory is in the Windows user PATH. |
| Rojo Studio plugin | The official 7.7.1 plugin connected to the running `CopyChaos` server at `127.0.0.1:34872`. A temporary `CopyConfig` change to `SelectionRange = 31`, followed by its reversion to `30`, appeared in Studio Output. Live file updates and reversion were verified. |
| Git | `main` tracks `origin/main`. The repository uses the authenticated GitHub account's `noreply` commit email. The first two commits were recreated with both file trees and commit messages verified byte for byte. The original history is backed up locally and was excluded from the push. |
| Rojo build | `rojo build --output build/CopyChaos.rbxlx` succeeded. The place contains the expected shared, server, and client folders. |
| Rojo serve | `http://127.0.0.1:34872/api/rojo` returned HTTP 200 with `CopyChaos` and Rojo 7.7.1 in its metadata. A persistent shell session responded after the launcher command returned. |
| GitHub CLI | The configured account authenticated successfully against the GitHub API. |
| GitHub organization | The initial push to private [COPY-CHAOS/CopyChaos](https://github.com/COPY-CHAOS/CopyChaos) is verified at `911bb54`. Local and GitHub `main` matched and the working tree was clean after the push. The owner reported the teammate invitation is already sent. |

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

The owner confirmed both clients passed WASD movement, Spacebar jumping, right-click camera orbit, and mouse-wheel zoom. Selection is client-local and clears on explicit Clear, range loss, reset, and target exit. Rojo live updates and reversion passed. Touch layout remains unchecked. Copying, switching, disconnect, chains, and colored follower lines have not been implemented. The four-client chain check follows successful two-player copying tests.
