#!/usr/bin/env python3
"""Builds i18n/strings.csv, the Godot translation source, from i18n/src/*.json.

i18n/src/en.json is the master list: {key: key} for every player-visible English string,
where the key is the English source text (format tokens %d, %s and %% kept verbatim).
i18n/src/<code>.json holds one language: {key: translation}. Languages become CSV columns in
the order of LANGS (scripts/i18n.gd). A key with no translation leaves its cell empty, and
Godot then shows the English text.

  python3 tools/build_strings.py          write i18n/strings.csv and count missing keys per language
  python3 tools/build_strings.py --check  exit 1 on a key missing from en, a language key not in en,
                                          a missing or empty translation, a placeholder mismatch,
                                          a language code missing from LANGS, or a stale CSV
"""
import csv
import io
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "i18n" / "src"
OUT = ROOT / "i18n" / "strings.csv"
I18N_GD = ROOT / "scripts" / "i18n.gd"

TOKEN = re.compile(r"%[ds%]")


def load_langs() -> list:
    """The roster, read from scripts/i18n.gd so the two can never disagree."""
    text = I18N_GD.read_text(encoding="utf-8")
    match = re.search(r"const LANGS := \[(.*?)\]", text, re.S)
    if not match:
        sys.exit("error: no LANGS roster in scripts/i18n.gd")
    return re.findall(r'"([^"]+)"', match.group(1))


def load_table(path: Path) -> dict:
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict) or not all(isinstance(k, str) and isinstance(v, str) for k, v in data.items()):
        sys.exit(f"error: {path.name} must be a JSON object of string to string")
    return data


def tokens(text: str) -> list:
    """The format tokens of a string, in order. A lone % that is not a token is an error."""
    found = TOKEN.findall(text)
    if "%" in TOKEN.sub("", text):
        return ["<bad %>"]
    return found


def render(keys: list, en: dict, langs: list, tables: dict) -> str:
    buf = io.StringIO()
    writer = csv.writer(buf, lineterminator="\n")
    writer.writerow(["keys", "en"] + langs)
    for key in keys:
        cells = [tables[c].get(key, "") for c in langs]
        writer.writerow([key, en[key]] + [cell if cell else "" for cell in cells])
    return buf.getvalue()


def main(argv: list) -> int:
    check = "--check" in argv
    roster = load_langs()
    en = load_table(SRC / "en.json")
    errors = []
    for key, value in en.items():
        if key != value:
            errors.append(f"en.json: value differs from key: {key!r}")
    keys = list(en)
    if any("<bad %>" in tokens(k) for k in keys):
        errors.append("en.json: a key has a lone % that is not a format token")

    codes = sorted(p.stem for p in SRC.glob("*.json") if p.stem != "en")
    for code in codes:
        if code not in roster:
            errors.append(f"i18n/src/{code}.json: {code!r} is not in LANGS (scripts/i18n.gd)")
    langs = [c for c in roster if c != "en" and (SRC / f"{c}.json").exists()]
    tables = {c: load_table(SRC / f"{c}.json") for c in langs}

    for code in langs:
        table = tables[code]
        for key in table:
            if key not in en:
                errors.append(f"{code}: key not in en.json: {key!r}")
        missing = [k for k in keys if not table.get(k)]
        if check:
            for key in missing:
                errors.append(f"{code}: missing translation: {key!r}")
        elif missing:
            print(f"{code}: {len(missing)} missing, English shown for them")
        for key in keys:
            if table.get(key) and tokens(table[key]) != tokens(key):
                errors.append(f"{code}: placeholder mismatch in {key!r}: {tokens(table[key])} != {tokens(key)}")

    text = render(keys, en, langs, tables)
    if check:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            errors.append("i18n/strings.csv is stale: run python3 tools/build_strings.py")
        for err in errors:
            print("error: " + err)
        print(f"build_strings --check: {len(keys)} keys, {len(langs) + 1} languages, {len(errors)} errors")
        return 1 if errors else 0

    if errors:
        for err in errors:
            print("error: " + err)
        return 1
    OUT.write_text(text, encoding="utf-8")
    print(f"wrote {OUT.relative_to(ROOT)}: {len(keys)} keys, columns en{''.join(',' + c for c in langs)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
