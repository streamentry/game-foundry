import sys
import types
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

try:
    import jwt  # noqa: F401
except ImportError:
    # asc_client only needs jwt to sign real requests; these tests never send one.
    sys.modules["jwt"] = types.ModuleType("jwt")

import asc_declarations  # noqa: E402


class ReleaseTypeTests(unittest.TestCase):
    def test_declarations_set_automatic_release(self):
        versions = {"data": [{"id": "v1", "attributes": {"appStoreState": "PREPARE_FOR_SUBMISSION"}}]}
        with mock.patch.object(asc_declarations.asc, "get", return_value=versions), \
                mock.patch.object(asc_declarations.asc, "request", return_value={"data": {"id": "d1"}}), \
                mock.patch.object(asc_declarations.asc, "patch") as patch:
            asc_declarations.set_release_and_review("app1", {})
        patch.assert_any_call("appStoreVersions", "/v1/appStoreVersions/v1", "v1",
                              {"releaseType": "AFTER_APPROVAL"})

    def test_no_store_catalog_script_sets_manual_release_type(self):
        hits = []
        for py in sorted((ROOT / "tools" / "store_catalog").glob("*.py")):
            text = py.read_text(encoding="utf-8")
            if '"releaseType": "MANUAL"' in text or "'releaseType': 'MANUAL'" in text:
                hits.append(py.name)
        self.assertEqual(hits, [])

    def test_store_masters_never_request_manual_or_unset_release(self):
        import json
        bad = []
        forbidden = {"manual", "not requested", "not decided"}
        for mp in sorted((ROOT / "games").glob("*/docs/store/en-US.json")):
            if mp.parents[2].name == "evergrove":
                continue
            with mp.open(encoding="utf-8") as fh:
                data = json.load(fh)
            val = str((data.get("release_decisions") or {}).get("automatic_release") or "").strip().lower()
            if val in forbidden:
                bad.append(f"{mp.parents[2].name}: {val!r}")
        self.assertEqual(bad, [])

    def test_store_master_generator_defaults_to_after_approval(self):
        src = (ROOT / "tools" / "brand" / "store_master.py").read_text(encoding="utf-8")
        self.assertIn('prev_rel.get("automatic_release", "AFTER_APPROVAL")', src)
        self.assertNotIn('prev_rel.get("automatic_release", "not requested")', src)


if __name__ == "__main__":
    unittest.main()
