"""Verify tracked Godot source, scene, and config files are valid UTF-8 with expected headers."""
from __future__ import annotations

import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _tracked(pattern: str) -> list[str]:
    out = subprocess.check_output(
        ["git", "-C", str(ROOT), "ls-files", pattern],
        text=True, encoding="utf-8",
    )
    return [line for line in out.splitlines() if line.strip()]


class GodotFileEncodingTests(unittest.TestCase):
    def test_tracked_cfg_files_are_utf8_with_ini_sections(self) -> None:
        files = _tracked("*.cfg")
        self.assertGreaterEqual(len(files), 192)
        issues: list[str] = []
        for rel in files:
            path = ROOT / rel
            if not path.is_file():
                continue
            try:
                text = path.read_text(encoding="utf-8")
            except UnicodeDecodeError as exc:
                issues.append(f"{rel}: {exc}")
                continue
            if not any(ln.strip().startswith("[") and ln.strip().endswith("]") for ln in text.splitlines()):
                issues.append(f"{rel}: missing INI section header")
        self.assertEqual(issues, [], f"Invalid .cfg files: {issues[:10]}")

    def test_tracked_tscn_files_are_utf8_with_gd_scene_header(self) -> None:
        files = _tracked("*.tscn")
        self.assertGreaterEqual(len(files), 125)
        issues: list[str] = []
        for rel in files:
            path = ROOT / rel
            if not path.is_file():
                continue
            try:
                text = path.read_text(encoding="utf-8")
            except UnicodeDecodeError as exc:
                issues.append(f"{rel}: {exc}")
                continue
            if "[gd_scene" not in text:
                issues.append(f"{rel}: missing [gd_scene header")
        self.assertEqual(issues, [], f"Invalid .tscn files: {issues[:10]}")

    def test_tracked_tres_files_are_utf8_with_gd_resource_header(self) -> None:
        files = _tracked("*.tres")
        self.assertGreaterEqual(len(files), 43)
        issues: list[str] = []
        for rel in files:
            path = ROOT / rel
            if not path.is_file():
                continue
            try:
                text = path.read_text(encoding="utf-8")
            except UnicodeDecodeError as exc:
                issues.append(f"{rel}: {exc}")
                continue
            if "[gd_resource" not in text:
                issues.append(f"{rel}: missing [gd_resource header")
        self.assertEqual(issues, [], f"Invalid .tres files: {issues[:10]}")

    def test_tracked_gd_files_are_valid_utf8(self) -> None:
        files = _tracked("*.gd")
        self.assertGreaterEqual(len(files), 6752)
        issues: list[str] = []
        for rel in files:
            path = ROOT / rel
            if not path.is_file():
                continue
            try:
                path.read_text(encoding="utf-8")
            except UnicodeDecodeError as exc:
                issues.append(f"{rel}: {exc}")
        self.assertEqual(issues, [], f"Invalid UTF-8 .gd files: {issues[:10]}")


if __name__ == "__main__":
    unittest.main()
