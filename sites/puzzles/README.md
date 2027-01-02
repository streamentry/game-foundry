# runlumi.app/games

The public catalog site for the Godot games: a home page, seven category hubs, one page per
game, about, privacy, terms and 404. It is static HTML with no JavaScript, served by the
`streamentry-puzzles` Worker on the route `runlumi.app/games*`.

## What each game page carries

- A one-paragraph answer that says what the game is, how it plays and what it does not do
  (ads, timer, account), written to be quoted by search and AI answers.
- How to play in 3–6 steps, the build's own rules variants, tips, and an FAQ.
- Store buttons only for listings that are live today (`data/store_live.json`), store facts
  (version, size, minimum OS, languages), real-build screenshots and related games.
- JSON-LD: `VideoGame` + `MobileApplication` (price 0, no rating markup), `FAQPage`,
  `BreadcrumbList`; the home and hubs carry `Organization`, `WebSite` and `CollectionPage`.

Every number in an answer, step or FAQ must appear in the game's store copy or in a source
file the content cites; `site_content.py` enforces this together with the banned-claim list
(no "best", "#1", brain or health claims, no "seniors"). See
[the content brief](../../docs/briefs/web-page-content-brief.md).

## Files

| Path | What it is |
| --- | --- |
| `data/categories.json` | Category order, hub copy and which games sit in each hub |
| `data/store_live.json` | Public App Store and Google Play state, refreshed by `tools/store_catalog/site_store_live.py` |
| `data/browser_versions.json` | Games that can also be played at runlumi.app/webgames; each one links there from its own page |
| `data/lastmod.json` | Content hash and lastmod per URL, so the sitemap dates only move when a page changes |
| `data/assets.json` | Source hash per generated image; an image is rebuilt only when its sources change |
| `theme/site.css`, `theme/fonts/` | Stylesheet and the Geist WOFF2 subset (OFL), built from `theme/font-sources/` |
| `theme/lumi-logo.svg`, `theme/BRAND-NOTICE.md` | Lumi mark (header, favicon, `logo.png`) and its ownership notice |
| `theme/indexnow-key.txt` | Public IndexNow key, served at `/games/<key>.txt` |
| `games/<slug>/docs/web/en.json` | Per-game rules, tips, FAQ and answer (outside this folder) |
| `src/worker.js` | Routing, security headers and cache policy |
| `public/` | Generated output: do not edit by hand |

## Commands

```bash
python3 tools/store_catalog/site_content.py            # check every game's web content
python3 tools/store_catalog/site_store_live.py         # refresh live store state (network)
python3 tools/store_catalog/site.py                    # build public/ (needs Pillow)
python3 -m unittest tools.tests.test_puzzle_site       # check the built output
cd sites/puzzles && npm test                           # Worker routing and header tests
cd sites/puzzles && npm run deploy                   # deploy, then tell IndexNow what changed (Cloudflare credentials)
python3 tools/store_catalog/site_live_check.py         # compare the live site with public/ (network)
```

`npm run deploy` runs `tools/store_catalog/site_indexnow.py deploy games`. Before deploying it fetches
every sitemap page and lists the ones whose live copy differs from `public/`, plus pages the new
sitemap drops. After `wrangler deploy` it checks that the key file is live and waits until each listed
page serves the build. Then it sends exactly those URLs to IndexNow (Bing, Yandex, Seznam, Naver, Yep
and others). An unchanged site sends nothing. `site_indexnow.py changed games` previews the list, and
`site_indexnow.py submit games --all` resends every page. Google does not use IndexNow; it reads the
sitemap.

The runlumi.app Cloudflare zone, not this Worker, adds two scripts to every served page: a WebMCP
bridge (`/.webmcp/bridge.js`, which Cloudflare also adds to the CSP so it runs) and the Cloudflare
Web Analytics beacon. The CSP allows the beacon (owner decision, 2026-12-19) and Google Analytics, which
the pages load themselves, and the privacy page discloses both; `tools/tests/test_puzzle_site.py` fails if
the CSP allows the beacon without that disclosure. Google picks one of several analytics hosts for each
visitor, so the CSP lists them all. Until 2026-12-25 it left out `analytics.google.com`, and visits sent
there were never counted: do not compare Google Analytics numbers for `/games/` from before that day with
later ones. `site_live_check.py` removes both injected tags before comparing pages with the build.

`site_capture.py` captures real-build screenshots (first screen, plus extra states where a game has
`qa_mode`) into `store/assets/<slug>/web/` for games without framed store shots. It runs Godot
windowed, so run it outside a sandbox and look at every capture before committing.

The site follows the Lumi brand ([RunLumi/brand.runlumi DESIGN.md](https://github.com/RunLumi/brand.runlumi/blob/main/DESIGN.md)): canonical Lumi colors, light only, Geist, white sheets with 1px borders, a floating glass header with opaque fallbacks. Category accent inks stay; they mark which shelf a game is on. The games do not follow it (see DESIGN.md).

On Windows, build with `PYTHONUTF8=1`; without it Python reads content as the ANSI code page, garbles characters such as "·" and drops feature lists.

`site_fonts.py` rebuilds the font subsets and needs fonttools; it only has to run when the
character set changes.

## Adding a game

1. Write `games/<slug>/docs/web/en.json` from the content brief and run the checker.
2. Add the slug to a category in `data/categories.json`.
3. Refresh `store_live.json`, build, run the tests, then `npm run deploy` (it also pings IndexNow).

## Deployment

Changes to the committed `/games/` site build deploy from `main` through `.github/workflows/games-site-deploy.yml`, followed by live-byte checks and IndexNow submission. Pull requests do not receive production credentials.

## Production deployment

Changes to the committed `/games/` site deploy from `main` after the Verify Foundry workflow passes. The deploy workflow (`tools/store_catalog/site_deploy_gate.py`) compares the verified commit with the last commit it deployed, so a site change whose own checks were cancelled goes out with the next verified commit, and an older commit never replaces a newer one. It then deploys the Worker, verifies live bytes and submits changed URLs to IndexNow. Only `public/`, `src/` and `wrangler.jsonc` reach the live site: after changing the generator or its content, rebuild and commit `public/`. The workflow does not know about a manual `npm run deploy`. Pull requests do not receive production credentials.
