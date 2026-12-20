"""HTML for runlumi.app/games: the page shell, shared parts, and home, category and game pages.

All links are root-relative (/games/...) so every page, including the 404, works at any
depth. Text is escaped here; content files hold plain text, never HTML.
"""
from __future__ import annotations

from html import escape
from urllib.parse import quote

from site_content import ROOT
from site_model import (BASE, EMAIL, PUBLISHER, SITE_NAME, Category, Game, human_date, megabytes,
                        related)

MOUNT = "/games/"
CHECKED_MARK = "<!--checked-->"  # wraps the snapshot date so lastmod ignores it

# The Lumi folded-L mark, read unchanged from the brand file (Cloudjet property; see
# sites/puzzles/theme/BRAND-NOTICE.md). The catalog site follows the Lumi brand; the games do not.
BRAND_SVG = (ROOT / "sites" / "puzzles" / "theme" / "lumi-logo.svg").read_text(encoding="utf-8").strip()
BRAND_MARK = BRAND_SVG.replace(' xmlns="http://www.w3.org/2000/svg"', ' aria-hidden="true" focusable="false"', 1)
PHONE = ('<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><rect x="6" y="2" width="12" height="20" rx="3" '
         'fill="none" stroke="currentColor" stroke-width="2"/><path d="M10 18.5h4" stroke="currentColor" stroke-width="2" '
         'stroke-linecap="round"/></svg>')


def e(text: str) -> str:
    return escape(str(text), quote=True)


def shell(*, head: str, body: str, accent: str = "", nav: str = "") -> str:
    body_class = f' class="accent-{accent}"' if accent else ""
    disclosure = ('<p class="analytics-disclosure">This site uses Google Analytics on every page to count visits. '
                  'Page URLs are sent without query or fragment values. Google may use cookies and process device '
                  'and usage data. <a href="https://policies.google.com/privacy">Google privacy policy</a>.</p>')
    start = body.find('<p class="analytics-disclosure">')
    if start >= 0:
        end = body.find('</p>', start)
        body = body[:start] + disclosure + body[end + 4:]
    else:
        body = body.replace('</main>', disclosure + '</main>', 1)
    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light">
<meta name="theme-color" content="#f4f0e8">
<link rel="preload" href="{MOUNT}fonts/geist-wght.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="{MOUNT}style.css">
<link rel="icon" href="{MOUNT}favicon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="{MOUNT}logo.png">
<link rel="alternate" type="text/plain" title="Summary for AI assistants" href="{MOUNT}llms.txt">
{head}
<script defer src="/games/landing-analytics.js"></script>
</head>
<body{body_class}>
<a class="skip" href="#main">Skip to content</a>
{masthead(nav)}
{body}

{colophon()}
</body>
</html>
"""


def masthead(active: str) -> str:
    def item(key: str, href: str, label: str) -> str:
        current = ' aria-current="page"' if key == active else ""
        return f'<li><a href="{href}"{current}>{label}</a></li>'
    return (f'<header class="masthead"><div class="wrap"><a class="brand" href="{MOUNT}">{BRAND_MARK}'
            f'<span>{SITE_NAME}</span></a><nav aria-label="Main"><ul>'
            f'{item("home", MOUNT + "#games", "Games")}{item("about", MOUNT + "about/", "About")}'
            f"</ul></nav></div></header>")


_FOOTER_CATEGORIES: list[Category] = []


def set_footer_categories(categories: list[Category]) -> None:
    _FOOTER_CATEGORIES[:] = categories


def colophon() -> str:
    cats = "".join(f'<li><a href="{MOUNT}{c.key}/">{e(c.name)}</a></li>' for c in _FOOTER_CATEGORIES)
    return f"""<footer class="colophon"><div class="wrap"><div class="cols">
<section><h2>Games by type</h2><ul>{cats}</ul></section>
<section><h2>{SITE_NAME}</h2><ul><li><a href="{MOUNT}">All games</a></li><li><a href="{MOUNT}about/">About us and how we test</a></li>
<li><a href="{MOUNT}privacy/">Privacy policy</a></li><li><a href="{MOUNT}terms/">Terms of service</a></li></ul></section>
<section><h2>Help</h2><p>Questions or a problem with a game? Email <a href="mailto:{EMAIL}">{EMAIL}</a>. We read every message.</p></section>
</div><p class="legal">Published by {e(PUBLISHER)}, Singapore. Free games with no ads and no purchases. Games send anonymous usage statistics you can switch off.</p></div></footer>"""


def where(game: Game) -> str:
    devices = game.store.devices()
    return " · ".join(devices) if devices else "In store review"


def card(game: Game, *, lazy: bool, blurb: bool = False) -> str:
    loading = 'loading="lazy" decoding="async"' if lazy else 'decoding="async"'
    extra = ""
    if blurb:
        first = game.content["answer"].split(". ")[0].rstrip(".")
        if first.startswith(game.name + " is "):
            first = first[len(game.name) + 4:]
            first = first[:1].upper() + first[1:]
        extra = f'<span class="blurb">{e(first)}.</span>'
    return (f'<li><a href="{MOUNT}{game.slug}/"><img src="{MOUNT}{game.slug}/icon-192.webp" width="68" height="68" '
            f'alt="" {loading}><span><span class="type">{e(game.game_type)}</span><span class="name">{e(game.name)}</span>'
            f'{extra}<span class="where">{e(where(game))}</span></span></a></li>')


def crumbs(trail: list[tuple[str, str]]) -> str:
    items = []
    for i, (name, href) in enumerate(trail):
        last = i == len(trail) - 1
        items.append(f'<li><span aria-current="page">{e(name)}</span></li>' if last
                     else f'<li><a href="{href}">{e(name)}</a></li>')
    return f'<nav class="crumbs" aria-label="Breadcrumb"><ol>{"".join(items)}</ol></nav>'


# ---------------------------------------------------------------- home

def home(categories: list[Category], games: dict[str, Game], featured: list[str], counts: dict) -> str:
    fan = "".join(f'<img src="{MOUNT}{slug}/icon-192.webp" width="152" height="152" alt="" decoding="async">'
                  for slug in featured)
    jump = "".join(f'<li class="accent-{c.accent}"><a href="#{c.key}">{e(c.name)} <small>{len(c.games)}</small></a></li>'
                   for c in categories)
    shelves = []
    seen = 0
    for c in categories:
        items = []
        for slug in c.games:
            items.append(card(games[slug], lazy=seen >= 8))
            seen += 1
        shelves.append(f"""<section class="shelf accent-{c.accent}" id="{c.key}" aria-labelledby="h-{c.key}">
<div class="shelf-head"><div><h2 id="h-{c.key}"><a href="{MOUNT}{c.key}/">{e(c.name)}</a></h2></div><p>{e(c.lead)}</p></div>
<ul class="cards">{"".join(items)}</ul></section>""")
    return f"""<main id="main"><div class="wrap">
<section class="home-hero" aria-labelledby="h-home"><div>
<p class="kicker">{counts['games']} free games · iPhone, iPad and Android</p>
<h1 id="h-home">Puzzle, card and board games that work offline</h1>
<p class="lede">Classic games made calm and readable: no ads, no timer pressure and no account. Each page explains the rules the game uses, so you know what you are getting before you download.</p>
<ul class="promise">
<li><strong>No ads, ever</strong><span>Free to play, with no in-app purchases or subscriptions.</span></li>
<li><strong>Works offline</strong><span>On a plane, on a train, with Wi-Fi off.</span></li>
<li><strong>No accounts</strong><span>Games send anonymous usage statistics you can switch off in Settings. <a href="{MOUNT}privacy/">Privacy policy</a></span></li>
</ul></div>
<div class="fan" aria-hidden="true">{fan}</div></section>
<nav aria-label="Game types"><ul class="jump" id="games">{jump}</ul></nav>
{"".join(shelves)}
<p class="analytics-disclosure">This site uses Google Analytics on every page to count visits. Page URLs are sent without query or fragment values. Google may use cookies and process device and usage data. <a href="https://policies.google.com/privacy">Google privacy policy</a>.</p>
</div></main>"""


# ---------------------------------------------------------------- category

def category_page(c: Category, games: dict[str, Game]) -> str:
    items = "".join(card(games[slug], lazy=i >= 6, blurb=True) for i, slug in enumerate(c.games))
    body = "".join(f"<p>{e(p)}</p>" for p in c.body)
    return f"""<main id="main"><div class="wrap">
{crumbs([(SITE_NAME, MOUNT), (c.name, "")])}
<section class="prose read hub-intro">
<p class="kicker">{len(c.games)} free games</p>
<h1>{e(c.h1)}</h1><p class="lede">{e(c.lead)}</p>{body}</section>
<ul class="cards wide">{items}</ul>
</div></main>"""


# ---------------------------------------------------------------- game

def store_buttons(game: Game) -> str:
    buttons = []
    if game.store.apple_live:
        buttons.append(f'<a class="btn" href="{e(game.store.apple["url"])}" rel="noopener">{PHONE}'
                       f'<span><small>Download on the</small>App Store</span></a>')
    if game.store.play_live:
        buttons.append(f'<a class="btn" href="{e(game.store.play["url"])}" rel="noopener">{PHONE}'
                       f'<span><small>Get it on</small>Google Play</span></a>')
    if not buttons:
        return (f'<p class="status">{e(game.name)} is not available to download yet. '
                f'This page will link to the store as soon as it is.</p>')
    note = ""
    if game.store.apple_live and not game.store.play_live:
        note = '<p class="note">Not on Google Play yet.</p>'
    elif game.store.play_live and not game.store.apple_live:
        note = '<p class="note">Not on the App Store yet.</p>'
    return f'<div class="get">{"".join(buttons)}</div>{note}'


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
        (f"Is {n} free?", f"Yes. {n} is free to download and play. There are no ads, no in-app purchases and no subscription."),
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
{store_buttons(game)}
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
