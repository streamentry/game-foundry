"""Check the deployed runlumi.app/games site against the committed build in sites/puzzles/public.

Every sitemap page must be served (200) byte-identical to the build once the two scripts the
runlumi.app Cloudflare zone injects (WebMCP bridge, Web Analytics beacon) are removed. Also
checks headers, text files, sample images, the IndexNow key, the 404 page, that every browser
version a game page links to is served, and that the root site's robots.txt, sitemap and
llms.txt point at /games.
Usage: python3 tools/store_catalog/site_live_check.py   (exit 1 on any problem)
"""
from __future__ import annotations

import re
import sys
from pathlib import Path
from typing import Callable

from site_http import get, strip_zone

PUBLIC = Path(__file__).resolve().parents[2] / "sites" / "puzzles" / "public"
BASE = "https://runlumi.app/games/"
SAMPLE_ASSETS = (
    "robots.txt",
    "llms.txt",
    "llms-full.txt",
    "star-atlas/shot-1.webp",
    "cribbage-table/icon-192.webp",
    "og.jpg",
)
BROWSER_LINK = re.compile(rb'href="(https://runlumi\.app/webgames/[^"]+)"')
Fetch = Callable[[str], tuple[int, dict[str, str], bytes]]


def _safe_get(fetch: Fetch, url: str) -> tuple[int, dict[str, str], bytes, str | None]:
    try:
        status, headers, body = fetch(url)
        return status, headers, body, None
    except OSError as err:
        return 0, {}, b"", str(err)


def check_site(public: Path = PUBLIC, fetch: Fetch = get) -> list[str]:
    problems: list[str] = []

    def expect(ok: bool, message: str) -> None:
        print(("ok   " if ok else "FAIL ") + message)
        if not ok:
            problems.append(message)

    status, headers, body, err = _safe_get(fetch, BASE)
    expect(err is None and status == 200, f"home 200 (got {err or status})")
    expect(err is None and strip_zone(body) == (public / "index.html").read_bytes(), "home matches the build (zone tags removed)")
    csp = headers.get("content-security-policy", "")
    expect("default-src 'none'" in csp, "CSP header present")
    expect("https://analytics.google.com" in csp, "CSP lets Google Analytics count every visit")
    expect("max-age" in headers.get("strict-transport-security", ""), "HSTS header present")

    status, _, body, err = _safe_get(fetch, BASE + "sitemap.xml")
    locs = re.findall(rb"<loc>([^<]+)</loc>", body) if err is None else []
    local_locs = re.findall(rb"<loc>([^<]+)</loc>", (public / "sitemap.xml").read_bytes())
    expect(err is None and status == 200 and locs == local_locs, f"sitemap matches local ({len(locs)} locs)")

    pages = [loc.decode("utf-8", errors="replace") for loc in locs if loc.decode("utf-8", errors="replace").endswith("/")]
    bad: list[str] = []
    for url in pages:
        code, _, page, perr = _safe_get(fetch, url)
        local = public / url.removeprefix(BASE) / "index.html"
        if perr is not None or code != 200 or strip_zone(page) != local.read_bytes():
            bad.append(f"{url} {perr or code}")
    expect(not bad, f"all {len(pages)} sitemap pages 200 and identical to the build {bad[:5]}")

    links = {link.decode() for page in public.glob("*/index.html") for link in BROWSER_LINK.findall(page.read_bytes())}
    for link in sorted(links):
        code, _, data, berr = _safe_get(fetch, link)
        expect(berr is None and code == 200 and re.search(rb'rel="canonical" href="%s"' % re.escape(link.encode()), data)
               is not None, f"browser version {link} 200 and canonical (got {berr or code})")

    for name in SAMPLE_ASSETS:
        code, hdrs, data, aerr = _safe_get(fetch, BASE + name)
        expect(
            aerr is None and code == 200 and data == (public / name).read_bytes(),
            f"{name} 200 and identical ({aerr or hdrs.get('content-type')})",
        )

    key = (public.parent / "theme" / "indexnow-key.txt").read_text(encoding="utf-8").strip()
    code, _, data, kerr = _safe_get(fetch, f"{BASE}{key}.txt")
    expect(
        kerr is None and code == 200 and data.decode("utf-8", errors="replace").strip() == key,
        "IndexNow key file served",
    )

    code, _, data, nerr = _safe_get(fetch, BASE + "no-such-game/")
    expect(nerr is None and code == 404 and b"noindex" in data, f"unknown page is 404 with noindex (got {nerr or code})")

    code, _, data, rerr = _safe_get(fetch, "https://runlumi.app/robots.txt")
    expect(rerr is None and b"/games/sitemap.xml" in data, "root robots.txt lists the games sitemap")
    code, _, data, serr = _safe_get(fetch, "https://runlumi.app/sitemap.xml")
    root_games = (
        {loc for loc in re.findall(rb"<loc>([^<]+)</loc>", data) if loc.startswith(b"https://runlumi.app/games/")}
        if serr is None
        else set()
    )
    expect(
        serr is None and root_games == set(local_locs),
        f"root sitemap holds exactly the {len(local_locs)} games pages (has {len(root_games)})",
    )
    code, _, data, lerr = _safe_get(fetch, "https://runlumi.app/llms.txt")
    expect(lerr is None and b"https://runlumi.app/games/llms.txt" in data, "root llms.txt links the games llms.txt")

    return problems


def main() -> int:
    problems = check_site()
    print(f"\n{len(problems)} problem(s)")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
