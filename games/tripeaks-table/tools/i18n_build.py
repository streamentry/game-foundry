"""TriPeaks Table in-game text: check every language table and build Godot's string CSV.

Source: i18n/ui/en.json maps each key to its English text (a key is the English text,
except a few with a "context|" prefix, such as "mode|Draw", where English uses one word
for two meanings). Translations: i18n/ui/<godot-locale>.json with the same keys.
Output: i18n/strings.csv (Godot imports it into .translation files) and the translation
list in project.godot. Adapted from games/dominoes-table/tools/i18n_build.py.

Usage: python3 tools/i18n_build.py --check [locale ...]   validate only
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
SAME_OK = {"TriPeaks Table", "Menu", "Hint", "Status", "Key", "Sound", "Language"}
# Words that really are the same in that language (card names as in Pyramid Table).
SAME_IN = {
    "da": {"Support", "Vibration"}, "de": {"Support", "Vibration"}, "sv": {"Support", "Vibration"}, "fr": {"Vibration"},
    "fil": {"Pile card, %s", "clubs", "diamonds", "hearts", "spades", "ace", "jack", "queen", "king"},
    "id": {"jack", "queen", "king"}, "ms": {"jack"},
}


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
        if PLACEHOLDER.findall(value) != PLACEHOLDER.findall(english):  # same order: % formats by position
            out.append(f"{lang}: placeholders differ in {key!r}: {value!r}")
        if PLACEHOLDER.findall(value) != PLACEHOLDER.findall(english):
            out.append(f"{lang}: placeholder order changed in {key!r} (Godot fills them in order)")
        if value.count("\n") != english.count("\n"):
            out.append(f"{lang}: line breaks differ in {key!r}")
        if len(value) > max(3 * len(english), len(english) + 30):
            out.append(f"{lang}: too long for {key!r} ({len(value)} chars)")
        if "|" in value:
            out.append(f"{lang}: context prefix leaked into {key!r}")
        if value == english and key not in SAME_OK and key not in SAME_IN.get(lang, ()) and not key.startswith("%"):
            out.append(f"{lang}: still English: {key!r}")
    extra = set(data) - set(source)
    if extra:
        out.append(f"{lang}: unknown keys {sorted(extra)[:3]}")
    return out


def scan(source: dict) -> list[str]:
    """Every I18n.t("...") literal in scripts/ must be a key of en.json."""
    call = re.compile(r'I18n\.t\("((?:[^"\\]|\\.)*)"\)')
    missing = []
    for path in sorted((GAME / "scripts").rglob("*.gd")):
        for m in call.finditer(path.read_text(encoding="utf-8")):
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
    if not langs:
        langs = sorted(p.stem for p in UI.glob("*.json") if p.stem != "en")
    bad = scan(source) + [p for lang in langs for p in problems(lang, source)]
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
