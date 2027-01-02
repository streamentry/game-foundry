"""tools/**/*.py must pass explicit encoding='utf-8' on text I/O so non-ASCII copy works on Windows."""
from __future__ import annotations

import ast
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CHECK_DIRS = (
    ROOT / "tools",
    ROOT / "tools" / "analytics",
    ROOT / "tools" / "browser_trio",
    ROOT / "tools" / "templates_2d",
    ROOT / "tools" / "tests",
)
# External keyword exports read by test_csv_syntax.py are UTF-16 TSV files.
ALLOWED_ENCODINGS: dict[str, set[str]] = {
    "tools/tests/test_csv_syntax.py": {"utf-8", "utf-16"},
}
NON_TEXT_OPEN_MODULES = {"Image", "wave", "tarfile", "zipfile", "gzip"}


def _encoding_value(node: ast.Call) -> str | None:
    for kw in node.keywords:
        if kw.arg == "encoding" and isinstance(kw.value, ast.Constant) and isinstance(kw.value.value, str):
            return kw.value.value
    return None


def _is_binary_open(node: ast.Call) -> bool:
    mode_node = None
    if isinstance(node.func, ast.Name) and len(node.args) >= 2:
        mode_node = node.args[1]
    elif isinstance(node.func, ast.Attribute) and len(node.args) >= 1:
        mode_node = node.args[0]
    for kw in node.keywords:
        if kw.arg == "mode":
            mode_node = kw.value
    return isinstance(mode_node, ast.Constant) and isinstance(mode_node.value, str) and "b" in mode_node.value


class ToolsUtf8Tests(unittest.TestCase):
    def test_all_tool_scripts_specify_utf8_for_text_io(self) -> None:
        scripts = sorted(
            {
                *(p for folder in CHECK_DIRS for p in folder.glob("*.py")),
                *(ROOT / "tools" / "levelgen").rglob("*.py"),
            }
        )
        self.assertGreaterEqual(len(scripts), 166)
        issues: list[str] = []
        for path in scripts:
            rel = path.relative_to(ROOT).as_posix()
            allowed = ALLOWED_ENCODINGS.get(rel, {"utf-8"})
            tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
            for node in ast.walk(tree):
                if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute):
                    if node.func.attr in ("read_text", "write_text"):
                        if _encoding_value(node) not in allowed:
                            issues.append(f"{rel}:{node.lineno}: {node.func.attr}() missing encoding='utf-8'")
        self.assertEqual(issues, [], f"Missing explicit UTF-8 encoding: {issues}")

    def test_all_tool_scripts_specify_utf8_for_text_open(self) -> None:
        scripts = sorted((ROOT / "tools").rglob("*.py"))
        self.assertGreaterEqual(len(scripts), 242)
        issues: list[str] = []
        for path in scripts:
            rel = path.relative_to(ROOT).as_posix()
            allowed = ALLOWED_ENCODINGS.get(rel, {"utf-8"})
            tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
            for node in ast.walk(tree):
                if not isinstance(node, ast.Call):
                    continue
                is_builtin_open = isinstance(node.func, ast.Name) and node.func.id == "open"
                is_method_open = (
                    isinstance(node.func, ast.Attribute)
                    and node.func.attr == "open"
                    and not (
                        isinstance(node.func.value, ast.Name)
                        and node.func.value.id in NON_TEXT_OPEN_MODULES
                    )
                )
                if not (is_builtin_open or is_method_open) or _is_binary_open(node):
                    continue
                if _encoding_value(node) not in (allowed | {"utf-8-sig"}):
                    issues.append(f"{rel}:{node.lineno}: open() missing explicit UTF-8 encoding")
        self.assertEqual(issues, [], f"Missing explicit UTF-8 encoding on open(): {issues}")

    def test_all_tool_scripts_specify_utf8_for_subprocess_text(self) -> None:
        scripts = sorted((ROOT / "tools").rglob("*.py"))
        self.assertGreaterEqual(len(scripts), 242)
        issues: list[str] = []
        for path in scripts:
            rel = path.relative_to(ROOT).as_posix()
            tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
            for node in ast.walk(tree):
                if (
                    isinstance(node, ast.Call)
                    and isinstance(node.func, ast.Attribute)
                    and node.func.attr in ("run", "check_output", "Popen")
                    and isinstance(node.func.value, ast.Name)
                    and node.func.value.id == "subprocess"
                ):
                    is_text = any(
                        kw.arg in ("text", "universal_newlines")
                        and isinstance(kw.value, ast.Constant)
                        and kw.value.value is True
                        for kw in node.keywords
                    )
                    if is_text and _encoding_value(node) != "utf-8":
                        issues.append(f"{rel}:{node.lineno}: subprocess.{node.func.attr}(text=True) missing encoding='utf-8'")
        self.assertEqual(issues, [], f"Missing explicit UTF-8 encoding on subprocess: {issues}")


if __name__ == "__main__":
    unittest.main()
