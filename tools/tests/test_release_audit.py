import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import release_audit  # noqa: E402
import release_status  # noqa: E402


class ReleaseAuditTests(unittest.TestCase):
    def test_find_stranded_valid_build(self):
        builds = [
            {"attributes": {"version": "9", "processingState": "VALID"}},
            {"attributes": {"version": "10", "processingState": "PROCESSING"}},
            {"attributes": {"version": "4", "processingState": "VALID"}},
        ]
        self.assertEqual(release_status.find_stranded_valid_build("4", builds), "9")
        self.assertIsNone(release_status.find_stranded_valid_build("9", builds))

    def test_audit_detects_duplicates_stale_rejected_and_stranded(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "store").mkdir(parents=True)
            (root / "sites/puzzles/data").mkdir(parents=True)
            (root / "store/release-status.csv").write_text(
                "game,platform,store_id,version,build,state,release_setting,next_step,checked\n"
                "Alpha,iOS,Apple ID 1111111111,1.0.0,4,WAITING_FOR_REVIEW,AFTER_APPROVAL,Build 9 uploaded not submitted,2026-12-01\n"
                "Alpha,iOS,Apple ID 1111111111,1.0.0,4,WAITING_FOR_REVIEW,AFTER_APPROVAL,Build 9 uploaded not submitted,2026-12-05\n"
                "Beta,iOS,Apple ID 2222222222,1.1.0,10,REJECTED,AFTER_APPROVAL,Read Resolution Center,2026-12-12\n",
                encoding="utf-8",
            )
            (root / "sites/puzzles/data/store_live.json").write_text(
                json.dumps({
                    "checked": "2026-12-19",
                    "games": {
                        "alpha": {
                            "apple": {"id": "1111111111", "live": True, "version": "1.0.0", "rating_count": 0},
                            "play": {"live": False, "package": "com.example.alpha"},
                        }
                    },
                }),
                encoding="utf-8",
            )
            rep = release_audit.audit(root)
            self.assertEqual(rep["ios_live_count"], 1)
            self.assertEqual(rep["ios_zero_rating_count"], 1)
            self.assertEqual(len(rep["duplicate_entries"]), 1)
            self.assertEqual(len(rep["stale_live_rows"]), 1)
            self.assertEqual(len(rep["rejected_rows"]), 1)
            self.assertEqual(len(rep["stranded_build_notes"]), 1)

    def test_audit_runs_on_repository(self):
        rep = release_audit.audit(ROOT)
        self.assertGreaterEqual(rep["ios_live_count"], 71)
        self.assertGreaterEqual(rep["csv_rows"], 364)

    def test_exact_duplicate_rows_are_flagged_and_strict_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "store").mkdir(parents=True)
            (root / "sites/puzzles/data").mkdir(parents=True)
            row = "Alpha,iOS,Apple ID 1111111111,1.0.0,4,READY_FOR_SALE,AFTER_APPROVAL,Live,2026-12-01\n"
            (root / "store/release-status.csv").write_text(
                "game,platform,store_id,version,build,state,release_setting,next_step,checked\n" + row + row,
                encoding="utf-8",
            )
            (root / "sites/puzzles/data/store_live.json").write_text(json.dumps({"checked": "2026-12-19", "games": {}}), encoding="utf-8")
            rep = release_audit.audit(root)
            self.assertEqual(len(rep["exact_duplicate_rows"]), 1)
            self.assertEqual(rep["exact_duplicate_rows"][0]["count"], 2)

    def test_repository_ledger_has_no_exact_duplicate_rows(self):
        self.assertEqual(release_audit.audit(ROOT)["exact_duplicate_rows"], [])

    def test_suggest_stale_fixes_generates_csv_rows_for_ios_and_android(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "store").mkdir(parents=True)
            (root / "sites/puzzles/data").mkdir(parents=True)
            (root / "store/release-status.csv").write_text(
                "game,platform,store_id,version,build,state,release_setting,next_step,checked\n"
                "Alpha,iOS,Apple ID 1111111111,1.0.0,4,WAITING_FOR_REVIEW,AFTER_APPROVAL,Wait,2026-12-01\n"
                "Alpha,Android,package com.example.alpha,1.0.0,4,draft,n/a,Pending,2026-12-02\n",
                encoding="utf-8",
            )
            (root / "sites/puzzles/data/store_live.json").write_text(
                json.dumps({
                    "checked": "2026-12-19",
                    "games": {
                        "alpha": {
                            "apple": {"id": "1111111111", "live": True, "version": "1.0.1", "rating_count": 0},
                            "play": {"live": True, "package": "com.example.alpha"},
                        }
                    },
                }),
                encoding="utf-8",
            )
            fixes = release_audit.suggest_stale_fixes(root)
            self.assertEqual(len(fixes), 2)
            by_plat = {f["platform"]: f for f in fixes}
            self.assertEqual(by_plat["iOS"]["suggested_state"], "READY_FOR_SALE")
            self.assertEqual(by_plat["iOS"]["version"], "1.0.1")
            self.assertIn("Apple ID 1111111111", by_plat["iOS"]["csv_line"])
            self.assertEqual(by_plat["Android"]["suggested_state"], "production:completed")
            self.assertIn("package com.example.alpha", by_plat["Android"]["csv_line"])
            self.assertIn("2026-12-19", by_plat["Android"]["csv_line"])

    def test_repository_ledger_has_zero_stale_live_rows(self):
        rep = release_audit.audit(ROOT)
        self.assertEqual(rep["stale_live_rows"], [])

    def test_repository_ledger_has_zero_missing_live_rows(self):
        rep = release_audit.audit(ROOT)
        self.assertEqual(rep["missing_live_rows"], [])

    def test_repository_android_rows_have_canonical_package_id(self):
        import csv
        with (ROOT / "store" / "release-status.csv").open(encoding="utf-8", newline="") as f:
            bad = [
                f"{r.get('game')} ({r.get('checked')}): {r.get('store_id')!r}"
                for r in csv.DictReader(f)
                if (r.get("platform") or "").strip().lower() == "android"
                and (r.get("store_id") or "").strip().lower() != "none"
                and not release_audit.PKG_RE.search((r.get("store_id") or "").strip())
            ]
        self.assertEqual(bad, [], f"Android rows missing canonical package ID: {bad}")

    def test_repository_ios_rows_have_canonical_apple_id(self):
        import csv
        with (ROOT / "store" / "release-status.csv").open(encoding="utf-8", newline="") as f:
            bad = [
                f"{r.get('game')} ({r.get('checked')}): {r.get('store_id')!r}"
                for r in csv.DictReader(f)
                if (r.get("platform") or "").strip().lower() == "ios"
                and (r.get("store_id") or "").strip().lower() != "none"
                and not release_audit.APPLE_ID_RE.search((r.get("store_id") or "").strip())
            ]
        self.assertEqual(bad, [], f"iOS rows missing canonical Apple ID: {bad}")

    def test_repository_csv_rows_are_structurally_valid(self):
        import csv
        import re
        issues = []
        with (ROOT / "store" / "release-status.csv").open(encoding="utf-8", newline="") as f:
            for idx, r in enumerate(csv.DictReader(f), start=2):
                game = (r.get("game") or "").strip()
                plat = (r.get("platform") or "").strip()
                state = (r.get("state") or "").strip()
                checked = (r.get("checked") or "").strip()
                release_setting = (r.get("release_setting") or "").strip()
                if None in r or any(v is None for v in r.values()):
                    issues.append(f"line {idx} ({game}): wrong column count")
                if not game:
                    issues.append(f"line {idx}: empty game")
                if plat not in {"iOS", "Android"}:
                    issues.append(f"line {idx} ({game}): unexpected platform {plat!r}")
                if not state:
                    issues.append(f"line {idx} ({game}): empty state")
                if plat == "iOS" and release_setting.upper() == "MANUAL":
                    issues.append(f"line {idx} ({game}): iOS release_setting must not be MANUAL")
                if not re.match(r"^\d{4}-\d{2}-\d{2}", checked):
                    issues.append(f"line {idx} ({game}): invalid checked date {checked!r}")
        self.assertEqual(issues, [])

    def test_missing_live_rows_detected_and_suggested(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "store").mkdir(parents=True)
            (root / "sites/puzzles/data").mkdir(parents=True)
            (root / "games/delta/docs/store").mkdir(parents=True)
            (root / "games/delta/docs/store/en-US.json").write_text(
                json.dumps({"apple": {"name": "Delta Puzzle"}, "google_play": {"title": "Delta Play"}}),
                encoding="utf-8",
            )
            (root / "store/release-status.csv").write_text(
                "game,platform,store_id,version,build,state,release_setting,next_step,checked\n",
                encoding="utf-8",
            )
            (root / "sites/puzzles/data/store_live.json").write_text(
                json.dumps({
                    "checked": "2026-12-22",
                    "games": {
                        "delta": {
                            "apple": {"id": "4444444444", "live": True, "version": "1.0.1", "rating_count": 0},
                            "play": {"live": True, "package": "com.example.delta"},
                        }
                    },
                }),
                encoding="utf-8",
            )
            rep = release_audit.audit(root)
            self.assertEqual(len(rep["missing_live_rows"]), 2)
            fixes = release_audit.suggest_stale_fixes(root, rep)
            self.assertEqual(len(fixes), 2)
            by_plat = {f["platform"]: f for f in fixes}
            self.assertEqual(by_plat["iOS"]["reason"], "missing")
            self.assertEqual(by_plat["iOS"]["game"], "Delta Puzzle")
            self.assertEqual(by_plat["Android"]["reason"], "missing")
            self.assertEqual(by_plat["Android"]["game"], "Delta Play")

    def test_same_day_tie_prefers_ready_for_sale(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "store").mkdir(parents=True)
            (root / "sites/puzzles/data").mkdir(parents=True)
            (root / "store/release-status.csv").write_text(
                "game,platform,store_id,version,build,state,release_setting,next_step,checked\n"
                "Gamma,iOS,Apple ID 3333333333,1.3.0,13,WAITING_FOR_REVIEW,AFTER_APPROVAL,Submitted,2026-12-19\n"
                "Gamma,iOS,Apple ID 3333333333,1.0.2,13,READY_FOR_SALE,AFTER_APPROVAL,Reconciled,2026-12-19\n",
                encoding="utf-8",
            )
            (root / "sites/puzzles/data/store_live.json").write_text(
                json.dumps({
                    "checked": "2026-12-19",
                    "games": {
                        "gamma": {
                            "apple": {"id": "3333333333", "live": True, "version": "1.0.2", "rating_count": 0},
                            "play": {"live": False, "package": "com.example.gamma"},
                        }
                    },
                }),
                encoding="utf-8",
            )
            self.assertEqual(release_audit.audit(root)["stale_live_rows"], [])

    def test_repository_store_live_json_is_structurally_valid(self):
        import re

        data = json.loads((ROOT / "sites/puzzles/data/store_live.json").read_text(encoding="utf-8"))
        self.assertRegex(str(data.get("checked") or ""), r"^\d{4}-\d{2}-\d{2}")
        games = data.get("games")
        self.assertIsInstance(games, dict)
        self.assertGreaterEqual(len(games), 105)
        issues = []
        seen_apple = {}
        seen_play = {}
        for slug, entry in sorted(games.items()):
            if not (ROOT / "games" / slug).exists():
                issues.append(f"{slug}: missing games/{slug} directory")
            ap = entry.get("apple") or {}
            pl = entry.get("play") or {}
            if not isinstance(ap.get("live"), bool):
                issues.append(f"{slug}: apple.live must be bool")
            if ap.get("live") and not re.match(r"^\d+$", str(ap.get("id") or "")):
                issues.append(f"{slug}: live apple.id must be digits, got {ap.get('id')!r}")
            if not isinstance(pl.get("live"), bool):
                issues.append(f"{slug}: play.live must be bool")
            if pl.get("live") and not str(pl.get("package") or "").startswith("com."):
                issues.append(f"{slug}: live play.package must start with com., got {pl.get('package')!r}")
            aid = str(ap.get("id") or "").strip()
            if aid:
                if aid in seen_apple:
                    issues.append(f"{slug}: duplicate apple.id {aid} (also used by {seen_apple[aid]})")
                seen_apple[aid] = slug
            pkg = str(pl.get("package") or "").strip()
            if pkg:
                if pkg in seen_play:
                    issues.append(f"{slug}: duplicate play.package {pkg} (also used by {seen_play[pkg]})")
                seen_play[pkg] = slug
                en_path = ROOT / "games" / slug / "docs/store/en-US.json"
                if en_path.exists():
                    rd = json.loads(en_path.read_text(encoding="utf-8")).get("release_decisions") or {}
                    en_pkg = str(rd.get("package_id") or "").strip()
                    if en_pkg and en_pkg != pkg:
                        issues.append(f"{slug}: play.package {pkg!r} != en-US.json {en_pkg!r}")
        self.assertEqual(issues, [])


if __name__ == "__main__":
    unittest.main()
