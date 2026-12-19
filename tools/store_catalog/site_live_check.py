"""Check the deployed runlumi.app/games site against the committed build in sites/puzzles/public.

Every sitemap page must be served (200) byte-identical to the build once the two scripts the
runlumi.app Cloudflare zone injects (WebMCP bridge, Web Analytics beacon) are removed. Also
checks headers, text files, sample images, the IndexNow key, the 404 page, and that the root
site's robots.txt, sitemap and llms.txt point at /games.
Usage: python3 tools/store_catalog/site_live_check.py   (exit 1 on any problem)
"""
from __future__ import annotations

import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

PUBLIC = Path(__file__).resolve().parents[2] / "sites" / "puzzles" / "public"
BASE = "https://runlumi.app/games/"
problems: list[str] = []
# The runlumi.app Cloudflare zone injects these into served HTML (WebMCP bridge, Web Analytics).
ZONE_TAGS = [re.compile(rb'<script type="module" async fetchpriority="low" src="https://runlumi\.app/\.webmcp/bridge\.js"[^>]*></script>'),
             re.compile(rb'<script[^>]*static\.cloudflareinsights\.com/beacon\.min\.js[^>]*></script>\n')]


def strip_zone(html: bytes) -> bytes:
    for tag in ZONE_TAGS:
        html = tag.sub(b"", html)
    return html


def get(url: str, attempts: int = 3) -> tuple[int, dict[str, str], bytes]:
    req = urllib.request.Request(url, headers={"User-Agent": "runlumi-live-check"})
    for attempt in range(attempts):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.status, {k.lower(): v for k, v in r.headers.items()}, r.read()
        except urllib.error.HTTPError as err:
            return err.code, {k.lower(): v for k, v in err.headers.items()}, err.read()
        except (TimeoutError, OSError):
            if attempt == attempts - 1:
                raise
    raise AssertionError("unreachable")


def expect(ok: bool, message: str) -> None:
    print(("ok   " if ok else "FAIL ") + message)
    if not ok:
        problems.append(message)


status, headers, body = get(BASE)
expect(status == 200, f"home 200 (got {status})")
expect(strip_zone(body) == (PUBLIC / "index.html").read_bytes(), "home matches the build (zone tags removed)")
expect("default-src 'none'" in headers.get("content-security-policy", ""), "CSP header present")
expect("max-age" in headers.get("strict-transport-security", ""), "HSTS header present")

status, _, body = get(BASE + "sitemap.xml")
locs = re.findall(rb"<loc>([^<]+)</loc>", body)
local_locs = re.findall(rb"<loc>([^<]+)</loc>", (PUBLIC / "sitemap.xml").read_bytes())
expect(status == 200 and locs == local_locs, f"sitemap matches local ({len(locs)} locs)")

pages = [loc.decode() for loc in locs if loc.decode().endswith("/")]
bad = []
for url in pages:
    code, _, page = get(url)
    local = PUBLIC / url.removeprefix(BASE) / "index.html"
    if code != 200 or strip_zone(page) != local.read_bytes():
        bad.append(f"{url} {code}")
expect(not bad, f"all {len(pages)} sitemap pages 200 and identical to the build {bad[:5]}")

for name in ["robots.txt", "llms.txt", "llms-full.txt", "star-atlas/shot-1.webp", "cribbage-table/icon-192.webp", "og.jpg"]:
    code, hdrs, data = get(BASE + name)
    expect(code == 200 and data == (PUBLIC / name).read_bytes(), f"{name} 200 and identical ({hdrs.get('content-type')})")

key = (PUBLIC.parent / "theme" / "indexnow-key.txt").read_text().strip()
code, _, data = get(f"{BASE}{key}.txt")
expect(code == 200 and data.decode().strip() == key, "IndexNow key file served")

code, _, data = get(BASE + "no-such-game/")
expect(code == 404 and b"noindex" in data, f"unknown page is 404 with noindex (got {code})")

code, _, data = get("https://runlumi.app/robots.txt")
expect(b"/games/sitemap.xml" in data, "root robots.txt lists the games sitemap")
code, _, data = get("https://runlumi.app/sitemap.xml")
root_games = {loc for loc in re.findall(rb"<loc>([^<]+)</loc>", data) if loc.startswith(b"https://runlumi.app/games/")}
expect(root_games == set(local_locs), f"root sitemap holds exactly the {len(local_locs)} games pages (has {len(root_games)})")
code, _, data = get("https://runlumi.app/llms.txt")
expect(b"https://runlumi.app/games/llms.txt" in data, "root llms.txt links the games llms.txt")

print(f"\n{len(problems)} problem(s)")
sys.exit(1 if problems else 0)
