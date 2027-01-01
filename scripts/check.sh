#!/usr/bin/env sh
# Local "definition of done" for COPY CHAOS. Same spirit as .github/workflows/ci.yml:
# deterministic unit rules + a place build. Studio integration specs are skipped
# here on purpose (they need Roblox Studio, Windows/macOS only) — see docs/PLAYTEST.md.
set -e
cd "$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)"

fail=0
echo "== require-graph lint =="
python3 scripts/check-requires.py . || fail=1

if command -v lune >/dev/null 2>&1; then
  echo "== lune run tests/unit/run =="
  lune run tests/unit/run || fail=1
else
  echo "SKIP lune unit rules (lune not installed — run 'rokit install')"
fi

if command -v rojo >/dev/null 2>&1; then
  echo "== rojo build v4.project.json =="
  mkdir -p build
  rojo build v4.project.json --output build/CopyTheMove_V4_check.rbxl || fail=1
else
  echo "SKIP rojo build (rojo not installed — run 'rokit install')"
fi

if [ "$fail" -ne 0 ]; then
  echo "CHECK FAILED" >&2
  exit 1
fi
echo "CHECK PASSED (Studio specs not run here — see docs/PLAYTEST.md)"
