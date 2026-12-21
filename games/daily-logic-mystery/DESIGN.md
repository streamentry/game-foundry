# Daily Logic Mystery — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

> **Emotional promise:** the quiet click of *"so it was Ben at the corner table"* — restoring a small, human story with nothing but careful reasoning.

## Why this game exists
Logic-grid fans 40+ are served by dense, tiny-grid magazine ports. Our improvement: **a story-first case file, a large touch-friendly deduction grid, clues you can strike off, and guidance that explains reasoning instead of revealing answers**. Hypothesis only.

## Fantasy & context
A detective's manila case folder on a desk: typed case notes, a red pencil, a rubber stamp. Never crime or violence — lost reservations, mixed-up parcels, garden show ribbons. Sessions 3–10 minutes; one case per day plus the casebook archive.

## First 30 seconds
1. Opens on Case File 01 with a 2-line premise in typewriter serif and a 3×3 grid (people × one category). Coach: *"Read clue 1, then tap a square to mark it."*
2. Tapping a cell cycles **blank → ✗ (ruled out) → ✓ (confirmed)**. Coach: *"✓ confirms a match. Tap a clue to strike it off when you've used it."*
3. Coach: *"When every row has a ✓, the case closes itself."* First case solvable in under a minute.

## Core loop & pacing
Hint ladder detail (run 20261202-1403): a forced-square hint names the clues that force it when one to three are each essential (`R.supporting_clues`; every four-person blank-board hint names exactly three). Check also counts stored pencil crosses that sit on a true match, without naming squares ("Every mark fits so far." when nothing is wrong). The CASE CLOSED sheet names the last piece, and on Review that square is circled in red pencil (drawn ring, not saved).
Read clue → mark ✗/✓ in the grid → strike used clues → confirmations auto-fill the obvious ✗ in that row and column (setting, on by default, "Auto-cross") → case closes. A **Check** reports *how many* marks contradict the solution without naming them; **Hint** names one clue worth rereading and why (uses rules' guidance). The grid is the primary interaction; ✓ marks map to the existing assignment model (rules frozen) and ✗ marks are saved as pencil notes in state.

## Retention (ethical)
The Casebook's Today button names the file ("Today's case · 18 The quiet concert") and that row is tagged "Today"; closing it adds "Tomorrow's file will be waiting in the Casebook." Newly closing the 6th, 12th, 18th or 24th file adds one calm line on the CASE CLOSED sheet (no streaks, no missed-day counts).
"Today's case" (deterministic by date) + a Casebook of 24 files with CLOSED stamps and how they were solved (independent / with a hint). No timer, no streak.

## Visual system
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `DESK` | `#2A2633` | full-bleed backdrop behind the folder (dark walnut-violet) | |
| `MANILA` | `#E6CF9F` | folder tab + edges framing the page | |
| `PAGE` | `#FBF6EC` | case page surface + `Look.grain(INK, .04)` | |
| `INK` | `#22263A` | primary text, grid lines | 14.2:1 on PAGE |
| `VIOLET` | `#4B3A6B` | headings, ✓ marks, selected row/column wash at 10% | 9.8:1 on PAGE |
| `RED_PENCIL` | `#A3352B` | ✗ marks, strike-throughs, CASE CLOSED stamp | 6.0:1 on PAGE |
| `WASH` | `#EEE6F6` | selected row+column highlight | |
| `MUTED` | `#5E5A66` | struck clue text | 6.4:1 on PAGE |

**Type:** IBM Plex Serif (`games/stillness-detective/fonts/IBMPlexSerif-{Regular,Bold}.ttf`) for case title, premise, clues (typewritten case notes); Manrope (`games/second-arrow/fonts/Manrope-Variable.ttf`) 600/700 for grid headers, buttons, labels.

**Layout:** desk backdrop; a folder page (PanelContainer PAGE, 18 px radius top, manila tab at top-left reading "CASE FILE 07"); title + premise; **deduction grid** — header row of options (rotated text is unreadable: use short labels, two-line wrap allowed), first column of people; cells ≥ 52 px square, ✗ drawn as two red-pencil strokes, ✓ as a violet check drawn with lines (not a font glyph); for two-category cases show the categories as tabs above the grid ("Seat" / "Tea") with a per-tab completion dot+count; **clue list** — numbered cards; tap toggles "used" (strike line + MUTED + "used" in accessibility name); action row Hint · Check · Undo; Menu has Casebook, Reset case, settings.

**Iconography:** drawn ✓/✗ strokes, folder tab, rubber stamp. App icon: manila folder corner with a red-pencil ✓ in a 3×3 grid, violet ink.

## Motion language
| Event | Motion | Sound/haptic |
|---|---|---|
| Mark ✗ | stroke draws in (two quick scale-ins 60 ms apart) | tap |
| Mark ✓ | check `pop`; row/column auto-✗ ripple with 25 ms stagger | place |
| Clue struck | strike line wipes left→right (scale.x 0→1, 180 ms) | tap |
| Contradiction (Check) | offending count shown; grid `shake` 3 px once | error |
| Category complete | that tab `sweep` violet | chime |
| Case closed | grid sweep → red **CASE CLOSED** stamp slams (scale 1.8→1, −6°) → a typed summary sentence types in (40 chars/s, instant with reduced motion) → "Next case" | solve |

## Audio direction
Glass-bell set (generated): soft, curious, a little night-time. No music.

## Accessibility
✓/✗ shapes + accessibility names ("Ada and Window: ruled out"). Never color-only. Grid cells ≥52 px; text ≥16 px; clue text 18 pt. Auto-cross can be turned off for purists.

## Copy voice
Gentle archivist. "The tea room's reservation book is missing a line." Avoid crime words (murder, suspect, victim). "Ruled out", "confirmed", "case closed".

## QA modes
`mid`, `win`, `menu`, `casebook`.

## Level plan (run 20261202-1403, from `rules.gd`)
| Files | Size | What it asks | Notes |
|---|---|---|---|
| 01–12 | 3 people × 2 tables | direct person–option facts and single negatives | introductory; every file is four clues, solvable in about a minute |
| 13–24 | 4 people × 2 tables | cross-table pairings ("Pier North is paired with Blue") and chains of negatives | the step up; twelve clues each |

Known gaps (honest): there is no new mechanic after file 13 (G6), no deliberate breather file inside 13–24 (L6), and the four-person files share one clue template, so L5 "teach before testing" is only the 3→4 step. Difficulty of the four-person files is unmeasured. Today's case rotates through files 13–24 by UTC date and repeats every 12 days.

## Events (E2: names only, nothing is collected or sent)
No game-specific event-funnel analytics are built. If a measurement question ever needs one, the candidate events are: `case_open` (index, source: casebook/today/next), `first_mark`, `clue_struck`, `check` (wrong confirmed count, wrong crosses count), `hint` (kind, clues named), `undo`, `case_closed` (index, guided). Adding any of them needs the privacy and authorisation gates in `AGENTS.md`.

## Not doing
No timers, crime/violence, lives, ads, energy, or paywalled hints.

## Open validation
Clue comprehension and grid usability with adults 40+ untested; difficulty calibration of four-person cases unknown.
