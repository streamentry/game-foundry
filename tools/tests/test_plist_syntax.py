"""Verify all tracked plist and XML files parse cleanly."""
from __future__ import annotations

import plistlib
import subprocess
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class PlistAndXmlSyntaxTests(unittest.TestCase):
    def test_all_tracked_plist_files_parse(self) -> None:
        out = subprocess.check_output(
            ["git", "-C", str(ROOT), "ls-files", "*.plist"],
            text=True, encoding="utf-8",
        )
        files = [line for line in out.splitlines() if line.strip()]
        self.assertGreaterEqual(len(files), 579)
        invalid: list[str] = []
        for rel in files:
            path = ROOT / rel
            if not path.is_file():
                continue
            try:
                data = plistlib.loads(path.read_bytes())
                if not isinstance(data, dict):
                    invalid.append(f"{rel}: root must be dict, got {type(data).__name__}")
            except (plistlib.InvalidFileException, ET.ParseError, ValueError) as exc:
                invalid.append(f"{rel}: {exc}")
        self.assertEqual(invalid, [], f"Invalid plist files: {invalid[:10]}")

    def test_all_tracked_xml_files_parse(self) -> None:
        out = subprocess.check_output(
            ["git", "-C", str(ROOT), "ls-files", "*.xml"],
            text=True, encoding="utf-8",
        )
        files = [line for line in out.splitlines() if line.strip()]
        self.assertGreaterEqual(len(files), 4)
        invalid: list[str] = []
        for rel in files:
            path = ROOT / rel
            if not path.is_file():
                continue
            try:
                ET.parse(path)
            except ET.ParseError as exc:
                invalid.append(f"{rel}: {exc}")
        self.assertEqual(invalid, [], f"Invalid XML files: {invalid[:10]}")


if __name__ == "__main__":
    unittest.main()
