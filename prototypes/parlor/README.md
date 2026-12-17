# Lantern Parlor

Open index.html in a modern browser with JavaScript enabled. It is a standalone English prototype with no network calls, accounts, external assets or installation. Choose a table and follow its rule line. Return via All 25. Each game keeps one current round in local browser storage when available. A timed Roman game continues while away. New round replaces that table only. Browser storage on file URLs varies and may disappear on a move or browser reset.

## Catalog and scope

The IR numbers on the tables refer to ../../docs/ideas/idea-registry.csv. Names and visual presentation are original. These are playable experiments, including related variants within one suite. No store listings.

- Grids 104, 108, 109, 116, 122, 125, 574, 575. Small generated boards. Multiple valid solutions can occur. Paths use king, orthogonal or offset hex adjacency. Tents require a complete matching. Magnets use horizontal dominoes.
- Cards 132, 133, 143, 144, 145. Standard 52-card deals. Monte Carlo refills automatically, Poker Squares uses American scoring. Clock is a chance game.
- Dice 204, 205, 219, 222. Pig is a two-person pass-and-play race. The other tables are solo rounds.
- Mind 267, 503, 508, 509, 525, 538. Mirror Letters accepts any palindrome. The circuit uses three configurable gates. Only Roman Minute offers a timed option.
- Together 582 and 589. Last Stick uses misère rules. Across the Table is a local arithmetic race, with one side rotated.

## Evaluation

Run node test.cjs. The harness runs embedded game code without a browser, checks saves, actions and endings, and exercises randomized generation. It cannot establish touch layout or usability. Test one-handed play and two-player handoff on real phones. Stop expansion on clipped controls, lost rounds or invalid wins. Player demand, age fit and store readiness remain unknown. No native review or notification integration.
