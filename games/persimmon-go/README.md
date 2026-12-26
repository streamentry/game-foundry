# Persimmon Go

Go (Baduk, Weiqi) on a 9x9 board of persimmon lacquer, for adults who are curious about it or played long ago. The board shows a stone's breaths before you place it. Three computer players, two people on one phone, a head start of 2 to 4 stones, and 60 small positions in which exactly one first move works. Offline, no ads, no timer, no account.

**Demand not validated; age fit not validated.** Store state: `publishing_status.json`. Brief, rules and rivals: `DESIGN.md`.

## Rules as built
- 9x9, black first. A group with no breath is taken. A move may not leave its own group without a breath, or bring back any earlier position of the game.
- Two passes in a row open the count: area counting, 6.5 points for White (0.5 with a head start). Stones that cannot be saved are proposed; a tap on a group changes that; "Play on" goes back to the board.
- Undo against the computer goes back to before your last move and its reply, with two players one move.

## Layout
- `scripts/rules.gd`: pure rules; a game is its log. `scripts/ai.gd`, `ai_board.gd`: the computer, the hint and the proposal of lost stones. The searches run on threads (`computer.gd`, `count_flow.gd`).
- `scripts/problems.gd`: the 60 positions and the solver that answers them. `tools/verify_problems.py` proves all 60 again with a separate full-board search in C (2 seconds). `tools/make_problems.py` made them; chapters 2 and 3 were then picked by hand from its output, so **do not run it with `--write`**: that would replace them.
- `scripts/main.gd` flow; `screen.gd` builds the screen; `board.gd`, `board_art.gd`, `point.gd` the board; `tray.gd`, `bowl.gd`, `pip.gd` the tray; `game_flow.gd`, `count_flow.gd`, `position_play.gd` the three kinds of play; `sheets.gd`, `help_sheet.gd`, `position_shelf.gd` the sheets; `words.gd` every sentence; `save.gd` saved data and backup; `fit.gd` sizes.
- `scripts/kit`, `scripts/foundry`, `scripts/telemetry`, `addons`: vendored. Do not edit here.
- `i18n/ui/*.json`: 37 languages, English master plus machine drafts, **native review pending** for all of them. After editing: `python3 tools/i18n_extract.py`, then `python3 tools/i18n_build.py`; after editing Chinese: `python3 tools/make_cjk_fonts.py --sc … --tc …`.

## Test
```bash
bash tools/run_game_tests.sh games/persimmon-go      # one after another, as CI does
games/persimmon-go/tests/run_parallel.sh             # the same tests at once
python3 games/persimmon-go/tools/verify_problems.py  # the 60 positions
```
QA screens for `tools/qa_shot.gd`: see the head of `scripts/qa_stage.gd`.

## Not in the build
A native notification plugin (reminder rules and lines exist and are tested; nothing is asked or sent; no person has read the lines). Larger boards, online play, ranks, a strength claim.

## Not checked
Any phone, tablet or simulator; Android; VoiceOver and TalkBack; airplane mode on a device; players; the rivals (read from listings and reviews only); native review of translations; a trademark search for the name.
