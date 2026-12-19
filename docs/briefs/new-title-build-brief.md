# New-title build brief (implementation agents)

**Goal:** build one complete, store-credible Godot 4.7.2 game in `games/<slug>/` from its `DESIGN.md`, for adults 40+. Unlike the [presentation brief](evergreen-presentation-brief.md), the rules do not exist yet: you write them, test them and then build the screen. Everything in the presentation brief's hard rules 3 and 5–13 applies unchanged; this file adds what is new.

Read first, fully: `games/<slug>/DESIGN.md` (your spec), `docs/briefs/evergreen-presentation-brief.md`, `games/farkle-table/scripts/{main,table,sheets,rules,palette}.gd` and `games/farkle-table/tests/{test_rules,test_scene}.gd` (structure to copy — never the look), and `shared/parlor-kit/README.md`.

## Already scaffolded for you (do not recreate)
`project.godot`, `export_presets.cfg` (bundle id set), `scenes/main.tscn` (root `Control` with `scripts/main.gd`), `scripts/kit/*.gd` (vendored — never edit), `fonts/` (the two families + OFL licences), `assets/sfx/{chime,error,page,place,solve,tap}.wav`, and four generic gates in `tests/`: `test_contrast.gd`, `test_text_size.gd`, `test_safe_area.gd`, `test_ui_sweep.gd`. **Do not edit those four tests.** Fix the game until they pass.

## You write
| File | Contract |
|---|---|
| `scripts/rules.gd` | `extends RefCounted`, static functions only, no nodes, no randomness except through an explicit seed or `RandomNumberGenerator` argument. Everything DESIGN.md §Rules says, exactly. |
| `scripts/ai.gd` (if DESIGN asks) | `extends RefCounted`, static, pure. Must respect the node/time budget in DESIGN. |
| `scripts/palette.gd` | tokens, copy constants (coach lines, How to play text) and font paths — data only, like farkle-table. |
| `scripts/main.gd` + 1–3 helpers (`board.gd`, `sheets.gd`…) | presentation and flow. **No file over 800 lines**; functions short. |
| `tests/test_rules.gd` | every rule in DESIGN §Rules has at least one check, plus the **simulation test** DESIGN names (e.g. 200 seeded AI-vs-AI games all terminate within the bound with a legal result). Print `checks=N failures=M`; `quit(1)` on any failure. |
| `tests/test_scene.gd` | scene builds; one real move through main's own methods; save → `read_data()` round-trip; a fresh scene resumes it; the Menu contains exactly one `ReduceMotionToggle`; `qa_mode("win")` reaches a finished state; every extra QA mode in DESIGN runs without error. |
| `README.md` | what the game is, rules summary (the documented variant), how to run and test, status line: "Engineering build. Not submitted to any store; age fit not validated." |
| `docs/store/en-US.json` | same schema and keys as `games/farkle-table/docs/store/en-US.json`; describes only implemented behavior; `"status": "draft — owner review pending"`; Apple name ≤30, subtitle ≤30, keywords ≤100 chars comma-separated without spaces, promotional text ≤170; Google title ≤30, short description ≤80. Never name a competitor or a trademark (see DESIGN §Not doing). |
| `art/make_icon.py` | Python 3 + Pillow script that writes `icon.png` (1024²), `icon_fg.png` and `icon_bg.png` (432², adaptive layers) into the game root from DESIGN §Icon. Original geometric art, no text. Run it once. |

## Save and QA hooks
Save path `user://playtest_v1.json`, format `{"version":1,"state":{...}}`, atomic write (tmp + rename) like the reference. Validate every loaded field; a corrupt or old save must load as a fresh game, never crash. Main exposes `read_data() -> Dictionary`, `qa_reset(seed:int)`, `qa_play_moves(n:int)`, `qa_mode(mode:String)` (`mid`, `win`, `menu` + DESIGN extras) and a `page` member.

## Usage telemetry (since 2026-12-19)
Every game ships the shared telemetry kit, on by default ([architecture.md › Usage telemetry](../architecture.md#usage-telemetry-2026-12-19)). If `scripts/telemetry/` and the `FoundryTelemetry` autoload are not already scaffolded, run `python3 tools/sync_foundry_telemetry.py <slug>` (see `shared/foundry-telemetry/README.md` for its flags); never edit the vendored files. The Menu/Settings sheet needs a "Share anonymous usage statistics" switch bound to the autoload's consent, on by default, localized like every other string. Never create or commit `telemetry.cfg`. Store copy and README must not say "no data collected", "no analytics", "no network" or "nothing leaves your device"; "no ads", "no account" and "plays offline" stay true.

## Computer opponents and the UI sweep
The 3,000-tap sweep presses random buttons, including during the computer's turn. The computer's move is chosen by `ai.gd` synchronously (within the DESIGN budget) and then *played back* with motion; state never waits on animation, and a button pressed mid-playback either works or is disabled — never wedges. In headless tests (`DisplayServer.get_name() == "headless"`), use zero-length delays.

## Godot 4.7 pitfalls (seen before)
- `:=` cannot infer from a Variant (Dictionary/Array element): write the type (`var n: int = d["n"]`).
- JSON numbers load as floats — convert and range-check before use.
- Never name members `size`, `scale`, `name`, `position`, `visible`, `theme`, `focus_mode`.
- Variable fonts: always `Look.font(path, weight, axes)`; never `load()` a variable font directly (it renders at the file's default weight).
- `push_error` in a test marks failures only if you also count them; follow the `expect()` pattern.
- Run `tools/run_game_tests.sh games/<slug>` from the repo root; it imports first. A parse error anywhere fails every test — read the first error.

## Gates (all must pass before you report done)
Exactly the presentation brief's gate block: `tools/run_game_tests.sh games/<slug>` prints all passed, then the five `qa_shot.gd` captures (launch, mid, win, menu, and `mid` at 375×667). Open every PNG with Read and fix what looks wrong. Report: the final SUMMARY line, PNG paths, the rules variant you implemented, and anything in DESIGN you could not do. Do not claim device testing, age fit, demand or store readiness.

## Hard limits
Edit only `games/<slug>/`. No git commands. No sub-agents. No network. No new fonts, no third-party code or assets, no trademarks in copy or code identifiers.
