# Matchstick Post — Sunday puzzle postcard

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

**Feeling:** a paper riddle worth passing to a friend. Paper #F8F0E1, ink #443529, wood #55352A, terracotta #A14F2B, success #24644B. Original vector matchboard. Big high-contrast prompts, 52px named controls, explicit occupied/empty markers, direct tap plus named controls, scroll for smaller heights, larger text setting. No timer or guilt. Signature moment: the repaired equation turns green and the discovery count advances, with an explicit textual confirmation. No answer spoilers in share. Current icon is an original placeholder; fallback system font and actual-device layout, contrast and touch tests remain unverified. Motion is short and can be turned off with Reduce motion (see Motion). Screenshots must be real game captures.

## Loop (G1)

Read the wrong equation → lift one solid stick (tap it or use the named controls) → place it in a dashed empty slot → instant verdict. A wrong move restores the original with a calm note; a correct one slides the stick home, stamps POSTED and adds the equation to the fix ledger → Reset to find another fix, or Next.

## Board states (A2, X1)

Never colour alone. Each state has its own shape:

| State | Shape | Colour | Contrast on paper |
|---|---|---|---|
| Empty slot | thin dashed line | #8A7660 | 3.8:1 |
| Stick | solid bar, round head | #55352A | 9.6:1 |
| Lifted stick | raised 6 px, ring at its head | #A14F2B | 5.1:1 |
| Solved stick | solid bar plus "SOLVED" with a drawn check mark | #24644B | 6.2:1 |

`tests/test_board_states.gd` checks the shapes are distinct and every colour clears 3:1 (ink text 4.5:1).

## Help (G8)

Hints climb three steps for the first fix not yet found: which number the stick leaves, then which stick, then where it goes. The ladder survives a wrong move and restarts after a new fix or a new puzzle. The button shows the step ("Hint 2/3").

## Journey and names (P2, P4, L9)

Each puzzle has a postcard place name (`scripts/puzzle_names.gd`). Under the caption the fix ledger lists found equations and one "Missing: ? + ? = ?" line per fix left, never revealing an answer. A route line counts practice puzzles with every fix found; milestone notes appear once at 5, 10, 20 and 28. Daily play never counts toward the route. No streaks.

## Motion (F3, F4)

| Event | Motion | Duration | Reduce motion |
|---|---|---|---|
| Correct fix | moved stick slides from its old slot (ease-out) | 0.28 s | shown at rest |
| After slide | postmark rings scale in, tilted −8° | 0.18 s | shown at rest |

Taps are ignored while the slide runs; Reset finishes it at once. Every tween ends at exactly 1.0 (`tests/test_motion.gd`). Reduce motion is a persisted toggle beside Larger text; saves without the key load with motion on.

## Level plan (G6, L5) — current state

28 hand-set fixtures, each exhaustively enumerated in GDScript and Python. Puzzle 1 has one fix; puzzles 2–3 introduce multiple fixes and moving a stick between numbers. Subtraction appears among the fixtures without a separate introduction; a proper teach → test → combine order is not yet designed. The catalog promise of 60 verified boards (L1) is not met.

## Events (E2) — defined, not instrumented

First launch, puzzle open (practice/daily, id), lift, wrong move, fix found (fresh/repeat), hint step, all fixes found, milestone, challenge copied, setting changed. The build does not record or send these game-specific events; they name what a future, disclosed measurement would count.
