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
3. Connect on port `34872`. If Studio shows a preview, confirm it lists `CopyChaos` and apply the changes to the test place.
4. In **Explorer**, expand the three service paths in the table below. If the plugin shows a connection and the three folders appear, live sync is verified.
5. Disconnect Rojo and close the test place. Stop the terminal server with Ctrl+C when finished. [Rojo build and sync guide](https://rojo.space/docs/v7/getting-started/new-game/)

## Structure

| Disk path | Location in Studio | Responsibility |
| --- | --- | --- |
| `src/shared/` | `ReplicatedStorage > CopyChaos > Shared` | Shared configuration and message types |
| `src/server/` | `ServerScriptService > CopyChaos` | Arena setup, player lifecycle, copy rules, and follower movement |
| `src/client/` | `StarterPlayer > StarterPlayerScripts > CopyChaos` | Player input, selection, HUD, and connection visuals |

`default.project.json` maps the three code folders into Studio. Studio scene content in `Workspace` and `StarterGui` stays outside these Rojo mappings. Runtime events will belong under `ReplicatedStorage > CopyChaos > Remotes`. The tracked `.gitkeep` files hold the empty folders until they receive Luau files.

## Team workflow

Host the repository in the team's GitHub organization as a private repository. Use short branches and pull requests for code changes. Each developer tests their branch in a local place. One developer syncs reviewed `main` into the shared private Studio place for Team Test. Manage place access under **Collaborate** in Studio and repository access through the organization. [GitHub repository access](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/managing-repository-settings/managing-teams-and-people-with-access-to-your-repository) · [Roblox collaboration](https://create.roblox.com/docs/projects/collaboration)

See [DEVELOPMENT.md](DEVELOPMENT.md) for verification results and current blockers. [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md) captures the game design, architecture, and roadmap for future development sessions.
