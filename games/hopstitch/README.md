# Hopstitch

Chinese Checkers (Sternhalma) on a felt star, played with sewing buttons. Pick up a button and every hole it can reach lights up; tap one and the whole hop is drawn and numbered before it moves. One player against one, two, three or five computer players. Offline, no ads, no timer, no account.

**Demand not validated; age fit not validated.** Store state: `publishing_status.json`.

## Rules as built
- 121 holes, ten buttons a side. Two, three, four or six sides; five has no fair star.
- Move one button to a neighbouring hole, or hop over exactly one neighbouring button into the empty hole behind it, and keep hopping while you can. Nothing is captured. A chain never lands twice in one hole.
- First to fill the point across wins. A button that reaches that point may only move inside it.
- **Blocked point:** once five of your buttons are in the point across, that point is full, or sixty rounds are over, your button may step or hop onto someone else's button there and trade places with it.
- A trade can fill another side's point; that side then wins.
- A side with no legal move is passed over. The side that starts moves on by one each game.
- A short game starts after eight rounds played for everyone by the steady level. Undo does not go into those.

## Layout
- `scripts/rules.gd`: pure rules. A game is its move list; everything else is replayed from it.
- `scripts/look_back.gd`: your turns in a finished game and the hop you missed, pure; `walk.gd` its buttons.
- `scripts/fit.gd`: sizes for short windows. `qa_stage.gd`: staged states for tests and pictures. `reasons.gd`: the hint's sentence.
- `scripts/ai.gd`: the other sides, the hint and the opening of a short game.
- `scripts/main.gd` flow; `star.gd` board and touch, `hole.gd` keyboard and screen-reader targets, `sewn.gd` button and thread painter, `name_tag.gd`, `tape.gd`, `glyph.gd`; `sheets.gd` help, menu, result; `save.gd` saved data and backup; `nudges.gd` reminder triggers and lines.
- `scripts/kit`, `scripts/foundry`, `scripts/telemetry`, `addons/foundry_apple_net`, `addons/foundry_review`: vendored. Do not edit here.
- `i18n/ui/*.json`: 37 languages, English master plus machine drafts, **native review pending** for all of them. After editing: `python3 tools/i18n_build.py`; after editing Chinese: `python3 tools/make_cjk_fonts.py --sc … --tc …`.
- Icon, header and store pictures: `art/README.md`.

## Test
```bash
bash tools/run_game_tests.sh games/hopstitch      # one after another, as CI does
games/hopstitch/tests/run_parallel.sh             # the same tests at once
```
QA screens with `tools/qa_shot.gd`: `launch, mid, pick, aim, hint, why, trail, four, six, win, lose, careless, look_back, practice, menu, help`, with looks in front, for example `day-large-six` or `ja-help`.

## Not in the build yet
- Two people on one phone, online play, and a game against four computer players.
- The native local-notification plugin (`shared/foundry-kit/native`). The rules are wired and tested; without the plugin nothing is sent and the reminder switch stays hidden.
