"""Verify all tracked Python files parse cleanly."""
from __future__ import annotations

import ast
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class PythonSyntaxTests(unittest.TestCase):
    def test_all_tracked_python_files_parse(self) -> None:
        out = subprocess.check_output(
            ["git", "-C", str(ROOT), "ls-files", "*.py"],
            text=True, encoding="utf-8",
        )
        files = [line for line in out.splitlines() if line.strip()]
        self.assertGreaterEqual(len(files), 583)
        invalid: list[str] = []
        for rel in files:
            path = ROOT / rel
            if not path.is_file():
                continue
            try:
                ast.parse(path.read_text(encoding="utf-8"), filename=rel)
            except (UnicodeDecodeError, SyntaxError) as exc:
                invalid.append(f"{rel}: {exc}")
        self.assertEqual(invalid, [], f"Invalid Python files: {invalid[:10]}")


if __name__ == "__main__":
    unittest.main()
