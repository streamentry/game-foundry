"""Killer Sudoku Table in-game text: check every language table and build Godot's string CSV.

Source: i18n/ui/en.json maps each key to its English text (a key is the English text).
Translations: i18n/ui/<godot-locale>.json with the same keys, one file per shipped language.
Output: i18n/strings.csv (Godot imports it into .translation files) and the translation
list in project.godot. A language in scripts/i18n.gd's LANGS without a file yet is reported
as INFO and is not shipped. Adapted from games/hearts-table/tools/i18n_build.py.

Usage: python3 tools/i18n_build.py --check [locale ...]   validate only
       python3 tools/i18n_build.py --scan                 literal keys missing from en.json
       python3 tools/i18n_build.py                        validate all, then build
"""
from __future__ import annotations

import csv
import json
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
UI = GAME / "i18n" / "ui"
PLACEHOLDER = re.compile(r"%0?\d*[ds]")
# Words that may stay the same as English in a translation (names, symbols, loanwords).
SAME_OK = {"Killer Sudoku Table", "Cages", "Cage %s.", "Status", "Vibration", "Menu", "Notes", "OK"}
# Literal string arguments of the translation calls in scripts/ (I18n.t, the _t helper of
# daily.gd and milestones.gd). A runtime key (COACH, DIFFS, badge names) is listed in en.json by hand.
CALL = re.compile(r'(?<![A-Za-z0-9_])(?:I18n\.t|_t)\("((?:[^"\\]|\\.)*)"\)')


def shipped_locales() -> list[str]:
    """Every locale code in scripts/i18n.gd's LANGS roster, in roster order."""
    text = (GAME / "scripts" / "i18n.gd").read_text(encoding="utf-8")
    block = text[text.index("const LANGS"):text.index("]\n", text.index("const LANGS")) + 2]
    return re.findall(r'\["([A-Za-z_]+)", "', block)


def problems(lang: str, source: dict) -> list[str]:
    path = UI / f"{lang}.json"
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as err:
        return [f"{lang}: cannot read ({err})"]
    out = []
    for key, english in source.items():
        value = data.get(key)
        if not isinstance(value, str) or not value.strip():
            out.append(f"{lang}: missing {key!r}")
            continue
        # Same placeholders in the same order: Godot and % formats fill them by position.
        if PLACEHOLDER.findall(value) != PLACEHOLDER.findall(english):
            out.append(f"{lang}: placeholders differ or change order in {key!r}: {value!r}")
        if value.count("\n") != english.count("\n"):
            out.append(f"{lang}: line breaks differ in {key!r}")
        if len(value) > max(3 * len(english), len(english) + 30):
            out.append(f"{lang}: too long for {key!r} ({len(value)} chars)")
        if "|" in value:
            out.append(f"{lang}: context prefix leaked into {key!r}")
        if value == english and key not in SAME_OK and not key.startswith("%"):
            out.append(f"{lang}: still English: {key!r}")
    extra = set(data) - set(source)
    if extra:
        out.append(f"{lang}: unknown keys {sorted(extra)[:3]}")
    return out


def scan(source: dict) -> list[str]:
    """Every literal key passed to a translation call in scripts/ must be a key of en.json."""
    missing = []
    for path in sorted((GAME / "scripts").rglob("*.gd")):
        for m in CALL.finditer(path.read_text(encoding="utf-8")):
            key = m.group(1).replace('\\"', '"')
            if key not in source:
                missing.append(f"{path.relative_to(GAME)}: no en.json key for {key!r}")
    return missing


def main(argv: list[str]) -> int:
    source = json.loads((UI / "en.json").read_text(encoding="utf-8"))
    if argv[:1] == ["--scan"]:
        missing = scan(source)
        print(f"scanned scripts: {len(missing)} literal keys missing from en.json")
        for m in missing:
            print(m)
        return 1 if missing else 0
    check_only = bool(argv) and argv[0] == "--check"
    langs = argv[1:] if check_only else []
    roster = shipped_locales()
    if not langs:
        langs = [code for code in roster if code != "en" and (UI / f"{code}.json").exists()]
    for code in roster:
        if code != "en" and not (UI / f"{code}.json").exists():
            print(f"INFO: {code} has no table yet (not shipped, not offered)")
    unknown = [p.stem for p in UI.glob("*.json") if p.stem != "en" and p.stem not in roster]
    bad = [f"{u}: not in the LANGS roster of scripts/i18n.gd" for u in unknown]
    bad += scan(source) + [p for lang in langs for p in problems(lang, source)]
    print(f"checked {len(langs)} languages, {len(bad)} problems")
    for b in bad[:80]:
        print(b)
    if bad or check_only:
        return 1 if bad else 0
    tables = {lang: json.loads((UI / f"{lang}.json").read_text(encoding="utf-8")) for lang in langs}
    cols = ["en"] + langs
    with open(GAME / "i18n" / "strings.csv", "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh, lineterminator="\n")
        w.writerow(["keys"] + cols)
        for key, english in source.items():
            w.writerow([key, english] + [tables[lang][key] for lang in langs])
    paths = ", ".join(f'"res://i18n/strings.{c}.translation"' for c in cols)
    proj = GAME / "project.godot"
    text = proj.read_text(encoding="utf-8")
    line = f"locale/translations=PackedStringArray({paths})"
    if "locale/translations=" in text:
        text = re.sub(r"locale/translations=PackedStringArray\([^)]*\)", line, text)
    elif "[internationalization]" in text:
        text = text.replace("[internationalization]\n", f"[internationalization]\n\n{line}\n", 1)
    else:
        text = text.rstrip() + f"\n\n[internationalization]\n\n{line}\n"
    proj.write_text(text, encoding="utf-8")
    print(f"built i18n/strings.csv with {len(cols)} locales and {len(source)} strings")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
