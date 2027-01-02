"""Verify tracked UTF-8 CSV files parse with consistent column counts."""
from __future__ import annotations

import csv
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EXTERNAL_UTF16_EXPORTS = {
    "docs/keywords/math-games.csv",
    "docs/keywords/tangram.csv",
}


class CsvSyntaxTests(unittest.TestCase):
    def test_all_tracked_utf8_csv_files_have_consistent_columns(self) -> None:
        out = subprocess.check_output(
            ["git", "-C", str(ROOT), "ls-files", "*.csv"],
            text=True, encoding="utf-8",
        )
        files = [
            line
            for line in out.splitlines()
            if line.strip() and line not in EXTERNAL_UTF16_EXPORTS
        ]
        self.assertGreaterEqual(len(files), 112)
        issues: list[str] = []
        for rel in files:
            path = ROOT / rel
            if not path.is_file():
                continue
            try:
                with path.open(encoding="utf-8-sig", newline="") as handle:
                    rows = list(csv.reader(handle))
            except (UnicodeDecodeError, csv.Error) as exc:
                issues.append(f"{rel}: {exc}")
                continue
            if not rows:
                continue
            expected = len(rows[0])
            for idx, row in enumerate(rows[1:], start=2):
                if row and len(row) != expected:
                    issues.append(f"{rel}:{idx}: {len(row)} columns != header {expected}")
                    break
        self.assertEqual(issues, [], f"Malformed CSV files: {issues[:10]}")

    def test_utf16_keyword_exports_are_valid_tsv(self) -> None:
        issues: list[str] = []
        for rel in sorted(EXTERNAL_UTF16_EXPORTS):
            path = ROOT / rel
            if not path.is_file():
                issues.append(f"{rel}: missing file")
                continue
            try:
                text = path.read_text(encoding="utf-16")
            except UnicodeError as exc:
                issues.append(f"{rel}: invalid UTF-16: {exc}")
                continue
            rows = [r for r in csv.reader(text.splitlines(), delimiter="\t") if r]
            if len(rows) < 4:
                issues.append(f"{rel}: expected header + data rows, got {len(rows)}")
                continue
            header_cols = len(rows[2])
            if header_cols < 2:
                issues.append(f"{rel}: expected tab-delimited header on row 3, got {header_cols} col(s)")
                continue
            for idx, row in enumerate(rows[3:], start=4):
                if len(row) != header_cols:
                    issues.append(f"{rel}:{idx}: {len(row)} columns != header {header_cols}")
                    break
        self.assertEqual(issues, [], f"Malformed UTF-16 TSV exports: {issues}")


if __name__ == "__main__":
    unittest.main()
