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


if __name__ == "__main__":
    unittest.main()
