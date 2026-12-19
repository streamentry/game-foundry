"""Tell IndexNow search engines (Bing, Yandex, Seznam, Naver and others) which pages of
runlumi.app/games changed, right after a deploy, instead of waiting for a crawl.

The key is public by design: it is served at https://runlumi.app/games/<key>.txt, and that
location limits the key to URLs under /games/. Only pages whose lastmod is on or after the
given date are sent (default: today), so an unchanged site sends nothing.

Usage: python3 tools/store_catalog/site_indexnow.py [--since YYYY-MM-DD] [--all] [--dry-run]
"""
from __future__ import annotations

import datetime as dt
import json
import sys
import urllib.request

from site_content import DATA, ROOT

ENDPOINT = "https://api.indexnow.org/indexnow"
HOST = "runlumi.app"
KEY = (ROOT / "sites" / "puzzles" / "theme" / "indexnow-key.txt").read_text().strip()
KEY_LOCATION = f"https://{HOST}/games/{KEY}.txt"


def changed_urls(since: str | None) -> list[str]:
    stamps = json.loads((DATA / "lastmod.json").read_text())
    return sorted(url for url, entry in stamps.items() if since is None or entry["lastmod"] >= since)


def main(argv: list[str]) -> int:
    since = None if "--all" in argv else dt.date.today().isoformat()
    if "--since" in argv:
        since = argv[argv.index("--since") + 1]
    urls = changed_urls(since)
    if not urls:
        print("no changed pages")
        return 0
    payload = {"host": HOST, "key": KEY, "keyLocation": KEY_LOCATION, "urlList": urls}
    if "--dry-run" in argv:
        print(json.dumps(payload, indent=1))
        return 0
    request = urllib.request.Request(ENDPOINT, data=json.dumps(payload).encode(),
                                     headers={"Content-Type": "application/json; charset=utf-8"})
    with urllib.request.urlopen(request, timeout=30) as response:
        print(f"IndexNow {response.status}: submitted {len(urls)} URLs")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
