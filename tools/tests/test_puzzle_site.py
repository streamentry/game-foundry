"""Checks on the built runlumi.app/games site in sites/puzzles/public.

Run after tools/store_catalog/site.py; CI runs it on the committed output, so it needs only
the standard library. It fails on anything that would hurt a player or a search engine: a
broken link or image, a missing title or canonical, invalid structured data, a store link to
a listing that is not live, or content the content checker rejects.
"""
from __future__ import annotations

import html
import json
import re
import sys
import unittest
from dataclasses import replace
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import site_content  # noqa: E402
import site_i18n  # noqa: E402
import site_model  # noqa: E402
import site_render  # noqa: E402
from site_locales import MOUNT as LOCALE_MOUNT, SOURCE, Locale, published  # noqa: E402

PUBLIC = ROOT / "sites" / "puzzles" / "public"
DATA = ROOT / "sites" / "puzzles" / "data"
BASE = "https://runlumi.app/games"
MOUNT = "/games/"
BROWSER_GAMES = "https://runlumi.app/webgames"
# The only pages on our own host outside /games/ that this site may link to.
# The browser version of a phone game may be linked only from that game's own page (tested below).
BROWSER_VERSIONS = {slug: f"{BROWSER_GAMES}/{entry['path']}" for slug, entry in json.loads(
    (DATA / "browser_versions.json").read_text(encoding="utf-8"))["games"].items()}
SIBLING_PAGES = frozenset({BROWSER_GAMES, *BROWSER_VERSIONS.values()})


class Page(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.tags: list[tuple[str, dict]] = []
        self.h1 = 0
        self.ids: set[str] = set()
        self.title = ""
        self._in_title = False
        self.jsonld: list[str] = []
        self._in_jsonld = False
        self.html_lang = ""
        self.html_dir = ""

    def handle_starttag(self, tag: str, attrs: list) -> None:
        attributes = dict(attrs)
        self.tags.append((tag, attributes))
        if "id" in attributes:
            self.ids.add(attributes["id"])
        if tag == "h1":
            self.h1 += 1
        if tag == "html":
            self.html_lang = attributes.get("lang", "")
            self.html_dir = attributes.get("dir", "ltr")
        if tag == "title":
            self._in_title = True
        if tag == "script" and attributes.get("type") == "application/ld+json":
            self._in_jsonld = True
            self.jsonld.append("")

    def handle_endtag(self, tag: str) -> None:
        if tag == "title":
            self._in_title = False
        if tag == "script":
            self._in_jsonld = False

    def handle_data(self, data: str) -> None:
        if self._in_title:
            self.title += data
        if self._in_jsonld:
            self.jsonld[-1] += data

    def meta(self, key: str, value: str) -> str | None:
        for tag, attrs in self.tags:
            if tag == "meta" and attrs.get(key) == value:
                return attrs.get("content")
        return None

    def link(self, rel: str) -> str | None:
        for tag, attrs in self.tags:
            if tag == "link" and attrs.get("rel") == rel:
                return attrs.get("href")
        return None

    def alternates(self) -> list[tuple[str, str]]:
        return [(a["hreflang"], a["href"]) for t, a in self.tags
                if t == "link" and a.get("rel") == "alternate" and a.get("hreflang")]


def locale_of(url: str) -> Locale:
    """The published language a page URL belongs to; English pages have no language segment."""
    first = url[len(BASE) + 1:].split("/")[0]
    return next((loc for loc in published() if loc.path and loc.path == first), SOURCE)


def parse(path: Path) -> Page:
    page = Page()
    page.feed(path.read_text(encoding="utf-8"))
    return page


def local_path(url: str) -> Path | None:
    """Map a /games/... or https://runlumi.app/games/... URL to a file in public/."""
    parsed = urlparse(url)
    if parsed.netloc and parsed.netloc != "runlumi.app":
        return None
    path = parsed.path
    if not path.startswith(MOUNT):
        return None
    inner = path[len(MOUNT):]
    target = PUBLIC / inner
    return target / "index.html" if inner == "" or inner.endswith("/") else target


def sitemap_urls() -> list[str]:
    return re.findall(r"<loc>([^<]+)</loc>", (PUBLIC / "sitemap.xml").read_text(encoding="utf-8"))


class PuzzleSiteTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.categories = json.loads((DATA / "categories.json").read_text(encoding="utf-8"))
        cls.live = json.loads((DATA / "store_live.json").read_text(encoding="utf-8"))["games"]
        cls.slugs = site_content.site_slugs()
        cls.urls = sitemap_urls()
        # The pages that exist in every published language, as paths under a language's home.
        cls.translated = ["", "about/"] + [f"{key}/" for key in cls.categories["categories"]]
        cls.pages = {url: parse(local_path(url)) for url in cls.urls}

    def test_content_passes_checker(self) -> None:
        problems = site_content.check_all(self.slugs)
        self.assertEqual([], [str(p) for p in problems])

    def test_every_game_and_category_has_a_page_in_the_sitemap(self) -> None:
        expected = {f"{BASE}/", f"{BASE}/about/", f"{BASE}/privacy/", f"{BASE}/terms/"}
        expected |= {f"{BASE}/{key}/" for key in self.categories["categories"]}
        expected |= {f"{BASE}/{slug}/" for slug in self.slugs}
        expected |= {loc.url(sub) for loc in published() for sub in self.translated}
        self.assertEqual(expected, set(self.urls))
        self.assertEqual(len(self.urls), len(set(self.urls)), "sitemap has duplicates")
        for url in self.urls:
            self.assertTrue(local_path(url).is_file(), url)

    def test_head_metadata(self) -> None:
        for url, page in self.pages.items():
            with self.subTest(url=url):
                loc = locale_of(url)
                self.assertEqual((loc.lang, loc.dir), (page.html_lang, page.html_dir))
                self.assertEqual(1, page.h1, "exactly one h1")
                title_width = site_i18n.width(page.title)  # CJK characters count double
                self.assertTrue(10 <= title_width <= 70, f"title width {title_width}: {page.title}")
                description = page.meta("name", "description") or ""
                description_width = site_i18n.width(description)
                self.assertTrue(70 <= description_width <= 160, f"description width {description_width}")
                self.assertEqual(url, page.link("canonical"))
                self.assertEqual(url, page.meta("property", "og:url"))
                image = page.meta("property", "og:image")
                self.assertTrue(image and local_path(image) and local_path(image).is_file(), image)

    def test_translations_are_complete_and_current(self) -> None:
        table, names = site_i18n.context()
        self.assertEqual([], site_i18n.check_all(table, names))

    def test_language_alternates_are_reciprocal(self) -> None:
        """Every translated page set lists all its languages, itself and x-default, the same way on each page."""
        for sub in self.translated:
            expected = sorted((code, loc.url(sub)) for loc in published() for code in loc.hreflang)
            for loc in published():
                with self.subTest(url=loc.url(sub)):
                    self.assertEqual(expected, sorted(self.pages[loc.url(sub)].alternates()))
        for url in set(self.urls) - {loc.url(sub) for loc in published() for sub in self.translated}:
            with self.subTest(url=url):
                self.assertEqual([], self.pages[url].alternates(), "an English-only page has no alternates")

    def test_every_page_links_to_every_language(self) -> None:
        for url, page in self.pages.items():
            loc = locale_of(url)
            sub = url[len(loc.url()):]
            sub = sub if sub in self.translated else ""
            links = {a["href"]: a for t, a in page.tags if t == "a" and a.get("hreflang") and a.get("lang")}
            for other in published():
                with self.subTest(url=url, language=other.lang):
                    link = links.get(other.href(sub))
                    self.assertIsNotNone(link, f"no link to {other.href(sub)}")
                    self.assertEqual(other.lang, link["lang"])
                    self.assertEqual("true" if other == loc else None, link.get("aria-current"))

    def test_machine_translations_say_so_and_link_to_english(self) -> None:
        for loc in published():
            for sub in self.translated:
                text = local_path(loc.url(sub)).read_text(encoding="utf-8")
                with self.subTest(url=loc.url(sub)):
                    self.assertEqual(loc.review == "machine", '<p class="mt-note">' in text)
                    if loc.review == "machine":
                        note = text.split('<p class="mt-note">')[1].split("</p>")[0]
                        self.assertIn(f'href="{LOCALE_MOUNT}{sub}"', note)

    def test_font_ranges_match_the_font_files(self) -> None:
        css = (PUBLIC / "style.css").read_text(encoding="utf-8")
        source = (ROOT / "tools" / "store_catalog" / "site_fonts.py").read_text(encoding="utf-8")
        source = re.sub(r'"\s*\n\s*"', "", source)
        faces = re.findall(r'src:url\("fonts/([\w-]+\.woff2)"\)[^}]*unicode-range:([^}]+)\}', css)
        self.assertEqual(3, len(faces))
        for name, unicodes in faces:
            with self.subTest(font=name):
                self.assertTrue((PUBLIC / "fonts" / name).is_file())
                self.assertIn(f'"{unicodes}"', source)

    def test_titles_and_descriptions_are_unique(self) -> None:
        titles = [p.title for p in self.pages.values()]
        descriptions = [p.meta("name", "description") for p in self.pages.values()]
        self.assertEqual(len(titles), len(set(titles)), "duplicate <title>")
        self.assertEqual(len(descriptions), len(set(descriptions)), "duplicate meta description")

    def test_structured_data_is_valid_json_with_known_types(self) -> None:
        for url, page in self.pages.items():
            with self.subTest(url=url):
                self.assertEqual(1, len(page.jsonld))
                data = json.loads(page.jsonld[0])
                self.assertEqual("https://schema.org", data["@context"])
                types = []
                for node in data["@graph"]:
                    kind = node["@type"]
                    types += kind if isinstance(kind, list) else [kind]
                if url.rstrip("/").split("/")[-1] in self.slugs:
                    self.assertIn("VideoGame", types)
                    self.assertIn("MobileApplication", types)
                    self.assertIn("FAQPage", types)
                    self.assertIn("BreadcrumbList", types)
                    self.assertNotIn("AggregateRating", json.dumps(data), "no ratings may be marked up")

    def test_internal_links_and_images_resolve(self) -> None:
        for url, page in self.pages.items():
            for tag, attrs in page.tags:
                ref = attrs.get("href") if tag in ("a", "link") else attrs.get("src") if tag == "img" else None
                if not ref or ref.startswith(("mailto:", "#")) or ref in SIBLING_PAGES:
                    continue
                target = local_path(ref.split("#")[0])
                if target is None:
                    with self.subTest(url=url, ref=ref):
                        host = urlparse(ref).netloc
                        self.assertTrue(host and host != "runlumi.app", f"{ref} leaves /games/ on our own host")
                    continue
                with self.subTest(url=url, ref=ref):
                    self.assertTrue(target.is_file(), f"{ref} -> {target}")
                fragment = urlparse(ref).fragment
                if fragment and target.name == "index.html":
                    with self.subTest(url=url, fragment=ref):
                        self.assertIn(fragment, parse(target).ids)

    def test_every_page_links_to_the_browser_games(self) -> None:
        for url, page in self.pages.items():
            with self.subTest(url=url):
                self.assertIn(BROWSER_GAMES, [a.get("href") for t, a in page.tags if t == "a"])
        for name in ("llms.txt", "llms-full.txt"):
            with self.subTest(file=name):
                self.assertIn(BROWSER_GAMES, (PUBLIC / name).read_text(encoding="utf-8"))

    def test_only_the_same_game_links_to_its_browser_version(self) -> None:
        self.assertLessEqual(set(BROWSER_VERSIONS), set(self.slugs))
        self.assertEqual(len(BROWSER_VERSIONS), len(set(BROWSER_VERSIONS.values())), "one browser game, one phone game")
        wanted = {f"{BASE}/{slug}/": [link] for slug, link in BROWSER_VERSIONS.items()}
        for link in BROWSER_VERSIONS.values():
            self.assertRegex(link, r"^https://runlumi\.app/webgames/[a-z0-9]+(?:-[a-z0-9]+)*$")
        for url, page in self.pages.items():
            links = [a["href"] for t, a in page.tags if t == "a" and a.get("href", "").startswith(BROWSER_GAMES + "/")]
            with self.subTest(url=url):
                self.assertEqual(wanted.get(url, []), links)
        for slug, link in BROWSER_VERSIONS.items():
            for name in ("llms.txt", "llms-full.txt"):
                with self.subTest(slug=slug, file=name):
                    self.assertEqual(1, len(re.findall(re.escape(link) + r"(?![\w-])", (PUBLIC / name).read_text(encoding="utf-8"))))

    def test_images_have_dimensions_and_alt(self) -> None:
        for url, page in self.pages.items():
            for tag, attrs in page.tags:
                if tag != "img":
                    continue
                with self.subTest(url=url, src=attrs.get("src")):
                    self.assertIn("alt", attrs)
                    self.assertTrue(attrs.get("width") and attrs.get("height"))

    def test_store_links_only_for_live_listings(self) -> None:
        for slug in self.slugs:
            page = self.pages[f"{BASE}/{slug}/"]
            hrefs = {attrs.get("href") for tag, attrs in page.tags if tag == "a"}
            apple, play = self.live[slug]["apple"], self.live[slug]["play"]
            with self.subTest(slug=slug):
                self.assertEqual(bool(apple.get("live")), apple.get("url") in hrefs)
                self.assertEqual(bool(play.get("live")), play.get("url") in hrefs)
                apple_links = {h for h in hrefs if h and "apps.apple.com" in h}
                play_links = {h for h in hrefs if h and "play.google.com" in h}
                self.assertLessEqual(len(apple_links), 1)
                self.assertLessEqual(len(play_links), 1)

    def test_app_store_banner_only_on_live_apple_game_pages(self) -> None:
        """iPhone Safari offers the install from Apple's own banner; other pages and unreleased games get none."""
        wanted = {f"{BASE}/{slug}/": f"app-id={self.live[slug]['apple']['id']}"
                  for slug in self.slugs if self.live[slug]["apple"].get("live")}
        self.assertTrue(wanted)
        for url, page in self.pages.items():
            with self.subTest(url=url):
                self.assertEqual(wanted.get(url), page.meta("name", "apple-itunes-app"))

    def test_every_game_page_shows_both_stores(self) -> None:
        """A button where the listing is live, and "soon" where it is not, so neither platform is left out."""
        for slug in self.slugs:
            block = re.search(r'<div class="get">.*?</div>', (PUBLIC / slug / "index.html").read_text(encoding="utf-8"), re.S)
            with self.subTest(slug=slug):
                self.assertIsNotNone(block)
                for store, name in (("apple", "App Store"), ("play", "Google Play")):
                    entry = self.live[slug][store]
                    shown = f'href="{entry["url"]}"' if entry.get("live") else f"{name}: soon"
                    self.assertIn(shown, block.group(0))

    def test_never_submitted_games_are_not_called_in_review(self) -> None:
        """"In store review" is a claim: a game marked submitted=false says "Coming soon" instead,
        and no unreleased game claims it can be downloaded."""
        categories = site_model.load_categories()
        games = site_model.load_games(categories)
        table = site_i18n.english(categories, games)
        unreleased = {"apple": {"live": False}, "play": {"live": False}}
        game = games[self.slugs[0]]
        site_render.use(site_i18n.Translator(SOURCE, table))
        never = replace(game, store=site_model.Store(**unreleased, submitted=False))
        waiting = replace(game, store=site_model.Store(**unreleased))
        self.assertEqual("Coming soon", site_render.where(never))
        self.assertEqual("In store review", site_render.where(waiting))
        self.assertNotIn("download", site_render.generic_faq(never)[0][1])
        for url, page_slug in ((f"{BASE}/{slug}/", slug) for slug in self.slugs):
            if self.live[page_slug].get("submitted") is False:
                card = re.compile(rf'href="/games/{page_slug}/".*?class="where">([^<]*)<')
                labels = [label for other in self.urls for label in card.findall(local_path(other).read_text(encoding="utf-8"))]
                with self.subTest(url=url):
                    self.assertTrue(labels)
                    self.assertFalse({"In store review"} & set(labels))

    def test_game_pages_answer_the_basics(self) -> None:
        for slug in self.slugs:
            text = (PUBLIC / slug / "index.html").read_text(encoding="utf-8")
            with self.subTest(slug=slug):
                for anchor in ('id="how-to-play"', 'id="faq"', 'id="facts"', 'id="help"', "mailto:"):
                    self.assertIn(anchor, text)

    def test_pages_are_built_from_the_current_content(self) -> None:
        """Catches an en.json edit that was committed without rebuilding the site."""
        for slug in self.slugs:
            content = site_content.load(slug)
            text = html.unescape((PUBLIC / slug / "index.html").read_text(encoding="utf-8"))
            with self.subTest(slug=slug):
                self.assertIn(content["answer"], text)
                self.assertIn(f"<title>{content['seo_title']}</title>", text)
                for step in content["how_to_play"]:
                    self.assertIn(step, text)
                for item in content["faq"]:
                    self.assertIn(item["a"], text)

    def test_sitemap_images_exist(self) -> None:
        xml = (PUBLIC / "sitemap.xml").read_text(encoding="utf-8")
        images = re.findall(r"<image:loc>([^<]+)</image:loc>", xml)
        self.assertGreater(len(images), len(self.slugs))
        for image in images:
            self.assertTrue(local_path(image).is_file(), image)
        for stamp in re.findall(r"<lastmod>([^<]+)</lastmod>", xml):
            self.assertRegex(stamp, r"^\d{4}-\d{2}-\d{2}$")

    def test_not_found_page_is_noindex(self) -> None:
        page = parse(PUBLIC / "404.html")
        self.assertIn("noindex", page.meta("name", "robots") or "")
        self.assertEqual(1, page.h1)

    def test_llms_txt_lists_every_game(self) -> None:
        llms = (PUBLIC / "llms.txt").read_text(encoding="utf-8")
        full = (PUBLIC / "llms-full.txt").read_text(encoding="utf-8")
        for slug in self.slugs:
            self.assertIn(f"{BASE}/{slug}/", llms)
            self.assertIn(f"{BASE}/{slug}/", full)

    def test_no_insecure_references(self) -> None:
        for url in self.urls:
            text = local_path(url).read_text(encoding="utf-8")
            with self.subTest(url=url):
                self.assertNotRegex(text, r'(?:src|href)="http://')

    def test_no_inline_styles_or_scripts(self) -> None:
        """Inline styles and event handlers are forbidden; every public page loads the disclosed analytics script."""
        for url in self.urls:
            text = local_path(url).read_text(encoding="utf-8")
            with self.subTest(url=url):
                self.assertNotRegex(text, r"<style|\sstyle=|\son[a-z]+=")
                scripts = re.findall(r"<script[^>]*>", text)
                expected = ['<script type="application/ld+json">']
                expected.append('<script defer src="/games/landing-analytics.js">')
                self.assertEqual(expected, scripts)

    def test_website_analytics_is_disclosed(self) -> None:
        """If the Worker's CSP lets the Cloudflare Web Analytics beacon run, the privacy policy must
        say so, and the home page must not say that nothing is collected without naming the games."""
        worker = (ROOT / "sites" / "puzzles" / "src" / "worker.js").read_text(encoding="utf-8")
        if "cloudflareinsights" not in worker:
            self.skipTest("the CSP does not allow website analytics")
        privacy = (PUBLIC / "privacy" / "index.html").read_text(encoding="utf-8")
        self.assertIn("Every public page on this website uses Google Analytics", privacy)
        self.assertIn("Cloudflare Web Analytics", privacy)
        analytics = (PUBLIC / "landing-analytics.js").read_text(encoding="utf-8")
        self.assertIn("G-V8Y0WNBFML", analytics)
        self.assertIn("location.pathname", analytics)
        self.assertNotIn("location.search", analytics)
        css = (PUBLIC / "style.css").read_text(encoding="utf-8")
        self.assertRegex(css, r"\.analytics-disclosure\{[^}]*max-width:72ch[^}]*margin:1\.25rem auto 0")
        for url in self.urls:
            with self.subTest(url=url):
                text = local_path(url).read_text(encoding="utf-8")
                self.assertIn('<script defer src="/games/landing-analytics.js">', text)
                self.assertIn('class="analytics-disclosure"', text)
        home = (PUBLIC / "index.html").read_text(encoding="utf-8")
        self.assertNotIn("<strong>Nothing collected</strong>", home)
        self.assertIn("Cloudflare Web Analytics", (PUBLIC / "llms.txt").read_text(encoding="utf-8"))

    def test_game_statistics_are_disclosed_and_never_denied(self) -> None:
        """Since 2026-12-19 every game sends anonymous usage statistics by default. The privacy policy
        must say what is sent, where, how long it is kept and how to turn it off, and no built page may
        still promise that the games collect or send nothing: that would mislead players and the stores."""
        privacy = html.unescape((PUBLIC / "privacy" / "index.html").read_text(encoding="utf-8"))
        for fact in ("telemetry.runlumi.app", "Share anonymous usage statistics", "random install ID",
                     "90 days", "does not store your IP address"):
            self.assertIn(fact, privacy)
        built = [local_path(url) for url in self.urls] + [PUBLIC / "llms.txt", PUBLIC / "llms-full.txt"]
        for path in built:
            with self.subTest(path=str(path.relative_to(PUBLIC))):
                hit = site_content.FALSE_PRIVACY.search(html.unescape(path.read_text(encoding="utf-8")))
                self.assertIsNone(hit, hit and hit.group(0))

    def test_false_privacy_claims_are_caught(self) -> None:
        """The content checker refuses the old claims but keeps the ones that stay true."""
        for claim in ("no ads, no account and no data collection", "The game collects nothing.",
                      "no analytics", "makes no network calls", "Zero Telemetry", "nothing leaves your device"):
            self.assertIsNotNone(site_content.FALSE_PRIVACY.search(claim), claim)
        for truth in ("No ads, no account, plays offline.", "Progress stays on your device.",
                      "Anonymous usage statistics you can switch off."):
            self.assertIsNone(site_content.FALSE_PRIVACY.search(truth), truth)

    def test_page_weight(self) -> None:
        for url in self.urls:
            size = local_path(url).stat().st_size
            with self.subTest(url=url):
                self.assertLess(size, 80_000, "HTML over 80 KB")
        for icon in PUBLIC.glob("*/icon-192.webp"):
            self.assertLess(icon.stat().st_size, 40_000, icon)
        for shot in PUBLIC.glob("*/shot-*.webp"):
            self.assertLess(shot.stat().st_size, 120_000, shot)

    def test_localized_404_pages_have_lang_dir_noindex_and_valid_links(self) -> None:
        for loc in published():
            path = (PUBLIC / loc.path / "404.html") if loc.path else (PUBLIC / "404.html")
            with self.subTest(language=loc.lang, path=str(path.relative_to(PUBLIC))):
                self.assertTrue(path.is_file(), f"missing 404.html for {loc.lang}")
                page = parse(path)
                self.assertEqual((loc.lang, loc.dir), (page.html_lang, page.html_dir))
                robots = (page.meta("name", "robots") or "").lower()
                self.assertIn("noindex", robots)
                for tag, attrs in page.tags:
                    ref = attrs.get("href") if tag in ("a", "link") else attrs.get("src") if tag == "img" else None
                    if not ref or ref.startswith(("mailto:", "#")) or ref in SIBLING_PAGES:
                        continue
                    target = local_path(ref.split("#")[0])
                    if target is not None:
                        self.assertTrue(target.is_file(), f"broken link {ref} -> {target}")

    def test_site_data_lastmod_and_assets_are_valid(self) -> None:
        lastmod = json.loads((DATA / "lastmod.json").read_text(encoding="utf-8"))
        self.assertGreaterEqual(len(lastmod), 242)
        for url, entry in lastmod.items():
            self.assertTrue(url.startswith("https://runlumi.app/games/"), f"unexpected URL {url!r}")
            self.assertIsInstance(entry, dict, f"bad entry for {url}")
            self.assertRegex(entry.get("hash", ""), r"^[0-9a-f]{16}$", f"bad hash for {url}")
            self.assertRegex(entry.get("lastmod", ""), r"^\d{4}-\d{2}-\d{2}$", f"bad lastmod for {url}")

        assets = json.loads((DATA / "assets.json").read_text(encoding="utf-8"))
        self.assertGreaterEqual(len(assets), 663)
        for rel, digest in assets.items():
            self.assertRegex(digest, r"^[0-9a-f]{16,64}$", f"bad digest for {rel}")
            self.assertTrue((PUBLIC / rel).is_file(), f"missing asset file {rel}")

    def test_categories_json_and_site_i18n_parity(self) -> None:
        cats = json.loads((DATA / "categories.json").read_text(encoding="utf-8"))
        self.assertEqual(cats.get("schema_version"), 1)
        order = cats.get("order", [])
        mapping = cats.get("categories", {})
        self.assertGreaterEqual(len(order), 7)
        self.assertEqual(len(order), len(set(order)), "duplicate category in order")
        self.assertEqual(set(order), set(mapping.keys()), "categories.json order/keys mismatch")

        i18n_dir = ROOT / "sites" / "puzzles" / "i18n"
        files = sorted(i18n_dir.glob("*.json"))
        self.assertGreaterEqual(len(files), 14)
        expected_keys: set[str] | None = None
        for path in files:
            data = json.loads(path.read_text(encoding="utf-8"))
            self.assertEqual(set(data.keys()), {"entries", "lang", "review"}, path.name)
            entries = data["entries"]
            self.assertGreaterEqual(len(entries), 356, path.name)
            if expected_keys is None:
                expected_keys = set(entries.keys())
            else:
                self.assertEqual(set(entries.keys()), expected_keys, f"entry key drift in {path.name}")
            for key, val in entries.items():
                self.assertIsInstance(val, dict, f"{path.name}:{key}")
                self.assertTrue(isinstance(val.get("en"), str) and val["en"].strip(), f"{path.name}:{key}: blank en")
                self.assertTrue(isinstance(val.get("text"), str) and val["text"].strip(), f"{path.name}:{key}: blank text")

    def test_site_store_live_json_is_valid(self) -> None:
        data = json.loads((DATA / "store_live.json").read_text(encoding="utf-8"))
        self.assertEqual(set(data.keys()), {"checked", "country", "developer", "games"})
        self.assertRegex(data["checked"], r"^\d{4}-\d{2}-\d{2}$")
        self.assertRegex(data["country"], r"^[A-Z]{2}$")
        for key in ("apple", "google_play"):
            self.assertTrue(data["developer"].get(key, "").startswith("https://"), f"bad developer {key} URL")
        games = data["games"]
        self.assertGreaterEqual(len(games), 105)
        for slug, entry in games.items():
            self.assertTrue((ROOT / "games" / slug).is_dir(), f"missing games/{slug}")
            for store in ("apple", "play"):
                if store in entry:
                    self.assertIsInstance(entry[store].get("live"), bool, f"{slug}.{store}.live")
                    url = entry[store].get("url")
                    if entry[store]["live"] or url:
                        self.assertTrue((url or "").startswith("https://"), f"{slug}.{store}.url")


if __name__ == "__main__":
    unittest.main()
