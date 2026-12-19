# Minesweeper Table (was Mine Sweep Table)

Store name from 1.0.1: "Minesweeper Table: Offline"; in-game header "Minesweeper". The slug, bundle ID and save file keep the old name.

Offline Godot 4.7.2 / GDScript mine-clearing logic game for one player. First tap always safe, boards that need no guessing, unlimited undo, hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## Rules as built
- Dig squares to open them. A number counts the mines in the eight squares around it. Open every square without a mine to win. Digging a mine loses the board.
- The first dig is always safe and opens an area (that square and its neighbours hold no mine).
- Hold a square (0.45 s) to flag it; a ring fills round the square as you hold, and the release does not also dig. In Flag mode a hold digs instead. Flag mode marks suspected mines with single taps. Tapping a number whose flags match its count opens the other squares around it (chord); a wrong flag makes that a loss.
- Levels: Beginner 6 x 8 with 6 mines, Intermediate 7 x 9 with 10, Advanced 8 x 10 with 16. Daily board: one seed per day and level.
- Boards are generated from (seed, first dig) and retried until three deduction rules clear them with no guess (`scripts/solver.gd`).
- Undo is unlimited while playing; a lost board can be undone once. Retry replays the same layout.
- Hint opens one square that the numbers prove safe, lights it, and "Why?" in the "?" sheet explains it.
- No timer by default; an optional timer is in the menu. Progress saves and resumes.

In-game languages: every string goes through `I18n.t`; the Menu has a Language picker. Translations live in `i18n/ui/` (English only for now; see `i18n/README.md`).

## Code map
`scripts/rules.gd` pure immutable rules, `scripts/solver.gd` deduction, `scripts/main.gd` flow and saves, `scripts/board.gd` + `cell.gd` the grid, `scripts/sheets.gd` help, menu and end sheets, `scripts/icons.gd` original vector icons, `scripts/kit/` vendored Parlor kit.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, win, help, lose, menu, flagmode, hold, adv_launch, adv_mid`.

## Tests
`bash tools/run_game_tests.sh games/mine-sweep-table`

## Icon
`icon.png`, `icon_bg.png` and `icon_fg.png` are placeholders drawn for the engineering build. Replace them through the brand pipeline before any store submission.
