"""Tests for the Godot telemetry vendoring and build-time config tools. Synthetic game dirs only."""
import base64
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import sync_foundry_telemetry as sync  # noqa: E402
import telemetry_config as cfg  # noqa: E402

KEY = base64.urlsafe_b64encode(bytes(range(32))).decode().rstrip("=")  # test-only key
ENV = {"FOUNDRY_TELEMETRY_ENDPOINT": "https://telemetry.example.test", "FOUNDRY_TELEMETRY_KEY": KEY}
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


class SyncTests(unittest.TestCase):
    def test_refuses_without_acknowledgement(self):
        self.assertEqual(sync.main(["some-game"]), 2)

    def test_render_keeps_extends_first_and_adds_provenance(self):
        for src in sync.kit_files():
            lines = sync.render(src).splitlines()
            self.assertTrue(lines[0].startswith("extends"), src.name)
            self.assertIn("Vendored from shared/foundry-telemetry", lines[1])

    def test_kit_ships_only_runtime_files(self):
        names = {p.name for p in sync.kit_files()}
        self.assertEqual(names, {"telemetry.gd", "telemetry_core.gd", "telemetry_gcm.gd", "telemetry_store.gd", "telemetry_wire.gd"})

    def test_sync_and_drift_check_on_a_synthetic_game(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            game = root / "games" / "demo"
            game.mkdir(parents=True)
            (game / "project.godot").write_text("config_version=5\n")
            self.assertEqual(sync.sync("demo", False, root), 0)
            self.assertEqual(sync.sync("demo", True, root), 0)
            (game / "scripts" / "telemetry" / "telemetry_core.gd").write_text("extends RefCounted\n")
            self.assertEqual(sync.sync("demo", True, root), 1)

    def test_skips_a_game_without_project_godot(self):
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / "games" / "unity-game").mkdir(parents=True)
            self.assertEqual(sync.sync("unity-game", False, Path(tmp)), 1)


if __name__ == "__main__":
    unittest.main()
