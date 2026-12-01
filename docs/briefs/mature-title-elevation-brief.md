# Visual elevation brief — mature titles (Bridge Isles, Kakuro Compass)

These are **live store apps** with deep test suites (20+ tests: daily flow, milestones, hints, chapters, undo fuzz, motion, feedback, contrast, safe area, pseudo-locale, UI sweep). The goal is a premium first impression **without touching rules, content, progress format or i18n keys**.

## Problems seen in captures (414×896)
- Four or five stacked text lines (breadcrumb, headline, rules paragraph, board counter, chapter, badge progress) push the board below the first third of the screen. The board must be the hero.
- The board reads as a flat prototype: pale box (Bridge Isles) or plain cells, with little depth, texture or material.
- Hierarchy is uniform: many lines at similar size and weight.

## Required changes
1. **Compact header:** one line with the title and a small progress chip ("Harbor 12 / 180"), plus a Menu button. Move the rules paragraph into a collapsible "How to play" row (collapsed after the first solve; a coach-like first-run hint is already present, so keep it). Chapter and badge progress go into a single subtle line under the board or into the Menu/Progress sheet. **Keep every string that tests look up**, and grep tests for text before moving or renaming anything.
2. **Hero board, given material:**
   - Bridge Isles: sea-teal water with `Look.grain`, soft-edged sand islands (circle + darker rim + drop shadow), number in a bold serif, bridges as warm wood planks (two parallel lines with end caps). Selected island gets a brass ring.
   - Kakuro Compass: navy board with a faint compass-rose watermark; clue cells with a crisp diagonal and brass sums; entry cells as cream tiles with an inner shadow; the selected cell gets a brass ring and its runs a soft wash.
3. **Vendored kit:** these games keep their own `scripts/motion.gd`, `feedback.gd`, `display.gd` and `safe_area.gd` (their tests reference those paths). You may add `scripts/kit/skin.gd` by copying `shared/parlor-kit/skin.gd` (alias `const Look`). Port the SubViewport guard from `shared/parlor-kit/safe_area.gd` into the game's own `safe_area.gd`, a two-line change.
4. **Typography:** pick one OFL display family from the repo for headings and board numbers (Bridge Isles: Literata 700; Kakuro Compass: Literata 700 for sums and digits) and keep the existing UI font. Copy the font and its OFL file into the game.
5. Do not change `icon.png` (it's the live app icon) or the store docs.

## Gates
`tools/run_game_tests.sh games/<slug>` must stay fully green. Capture launch, mid, solved and menu (use existing `qa_*` hooks, or add `qa_mode` as in `games/daily-fill-in/scripts/main.gd`) at 414×896 and 375×667 with `tools/qa_shot.gd`, then look at every PNG. Report the SUMMARY line, PNG paths and a five-line change list. No git, no sub-agents, and edit only inside `games/<slug>/`.
