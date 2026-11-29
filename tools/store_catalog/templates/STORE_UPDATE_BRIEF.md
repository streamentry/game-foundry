# Brief: update store copy after the 60-level expansion

Each game now has 60 levels (some ramp to larger boards, a few gained modes or rule changes). The store copy still describes the old content ("Six original boards", "a 4×4 board"). You update the copy for the games you are given, in English and in every translation. Worktree: `/Volumes/SANDISK-Data/game-foundry/.claude/worktrees/store-catalog`.

## Hard rules
- Touch only `games/<slug>/docs/store/` for your games. No other files. **No git commands, no subagents**, nothing left running. Scratch files only under `/private/tmp/claude-501/store-copy-<your first slug>/`.
- Product names stay in English everywhere. Do not change subtitles, keywords or short descriptions unless they state a now-wrong count or size.
- Describe only what the game really does now. Read the game's `README.md`, `DESIGN.md` and `scripts/*factory*.gd` / `level_data.gd` to learn the current level count, board sizes and modes. Never invent features.

## Steps per game
1. **English.** In `docs/store/en-US.json` edit `apple.description` and `google_play.full_description` (keep them identical), and make `docs/store/i18n/en.json` `description` the same text. Change only the sentences that are now wrong, typically:
   - the board size (e.g. "on a 4×4 board" → "on boards from 4×4 to 7×7"), and
   - the content sentence (e.g. "Six original boards, each unlocking the next once solved." → "60 original boards that grow gently harder, each unlocking the next once solved.").
   Write the count as the numeral **60**. Mention a new mode or rule only if the game really has it now (e.g. Numberlink: several coloured pairs; Good Eye: a 60-level path plus Practice and Daily Five). Keep the calm, plain tone. Max 4000 characters.
2. **Every translation** in `docs/store/i18n/<lang>.json` (all files except `en.json`): rewrite only the matching sentences in that language so they say the same as the new English, using the numeral **60** and the language's own natural grammar (for example German "60 eigens entworfene Rätsel", Japanese "60問のオリジナル盤面"). Keep the rest of each description exactly as is, including paragraph breaks. Keep `"status"` as it is.
3. Run `python3 tools/store_catalog/check_i18n.py` (from the worktree root) and fix until it reports no problems for your games. Then run `python3 tools/store_catalog/store_docs.py <your slugs>` to regenerate `STORE.md`.
4. Verify with a quick script that no file for your games still contains the old count as a numeral or English word in the content sentence (e.g. grep the English for "Six original", "eight original", "twelve") and that every i18n description contains "60".

## Report (short)
Per game: the new English content sentence(s), number of translation files updated, check_i18n result, and anything you could not do.
