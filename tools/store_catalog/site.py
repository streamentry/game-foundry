"""Generate runlumi.app/games: home, category hubs, one page per released game, about,
privacy, terms and 404, plus images, sitemap, robots.txt, llms.txt and llms-full.txt.

Inputs (all in the repository):
  sites/puzzles/data/categories.json      site structure and hub copy
  sites/puzzles/data/store_live.json      public store state (tools/store_catalog/site_store_live.py)
  games/<slug>/docs/web/en.json           rules, tips and answers (checked by site_content.py)
  games/<slug>/docs/store/en-US.json      store copy (features, subtitle, progress note)
  sites/puzzles/theme/                    stylesheet and web fonts
Output: sites/puzzles/public/ (deployed as the streamentry-puzzles Worker).

Usage: python3 tools/store_catalog/site.py            # full build (needs Pillow for images)
       python3 tools/store_catalog/site.py --check    # validate content only, write nothing
"""
from __future__ import annotations

import datetime as dt
import hashlib
import json
import re
import shutil
import sys

import site_pages
import site_render as render
import site_seo as seo
from site_content import DATA, ROOT, check_all, site_slugs
from site_model import (BASE, SITE_NAME, TERMS_UPDATED, Game, human_date, load_categories, load_games,
                        store_live)

PUBLIC = ROOT / "sites" / "puzzles" / "public"
THEME = ROOT / "sites" / "puzzles" / "theme"
LASTMOD = DATA / "lastmod.json"
FEATURED = ["cribbage-table", "kakuro-compass", "word-search-shores", "mine-sweep-table", "backgammon-table"]
TOP_FILES = {"index.html", "404.html", "style.css", "favicon.svg", "logo.png", "og.jpg", "sitemap.xml",
             "robots.txt", "llms.txt", "llms-full.txt", "landing-analytics.js"}
GAME_FILES = re.compile(r"index\.html|icon\.png|icon-192\.webp|og\.jpg|shot-\d+\.webp")


def quality_gates(slugs: list[str]) -> dict[str, int]:
    """Count games whose test suites include each automated quality gate."""
    def has(slug: str, pattern: str, needle: str | None = None) -> bool:
        files = list((ROOT / "games" / slug / "tests").glob(pattern))
        if needle is None:
            return bool(files)
        return any(re.search(needle, f.read_text(errors="replace")) for f in files)
    return {
        "rules": sum(has(s, "test_rules*.gd") for s in slugs),
        "contrast": sum(has(s, "test_contrast.gd", r"4\.5") for s in slugs),
        "text_size": sum(has(s, "test_text_size.gd", r"\b16\b") for s in slugs),
        "ui_sweep": sum(has(s, "test_ui_sweep.gd", r"3000|3_000") for s in slugs),
        "help": sum(has(s, "test_help_sheet.gd") for s in slugs),
    }


def write(path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def clean_public(slugs: list[str], category_keys: list[str], indexnow_file: str) -> None:
    """Remove pages and files the build does not produce, keeping images it reuses."""
    keep_dirs = set(slugs) | set(category_keys) | {"about", "privacy", "terms", "fonts"}
    for child in PUBLIC.iterdir():
        if child.name.startswith("."):
            continue
        if child.is_dir() and child.name not in keep_dirs:
            shutil.rmtree(child)
        elif child.is_file() and child.name not in TOP_FILES | {indexnow_file}:
            child.unlink()
    for slug in slugs:
        for child in (PUBLIC / slug).glob("*"):
            if child.is_file() and not GAME_FILES.fullmatch(child.name):
                child.unlink()


def brand_files() -> None:
    from PIL import Image, ImageDraw
    write(PUBLIC / "favicon.svg", render.BRAND_SVG + "\n")
    logo = PUBLIC / "logo.png"
    if not logo.exists():
        # The Lumi folded-L mark on a transparent square: the two straight-edged shapes of
        # lumi-logo.svg (500-unit view box, offset 91.5/51.5), drawn at 512 px.
        size, unit = 512, 512 / 500
        image = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        draw = ImageDraw.Draw(image)
        shapes = (
            ((1, 158, 221), [(99.4558, 0), (99.3257, 298.302), (0, 396.782), (0, 98.4801), (99.3907, 0)]),
            ((1, 98, 164), [(126.71, 298.302), (316.45, 298.302), (217.385, 396.717), (28.2949, 396.717), (126.775, 298.237)]),
        )
        for fill, points in shapes:
            draw.polygon([((x + 91.5) * unit, (y + 51.5) * unit) for x, y in points], fill=fill)
        image.save(logo, optimize=True)


def build_images(games: dict[str, Game]) -> dict[str, tuple]:
    shots = {}
    for slug, game in games.items():
        site_assets.icons(slug)
        shots[slug] = site_assets.screenshots(slug, game.name)
        site_assets.game_card(slug, game.name, game.subtitle)
    return shots


def local_file(url: str):
    return PUBLIC / url[len(BASE) + 1:]


def lastmod_for(pages: dict[str, str], images: dict[str, list[str]]) -> dict[str, str]:
    """Keep each page's lastmod until its text or its own images change. The store check date
    sits between CHECKED_MARK comments and is left out, so a routine store refresh moves nothing."""
    old = json.loads(LASTMOD.read_text()) if LASTMOD.is_file() else {}
    today = dt.date.today().isoformat()
    stamp, new = {}, {}
    marked = re.compile(re.escape(render.CHECKED_MARK) + ".*?" + re.escape(render.CHECKED_MARK), re.S)
    for url, text in pages.items():
        digest_input = hashlib.sha256(marked.sub("", text).encode())
        for image in images.get(url, []):
            digest_input.update(local_file(image).read_bytes())
        digest = digest_input.hexdigest()[:16]
        previous = old.get(url, {})
        date = previous.get("lastmod") if previous.get("hash") == digest else today
        new[url] = {"hash": digest, "lastmod": date}
        stamp[url] = date
    LASTMOD.write_text(json.dumps(new, indent=1, sort_keys=True) + "\n")
    return stamp


def partial(categories: list) -> list:
    """Development only: keep the games that already have content, so templates can be previewed."""
    from dataclasses import replace
    from site_content import path_for
    out = []
    for c in categories:
        kept = tuple(s for s in c.games if path_for(s).is_file())
        if kept:
            out.append(replace(c, games=kept))
    return out


def main(argv: list[str]) -> int:
    problems = [] if "--partial" in argv else check_all(site_slugs())
    if problems:
        for problem in problems:
            print(problem)
        print(f"{len(problems)} content problems: fix them before building")
        return 1
    if "--check" in argv:
        print("content ok")
        return 0
    global site_assets
    import site_assets  # needs Pillow; only the full build uses it

    categories = load_categories()
    if "--partial" in argv:
        categories = partial(categories)
    render.set_footer_categories(categories)
    snapshot = store_live()
    checked = snapshot["checked"]
    PUBLIC.mkdir(parents=True, exist_ok=True)
    key = (THEME / "indexnow-key.txt").read_text().strip()
    clean_public(site_slugs(), [c.key for c in load_categories()], f"{key}.txt")
    shutil.copytree(THEME / "fonts", PUBLIC / "fonts", dirs_exist_ok=True)
    shutil.copy(THEME / "site.css", PUBLIC / "style.css")
    write(PUBLIC / f"{key}.txt", key)
    brand_files()

    games = load_games(categories)
    games = load_games(categories, build_images(games))
    by_key = {c.key: c for c in categories}
    org = seo.organization(snapshot["developer"])
    pages: dict[str, str] = {}
    images: dict[str, list[str]] = {}

    # Home
    listed = [games[s] for c in categories for s in c.games]
    site_assets.collage(PUBLIC / "og.jpg", SITE_NAME, f"{len(games)} offline games. No ads, no account.",
                        [s for s in FEATURED if s in games] + [s for s in games if s not in FEATURED])
    home_head = seo.head(
        title="Offline Puzzle, Card and Board Games, No Ads | Streamentry",
        description=f"{len(games)} free puzzle, card, board and word games for iPhone, iPad and Android. "
                    "No ads, no timer pressure, no account. Configured releases send minimal first-party usage statistics to count monthly active devices; switch them off in Settings.",
        url=f"{BASE}/", image=f"{BASE}/og.jpg", image_alt=f"{SITE_NAME} game icons",
        graph=[seo.website(), org, {"@type": "CollectionPage", "@id": f"{BASE}/#page", "url": f"{BASE}/",
                                    "name": SITE_NAME, "isPartOf": {"@id": seo.SITE_ID}, "about": {"@id": seo.ORG_ID},
                                    "mainEntity": seo.item_list(f"{SITE_NAME} games", listed)}])
    pages[f"{BASE}/"] = render.shell(head=home_head, nav="home",
                                     body=render.home(categories, games, [s for s in FEATURED if s in games], {"games": len(games)}))
    images[f"{BASE}/"] = [f"{BASE}/og.jpg"]

    # Category hubs
    for c in categories:
        members = [games[s] for s in c.games]
        site_assets.collage(PUBLIC / c.key / "og.jpg", c.name, f"{len(members)} free offline games. No ads.", list(c.games))
        head = seo.head(title=c.seo_title, description=c.meta_description, url=c.url, image=f"{c.url}og.jpg",
                        image_alt=f"{c.name} icons",
                        graph=[{"@type": "CollectionPage", "@id": f"{c.url}#page", "url": c.url, "name": c.h1,
                                "description": c.meta_description, "isPartOf": {"@id": seo.SITE_ID},
                                "mainEntity": seo.item_list(c.h1, members)},
                               seo.breadcrumbs([(SITE_NAME, f"{BASE}/"), (c.name, c.url)]), org])
        pages[c.url] = render.shell(head=head, body=render.category_page(c, games), accent=c.accent)
        images[c.url] = [f"{c.url}og.jpg"]

    # Game pages
    for game in games.values():
        c = by_key[game.category]
        og = f"{game.url}og.jpg"
        faq = render.generic_faq(game) + [(item["q"], item["a"]) for item in game.content["faq"]]
        graph = [
            seo.software(game, c, f"{game.url}icon.png"),
            {"@type": "WebPage", "@id": f"{game.url}#page", "url": game.url, "name": game.content["seo_title"],
             "description": game.content["meta_description"], "isPartOf": {"@id": seo.SITE_ID},
             "about": {"@id": f"{game.url}#game"}, "primaryImageOfPage": f"{game.url}icon.png", "inLanguage": "en"},
            seo.breadcrumbs([(SITE_NAME, f"{BASE}/"), (c.name, c.url), (game.name, game.url)]),
            seo.faq_page(game.url, faq),
            org,
        ]
        head = seo.head(title=game.content["seo_title"], description=game.content["meta_description"],
                        url=game.url, image=og, image_alt=f"{game.name}: {game.subtitle}", graph=graph)
        pages[game.url] = render.shell(head=head, body=render.game_page(game, c, games, checked), accent=c.accent)
        images[game.url] = [f"{game.url}icon.png"] + [f"{game.url}{s.path}" for s in game.shots]

    # About, privacy, terms
    gates = quality_gates(list(games))
    about_url = f"{BASE}/about/"
    pages[about_url] = render.shell(nav="about", head=seo.head(
        title="About Streamentry Puzzles: Who Makes the Games and How We Test",
        description="Who makes the Streamentry Puzzles games, what every game promises (no ads, offline, no account) "
                    "and the automated tests each game passes before release.",
        url=about_url, image=f"{BASE}/og.jpg", image_alt=f"{SITE_NAME} game icons",
        graph=[{"@type": "AboutPage", "@id": f"{about_url}#page", "url": about_url, "name": f"About {SITE_NAME}",
                "isPartOf": {"@id": seo.SITE_ID}, "about": {"@id": seo.ORG_ID}},
               seo.breadcrumbs([(SITE_NAME, f"{BASE}/"), ("About", about_url)]), org]),
        body=site_pages.about(categories, games, gates, checked))
    privacy_url, terms_url = f"{BASE}/privacy/", f"{BASE}/terms/"
    pages[privacy_url] = render.shell(head=seo.head(
        title="Privacy Policy | Streamentry Puzzles",
        description="Game telemetry, privacy controls, and Google Analytics and Cloudflare Web Analytics on this website.",
        url=privacy_url, image=f"{BASE}/og.jpg", image_alt=SITE_NAME, large_image=False,
        graph=[{"@type": "WebPage", "@id": f"{privacy_url}#page", "url": privacy_url, "name": "Privacy policy",
                "isPartOf": {"@id": seo.SITE_ID}, "publisher": {"@id": seo.ORG_ID}}]),
        body=site_pages.privacy())
    pages[terms_url] = render.shell(head=seo.head(
        title="Terms of Service | Streamentry Puzzles",
        description="Terms for the free, offline Streamentry Puzzles games: personal use, store terms, "
                    "your data and how to contact us.",
        url=terms_url, image=f"{BASE}/og.jpg", image_alt=SITE_NAME, large_image=False,
        graph=[{"@type": "WebPage", "@id": f"{terms_url}#page", "url": terms_url, "name": "Terms of service",
                "isPartOf": {"@id": seo.SITE_ID}, "publisher": {"@id": seo.ORG_ID}}]),
        body=site_pages.terms(human_date(TERMS_UPDATED)))

    for url, text in pages.items():
        relative = url[len(BASE) + 1:]
        write(PUBLIC / relative / "index.html", text)
    write(PUBLIC / "404.html", render.shell(
        head=seo.head(title="Page not found | Streamentry Puzzles", description="This page is not part of the game catalog.",
                      url=f"{BASE}/", image=f"{BASE}/og.jpg", image_alt=SITE_NAME, noindex=True),
        body=site_pages.not_found(categories)))

    site_assets.save_manifest()
    stamps = lastmod_for(pages, images)
    order = [f"{BASE}/"] + [c.url for c in categories] + [games[s].url for c in categories for s in c.games] \
        + [about_url, privacy_url, terms_url]
    write(PUBLIC / "sitemap.xml", seo.sitemap([{"url": u, "lastmod": stamps[u], "images": images.get(u, [])}
                                               for u in order]))
    write(PUBLIC / "robots.txt", seo.robots())
    write(PUBLIC / "llms.txt", seo.llms(categories, games, checked))
    write(PUBLIC / "llms-full.txt", seo.llms_full(categories, games, render.generic_faq))
    print(f"pages {len(pages)} (+404), games {len(games)}, categories {len(categories)}, gates {gates}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
