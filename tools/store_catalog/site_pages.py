"""Prose pages for runlumi.app/games: about, privacy policy, terms of service and 404.

The privacy and terms wording is unchanged from the versions the stores link to; only the
page shell is new. Change their text only with a new "Last updated" date.
"""
from __future__ import annotations

from site_model import (EMAIL, PRIVACY_UPDATED, PUBLISHER, PUBLISHER_LEGAL, SITE_NAME, Category, Game,
                        human_date)
from site_render import CHECKED_MARK, MOUNT, crumbs, e


def about(categories: list[Category], games: dict[str, Game], gates: dict[str, int], checked: str) -> str:
    total = len(games)
    apple = sum(1 for g in games.values() if g.store.apple_live)
    play = sum(1 for g in games.values() if g.store.play_live)
    why_links = "".join(
        f'<li><a href="{MOUNT}{g.slug}/#why">{e(g.name)}</a>: {e(g.content["why"]["text"].split(". ")[0])}.</li>'
        for g in games.values() if g.content.get("why"))
    why_block = (f"<p>Some examples, each with the numbers on its own page:</p><ul>{why_links}</ul>"
                 if why_links else "")
    type_list = ", ".join(f'<a href="{MOUNT}{c.key}/">{e(c.name.lower())}</a>' for c in categories)
    return f"""<main id="main"><div class="read">
{crumbs([(SITE_NAME, MOUNT), ("About", "")])}
<article class="prose">
<p class="kicker">About us</p>
<h1>Calm, readable games that respect your time</h1>
<p class="lede">{SITE_NAME} is a small catalog of familiar puzzle, card, board and word games, made by {e(PUBLISHER)}, a software company in Singapore. We make the classic games people already love, and we make them quieter, clearer and kinder to play.</p>
<ul class="stats">
<li><strong>{total}</strong><span>free games across {len(categories)} types</span></li>
<li><strong>{apple}</strong><span>on the App Store (US), checked {CHECKED_MARK}{human_date(checked)}{CHECKED_MARK}</span></li>
<li><strong>{play}</strong><span>on Google Play (US), checked {CHECKED_MARK}{human_date(checked)}{CHECKED_MARK}</span></li>
<li><strong>0</strong><span>ads, purchases or trackers in any of them</span></li>
</ul>
<h2>What every game promises</h2>
<ul>
<li><strong>No ads and nothing to buy.</strong> Every game is free, with no in-app purchases, subscriptions or advertising.</li>
<li><strong>Works offline.</strong> No account and no sign-in. Every game plays with Wi-Fi and mobile data turned off.</li>
<li><strong>Nothing collected.</strong> No analytics, crash-reporting or tracking software. Your progress stays on your device. Read the <a href="{MOUNT}privacy/">privacy policy</a>.</li>
<li><strong>No clock on the classics.</strong> None of the puzzle, card, board or word games has a countdown or a time penalty. Minesweeper Table has an optional timer, off unless you turn it on.</li>
<li><strong>Rules you can check.</strong> Every game page lists the rules the game actually uses, including any house rules or simplified variants.</li>
</ul>
<h2>How we test the games</h2>
<p>Before a game ships, automated tests run on the real game scene, not on a mock-up. Across the {total} games on this site:</p>
<ul>
<li><strong>{gates['rules']}</strong> have deterministic tests for their rules and puzzle generators, such as checking that every puzzle has exactly one solution.</li>
<li><strong>{gates['contrast']}</strong> check text contrast against WCAG: at least 4.5:1 for normal text, and 7:1 in games with a High contrast setting.</li>
<li><strong>{gates['text_size']}</strong> check that every label and button renders at 16 px or larger.</li>
<li><strong>{gates['ui_sweep']}</strong> check that buttons are at least 44 points, that nothing runs off the screen at six phone and tablet sizes with Larger text on and off, and that 3,000 random taps leave the game running with its progress intact.</li>
<li><strong>{gates['help']}</strong> test their in-game "?" help sheet: the rules, a key to every mark, and the reason behind the last hint.</li>
</ul>
<p>Tests are not the whole story, so we also play every game ourselves on phones and tablets and look at real screenshots before release.</p>
<h2>How we decide what to make</h2>
<p>We start from games people already search for, such as {type_list}. Then we read the recent one- to three-star reviews of the most popular apps for that game and build around the problems players keep reporting: ads that interrupt play, tiny text, timers, crashes and rules that are never explained.</p>
{why_block}
<h2>How this site is written</h2>
<ul>
<li>Rules and features on each page come from the game's own code and store listing, and we update the page when the game changes.</li>
<li>Store details (version, size, age rating, availability) are read from the App Store and Google Play; each page says when they were last checked.</li>
<li>We do not publish ratings, reviews or player numbers we cannot show, and we do not claim that any game improves memory or health.</li>
</ul>
<p>Spotted a mistake? Email <a href="mailto:{EMAIL}">{EMAIL}</a> and we will fix it.</p>
<h2>Company</h2>
<p>{e(PUBLISHER_LEGAL)}, Singapore. Contact: <a href="mailto:{EMAIL}">{EMAIL}</a>.</p>
</article></div></main>"""


def privacy() -> str:
    return f"""<main id="main"><div class="read">
{crumbs([(SITE_NAME, MOUNT), ("Privacy policy", "")])}
<article class="prose"><p class="kicker">{SITE_NAME}</p><h1>Privacy policy</h1>
<p>Last updated {human_date(PRIVACY_UPDATED)}. This policy covers every game listed on <a href="{MOUNT}">this site</a>,
published by {PUBLISHER_LEGAL} on the App Store and Google Play, and this website.</p>
<h2>What the games collect</h2><p>Nothing. The games play fully offline. They contain no advertising,
analytics, crash-reporting or tracking software, no account or sign-in, and they do not request
internet access. Through the games we do not collect, store, sell or share any personal data.</p>
<h2>Data kept on your device</h2><p>Games that keep your progress or settings save them in their own
private storage on your device so you can continue where you left off. That file never leaves your
device. Deleting the app deletes it. Some games keep nothing between launches.</p>
<h2>This website</h2><p>This website uses Cloudflare Web Analytics to count page views and measure
how quickly pages load. We see only totals, such as views per page, referring sites and load times,
not individual visitors, and we use them to improve these pages. Cloudflare provides the service and
processes that data under its <a href="https://www.cloudflare.com/privacypolicy/">privacy policy</a>.
This website sets no cookies of its own and has no forms, accounts or ads. None of this applies to the
games, which send no data at all.</p>
<h2>Children</h2><p>The games are made for adults and are suitable for all ages. Because the games
collect no data, no data from children is collected through them.</p>
<h2>Contact</h2><p>Questions about privacy: <a href="mailto:{EMAIL}">{EMAIL}</a>.
If this policy changes, the new version will be posted here with a new date.</p>
</article></div></main>"""


def terms(updated: str) -> str:
    return f"""<main id="main"><div class="read">
{crumbs([(SITE_NAME, MOUNT), ("Terms of service", "")])}
<article class="prose"><p class="kicker">{SITE_NAME}</p><h1>Terms of service</h1>
<p>Last updated {updated}. These terms cover every game listed on <a href="{MOUNT}">this site</a>,
published by {PUBLISHER_LEGAL} on the App Store and Google Play.</p>
<h2>Using the games</h2><p>The games are free to download and play for your own personal,
non-commercial use. There are no accounts, purchases, subscriptions or advertising. You may not copy,
resell, decompile or redistribute the games except where the law allows it.</p>
<h2>Store terms</h2><p>You get each game from the App Store or Google Play, and that store's own terms
also apply. On Apple devices, Apple's standard Licensed Application End User License Agreement governs
your licence to use the game.</p>
<h2>Your data</h2><p>The games collect no personal data. See the <a href="{MOUNT}privacy/">privacy policy</a>.
Progress and settings stay on your device.</p>
<h2>No warranty</h2><p>We work hard to make the games correct, readable and reliable, but they are
provided as they are, without warranties beyond those the law requires. We are not liable for indirect
losses, to the extent the law allows. Nothing in these terms limits rights you have as a consumer
under the law where you live.</p>
<h2>Changes and contact</h2><p>If these terms change, the new version will be posted here with a new
date. Questions: <a href="mailto:{EMAIL}">{EMAIL}</a>.</p>
</article></div></main>"""


def not_found(categories: list[Category]) -> str:
    links = "".join(f'<li class="accent-{c.accent}"><a href="{MOUNT}{c.key}/">{e(c.name)}</a></li>' for c in categories)
    return f"""<main id="main"><div class="read"><article class="prose">
<p class="kicker">{SITE_NAME}</p><h1>Page not found</h1>
<p class="lede">This address is not part of the game catalog. It may have moved, or the link may have a typo.</p>
<p>Browse <a href="{MOUNT}">all games</a>, or go straight to a type of game:</p>
<ul class="jump">{links}</ul>
</article></div></main>"""
