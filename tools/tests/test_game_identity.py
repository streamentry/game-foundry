"""Every Godot game ships its own app icon; bundled fonts are licensed and no two games share pairing and palette.

Standard library only (CI has no Pillow): PNG size and alpha come from the
IHDR chunk, uniqueness from SHA-256 of the file bytes.
"""
from __future__ import annotations

import hashlib
import re
import struct
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAMES = sorted(p.parent for p in (ROOT / "games").glob("*/project.godot"))
PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
OPAQUE_COLOR_TYPES = {0, 2, 3}  # grey, RGB, palette: no alpha channel
MINDFUL_MECHANICS = (
    "dust-and-gold", "second-arrow", "pneuma", "note-and-dissolve", "empty-boat",
    "gateless-gate", "karma-ripples", "stillness-detective", "slowstep", "difficult-guest",
)


def _png_header(path: Path) -> tuple[int, int, int]:
    data = path.read_bytes()[:26]
    if data[:8] != PNG_MAGIC:
        raise ValueError(f"{path} is not a PNG")
    width, height, _depth, color_type = struct.unpack(">IIBB", data[16:26])
    return width, height, color_type


def _sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def _typeface_file(game: Path, res_path: str) -> str:
    """Font file name behind a res:// path; a .tres variation resolves to its base font."""
    local = game / res_path.removeprefix("res://")
    if local.suffix == ".tres":
        refs = re.findall(r'path="res://([^"]+\.(?:ttf|otf))"', local.read_text(encoding="utf-8"))
        if len(refs) != 1:
            raise ValueError(f"{local} should reference exactly one font file")
        local = game / refs[0]
    if not local.is_file():
        raise ValueError(f"{local} does not exist")
    return local.name


class GameIdentityTests(unittest.TestCase):
    def test_every_game_has_an_opaque_1024_icon_set_in_project(self) -> None:
        self.assertTrue(GAMES, "no Godot games found")
        for game in GAMES:
            with self.subTest(game=game.name):
                icon = game / "icon.png"
                self.assertTrue(icon.is_file(), "missing icon.png")
                width, height, color_type = _png_header(icon)
                self.assertEqual((1024, 1024), (width, height))
                self.assertIn(color_type, OPAQUE_COLOR_TYPES, "app icons must have no alpha channel")
                project = (game / "project.godot").read_text(encoding="utf-8")
                self.assertIn('config/icon="res://icon.png"', project)

    def test_no_two_games_share_an_icon(self) -> None:
        seen: dict[str, str] = {}
        for game in GAMES:
            digest = _sha(game / "icon.png")
            if digest in seen:
                self.fail(f"{game.name} reuses the icon of {seen[digest]}")
            seen[digest] = game.name

    def test_no_two_games_share_a_store_identity(self) -> None:
        """A game scaffolded from another must not keep its bundle ID, package or signing profile."""
        for field in ("application/bundle_identifier", "package/unique_name", "application/provisioning_profile_uuid_release"):
            owners: dict[str, str] = {}
            for path in sorted((ROOT / "games").glob("*/export_presets.cfg")):
                for value in set(re.findall(rf'^{re.escape(field)}="([^"]+)"', path.read_text(encoding="utf-8"), re.M)):
                    self.assertNotIn(value, owners, f"{path.parent.name} and {owners.get(value)} share {field}")
                    owners[value] = path.parent.name

    def test_bundled_fonts_are_licensed(self) -> None:
        for game in GAMES:
            fonts = sorted((game / "fonts").glob("*.ttf")) + sorted((game / "fonts").glob("*.otf"))
            if fonts:
                licences = sorted((game / "fonts").glob("OFL*.txt"))
                self.assertTrue(licences, f"{game.name} fonts lack an OFL.txt or OFL-<Family>.txt licence")

    def test_no_two_games_share_both_type_pairing_and_palette(self) -> None:
        """AGENTS.md: a family may recur, but never the same pairing with the same palette."""
        seen: dict[tuple[frozenset[str], frozenset[str]], str] = {}
        for game in GAMES:
            fonts = sorted((game / "fonts").glob("*.ttf")) + sorted((game / "fonts").glob("*.otf"))
            if not fonts:
                continue
            pairing = frozenset(_sha(font) for font in fonts)
            design = game / "DESIGN.md"
            text = design.read_text(encoding="utf-8") if design.is_file() else ""
            palette = frozenset(c.upper() for c in re.findall(r"#[0-9A-Fa-f]{6}\b", text))
            key = (pairing, palette)
            if key in seen:
                self.fail(f"{game.name} shares both type pairing and palette with {seen[key]}")
            seen[key] = game.name

    def test_mindful_mechanics_games_each_set_their_own_typeface(self) -> None:
        typefaces: dict[str, str] = {}
        for slug in MINDFUL_MECHANICS:
            project = (ROOT / "games" / slug / "project.godot").read_text(encoding="utf-8")
            lines = [line for line in project.splitlines() if line.startswith("theme/custom_font=")]
            self.assertEqual(1, len(lines), f"{slug} sets no project font")
            font = _typeface_file(ROOT / "games" / slug, lines[0].split("=", 1)[1].strip('"'))
            if font in typefaces:
                self.fail(f"{slug} uses the typeface of {typefaces[font]}")
            typefaces[font] = slug

    def test_every_game_has_unique_name_and_config_version_5(self) -> None:
        self.assertGreaterEqual(len(GAMES), 125)
        seen: dict[str, str] = {}
        issues: list[str] = []
        for game in GAMES:
            text = (game / "project.godot").read_text(encoding="utf-8")
            if not re.search(r"^config_version=5\s*$", text, re.M):
                issues.append(f"{game.name}: missing config_version=5")
            scene_match = re.search(r'^run/main_scene="([^"]*)"', text, re.M)
            scene = scene_match.group(1) if scene_match else ""
            if not scene.startswith("res://") or not (game / scene.removeprefix("res://")).is_file():
                issues.append(f"{game.name}: missing or invalid run/main_scene {scene!r}")
            renderer_match = re.search(r'^renderer/rendering_method="([^"]*)"', text, re.M)
            renderer = renderer_match.group(1) if renderer_match else ""
            if renderer != "gl_compatibility":
                issues.append(f"{game.name}: unexpected renderer/rendering_method {renderer!r}")
            match = re.search(r'^config/name="([^"]*)"', text, re.M)
            name = (match.group(1) if match else "").strip()
            if not name:
                issues.append(f"{game.name}: missing or empty config/name")
                continue
            key = name.casefold()
            if key in seen:
                issues.append(f"{game.name}: duplicate config/name {name!r} (also used by {seen[key]})")
            seen[key] = game.name
            in_autoload = False
            for line in text.splitlines():
                stripped = line.strip()
                if stripped.startswith("[") and stripped.endswith("]"):
                    in_autoload = stripped == "[autoload]"
                    continue
                if in_autoload and "=" in stripped and not stripped.startswith(";"):
                    auto_name, auto_val = stripped.split("=", 1)
                    target = auto_val.strip().strip('"').lstrip("*")
                    if target.startswith("res://") and not (game / target.removeprefix("res://")).is_file():
                        issues.append(f"{game.name}: autoload {auto_name.strip()} missing {target}")
            for font_match in re.finditer(r'^theme/custom_font="(res://[^"]+)"', text, re.M):
                rel = font_match.group(1).removeprefix("res://")
                if not (game / rel).is_file():
                    issues.append(f"{game.name}: missing theme/custom_font {font_match.group(1)}")
            if re.search(r"^locale/translations=PackedStringArray\(", text, re.M):
                if not (game / "i18n/strings.csv").is_file():
                    issues.append(f"{game.name}: locale/translations set but missing i18n/strings.csv")
        self.assertEqual(issues, [])


if __name__ == "__main__":
    unittest.main()
