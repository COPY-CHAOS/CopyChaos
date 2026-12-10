# Development log

## Task 2 — Development Environment Setup

| Check | Result |
| --- | --- |
| Project access | Verified local file creation, read-back, and cleanup in `C:\Projects\Copy Chaos`. |
| Roblox Studio | Editor executable found and product metadata verified. |
| Developer tools | Git 2.54.0 and GitHub CLI 2.106.1 available. VS Code installed. |
| Rokit and Rojo | Rokit 1.2.0 and pinned Rojo 7.7.1 run from the Rokit tool directory. The directory is in the Windows user PATH. |
| Rojo Studio plugin | The official 7.7.1 plugin file is installed and its SHA-256 was verified against the downloaded asset. Loading it in the Studio UI has not been checked. |
| Git | Initialized locally with `main` as the initial branch. |
| Rojo build | `rojo build --output build/CopyChaos.rbxlx` succeeded. The place contains the expected shared, server, and client folders. |
| Rojo serve | `http://127.0.0.1:34872/api/rojo` returned HTTP 200 with `CopyChaos` and Rojo 7.7.1 in its metadata. The verification server was stopped afterward. |
| GitHub CLI | The configured account authenticated successfully against the GitHub API. |
| GitHub organization | GitHub returned HTTP 404 for `COPY_CHAOS`. The Free organization still needs to be created. The private `CopyChaos` repository, first push, and teammate access follow organization setup. |

Local `main` starts at commit `1691dd0` (`Set up Copy Chaos development environment`). It is ready to publish under the confirmed organization.

### Setup issue

The Rojo plugin install command could not find the Studio registry entry on this machine. The release file was installed using Rojo's documented manual method. A terminal launched before Rokit installation can still use its old PATH. The README records both recovery steps and the Studio live sync checklist.

## Task 3 — Build Basic Arena and Player Controls

Pending. Create a simple floating arena with separate spawn locations. Verify independent walking and jumping for two Studio clients before adding movement copying. Phase 1 will then add player selection, copy and disconnect controls, target switching, chain validation, and a colored line to each immediate target.

## Multiplayer verification

The two-player prototype and four-player chain checks have not been run. Rojo build and serve checks cover the project structure and local sync server. Studio playtests will verify gameplay behavior.
