# Ledger: Math Crossword — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Build with [the new-title brief](../../docs/briefs/new-title-build-brief.md). Store name **Math Crossword Puzzle: Ledger** (renamed from "Ledger: Math Crossword" in 1.1.0; keyword rationale in `docs/store/aso-2026-12-09.md`); Godot project name "Ledger Math Crossword"; bundle `com.streamentry.ledgermath`.

## Why this game exists
Desk screen 2026-12-03: "math crossword" has a large, active field (leader 262,744 ratings; four entrants since 2025), and roughly a third of recent reviews of the leaders complain about ads. Hypothesis: an ad-free, calm, generous-size math crossword with fair difficulty. A crowded field, so the gap is execution, not absence.

## Fantasy & context
Balancing an old ledger at a desk lamp: cream ruled paper, green ledger lines, navy ink, a rubber "BALANCED" stamp when a page adds up.

## Rules (implement exactly)
- Grid of size `n` (5 or 7). Number cells sit where row and column are both even. On every even row an equation runs left→right; on every even column one runs top→bottom. In each, the numbers at positions 0, 2, … , n-3 are operands, odd positions before `n-2` are operators, position `n-2` is `=`, position `n-1` is the result. Cells where row and column are both odd are blank (shaded, not interactive).
- n=5: `a ○ b = c` (3 across, 3 down, 9 numbers). n=7: `a ○ b ○ c = d` (4 across, 4 down, 16 numbers).
- Operators `+ − × ÷`, evaluated with **standard order of operations** (× and ÷ before + and −, then left to right). Every intermediate and final value is a positive integer ≤ the difficulty's max; every ÷ is exact.
- The bottom-right number is the result of both the last row and the last column; the generator must make them agree.
- **Difficulties:** Gentle — n=5, `+ −`, values ≤ 20, 4 blanks. Standard — n=5, `+ − ×`, values ≤ 50, 6 blanks. Tough — n=7, all four, values ≤ 99, 10 blanks.
- Some number cells are blank; the removed numbers form the **tray** (a multiset). The player places tray tiles into blanks. A puzzle is valid only if exactly one assignment of tray tiles to blanks satisfies every equation (solver counts to 2). If not unique, the generator reveals one more given and retries.
- `rules.gd` API (minimum): `generate(difficulty:int, seed:int) -> Dictionary` (`n, cells, ops, solution, blanks, tray`), `evaluate(operands:Array, ops:Array) -> int` (−1 when invalid), `equations(puzzle) -> Array`, `check(puzzle, placed) -> Dictionary` (`complete`, `solved`, `wrong_equations`), `count_solutions(puzzle, limit)`. Generation for any seed must finish in < 300 ms (Tough) in Godot; give up and reseed deterministically rather than loop forever.

## Puzzle supply
**Today's page** — one Standard puzzle per local calendar day (seed from the date), plus **Practice** in each difficulty (seed = running counter). Saved progress per puzzle; a finished page goes into the **Ledger book** (count of balanced pages per difficulty). No streaks.

**Ledger book** (Menu): balanced-page counts; **ribbons** at 10, 25, 50, 100 and 250 balanced pages in total (earned list plus "Next ribbon at 25 pages · 13 to go"; the summary card of the page that crosses a milestone shows a drawn ribbon tab and "Your ledger book reaches 10 balanced pages. A new ribbon."); and **today's pages this month**, one square per day with a tick on days whose today's page balanced, today outlined, plus "Today's pages balanced this month: N". An empty day costs nothing and no copy mentions streaks. Saved as `daily_done` (dates, deduplicated, last 400); saves without it load as empty. Pure logic in `scripts/book.gd`, drawing in `scripts/month_strip.gd`, tests in `tests/test_book.gd`.

## First 30 seconds
Opens on today's page at Gentle size for the very first puzzle (first launch only, then Standard). Coach: (1) "Tap an empty square." (2) "Now tap a number from the tray to write it in." (3) "Each row and column must add up. Tap a number you wrote to take it back."

## Core loop & pacing
Tap blank → it highlights (and its two equations underline) → tap tray tile → written in ink, and the next empty square is selected for you (one that shares a line with the last, with the fewest gaps; `scripts/flow.gd`), so a player taps only tray tiles while they know the answers; that tile greys out in the tray (with a strike, not colour only). Tap a written number to return it. When every blank is filled the page checks itself: correct → BALANCED; otherwise each wrong equation shows `≠` in place of `=` plus a dashed underline and the line "2 lines don't balance yet". **Check** shows `≠` on any complete wrong equation early. **Hint** gives one step and says why, in this order: (1) a written number that is wrong goes back to the tray ("The 7 in row 2 across doesn't belong there. It's back in the tray."); (2) a line with one gap whose value only one tray number satisfies is filled ("Row 1 across has one gap. Only 5 from the tray makes it balance."); (3) otherwise one correct number is written and the line is named. Written hints carry a small pencil tick; any hint marks the page "with help" (`scripts/hints.gd`, `tests/test_hints.gd`). Undo reverses every move, including Hint and Clear this page; a cleared page that had help stays "with help".

A balanced line shows a thick green-ink underline **and** a small check beside its `=`; its `=` is read as "equals, this line balances". Open lines read "equals"; wrong lines show `≠` with a dashed red underline. Three states, three shapes.

## Visual system
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `PAPER` | `#F4F1E4` | page background, faint ruled lines | NAVY 12.6:1 |
| `SHEET` | `#FFFDF6` | grid cells | NAVY 14.0:1 |
| `NAVY` | `#1F2A44` | ink: numbers, primary text | |
| `LEDGER` | `#2F6B4F` | rules, operators, primary key fill (SHEET text on it 6.2:1) | 5.6:1 on PAPER |
| `GREY_INK` | `#5A6272` | secondary text, given-number weight contrast | 5.4:1 |
| `RED_INK` | `#9E2B25` | `≠` marks and "doesn't balance" text (always with symbol) | 6.6:1 |
| `LAMP` | `#E3D9A8` | selected cell / active equation wash | NAVY 10.0:1 |
Givens are printed in GREY_INK regular; your numbers in NAVY bold (weight difference, not colour only). Blank odd/odd cells: PAPER with diagonal hatching.

**Type:** IBM Plex Serif (numbers, title, results; Regular/Bold static files) + Figtree (UI, `Look.font` 500/600). Numbers use Plex Serif Bold at ≥26 px in cells.

**Layout (portrait):** header "Ledger" + date + Menu; difficulty chip; the grid centred, cells as large as fit (Tough 7×7 cells ≥44 px at 390 wide, 8 px side margins for the grid); tray as a wrapping grid of tiles ≥52 px; action row Undo · Check · Hint; status line.

## Motion language
| Event | Tier | Feedback |
|---|---|---|
| Number written | small | the number arcs from its tray tile into the square (0.26 s, sine in-out, slight lift), then the square `pop`s; place sound |
| Line balances | medium | the line `sweep`s and gets its tick; a chime pitched one step up a major-pentatonic ladder per balanced line on the page (`Flow.LADDER`), so finishing a page plays a rising phrase |
| Wrong full page | medium | grid `shake` once, error sound, `≠` marks |
| Page balanced | large, **signature** | the audit: every line sweeps in turn (0.09 s apart) with its ladder note, then the solve sound, ink confetti and the BALANCED stamp, which lands with a 3 px thump; then the summary card "Page balanced · Standard · no help" with **Next page** primary |

Nothing blocks input; opening another page cancels pending effects (`fx_token`). No hit-stop, no flashes. Reduced motion (and headless runs): no flight, no audit, instant stamp. Effects live in `scripts/juice.gd`.

## Accessibility
Every cell a Button with names like "Row 1 across, first number, empty". Operators read as words. No timer. Tray tiles ≥52 px. Numbers never smaller than 22 px.

## Copy voice
Quietly bookish: "This page balances." "Two lines don't balance yet." No "Genius!".

## QA modes
`mid` (Standard page, 3 numbers placed), `win` (balanced stamp + summary), `menu`, `wrong` (page full with one wrong line), `tough` (a 7×7 page).

## Difficulty ladder (G6, L5, L6)
Generated pages, not a fixed level list, so the ladder is by difficulty:
| Step | Page | New idea it introduces | Where failure is cheap |
|---|---|---|---|
| 1 | Gentle (first day's today's page) | Fill the tray into gaps; `+ −` only; 4 gaps | 5×5, small numbers, coach on |
| 2 | Standard (today's page from day 2) | `×` and order of operations; 6 gaps | Same size, one new operator |
| 3 | Tough (practice) | `÷`, three operands per line, 10 gaps | Chosen by the player, never forced |
Breathers: the player can pick Gentle practice at any time; the ledger book ribbons (10, 25, 50, 100, 250 balanced pages) mark rest points. No timers at any step.

## Events (E2) — definitions only, not instrumented

The build sends no game-specific event funnel. These names define candidate game events; configured native releases send shared MAU statistics, while store reports provide install totals.
| Event | Meaning |
|---|---|
| `first_launch` | First open with no save file |
| `page_start` | A page opened (kind daily/practice, difficulty) |
| `page_balanced` | A page solved (difficulty, with help yes/no) |
| `page_left` | Another page opened while this one was unfinished |
| `hint_used` | Hint pressed (step kind fix/line/answer) |
| `daily_played` | Today's page balanced |

## Icon
Cream ledger page corner with green rules, a navy `+` and `=` and a small angled red-ink stamp ring (no letters).

## Not doing
Never use "Crossmath" (a registered mark) or other app names. No ads, coins, timers, streaks, brain-training claims.

## Open validation
Demand present but contested; age fit not validated.
