"""Validate translated store listings: required keys and store length limits.

Usage: python3 tools/store_catalog/check_i18n.py [lang ...]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LIMITS = {"subtitle": 30, "keywords": 100, "short_description": 80, "description": 4000}
OPTIONAL = {"promotional_text": 170, "release_notes": 4000}  # checked when present


def load_known_locales(root: Path = ROOT) -> set[str]:
    data = json.loads((root / "store" / "metadata" / "store-locales.json").read_text(encoding="utf-8"))
    return set(data) - {"_note"}


def check(root: Path = ROOT, langs: set[str] | None = None) -> tuple[int, list[str]]:
    known = load_known_locales(root)
    bad: list[str] = []
    n = 0
    for p in sorted((root / "games").glob("*/docs/store/i18n/*.json")):
        lang = p.stem
        if langs and lang not in langs:
            continue
        rel = p.relative_to(root).as_posix()
        n += 1
        if lang not in known:  # i18n_store.py would pass over it without a word
            bad.append(f"{rel}: {lang} is not a language of store/metadata/store-locales.json")
        try:
            d = json.loads(p.read_text(encoding="utf-8"))
        except ValueError as e:
            bad.append(f"{rel}: invalid JSON {e}")
            continue
        if not isinstance(d, dict):
            bad.append(f"{rel}: invalid JSON object")
            continue
        for k, lim in LIMITS.items():
            v = d.get(k)
            if not v or not isinstance(v, str):
                bad.append(f"{rel}: missing {k}")
            elif len(v) > lim or (k == "keywords" and len(v.encode("utf-8")) > 100):
                bad.append(f"{rel}: {k} too long ({len(v)} chars / {len(v.encode('utf-8'))} bytes)")
        for k, lim in OPTIONAL.items():
            v = d.get(k)
            if v is not None and (not isinstance(v, str) or len(v) > lim):
                bad.append(f"{rel}: {k} invalid or too long")
    return n, bad


def main(argv: list[str], root: Path = ROOT) -> int:
    n, bad = check(root, set(argv))
    print(f"checked {n} files, {len(bad)} problems")
    for b in bad[:80]:
        print(b)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
