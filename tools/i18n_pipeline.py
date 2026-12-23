#!/usr/bin/env python3
"""Unified in-game i18n validator, CSV builder, and OpenType font-coverage auditor.

Replaces per-game copy-pasted tools/i18n_build.py scripts and catches missing
script glyphs (such as missing Greek or Cyrillic coverage) using pure-Python
OpenType/TrueType cmap table parsing (no external dependencies required).

Usage:
  python3 tools/i18n_pipeline.py --check <slug>
  python3 tools/i18n_pipeline.py --check-all
  python3 tools/i18n_pipeline.py --font-audit <slug>
  python3 tools/i18n_pipeline.py --build <slug>
"""
from __future__ import annotations

import argparse
import csv
import json
import re
import struct
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PLACEHOLDER = re.compile(r"%0?\d*[ds]")
CALL_RE = re.compile(r'I18n\.t\("((?:[^"\\]|\\.)*)"\)')

# Scripts that rely on bundled Latin/Greek/Cyrillic/Vietnamese fonts (vs OS system fallback)
BUNDLED_CHECK_SCRIPTS = {"LATIN", "GREEK", "CYRILLIC"}


def read_ttf_codepoints(font_path: Path) -> set[int]:
    """Pure-Python OpenType/TrueType cmap parser (formats 4 and 12).
    Returns the set of Unicode codepoints supported by the font file.
    """
    data = font_path.read_bytes()
    if len(data) < 12:
        return set()
    sfnt_ver, num_tables = struct.unpack(">IH", data[:6])
    if sfnt_ver not in (0x00010000, 0x4F54544F, 0x74727565):  # TrueType / OTTO / true
        return set()

    cmap_offset = None
    for i in range(num_tables):
        pos = 12 + i * 16
        if pos + 16 > len(data):
            break
        tag = data[pos : pos + 4]
        offset = struct.unpack(">I", data[pos + 8 : pos + 12])[0]
        if tag == b"cmap":
            cmap_offset = offset
            break
    if cmap_offset is None or cmap_offset + 4 > len(data):
        return set()

    _, num_subtables = struct.unpack(">HH", data[cmap_offset : cmap_offset + 4])
    codepoints: set[int] = set()
    for i in range(num_subtables):
        rec = cmap_offset + 4 + i * 8
        if rec + 8 > len(data):
            break
        platform_id, encoding_id, rel_offset = struct.unpack(">HHI", data[rec : rec + 8])
        if platform_id not in (0, 3):  # Unicode or Windows
            continue
        sub = cmap_offset + rel_offset
        if sub + 4 > len(data):
            continue
        fmt = struct.unpack(">H", data[sub : sub + 2])[0]
        if fmt == 4 and sub + 14 <= len(data):
            seg_count = struct.unpack(">H", data[sub + 6 : sub + 8])[0] // 2
            end_off = sub + 14
            start_off = end_off + 2 * seg_count + 2
            if start_off + 2 * seg_count > len(data):
                continue
            for s in range(seg_count):
                end_code = struct.unpack(">H", data[end_off + 2 * s : end_off + 2 * s + 2])[0]
                start_code = struct.unpack(">H", data[start_off + 2 * s : start_off + 2 * s + 2])[0]
                if end_code == 0xFFFF and start_code == 0xFFFF:
                    continue
                for cp in range(start_code, end_code + 1):
                    codepoints.add(cp)
        elif fmt == 12 and sub + 16 <= len(data):
            num_groups = struct.unpack(">I", data[sub + 12 : sub + 16])[0]
            grp_off = sub + 16
            for g in range(num_groups):
                pos = grp_off + g * 12
                if pos + 12 > len(data):
                    break
                start_code, end_code, _ = struct.unpack(">III", data[pos : pos + 12])
                for cp in range(start_code, min(end_code, 0x10FFFF) + 1):
                    codepoints.add(cp)
    return codepoints


def bundled_codepoints(game_dir: Path) -> set[int]:
    cps: set[int] = set()
    for candidate_dir in (game_dir / "fonts", game_dir / "assets" / "fonts", game_dir / "theme" / "fonts"):
        if not candidate_dir.exists():
            continue
        for f in list(candidate_dir.rglob("*.ttf")) + list(candidate_dir.rglob("*.otf")):
            try:
                cps |= read_ttf_codepoints(f)
            except OSError:
                continue
    return cps


def check_locale_table(lang: str, data: dict, source: dict) -> list[str]:
    out = []
    for key, english in source.items():
        value = data.get(key)
        if not isinstance(value, str) or not value.strip():
            out.append(f"{lang}: missing {key!r}")
            continue
        if PLACEHOLDER.findall(value) != PLACEHOLDER.findall(english):
            out.append(f"{lang}: placeholders differ in {key!r}")
        if value.count("\n") != english.count("\n"):
            out.append(f"{lang}: line breaks differ in {key!r}")
        if len(value) > max(3 * len(english), len(english) + 35):
            out.append(f"{lang}: excessive length for {key!r} ({len(value)} chars)")
        if "|" in value and "|" not in english:
            out.append(f"{lang}: context prefix leaked into {key!r}")
    extra = set(data) - set(source)
    if extra:
        out.append(f"{lang}: unknown keys {sorted(extra)[:5]}")
    return out


def scan_missing_keys(game_dir: Path, source: dict) -> list[str]:
    scripts_dir = game_dir / "scripts"
    if not scripts_dir.exists():
        return []
    missing = []
    for path in sorted(scripts_dir.rglob("*.gd")):
        text = path.read_text(encoding="utf-8", errors="ignore")
        for m in CALL_RE.finditer(text):
            key = m.group(1).replace('\\"', '"')
            if key not in source:
                missing.append(f"{path.relative_to(game_dir)}: missing en.json key {key!r}")
    return missing


def uses_system_font(game_dir: Path) -> bool:
    """Return True if project.godot sets theme/custom_font to a SystemFont resource."""
    proj = game_dir / "project.godot"
    if not proj.exists():
        return False
    text = proj.read_text(encoding="utf-8", errors="ignore")
    m = re.search(r'^theme/custom_font="res://([^"]+)"', text, re.M)
    if not m:
        return False
    res_path = game_dir / m.group(1)
    if not res_path.exists():
        return False
    header = res_path.read_text(encoding="utf-8", errors="ignore")[:200]
    return 'type="SystemFont"' in header


def audit_fonts(game_dir: Path) -> dict[str, list[str]]:
    """Check whether bundled TTF/OTF fonts cover Latin/Greek/Cyrillic glyphs used in i18n/ui."""
    ui_dir = game_dir / "i18n" / "ui"
    if not ui_dir.exists():
        return {}
    if uses_system_font(game_dir):
        return {}
    covered = bundled_codepoints(game_dir)
    if not covered:
        return {"_fonts": ["no bundled .ttf/.otf fonts found in fonts/"]}
    missing_by_lang: dict[str, list[str]] = {}
    for path in sorted(ui_dir.glob("*.json")):
        lang = path.stem
        try:
            table = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        missing_chars: set[str] = set()
        for val in table.values():
            if not isinstance(val, str):
                continue
            for ch in val:
                cp = ord(ch)
                if cp < 128 or ch.isspace() or cp in covered:
                    continue
                name = unicodedata.name(ch, "")
                if any(script in name for script in BUNDLED_CHECK_SCRIPTS):
                    missing_chars.add(ch)
        if missing_chars:
            missing_by_lang[lang] = sorted(missing_chars)[:20]
    return missing_by_lang


def check_game(game_dir: Path) -> tuple[int, list[str]]:
    ui_dir = game_dir / "i18n" / "ui"
    en_path = ui_dir / "en.json"
    if not en_path.exists():
        return 0, [f"{game_dir.name}: missing i18n/ui/en.json"]
    source = json.loads(en_path.read_text(encoding="utf-8"))
    errors = scan_missing_keys(game_dir, source)
    langs = sorted(p.stem for p in ui_dir.glob("*.json") if p.stem != "en")
    for lang in langs:
        try:
            data = json.loads((ui_dir / f"{lang}.json").read_text(encoding="utf-8"))
        except (OSError, ValueError) as exc:
            errors.append(f"{lang}: unreadable JSON ({exc})")
            continue
        errors.extend(check_locale_table(lang, data, source))
    return len(langs) + 1, errors


def build_game(game_dir: Path) -> tuple[int, list[str]]:
    count, errors = check_game(game_dir)
    if errors:
        return count, errors
    ui_dir = game_dir / "i18n" / "ui"
    source = json.loads((ui_dir / "en.json").read_text(encoding="utf-8"))
    langs = sorted(p.stem for p in ui_dir.glob("*.json") if p.stem != "en")
    tables = {lang: json.loads((ui_dir / f"{lang}.json").read_text(encoding="utf-8")) for lang in langs}
    cols = ["en"] + langs
    with (game_dir / "i18n" / "strings.csv").open("w", newline="", encoding="utf-8") as fh:
        writer = csv.writer(fh, lineterminator="\n")
        writer.writerow(["keys"] + cols)
        for key, english in source.items():
            writer.writerow([key, english] + [tables[lang][key] for lang in langs])

    paths = ", ".join(f'"res://i18n/strings.{c}.translation"' for c in cols)
    proj = game_dir / "project.godot"
    if proj.exists():
        text = proj.read_text(encoding="utf-8")
        line = f"locale/translations=PackedStringArray({paths})"
        if "locale/translations=" in text:
            text = re.sub(r"locale/translations=PackedStringArray\([^)]*\)", line, text)
        elif "[internationalization]" in text:
            text = text.replace("[internationalization]\n", f"[internationalization]\n\n{line}\n", 1)
        else:
            text = text.rstrip() + f"\n\n[internationalization]\n\n{line}\n"
        proj.write_text(text, encoding="utf-8")
    return len(cols), []


def localized_games(root: Path = ROOT) -> list[Path]:
    return sorted(
        p for p in (root / "games").iterdir()
        if p.is_dir() and (p / "i18n" / "ui" / "en.json").exists()
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", metavar="SLUG", help="validate i18n tables for one game")
    parser.add_argument("--check-all", action="store_true", help="validate all games with i18n/ui/en.json")
    parser.add_argument("--font-audit", metavar="SLUG", help="audit bundled font glyph coverage for one game (or 'all')")
    parser.add_argument("--build", metavar="SLUG", help="validate and build i18n/strings.csv + project.godot")
    args = parser.parse_args(argv)

    if args.font_audit:
        targets = localized_games(ROOT) if args.font_audit == "all" else [ROOT / "games" / args.font_audit]
        issues = 0
        for g in targets:
            if uses_system_font(g):
                print(f"{g.name}: uses SystemFont (bundled Latin/Greek/Cyrillic check skipped)")
                continue
            missing = audit_fonts(g)
            print(f"{g.name}: font-coverage issues in {len(missing)} locale(s)")
            for lang, chars in missing.items():
                print(f"  {lang}: missing {''.join(chars)}")
                issues += 1
        return 1 if issues else 0

    if args.build:
        g = ROOT / "games" / args.build
        count, errs = build_game(g)
        if errs:
            for e in errs[:50]:
                print("ERROR:", e)
            return 1
        print(f"built {g.name}/i18n/strings.csv ({count} locales)")
        return 0

    targets = localized_games(ROOT) if args.check_all else ([ROOT / "games" / args.check] if args.check else [])
    if not targets:
        parser.print_help()
        return 2
    total_errs = 0
    for g in targets:
        count, errs = check_game(g)
        print(f"{g.name}: {count} locales, {len(errs)} problem(s)")
        for e in errs[:20]:
            print("  ERROR:", e)
        total_errs += len(errs)
    return 1 if total_errs else 0


if __name__ == "__main__":
    raise SystemExit(main())
