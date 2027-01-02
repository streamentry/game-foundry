"""HTML for runlumi.app/games: the page shell, shared parts, and home, category and game pages.

All links are root-relative (/games/...) so every page, including the 404, works at any
depth. Text is escaped here; content files hold plain text, never HTML.
"""
from __future__ import annotations

from html import escape
from urllib.parse import quote

from site_content import ROOT
from site_i18n import Translator
from site_locales import MOUNT, SOURCE, Locale, published
from site_model import (BASE, BROWSER_GAMES, EMAIL, PUBLISHER, SITE_NAME, Category, Game, human_date, megabytes,
                        related)

CHECKED_MARK = "<!--checked-->"  # wraps the snapshot date so lastmod ignores it
HREFLANG_EN = ' hreflang="en"'  # on links from a translated page to an English-only page

# The Lumi folded-L mark, read unchanged from the brand file (Cloudjet property; see
# sites/puzzles/theme/BRAND-NOTICE.md). The catalog site follows the Lumi brand; the games do not.
BRAND_SVG = (ROOT / "sites" / "puzzles" / "theme" / "lumi-logo.svg").read_text(encoding="utf-8").strip()
BRAND_MARK = BRAND_SVG.replace(' xmlns="http://www.w3.org/2000/svg"', ' aria-hidden="true" focusable="false"', 1)
PHONE = ('<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><rect x="6" y="2" width="12" height="20" rx="3" '
         'fill="none" stroke="currentColor" stroke-width="2"/><path d="M10 18.5h4" stroke="currentColor" stroke-width="2" '
         'stroke-linecap="round"/></svg>')


def e(text: str) -> str:
    return escape(str(text), quote=True)


# The language being rendered. site.py calls use() before each page; English is the default.
T: Translator | None = None
LOC: Locale = SOURCE


def use(translator: Translator) -> None:
    global T, LOC
    T, LOC = translator, translator.loc


def no_translate() -> str:
    """translate="no" on names in translated pages, so browser translation leaves them alone."""
    return "" if LOC.is_source else ' translate="no"'


def lang_attrs(loc: Locale) -> str:
    return f' lang="{loc.lang}" dir="{loc.dir}"'


def languages(alternates: dict[str, str] | None) -> str:
    """Footer language links. `alternates` maps a locale path to this page in that language;
    without it (an English-only page) every link goes to that language's home."""
    items = []
    for loc in published():
        href = (alternates or {}).get(loc.path, loc.mount)
        current = ' aria-current="true"' if loc == LOC else ""
        rtl = ' dir="rtl"' if loc.dir == "rtl" else ""
        items.append(f'<li><a href="{href}" lang="{loc.lang}" hreflang="{loc.hreflang[0]}"{rtl}{current}>'
                     f'{e(loc.autonym)}</a></li>')
    label = e(T.text("footer.languages"))
    return f'<nav class="langs" aria-label="{label}"><h2>{label}</h2><ul>{"".join(items)}</ul></nav>'


def machine_note(english_href: str) -> str:
    if LOC.review != "machine":
        return ""
    link = f'<a href="{english_href}" hreflang="en" lang="en">'
    return f'<p class="mt-note">{T.html("machine.note", markup={"a": link, "/a": "</a>"})}</p>\n'


def shell(*, head: str, body: str, accent: str = "", nav: str = "", alternates: dict[str, str] | None = None,
          english_href: str = "") -> str:
    body_class = f' class="accent-{accent}"' if accent else ""
    extra_font = (f'<link rel="preload" href="{MOUNT}fonts/geist-{LOC.font}.woff2" as="font" type="font/woff2" '
                  f'crossorigin>\n') if LOC.font else ""
    note = machine_note(english_href or MOUNT)
    if note:
        body = body.replace('<main id="main">', '<main id="main">' + note, 1)
    disclosure = '<p class="analytics-disclosure">' + T.html("analytics.note", markup={
        "a": '<a href="https://policies.google.com/privacy">', "/a": "</a>"}) + "</p>"
    start = body.find('<p class="analytics-disclosure">')
    if start >= 0:
        end = body.find('</p>', start)
        body = body[:start] + disclosure + body[end + 4:]
    else:
        body = body.replace('</main>', disclosure + '</main>', 1)
    return f"""<!doctype html>
<html{lang_attrs(LOC)}>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light">
<meta name="theme-color" content="#f4f0e8">
<link rel="preload" href="{MOUNT}fonts/geist-wght.woff2" as="font" type="font/woff2" crossorigin>
{extra_font}<link rel="stylesheet" href="{MOUNT}style.css">
<link rel="icon" href="{MOUNT}favicon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="{MOUNT}logo.png">
<link rel="alternate" type="text/plain" title="{e(T.text("shell.llms_title"))}" href="{MOUNT}llms.txt">
{head}
<script defer src="/games/landing-analytics.js"></script>
</head>
<body{body_class}>
<a class="skip" href="#main">{T.html("shell.skip")}</a>
{masthead(nav)}
{body}

{colophon(alternates)}
</body>
</html>
"""


def masthead(active: str) -> str:
    def item(key: str, href: str, label: str) -> str:
        current = ' aria-current="page"' if key == active else ""
        return f'<li><a href="{href}"{current}>{label}</a></li>'
    home = LOC.mount
    return (f'<header class="masthead"><div class="wrap"><a class="brand" href="{home}">{BRAND_MARK}'
            f'<span{no_translate()}>{SITE_NAME}</span></a><nav aria-label="{e(T.text("nav.main"))}"><ul>'
            f'{item("home", home + "#games", T.html("nav.games"))}{item("about", home + "about/", T.html("nav.about"))}'
            f"</ul></nav></div></header>")


_FOOTER_CATEGORIES: list[Category] = []


def set_footer_categories(categories: list[Category]) -> None:
    _FOOTER_CATEGORIES[:] = categories


def cat_name(c: Category) -> str:
    return T.text(f"cat.{c.key}.name")


def colophon(alternates: dict[str, str] | None = None) -> str:
    home = LOC.mount
    en = "" if LOC.is_source else ' hreflang="en"'
    cats = "".join(f'<li><a href="{home}{c.key}/">{e(cat_name(c))}</a></li>' for c in _FOOTER_CATEGORIES)
    email = f'<a href="mailto:{EMAIL}">{EMAIL}</a>'
    return f"""<footer class="colophon"><div class="wrap"><div class="cols">
<section><h2>{T.html("footer.types")}</h2><ul>{cats}</ul></section>
<section><h2>{SITE_NAME}</h2><ul><li><a href="{home}">{T.html("footer.all")}</a></li><li><a href="{BROWSER_GAMES}"{en}>{T.html("footer.browser")}</a></li>
<li><a href="{home}about/">{T.html("footer.about")}</a></li>
<li><a href="{MOUNT}privacy/"{en}>{T.html("footer.privacy")}</a></li><li><a href="{MOUNT}terms/"{en}>{T.html("footer.terms")}</a></li></ul></section>
<section><h2>{T.html("footer.help")}</h2><p>{T.html("footer.help_text", markup={"email": email})}</p></section>
</div>{languages(alternates)}<p class="legal">{T.html("footer.legal", quote=True, publisher=PUBLISHER)}</p></div></footer>"""


def where(game: Game) -> str:
    devices = game.store.devices()
    if devices:
        return " · ".join(devices)
    return T.text("card.in_review" if game.store.submitted else "card.soon")


def game_type(game: Game) -> str:
    return T.text(f"game.{game.slug}.type")


def card(game: Game, *, lazy: bool, blurb: bool = False) -> str:
    loading = 'loading="lazy" decoding="async"' if lazy else 'decoding="async"'
    extra = ""
    if blurb:
        extra = f'<span class="blurb">{e(T.text(f"game.{game.slug}.blurb"))}</span>'
    en = "" if LOC.is_source else ' hreflang="en"'
    return (f'<li><a href="{MOUNT}{game.slug}/"{en}><img src="{MOUNT}{game.slug}/icon-192.webp" width="68" height="68" '
            f'alt="" {loading}><span><span class="type">{e(game_type(game))}</span><span class="name"{no_translate()}>'
            f'{e(game.name)}</span>{extra}<span class="where">{e(where(game))}</span></span></a></li>')


def crumbs(trail: list[tuple[str, str]]) -> str:
    items = []
    for i, (name, href) in enumerate(trail):
        last = i == len(trail) - 1
        items.append(f'<li><span aria-current="page">{e(name)}</span></li>' if last
                     else f'<li><a href="{href}">{e(name)}</a></li>')
    return f'<nav class="crumbs" aria-label="{e(T.text("nav.breadcrumb"))}"><ol>{"".join(items)}</ol></nav>'


# ---------------------------------------------------------------- home

def home(categories: list[Category], games: dict[str, Game], featured: list[str], counts: dict) -> str:
    base = LOC.mount
    fan = "".join(f'<img src="{MOUNT}{slug}/icon-192.webp" width="152" height="152" alt="" decoding="async">'
                  for slug in featured)
    jump = "".join(f'<li class="accent-{c.accent}"><a href="#{c.key}">{e(cat_name(c))} <small>{len(c.games)}</small></a></li>'
                   for c in categories)
    shelves = []
    seen = 0
    for c in categories:
        items = []
        for slug in c.games:
            items.append(card(games[slug], lazy=seen >= 8))
            seen += 1
        shelves.append(f"""<section class="shelf accent-{c.accent}" id="{c.key}" aria-labelledby="h-{c.key}">
<div class="shelf-head"><div><h2 id="h-{c.key}"><a href="{base}{c.key}/">{e(cat_name(c))}</a></h2></div><p>{e(T.text(f"cat.{c.key}.lead"))}</p></div>
<ul class="cards">{"".join(items)}</ul></section>""")
    privacy = f'<a href="{MOUNT}privacy/"{"" if LOC.is_source else HREFLANG_EN}>'
    return f"""<main id="main"><div class="wrap">
<section class="home-hero" aria-labelledby="h-home"><div>
<p class="kicker">{T.html("home.kicker", count=counts['games'])}</p>
<h1 id="h-home">{T.html("home.h1")}</h1>
<p class="lede">{T.html("home.lede")}</p>
<ul class="promise">
<li><strong>{T.html("home.p1.title")}</strong><span>{T.html("home.p1.text")}</span></li>
<li><strong>{T.html("home.p2.title")}</strong><span>{T.html("home.p2.text")}</span></li>
<li><strong>{T.html("home.p3.title")}</strong><span>{T.html("home.p3.text", markup={"a": privacy, "/a": "</a>"})}</span></li>
</ul></div>
<div class="fan" aria-hidden="true">{fan}</div></section>
<nav aria-label="{e(T.text("home.types"))}"><ul class="jump" id="games">{jump}</ul></nav>
{"".join(shelves)}
<p class="analytics-disclosure">This site uses Google Analytics on every page to count visits. Page URLs are sent without query or fragment values. Google may use cookies and process device and usage data. <a href="https://policies.google.com/privacy">Google privacy policy</a>.</p>
</div></main>"""


# ---------------------------------------------------------------- category

def category_page(c: Category, games: dict[str, Game]) -> str:
    items = "".join(card(games[slug], lazy=i >= 6, blurb=True) for i, slug in enumerate(c.games))
    body = "".join(f"<p>{e(T.text(f'cat.{c.key}.body.{i}'))}</p>" for i in range(len(c.body)))
    return f"""<main id="main"><div class="wrap">
{crumbs([(SITE_NAME, LOC.mount), (cat_name(c), "")])}
<section class="prose read hub-intro">
<p class="kicker">{T.html("hub.kicker", count=len(c.games))}</p>
<h1>{e(T.text(f"cat.{c.key}.h1"))}</h1><p class="lede">{e(T.text(f"cat.{c.key}.lead"))}</p>{body}</section>
<ul class="cards wide">{items}</ul>
</div></main>"""


# ---------------------------------------------------------------- game

def store_buttons(game: Game) -> str:
    """Always both stores: a button where the listing is public, plain text where it is not out yet."""
    slots = []
    for live, store, device, name in ((game.store.apple_live, game.store.apple, "iPhone", "App Store"),
                                      (game.store.play_live, game.store.play, "Android", "Google Play")):
        label = f"<span><small>{device}</small>{name}"
        if live:
            slots.append(f'<a class="btn" href="{e(store["url"])}" rel="noopener">{PHONE}{label}</span></a>')
        else:
            slots.append(f'<span class="btn soon">{PHONE}{label}: soon</span></span>')
    note = "" if game.store.any_live else f'<p class="note">{e(game.name)} is not available to download yet.</p>'
    return f'<div class="get">{"".join(slots)}</div>{note}'


def browser_link(game: Game) -> str:
    """For a visitor on a computer, or before the phone game is out: the same game, playable at once."""
    if not game.browser:
        return ""
    return (f'<p class="try"><a href="{e(game.browser.url)}">Play {e(game.browser.name)} in your browser</a> '
            f'It is free, with nothing to install. This is our separate browser version, so its look, options and '
            f'progress are its own.</p>')


def generic_faq(game: Game) -> list[tuple[str, str]]:
    n = game.name
    devices = game.store.devices()
    if devices:
        parts = []
        if game.store.apple_live:
            apple_devices = "iPhone and iPad" if game.store.apple.get("ipad") else "iPhone"
            os_note = f" (iOS {game.store.apple['minimum_os']} or later)" if game.store.apple.get("minimum_os") else ""
            parts.append(f"{apple_devices}{os_note} from the App Store")
        if game.store.play_live:
            parts.append("Android from Google Play")
        where_answer = f"{n} is available for " + " and for ".join(parts) + "."
        if not game.store.play_live:
            where_answer += " It is not on Google Play yet."
        elif not game.store.apple_live:
            where_answer += " It is not on the App Store yet."
    else:
        where_answer = f"{n} is not available to download yet."
    return [
        (f"Is {n} free?", (f"Yes. {n} is free to download and play." if game.store.any_live else f"{n} will be free.")
                          + " There are no ads, no in-app purchases and no subscription."),
        (f"Does {n} work offline?", f"Yes. {n} plays fully offline, with no account or sign-in. You can play with Wi-Fi and mobile data turned off."),
        (f"Which devices can I play {n} on?", where_answer),
        (f"Does {n} collect any data?", f"Only anonymous usage statistics, such as when the game is opened and how long a session lasts, "
                                         f"sent to our own server with a random install ID that is not linked to you. You can turn this off in "
                                         f"Settings, which also deletes that ID from your device. We use these statistics to count monthly active "
                                         f"players by game, not to identify you or show ads. {n} has no ads, no account and no third-party analytics. "
                                         f"The statistics are not sold or shared."),
        (f"Where is my progress saved in {n}?", game.progress_note),
    ]


def facts(game: Game, checked: str) -> str:
    rows = [("Price", "Free: no ads, no in-app purchases"), ("Works offline", "Yes, no account needed"),
            ("Data collected", f'Anonymous usage statistics, can be turned off (<a href="{MOUNT}privacy/">privacy policy</a>)')]
    devices = game.store.devices()
    rows.append(("Devices", e(", ".join(devices)) if devices else "Not available to download yet"))
    apple = game.store.apple
    if apple.get("live"):
        if apple.get("minimum_os"):
            rows.append(("Requires", e(f"iOS {apple['minimum_os']} or later")))
        if apple.get("version"):
            updated = f", updated {human_date(apple['updated'])}" if apple.get("updated") else ""
            rows.append(("Version", e(f"{apple['version']} (App Store){updated}")))
        if apple.get("size_bytes"):
            rows.append(("Download size", e(f"{megabytes(apple['size_bytes'])} (App Store)")))
        if apple.get("content_rating"):
            rows.append(("Age rating", e(f"{apple['content_rating']} (App Store)")))
    if game.languages():
        rows.append(("Language", e(game.languages())))
    rows.append(("Publisher", e(PUBLISHER)))
    dl = "".join(f"<dt>{e(k)}</dt><dd>{v}</dd>" for k, v in rows)  # values are escaped where they are built
    return (f'<dl class="facts">{dl}</dl><p class="note">Store details checked {CHECKED_MARK}{human_date(checked)}'
            f'{CHECKED_MARK} on the US storefronts.</p>')


def game_page(game: Game, c: Category, games: dict[str, Game], checked: str) -> str:
    content = game.content
    chips = "".join(f"<li>{e(chip)}</li>" for chip in game.chips())
    shots = ""
    if game.shots:
        items = "".join(f'<li><img src="{MOUNT}{game.slug}/{s.path}" width="{s.width}" height="{s.height}" '
                        f'alt="{e(s.alt)}" loading="{"eager" if i == 0 else "lazy"}" decoding="async"></li>'
                        for i, s in enumerate(game.shots))
        shots = f'<ul class="shots" aria-label="Screenshots from {e(game.name)}">{items}</ul>'
    steps = "".join(f"<li><span>{e(step)}</span></li>" for step in content["how_to_play"])
    notes = "".join(f"<h3>{e(n['heading'])}</h3><p>{e(n['text'])}</p>" for n in content.get("rules_notes", []))
    features = "".join(f"<li>{e(item)}</li>" for item in game.features())
    features_block = (f'<section class="section" id="features" aria-labelledby="h-features"><h2 id="h-features">'
                      f'What you get in {e(game.name)}</h2><ul class="ticks">{features}</ul></section>') if features else ""
    tips = "".join(f"<li>{e(tip)}</li>" for tip in content["tips"])
    why = ""
    if content.get("why"):
        why = (f'<section class="section" id="why" aria-labelledby="h-why"><h2 id="h-why">Why we made {e(game.name)}</h2>'
               f'<div class="why"><p>{e(content["why"]["text"])}</p></div></section>')
    faq_items = generic_faq(game) + [(item["q"], item["a"]) for item in content["faq"]]
    faq = "".join(f"<h3>{e(q)}</h3><p>{e(a)}</p>" for q, a in faq_items)
    rel = "".join(card(g, lazy=True) for g in related(game, games, c))
    type_label = e(game.game_type)
    also = ""
    if content.get("also_called"):
        also = f" (also called {e(', '.join(content['also_called']))})"
    return f"""<main id="main"><div class="read">
{crumbs([(SITE_NAME, MOUNT), (c.name, f"{MOUNT}{c.key}/"), (game.name, "")])}
<article aria-labelledby="h-game">
<header class="game-hero">
<div class="title-row"><img class="app-icon" src="{MOUNT}{game.slug}/icon-192.webp" width="112" height="112" alt="{e(game.name)} app icon" fetchpriority="high">
<div><p class="kicker">{type_label} · {e(c.name)}</p><h1 id="h-game">{e(game.name)}</h1><p class="tagline">{e(game.subtitle)}</p></div></div>
<p class="answer">{e(content["answer"])}</p>
<ul class="chips" aria-label="At a glance">{chips}</ul>
{store_buttons(game)}{browser_link(game)}
</header>
{shots}
<section class="section" id="how-to-play" aria-labelledby="h-how"><h2 id="h-how">How to play {type_label}{also}</h2>
<ol class="steps">{steps}</ol>{notes}</section>
{features_block}
<section class="section" id="tips" aria-labelledby="h-tips"><h2 id="h-tips">Tips for {type_label}</h2><ul class="ticks">{tips}</ul></section>
{why}
<section class="section" id="facts" aria-labelledby="h-facts"><h2 id="h-facts">{e(game.name)} at a glance</h2>{facts(game, checked)}</section>
<section class="section faq" id="faq" aria-labelledby="h-faq"><h2 id="h-faq">Questions about {e(game.name)}</h2>{faq}</section>
<section class="help" id="help" aria-labelledby="h-help"><h2 id="h-help">Get help</h2>
<p>Email <a href="mailto:{EMAIL}?subject={e(quote(game.name))}">{EMAIL}</a> with your device model and what happened. We read every message.</p>
<h3>Your progress</h3><p>{e(game.progress_note)}</p></section>
</article></div>
<div class="wrap"><section class="shelf accent-{c.accent}" aria-labelledby="h-more"><div class="shelf-head"><h2 id="h-more">More {e(c.name.lower())}</h2>
<p><a href="{MOUNT}{c.key}/">All {len(c.games)} {e(c.name.lower())}</a></p></div><ul class="cards">{rel}</ul></section></div>
</main>"""


def page_url(path: str) -> str:
    return f"{BASE}/{path}" if path else f"{BASE}/"
