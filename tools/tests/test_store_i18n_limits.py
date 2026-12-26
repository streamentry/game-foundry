import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class StoreI18nLimitsTests(unittest.TestCase):
    def test_all_localized_store_files_pass_platform_limits(self):
        files = sorted((ROOT / "games").glob("*/docs/store/i18n/*.json"))
        self.assertGreaterEqual(len(files), 4898)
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
            norm_name = str(data.get("name") or "").strip().casefold()
            norm_sub = str(data.get("subtitle") or "").strip().casefold()
            if norm_name and norm_sub and norm_name == norm_sub:
                issues.append(f"{slug}/{path.name}: subtitle duplicates name")
            for single_line_key in ("name", "title", "subtitle", "keywords", "short_description"):
                val = data.get(single_line_key)
                if isinstance(val, str) and any(ord(ch) < 32 or ord(ch) == 127 for ch in val):
                    issues.append(f"{slug}/{path.name}: control char in {single_line_key}")
        self.assertEqual(issues, [])

    def test_all_en_us_store_masters_keywords_pass_hygiene(self):
        files = sorted((ROOT / "games").glob("*/docs/store/en-US.json"))
        self.assertGreaterEqual(len(files), 93)
        issues = []
        for path in files:
            slug = path.parents[2].name
            data = json.loads(path.read_text(encoding="utf-8"))
            kw = (data.get("apple") or {}).get("keywords") or ""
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


if __name__ == "__main__":
    unittest.main()
