# Puzzle catalog: options if Apple's rejection is guideline 4.3 (2026-11-29)

**Status:** contingency. Apple rejected all 33 build-3 submissions on 2026-11-29. The notification emails name no guideline. Their wording matches Apple's 4.3 (spam) template, but the Resolution Center text has not been read. Do not act on this memo until that text confirms 4.3. If the reason is something else (metadata, a crash, a missing privacy detail), fix that instead and resubmit as is.

## Why resubmitting 33 apps unchanged is the wrong move

Apple 4.3(a) targets "multiple Bundle IDs of the same app" and many similar apps from one developer. Our 33 apps share one engine, one shell, one store template and one icon system. Resubmitting them after a 4.3 rejection risks escalation under 5.6 (Developer Code of Conduct), which can affect the whole account, including Mosselora (`com.streamentry.evergrove`). Google Play's repetitive-content policy points the same way for the 19 apps not yet created.

## Options

| | Option | Store records | Work | Risk |
|---|---|---|---|---|
| A | **One collection app.** All 33 puzzles as modes in one app (working name "StreamEntry Puzzles"). | Reuse one existing Apple ID; the other 32 stay unreleased (or are removed). On Play, use one of the 14 created apps; never create the 19. | Shell that hosts each game's scene, shared menu, per-puzzle progress, one listing with 76 locales. ~1 to 2 sessions. | Lowest 4.3 risk. Loses 33 separate keyword surfaces, which was the search-led ASO thesis. |
| B | **4 to 5 themed bundles.** For example: Logic Grids (akari, hitori, nurikabe, kuromasu, star-atlas, shikaku, takuzu, kropki, futoshiki, renzoku); Number (kakuro, cage, hidato, number-pyramid, skyline, thermometer, sliding-tiles); Paths and Loops (loop-lantern, numberlink, one-path, pipe-garden, bridge-isles, ripple-rooms); Word (word-ladder, word-search, word-square, vowel-garden); Visual (good-eye, quiet-shot, quiet-camp, odd-bloom, nonogram, battleship). | 5 Apple IDs and 5 Play apps. | Same shell as A, applied 5 times with distinct themes. | Medium. Apple may still read 5 similar shells as 4.3. Keeps some genre keywords. |
| C | **A few flagship standalone apps plus one collection.** Keep the research-backed leaders standalone (Kakuro per `first-game-decision-2026-11-21.md`; Good Eye, Quiet Shot and One Path per `global-45plus-top-three-games-2026-11-21.md`), each with distinct depth. Everything else goes into one collection. | 4 to 5 standalone apps plus 1 collection. | Collection shell plus a depth pass on the flagships so each is clearly its own product. | Medium-low, if the flagships genuinely differ. Best fit with AGENTS.md (validated value over game count). |

## Recommendation

**C**, falling back to **A** if Apple also rejects the flagships. It keeps the search-led Kakuro test that the research already chose, and it stops spending account trust on volume. The choice is the founder's, because it changes the product line.

## What happens after the decision (all through the API, as before)

1. Build the collection shell in Godot 4.7.2 that hosts the existing per-game scenes (rules and tests stay as they are).
2. Export, sign and upload through `asc_*` and `play_publish.py`; push listings with `i18n_store.py` (76 locales).
3. On Apple, put the unused apps' versions back to Developer Rejected and leave them unreleased. On Play, stop creating new apps.
4. Answer in the Resolution Center (owner's account) and explain the consolidation.
