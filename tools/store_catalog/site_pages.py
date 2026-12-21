"""Prose pages for runlumi.app/games: about, privacy policy, terms of service and 404.

The stores link to the privacy and terms pages. Change their text only with a new "Last updated"
date (PRIVACY_UPDATED and TERMS_UPDATED in site_model.py). Since 2026-12-19 the games send anonymous
usage statistics (owner decision; kit in shared/foundry-telemetry), and both pages say so.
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
<li><strong>0</strong><span>ads, purchases or third-party trackers in any of them</span></li>
</ul>
<h2>What every game promises</h2>
<ul>
<li><strong>No ads and nothing to buy.</strong> Every game is free, with no in-app purchases, subscriptions or advertising.</li>
<li><strong>Works offline.</strong> No account and no sign-in. Every game plays with Wi-Fi and mobile data turned off.</li>
<li><strong>Anonymous statistics you can switch off.</strong> Games send anonymous usage statistics, such as when a game is opened and how long a session lasts, to our own server, so we can see which games people play. The statistics go only to our server; you can turn them off in Settings. Your progress stays on your device. Read the <a href="{MOUNT}privacy/">privacy policy</a>.</li>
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
<h2>What the games send, and why</h2><p>The games send anonymous usage statistics to our own server,
to count monthly active devices by game (a proxy for monthly active players), see which games people open and for how long, and decide which games to improve.
This is on by default. You can turn it off at any time in each game's Settings with the switch
"Share anonymous usage statistics".</p>
<p>While it is on, a game sends:</p>
<ul>
<li>simple events: the first time the game is opened, when a session starts and ends (with how long
it lasted), each day the game is played, a count of statistics that could not be sent, and in some
games a few coarse game events, such as finishing a level or using a hint;</li>
<li>the game's name and version, the platform (iOS or Android), the operating system's major and minor
version (such as 18.2), whether the device is a mobile device, and the language setting of your
device;</li>
<li>a random install ID: a number the game creates on your device. It is not linked to your name,
your Apple or Google account, your device's hardware or any other app.</li>
</ul>
<h2>What the games never send</h2><p>Your game content or progress, names or anything you type, puzzle
answers, hardware or advertising identifiers, contacts or your location. The games contain no
advertising, no third-party analytics, crash-reporting or advertising software, and no account or
sign-in. The statistics are not linked to your identity and are not used to identify you across other
companies' apps or websites. We do not sell or share them.</p>
<h2>Where it goes and how long we keep it</h2><p>The statistics are sent encrypted (HTTPS, with the
content encrypted again inside each request) to our own server at telemetry.runlumi.app, which runs on
Cloudflare. Cloudflare hosts it for us and processes the data under its
<a href="https://www.cloudflare.com/privacypolicy/">privacy policy</a>. The server records the country
a request came from, worked out from the request's network location. It does not store your IP address
or your device's user agent. We keep the individual events for 90 days. After that we keep only daily
totals per game, such as how many people opened it that day.</p>
<h2>Turning it off</h2><p>Turn off "Share anonymous usage statistics" in the game's Settings. The game
stops sending straight away, deletes the statistics waiting to be sent and the random install ID from
your device, and stays off until you turn it on again (which creates a new random ID). Events we have
already received cannot be connected to you, and they expire from our server within 90 days. The games
still play fully offline: while you are offline, statistics wait on your device for up to a week and are
sent the next time you are online.</p>
<h2>Data kept on your device</h2><p>Games that keep your progress or settings save them in their own
private storage on your device so you can continue where you left off. That file never leaves your
device. Deleting the app deletes it, together with the random install ID. Some games keep nothing
between launches.</p>
<h2>This website</h2><p>Every public page on this website uses Google Analytics to count visits. Page URLs sent to Google omit query and fragment values. Google may use cookies and process device and usage data. See <a href="https://policies.google.com/privacy">Google’s privacy policy</a>.</p><p>This website also uses Cloudflare Web Analytics to count page views and measure
how quickly pages load. We see only totals, such as views per page, referring sites and load times,
not individual visitors, and we use them to improve these pages. Cloudflare provides the service and
processes that data under its <a href="https://www.cloudflare.com/privacypolicy/">privacy policy</a>.
This website sets no cookies of its own and has no forms, accounts or ads. The games do not use
Cloudflare Web Analytics; what they send is described above.</p>
<h2>Children</h2><p>The games are made for adults and are suitable for all ages. They never ask for a
name, age, email address or other contact details, and the usage statistics described above are the
same for every player.</p>
<h2>Contact</h2><p>Questions about privacy or about your data: <a href="mailto:{EMAIL}">{EMAIL}</a>.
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
<h2>Your data</h2><p>The games send anonymous usage statistics, which you can turn off in each game's
Settings. The <a href="{MOUNT}privacy/">privacy policy</a> says what is sent and how long it is kept.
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
