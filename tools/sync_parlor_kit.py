#!/usr/bin/env python3
"""Vendor shared/parlor-kit/*.gd into games/<slug>/scripts/kit/ (versioned copy).

Usage: python3 tools/sync_parlor_kit.py <slug> [slug ...]
       python3 tools/sync_parlor_kit.py --check <slug> ...   (exit 1 if a copy drifted)
Each copy starts with a provenance line so drift is visible in review.
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sync_foundry_telemetry  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
KIT = ROOT / "shared" / "parlor-kit"
VERSION = "parlor-kit v1 (2026-12-01)"
HEADER = f"## Vendored from shared/parlor-kit — {VERSION}. Edit there, then run tools/sync_parlor_kit.py.\n"


def render(src: Path) -> str:
    text = src.read_text()
    lines = text.splitlines(keepends=True)
    # keep `extends` first so Godot parses the class header normally
    if lines and lines[0].startswith("extends"):
        return lines[0] + HEADER + "".join(lines[1:])
    return HEADER + text


def main(argv: list[str]) -> int:
    check = "--check" in argv
    slugs = [a for a in argv if not a.startswith("--")]
    if not slugs:
        print(__doc__)
        return 2
    drift = 0
    for slug in slugs:
        dest = ROOT / "games" / slug / "scripts" / "kit"
        if not (ROOT / "games" / slug / "project.godot").exists():
            print(f"skip {slug}: no project.godot")
            drift += 1
            continue
        dest.mkdir(parents=True, exist_ok=True)
        for src in sorted(KIT.glob("*.gd")):
            want = render(src)
            out = dest / src.name
            if check:
                if not out.exists() or out.read_text() != want:
                    print(f"DRIFT {slug}/{src.name}")
                    drift += 1
            else:
                out.write_text(want)
        if not check:
            # Every game ships factory telemetry (AGENTS.md): a new game gets it with its kit.
            sync_foundry_telemetry.wire(slug)
            print(f"synced {slug} (kit and telemetry)")
    return 1 if (check and drift) else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
