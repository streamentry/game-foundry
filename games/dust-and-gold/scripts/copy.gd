extends RefCounted
## Every onboarding and hint string. HOW_TO_PLAY explains the controls only.
## HIDDEN_RULE_WORDS lists phrases that would give the twist away; no HOW_TO_PLAY
## text may contain one (tests/test_copy.gd checks this, case-insensitively).

const HOW_TO_PLAY: String = "Pick a tile: Stone, Reed or Pool. Tap an empty square to place it. Each placement is one turn, and every tile in the garden ages by one turn.

Tiles show their age in words: new, aging, then dust. Dust blocks its square for good.

Tap Sweep once, then tap it again, to clear every tile and all dust. Points banked from each garden add up and unlock palettes.

The chips above the board show the garden number, the beauty now, the best beauty so far, points banked against the target, placements left, and dust against the count that locks the garden.

Undo takes back your last placement, one step only. It cannot undo a sweep.

Restart this garden is in the Menu. It asks you to tap twice.

Each garden has a target and a limited number of placements. Reach the target to pass the garden and open the next one. A sweep does not give placements back.

Pace changes how fast the fading looks. It does not change the rules."

const HIDDEN_RULE_WORDS: PackedStringArray = [
	"at its peak", "at the peak", "peak", "at its best", "before it decays", "decays",
	"let go", "letting go", "don't wait", "do not wait", "sweep early", "cling", "clinging",
	"hold on", "too late", "wait", "waiting", "attachment", "release",
]

## First-run overlay: short, controls only, sized to fit at 100% text on a 320 px phone.
const OVERLAY_PARAGRAPHS: Array = [
	"Tap an empty square to place the selected tile. Every tile ages each turn: new, aging, then dust.",
	"Tap Sweep twice to bank points. Reach the target before placements run out.",
]

const HINT_QUESTION: String = "What did the garden look like just before the dust spread?"
const HINT_PLAIN: String = "Try sweeping while the garden is still at its best. A sweep after the tiles have aged banks much less."

const START_TEXT: String = "Choose a tile, then tap an empty square."
const LOCKED_TEXT: String = "The garden is locked. Sweep it to begin again."
const SWEEP_ARM_TEXT: String = "Sweep clears every tile and all dust. Tap Sweep again to confirm, or choose a square to cancel."
const SAVE_FAILED_TEXT: String = "Could not save on this device. Play continues, but progress may not be kept."
const ALL_PASSED_TEXT: String = "Every garden is passed. You can replay any garden from the Gardens page."
const RESTART_TEXT: String = "Garden started again. Points already banked are kept; this attempt's points are not."
const PLACED_TEXT: String = "Placed. Every tile has aged one turn."
const PACE_TEXT: String = "Pace"
const UNDO_TEXT: String = "Placement taken back."
const UNDO_LABEL: String = "Undo"
const RESTART_ARM_TEXT: String ="Tap Restart again to start this garden over. This attempt's points are lost; points already banked are kept."
