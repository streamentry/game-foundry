"""Search and answer-engine metadata for runlumi.app/games: head tags, JSON-LD, sitemap,
robots.txt, llms.txt and llms-full.txt.

Everything here is derived from the page models in site_model.py, so the structured data
never states more than the visible page. No ratings or reviews are marked up: the games have
too few store ratings to report, and invented ones would break Google's policies and our own.
"""
from __future__ import annotations

import html
import json

from site_model import (BASE, BROWSER_GAMES, EMAIL, PUBLISHER, PUBLISHER_COUNTRY, PUBLISHER_LEGAL, SITE_NAME,
                        Category, Game, human_date, megabytes)

ORG_ID = f"{BASE}/#publisher"
SITE_ID = f"{BASE}/#website"


def esc(text: str) -> str:
    return html.escape(text, quote=True)


def head(*, title: str, description: str, url: str, image: str, image_alt: str,
         og_type: str = "website", large_image: bool = True, noindex: bool = False,
         graph: list[dict] | None = None, og_locale: str = "en_US",
         alternates: list[tuple[str, str]] | None = None, og_alternates: list[str] | None = None, apple_app_id: str = "") -> str:
    """`alternates` is the page set's (hreflang code, URL) list, the same on every page of the set."""
    hreflang = [f'<link rel="alternate" hreflang="{code}" href="{esc(href)}">' for code, href in alternates or []]
    lines = [
        f"<title>{html.escape(title, quote=False)}</title>",
        f'<meta name="description" content="{esc(description)}">',
        f'<link rel="canonical" href="{esc(url)}">',
        *hreflang,
        '<meta name="robots" content="noindex">' if noindex else
        '<meta name="robots" content="index,follow,max-image-preview:large,max-snippet:-1">',
        f'<meta property="og:type" content="{og_type}">',
        f'<meta property="og:site_name" content="{SITE_NAME}">',
        f'<meta property="og:title" content="{esc(title)}">',
        f'<meta property="og:description" content="{esc(description)}">',
        f'<meta property="og:url" content="{esc(url)}">',
        f'<meta property="og:image" content="{esc(image)}">',
        f'<meta property="og:image:alt" content="{esc(image_alt)}">',
        f'<meta property="og:locale" content="{og_locale}">',
        *[f'<meta property="og:locale:alternate" content="{other}">' for other in og_alternates or []],
        f'<meta name="twitter:card" content="{"summary_large_image" if large_image else "summary"}">',
    ]
    if apple_app_id:
        lines.append(f'<meta name="apple-itunes-app" content="app-id={esc(apple_app_id)}">')
    if graph:
        body = json.dumps({"@context": "https://schema.org", "@graph": graph}, ensure_ascii=False,
                          separators=(",", ":")).replace("<", "\\u003c")
        lines.append(f'<script type="application/ld+json">{body}</script>')
    return "\n".join(lines)


def organization(developer: dict) -> dict:
    return {
        "@type": "Organization", "@id": ORG_ID, "name": PUBLISHER, "legalName": PUBLISHER_LEGAL,
        "url": f"{BASE}/about/", "email": EMAIL, "logo": f"{BASE}/logo.png",
        "address": {"@type": "PostalAddress", "addressCountry": PUBLISHER_COUNTRY},
        "contactPoint": {"@type": "ContactPoint", "contactType": "customer support", "email": EMAIL,
                         "availableLanguage": "English"},
        "brand": {"@type": "Brand", "name": SITE_NAME},
        "sameAs": [developer["apple"], developer["google_play"]],
    }


def website() -> dict:
    return {"@type": "WebSite", "@id": SITE_ID, "name": SITE_NAME, "url": f"{BASE}/",
            "inLanguage": "en", "publisher": {"@id": ORG_ID}}


def breadcrumbs(trail: list[tuple[str, str]]) -> dict:
    return {"@type": "BreadcrumbList", "itemListElement": [
        {"@type": "ListItem", "position": i, "name": name, "item": url}
        for i, (name, url) in enumerate(trail, start=1)]}


def item_list(name: str, games: list[Game]) -> dict:
    return {"@type": "ItemList", "name": name, "numberOfItems": len(games), "itemListElement": [
        {"@type": "ListItem", "position": i, "url": game.url, "name": game.name}
        for i, game in enumerate(games, start=1)]}


def faq_page(url: str, items: list[tuple[str, str]]) -> dict:
    return {"@type": "FAQPage", "@id": f"{url}#faq", "mainEntity": [
        {"@type": "Question", "name": q, "acceptedAnswer": {"@type": "Answer", "text": a}}
        for q, a in items]}


def software(game: Game, category: Category, image: str) -> dict:
    apple, play = game.store.apple, game.store.play
    platforms = (["iOS", "iPadOS"] if apple.get("live") and apple.get("ipad") else ["iOS"] if apple.get("live") else [])
    platforms += ["Android"] if play.get("live") else []
    node = {
        "@type": ["VideoGame", "MobileApplication"], "@id": f"{game.url}#game", "name": game.name,
        "url": game.url, "description": game.content["answer"], "image": image,
        "genre": [game.game_type, category.name],
        "applicationCategory": "GameApplication", "applicationSubCategory": game.game_type,
        "isAccessibleForFree": True, "inLanguage": "en", "publisher": {"@id": ORG_ID},
        "author": {"@id": ORG_ID},
        "offers": {"@type": "Offer", "price": "0", "priceCurrency": "USD",
                   "availability": "https://schema.org/InStock" if game.store.any_live else "https://schema.org/PreOrder"},
    }
    if game.content.get("also_called"):
        node["alternateName"] = game.content["also_called"]
    if platforms:
        node["operatingSystem"] = ", ".join(platforms)
        node["gamePlatform"] = platforms
    links = [link for link, live in ((apple.get("url"), apple.get("live")), (play.get("url"), play.get("live"))) if live]
    if links:
        node["sameAs"] = links
        node["installUrl"] = links[0]
        node["offers"]["url"] = links[0]
    if apple.get("live"):
        for field, value in (("softwareVersion", apple.get("version")), ("datePublished", apple.get("released")),
                             ("dateModified", apple.get("updated"))):
            if value:
                node[field] = value
        if apple.get("size_bytes"):
            node["fileSize"] = megabytes(apple["size_bytes"])
        if apple.get("content_rating"):
            node["contentRating"] = apple["content_rating"]
        if apple.get("minimum_os"):
            node["softwareRequirements"] = f"iOS {apple['minimum_os']} or later"
    if game.shots:
        node["screenshot"] = [f"{game.url}{shot.path}" for shot in game.shots]
    return node


def sitemap(entries: list[dict]) -> str:
    out = ['<?xml version="1.0" encoding="UTF-8"?>',
           '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" '
           'xmlns:image="http://www.google.com/schemas/sitemap-image/1.1" '
           'xmlns:xhtml="http://www.w3.org/1999/xhtml">']
    for entry in entries:
        out.append("  <url>")
        out.append(f"    <loc>{html.escape(entry['url'], quote=False)}</loc>")
        out.append(f"    <lastmod>{entry['lastmod']}</lastmod>")
        for code, href in entry.get("alternates", []):
            out.append(f'    <xhtml:link rel="alternate" hreflang="{code}" href="{html.escape(href)}"/>')
        for image in entry.get("images", []):
            out.append(f"    <image:image><image:loc>{html.escape(image, quote=False)}</image:loc></image:image>")
        out.append("  </url>")
    out.append("</urlset>")
    return "\n".join(out) + "\n"


def robots() -> str:
    # Crawlers read robots.txt only at the host root (runlumi.app/robots.txt, served by the
    # www.runlumi.app Worker). This copy documents intent and helps tools that probe here.
    return f"User-agent: *\nAllow: /\n\nSitemap: {BASE}/sitemap.xml\n"


def availability(game: Game) -> str:
    stores = []
    if game.store.apple_live:
        stores.append(f"App Store ({game.store.apple['url']})")
    if game.store.play_live:
        stores.append(f"Google Play ({game.store.play['url']})")
    return "; ".join(stores) if stores else "not available to download yet"


def llms(categories: list[Category], games: dict[str, Game], checked: str, locales: list = ()) -> str:
    lines = [
        f"# {SITE_NAME}",
        "",
        f"> {len(games)} free puzzle, card, board and word games for iPhone, iPad and Android, published by "
        f"{PUBLISHER} (Singapore). Every game plays fully offline, with no ads, no in-app purchases "
        "and no account, and sends anonymous usage statistics that players can switch off. Each game page "
        "gives the rules the game uses, tips, store links and answers to common questions.",
        "",
        "Facts that apply to every game on this site:",
        "- Price: free. No ads, no in-app purchases, no subscriptions.",
        "- Offline: plays fully offline; no account or sign-in.",
        f"- Privacy: the games send anonymous usage statistics (opens, session length, a random install ID) to the "
        f"publisher's own server; on by default, can be turned off in each game's Settings; no ads, no third-party "
        f"analytics, not used for tracking, not sold or shared; raw events kept 90 days ({BASE}/privacy/).",
        "- This website (not the games) counts page views with Cloudflare Web Analytics; see the privacy policy.",
        "- Progress and settings stay on the player's device.",
        f"- Store availability checked {human_date(checked)} for the US storefronts.",
        f"- Contact: {EMAIL}",
        "",
        f"About the publisher and how the games are tested: {BASE}/about/",
        f"Full text of every game page: {BASE}/llms-full.txt",
        f"Separate browser games from Lumi, playable without installing: {BROWSER_GAMES}",
        "",
    ]
    if locales:
        lines += ["Other languages: the home page, the game-type pages and the about page are also published in "
                  "these languages. They are AI translations that no person has reviewed yet; the English pages "
                  "are the reference. Game pages, the privacy policy and the terms are in English only.", ""]
        lines += [f"- {loc.autonym} ({loc.lang}): {loc.url()}" for loc in locales]
        lines.append("")
    for category in categories:
        lines.append(f"## {category.name} ({category.url})")
        lines.append("")
        for slug in category.games:
            game = games[slug]
            first = game.content["answer"].split(". ")[0].rstrip(".") + "."
            lines.append(f"- [{game.name}]({game.url}): {game.game_type}. {first} Available: {availability(game)}."
                         + (f" Browser version: {game.browser.url}" if game.browser else ""))
        lines.append("")
    return "\n".join(lines)


def llms_full(categories: list[Category], games: dict[str, Game], generic_faq) -> str:
    out = [f"# {SITE_NAME}: every game page in full", "",
           f"Separate browser games from Lumi, playable without installing: {BROWSER_GAMES}", ""]
    for category in categories:
        out += [f"## {category.name}", "", category.lead, ""]
        for slug in category.games:
            game = games[slug]
            c = game.content
            out += [f"### {game.name} ({game.game_type})", "", f"URL: {game.url}", f"Available: {availability(game)}",
                    *([f"Separate browser version: {game.browser.url}"] if game.browser else []), "",
                    c["answer"], "", "How to play:"]
            out += [f"{i}. {step}" for i, step in enumerate(c["how_to_play"], start=1)]
            for note in c.get("rules_notes", []):
                out += ["", f"{note['heading']} {note['text']}"]
            features = game.features()
            if features:
                out += ["", "Features:"] + [f"- {item}" for item in features]
            out += ["", "Tips:"] + [f"- {tip}" for tip in c["tips"]]
            out += ["", "Questions:"]
            for q, a in generic_faq(game) + [(item["q"], item["a"]) for item in c["faq"]]:
                out.append(f"- {q} {a}")
            out.append("")
    return "\n".join(out)
