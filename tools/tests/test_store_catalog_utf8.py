"""tools/store_catalog/*.py must pass encoding='utf-8' on text I/O so non-ASCII copy works on Windows."""
from __future__ import annotations

import ast
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STORE_CATALOG_DIR = ROOT / "tools" / "store_catalog"


class StoreCatalogUtf8Tests(unittest.TestCase):
    def test_all_store_catalog_scripts_specify_utf8_for_text_io(self) -> None:
        scripts = sorted(STORE_CATALOG_DIR.glob("*.py"))
        self.assertGreaterEqual(len(scripts), 71)
        issues: list[str] = []
        for path in scripts:
            tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
            for node in ast.walk(tree):
                if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute):
                    if node.func.attr in ("read_text", "write_text"):
                        has_utf8 = any(
                            kw.arg == "encoding"
                            and isinstance(kw.value, ast.Constant)
                            and kw.value.value == "utf-8"
                            for kw in node.keywords
                        )
                        if not has_utf8:
                            issues.append(f"{path.name}:{node.lineno}: {node.func.attr}() missing encoding='utf-8'")
        self.assertEqual(issues, [], f"Missing explicit UTF-8 encoding: {issues}")


if __name__ == "__main__":
    unittest.main()
