# Millpond

Nine Men's Morris (Mill, Mühle) on a slab of slate by a mill pond. Place nine stones, move them, close mills and take stones. One player against Lotte, Emil or Gerda, or two people on one phone, and 48 small mill problems. Offline, no ads, no timer, no account.

**Demand not validated; age fit not validated.** Store state: `publishing_status.json`. Brief, rules and rivals: `DESIGN.md`.

## Rules as built
- Placing, moving, and flying with three stones (a menu switch, on by default).
- A mill takes one stone; a stone in a mill is safe while another is free; two mills at once take one stone.
- Fewer than three stones or no legal move loses. Draws: the same position three times, or 100 moves with no mill.
- Mill problems: 48 positions, pale to move, close a mill within two or three turns whatever the other side does. Exactly one first step works.
- Undo against the computer goes back to just before your last turn; with two players, one step.

## Layout
- `scripts/rules.gd`: pure rules. A game is its step list; everything else is replayed from it.
- `scripts/ai.gd`: the computer and the hint. The sharp level's search runs on a thread started in `main.gd`.
- `scripts/main.gd` flow, `board.gd` + `point.gd` the slate and its marks, `plaque.gd` the two sides, `sheets.gd` help/menu/result, `save.gd` saved data and backup, `nudges.gd` reminder triggers and lines (inert), `fit.gd` sizes for short windows and Larger text.
- `scripts/problems.gd`: the problem positions and their solver, pure; `problem_play.gd` playing one, `problem_shelf.gd` the list. `python3 tools/make_problems.py --write` makes the positions again (same seed, same list).
- `scripts/kit`, `scripts/foundry`, `scripts/telemetry`, `addons/foundry_apple_net`, `addons/foundry_review`: vendored. Do not edit here.
- `i18n/ui/*.json`: 37 languages, English master plus machine drafts, **native review pending** for all of them. After editing: `python3 tools/i18n_extract.py` (lists strings missing from `en.json`), then `python3 tools/i18n_build.py`; after editing Chinese: `python3 tools/make_cjk_fonts.py --sc … --tc …`.
- Icon, header and store pictures: `art/README.md`.

## Test
The positions an independent review broke the game with are kept in `tests/test_regressions.gd`.

```bash
bash tools/run_game_tests.sh games/millpond      # one after another, as CI does
games/millpond/tests/run_parallel.sh             # the same tests at once
```
QA screens for `tools/qa_shot.gd`: `launch, place, mill, move, select, fly, trail, hint, why, two, win, lose, problem, problem_wrong, problem_solved, shelf, menu, help`, with options after `+` (`morning`, `night`, `large`, `contrast`, a language code), for example `mill+night+large`.

## Not in the build
- The native local-notification plugin. The rules are wired and tested; without the plugin nothing is sent and the reminder switch stays hidden. The reminder lines have not been read by a person.
- Online play, variants of the game, a move list.

## Not checked
Any phone, tablet or simulator; Android; VoiceOver and TalkBack; airplane mode on a device; players; the rivals (read from listings only); native review of translations; a trademark search for the name.
