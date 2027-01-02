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
        data = json.loads((ROOT / "docs/briefs/discovery-template.json").read_text(encoding="utf-8"))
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
            (root / module.REGISTRY).write_text("game_slug,family,seed_query,market,locale,evidence_status,research_queue\none,logic,logic puzzle,US,en-US,hypothesis,backlog\ntwo,logic,logic puzzle,US,en-US,hypothesis,backlog\nlegacy,logic,,US,en-US,unassigned,backlog\n", encoding="utf-8")
            for slug in ("one", "two", "legacy"):
                (root / "games" / slug / "docs").mkdir(parents=True)
                if slug != "legacy":
                    data = self.template()
                    data["game_slug"] = slug
                    (root / "games" / slug / "docs/discovery.json").write_text(json.dumps(data), encoding="utf-8")
            errors, missing = module.check(root)
            self.assertTrue(any("duplicate primary" in e for e in errors))
            self.assertEqual(missing, ["legacy"])
            self.assertTrue(any("missing discovery manifest" in e for e in module.check(root, "legacy")[0]))

    def test_repository_registry_and_drafts(self):
        errors, _ = module.check(ROOT)
        self.assertEqual(errors, [])

    def test_preflight_separates_technical_gates_from_human_evidence(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "games/demo/docs/store").mkdir(parents=True)
            meta = {
                "apple": {
                    "name": "Demo Game: Offline",
                    "subtitle": "Calm Puzzle, No Ads",
                    "description": "Play offline.",
                    "keywords": "demo,offline,puzzle",
                },
                "google_play": {
                    "title": "Demo Game: Offline",
                    "short_description": "Calm offline puzzle with no ads.",
                    "full_description": "Play offline with no timer.",
                },
            }
            (root / "games/demo/docs/store/en-US.json").write_text(json.dumps(meta), encoding="utf-8")
            data = self.template()
            data["player_job"] = "Play offline without ads"
            data["distinctness"] = "Original board layout and hints"
            data["stop_test"] = "Stop if under 300 installs in 60 days"
            data["intents"][0]["metadata_file"] = "games/demo/docs/store/en-US.json"
            data["web"]["canonical_url"] = "https://runlumi.app/games/demo/"
            data["claim_trace"] = [
                {"claim": "Offline", "build_evidence": "No internet permission", "test_evidence": "test_rules.gd"}
            ]
            # Preflight passes even while human evidence (measured demand, native review, etc.) is pending
            self.assertEqual(module.validate_manifest(data, "demo", root, release=False, preflight=True), [])
            # Full release still blocks on human/measurement evidence
            gaps = module.evidence_gaps(data, "demo", root)
            self.assertIn("manifest is not reviewed", gaps)
            self.assertIn("intent[0] demand not measured", gaps)
            # Breaking metadata fails preflight hard
            meta["apple"]["keywords"] = "界" * 34
            (root / "games/demo/docs/store/en-US.json").write_text(json.dumps(meta), encoding="utf-8")
            pf_errs = module.validate_manifest(data, "demo", root, release=False, preflight=True)
            self.assertTrue(any("100 UTF-8 bytes" in e for e in pf_errs))

    def test_evidence_report_runs_on_repo(self):
        rows = module.build_evidence_report(ROOT, slug="spades-table")
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]["preflight_errors"], [])
        self.assertGreater(len(rows[0]["evidence_gaps"]), 0)

    def test_all_manifests_pass_technical_preflight(self):
        rows = module.build_evidence_report(ROOT)
        self.assertGreaterEqual(len(rows), 117)
        failing = {r["slug"]: r["preflight_errors"] for r in rows if r["preflight_errors"]}
        self.assertEqual(failing, {})

    def test_every_store_ready_game_has_discovery_manifest(self):
        store_ready = sorted(
            p.parent.parent.parent.name
            for p in (ROOT / "games").glob("*/docs/store/en-US.json")
        )
        self.assertGreaterEqual(len(store_ready), 117)
        rows_by_slug = {r["slug"]: r for r in module.build_evidence_report(ROOT)}
        missing = [slug for slug in store_ready if slug not in rows_by_slug]
        self.assertEqual(missing, [], f"store-ready games missing docs/discovery.json: {missing}")
        failing = {slug: rows_by_slug[slug]["preflight_errors"] for slug in store_ready if rows_by_slug[slug]["preflight_errors"]}
        self.assertEqual(failing, {})

    def test_all_discovery_manifests_have_matching_slug_and_schema(self):
        manifests = sorted((ROOT / "games").glob("*/docs/discovery.json"))
        self.assertGreaterEqual(len(manifests), 117)
        issues = []
        for path in manifests:
            slug = path.parents[1].name
            data = json.loads(path.read_text(encoding="utf-8"))
            if data.get("schema_version") != 1:
                issues.append(f"{slug}: unexpected schema_version {data.get('schema_version')!r}")
            if data.get("game_slug") != slug:
                issues.append(f"{slug}: game_slug {data.get('game_slug')!r} != directory name")
            if data.get("stage") not in {"draft", "reviewed", "live"}:
                issues.append(f"{slug}: unexpected stage {data.get('stage')!r}")
            url = (data.get("web") or {}).get("canonical_url")
            expected_url = f"https://runlumi.app/games/{slug}/"
            if url and url != expected_url:
                issues.append(f"{slug}: canonical_url {url!r} != {expected_url!r}")
            intents = data.get("intents")
            if not isinstance(intents, list) or not intents:
                issues.append(f"{slug}: intents must be a non-empty list")
            else:
                for idx, intent in enumerate(intents):
                    meta_file = intent.get("metadata_file")
                    if meta_file and not (ROOT / meta_file).exists():
                        issues.append(f"{slug}: intents[{idx}].metadata_file missing: {meta_file}")
        self.assertEqual(issues, [])

    def test_portfolio_intents_registry_slugs_and_statuses_are_valid(self):
        import csv
        from collections import Counter

        reg_path = ROOT / module.REGISTRY
        with reg_path.open(encoding="utf-8", newline="") as fh:
            rows = list(csv.DictReader(fh))
        self.assertGreaterEqual(len(rows), 126)
        slug_counts = Counter((r.get("game_slug") or "").strip() for r in rows)
        dup_slugs = {slug: n for slug, n in slug_counts.items() if n > 1}
        self.assertEqual(dup_slugs, {}, f"duplicate game_slug entries in {module.REGISTRY}: {dup_slugs}")
        allowed_statuses = {"hypothesis", "unassigned", "researched", "measured", "verified"}
        issues = []
        for idx, r in enumerate(rows, start=2):
            slug = (r.get("game_slug") or "").strip()
            if not slug or not (ROOT / "games" / slug).is_dir():
                issues.append(f"line {idx}: missing games/{slug} directory")
            status = (r.get("evidence_status") or "").strip()
            if status not in allowed_statuses:
                issues.append(f"line {idx} ({slug}): unexpected evidence_status {status!r}")
            if not (r.get("research_queue") or "").strip():
                issues.append(f"line {idx} ({slug}): empty research_queue")
        self.assertEqual(issues, [])


if __name__ == "__main__":
    unittest.main()
