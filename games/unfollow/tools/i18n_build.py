"""UNFOLLOW in-game text: validate per-language UI translations and build Godot's CSV.

Source strings: i18n/ui/en.json (key = English text). Translations: i18n/ui/<lang>.json,
same keys. Output: i18n/strings.csv (imported by Godot into .translation files) and the
translation list in project.godot.
Usage: python3 tools/i18n_build.py --check [lang ...]   validate only
       python3 tools/i18n_build.py                      validate all, then build
"""
from __future__ import annotations

import csv
import json
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
UI = GAME / "i18n" / "ui"
# Store-listing language key -> Godot locale.
GODOT_LOCALE = {"es-ES": "es", "es-419": "es_MX", "pt-PT": "pt", "pt-BR": "pt_BR", "fr-CA": "fr_CA",
                "zh-Hans": "zh_Hans", "zh-Hant": "zh_Hant", "no": "nb"}
PLACEHOLDER = re.compile(r"%0?\d*[ds]")


def locale(lang: str) -> str:
    return GODOT_LOCALE.get(lang, lang.replace("-", "_"))


def problems(lang: str, source: dict) -> list[str]:
    path = UI / f"{lang}.json"
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as err:
        return [f"{lang}: cannot read ({err})"]
    out = []
    for key in source:
        value = data.get(key)
        if not isinstance(value, str) or not value.strip():
            out.append(f"{lang}: missing {key!r}")
            continue
        if PLACEHOLDER.findall(value) != PLACEHOLDER.findall(key):
            out.append(f"{lang}: placeholders differ in {key!r}: {value!r}")
        if value.count("\n") != key.count("\n"):
            out.append(f"{lang}: line breaks differ in {key!r}")
        if len(value) > max(3 * len(key), len(key) + 30):
            out.append(f"{lang}: too long for {key!r} ({len(value)} chars)")
    extra = set(data) - set(source)
    if extra:
        out.append(f"{lang}: unknown keys {sorted(extra)[:3]}")
    return out


def main(argv: list[str]) -> int:
    source = json.loads((UI / "en.json").read_text(encoding="utf-8"))
    check_only = bool(argv) and argv[0] == "--check"
    langs = argv[1:] if check_only else []
    if not langs:
        langs = sorted(p.stem for p in UI.glob("*.json") if p.stem != "en")
    bad = [p for lang in langs for p in problems(lang, source)]
    print(f"checked {len(langs)} languages, {len(bad)} problems")
    for b in bad[:60]:
        print(b)
    if bad or check_only:
        return 1 if bad else 0
    tables = {lang: json.loads((UI / f"{lang}.json").read_text(encoding="utf-8")) for lang in langs}
    cols = ["en"] + langs
    with open(GAME / "i18n" / "strings.csv", "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh, lineterminator="\n")
        w.writerow(["keys"] + [locale(c) for c in cols])
        for key in source:
            w.writerow([key, key] + [tables[lang][key] for lang in langs])
    paths = ", ".join(f'"res://i18n/strings.{locale(c)}.translation"' for c in cols)
    proj = GAME / "project.godot"
    text = proj.read_text()
    line = f"locale/translations=PackedStringArray({paths})"
    if "[internationalization]" in text:
        text = re.sub(r"locale/translations=PackedStringArray\([^)]*\)", line, text)
    else:
        text = text.rstrip() + f"\n\n[internationalization]\n\n{line}\n"
    proj.write_text(text)
    print(f"built i18n/strings.csv with {len(cols)} locales")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
