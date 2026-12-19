"""Offline tests for tools/store_catalog/site_indexnow.py: keys, URL scope, change detection, deploy order."""
from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import site_indexnow as ix  # noqa: E402

BASE = "https://example.test/"
ZONE = b'<script type="module" async fetchpriority="low" src="https://runlumi.app/.webmcp/bridge.js"></script>'


def sitemap(*urls: str) -> bytes:
    body = "".join(f"<url><loc>{u}</loc></url>" for u in urls)
    return f'<?xml version="1.0"?><urlset>{body}</urlset>'.encode()


class FakeWeb:
    """A live site as a dict of URL -> (status, body); anything missing is a 404."""

    def __init__(self, pages: dict[str, tuple[int, bytes]]):
        self.pages = dict(pages)

    def __call__(self, url: str) -> tuple[int, dict[str, str], bytes]:
        status, body = self.pages.get(url, (404, b"not found"))
        return status, {}, body


class TempSite:
    def __init__(self, pages: dict[str, bytes]):
        self.dir = tempfile.TemporaryDirectory()
        root = Path(self.dir.name)
        (root / "k3y-for-tests.txt").write_text("k3y-for-tests")
        for rel, body in pages.items():
            path = root / (rel + "index.html" if rel == "" or rel.endswith("/") else rel)
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(body)
        (root / "sitemap.xml").write_bytes(sitemap(*(BASE + rel for rel in pages)))
        self.site = ix.Site("t", BASE, root, root, root, ("wrangler", "deploy"), prebuild=("astro", "build"))


class KeyTests(unittest.TestCase):
    def test_every_site_has_one_valid_key_under_its_base(self):
        for site in ix.SITES.values():
            with self.subTest(site=site.name):
                self.assertRegex(site.key, ix.KEY_FORMAT)
                self.assertTrue(site.key_location.startswith(site.base))

    def test_games_key_matches_the_theme_key_the_build_writes(self):
        theme = (ROOT / "sites" / "puzzles" / "theme" / "indexnow-key.txt").read_text().strip()
        self.assertEqual(ix.SITES["games"].key, theme)

    def test_sites_use_different_keys(self):
        self.assertEqual(len({s.key for s in ix.SITES.values()}), len(ix.SITES))

    def test_games_sitemap_pages_exist_in_the_build(self):
        site = ix.SITES["games"]
        missing = [u for u in site.sitemap() if not site.local_file(u).is_file()]
        self.assertEqual(missing, [])

    def test_mosselora_source_sitemap_stays_under_its_base(self):
        locs = ix.sitemap_locs((ix.MOSSELORA / "public" / "sitemap.xml").read_bytes())
        self.assertTrue(locs)
        self.assertTrue(all(u.startswith("https://mosselora.com/") for u in locs))


class PayloadTests(unittest.TestCase):
    def setUp(self):
        self.temp = TempSite({"": b"home"})
        self.site = self.temp.site

    def tearDown(self):
        self.temp.dir.cleanup()

    def test_payload_shape(self):
        self.assertEqual(ix.payload(self.site, [BASE + "a/"]), {
            "host": "example.test", "key": "k3y-for-tests",
            "keyLocation": BASE + "k3y-for-tests.txt", "urlList": [BASE + "a/"]})

    def test_refuses_urls_outside_the_key_scope(self):
        with self.assertRaises(ValueError):
            ix.payload(self.site, ["https://other.test/a/"])

    def test_submit_splits_into_batches_and_reports_failure(self):
        bodies: list[dict] = []

        def post(body: bytes) -> int:
            bodies.append(json.loads(body))
            return 202 if len(bodies) < 3 else 429

        with mock.patch.object(ix, "BATCH", 2), mock.patch("builtins.print"):
            ok = ix.submit(self.site, [BASE + f"{i}/" for i in range(5)], post)
        self.assertEqual([len(b["urlList"]) for b in bodies], [2, 2, 1])
        self.assertFalse(ok)


class ChangeTests(unittest.TestCase):
    def setUp(self):
        self.temp = TempSite({"same/": b"<html>same</html>", "edited/": b"<html>new</html>", "added/": b"<html>added</html>"})
        self.site = self.temp.site
        self.web = FakeWeb({
            BASE + "sitemap.xml": (200, sitemap(BASE + "same/", BASE + "edited/", BASE + "gone/")),
            BASE + "same/": (200, b"<html>same" + ZONE + b"</html>"),
            BASE + "edited/": (200, b"<html>old</html>"),
            BASE + "gone/": (200, b"<html>gone</html>"),
        })

    def tearDown(self):
        self.temp.dir.cleanup()

    def test_changed_lists_edited_added_and_dropped_pages_only(self):
        self.assertEqual(ix.changed(self.site, self.web), [BASE + "added/", BASE + "edited/", BASE + "gone/"])

    def test_wait_live_returns_pages_still_serving_the_old_copy(self):
        self.web.pages.pop(BASE + "gone/")  # a dropped page passes once it 404s
        stale = ix.wait_live(self.site, [BASE + "edited/", BASE + "gone/"], self.web, timeout=0)
        self.assertEqual(stale, [BASE + "edited/"])

    def test_deploy_builds_then_deploys_then_submits_what_changed(self):
        commands: list[list[str]] = []
        live_after = {BASE + "k3y-for-tests.txt": (200, b"k3y-for-tests"),
                      BASE + "edited/": (200, b"<html>new</html>"),
                      BASE + "added/": (200, b"<html>added</html>")}

        def run(cmd: list[str], cwd: Path, check: bool) -> None:
            commands.append(cmd)
            if cmd[0] == "wrangler":
                self.web.pages.update(live_after)
                self.web.pages.pop(BASE + "gone/")

        posted: list[dict] = []
        with mock.patch("builtins.print"), \
                mock.patch.object(ix, "_post", lambda body: posted.append(json.loads(body)) or 202):
            code = ix.deploy(self.site, ["--dry"], self.web, run)
        self.assertEqual(commands, [["astro", "build"], ["wrangler", "deploy", "--dry"]])
        self.assertEqual(code, 0)
        self.assertEqual(posted[0]["urlList"], [BASE + "added/", BASE + "edited/", BASE + "gone/"])

    def test_deploy_does_not_submit_without_a_live_key_file(self):
        posted: list[bytes] = []
        with mock.patch("builtins.print"), mock.patch.object(ix, "_post", posted.append):
            code = ix.deploy(self.site, [], self.web, lambda cmd, cwd, check: None)
        self.assertEqual((code, posted), (1, []))


if __name__ == "__main__":
    unittest.main()
