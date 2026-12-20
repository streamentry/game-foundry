# Real card deck library (2026-12-20)

**Decision (founder):** card games must show cards with real-card detail, not simplified drawings. Build a shared card image library, or adopt an existing open deck such as [xCards](https://github.com/Xadeck/xCards).

## Why
`shared/parlor-kit/card_face.gd` draws a rank, a suit glyph and a rectangle (133 lines). It is readable, but it looks like a placeholder next to the real decks players know. Roughly 25 card games vendor it, so one library fixes all of them.

## Candidate sources (checked 2026-12-20, `gh api`)
| Source | Licence | Notes |
|---|---|---|
| Xadeck/xCards | LGPL-3.0 | PNG at 3 sizes plus SVG. Derived from the SourceForge vector-cards deck. README says the joker has no licence information: do not use it. Last push 2017. |
| htdebeer/SVG-cards | LGPL-2.1 | SVG, maintained (2026-08). Same lineage. |
| notpeter/Vector-Playing-Cards | none stated | Same vector-cards lineage, no licence file: not usable until clarified. |
| Own redraw | ours | Highest cost; only if the LGPL conditions below cannot be met. |

All usable decks trace to vector-cards, an LGPL work. SVG is preferred because it renders sharply at any density.

## Conditions before any store build ships the deck (owner or legal to confirm)
1. Ship the LGPL text, the upstream names and links, and our changes list in the app and on the store pages.
2. Ship the SVG sources as separate, replaceable files in the game package.
3. Leave out jokers and anything without a stated licence.
4. Record the check here. LGPL terms on app-store binaries are a known grey area, so this is not legal advice. If any condition fails, fall back to an own redraw.

## Plan (not started)
1. Prototype `shared/card-deck/` with SVG-cards or xCards in one game (suggest Hearts Table); measure PCK size, import time and render sharpness at 375×667 and 414×896.
2. Add the sync script and `test_card_deck`, then migrate each card game.
3. Compare each game's first hand with its category leader (AGENTS.md benchmark) and record it.

## Stop rule
If the app size grows more than about 2 MB per game, or the licence check fails, stop and choose between a smaller subset of the SVGs and an own redraw.

## Migration status
None migrated yet.
