import importlib.util
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("check_discovery", ROOT / "tools" / "check_discovery.py")
CHECK_DISCOVERY = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CHECK_DISCOVERY)


class StoreMasterSyncTests(unittest.TestCase):
    def test_all_store_masters_pass_platform_limits(self):
        failures = {}
        for master_path in sorted((ROOT / "games").glob("*/docs/store/en-US.json")):
            slug = master_path.parents[2].name
            meta = json.loads(master_path.read_text(encoding="utf-8"))
            errs = CHECK_DISCOVERY.limit_errors(meta, "apple") + CHECK_DISCOVERY.limit_errors(meta, "google_play")
            if errs:
                failures[slug] = errs
        self.assertEqual(failures, {})

    def test_live_games_match_store_master_ids_and_urls(self):
        live = json.loads((ROOT / "sites" / "puzzles" / "data" / "store_live.json").read_text(encoding="utf-8"))["games"]
        issues = []
        for slug, info in sorted(live.items()):
            master_path = ROOT / "games" / slug / "docs" / "store" / "en-US.json"
            if not master_path.exists():
                issues.append(f"{slug}: missing docs/store/en-US.json")
                continue
            master = json.loads(master_path.read_text(encoding="utf-8"))
            rd = master.get("release_decisions") or {}
            apple = info.get("apple") or {}
            play = info.get("play") or {}
            if apple.get("live"):
                if str(rd.get("apple_id") or "").strip() != str(apple.get("id") or "").strip():
                    issues.append(f"{slug}: apple_id mismatch")
                ap = master.get("apple") or {}
                if not ap.get("support_url") or not ap.get("privacy_policy_url"):
                    issues.append(f"{slug}: live iOS missing support_url or privacy_policy_url")
            if play.get("live"):
                if str(rd.get("package_id") or "").strip() != str(play.get("package") or "").strip():
                    issues.append(f"{slug}: package_id mismatch")
                gp = master.get("google_play") or {}
                if not gp.get("support_url") or not gp.get("privacy_policy_url"):
                    issues.append(f"{slug}: live Play missing support_url or privacy_policy_url")
        self.assertEqual(issues, [])

    def test_non_card_games_are_not_categorized_as_card_primary(self):
        non_card = (
            "backgammon-table",
            "checkers-porch",
            "chess-puzzles-table",
            "dominoes-table",
            "four-in-a-row-table",
            "long-acre",
            "mancala-shore",
            "reversi-table",
            "ten-pair-table",
        )
        bad = []
        for slug in non_card:
            master_path = ROOT / "games" / slug / "docs" / "store" / "en-US.json"
            if not master_path.exists():
                continue
            master = json.loads(master_path.read_text(encoding="utf-8"))
            cat = str((master.get("release_decisions") or {}).get("category") or "")
            if "Card (primary)" in cat:
                bad.append(f"{slug}: {cat}")
        self.assertEqual(bad, [])

    def test_all_store_masters_have_canonical_urls_and_email(self):
        issues = []
        for master_path in sorted((ROOT / "games").glob("*/docs/store/en-US.json")):
            slug = master_path.parents[2].name
            if slug == "evergrove":
                continue
            master = json.loads(master_path.read_text(encoding="utf-8"))
            expected_sup = f"https://runlumi.app/games/{slug}/"
            expected_priv = "https://runlumi.app/games/privacy/"
            ap = master.get("apple") or {}
            gp = master.get("google_play") or {}
            if ap.get("support_url") != expected_sup:
                issues.append(f"{slug}: apple.support_url={ap.get('support_url')!r}")
            if ap.get("privacy_policy_url") != expected_priv:
                issues.append(f"{slug}: apple.privacy_policy_url={ap.get('privacy_policy_url')!r}")
            if gp.get("support_url") != expected_sup:
                issues.append(f"{slug}: google_play.support_url={gp.get('support_url')!r}")
            if gp.get("privacy_policy_url") != expected_priv:
                issues.append(f"{slug}: google_play.privacy_policy_url={gp.get('privacy_policy_url')!r}")
            if gp.get("support_email") != "hi@mosselora.com":
                issues.append(f"{slug}: google_play.support_email={gp.get('support_email')!r}")
        self.assertEqual(issues, [])

    def test_all_store_masters_have_matching_ids_and_privacy_disclosure(self):
        issues = []
        for master_path in sorted((ROOT / "games").glob("*/docs/store/en-US.json")):
            slug = master_path.parents[2].name
            if slug == "evergrove":
                continue
            master = json.loads(master_path.read_text(encoding="utf-8"))
            rd = master.get("release_decisions") or {}
            bid = str(rd.get("bundle_id") or "").strip()
            pid = str(rd.get("package_id") or "").strip()
            priv = str(rd.get("privacy_and_data_safety") or "").strip()
            if not bid or not pid or bid != pid or not bid.startswith("com.streamentry."):
                issues.append(f"{slug}: bundle_id={bid!r}, package_id={pid!r}")
            if "Data Not Linked to You" not in priv or "Google Play Data safety" not in priv:
                issues.append(f"{slug}: incomplete privacy_and_data_safety disclosure")
        self.assertEqual(issues, [])

    def test_export_presets_match_store_master_ids(self):
        issues = []
        for master_path in sorted((ROOT / "games").glob("*/docs/store/en-US.json")):
            slug = master_path.parents[2].name
            if slug == "evergrove":
                continue
            cfg_path = master_path.parents[2] / "export_presets.cfg"
            if not cfg_path.exists():
                issues.append(f"{slug}: missing export_presets.cfg")
                continue
            rd = json.loads(master_path.read_text(encoding="utf-8")).get("release_decisions") or {}
            bid = str(rd.get("bundle_id") or "").strip()
            pid = str(rd.get("package_id") or "").strip()
            text = cfg_path.read_text(encoding="utf-8")
            ios_ids = re.findall(r'^application/bundle_identifier="([^"]*)"', text, re.M)
            and_ids = re.findall(r'^package/unique_name="([^"]*)"', text, re.M)
            if ios_ids and bid not in ios_ids:
                issues.append(f"{slug}: iOS bundle_id={bid!r} not in {ios_ids}")
            if and_ids and pid not in and_ids:
                issues.append(f"{slug}: Android package_id={pid!r} not in {and_ids}")
        self.assertEqual(issues, [])

    def test_store_master_versions_match_aligned_export_presets(self):
        issues = []
        for master_path in sorted((ROOT / "games").glob("*/docs/store/en-US.json")):
            slug = master_path.parents[2].name
            if slug == "evergrove":
                continue
            cfg_path = master_path.parents[2] / "export_presets.cfg"
            if not cfg_path.exists():
                continue
            text = cfg_path.read_text(encoding="utf-8")
            ios_short = re.findall(r'^application/short_version="([^"]*)"', text, re.M)
            ios_ver = re.findall(r'^application/version="([^"]*)"', text, re.M)
            and_name = re.findall(r'^version/name="([^"]*)"', text, re.M)
            and_code = re.findall(r'^version/code=(\d+)', text, re.M)
            if not (ios_short and and_name and ios_short[0] == and_name[0] and ios_ver and and_code and ios_ver[0] == and_code[0]):
                continue
            rd = json.loads(master_path.read_text(encoding="utf-8")).get("release_decisions") or {}
            vname = str(rd.get("version_name") or "").strip()
            vcode = str(rd.get("version_code") or "").strip()
            if vname != ios_short[0] or vcode != ios_ver[0]:
                issues.append(f"{slug}: master={vname}({vcode}) != export_presets={ios_short[0]}({ios_ver[0]})")
        self.assertEqual(issues, [])


if __name__ == "__main__":
    unittest.main()
