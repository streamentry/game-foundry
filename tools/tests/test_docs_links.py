"""Verify local Markdown links in root docs and docs/ resolve to existing files."""
from __future__ import annotations

import re
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LINK_RE = re.compile(r"\[[^\]]*\]\(([^)]+)\)")
SKIP_PREFIXES = ("http://", "https://", "mailto:", "#", "file://", "res://")


def find_broken_local_links(root: Path) -> list[tuple[str, str]]:
    broken: list[tuple[str, str]] = []
    md_files = sorted(root.glob("*.md")) + sorted((root / "docs").rglob("*.md"))
    for md in md_files:
        text = md.read_text(encoding="utf-8", errors="ignore")
        for match in LINK_RE.finditer(text):
            target = match.group(1).strip().split()[0].strip("<>")
            if target.startswith(SKIP_PREFIXES):
                continue
            path_part = target.split("#", 1)[0]
            if not path_part:
                continue
            resolved = (md.parent / path_part).resolve()
            if not resolved.exists():
                broken.append((str(md.relative_to(root)).replace("\\", "/"), target))
    return broken


class DocsLinksTests(unittest.TestCase):
    def test_root_and_docs_have_no_broken_local_links(self):
        broken = find_broken_local_links(ROOT)
        self.assertEqual(broken, [], f"Broken local markdown links: {broken}")

    def test_detects_broken_relative_link_and_ignores_external(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "docs").mkdir()
            (root / "docs/real.md").write_text("# Real\n", encoding="utf-8")
            (root / "README.md").write_text(
                "[ok](docs/real.md) [ext](https://example.com) [anchor](#top) [bad](docs/missing.md)\n",
                encoding="utf-8",
            )
            self.assertEqual(find_broken_local_links(root), [("README.md", "docs/missing.md")])


if __name__ == "__main__":
    unittest.main()
