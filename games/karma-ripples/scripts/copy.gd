extends RefCounted
## All onboarding, hint and short UI strings for Ripples (MM-007) in one place.
## HOW_TO_PLAY explains controls only and must never contain HIDDEN_RULE_WORDS.

## One short page per control group, so each page fits at 100% text on the smallest screen.
const HOW_TO_PAGES: Array = [
	"Tap a villager on the square. The Villager button steps through everyone.",
	"Tap Intention to choose one. Then move the timeline to a moment.",
	"Tap Place, then Play. Step moves the square on by half a second.",
	"At the end, the list shows what caused what. You can place one intention per run; Restart clears it.",
]
const HOW_TO_PLAY: String = "Tap a villager on the square. The Villager button steps through everyone.\n" \
	+ "Tap Intention to choose one. Then move the timeline to a moment.\n" \
	+ "Tap Place, then Play. Step moves the square on by half a second.\n" \
	+ "At the end, the list shows what caused what. You can place one intention per run; Restart clears it."

const HIDDEN_RULE_WORDS: PackedStringArray = [
	"earlier is better", "earlier", "earliest", "upstream", "before the trouble",
	"at the start", "the first thing", "who started", "root cause", "start of the chain",
	"sooner", "the beginning",
]

const HINT_FIRST: String = "Watch the first thing that goes wrong. Who started it?"
const HINT_PLAIN: String = "Find the first bump or snap in the list. Try an intention on the villager who starts it, at a moment before that bump or snap."

const SCENE_LOCKED: String = "Locked. Solve the scene before this one to open it."
const SCENE_SOLVED: String = "Solved"
const SCENE_OPEN: String = "Open"
const NO_INTENTION: String = "No intention placed yet. Placing one is optional."
const INTRO_BUTTON: String = "Start"
const NEXT_SCENE_BUTTON: String = "Next scene"
const ONE_PER_RUN: String = "Only one intention per run. Restart to try another."
