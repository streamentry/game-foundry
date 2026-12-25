# Millpond

Nine Men's Morris (Mill, Mühle) on a slab of slate by a mill pond. Place nine stones, move them, close mills and take stones. One player against Lotte, Emil or Gerda, or two people on one phone. Offline, no ads, no timer, no account.

**Engineering build. Not submitted to any store. Demand not validated; age fit not validated.** Store state: `publishing_status.json`. Brief, rules and rivals: `DESIGN.md`.

## Rules as built
- Placing, moving, and flying with three stones (a menu switch, on by default).
- A mill takes one stone; a stone in a mill is safe while another is free; two mills at once take one stone.
- Fewer than three stones or no legal move loses. Draws: the same position three times, or 100 moves with no mill.
- Undo against the computer goes back to just before your last turn; with two players, one step.

## Layout
- `scripts/rules.gd`: pure rules. A game is its step list; everything else is replayed from it.
- `scripts/ai.gd`: the computer and the hint. The sharp level's search runs on a thread started in `main.gd`.
- `scripts/main.gd` flow, `board.gd` + `point.gd` the slate and its marks, `plaque.gd` the two sides, `sheets.gd` help/menu/result, `save.gd` saved data and backup, `nudges.gd` reminder triggers and lines (inert).
- `scripts/kit`, `scripts/foundry`, `scripts/telemetry`, `addons/foundry_apple_net`: vendored. Do not edit here.
- `i18n/ui/*.json`: 37 languages, English master plus machine drafts, **native review pending** for all of them. After editing: `python3 tools/i18n_extract.py` (lists strings missing from `en.json`), then `python3 tools/i18n_build.py`; after editing Chinese: `python3 tools/make_cjk_fonts.py --sc … --tc …`.
- `art/make_icon.py` draws the icon.

## Test
The positions an independent review broke the game with are kept in `tests/test_regressions.gd`.

```bash
bash tools/run_game_tests.sh games/millpond      # one after another, as CI does
games/millpond/tests/run_parallel.sh             # the same tests at once
```
QA screens for `tools/qa_shot.gd`: `launch, place, mill, move, select, fly, trail, hint, why, two, win, lose, menu, help`, with options after `+` (`morning`, `night`, `large`, `contrast`, a language code), for example `mill+night+large`.

## Not in the build
- The native review-request plugin and the native local-notification plugin. The rules for both are wired and tested; without the plugins nothing is asked or sent, and the reminder switch stays hidden. The reminder lines have not been read by a person.
- Online play, variants of the game, a move list.

## Not checked
Any phone, tablet or simulator; Android; a signed build; VoiceOver and TalkBack; airplane mode on a device; players; the rivals (read from listings only); native review of translations; a trademark search for the name.
