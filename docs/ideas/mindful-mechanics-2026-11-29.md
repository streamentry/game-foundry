# Mindful mechanics: 10 Dharma-inspired game concepts (MM-001–MM-010)

**Recorded:** 2026-11-29 · **Source:** founder-supplied concept list (pasted in session) · **Status:** hypotheses, `unvalidated`

## Premise

Most "mindfulness" games add calm art on top of standard engagement loops (XP bars, daily streaks, collectibles) that reward craving and attachment. The founder's thesis: **the mechanic itself should deliver the insight**. A player should not read a quote about letting go; holding on should break the game, and letting go should feel like relief.

## Evidence status and guardrails

- **Demand: `unknown`.** No App Store keyword volumes, competitor reviews or player sessions back any of these concepts. Age fit for adults 40+ is `not validated`. None is an approved production title, and none displaces the search-led first-game track (Kakuro) in `docs/research/first-game-decision-2026-11-21.md`.
- **No wellbeing claims.** The source text says players leave "genuinely calmer" or that a game "teaches emotional regulation better than therapy worksheets". These are **untested claims**. Store copy, in-game text and READMEs must not claim calm, stress reduction, emotional regulation, cognitive or health benefits (AGENTS.md). Test whether players *report* the intended feeling; do not assert it.
- **Named games are tone references only** (Dorfromantik, Townscaper, Alto's Odyssey, Tetris Effect, Sekiro, Antichamber, Monument Valley, There Is No Game, Mini Metro, Untitled Goose Game, Coffee Talk, Papers, Please, Pokémon GO). Do not copy their levels, art, UI, names, sounds or trade dress.
- **Respect the tradition.** Use Buddhist ideas (anicca, the two arrows of the Sallatha Sutta, noting, anatta, koans, dependent origination, samadhi, kinhin, metta) accurately and without proselytizing, caricature or claims of spiritual attainment. Prefer plain-language labels in the UI; keep sources in docs.
- **40+ adaptation.** Every reflex concept needs adjustable pace, no fast-gesture-only path, 48 px touch targets, icon + text cues and no mandatory timer for progress. Where "holding still" or "waiting" is the mechanic, the wait is the puzzle, not a penalty.

## Concepts

| ID | Working title | Insight | Core rule the prototype must prove | Prototype folder |
| --- | --- | --- | --- | --- |
| MM-001 | Dust & Gold | Impermanence (anicca), non-attachment | Every placed piece ages; a held board decays to grey dust and locks. Only a voluntary **Sweep** at or near peak beauty banks progress and unlocks new palettes. | `games/dust-and-gold/` |
| MM-002 | The Second Arrow | Pain vs. suffering (Sallatha Sutta) | First Arrows always land and cannot be dodged. Each spawns Second Arrows (panic, blame, "why me?") that multiply if ignored or fought; calmly absorbing the first and dissolving the seconds is the only way to survive. Dodging the first makes it worse. | `games/second-arrow/` |
| MM-003 | Pneuma | Breath as the physics engine | Only two inputs: hold (inhale, rise) and release (exhale, glide). Steady rhythms pass narrow currents; rapid tapping makes the wind turbulent. Microphone breath-detection is optional and deferred. | `games/pneuma/` |
| MM-004 | Note & Dissolve | Vipassana noting | Thoughts drift toward an awareness ring. Grabbing golden Cravings or striking red Aversions splits them; labelling each correctly ("Planning", "Wanting", "Anger"…) as it crosses the ring dissolves it untouched. | `games/note-and-dissolve/` |
| MM-005 | Empty Boat | Ego dissolution (anatta), the empty-boat parable | Your boat starts heavy with titles, trophies and armour: a large hitbox and big spin on every bump. Progress comes from shedding pieces, not upgrading, until a small empty boat slips through. | `games/empty-boat/` |
| MM-006 | The Gateless Gate | Zen koan paradox | Each room is a playable paradox: a door that opens when you walk away, a guardian defeated by putting down your staff and sitting, an exit that appears only after a stretch without input. Goal-seeking moves are the trap. | `games/gateless-gate/` |
| MM-007 | Ripples | Karma as cause and effect (dependent origination) | A 60-second village loop heads toward a jam. You place **one** small intention (patience, a held door, a withheld insult) on one person, then watch the deterministic chain reaction. | `games/karma-ripples/` |
| MM-008 | Stillness Detective | Single-pointed focus (samadhi), sensory grounding | Clues reveal only through stillness: hold still so dust settles over a mark, dim the room to follow a ticking sound, watch steam to find a draft. No inventory hoarding or fast clicking. | `games/stillness-detective/` |
| MM-009 | Slowstep | Walking meditation (kinhin) | Rewards slow, steady steps instead of speed and step counts. A steady cadence paints an ink-wash landscape; rushing smudges it; occasional single micro-prompts ("Notice something blue"). | `games/slowstep/` |
| MM-010 | The Difficult Guest | Loving-kindness (metta) | A late-night tea stall. Guests arrive defensive or rude; tempting reactive replies stay on screen. Listening replies peel back hostility to the fear underneath, moving from friends to strangers to infuriating regulars. | `games/difficult-guest/` |

### Concept notes

**MM-001 Dust & Gold.** Cozy tile-placing on a small terraced or sand-mandala board. The tension is the score you could still add versus the decay you can see coming. Risk: players may feel punished rather than released; test whether the Sweep reads as a ritual or as a loss.

**MM-002 The Second Arrow.** The action-game instinct (dodge everything) is the trap. For 40+ players this must not depend on fast reflexes: adjustable arrow speed, a no-fail pace and large tap targets. Risk: the metaphor may read as "accept harm", which is not the teaching; the text should distinguish unavoidable pain from added suffering.

**MM-003 Pneuma.** One-button hold/release suits accessibility well. The breathing rhythms (box, 4-7-8) are design patterns, **not** health claims. Microphone input is a privacy surface and stays off by default and out of the prototype.

**MM-004 Note & Dissolve.** The original pitch is reflex-driven; the prototype instead uses slow drift and three or four large label buttons so it is a recognition game, not a parry test.

**MM-005 Empty Boat.** Inverts the RPG "level up and grow" loop. Prototype with AI boats only; multiplayer is out of scope. Note the overlap in setting with Mosselora's endless river; keep the art direction distinct.

**MM-006 The Gateless Gate.** First-person is out of scope for a solo Godot prototype; build 2D rooms. Risk: paradox puzzles have very low replay and high content cost per minute.

**MM-007 Ripples.** One intention per run keeps it legible. Different name and mechanic from the existing `games/ripple-rooms/` (a Ripple Effect grid puzzle); the folder is `karma-ripples` to avoid confusion.

**MM-008 Stillness Detective.** First-person 3D and rich sound design are out of scope; the prototype is a single 2D room proving the "stillness reveals" rules. Risk: hold-still mechanics can feel like the app froze; feedback must show progress.

**MM-009 Slowstep.** Real GPS/pedometer use is a privacy and platform permission surface (motion and location). The prototype simulates steps with taps and proves the cadence-steadiness rules only. Encourage looking up, not at the screen; never prompt use while crossing roads.

**MM-010 The Difficult Guest.** Writing quality is the product. Original dialogue only. Avoid diagnosing guests or presenting the player as a therapist.

## Fastest falsification tests

The source text names **Second Arrow, Note & Dissolve and Dust & Gold** as the smallest core loops. For each prototype, the cheapest disconfirming test is a 5-minute unguided session with adults 40+ (record age band): do players discover the counter-intuitive rule without being told, and do they describe the intended feeling in their own words? If most players cannot find the rule, or describe it as punishment or confusion, stop or redesign that concept before adding content.

## Prototype state

Initial Godot 4.7.2 vertical slices were started on 2026-11-29: one folder per concept, pure rules in `scripts/`, headless tests in `tests/`, a minimal playable scene. They are engineering experiments: no device runs, no player sessions, `age fit not validated`. See each game's README for what was built and verified.
