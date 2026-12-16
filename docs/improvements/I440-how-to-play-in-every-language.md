# I440: How to play, in every language the game ships

Run 4, batch 1.

## Player problem

The help sheet is the one place a stuck player goes for words. Shipping it in English only broke the game's promise that every player-visible string follows the chosen language, and it is exactly the screen where a fallback to English hurts most.

## What changed

- 18 new English keys (`help`, `help_title`, `help_turn`, `help_join`, `help_reach`, `help_key`, `help_spring`, `help_garden`, `help_rooted`, `help_open`, `help_clue`, `help_tap`, `help_water`, `help_why`, `why_edge`, `why_neighbour`, `why_join`, `help_none`) added to the master and to all 29 offline catalogs; the canonical set grew from 127 to 145.
- Keys are grouped in the same order as the sheet, so a translator reads the lesson top to bottom.
- Arabic, Persian, Hebrew and Urdu get the `؟` glyph on the token; the sheet itself lays out right-to-left as before.
- `GameLocalization.Keys.Count == 145` is pinned in `Tests/Program.cs`; the project verifier's static key check was raised from 127 to 145 in `tools/verify_evergrove_project.py`.
- `HelpSheetTests` now gates locale parity: every shipped catalog must name itself, carry every master key exactly once, hold a non-empty value for each, and contain no unknown key. A missing key makes `GameLocalization` refuse the whole catalog, so parity is not cosmetic.

## What this is not

- Not 29 native-reviewed languages. Every new value is a **machine draft, native review pending**; nothing in `gates.json` has been signed off.
- Not store listings. Title, descriptions and keywords are unchanged in this batch; the store localization work is a separate gate.
- Not a shaping check. Arabic, Hebrew, Persian and Urdu were rendered in the simulator at 375 × 667 and 402 × 874, but no native reader has reviewed the sentences, and Indic/CJK line breaking on this sheet is covered by the existing font stacks and the general locale gates, not by a new per-locale sheet capture.
