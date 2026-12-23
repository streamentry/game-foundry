"""Tests for the Godot telemetry vendoring and build-time config tools. Synthetic game dirs only."""
import base64
import os
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import sync_foundry_telemetry as sync  # noqa: E402
import telemetry_config as cfg  # noqa: E402

KEY = base64.urlsafe_b64encode(bytes(range(32))).decode().rstrip("=")  # test-only key
ENV = {"TELEMETRY_ENDPOINT": "https://telemetry.example.test", "TELEMETRY_KEY": KEY}
PRESETS = '[preset.1.options]\npackage/unique_name="Com.Example.Game"\n[preset.0.options]\napplication/bundle_identifier="com.example.ios"\n'


class ConfigTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.game = Path(self.tmp.name)
        (self.game / "export_presets.cfg").write_text(PRESETS)

    def test_app_id_prefers_android_package_and_is_lowercase(self):
        self.assertEqual(cfg.app_id_from_presets(self.game), "com.example.game")

    def test_config_is_written_without_echoing_the_key(self):
        out = cfg.write(self.game, ENV, "v1", "production", None)
        text = out.read_text()
        self.assertIn('app="com.example.game"', text)
        self.assertIn(KEY, text)  # the file holds the key; stdout/stderr never do
        if os.name != "nt":
            self.assertEqual(oct(out.stat().st_mode & 0o777), "0o600")

    def test_missing_environment_is_an_error_not_a_blank_file(self):
        with self.assertRaises(cfg.ConfigError):
            cfg.write(self.game, {}, "v1", "production", None)
        self.assertFalse((self.game / "telemetry.cfg").exists())

    def test_rejects_insecure_endpoint_short_key_bad_kid_bad_app_bad_environment(self):
        good = ("https://t.example.test", KEY, "v1", "com.example.game", "production")
        cfg.validate(*good)
        for bad in (
            ("http://t.example.test", KEY, "v1", "com.example.game", "production"),
            ("https://t.example.test", "AAAA", "v1", "com.example.game", "production"),
            ("https://t.example.test", KEY, "bad kid", "com.example.game", "production"),
            ("https://t.example.test", KEY, "v1", "Com.Example", "production"),
            ("https://t.example.test", KEY, "v1", "com.example.game", "prod"),
            ('https://t.example.test"x', KEY, "v1", "com.example.game", "production"),
        ):
            with self.assertRaises(cfg.ConfigError, msg=str(bad)):
                cfg.validate(*bad)

    def test_override_app_for_intentional_grouping(self):
        out = cfg.write(self.game, ENV, "v1", "staging", "com.example.group")
        self.assertIn('app="com.example.group"', out.read_text())


class EnvironmentTests(unittest.TestCase):
    def test_ci_secret_names_win_over_the_old_names(self):
        env = {"TELEMETRY_ENDPOINT": "https://telemetry.example.test/v1/ingest", "TELEMETRY_KEY": KEY,
               "TELEMETRY_KID": "k2", "FOUNDRY_TELEMETRY_ENDPOINT": "https://old.example.test"}
        # A full ingest URL is trimmed to the base URL because the client appends /v1/ingest.
        self.assertEqual(cfg.credentials(env), ("https://telemetry.example.test", KEY, "k2"))

    def test_verify_env_never_prints_the_key(self):
        import contextlib
        import io
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            self.assertEqual(cfg.verify_env({"TELEMETRY_ENDPOINT": "https://t.example.test", "TELEMETRY_KEY": KEY}, True), 0)
        self.assertNotIn(KEY, buf.getvalue())

    def test_missing_secrets_fail_only_when_required(self):
        self.assertEqual(cfg.verify_env({}, False), 0)
        self.assertEqual(cfg.verify_env({}, True), 1)
        self.assertEqual(cfg.verify_env({"TELEMETRY_ENDPOINT": "https://t.example.test", "TELEMETRY_KEY": "short"}, False), 1)


GODOT_PROJECT = """config_version=5

[application]

config/name="Demo"
run/main_scene="res://main.tscn"

[display]

window/size/viewport_width=414
"""

GAME_PRESETS = """[preset.0]

name="Web Playtest"
platform="Web"

[preset.0.options]

include_filter=""

[preset.1]

name="iOS"
platform="iOS"

[preset.1.options]

include_filter=""
application/bundle_identifier="com.example.demo"

[preset.2]

name="Android"
platform="Android"

[preset.2.options]

include_filter="extra/*"
package/unique_name="com.example.demo"
permissions/internet=false
"""


class SyncTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.game = self.root / "games" / "demo"
        (self.game / "scripts").mkdir(parents=True)
        (self.game / "project.godot").write_text(GODOT_PROJECT)
        (self.game / "export_presets.cfg").write_text(GAME_PRESETS)
        (self.game / "scripts" / "main.gd").write_text(
            'extends Control\nconst Telemetry := preload("res://scripts/telemetry/telemetry.gd")\n'
            "func _ready() -> void:\n\tTelemetry.switch_in(self)\n")

    def test_render_keeps_extends_first_and_adds_provenance(self):
        for src in sync.kit_files():
            lines = sync.render(src).splitlines()
            self.assertTrue(lines[0].startswith("extends"), src.name)
            self.assertIn("Vendored from shared/foundry-telemetry", lines[1])

    def test_kit_ships_only_runtime_files(self):
        names = {p.name for p in sync.kit_files()}
        self.assertEqual(names, {"telemetry.gd", "telemetry_core.gd", "telemetry_gcm.gd", "telemetry_store.gd", "telemetry_wire.gd"})

    def test_wiring_a_game_is_complete_and_idempotent(self):
        self.assertIn("autoload", sync.wire("demo", self.root, {}))
        self.assertEqual(sync.problems("demo", self.root), [])
        self.assertEqual(sync.wire("demo", self.root, {}), [])
        proj = (self.game / "project.godot").read_text()
        # Godot keeps sections sorted: [autoload] sits between [application] and [display].
        self.assertLess(proj.index("[application]"), proj.index("[autoload]"))
        self.assertLess(proj.index(sync.AUTOLOAD_LINE), proj.index("[display]"))

    def test_native_presets_ship_config_and_android_gets_internet_web_stays_dark(self):
        sync.wire("demo", self.root, {})
        presets = (self.game / "export_presets.cfg").read_text()
        web, ios, android = presets.split("[preset.1]")[0], *presets.split("[preset.1]")[1].split("[preset.2]")
        self.assertIn('include_filter=""', web)  # web builds never carry the key
        self.assertIn('include_filter="telemetry.cfg"', ios)
        self.assertIn('include_filter="extra/*, telemetry.cfg"', android)
        self.assertIn("permissions/internet=true", android)

    def test_drift_missing_autoload_and_missing_switch_are_reported(self):
        sync.wire("demo", self.root, {})
        (self.game / "scripts" / "telemetry" / "telemetry_core.gd").write_text("extends RefCounted\n")
        (self.game / "project.godot").write_text(GODOT_PROJECT)
        (self.game / "scripts" / "main.gd").write_text("extends Control\n")
        found = " ".join(sync.problems("demo", self.root))
        for needle in ("telemetry_core.gd", "autoload", "Settings switch"):
            self.assertIn(needle, found)

    def test_english_string_table_gets_the_switch_and_loses_the_old_footer(self):
        (self.game / "i18n").mkdir()
        (self.game / "i18n" / "strings.csv").write_text(
            "keys,en\n\"No ads, no account, no tracking. Plays offline.\",\"No ads, no account, no tracking. Plays offline.\"\n")
        sync.wire("demo", self.root, sync.translations())
        table = (self.game / "i18n" / "strings.csv").read_text()
        self.assertIn(sync.SWITCH_LABEL, table)
        self.assertNotIn("no tracking. Plays offline.", table)
        self.assertEqual(sync.string_problems(self.game), [])

    def test_apple_addon_is_opt_in_ordered_and_checked(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            addon = root / "shared/foundry-telemetry/apple/addon"
            (addon / "ios").mkdir(parents=True)
            (addon / "apple_net.gd").write_text("extends Node\n")
            (addon / "ios/lib").write_bytes(b"\x00\x01")
            game = root / "games/demo"
            game.mkdir(parents=True)
            project = game / "project.godot"
            project.write_text(f"[autoload]\n\n{sync.AUTOLOAD_LINE}\n\n[display]\n")
            self.assertEqual(sync.apple_problems("demo", root), [])
            sync.wire_apple("demo", root)
            sync.wire_apple("demo", root)
            self.assertEqual(project.read_text().count("FoundryAppleNet="), 1)
            self.assertEqual(sync.apple_problems("demo", root), [])
            (game / sync.APPLE_ADDON / "ios/lib").write_bytes(b"\x00\x02")
            self.assertEqual(len(sync.apple_problems("demo", root)), 1)
            sync.wire_apple("demo", root)
            project.write_text(f"[autoload]\n\n{sync.APPLE_AUTOLOAD}\n{sync.AUTOLOAD_LINE}\n")
            self.assertEqual(len(sync.apple_problems("demo", root)), 1)

    def test_unity_game_is_refused(self):
        (self.root / "games" / "unity-game").mkdir(parents=True)
        with self.assertRaises(ValueError):
            sync.wire("unity-game", self.root, {})


if __name__ == "__main__":
    unittest.main()
