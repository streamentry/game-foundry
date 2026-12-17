"""Search and answer-engine metadata for the puzzle site served at runlumi.app/games.

Post-processes sites/puzzles/public/ in place (idempotent):
- canonical, Open Graph, description and JSON-LD on every page, all on https://runlumi.app/games
- sitemap.xml listing every page, robots.txt pointing at it, and llms.txt for AI answer engines

Copy comes from each game's store copy (games/<slug>/docs/store/en-US.json) and the
page's own heading, so the metadata never states more than the store listing does.
Pages that already carry hand-written descriptions keep their title and description.

Usage: python3 tools/store_catalog/site_seo.py
"""
from __future__ import annotations

import html
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PUBLIC = ROOT / "sites" / "puzzles" / "public"
ORIGIN = "https://runlumi.app"
MOUNT = "/games"
BASE = ORIGIN + MOUNT
SITE_NAME = "Streamentry Puzzles"
PUBLISHER = "CLOUDJET SOLUTIONS PTE. LTD."
CONTACT = "hi@mosselora.com"
PRIVACY_UPDATED = "2026-11-30"
TERMS_UPDATED = "2026-12-18"
DESC_LIMIT = 160

STRIP = [
    re.compile(r'<link rel="canonical"[^>]*>\s*'),
    re.compile(r'<meta (?:name|property)="(?:description|og:[^"]*|twitter:[^"]*)"[^>]*>\s*'),
    re.compile(r"<!-- seo:start -->.*?<!-- seo:end -->\s*", re.DOTALL),
    re.compile(r'<script type="application/ld\+json">.*?</script>\s*', re.DOTALL),
]
TITLE = re.compile(r"<title>(.*?)</title>", re.DOTALL)
DESCRIPTION = re.compile(r'<meta name="description" content="([^"]*)">')
H1 = re.compile(r"<h1>(.*?)</h1>", re.DOTALL)
TAGS = re.compile(r"<[^>]+>")


def clean_text(fragment: str) -> str:
    return html.unescape(TAGS.sub("", fragment)).strip()


def trim(text: str, limit: int = DESC_LIMIT) -> str:
    text = " ".join(text.split())
    if len(text) <= limit:
        return text
    cut = text[:limit].rsplit(" ", 1)[0].rstrip(" ,;:—-")
    return cut + "."


def store_copy(slug: str) -> dict:
    path = ROOT / "games" / slug / "docs" / "store" / "en-US.json"
    if not path.is_file():
        return {}
    return json.loads(path.read_text()).get("apple", {})


def first_sentence(text: str) -> str:
    first = " ".join(text.split()).split(". ")[0].strip()
    return first if first.endswith(".") else first + "."


def game_description(slug: str) -> str:
    apple = store_copy(slug)
    subtitle = apple.get("subtitle", "").strip().rstrip(".")
    lead = first_sentence(apple.get("description", ""))
    parts = [part for part in (subtitle + "." if subtitle else "", lead) if part]
    return trim(" ".join(parts))


def jsonld(graph: list[dict]) -> str:
    payload = {"@context": "https://schema.org", "@graph": graph}
    body = json.dumps(payload, ensure_ascii=False, indent=1)
    return f'<script type="application/ld+json">{body}</script>'


def publisher() -> dict:
    return {"@type": "Organization", "name": PUBLISHER}


def page_block(*, url: str, title: str, description: str, og_type: str,
               image: str | None, graph: list[dict]) -> str:
    lines = [
        "<!-- seo:start -->",
        f'<meta name="description" content="{html.escape(description, quote=True)}">',
        f'<link rel="canonical" href="{html.escape(url, quote=True)}">',
        f'<meta property="og:type" content="{og_type}">',
        f'<meta property="og:site_name" content="{SITE_NAME}">',
        f'<meta property="og:title" content="{html.escape(title, quote=True)}">',
        f'<meta property="og:description" content="{html.escape(description, quote=True)}">',
        f'<meta property="og:url" content="{html.escape(url, quote=True)}">',
        '<meta property="og:locale" content="en_US">',
    ]
    if image:
        lines.append(f'<meta property="og:image" content="{html.escape(image, quote=True)}">')
    lines.append('<meta name="twitter:card" content="summary">')
    lines.append(jsonld(graph))
    lines.append("<!-- seo:end -->")
    return "\n".join(lines) + "\n"


def game_page(slug: str, text: str) -> tuple[str, str, str]:
    """Return (title, description, head block) for a game support page."""
    name = clean_text(H1.search(text).group(1))
    url = f"{BASE}/{slug}/"
    existing = DESCRIPTION.search(text)
    title_match = TITLE.search(text)
    if existing and title_match:
        title = clean_text(title_match.group(1))
        description = html.unescape(existing.group(1))
    else:
        title = f"{name} — Support, rules and privacy"
        description = game_description(slug) or f"Support and rules for {name}."
    graph = [
        {
            "@type": "VideoGame",
            "name": name,
            "description": description,
            "url": url,
            "image": f"{BASE}/{slug}/icon.png",
            "inLanguage": "en",
            "publisher": publisher(),
        },
        {
            "@type": "BreadcrumbList",
            "itemListElement": [
                {"@type": "ListItem", "position": 1, "name": SITE_NAME, "item": f"{BASE}/"},
                {"@type": "ListItem", "position": 2, "name": name, "item": url},
            ],
        },
    ]
    block = page_block(url=url, title=title, description=description, og_type="website",
                       image=f"{BASE}/{slug}/icon.png", graph=graph)
    return title, description, block


def home_page(games: list[tuple[str, str]]) -> tuple[str, str, str]:
    title = f"{SITE_NAME} — Offline logic and word puzzles"
    description = trim(
        f"Calm, offline logic, word and card puzzles from {PUBLISHER} "
        "No ads, no accounts and no data collection. Each game has its own rules and help page."
    )
    graph = [
        {
            "@type": "WebSite",
            "name": SITE_NAME,
            "url": f"{BASE}/",
            "inLanguage": "en",
            "publisher": publisher(),
        },
        {
            "@type": "ItemList",
            "name": f"{SITE_NAME} games",
            "numberOfItems": len(games),
            "itemListElement": [
                {"@type": "ListItem", "position": i, "name": name, "url": f"{BASE}/{slug}/"}
                for i, (slug, name) in enumerate(games, start=1)
            ],
        },
    ]
    block = page_block(url=f"{BASE}/", title=title, description=description,
                       og_type="website", image=None, graph=graph)
    return title, description, block


def privacy_page() -> tuple[str, str, str]:
    title = "Privacy policy — Streamentry Puzzles"
    description = trim(
        "The Streamentry Puzzles games play fully offline. No advertising, analytics, "
        "tracking, accounts or data collection."
    )
    graph = [
        {
            "@type": "WebPage",
            "name": title,
            "url": f"{BASE}/privacy/",
            "dateModified": PRIVACY_UPDATED,
            "inLanguage": "en",
            "publisher": publisher(),
        }
    ]
    block = page_block(url=f"{BASE}/privacy/", title=title, description=description,
                       og_type="website", image=None, graph=graph)
    return title, description, block


def terms_page() -> tuple[str, str, str]:
    title = "Terms of service — Streamentry Puzzles"
    description = trim(
        "Terms for the free, offline Streamentry Puzzles games: personal use, store terms, "
        "no data collection and how to contact us."
    )
    graph = [
        {
            "@type": "WebPage",
            "name": title,
            "url": f"{BASE}/terms/",
            "dateModified": TERMS_UPDATED,
            "inLanguage": "en",
            "publisher": publisher(),
        }
    ]
    block = page_block(url=f"{BASE}/terms/", title=title, description=description,
                       og_type="website", image=None, graph=graph)
    return title, description, block


def rewrite(path: Path, title: str | None, block: str, text: str) -> str:
    for pattern in STRIP:
        text = pattern.sub("", text)
    if title is not None:
        text = TITLE.sub(lambda _m: f"<title>{html.escape(title, quote=False)}</title>", text, count=1)
    return text.replace("</head>", block + "</head>", 1)


def main() -> None:
    pages = sorted(PUBLIC.glob("*/index.html"))
    games = [(p.parent.name, clean_text(H1.search(p.read_text()).group(1)))
             for p in pages if p.parent.name not in ("privacy", "terms")]
    games.sort(key=lambda item: item[1].lower())

    changed = 0
    for path in [PUBLIC / "index.html", PUBLIC / "privacy" / "index.html", PUBLIC / "terms" / "index.html"] + [PUBLIC / s / "index.html" for s, _ in games]:
        text = path.read_text()
        if path == PUBLIC / "index.html":
            title, _description, block = home_page(games)
        elif path.parent == PUBLIC / "privacy":
            title, _description, block = privacy_page()
        elif path.parent == PUBLIC / "terms":
            title, _description, block = terms_page()
        else:
            title, _description, block = game_page(path.parent.name, text)
        new = rewrite(path, title, block, text)
        if new != text:
            path.write_text(new)
            changed += 1

    urls = [f"{BASE}/"] + [f"{BASE}/{s}/" for s, _ in games] + [f"{BASE}/privacy/", f"{BASE}/terms/"]
    sitemap = ['<?xml version="1.0" encoding="UTF-8"?>',
               '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">']
    sitemap += [f"  <url><loc>{html.escape(u, quote=False)}</loc></url>" for u in urls]
    sitemap.append("</urlset>")
    (PUBLIC / "sitemap.xml").write_text("\n".join(sitemap) + "\n")

    (PUBLIC / "robots.txt").write_text(f"User-agent: *\nAllow: /\n\nSitemap: {BASE}/sitemap.xml\n")

    lines = [
        f"# {SITE_NAME}",
        "",
        f"> Calm, offline logic, word and card puzzle games published by {PUBLISHER} "
        "The games play fully offline with no ads, no accounts and no data collection. "
        "Each game page explains its rules, features and how to get help.",
        "",
        f"Home: {BASE}/",
        f"Privacy policy (last updated {PRIVACY_UPDATED}): {BASE}/privacy/",
        f"Terms of service (last updated {TERMS_UPDATED}): {BASE}/terms/",
        f"Contact: {CONTACT}",
        "",
        "Availability differs by store and region. Check each game page and its store listing before relying on a feature.",
        "",
        "## Games",
    ]
    for slug, name in games:
        summary = game_description(slug)
        lines.append(f"- [{name}]({BASE}/{slug}/): {summary}")
    (PUBLIC / "llms.txt").write_text("\n".join(lines) + "\n")

    print(f"pages {len(pages) + 1}, rewritten {changed}, games {len(games)}")


if __name__ == "__main__":
    main()
