"""HTTP helpers shared by the live check and the IndexNow tool for our static websites."""
from __future__ import annotations

import re
import urllib.error
import urllib.request

# The runlumi.app Cloudflare zone injects these into served HTML (WebMCP bridge, Web Analytics).
ZONE_TAGS = [re.compile(rb'<script type="module" async fetchpriority="low" src="https://runlumi\.app/\.webmcp/bridge\.js"[^>]*></script>'),
             re.compile(rb'<script[^>]*static\.cloudflareinsights\.com/beacon\.min\.js[^>]*></script>\n')]


def strip_zone(html: bytes) -> bytes:
    for tag in ZONE_TAGS:
        html = tag.sub(b"", html)
    return html


def get(url: str, attempts: int = 3, agent: str = "runlumi-live-check") -> tuple[int, dict[str, str], bytes]:
    req = urllib.request.Request(url, headers={"User-Agent": agent})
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


def sitemap_locs(xml: bytes) -> list[str]:
    return [loc.decode() for loc in re.findall(rb"<loc>([^<]+)</loc>", xml)]
