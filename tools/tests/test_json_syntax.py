"""Verify all tracked JSON files parse cleanly."""
from __future__ import annotations

import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class JsonSyntaxTests(unittest.TestCase):
    def test_all_tracked_json_files_parse(self) -> None:
        out = subprocess.check_output(
            ["git", "-C", str(ROOT), "ls-files", "*.json"],
            text=True, encoding="utf-8",
        )
        files = [line for line in out.splitlines() if line.strip()]
        self.assertGreaterEqual(len(files), 10207)
        invalid: list[str] = []
        for rel in files:
            path = ROOT / rel
            if not path.is_file():
                continue
            try:
                json.loads(path.read_text(encoding="utf-8"))
            except (UnicodeDecodeError, json.JSONDecodeError) as exc:
                invalid.append(f"{rel}: {exc}")
        self.assertEqual(invalid, [], f"Invalid JSON files: {invalid[:10]}")


if __name__ == "__main__":
    unittest.main()
