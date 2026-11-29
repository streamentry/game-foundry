extends RefCounted
## Original case content for Stillness Detective: room geometry, clue timings,
## note text and deduction options. Pure data; no scene or input dependencies.

const ROOM_SIZE: Vector2 = Vector2(382.0, 400.0)
const TARGET_RADIUS: float = 70.0
const MAX_DT: float = 1.0

const CLUE_IDS: Array = ["floor_ring", "ticking", "draft", "latch_thread", "ledger"]
const OPTION_IDS: Array = ["latched_inside", "blue_thread", "steam_warped"]
const CORRECT_OPTION: String = "blue_thread"

const TARGETS: Dictionary = {
	"clock": Vector2(300.0, 110.0),
	"steam": Vector2(110.0, 270.0),
	"latch": Vector2(330.0, 240.0),
	"scroll": Vector2(300.0, 326.0),
}

## technique: settle (no input), dim (eyes closed near target),
## watch (finger on target), lean (finger on target).
const CLUES: Dictionary = {
	"floor_ring": {"technique": "settle", "seconds": 8.0, "target": ""},
	"ticking": {"technique": "dim", "seconds": 4.0, "target": "clock"},
	"draft": {"technique": "watch", "seconds": 5.0, "target": "steam"},
	"latch_thread": {"technique": "lean", "seconds": 3.0, "target": "latch"},
	"ledger": {"technique": "lean", "seconds": 3.0, "target": "scroll"},
}

const CLUE_TITLES: Dictionary = {
	"floor_ring": "Ring on the boards",
	"ticking": "The clock was moved",
	"draft": "Draft from the window",
	"latch_thread": "Blue thread on the latch",
	"ledger": "Line in the ledger",
}

const CLUE_NOTES: Dictionary = {
	"floor_ring": "Once the dust settled, a clean ring showed on the boards where a cushion had stood. It was dragged toward the window after the house was shut.",
	"ticking": "Close to the clock the ticking is louder than it should be. Its hands were set forty minutes early, and nobody on staff admits to it.",
	"draft": "The steam leans toward the back wall. Air is moving through the room, so the window was open at some point during the night.",
	"latch_thread": "A fine blue thread is caught in the notch of the latch. The house linen is cream, so this came from somewhere else.",
	"ledger": "The tea master's ledger reads: 'Cushion by the window asked for twice. Guest left before the bell.'",
}

const OPTION_TEXT: Dictionary = {
	"latched_inside": "The guest latched it from inside and then left through the door.",
	"blue_thread": "A blue thread was looped through the gap and pulled the latch shut from outside.",
	"steam_warped": "The steam warped the frame and the latch dropped by itself.",
}

const TECHNIQUE_HINTS: Dictionary = {
	"settle": "Keep still. A touch, a moved dot or an eye toggle disturbs the dust.",
	"dim": "Close your eyes and keep the dot near the clock. The waves grow stronger as you get closer.",
	"watch": "Rest one finger on the steam and do not lift it.",
	"lean": "Lean in: rest one finger on the object and do not lift it.",
}

const QUESTION: String = "The window was found latched from the inside. What most likely happened?"
const IDLE_HINT: String = "Nothing is settling yet. Hold still, close your eyes, rest a finger on the steam, or lean in on the latch or the scroll."
const SETTLE_ANCHOR: Vector2 = Vector2(190.0, 200.0)
