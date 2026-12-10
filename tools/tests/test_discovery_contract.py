import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("check_discovery", ROOT / "tools/check_discovery.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class DiscoveryContractTests(unittest.TestCase):
    def template(self):
        data = json.loads((ROOT / "docs/briefs/discovery-template.json").read_text())
        data["game_slug"] = "demo"
        data["intents"][0]["primary_query"] = "logic puzzle"
        return data

    def test_draft_is_valid_but_release_is_blocked(self):
        data = self.template()
        self.assertEqual(module.validate_manifest(data, "demo", ROOT), [])
        self.assertIn("intent[0] demand not measured", module.validate_manifest(data, "demo", ROOT, True))

    def test_utf8_limit(self):
        apple = {"apple": {"name": "Example", "subtitle": "Puzzle", "description": "Play", "keywords": "界" * 34}}
        self.assertIn("Apple keywords exceed 100 UTF-8 bytes", module.limit_errors(apple, "apple"))
        apple["apple"]["keywords"] = "logic,offline"
        self.assertEqual(module.limit_errors(apple, "apple"), [])

    def test_unknown_cannot_have_value(self):
        data = self.template()
        data["intents"][0]["evidence"]["value"] = 42
        self.assertTrue(module.validate_manifest(data, "demo", ROOT))

    def test_duplicate_primary_and_legacy(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "docs/keywords").mkdir(parents=True)
            (root / module.REGISTRY).write_text("game_slug,family,seed_query,market,locale,evidence_status,research_queue\none,logic,logic puzzle,US,en-US,hypothesis,backlog\ntwo,logic,logic puzzle,US,en-US,hypothesis,backlog\nlegacy,logic,,US,en-US,unassigned,backlog\n")
            for slug in ("one", "two", "legacy"):
                (root / "games" / slug / "docs").mkdir(parents=True)
                if slug != "legacy":
                    data = self.template()
                    data["game_slug"] = slug
                    (root / "games" / slug / "docs/discovery.json").write_text(json.dumps(data))
            errors, missing = module.check(root)
            self.assertTrue(any("duplicate primary" in e for e in errors))
            self.assertEqual(missing, ["legacy"])
            self.assertTrue(any("missing discovery manifest" in e for e in module.check(root, "legacy")[0]))

    def test_repository_registry_and_drafts(self):
        errors, _ = module.check(ROOT)
        self.assertEqual(errors, [])


if __name__ == "__main__":
    unittest.main()
