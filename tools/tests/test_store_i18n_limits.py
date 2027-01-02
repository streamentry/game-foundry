import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class StoreI18nLimitsTests(unittest.TestCase):
    def test_all_localized_store_files_pass_platform_limits(self):
        files = sorted((ROOT / "games").glob("*/docs/store/i18n/*.json"))
        self.assertGreaterEqual(len(files), 6115)
        issues = []
        for path in files:
            slug = path.parents[3].name
            data = json.loads(path.read_text(encoding="utf-8"))
            kw = data.get("keywords") or ""
            if kw:
                if len(kw.encode("utf-8")) > 100:
                    issues.append(f"{slug}/{path.name}: keywords > 100 UTF-8 bytes")
                if kw.startswith(",") or kw.endswith(",") or ",," in kw or kw != kw.strip():
                    issues.append(f"{slug}/{path.name}: malformed keyword separator")
                if ", " in kw:
                    issues.append(f"{slug}/{path.name}: space after comma in keywords")
                parts = [p.strip().casefold() for p in kw.split(",") if p.strip()]
                if len(parts) != len(set(parts)):
                    issues.append(f"{slug}/{path.name}: duplicate keyword phrase")
            if len(data.get("name") or "") > 30:
                issues.append(f"{slug}/{path.name}: name > 30 chars")
            if len(data.get("title") or "") > 30:
                issues.append(f"{slug}/{path.name}: title > 30 chars")
            if len(data.get("subtitle") or "") > 30:
                issues.append(f"{slug}/{path.name}: subtitle > 30 chars")
            if len(data.get("promotional_text") or "") > 170:
                issues.append(f"{slug}/{path.name}: promotional_text > 170 chars")
            if len(data.get("short_description") or "") > 80:
                issues.append(f"{slug}/{path.name}: short_description > 80 chars")
            if len(data.get("description") or "") > 4000:
                issues.append(f"{slug}/{path.name}: description > 4000 chars")
            if len(data.get("release_notes") or "") > 4000:
                issues.append(f"{slug}/{path.name}: release_notes > 4000 chars")
            for required_key in (
                "name",
                "title",
                "subtitle",
                "promotional_text",
                "short_description",
                "description",
                "release_notes",
            ):
                if required_key in data and not str(data[required_key] or "").strip():
                    issues.append(f"{slug}/{path.name}: empty {required_key}")
            for left, right in (
                ("subtitle", "name"),
                ("short_description", "title"),
                ("promotional_text", "subtitle"),
                ("description", "short_description"),
                ("description", "promotional_text"),
                ("release_notes", "description"),
            ):
                norm_left = str(data.get(left) or "").strip().casefold()
                norm_right = str(data.get(right) or "").strip().casefold()
                if norm_left and norm_right and norm_left == norm_right:
                    issues.append(f"{slug}/{path.name}: {left} duplicates {right}")
            for single_line_key in ("name", "title", "subtitle", "keywords", "short_description"):
                val = data.get(single_line_key)
                if isinstance(val, str) and any(ord(ch) < 32 or ord(ch) == 127 for ch in val):
                    issues.append(f"{slug}/{path.name}: control char in {single_line_key}")
        self.assertEqual(issues, [])

    def test_all_en_us_store_masters_keywords_pass_hygiene(self):
        files = sorted((ROOT / "games").glob("*/docs/store/en-US.json"))
        self.assertGreaterEqual(len(files), 117)
        issues = []
        for path in files:
            slug = path.parents[2].name
            data = json.loads(path.read_text(encoding="utf-8"))
            ap = data.get("apple") or {}
            gp = data.get("google_play") or {}
            for key, lim in (("name", 30), ("subtitle", 30), ("promotional_text", 170), ("description", 4000)):
                if len(ap.get(key) or "") > lim:
                    issues.append(f"{slug}/en-US.json: apple.{key} > {lim} chars")
            for key, lim in (("title", 30), ("short_description", 80), ("full_description", 4000)):
                if len(gp.get(key) or "") > lim:
                    issues.append(f"{slug}/en-US.json: google_play.{key} > {lim} chars")
            for sec_name, sec, req_keys in (
                ("apple", ap, ("name", "description")),
                ("google_play", gp, ("title", "short_description", "full_description")),
            ):
                for key in req_keys:
                    if not str(sec.get(key) or "").strip():
                        issues.append(f"{slug}/en-US.json: empty {sec_name}.{key}")
            for sec_name, sec, sl_keys in (
                ("apple", ap, ("name", "subtitle", "keywords")),
                ("google_play", gp, ("title", "short_description")),
            ):
                for key in sl_keys:
                    val = sec.get(key)
                    if isinstance(val, str) and any(ord(ch) < 32 or ord(ch) == 127 for ch in val):
                        issues.append(f"{slug}/en-US.json: control char in {sec_name}.{key}")
            for sec_name, sec, pairs in (
                (
                    "apple",
                    ap,
                    (
                        ("subtitle", "name"),
                        ("promotional_text", "subtitle"),
                        ("description", "promotional_text"),
                        ("description", "subtitle"),
                    ),
                ),
                (
                    "google_play",
                    gp,
                    (
                        ("short_description", "title"),
                        ("full_description", "short_description"),
                    ),
                ),
            ):
                for left, right in pairs:
                    lv = str(sec.get(left) or "").strip().casefold()
                    rv = str(sec.get(right) or "").strip().casefold()
                    if lv and rv and lv == rv:
                        issues.append(f"{slug}/en-US.json: {sec_name}.{left} duplicates {sec_name}.{right}")
            kw = ap.get("keywords") or ""
            if not kw:
                continue
            if len(kw.encode("utf-8")) > 100:
                issues.append(f"{slug}/en-US.json: keywords > 100 UTF-8 bytes")
            if kw.startswith(",") or kw.endswith(",") or ",," in kw or kw != kw.strip():
                issues.append(f"{slug}/en-US.json: malformed keyword separator")
            if ", " in kw:
                issues.append(f"{slug}/en-US.json: space after comma in keywords")
            parts = [p.strip().casefold() for p in kw.split(",") if p.strip()]
            if len(parts) != len(set(parts)):
                issues.append(f"{slug}/en-US.json: duplicate keyword phrase")
        self.assertEqual(issues, [])

    def test_every_translated_game_has_the_other_english_storefronts(self):
        # en.json feeds en-AU, en-CA and en-GB; without it those listings are silently skipped.
        missing = [d.parents[2].name for d in sorted((ROOT / "games").glob("*/docs/store/i18n"))
                   if any(d.glob("*.json")) and not (d / "en.json").exists()]
        self.assertEqual(missing, [])


if __name__ == "__main__":
    unittest.main()
