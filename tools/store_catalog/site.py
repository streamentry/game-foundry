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

import site_i18n
import site_pages
import site_render as render
import site_seo as seo
from site_content import DATA, ROOT, check_all, site_slugs
from site_i18n import Translator
from site_locales import SOURCE, published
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


def clean_public(slugs: list[str], category_keys: list[str], indexnow_file: str, lang_paths: list[str]) -> None:
    """Remove pages and files the build does not produce, keeping images it reuses."""
    keep_dirs = set(slugs) | set(category_keys) | {"about", "privacy", "terms", "fonts"} | set(lang_paths)
    for path in lang_paths:
        for child in (PUBLIC / path).glob("*"):
            if child.is_dir() and child.name not in set(category_keys) | {"about"}:
                shutil.rmtree(child)
            elif child.is_file() and child.name not in ("index.html", "404.html"):
                child.unlink()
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
    clean_public(site_slugs(), [c.key for c in load_categories()], f"{key}.txt", [loc.path for loc in published()
                                                                               if not loc.is_source])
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
    not_found: dict[str, str] = {}

    # Home, category hubs, about and 404 in every published language. Each of the first three is a
    # page set: one URL per language, all listing each other (hreflang) and English as x-default.
    langs = published()
    table = site_i18n.english(categories, games)
    problems = site_i18n.check_all(table, sorted({g.name for g in games.values()}))
    if problems:
        for problem in problems:
            print(problem)
        print(f"{len(problems)} translation problems: fix them before building (tools/store_catalog/site_i18n.py)")
        return 1
    listed = [games[s] for c in categories for s in c.games]
    site_assets.collage(PUBLIC / "og.jpg", SITE_NAME, f"{len(games)} offline games. No ads, no account.",
                        [s for s in FEATURED if s in games] + [s for s in games if s not in FEATURED])
    for c in categories:
        site_assets.collage(PUBLIC / c.key / "og.jpg", c.name, f"{len(c.games)} free offline games. No ads.",
                            list(c.games))
    gates = quality_gates(list(games))
    page_sets = [""] + [f"{c.key}/" for c in categories] + ["about/"]
    alternates = {sub: [(code, loc.url(sub)) for loc in langs for code in loc.hreflang] for sub in page_sets}
    for loc in langs:
        T = Translator(loc, table)
        render.use(T)
        home_url, about_url = loc.url(), loc.url("about/")
        in_lang = {} if loc.is_source else {"inLanguage": loc.lang}

        def page(sub: str, *, head: dict, body: str, accent: str = "", nav: str = "") -> None:
            url = loc.url(sub)
            others = [other.og for other in langs if other != loc]
            pages[url] = render.shell(
                head=seo.head(url=url, og_locale=loc.og, og_alternates=others, alternates=alternates[sub], **head),
                body=body, accent=accent, nav=nav, english_href=f"{render.MOUNT}{sub}",
                alternates={other.path: other.href(sub) for other in langs})
            images[url] = [head["image"]]

        page("", nav="home", head=dict(
            title=T.text("home.title"), description=T.text("home.description", count=len(games)),
            image=f"{BASE}/og.jpg", image_alt=T.text("home.og_alt", site=SITE_NAME),
            graph=[seo.website(), org, {"@type": "CollectionPage", "@id": f"{home_url}#page", "url": home_url,
                                        "name": SITE_NAME, "isPartOf": {"@id": seo.SITE_ID}, "about": {"@id": seo.ORG_ID},
                                        **in_lang,
                                        "mainEntity": seo.item_list(T.text("home.list_name", site=SITE_NAME), listed)}]),
             body=render.home(categories, games, [s for s in FEATURED if s in games], {"games": len(games)}))
        for c in categories:
            members = [games[s] for s in c.games]
            url, name, h1 = loc.url(f"{c.key}/"), render.cat_name(c), T.text(f"cat.{c.key}.h1")
            description = T.text(f"cat.{c.key}.meta_description")
            page(f"{c.key}/", accent=c.accent, head=dict(
                title=T.text(f"cat.{c.key}.seo_title"), description=description, image=f"{c.url}og.jpg",
                image_alt=T.text("hub.og_alt", name=name),
                graph=[{"@type": "CollectionPage", "@id": f"{url}#page", "url": url, "name": h1,
                        "description": description, "isPartOf": {"@id": seo.SITE_ID}, **in_lang,
                        "mainEntity": seo.item_list(h1, members)},
                       seo.breadcrumbs([(SITE_NAME, home_url), (name, url)]), org]),
                 body=render.category_page(c, games))
        page("about/", nav="about", head=dict(
            title=T.text("about.title"), description=T.text("about.description"),
            image=f"{BASE}/og.jpg", image_alt=T.text("home.og_alt", site=SITE_NAME),
            graph=[{"@type": "AboutPage", "@id": f"{about_url}#page", "url": about_url,
                    "name": T.text("about.page_name", site=SITE_NAME), **in_lang,
                    "isPartOf": {"@id": seo.SITE_ID}, "about": {"@id": seo.ORG_ID}},
                   seo.breadcrumbs([(SITE_NAME, home_url), (T.text("about.crumb"), about_url)]), org]),
             body=site_pages.about(categories, games, gates, checked))
        not_found[loc.path] = render.shell(
            head=seo.head(title=T.text("nf.title"), description=T.text("nf.description"), url=home_url,
                          image=f"{BASE}/og.jpg", image_alt=SITE_NAME, noindex=True, og_locale=loc.og),
            body=site_pages.not_found(categories), english_href=render.MOUNT)

    # Game pages, privacy and terms stay English in phase 1; their language links go to each home.
    render.use(Translator(SOURCE, table))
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

    # Privacy, terms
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
    for path, text in not_found.items():
        write(PUBLIC / path / "404.html", text)

    site_assets.save_manifest()
    stamps = lastmod_for(pages, images)
    order = [f"{BASE}/"] + [c.url for c in categories] + [games[s].url for c in categories for s in c.games] \
        + [f"{BASE}/about/", privacy_url, terms_url]
    order += [loc.url(sub) for loc in langs if not loc.is_source for sub in page_sets]
    set_of = {loc.url(sub): sub for loc in langs for sub in page_sets}
    write(PUBLIC / "sitemap.xml", seo.sitemap([{"url": u, "lastmod": stamps[u], "images": images.get(u, []),
                                                "alternates": alternates.get(set_of.get(u), [])}
                                               for u in order]))
    write(PUBLIC / "robots.txt", seo.robots())
    write(PUBLIC / "llms.txt", seo.llms(categories, games, checked, [loc for loc in langs if not loc.is_source]))
    write(PUBLIC / "llms-full.txt", seo.llms_full(categories, games, render.generic_faq))
    print(f"pages {len(pages)} (+404), games {len(games)}, categories {len(categories)}, gates {gates}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
