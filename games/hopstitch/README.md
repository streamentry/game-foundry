# Long Acre

Dots and Boxes as a map of fields. You plant hedges between posts; close the fourth side of a field and it is sown for you, and you plant again. More fields wins. One player against Wren, Bram or Maud, or two people on one phone. Offline, no ads, no timer, no account.

**Engineering build. Not submitted to any store. Demand not validated; age fit not validated.** Store state: `publishing_status.json`.

## Rules as built
- Boards of 4×4 to 7×7 fields. Closing a field gives another turn; one hedge can close two fields.
- You never have to close a field you could close. Even boards can tie. The two sides take turns starting.
- Undo goes back to just before your last hedge, as often as you like, until the game ends.

## Layout
- `scripts/rules.gd`: pure rules. A game is its move list; everything else is replayed from it.
- `scripts/ai.gd`: the computer and the hint. It sees only the planted hedges.
- `scripts/main.gd` flow, `field.gd` + `fence.gd` board, `sheets.gd` help/menu/result, `save.gd` saved data and backup, `nudges.gd` reminder triggers and lines.
- `scripts/kit`, `scripts/foundry`, `scripts/telemetry`: vendored. Do not edit here.
- `i18n/ui/*.json`: 37 languages, English master plus machine drafts, **native review pending** for all of them. After editing: `python3 tools/i18n_build.py`; after editing Chinese: `python3 tools/make_cjk_fonts.py --sc … --tc …`.

## Test
The positions an independent review broke the game with are kept in `tests/test_regressions.gd`.

```bash
bash tools/run_game_tests.sh games/long-acre      # one after another, as CI does
games/long-acre/tests/run_parallel.sh             # the same tests at once
```
QA screens: `launch, mid, hint, lanes, gift, why, big, two, win, lose, menu, help` with `tools/qa_shot.gd`.

## Not in the build yet
- The native review-request plugin and the native local-notification plugin (`shared/foundry-kit/native`). The rules for both are wired and tested; without the plugins nothing is asked or sent, and the reminder switch stays hidden.
