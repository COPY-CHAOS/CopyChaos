# CI

`.github/workflows/ci.yml` is the pull-request gate.

**What it does (ubuntu-latest):** checks out, installs Rokit (pinned `rokit.toml`), runs `lune run tests/unit/run` (the 13 deterministic rules tests), builds `CopyTheMove_V4_CI.rbxl` with Rojo, and uploads it as a build artifact (never published).

**What it honestly does NOT do:** `tests/studio` — the full Studio integration suite — needs Roblox Studio, which does not exist on Linux CI runners. The workflow prints a notice and does not claim those specs pass. The `scripts/check.sh` / `scripts/check.ps1` scripts mirror the same gate locally with the same skip behavior.

**Local use (Windows):**

```powershell
rokit trust rojo-rbx/rojo
rokit trust lune-org/lune
rokit trust JohnnyMorganz/luau-lsp
rokit install
.\scripts\check.ps1
```

**Local use (macOS/Linux):** `scripts/check.sh`.

**Before release**, run the real Studio suite on Windows per [docs/PLAYTEST.md](PLAYTEST.md) and update `DEVELOPMENT.md` with the actual results. Never copy CI green into a release claim.

No secrets are used anywhere in the workflow. Publishing stays a manual owner decision.
