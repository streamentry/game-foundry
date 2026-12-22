import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("sync_foundry_kit", ROOT / "tools/sync_foundry_kit.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


class SyncFoundryKitTests(unittest.TestCase):
    def test_build_catalog_entries_only_live_games(self):
        entries = mod.build_catalog_entries(ROOT)
        self.assertGreaterEqual(len(entries), 50)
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

    def test_catalog_siblings_matches_store_live_and_masters(self):
        expected = mod.render_catalog_gd(mod.build_catalog_entries(ROOT))
        actual = (ROOT / "shared/foundry-kit/catalog_siblings.gd").read_text(encoding="utf-8")
        self.assertEqual(
            actual,
            expected,
            "shared/foundry-kit/catalog_siblings.gd is stale; run python3 tools/sync_foundry_kit.py --refresh-catalog",
        )


if __name__ == "__main__":
    unittest.main()
