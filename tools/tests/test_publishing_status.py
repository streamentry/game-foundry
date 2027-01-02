import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

REQUIRED_KEYS = {
    "build",
    "bundle_id",
    "commit",
    "demand_validated",
    "product",
    "stage",
    "stores",
    "type",
    "updated_at",
    "version",
}
ALLOWED_STAGES = {"draft", "built", "uploaded", "submitted", "live", "rejected", "retired"}
ALLOWED_STORE_STATUSES = {
    "not_started",
    "not_submitted",
    "blocked",
    "built",
    "uploaded",
    "submitted",
    "in_review",
    "live",
    "rejected",
    "removed",
}


class PublishingStatusTests(unittest.TestCase):
    def test_all_publishing_status_files_are_valid_and_match_store_masters(self):
        files = sorted((ROOT / "games").glob("*/publishing_status.json"))
        self.assertGreaterEqual(len(files), 49)
        issues = []
        for path in files:
            slug = path.parent.name
            data = json.loads(path.read_text(encoding="utf-8"))
            missing = REQUIRED_KEYS - set(data.keys())
            if missing:
                issues.append(f"{slug}: missing keys {sorted(missing)}")
            if data.get("type") != "game":
                issues.append(f"{slug}: unexpected type {data.get('type')!r}")
            if data.get("stage") not in ALLOWED_STAGES:
                issues.append(f"{slug}: unexpected stage {data.get('stage')!r}")
            if not isinstance(data.get("demand_validated"), bool):
                issues.append(f"{slug}: demand_validated must be bool")
            updated_at = data.get("updated_at")
            if not isinstance(updated_at, str) or not re.match(r"^\d{4}-\d{2}-\d{2}", updated_at):
                issues.append(f"{slug}: updated_at must start with YYYY-MM-DD, got {updated_at!r}")
            version = data.get("version")
            if not isinstance(version, str) or not version.strip():
                issues.append(f"{slug}: version must be a non-empty string, got {version!r}")
            build = data.get("build")
            if not (isinstance(build, int) or (isinstance(build, str) and build.strip())):
                issues.append(f"{slug}: build must be an int or non-empty string, got {build!r}")
            product = data.get("product")
            if not isinstance(product, str) or not product.strip():
                issues.append(f"{slug}: product must be a non-empty string, got {product!r}")
            bundle_id = data.get("bundle_id")
            if not isinstance(bundle_id, str) or not bundle_id.startswith("com.streamentry."):
                issues.append(f"{slug}: bundle_id must start with com.streamentry., got {bundle_id!r}")
            commit = data.get("commit")
            if commit is not None and (not isinstance(commit, str) or not re.match(r"^[0-9a-fA-F]{7,40}$", commit)):
                issues.append(f"{slug}: commit must be null or 7-40 hex SHA, got {commit!r}")
            stores = data.get("stores")
            if not isinstance(stores, dict):
                issues.append(f"{slug}: stores must be an object")
            else:
                for store_name in ("app_store", "google_play"):
                    entry = stores.get(store_name)
                    if not isinstance(entry, dict):
                        issues.append(f"{slug}: missing stores.{store_name}")
                        continue
                    status = entry.get("status")
                    published = entry.get("published")
                    if status not in ALLOWED_STORE_STATUSES:
                        issues.append(f"{slug}: unexpected stores.{store_name}.status {status!r}")
                    if not isinstance(published, bool):
                        issues.append(f"{slug}: stores.{store_name}.published must be bool")
                    if status == "live" and published is not True:
                        issues.append(f"{slug}: stores.{store_name} is live but published is not true")
            en_path = path.parent / "docs/store/en-US.json"
            if en_path.exists():
                en = json.loads(en_path.read_text(encoding="utf-8"))
                en_bid = (en.get("release_decisions") or {}).get("bundle_id")
                if en_bid and data.get("bundle_id") != en_bid:
                    issues.append(
                        f"{slug}: bundle_id {data.get('bundle_id')!r} != en-US.json {en_bid!r}"
                    )
        self.assertEqual(issues, [])


if __name__ == "__main__":
    unittest.main()
