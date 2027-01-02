"""Offline tests for tools/store_catalog/check_i18n.py."""
from __future__ import annotations

import io
import json
import os
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import check_i18n  # noqa: E402


def _write_locale_map(root: Path, locales: list[str]) -> None:
    target = root / "store" / "metadata" / "store-locales.json"
    target.parent.mkdir(parents=True, exist_ok=True)
    data = {"_note": "test map", **{loc: {"apple": [loc], "play": [loc]} for loc in locales}}
    target.write_text(json.dumps(data), encoding="utf-8")


def _write_listing(root: Path, slug: str, lang: str, payload: object) -> None:
    target = root / "games" / slug / "docs" / "store" / "i18n" / f"{lang}.json"
    target.parent.mkdir(parents=True, exist_ok=True)
    if isinstance(payload, str):
        target.write_text(payload, encoding="utf-8")
    else:
        target.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")


def _valid_listing() -> dict[str, str]:
    return {
        "subtitle": "Calm puzzle board",
        "keywords": "puzzle,board,logic",
        "short_description": "Play calm logic puzzles offline.",
        "description": "A quiet puzzle board for offline play.",
    }


class CheckI18nTests(unittest.TestCase):
    def test_works_outside_repo_root_and_passes_valid_listing(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "repo"
            other = Path(tmp) / "elsewhere"
            other.mkdir()
            _write_locale_map(root, ["fr", "ja"])
            _write_listing(root, "demo", "fr", _valid_listing())

            old_cwd = Path.cwd()
            try:
                os.chdir(other)
                out = io.StringIO()
                with redirect_stdout(out):
                    rc = check_i18n.main([], root=root)
            finally:
                os.chdir(old_cwd)

        self.assertEqual(rc, 0)
        self.assertEqual(out.getvalue().strip(), "checked 1 files, 0 problems")

    def test_flags_unknown_locale_utf8_byte_limit_non_object_and_optional_limit(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write_locale_map(root, ["fr", "ja"])
            _write_listing(root, "demo", "zz", _valid_listing())
            bad_kw = _valid_listing()
            bad_kw["keywords"] = "あ" * 34  # 34 chars, 102 UTF-8 bytes
            bad_kw["promotional_text"] = "x" * 171
            _write_listing(root, "demo", "ja", bad_kw)
            _write_listing(root, "demo", "fr", "[]")

            n, bad = check_i18n.check(root)

        self.assertEqual(n, 3)
        self.assertIn("games/demo/docs/store/i18n/zz.json: zz is not a language of store/metadata/store-locales.json", bad)
        self.assertTrue(any("ja.json: keywords too long (34 chars / 102 bytes)" in msg for msg in bad))
        self.assertTrue(any("ja.json: promotional_text invalid or too long" in msg for msg in bad))
        self.assertIn("games/demo/docs/store/i18n/fr.json: invalid JSON object", bad)

    def test_lang_filter_and_invalid_json_syntax(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            _write_locale_map(root, ["fr", "de"])
            _write_listing(root, "demo", "fr", "{broken")
            _write_listing(root, "demo", "de", _valid_listing())

            n, bad = check_i18n.check(root, {"fr"})

        self.assertEqual(n, 1)
        self.assertEqual(len(bad), 1)
        self.assertIn("games/demo/docs/store/i18n/fr.json: invalid JSON", bad[0])


if __name__ == "__main__":
    unittest.main()
