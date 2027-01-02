"""Guard: every game ships factory telemetry with an off switch (AGENTS.md, owner decision 2026-12-19).

Fails when a Godot game lacks the vendored kit, the FoundryTelemetry autoload, the native export settings,
the switch strings, the Settings switch itself or the in-app privacy policy link, and when Mosselora loses its client or switch. Fix a
failing Godot game with `python3 tools/sync_foundry_telemetry.py <slug>` plus a switch_after()/switch_in()
call in its settings UI.
"""
import json
import re
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))
import qa_checks  # noqa: E402
import sync_foundry_telemetry as sync  # noqa: E402

# Third-party analytics, attribution and ad SDKs. The factory client is the only telemetry allowed.
THIRD_PARTY = re.compile(r"\b(firebase|google-analytics|googleanalytics|gameanalytics|appsflyer|adjust\.sdk|"
                         r"api\.amplitude|mixpanel|segment\.io|unityads|admob|applovin|ironsource|facebook-sdk|"
                         r"sentry\.io|crashlytics)\b", re.I)


class GodotGamesTests(unittest.TestCase):
    def test_every_godot_game_is_wired_with_a_switch(self):
        slugs = sync.all_slugs()
        self.assertGreaterEqual(len(slugs), 125, "the game list looks wrong")
        broken = {slug: found for slug in slugs if (found := sync.problems(slug) + sync.apple_problems(slug))}
        self.assertEqual(broken, {}, "run tools/sync_foundry_telemetry.py and add the Settings switch")

    def test_web_presets_never_ship_the_key(self):
        for presets in sorted((ROOT / "games").glob("*/export_presets.cfg")):
            for _start, _end, body in sync.preset_sections(presets.read_text(encoding="utf-8")):
                if 'platform="Web"' in body:
                    self.assertNotIn("telemetry.cfg", body, presets.parent.name)

    def test_no_third_party_analytics_sdks_in_game_code(self):
        hits = []
        for path in sorted((ROOT / "games").rglob("*")):
            if path.suffix not in {".gd", ".cs", ".cfg", ".godot", ".json", ".gradle", ".xml"} or not path.is_file():
                continue
            if {"Library", "node_modules", ".godot", "docs", "research", "i18n", "Locales", "Tests", "tests"} & set(path.parts):
                continue
            if THIRD_PARTY.search(path.read_text(encoding="utf-8", errors="replace")):
                hits.append(str(path.relative_to(ROOT)))
        self.assertEqual(hits, [])

    def test_config_files_with_keys_are_never_tracked(self):
        tracked = subprocess.run(["git", "ls-files", "games/*/telemetry.cfg", "games/*/Assets/Resources/EvergroveTelemetry.json"],
                                 cwd=ROOT, capture_output=True, text=True, encoding="utf-8", check=True).stdout.split()
        self.assertEqual(tracked, [])

    def test_store_privacy_disclosures_match_r4(self):
        store_files = sorted((ROOT / "games").glob("*/docs/store/en-US.json"))
        self.assertGreaterEqual(len(store_files), 117, "the store metadata list looks wrong")
        broken = {}
        for path in store_files:
            data = json.loads(path.read_text(encoding="utf-8"))
            privacy = str(data.get("release_decisions", {}).get("privacy_and_data_safety", ""))
            missing = [phrase for phrase in qa_checks.PRIVACY_MUST_SAY if phrase not in privacy]
            has_no_data_claim = bool(re.search(r"no data collected|data not collected", privacy, re.I))
            if missing or has_no_data_claim:
                broken[path.parent.parent.parent.name] = missing or ["remove the no-data claim"]
        self.assertEqual(broken, {}, "update release_decisions.privacy_and_data_safety to match qa_checks R4")

    def test_all_store_descriptions_disclose_telemetry(self):
        store_files = sorted((ROOT / "games").glob("*/docs/store/en-US.json"))
        self.assertGreaterEqual(len(store_files), 117, "the store metadata list looks wrong")
        missing = []
        for store_path in store_files:
            slug = store_path.parents[2].name
            data = json.loads(store_path.read_text(encoding="utf-8"))
            for plat, desc_key in (("apple", "description"), ("google_play", "full_description")):
                raw = str(data.get(plat, {}).get(desc_key, ""))
                if not raw:
                    continue
                desc = raw.lower()
                if not ("usage statistics" in desc or "usage data" in desc or "anonymous" in desc):
                    missing.append(f"{slug}:{plat}.{desc_key}")
        self.assertEqual(missing, [], "store descriptions must disclose anonymous usage statistics per docs/TELEMETRY.md")

    def test_no_store_copy_denies_telemetry_or_network_requests(self):
        denied = re.compile(
            r"makes no network requests|no network requests|sends no data|"
            r"no data is collected|no data collected|does not collect",
            re.I,
        )
        hits = []
        for store_path in sorted((ROOT / "games").glob("*/docs/store/en-US.json")):
            slug = store_path.parents[2].name
            data = json.loads(store_path.read_text(encoding="utf-8"))
            ap = data.get("apple") or {}
            gp = data.get("google_play") or {}
            fields = [
                ("apple.description", ap.get("description")),
                ("apple.promotional_text", ap.get("promotional_text")),
                ("apple.review_notes", ap.get("review_notes")),
                ("google_play.short_description", gp.get("short_description")),
                ("google_play.full_description", gp.get("full_description")),
            ]
            for rk, rv in (ap.get("review_items") or {}).items():
                fields.append((f"apple.review_items.{rk}", rv))
            for fname, val in fields:
                match = denied.search(str(val or ""))
                if match:
                    hits.append(f"{slug}:{fname} ({match.group(0)!r})")
        self.assertEqual(hits, [], "store copy must not deny telemetry or network requests")


class MosseloraTests(unittest.TestCase):
    GAME = ROOT / "games" / "evergrove"

    def code(self) -> str:
        return "\n".join(p.read_text(encoding="utf-8") for p in sorted((self.GAME / "Assets").rglob("*.cs")))

    def test_client_is_compiled_into_default_builds(self):
        code = self.code()
        self.assertIn("/v1/ingest", code, "Mosselora's first-party telemetry client is missing")
        self.assertNotRegex(code, r"#if\s+EVERGROVE_TELEMETRY", "config decides, not a scripting define")

    def test_settings_switch_exists(self):
        # Settings reads the switch label by key; every locale file must translate it.
        code = self.code()
        self.assertIn('GameLocalization.Text("telemetry_switch")', code)
        self.assertIn("Share anonymous usage statistics", code)  # English default lives in the C# table
        locales = sorted((self.GAME / "Assets" / "Resources" / "Evergrove" / "Locales").glob("*.json"))
        self.assertGreaterEqual(len(locales), 28)
        missing = [p.name for p in locales if '"telemetry_switch"' not in p.read_text(encoding="utf-8")]
        self.assertEqual(missing, [], "the switch label needs a translation in every locale")

if __name__ == "__main__":
    unittest.main()
