# Daily Fill-In — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

> **Emotional promise:** the Sunday-morning pleasure of a newspaper puzzle and a sharp pencil — the small, certain *click* when the last word fits every crossing.

## Why this game exists
Fill-in (word-fit) crosswords are a staple of puzzle magazines read by adults 40+, but on phones they're tiny, ad-cluttered and drag-heavy. Our concrete improvement: **one calm newspaper page, a board you can read across the room, words you tap (never drag), and help that explains instead of filling in**. It's a hypothesis, not validated demand. See `docs/research/ten-niche-games-10k-mau-2026-12-01.md`.

## Fantasy & context
Kitchen table, morning light, newsprint and a highlighter. The game is *The Crossword Room*, a daily paper with one dated edition and a filing-cabinet archive. Sessions run 1–6 minutes. Warm-ups are 4 words and full editions 6. Portrait, one hand.

## First 30 seconds (implemented)
1. The first launch opens straight onto Warm-up No. 1, with the across row already highlighted. A coach strip reads: *"Tap a word below to write it into the highlighted row."*
2. After the first placement: *"Crossing squares share one letter. Tap any square to choose its row or column."* (It advances when the player actually taps a square.)
3. Then: *"Stuck? Hint shows which words still fit — it never fills them in for you."*
4. The 4-word warm-up is solvable in about 30–45 seconds and ends with the FILED stamp, the game's signature moment.

## Core loop & pacing
Choose a slot (tap a square; tapping a crossing square again flips between across and down) → tap a word chip → letters ink in one by one → the next empty slot is selected automatically → solve. A wrong fit is never a penalty: the chip shakes, the clashing square flashes a vermilion ring, and the note explains it, e.g. *"Lemon won't fit 2 Down — a crossing square already reads A."* A word that's already placed is pencil-struck in the list; tapping it jumps to where it sits. **Show fits only** is an optional filter. **Hint** is a two-step ladder: the first press points to the most constrained slot (*"Start with 2 Down: it has the fewest words that fit."*) without naming words; a second press on the unchanged board lists what still fits. Any move resets it to step 1. Either step marks the puzzle "Solved with a hint". A dead end is called out in plain words. Undo and restart are always available.

## Retention (ethical)
- **Today's paper:** a new six-word edition every local day (320 generated daily editions, one released per day from 2026-12-01, then cycling). The dateline says "Today's paper"; after filing it: "Tomorrow's paper arrives at midnight." The archive never shows future papers.
- **The Archive:** released daily papers (newest first, by date), 24 warm-ups and 46 classic editions; filed tiles turn solid ink; every board is saved separately.
- **Today's paper is in:** at launch, if the coach is finished, the open board is not today's paper and today's paper is unsolved, the tip strip reads *"Today's paper is in. Your place here is saved."* with an **Open it** button (the coach button's slot, so nothing jumps). Any move or puzzle switch dismisses it.
- **Archive journey:** each section header reads "N of M filed"; filed tiles carry a drawn highlighter tick, in-progress tiles a pencil underline (state never by fill colour alone).
- **Quiet milestones:** the solve that brings the filed count to 10, 25, 50, 100, 200 or 300 adds one line to the FILED sheet under a thin vermilion rule, e.g. *"Your 25th puzzle in the archive."* Reopening a filed puzzle never repeats it.
- "Solved on your own" vs "Solved with a hint" recorded honestly. **No streaks, timers, lives, energy or currency.**
- Content: `tools/levelgen/daily-fill-in.py` enumerates every valid lattice from the curated common-word list (94k), keeps only unique-solution banks, caps word reuse, and is re-verified by `tests/test_rules.gd` in Godot (second implementation).

## Level plan (G6, L5, L6)
Measured from `scripts/rules.gd` on 2026-12-02; difficulty is not calibrated against players.

| Band | Count | Lattice | Givens | What it teaches |
|---|---|---|---|---|
| Warm-ups 1–24 | 24 | one shape: middle row + three columns, 4 five-letter words | 1 letter | Rule alone, cheap to fail: crossing squares share a letter. |
| Classic editions 25–70 | 46 | one shape: three rows + three columns, 6 words | 2 letters | Rule under pressure: every word crosses three others. |
| Daily papers | 320 (one per day) | same 6-word shape | 2 letters | The return reason; same rule set as the classics. |

**Known gap:** after warm-up 24 no new twist arrives (one lattice shape, no new constraint), so G6 depth over time is weak and L6 breathers are not planned. The generator (`tools/levelgen/daily-fill-in.py`) is the place to add new shapes; a solver-ranked difficulty order is not yet available.

## Events (E2)

No game-specific event-funnel analytics ship in this build. These are the moments the game itself reacts to, for a future measurement plan only:
`puzzle_open`, `slot_select`, `word_place`, `word_clash`, `word_clear`, `undo`, `restart`, `hint_point` (step 1), `hint_list` (step 2), `hint_dead_end`, `fit_filter_toggle`, `puzzle_filed`, `milestone_reached`, `today_offer_open`.

## Visual system
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `NEWSPRINT` | `#F4EFE4` | page background + 4.5% ink grain | — |
| `PAPER` | `#FCFAF5` | open squares, chips, sheets | — |
| `INK` | `#1C2628` | type, block squares, board frame | 14.9:1 on PAPER |
| `GRAPHITE` | `#55595C` | secondary text, given letters, clue numbers | 6.9:1 on PAPER |
| `RULE` | `#CFC5B3` | chip edges, hairlines | — |
| `HIGHLIGHT` | `#F7DE93` | active slot ("highlighter"), selected chip | INK 12.7:1 |
| `HIGHLIGHT_EDGE` | `#C99A2E` | coach border, hover edge | — |
| `VERMILION` | `#B23F2B` | FILED stamp, clash ring, focus ring | 5.6:1 on PAPER |

**Type pairing:** *Fraunces* (OFL) for the nameplate (760, opsz 144, a little WONK), board letters (620, opsz 72) and word chips (560, +2 letter spacing). *Atkinson Hyperlegible* (OFL; designed for low-vision readers) for every UI string. Nothing is smaller than 16 px; the board letters are 0.56 × the cell size (26–47 px).

**Layout:** nameplate → double rule (3 px + 1 px) → "ears" row (Archive · dateline · Menu) → the board, centred in an ink frame with 2 px ink gutters like a printed grid and a soft drop shadow → "Now filling: 4 Across · 5 letters" → tip strip (coach card or status note, the same slot so the layout never jumps) → word list header with count + fits toggle → chip grid (2 or 3 columns) → Hint · Clear · Undo keys (54 px). The board is sized from both width and height, so the whole loop fits at 414×896; at 375×667 it scrolls slightly.

**Iconography:** the grid *is* the icon system — block squares, highlighter rows, a vermilion pencil tick. App icon: a newsprint grid corner with **FIT** in a highlighted row and a vermilion check (`store/assets/daily-fill-in/concepts/icon-v1.png`, generated via Codex image_gen and accepted).

## Motion language (tasteful, ≤ 0.4 s, all skippable)
| Event | Motion | Sound · haptic |
|---|---|---|
| Any tap | `press` dip 0.92 → 1 (90 ms) | tap |
| Select a slot | its squares `pulse` 4% | — |
| Place a word | letters ink in with a staggered `pop` (45 ms per letter) | place + chime |
| Clash | chip `shake` 7 px, clashing square `shake` + vermilion ring fading over 0.9 s | error |
| New puzzle | board `slide_swap`, chips `stagger_in` | page |
| Hint step 1 / 2 | slot squares `pulse` 5% / 7% | — |
| Solve | board `sweep` in highlighter yellow → newsprint confetti (`celebrate`, ≤22 pieces) → **FILED** stamp slams in (scale 1.9 → 1, −14° → −7°, back-ease) | solve, then place |
**Reduce motion** applies every end state instantly; sound and haptics still play (they can be switched off separately).

## Audio direction
A studio set (CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`), filtered to 150 Hz–6 kHz so nothing is shrill. No music bed: this is a quiet room. It respects the iOS silent switch.

## Accessibility
- 16 px floor and 48–58 px targets, enforced by the vendored `test_text_size` and `test_ui_sweep` (3,000 random taps at 6 sizes, Larger text on and off).
- WCAG contrast (`test_contrast`), with a High contrast mode for 7:1.
- State is never shown by colour alone: highlight + "Now filling" text, a strike line + "placed in 1 Across" in the accessibility name, the word FILED.
- Every square has an accessibility name ("1 Across, B, selected") and a visible focus ring.
- Settings: Reduce motion, Sound, Vibration, Larger text, High contrast.

## Copy voice
An editor who likes you: brief, warm, exact. "Every crossing agrees." "Fresh page. Undo brings your words back." No exclamation marks, no "Great job", no brain-training claims.

## Store identity
- **Screenshot story:** (1) the board with its highlighter row — "The quiet crossword room" (2) the clash explanation — "Help that explains, never spoils" (3) the FILED stamp — "Today's paper, filed" (4) the Archive — "70 puzzles, every one saved" (5) Larger text + High contrast — "Read it from across the room".
- Brand kit: `store/assets/daily-fill-in/v1/` (icon, Play icon, feature graphic, lockup).

## Not doing
Drag-and-drop letters, timers, leaderboards, streak shaming, ads between puzzles, trivia clues.

## Open validation
Age fit is not validated. Before scaling: 10–15 adults aged 40+ (by band) comparing against two leading fill-in apps on readability, first-session completion and voluntary replay; real-device checks of safe areas, text scale and VoiceOver/TalkBack.
