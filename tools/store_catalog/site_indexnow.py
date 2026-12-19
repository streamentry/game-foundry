"""Tell IndexNow search engines (Bing, Yandex, Seznam, Naver, Yep and others) which pages of our
websites a deploy changed, so they recrawl those pages soon instead of waiting for a crawl.

Sites: games (runlumi.app/games, Worker streamentry-puzzles) and mosselora (mosselora.com).
Each site serves a public key file named <key>.txt whose text is the key; that file proves we own
the pages. The games key sits under /games/, which limits it to URLs under /games/.

  site_indexnow.py deploy <site> [wrangler args]
      Build (mosselora only), list the sitemap pages whose live copy differs from the build plus
      pages the build drops, deploy with wrangler, wait until each serves the build, then submit
      exactly those pages. An unchanged site submits nothing.
  site_indexnow.py changed <site>                       list what a deploy would submit
  site_indexnow.py submit <site> (--all | URL ...) [--dry-run]
  site_indexnow.py check <site>                         the live key file is served and correct

Run from the repo root as python3 tools/store_catalog/site_indexnow.py ...
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from pathlib import Path
from typing import Callable
from urllib.parse import urlparse

from site_http import get, sitemap_locs, strip_zone

ROOT = Path(__file__).resolve().parents[2]
ENDPOINT = "https://api.indexnow.org/indexnow"
KEY_FORMAT = re.compile(r"^[A-Za-z0-9-]{8,128}$")
BATCH = 10_000  # IndexNow's limit per request
MOSSELORA = ROOT / "games" / "evergrove" / "site"
WRANGLER = str(MOSSELORA / "node_modules" / ".bin" / "wrangler")
MEANING = {
    200: "accepted",
    202: "accepted; the key file is checked later",
    400: "bad request",
    403: "key not valid: the key file is missing or does not match",
    422: "URLs are outside the host or the key location",
    429: "too many requests; wait before submitting again",
}

Fetch = Callable[[str], tuple[int, dict[str, str], bytes]]


@dataclass(frozen=True)
class Site:
    name: str
    base: str  # every submitted URL starts with this, and the key file is served here
    build: Path  # the directory wrangler deploys; sitemap.xml and the pages are read from it
    key_dir: Path  # committed directory holding <key>.txt
    cwd: Path
    deploy: tuple[str, ...]
    prebuild: tuple[str, ...] = ()

    @property
    def host(self) -> str:
        return urlparse(self.base).netloc

    @property
    def key(self) -> str:
        found = [p.stem for p in self.key_dir.glob("*.txt") if p.read_text().strip() == p.stem]
        if len(found) != 1:
            raise SystemExit(f"{self.name}: need exactly one <key>.txt holding its own name in {self.key_dir}, found {found}")
        return found[0]

    @property
    def key_location(self) -> str:
        return f"{self.base}{self.key}.txt"

    def local_file(self, url: str) -> Path:
        rel = url.removeprefix(self.base)
        return self.build / (rel + "index.html" if rel == "" or rel.endswith("/") else rel)

    def sitemap(self) -> list[str]:
        urls = sitemap_locs((self.build / "sitemap.xml").read_bytes())
        outside = [u for u in urls if not u.startswith(self.base)]
        if outside:
            raise SystemExit(f"{self.name}: sitemap lists URLs outside {self.base}: {outside[:3]}")
        return urls


SITES = {
    "games": Site("games", "https://runlumi.app/games/", ROOT / "sites" / "puzzles" / "public",
                  ROOT / "sites" / "puzzles" / "public", ROOT / "sites" / "puzzles", (WRANGLER, "deploy")),
    "mosselora": Site("mosselora", "https://mosselora.com/", MOSSELORA / "dist", MOSSELORA / "public", MOSSELORA,
                      (WRANGLER, "deploy", "--strict"), prebuild=(str(MOSSELORA / "node_modules" / ".bin" / "astro"), "build")),
}


def serves_build(site: Site, url: str, fetch: Fetch = get) -> bool:
    """True when the live URL serves the build: the same bytes, or 404/410 for a dropped page."""
    code, _, page = fetch(url)
    path = site.local_file(url)
    if not path.exists():
        return code in (404, 410)
    return code == 200 and strip_zone(page) == path.read_bytes()


def changed(site: Site, fetch: Fetch = get) -> list[str]:
    """Sitemap pages whose live copy differs from the build, plus live pages the build drops."""
    local = site.sitemap()
    status, _, body = fetch(site.base + "sitemap.xml")
    live = sitemap_locs(body) if status == 200 else []
    with ThreadPoolExecutor(max_workers=8) as pool:
        same = list(pool.map(lambda url: serves_build(site, url, fetch), local))
    dropped = {u for u in live if u.startswith(site.base)} - set(local)
    return sorted({u for u, ok in zip(local, same) if not ok} | dropped)


def wait_live(site: Site, urls: list[str], fetch: Fetch = get, timeout: float = 120, pause: float = 5) -> list[str]:
    """Poll until every URL serves the build; return the ones that still do not."""
    deadline = time.monotonic() + timeout
    pending = list(urls)
    while pending:
        pending = [u for u in pending if not serves_build(site, u, fetch)]
        if not pending or time.monotonic() > deadline:
            break
        time.sleep(pause)
    return pending


def payload(site: Site, urls: list[str]) -> dict:
    outside = [u for u in urls if not u.startswith(site.base)]
    if outside:
        raise ValueError(f"{site.name}: URLs outside {site.base}: {outside[:3]}")
    return {"host": site.host, "key": site.key, "keyLocation": site.key_location, "urlList": list(urls)}


def _post(body: bytes) -> int:
    req = urllib.request.Request(ENDPOINT, data=body, headers={"Content-Type": "application/json; charset=utf-8"})
    try:
        with urllib.request.urlopen(req, timeout=30) as response:
            return response.status
    except urllib.error.HTTPError as err:
        return err.code


def submit(site: Site, urls: list[str], post: Callable[[bytes], int] | None = None) -> bool:
    ok = True
    for start in range(0, len(urls), BATCH):
        batch = urls[start:start + BATCH]
        status = (post or _post)(json.dumps(payload(site, batch)).encode())
        print(f"IndexNow {status} ({MEANING.get(status, 'unexpected')}): {len(batch)} {site.name} URL(s)")
        ok = ok and status in (200, 202)
    return ok


def check(site: Site, fetch: Fetch = get) -> bool:
    code, _, body = fetch(site.key_location)
    ok = code == 200 and body.decode(errors="replace").strip() == site.key
    print(f"{'ok' if ok else 'FAIL'}  {site.key_location} ({code})")
    return ok


def deploy(site: Site, extra: list[str], fetch: Fetch = get, run: Callable = subprocess.run) -> int:
    if site.prebuild:
        run(list(site.prebuild), cwd=site.cwd, check=True)
    urls = changed(site, fetch)
    print(f"{len(urls)} {site.name} page(s) will change: {urls[:5]}{' ...' if len(urls) > 5 else ''}")
    run([*site.deploy, *extra], cwd=site.cwd, check=True)
    if not check(site, fetch):
        print("not submitting: the key file must be live first")
        return 1
    stale = wait_live(site, urls, fetch)
    if stale:
        print(f"still not serving the build after 2 minutes, not submitted: {stale}")
    fresh = [u for u in urls if u not in stale]
    if not fresh:
        print("nothing to submit")
        return 1 if stale else 0
    return 0 if submit(site, fresh) and not stale else 1


def main(argv: list[str]) -> int:
    sys.stdout.reconfigure(line_buffering=True)  # keep our lines in order with wrangler's output
    commands = {"deploy", "changed", "submit", "check"}
    if len(argv) < 2 or argv[0] not in commands or argv[1] not in SITES:
        print(__doc__)
        return 2
    command, site, rest = argv[0], SITES[argv[1]], argv[2:]
    if command == "deploy":
        return deploy(site, rest)
    if command == "changed":
        print("\n".join(changed(site)) or "no changed pages")
        return 0
    if command == "check":
        return 0 if check(site) else 1
    urls = site.sitemap() if "--all" in rest else [a for a in rest if not a.startswith("--")]
    if not urls:
        print("give --all or the URLs to submit")
        return 2
    if "--dry-run" in rest:
        print(json.dumps(payload(site, urls), indent=1))
        return 0
    return 0 if submit(site, urls) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
