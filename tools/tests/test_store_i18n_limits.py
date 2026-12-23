import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class StoreI18nLimitsTests(unittest.TestCase):
    def test_all_localized_store_files_pass_platform_limits(self):
        files = sorted((ROOT / "games").glob("*/docs/store/i18n/*.json"))
        self.assertGreater(len(files), 4000)
        issues = []
        for path in files:
            slug = path.parents[3].name
            data = json.loads(path.read_text(encoding="utf-8"))
            kw = data.get("keywords") or ""
            if kw:
                if len(kw.encode("utf-8")) > 100:
                    issues.append(f"{slug}/{path.name}: keywords > 100 UTF-8 bytes")
                parts = [p.strip().casefold() for p in kw.split(",") if p.strip()]
                if len(parts) != len(set(parts)):
                    issues.append(f"{slug}/{path.name}: duplicate keyword phrase")
            if len(data.get("subtitle") or "") > 30:
                issues.append(f"{slug}/{path.name}: subtitle > 30 chars")
            if len(data.get("short_description") or "") > 80:
                issues.append(f"{slug}/{path.name}: short_description > 80 chars")
            if len(data.get("description") or "") > 4000:
                issues.append(f"{slug}/{path.name}: description > 4000 chars")
        self.assertEqual(issues, [])


if __name__ == "__main__":
    unittest.main()
