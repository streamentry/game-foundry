"""Validate exported App Store banners (AGENTS.md 2026-12-31) and asc_banners.py guards."""
from __future__ import annotations

import contextlib
import importlib.util
import io
import struct
import sys
import tempfile
import types
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
BANNERS_GLOB = "*/app-store-banners"
PNG_SIG = b"\x89PNG\r\n\x1a\n"


def read_png_header(path: Path) -> tuple[int, int, int, bool]:
    """Return (width, height, color_type, has_trns) without external dependencies."""
    data = path.read_bytes()
    if not data.startswith(PNG_SIG):
        raise AssertionError(f"{path}: not a valid PNG")
    pos = 8
    width = height = color_type = -1
    has_trns = False
    while pos + 8 <= len(data):
        length, chunk_type = struct.unpack(">I4s", data[pos:pos + 8])
        chunk_data = data[pos + 8:pos + 8 + length]
        if chunk_type == b"IHDR":
            if length < 10:
                raise AssertionError(f"{path}: truncated IHDR")
            width, height, _bit_depth, color_type = struct.unpack(">IIBB", chunk_data[:10])
        elif chunk_type == b"tRNS":
            has_trns = True
        elif chunk_type == b"IEND":
            break
        pos += 12 + length
    if width <= 0 or height <= 0:
        raise AssertionError(f"{path}: missing IHDR dimensions")
    return width, height, color_type, has_trns


def load_asc_banners(fake_asc: types.ModuleType, fake_pil: types.ModuleType):
    spec = importlib.util.spec_from_file_location(
        "asc_banners_under_test", ROOT / "tools/store_catalog/asc_banners.py"
    )
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    with mock.patch.dict(sys.modules, {"asc_client": fake_asc, "PIL": fake_pil}):
        spec.loader.exec_module(mod)
    return mod


class AppStoreBannersTests(unittest.TestCase):
    def test_all_exported_banners_match_apple_dimensions_and_have_no_alpha(self) -> None:
        banner_dirs = sorted((ROOT / "store/assets").glob(BANNERS_GLOB))
        self.assertGreaterEqual(len(banner_dirs), 43)
        issues: list[str] = []
        for folder in banner_dirs:
            slug = folder.parent.name
            headers = sorted(folder.glob("header-*.png"))
            searches = sorted(folder.glob("search-*.png"))
            if not headers:
                issues.append(f"{slug}: missing header-*.png")
            if not searches:
                issues.append(f"{slug}: missing search-*.png")
            for png in headers:
                w, h, ct, has_trns = read_png_header(png)
                if (w, h) != (3840, 1646):
                    issues.append(f"{slug}/{png.name}: expected 3840x1646, got {w}x{h}")
                if ct != 2 or has_trns:
                    issues.append(f"{slug}/{png.name}: must be opaque RGB PNG (ct={ct}, tRNS={has_trns})")
            for png in searches:
                w, h, ct, has_trns = read_png_header(png)
                if not (1920 <= w <= 3840 and 1280 <= h <= 2560 and w * 2 == h * 3):
                    issues.append(f"{slug}/{png.name}: expected 3:2 in 1920x1280..3840x2560, got {w}x{h}")
                if ct != 2 or has_trns:
                    issues.append(f"{slug}/{png.name}: must be opaque RGB PNG (ct={ct}, tRNS={has_trns})")
            for png in sorted(folder.glob("play-header-*.png")):
                w, h, ct, has_trns = read_png_header(png)
                if (w, h) != (1024, 500):
                    issues.append(f"{slug}/{png.name}: expected 1024x500, got {w}x{h}")
                if ct != 2 or has_trns:
                    issues.append(f"{slug}/{png.name}: must be opaque RGB PNG (ct={ct}, tRNS={has_trns})")
        self.assertEqual(issues, [], f"App Store banner issues: {issues}")

    def test_asc_banners_cli_and_guards(self) -> None:
        calls: list[tuple[str, str]] = []

        class FakeImageCtx:
            format = "PNG"
            mode = "RGB"
            info: dict = {}

            def __enter__(self):
                return self

            def __exit__(self, *_args):
                return False

        fake_pil = types.ModuleType("PIL")
        fake_image_mod = types.ModuleType("PIL.Image")
        fake_image_mod.open = lambda _path: FakeImageCtx()  # type: ignore[attr-defined]
        fake_pil.Image = fake_image_mod  # type: ignore[attr-defined]

        fake_asc = types.ModuleType("asc_client")

        def fake_get(path: str) -> dict:
            calls.append(("GET", path))
            if path.endswith("/assetLibrary"):
                return {"data": {"id": "lib-1"}}
            return {"data": []}

        def fake_post(rtype: str, path: str, attrs: dict, rels: dict) -> dict:
            calls.append(("POST", path))
            return {"data": {"id": "img-new", "attributes": {"uploadOperations": []}}}

        def fake_patch(rtype: str, path: str, rid: str, attrs: dict) -> dict:
            calls.append(("PATCH", path))
            return {"data": {"id": rid, "attributes": {"state": "UPLOAD_COMPLETE"}}}

        fake_asc.get = fake_get  # type: ignore[attr-defined]
        fake_asc.post = fake_post  # type: ignore[attr-defined]
        fake_asc.patch = fake_patch  # type: ignore[attr-defined]
        fake_asc.rel = lambda t, i: {"data": {"type": t, "id": i}}  # type: ignore[attr-defined]

        mod = load_asc_banners(fake_asc, fake_pil)

        # Missing args for upload/submit must fail instead of silently exiting 0.
        with self.assertRaises(SystemExit):
            mod.main(["upload", "123456789"])
        with self.assertRaises(SystemExit):
            mod.main(["submit", "123456789"])

        # Empty or duplicate image IDs in submit must fail before creating a reviewSubmission.
        calls.clear()
        with self.assertRaises(SystemExit):
            mod.submit("123456789", [])
        with self.assertRaises(SystemExit):
            mod.submit("123456789", ["img-1", "img-1"])
        self.assertEqual(calls, [])

        # upload() must look up the Asset Library ID only once.
        calls.clear()
        with tempfile.TemporaryDirectory() as tmp:
            png = Path(tmp) / "header-3840x1646.png"
            png.write_bytes(PNG_SIG)
            mod.upload("123456789", png)
        lib_lookups = [p for method, p in calls if method == "GET" and p.endswith("/assetLibrary")]
        self.assertEqual(len(lib_lookups), 1)
        self.assertEqual([m for m, _ in calls if m in ("POST", "PATCH")], ["POST", "PATCH"])

    def test_asc_banners_upload_main_checks_final_state(self) -> None:
        class FakeImageCtx:
            format = "PNG"
            mode = "RGB"
            info: dict = {}

            def __enter__(self):
                return self

            def __exit__(self, *_args):
                return False

        fake_pil = types.ModuleType("PIL")
        fake_image_mod = types.ModuleType("PIL.Image")
        fake_image_mod.open = lambda _path: FakeImageCtx()  # type: ignore[attr-defined]
        fake_pil.Image = fake_image_mod  # type: ignore[attr-defined]

        for final_state, should_fail in (
            ("PREPARE_FOR_SUBMISSION", False),
            ("FAILED", True),
            ("UPLOAD_COMPLETE", True),
        ):
            with self.subTest(state=final_state):
                image_payload = {
                    "id": "img-new",
                    "attributes": {
                        "fileName": "header-3840x1646.png",
                        "state": final_state,
                        "imageAsset": {"width": 3840, "height": 1646},
                        "specId": "HEADER",
                    },
                }
                fake_asc = types.ModuleType("asc_client")

                def fake_get(path: str, payload=image_payload) -> dict:
                    if path.endswith("/assetLibrary"):
                        return {"data": {"id": "lib-1"}}
                    if path == "/v1/appAssetLibraryImages/img-new":
                        return {"data": payload}
                    if "filter[category]=CREATIVE_ASSETS" in path:
                        return {"data": [payload] if any_uploaded else []}
                    return {"data": []}

                any_uploaded = False

                def fake_post(rtype: str, path: str, attrs: dict, rels: dict) -> dict:
                    return {"data": {"id": "img-new", "attributes": {"uploadOperations": []}}}

                def fake_patch(rtype: str, path: str, rid: str, attrs: dict) -> dict:
                    nonlocal any_uploaded
                    any_uploaded = True
                    return {"data": {"id": rid, "attributes": {"state": "UPLOAD_COMPLETE"}}}

                fake_asc.get = fake_get  # type: ignore[attr-defined]
                fake_asc.post = fake_post  # type: ignore[attr-defined]
                fake_asc.patch = fake_patch  # type: ignore[attr-defined]
                fake_asc.rel = lambda t, i: {"data": {"type": t, "id": i}}  # type: ignore[attr-defined]

                mod = load_asc_banners(fake_asc, fake_pil)
                out = io.StringIO()
                with tempfile.TemporaryDirectory() as tmp:
                    png = Path(tmp) / "header-3840x1646.png"
                    png.write_bytes(PNG_SIG)
                    with mock.patch.object(mod.time, "sleep"), contextlib.redirect_stdout(out):
                        if should_fail:
                            with self.assertRaises(SystemExit) as ctx:
                                mod.main(["upload", "123456789", str(png)])
                            self.assertIn("img-new", str(ctx.exception))
                            self.assertIn(final_state, str(ctx.exception))
                        else:
                            mod.main(["upload", "123456789", str(png)])
                printed = out.getvalue()
                self.assertIn(f"img-new header-3840x1646.png {final_state}", printed)
                self.assertIn("library: img-new header-3840x1646.png", printed)


if __name__ == "__main__":
    unittest.main()
