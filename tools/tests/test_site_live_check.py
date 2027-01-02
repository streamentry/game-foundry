"""Offline tests for tools/store_catalog/site_live_check.py."""
from __future__ import annotations

import io
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import site_live_check  # noqa: E402

ZONE_TAG = b'<script type="module" async fetchpriority="low" src="https://runlumi.app/.webmcp/bridge.js"></script>'
KEY = "test-indexnow-key"
GOOD_HEADERS = {
    "content-security-policy": "default-src 'none'; connect-src https://analytics.google.com",
    "strict-transport-security": "max-age=31536000",
    "content-type": "text/plain",
}


def _build_fixture(root: Path) -> tuple[Path, dict[str, tuple[int, dict[str, str], bytes]]]:
    public = root / "public"
    theme = root / "theme"
    public.mkdir()
    theme.mkdir()
    (theme / "indexnow-key.txt").write_text(KEY + "\n", encoding="utf-8")

    home_html = b"<html><body>home</body></html>"
    (public / "index.html").write_bytes(home_html)
    game_dir = public / "demo"
    game_dir.mkdir()
    game_html = b"<html><body>demo</body></html>"
    (game_dir / "index.html").write_bytes(game_html)

    sitemap = (
        b'<?xml version="1.0"?><urlset>'
        b"<url><loc>https://runlumi.app/games/</loc></url>"
        b"<url><loc>https://runlumi.app/games/demo/</loc></url>"
        b"</urlset>"
    )
    (public / "sitemap.xml").write_bytes(sitemap)

    responses: dict[str, tuple[int, dict[str, str], bytes]] = {
        site_live_check.BASE: (200, GOOD_HEADERS, home_html + ZONE_TAG),
        site_live_check.BASE + "sitemap.xml": (200, GOOD_HEADERS, sitemap),
        site_live_check.BASE + "demo/": (200, GOOD_HEADERS, game_html + ZONE_TAG),
        f"{site_live_check.BASE}{KEY}.txt": (200, GOOD_HEADERS, (KEY + "\n").encode("utf-8")),
        site_live_check.BASE + "no-such-game/": (404, GOOD_HEADERS, b"<meta name='robots' content='noindex'>"),
        "https://runlumi.app/robots.txt": (200, GOOD_HEADERS, b"Sitemap: https://runlumi.app/games/sitemap.xml\n"),
        "https://runlumi.app/sitemap.xml": (200, GOOD_HEADERS, sitemap),
        "https://runlumi.app/llms.txt": (200, GOOD_HEADERS, b"See https://runlumi.app/games/llms.txt\n"),
    }
    for name in site_live_check.SAMPLE_ASSETS:
        target = public / name
        target.parent.mkdir(parents=True, exist_ok=True)
        payload = f"asset:{name}".encode("utf-8")
        target.write_bytes(payload)
        responses[site_live_check.BASE + name] = (200, GOOD_HEADERS, payload)
    return public, responses


class SiteLiveCheckTests(unittest.TestCase):
    def test_import_performs_no_network_calls_and_clean_site_passes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            public, responses = _build_fixture(Path(tmp))
            out = io.StringIO()
            with redirect_stdout(out):
                problems = site_live_check.check_site(public, responses.__getitem__)
        self.assertEqual(problems, [])
        self.assertNotIn("FAIL ", out.getvalue())

    def test_network_error_is_reported_and_remaining_checks_run(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            public, responses = _build_fixture(Path(tmp))

            def flaky_fetch(url: str) -> tuple[int, dict[str, str], bytes]:
                if url == site_live_check.BASE + "demo/":
                    raise OSError("tls reset")
                if url == f"{site_live_check.BASE}{KEY}.txt":
                    return 200, GOOD_HEADERS, b"\xff\xfe"
                return responses[url]

            out = io.StringIO()
            with redirect_stdout(out):
                problems = site_live_check.check_site(public, flaky_fetch)
        self.assertEqual(len(problems), 2)
        self.assertTrue(any("tls reset" in p for p in problems))
        self.assertTrue(any("IndexNow key file served" in p for p in problems))
        self.assertIn("ok   root llms.txt links the games llms.txt", out.getvalue())

    def test_a_missing_browser_version_is_reported(self) -> None:
        good, gone = (f"https://runlumi.app/webgames/{name}" for name in ("good", "gone"))
        with tempfile.TemporaryDirectory() as tmp:
            public, responses = _build_fixture(Path(tmp))
            page = f'<a href="{good}">a</a><a href="{gone}">b</a>'.encode()
            (public / "demo" / "index.html").write_bytes(page)
            responses[site_live_check.BASE + "demo/"] = (200, GOOD_HEADERS, page)
            responses[good] = (200, GOOD_HEADERS, f'<link rel="canonical" href="{good}">'.encode())
            responses[gone] = (404, GOOD_HEADERS, b"not found")
            with redirect_stdout(io.StringIO()):
                problems = site_live_check.check_site(public, responses.__getitem__)
        self.assertEqual(len(problems), 1)
        self.assertIn(gone, problems[0])


if __name__ == "__main__":
    unittest.main()
