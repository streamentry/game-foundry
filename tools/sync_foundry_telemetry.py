#!/usr/bin/env python3
"""Vendor shared/foundry-telemetry/telemetry*.gd into games/<slug>/scripts/telemetry/ (versioned copy).

Usage: python3 tools/sync_foundry_telemetry.py --acknowledge-privacy-gates <slug> [<slug> ...]
       python3 tools/sync_foundry_telemetry.py --check <slug> ...   (exit 1 if a copy drifted)

Vendoring is deliberately opt-in per game. Every Godot game in this repo declares "no data collected",
no internet permission and no network API in its store listing, privacy page and in-game footer. Copying
the kit into a game does not change that by itself (nothing runs until the game wires it and the player
opts in), but shipping it does, so the owner has to reconcile those declarations first. See
shared/foundry-telemetry/README.md. Each copy starts with a provenance line so drift is visible.
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
KIT = ROOT / "shared" / "foundry-telemetry"
VERSION = "foundry-telemetry v1 (2026-12-14)"
HEADER = f"## Vendored from shared/foundry-telemetry, {VERSION}. Edit there, then run tools/sync_foundry_telemetry.py.\n"
ACK = "--acknowledge-privacy-gates"


def kit_files() -> list[Path]:
    return sorted(p for p in KIT.glob("telemetry*.gd"))


def render(src: Path) -> str:
    lines = src.read_text().splitlines(keepends=True)
    # keep `extends` first so Godot parses the class header normally
    if lines and lines[0].startswith("extends"):
        return lines[0] + HEADER + "".join(lines[1:])
    return HEADER + "".join(lines)


def sync(slug: str, check: bool, root: Path = ROOT) -> int:
    game = root / "games" / slug
    if not (game / "project.godot").exists():
        print(f"skip {slug}: no project.godot (the Unity game has its own C# port)")
        return 1
    dest = game / "scripts" / "telemetry"
    drift = 0
    if not check:
        dest.mkdir(parents=True, exist_ok=True)
    for src in kit_files():
        want = render(src)
        out = dest / src.name
        if check:
            if not out.exists() or out.read_text() != want:
                print(f"DRIFT {slug}/{src.name}")
                drift += 1
        else:
            out.write_text(want)
    if not check:
        print(f"synced {slug}")
    return drift


def main(argv: list[str]) -> int:
    check = "--check" in argv
    slugs = [a for a in argv if not a.startswith("--")]
    if not slugs:
        print(__doc__)
        return 2
    if not check and ACK not in argv:
        print(f"refusing: pass {ACK} to confirm the store privacy declarations were reconciled first.")
        print(__doc__)
        return 2
    return 1 if sum(sync(s, check) for s in slugs) else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
