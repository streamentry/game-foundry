import importlib.util
import io
import json
import tempfile
import unittest
from contextlib import redirect_stderr
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("sync_foundry_kit", ROOT / "tools/sync_foundry_kit.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


class SyncFoundryKitTests(unittest.TestCase):
    def test_build_catalog_entries_only_live_games(self):
        entries = mod.build_catalog_entries(ROOT)
        self.assertGreaterEqual(len(entries), 78)
        for e in entries:
            self.assertTrue(e["apple_url"] or e["play_url"])
            self.assertTrue(e["web_url"].startswith("https://runlumi.app/games/"))

    def test_vendor_sync_and_drift_detection(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            kit = root / "shared/foundry-kit"
            kit.mkdir(parents=True)
            for fname in mod.KIT_FILES:
                (kit / fname).write_text("extends RefCounted\nvar x := 1\n", encoding="utf-8")
            (root / "games/demo").mkdir(parents=True)
            (root / "games/demo/project.godot").write_text("config_version=5\n", encoding="utf-8")

            self.assertEqual(mod.sync_slugs(["demo"], check=False, root=root), 0)
            self.assertEqual(mod.sync_slugs(["demo"], check=True, root=root), 0)
            # Introduce drift
            (root / "games/demo/scripts/foundry/daily_share.gd").write_text("tampered\n", encoding="utf-8")
            self.assertEqual(mod.sync_slugs(["demo"], check=True, root=root), 1)

    def test_review_addon_is_opt_in_and_drift_is_found(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            addon = root / "shared/foundry-kit" / mod.REVIEW_ADDON
            (addon / "ios").mkdir(parents=True)
            (addon / "plugin.cfg").write_text("[plugin]\n", encoding="utf-8")
            (addon / "ios/lib").write_bytes(b"\x00\x01")
            for fname in mod.KIT_FILES:
                (root / "shared/foundry-kit" / fname).write_text("extends RefCounted\n", encoding="utf-8")
            game = root / "games/demo"
            game.mkdir(parents=True)
            (game / "project.godot").write_text("config_version=5\n", encoding="utf-8")
            mod.sync_slugs(["demo"], root=root)
            self.assertFalse((game / "addons").exists())
            mod.sync_review("demo", root)
            mod.sync_review("demo", root)
            self.assertEqual((game / "project.godot").read_text(encoding="utf-8").count("foundry_review/plugin.cfg"), 1)
            self.assertEqual(mod.sync_slugs(["demo"], check=True, root=root), 0)
            (game / "addons/foundry_review/ios/lib").write_bytes(b"\x00\x02")
            self.assertEqual(mod.sync_slugs(["demo"], check=True, root=root), 1)

    def test_catalog_siblings_matches_store_live_and_masters(self):
        expected = mod.render_catalog_gd(mod.build_catalog_entries(ROOT))
        actual = (ROOT / "shared/foundry-kit/catalog_siblings.gd").read_text(encoding="utf-8")
        self.assertEqual(
            actual,
            expected,
            "shared/foundry-kit/catalog_siblings.gd is stale; run python3 tools/sync_foundry_kit.py --refresh-catalog",
        )

    def test_malformed_store_master_warns_to_stderr(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            live_path = root / "sites/puzzles/data/store_live.json"
            live_path.parent.mkdir(parents=True)
            live_path.write_text(
                json.dumps({"games": {"demo-game": {"apple": {"live": True, "url": "https://apps.apple.com/app/id1"}}}}),
                encoding="utf-8",
            )
            bad_master = root / "games/demo-game/docs/store/en-US.json"
            bad_master.parent.mkdir(parents=True)
            bad_master.write_text("{not valid json", encoding="utf-8")
            stderr = io.StringIO()
            with redirect_stderr(stderr):
                entries = mod.build_catalog_entries(root)
            self.assertEqual(len(entries), 1)
            self.assertEqual(entries[0]["name"], "Demo Game")
            self.assertIn("warning: demo-game: could not read", stderr.getvalue())


if __name__ == "__main__":
    unittest.main()
