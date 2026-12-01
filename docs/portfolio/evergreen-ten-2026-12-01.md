# Evergreen ten — portfolio polish record (2026-12-01)

**Goal (founder):** turn ten playtests into polished, memorable, store-ready games for adults 40+, in priority order Daily Fill-In → Farkle Table → Daily Logic Mystery → the rest. **This record tracks craft and readiness. It is not evidence of demand, age fit or acquisition.** Every gate in `AGENTS.md` still applies.

## Portfolio map: one emotional promise each

| # | Game | Fantasy | Visual identity | Type pairing | Signature moment |
|---|---|---|---|---|---|
| 1 | Daily Fill-In | Sunday paper and a pencil | newsprint, ink, marigold highlighter, vermilion | Fraunces + Atkinson Hyperlegible | **FILED** rubber stamp |
| 2 | Farkle Table | dice night at a friend's table | bottle-green felt, ivory dice, brass, walnut | Alegreya + Figtree | tumble → bank count-up |
| 3 | Daily Logic Mystery | a gentle detective's casebook | violet-walnut desk, manila folder, red pencil | IBM Plex Serif + Manrope | **CASE CLOSED** + typed summary |
| 4 | Cribbage Table | cabin cribbage evening | maple peg board, cobalt and cranberry pegs | Lora + Nunito | pegs hop the track; counted aloud |
| 5 | Bridge Isles | calm harbour charting | sea teal, sand islands (existing) | existing | existing (elevation pass pending) |
| 6 | Codeword Press | night shift at a letterpress | **dark** slate, cream slips, copper | Literata + Atkinson Hyperlegible | letter ripples through every code; **PRINTED** |
| 7 | Hanafuda Garden | veranda through the seasons | lacquer, washi, gold leaf, 12 original month emblems | Fraunces (soft) + Manrope | koi-koi decision, petal finish |
| 8 | Acrostic Notes | a hidden note in a book | blush stationery, plum ink, sage sprig | Source Serif 4 + Figtree | note reveals and re-sets in full |
| 9 | Kakuro Compass | navigating by numbers | navy and brass (existing) | existing | existing (elevation pass pending) |
| 10 | Pinochle Parlor | art-deco card room | **dark** navy, baize, brass | Lora + Figtree | meld sweep, trick chips |

No two titles share both a palette and a pairing. Two dark themes (Codeword, Pinochle) deliberately vary the portfolio. Each game's `DESIGN.md` holds tokens with contrast ratios, layout, motion table, audio, copy voice, screenshot story and open validation.

## Shared standard (enforced, not aspirational)
- **Parlor kit** (`shared/parlor-kit/`, vendored per game by `tools/sync_parlor_kit.py`): motion tiers, sound and haptics with saved toggles, Larger text, High contrast, safe area, drawn switches, `card_face.gd` (optional four-colour suits), `die_face.gd` (drawn pips, tumble).
- **QA gates in every polished game:** contrast ≥4.5:1 (7:1 in High contrast), 16 px text floor, safe-area, and a UI sweep (touch targets ≥44 pt, no right-edge overflow at six sizes with Larger text on and off, 3,000 random taps), plus rules and scene tests.
- **First 30 seconds:** straight into play, a three-step coach on the real actions, and the first win in about a minute.
- **Ethics:** no timers, streak pressure, currency, ads or gambling language; hints explain rather than spoil; honest "solved with a hint".

## Pipeline (repeatable)
1. Identity spec → `games/<slug>/DESIGN.md` (Opus).
2. Implementation → Haiku agent per `docs/briefs/evergreen-presentation-brief.md` (max five at a time, one game directory each).
3. Review → Opus reruns `tools/run_game_tests.sh`, captures with `tools/qa_shot.gd`, and inspects every screen.
4. Icon concepts → `tools/brand/gen_icons.sh` (Codex built-in image_gen; prompts in `tools/brand/icon_prompts.json`).
5. Brand kit → `tools/brand/brand_kit.py` (icon, adaptive layers, Play feature graphic, lockup in the game's own font).
6. Store screenshots → `tools/brand/store_shots.py` (real build at 1290×2796; raw and framed kept separate).
7. Store copy → `docs/store/en-US.json` (truthful to the build) → translations (machine draft, native review pending) → `tools/store_catalog/check_i18n.py`.
8. Readiness → `tools/brand/publish_checklist.py` writes `docs/store/CHECKLIST.md` from disk.
9. Publish → existing `tools/store_catalog/` ASC/Play clients, **only after founder authorization per build**.

## Status
_Updated as each game lands; see each `docs/store/CHECKLIST.md` for the computed view._

| Game | Tests (local, Godot 4.7.2) | First 30 s + signature | Brand kit | Store master | Real-build shots | Translations | Remaining gates |
|---|---|---|---|---|---|---|---|
| Daily Fill-In | 6/6 | coach → warm-up → **FILED** stamp | ✓ (Codex icon v1) | ✓ | 5 | 75 machine drafts | owner declarations, builds, native review, devices, 40+ sessions |
| Farkle Table | 6/6 | coach → roll → bank count-up; watchable CPU turn | ✓ (v1) | ✓ | 6 | 75 machine drafts | same |
| Daily Logic Mystery | 6/6 | coach → ✗/✓ grid → **CASE CLOSED** | ✓ (v1) | ✓ | 4 | 75 machine drafts | same |
| Cribbage Table | 6/6 | coach → discard → counted-aloud show, pegs hop | ✓ (v1) | ✓ | 5 | 75 machine drafts | same + experienced-player review of computer play |
| Bridge Isles (live) | 23/23 | elevated board; all marks ≥3:1 on water | concept only (live icon kept) | existing | 3 | existing 76 | owner decision on icon/screens; submit update |
| Codeword Press | 6/6 | coach → letter ripple → **PRINTED** | ✓ (v2) | ✓ | 4 | 75 machine drafts | same as Fill-In |
| Hanafuda Garden | 6/6 | coach → month match → Stop/Koi-koi | ✓ (v1) | ✓ | 4 | 75 machine drafts | same + Japanese-player review of original card art |
| Acrostic Notes | 6/6 | coach → clue bar → note revealed → Notebook | ✓ (v2) | ✓ | 4 | 75 machine drafts | same + editorial review of passages |
| Kakuro Compass (live) | 23/23 | elevated board; keypad under board | concept only (live icon kept) | existing | 3 | existing 76 | owner decision on icon/screens; submit update |
| Pinochle Parlor | 6/6 | coach → melds found → legal-card rings | ✓ (v1) | ✓ | 4 | 75 machine drafts | same + experienced-player review of practice variant |

**Content change with retention value:** Daily Fill-In went from 46 cycling editions to 46 classics plus 320 generated daily editions released one per local day (no future papers visible), all re-verified unique in Godot.

**Findings fixed along the way:** Daily Fill-In failed to load on Godot 4.7.2 (`focus_mode` member collision); Farkle's scene and safe-area tests failed at baseline; "You's turn" copy; the kit's safe-area applied desktop insets inside SubViewport captures; Codeword's `today_index()` was unreachable (daily claim removed from copy); clues/keypads/actions below the fold in four games; Bridge Isles board marks below 3:1.

**Store state (2026-12-01):** the eight new titles have App Store and Google Play records, presets and profiles, and complete English plus translated listings, icons, feature graphics and screenshots pushed and read back via API (see the decision log). No build is uploaded and no owner declaration is made.

**Known gaps (honest):** no physical-device or 40+ player validation; translations are machine drafts pending native review; owner declarations (age rating, privacy, content rating, Data safety, target audience, price) are open; several games list minor motion deviations (no card-flight tween in Hanafuda/Pinochle) in their READMEs.
