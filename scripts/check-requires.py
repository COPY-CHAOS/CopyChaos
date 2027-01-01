#!/usr/bin/env python3
"""Static check: every literal `require(...)` in the Luau sources must resolve to a real file.

Roblox require failures are runtime-only errors, and a single bad relative path can take down a
whole service silently (the 2027-01-01 Badges require resolved to ServerScriptService.Shared,
which does not exist, and every client's HUD never appeared). This walks every relative and
ReplicatedStorage literal require and verifies the target exists in the tree.

Scope: v4/ — the shipping project. tests/ and src/ are excluded: test specs require synthetic
instances injected by the runner, and src/ is the legacy prototype.

Usage: python3 scripts/check-requires.py [root]   (exit 1 and print ERR lines on failure)
"""

import os
import re
import sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else "."
EXT_CANDIDATES = [".luau", ".client.luau", ".server.luau", ".model.json", ".rbxm", ".rbxl"]
require_re = re.compile(r"require\s*\(\s*([A-Za-z0-9_./-]+)")


def is_file(p: str) -> bool:
    return os.path.isfile(p)


def child_exists(dir_path: str, name: str) -> bool:
    candidate = os.path.join(dir_path, name)
    if os.path.isdir(candidate):
        return True
    if os.path.isfile(candidate):
        return True
    return any(os.path.isfile(candidate + ext) for ext in EXT_CANDIDATES)


def walk_into(anchor: str, tokens, base_for_errors: str):
    """Resolve `tokens` against the conceptual instance at `anchor` (a file path).

    Returns (ok: bool, error: str)."""
    cur = anchor
    for token in tokens:
        if token.upper() == "PARENT":
            cur = os.path.dirname(cur)
            continue
        if is_file(cur):
            cur = os.path.join(os.path.dirname(cur), token)
        else:
            cur = os.path.join(cur, token)
        if not child_exists(os.path.dirname(cur), os.path.basename(cur)) and not os.path.exists(cur):
            if not any(os.path.exists(cur + ext) for ext in EXT_CANDIDATES):
                return False, f"child '{token}' not found at {os.path.dirname(cur)}"
    return True, ""


ALIAS_PREFIXES = [
    # longest first
    ("ReplicatedStorage.CopyChaos.Shared", "v4/shared"),
    ("game.ReplicatedStorage.CopyChaos.Shared", "v4/shared"),
    ("root.Shared", "v4/shared"),
    ("ReplicatedStorage.CopyChaos", "v4"),
    ("root.CopyChaos", "v4"),
]


def main() -> int:
    errors, scanned, skipped = [], 0, 0
    v4_root = os.path.join(ROOT, "v4")
    for dirpath, _, files in os.walk(v4_root):
        for name in files:
            if not name.endswith(".luau"):
                continue
            path = os.path.join(dirpath, name)
            with open(path, encoding="utf-8") as handle:
                for line_number, raw in enumerate(handle, 1):
                    line = raw.split("--", 1)[0] if "://" not in raw.split("--")[0] else raw
                    for match in require_re.finditer(line):
                        target = match.group(1).rstrip(".")
                        # Skip non-literal / instance-accessor requires
                        if ":" in target or "/" not in "" and False:
                            continue
                        alias_used = None
                        for prefix, mapped in ALIAS_PREFIXES:
                            if target == prefix or target.startswith(prefix + "."):
                                rest = target[len(prefix):].lstrip(".")
                                alias_used = (prefix, mapped, rest)
                                break
                        if alias_used:
                            _, mapped, rest = alias_used
                            rest_tokens = [t for t in rest.split(".") if t]
                            anchor = os.path.join(ROOT, mapped)
                            # anchor is a directory; treat as such
                            for token in rest_tokens:
                                if not child_exists(anchor, token):
                                    errors.append(f"{path}:{line_number}: require({target}) → '{token}' not in {mapped}")
                                    anchor = None
                                    break
                                anchor = os.path.join(anchor, token)
                            scanned += 1
                            continue
                        if not target.startswith("script"):
                            skipped += 1
                            continue
                        tokens = [t for t in target.split(".")[1:] if t]
                        ok, msg = walk_into(path, tokens, dirpath)
                        scanned += 1
                        if not ok:
                            errors.append(f"{path}:{line_number}: require({target}) → {msg}")
    print(f"require-graph lint: checked {scanned} literal requires (skipped {skipped} dynamic/other)")
    for line in errors:
        print("ERR " + line)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
