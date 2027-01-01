# Windows mirror of scripts/check.sh — the local definition of done.
# Studio integration specs are skipped here on purpose (they need Roblox
# Studio); run them per docs/PLAYTEST.md before release.
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
$fail = $false
if (Get-Command python -ErrorAction SilentlyContinue) {
    Write-Host "== require-graph lint =="
    python scripts/check-requires.py .
    if ($LASTEXITCODE -ne 0) { $fail = $true }
} else {
    Write-Host "SKIP require-graph lint (python not on PATH - run 'python scripts/check-requires.py .')" -ForegroundColor Yellow
}

if (Get-Command lune -ErrorAction SilentlyContinue) {
    Write-Host "== lune run tests/unit/run =="
    lune run tests/unit/run
    if ($LASTEXITCODE -ne 0) { $fail = $true }
} else {
    Write-Host "SKIP lune unit rules (lune not installed - run 'rokit install')"
}

if (Get-Command rojo -ErrorAction SilentlyContinue) {
    Write-Host "== rojo build v4.project.json =="
    New-Item -ItemType Directory -Force build | Out-Null
    rojo build v4.project.json --output build/CopyTheMove_V4_check.rbxl
    if ($LASTEXITCODE -ne 0) { $fail = $true }
} else {
    Write-Host "SKIP rojo build (rojo not installed - run 'rokit install')"
}

if ($fail) { Write-Error "CHECK FAILED"; exit 1 }
Write-Host "CHECK PASSED (Studio specs not run here - see docs/PLAYTEST.md)"
