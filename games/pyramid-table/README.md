# Pyramid Table

Offline Godot 4.7.2 / GDScript Pyramid solitaire with numbered deals, unlimited undo and hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## Rules
- 52 cards: 28 in a pyramid of seven rows (row r has r+1 cards, each overlapped by the two cards below it) and 24 in the stock. The waste pile sits beside the stock.
- Values: Ace 1, 2 to 10 face value, Jack 11, Queen 12, King 13.
- A pyramid card is free when no card overlaps it. The top card of the waste is also in play. The face-down stock card is not.
- Tap two free cards that add up to 13 to remove them. A free King (13) is removed alone with one tap.
- Tap the stock to turn one card onto the waste. When the stock is empty, tap its slot to turn the waste over again: the stock can be gone through three times in all (three pips show the passes left).
- Win: all 28 pyramid cards are removed. Stuck: no pair, no King, stock empty and no pass left. A stuck deal offers Undo and Next deal.
- Deals are numbered (1, 2, ...). A deal number always gives the same layout. Not every number is winnable. With **Only winnable deals** on (the default), new and next deals come from `scripts/winnable_deals.gd`: the 612 of deals 1–1,200 that the built-in solver wins (`tests/test_winnable.gd`). `R.stuck_deal()` finds a deal that can end stuck.

## Files
- `scripts/rules.gd` pure rules (no UI): deal, exposure, pairs, kings, stock, recycle, win, stuck, hint choice, solver.
- `scripts/main.gd` state, taps, hint, undo, save and resume. `scripts/hint_search.gd` the time-capped hint search; `scripts/winnable_deals.gd` the generated list of solver-won deals (`tools/gen_winnable.gd`, `tools/build_winnable.py`); `scripts/qa_hooks.gd` QA capture modes; `scripts/i18n.gd`, `scripts/font_chain.gd` and `i18n/` the 39 languages; `scripts/pair_mark.gd`, `scripts/pair_card.gd`, `scripts/seal.gd`, `scripts/milestones.gd` pair marks and seals. Save file: `user://pyramid_v1.json`.
- `scripts/board.gd` card layout (cards are Buttons; the whole card rectangle is the tap target). `scripts/sheets.gd` help, menu and win sheets.
- `scripts/kit/` the vendored Parlor kit (motion, sound, haptics, display settings, safe area, drawn cards). Do not edit here; sync with `tools/sync_parlor_kit.py`.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, stuck, win, help, pairs, menu, seal`.

## Tests
`bash tools/run_game_tests.sh games/pyramid-table`
