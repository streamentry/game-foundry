#!/usr/bin/env python3
"""Wire factory telemetry into Godot games: vendor the kit, register the autoload, open the Android
INTERNET permission, ship the build-time config file in native exports, and merge the player-facing
strings into the game's string table.

Usage: python3 tools/sync_foundry_telemetry.py <slug> [<slug> ...]
       python3 tools/sync_foundry_telemetry.py --all
       python3 tools/sync_foundry_telemetry.py --apple <slug> ...   (also use only Apple's encryption on iPhone)
       python3 tools/sync_foundry_telemetry.py --check <slug> ... | --check --all   (exit 1 on drift)

Every game includes telemetry (AGENTS.md, owner decision 2026-12-19): on by default in builds that
carry config, with a "Share anonymous usage statistics" switch in its settings. Without config
(res://telemetry.cfg, written at release build time by tools/telemetry_config.py and never committed)
the kit is silent and stores nothing. The switch appears by itself after the parlor-kit
"High contrast" toggle; a game without those toggles calls Telemetry.switch_after() or
Telemetry.switch_in() (see shared/foundry-telemetry/README.md). tools/tests/test_telemetry_wiring.py
fails when any game lacks the wiring or the switch.
"""
from __future__ import annotations

import csv
import io
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
KIT = ROOT / "shared" / "foundry-telemetry"
STRINGS = KIT / "i18n" / "strings.json"
VERSION = "foundry-telemetry v2 (2026-12-19)"
HEADER = f"## Vendored from shared/foundry-telemetry, {VERSION}. Edit there, then run tools/sync_foundry_telemetry.py.\n"
AUTOLOAD_NAME = "FoundryTelemetry"
AUTOLOAD_LINE = f'{AUTOLOAD_NAME}="*res://scripts/telemetry/telemetry.gd"'
CONFIG_FILE = "telemetry.cfg"
NATIVE_PLATFORMS = ("iOS", "Android")

SWITCH_LABEL = "Share anonymous usage statistics"
SWITCH_DESCRIPTION = ("Sends anonymous counts of app opens and play time to our own server. "
                      "Turn it off to stop sending and delete them from this device.")
FOOTER = "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."
FOOTER_PROGRESS = ("No timer, no account, no ads. Your progress stays on this device. "
                   "Sends anonymous usage statistics (you can switch this off).")
## In-game lines that stopped being true when telemetry was turned on, and their replacements.
LEGACY_LINES = {
    "No ads, no account, no tracking. Plays offline.": FOOTER,
    "No timer, no account, no ads or tracking. Your progress stays on this device.": FOOTER_PROGRESS,
}
REQUIRED_KEYS = (SWITCH_LABEL, SWITCH_DESCRIPTION)


def kit_files() -> list[Path]:
    return sorted(p for p in KIT.glob("telemetry*.gd"))


def render(src: Path) -> str:
    lines = src.read_text().splitlines(keepends=True)
    # keep `extends` first so Godot parses the class header normally
    if lines and lines[0].startswith("extends"):
        return lines[0] + HEADER + "".join(lines[1:])
    return HEADER + "".join(lines)


def translations() -> dict[str, dict[str, str]]:
    return json.loads(STRINGS.read_text(encoding="utf-8"))["strings"]


def text_for(locale: str, key: str, table: dict[str, dict[str, str]]) -> str:
    """The translation of `key` for a Godot locale code, falling back to the base language, then English."""
    for code in (locale, locale.split("_")[0]):
        if key in table.get(code, {}):
            return table[code][key]
    return table["en"].get(key, key)


# ---- project.godot and export presets ---------------------------------------------------------

def with_autoload(text: str) -> str:
    if AUTOLOAD_LINE in text:
        return text
    text = re.sub(rf"^{AUTOLOAD_NAME}=.*\n", "", text, flags=re.M)
    m = re.search(r"^\[autoload\][ \t]*\n\n?", text, re.M)
    if m:
        return text[:m.end()] + AUTOLOAD_LINE + "\n" + text[m.end():]
    block = f"[autoload]\n\n{AUTOLOAD_LINE}\n\n"
    # Godot writes sections in alphabetical order: [autoload] follows [application].
    app = re.search(r"^\[application\][ \t]*$", text, re.M)
    nxt = re.search(r"^\[[^\]]+\][ \t]*$", text[app.end():], re.M) if app else None
    if app and nxt:
        at = app.end() + nxt.start()
        return text[:at] + block + text[at:]
    return text.rstrip("\n") + "\n\n" + block.rstrip("\n") + "\n"


def preset_sections(text: str) -> list[tuple[int, int, str]]:
    """(start, end, platform) of every [preset.N] block including its [preset.N.options]."""
    heads = [m for m in re.finditer(r"^\[preset\.(\d+)\]\s*$", text, re.M)]
    out = []
    for i, m in enumerate(heads):
        end = heads[i + 1].start() if i + 1 < len(heads) else len(text)
        plat = re.search(r'^platform="([^"]*)"', text[m.start():end], re.M)
        out.append((m.start(), end, plat.group(1) if plat else ""))
    return out


def with_native_config(text: str) -> str:
    parts, last = [], 0
    for start, end, plat in preset_sections(text):
        parts.append(text[last:start])
        block = text[start:end]
        if plat in NATIVE_PLATFORMS:
            def add_filter(m: re.Match) -> str:
                items = [x.strip() for x in m.group(1).split(",") if x.strip()]
                if CONFIG_FILE not in items:
                    items.append(CONFIG_FILE)
                return f'include_filter="{", ".join(items)}"'
            block = re.sub(r'^include_filter="([^"]*)"', add_filter, block, count=1, flags=re.M)
        if plat == "Android":
            block = re.sub(r"^permissions/internet=false\s*$", "permissions/internet=true", block, flags=re.M)
            if "permissions/internet=true" not in block:
                block = block.rstrip("\n") + "\npermissions/internet=true\n" + ("\n" if block.endswith("\n\n") else "")
        parts.append(block)
        last = end
    parts.append(text[last:])
    return "".join(parts)


def preset_problems(text: str) -> list[str]:
    out = []
    for start, end, plat in preset_sections(text):
        block = text[start:end]
        flt = re.search(r'^include_filter="([^"]*)"', block, re.M)
        has_cfg = bool(flt) and CONFIG_FILE in [x.strip() for x in flt.group(1).split(",")]
        if plat in NATIVE_PLATFORMS and not has_cfg:
            out.append(f"{plat} preset does not ship {CONFIG_FILE} (include_filter)")
        if plat not in NATIVE_PLATFORMS and has_cfg:
            out.append(f"{plat or 'unknown'} preset ships {CONFIG_FILE}; only native store builds may")
        if plat == "Android" and "permissions/internet=true" not in block:
            out.append("Android preset lacks permissions/internet=true")
    return out


# ---- string tables ----------------------------------------------------------------------------

def merged_table(data: dict[str, str], locale: str, table: dict, english: bool) -> dict[str, str]:
    out: dict[str, str] = {}
    for key, value in data.items():
        new_key = LEGACY_LINES.get(key)
        if new_key:
            out[new_key] = new_key if english else text_for(locale, new_key, table)
        else:
            out[key] = value
    for key in REQUIRED_KEYS:
        if key not in out:
            out[key] = key if english else text_for(locale, key, table)
    return out


def json_sources(game: Path) -> list[Path]:
    for sub in ("ui", "src"):
        d = game / "i18n" / sub
        if (d / "en.json").exists():
            files = sorted(d.glob("*.json"))
            pending = game / "i18n" / "pending"
            return files + (sorted(pending.glob("*.json")) if pending.is_dir() else [])
    return []


def build_tool(game: Path) -> list[str] | None:
    for name in ("i18n_build.py", "build_strings.py"):
        if (game / "tools" / name).exists():
            return [sys.executable, f"tools/{name}"]
    return None


def merge_strings(game: Path, table: dict) -> bool:
    """Adds the switch strings and replaces retired lines in the game's string table. True if changed."""
    changed = False
    sources = json_sources(game)
    if sources:
        for path in sources:
            data = json.loads(path.read_text(encoding="utf-8"))
            locale = path.stem
            new = merged_table(data, locale, table, english=(locale == "en"))
            if new != data:
                raw = path.read_text(encoding="utf-8")
                body = json.dumps(new, ensure_ascii=False, indent=_indent(raw))
                path.write_text(body + ("\n" if raw.endswith("\n") else ""), encoding="utf-8")
                changed = True
        tool = build_tool(game)
        stale = (game / "i18n" / "strings.csv").exists() and SWITCH_LABEL not in (game / "i18n" / "strings.csv").read_text(encoding="utf-8")
        if (changed or stale) and tool:
            subprocess.run(tool, cwd=game, check=True, stdout=subprocess.DEVNULL)
        return changed
    csv_path = game / "i18n" / "strings.csv"
    if not csv_path.exists():
        return False
    rows = list(csv.reader(io.StringIO(csv_path.read_text(encoding="utf-8"))))
    header, body = rows[0], rows[1:]
    locales = header[1:]
    out = []
    for row in body:
        new_key = LEGACY_LINES.get(row[0]) if row else None
        if new_key:
            row = [new_key] + [new_key if loc == "en" else text_for(loc, new_key, table) for loc in locales]
        out.append(row)
    keys = {r[0] for r in out if r}
    for key in REQUIRED_KEYS:
        if key not in keys:
            out.append([key] + [key if loc == "en" else text_for(loc, key, table) for loc in locales])
    if out != body:
        buf = io.StringIO()
        writer = csv.writer(buf, lineterminator="\n")
        writer.writerow(header)
        writer.writerows(out)
        csv_path.write_text(buf.getvalue(), encoding="utf-8")
        changed = True
    return changed


def _indent(raw: str) -> int:
    m = re.search(r"\n( +)\"", raw)
    return len(m.group(1)) if m else 2


def string_problems(game: Path) -> list[str]:
    out = []
    sources = json_sources(game)
    if sources:
        for path in sources:
            data = json.loads(path.read_text(encoding="utf-8"))
            for key in REQUIRED_KEYS:
                if not str(data.get(key, "")).strip():
                    out.append(f"{path.relative_to(game)} lacks {key[:40]!r}")
            for old in LEGACY_LINES:
                if old in data:
                    out.append(f"{path.relative_to(game)} still has the retired line {old[:40]!r}")
    csv_path = game / "i18n" / "strings.csv"
    if csv_path.exists():
        text = csv_path.read_text(encoding="utf-8")
        for key in REQUIRED_KEYS:
            if key not in text:
                out.append(f"i18n/strings.csv lacks {key[:40]!r}")
        for old in LEGACY_LINES:
            if old in text:
                out.append(f"i18n/strings.csv still has the retired line {old[:40]!r}")
    return out


# ---- per game ---------------------------------------------------------------------------------

# ---- Apple's own encryption on iPhone (opt in per game with --apple) ------------------------------

APPLE_ADDON = "addons/foundry_apple_net"
APPLE_AUTOLOAD = 'FoundryAppleNet="*res://addons/foundry_apple_net/apple_net.gd"'


def _files(folder: Path) -> dict[str, bytes]:
    return {p.relative_to(folder).as_posix(): p.read_bytes() for p in folder.rglob("*")
            if p.is_file() and p.suffix not in (".uid", ".import") and p.name != ".DS_Store"}


def wire_apple(slug: str, root: Path = ROOT) -> None:
    """Copy the add-on and register its autoload directly after FoundryTelemetry, which it takes over from."""
    game = root / "games" / slug
    dest = game / APPLE_ADDON
    uids = {p.name: p.read_bytes() for p in dest.glob("*.uid")} if dest.exists() else {}
    shutil.rmtree(dest, ignore_errors=True)
    shutil.copytree(root / "shared/foundry-telemetry/apple/addon", dest, ignore=shutil.ignore_patterns("*.uid", "*.import", ".DS_Store"))
    for name, data in uids.items():
        (dest / name).write_bytes(data)
    project = game / "project.godot"
    text = "".join(line for line in project.read_text().splitlines(keepends=True) if not line.startswith("FoundryAppleNet="))
    project.write_text(text.replace(AUTOLOAD_LINE + "\n", f"{AUTOLOAD_LINE}\n{APPLE_AUTOLOAD}\n", 1))


def apple_problems(slug: str, root: Path = ROOT) -> list[str]:
    game = root / "games" / slug
    text = (game / "project.godot").read_text()
    if not (game / APPLE_ADDON).exists() and "FoundryAppleNet=" not in text:
        return []
    want, have = _files(root / "shared/foundry-telemetry/apple/addon"), _files(game / APPLE_ADDON) if (game / APPLE_ADDON).exists() else {}
    out = [f"{APPLE_ADDON}/{k} differs from shared/foundry-telemetry/apple/addon" for k in sorted(want.keys() | have.keys()) if want.get(k) != have.get(k)]
    if f"{AUTOLOAD_LINE}\n{APPLE_AUTOLOAD}\n" not in text:
        out.append("FoundryAppleNet must be the autoload directly after FoundryTelemetry")
    return out


def is_godot_game(game: Path) -> bool:
    return (game / "project.godot").exists()


def wire(slug: str, root: Path = ROOT, table: dict | None = None) -> list[str]:
    """Wires one game. Returns what changed."""
    game = root / "games" / slug
    if not is_godot_game(game):
        raise ValueError(f"{slug}: no project.godot (Mosselora has its own C# client)")
    done = []
    dest = game / "scripts" / "telemetry"
    dest.mkdir(parents=True, exist_ok=True)
    for src in kit_files():
        want = render(src)
        out = dest / src.name
        if not out.exists() or out.read_text() != want:
            out.write_text(want)
            done.append(f"vendored {src.name}")
        uid = src.with_suffix(".gd.uid")
        if uid.exists() and not (dest / uid.name).exists():
            (dest / uid.name).write_text(uid.read_text())
    proj = game / "project.godot"
    text = proj.read_text()
    new = with_autoload(text)
    if new != text:
        proj.write_text(new)
        done.append("autoload")
    presets = game / "export_presets.cfg"
    if presets.exists():
        text = presets.read_text()
        new = with_native_config(text)
        if new != text:
            presets.write_text(new)
            done.append("export presets")
    if merge_strings(game, table or translations()):
        done.append("strings")
    return done


def _game_scripts(game: Path) -> str:
    skip = {"telemetry", "tests", ".godot", "addons"}
    return "\n".join(p.read_text(encoding="utf-8", errors="replace") for p in sorted(game.rglob("*.gd"))
                     if not skip & set(p.relative_to(game).parts))


def switch_problems(game: Path) -> list[str]:
    """The Settings switch: either placed automatically after the parlor-kit High contrast toggle, or
    placed by the game with Telemetry.switch_after()/switch_in()."""
    code = _game_scripts(game)
    auto = "DisplayHighContrastToggle" in code and re.search(r"\battach_toggles\(", code)
    explicit = "res://scripts/telemetry/telemetry.gd" in code and re.search(r"\.switch_(after|in)\(", code)
    if auto or explicit:
        return []
    return ["no Settings switch: call Telemetry.switch_after(toggle) or Telemetry.switch_in(container) "
            "in the settings UI, or use the parlor-kit display toggles"]


def problems(slug: str, root: Path = ROOT) -> list[str]:
    game = root / "games" / slug
    out = []
    dest = game / "scripts" / "telemetry"
    for src in kit_files():
        path = dest / src.name
        if not path.exists() or path.read_text() != render(src):
            out.append(f"scripts/telemetry/{src.name} missing or drifted from the kit")
    if AUTOLOAD_LINE not in (game / "project.godot").read_text():
        out.append(f"project.godot lacks the {AUTOLOAD_NAME} autoload")
    presets = game / "export_presets.cfg"
    if presets.exists():
        out += preset_problems(presets.read_text())
    out += string_problems(game)
    out += switch_problems(game)
    return out


def all_slugs(root: Path = ROOT) -> list[str]:
    return sorted(p.parent.name for p in (root / "games").glob("*/project.godot"))


def main(argv: list[str]) -> int:
    check = "--check" in argv
    slugs = all_slugs() if "--all" in argv else [a for a in argv if not a.startswith("--")]
    if not slugs:
        print(__doc__)
        return 2
    bad = 0
    table = None if check else translations()
    for slug in slugs:
        if not is_godot_game(ROOT / "games" / slug):
            print(f"skip {slug}: no project.godot (Mosselora has its own C# client)")
            bad += 1
            continue
        if check:
            found = problems(slug) + apple_problems(slug)
            for p in found:
                print(f"DRIFT {slug}: {p}")
            bad += bool(found)
        else:
            changed = wire(slug, table=table)
            if "--apple" in argv or (ROOT / "games" / slug / APPLE_ADDON).exists():
                wire_apple(slug)
            print(f"wired {slug}: {', '.join(changed) if changed else 'already current'}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
