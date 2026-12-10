# COPY CHAOS

COPY CHAOS is a Roblox multiplayer party game. Copy another player's movement from where you stand, then disconnect before they lead you off the arena.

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

Generate a local place, then open `build/CopyChaos.rbxlx` in Studio. The build directory is ignored by Git.

```powershell
New-Item -ItemType Directory -Force build | Out-Null
rojo build --output build/CopyChaos.rbxlx
```

### Verify the Rojo plugin in Studio

1. Run `rojo serve` in the repository and leave it running. The project listens at `127.0.0.1:34872`.
2. In Roblox Studio, open a fresh Baseplate for this check. On the **Plugins** tab, open **Rojo**.
3. Connect to `127.0.0.1` on port `34872`. If Studio shows a preview, confirm it lists `CopyChaos` and apply the changes to the test place.
4. In **Explorer**, expand the three service paths in the table below. If the plugin reports Connected and `CopyConfig`, `Bootstrap`, and `CopyController` appear in the expected folders, live sync is verified.
5. Disconnect Rojo and close the test place. Stop the terminal server with Ctrl+C when finished. [Rojo build and sync guide](https://rojo.space/docs/v7/getting-started/new-game/)

### Try the arena prototype

1. Open the generated place. Use **Test → Server & Clients**, choose **2** clients, and start the session. Use the generated place for arena checks so the stock Studio Baseplate cannot catch falling players.
2. In the two client windows, check that the players spawn apart, then walk and jump with the default Roblox controls. The first two spawn pads are 16 studs apart.
3. Select the other player's username under **Nearby players**. The selected name and highlight should appear only in the selecting client. Press **Clear**, move beyond the 30-stud range, or reset the selected player to check that the selection disappears.

This slice covers the arena and target selection. Movement copying, Copy and Disconnect controls, and copy chains belong to the next slice. [Roblox Studio testing modes](https://create.roblox.com/docs/studio/testing-modes)

## Structure

| Disk path | Location in Studio | Responsibility |
| --- | --- | --- |
| `src/shared/` | `ReplicatedStorage > CopyChaos > Shared` | `CopyConfig` provides the target selection range |
| `src/server/` | `ServerScriptService > CopyChaos` | `Bootstrap` starts `ArenaService`, which builds the floor and assigns spawn pads |
| `src/client/` | `StarterPlayer > StarterPlayerScripts > CopyChaos` | `CopyController` finds eligible players and sets the highlight. `CopyHud` builds the roster and controls. |

`default.project.json` maps the three code folders into Studio. At runtime, the server creates `Workspace > Arena` and the client creates `PlayerGui > CopyChaosHUD`. Scene content in `Workspace` and `StarterGui` stays outside these Rojo mappings. Runtime events will belong under `ReplicatedStorage > CopyChaos > Remotes`. Set the Roblox place capacity to 12 before sharing this arena as a playtest.

## Team workflow

The team repository is [COPY-CHAOS/CopyChaos](https://github.com/COPY-CHAOS/CopyChaos) on GitHub. It is private. Use short branches and pull requests for code changes. Each developer tests their branch in a local place. One developer syncs reviewed `main` into the shared private Studio place for Team Test. Manage place access under **Collaborate** in Studio and repository access through the organization. [GitHub repository access](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/managing-repository-settings/managing-teams-and-people-with-access-to-your-repository) · [Roblox collaboration](https://create.roblox.com/docs/projects/collaboration)

Use your GitHub `noreply` email for commits if you keep your personal email private. Set it in this repository with `git config --local user.email <your-GitHub-noreply-address>`. [GitHub commit email settings](https://docs.github.com/en/account-and-profile/concepts/email-addresses)

See [DEVELOPMENT.md](DEVELOPMENT.md) for verification results and current blockers. [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md) captures the game design, architecture, and roadmap for future development sessions.
