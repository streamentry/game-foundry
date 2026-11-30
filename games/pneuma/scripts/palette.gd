extends RefCounted
## Pneuma colours from DESIGN.md, plus every text/background pair the game
## draws. test_contrast.gd requires each pair to reach 4.5:1.

const PAPER: Color = Color("#f4efe3")
const INK: Color = Color("#1f2a2e")
const TEAL: Color = Color("#2f6f73")
const TEAL_HOVER: Color = Color("#2a6568")
const TEAL_DEEP: Color = Color("#24565a")
const KRAFT: Color = Color("#c9b98f")
const RUST: Color = Color("#a8432a")
const MIST: Color = Color("#d5e3e0")
const DISABLED: Color = Color("#5b6e70")

## [text colour, background colour, where it is used]
const TEXT_PAIRS: Array = [
	[INK, PAPER, "page text, labels, status and hints"],
	[PAPER, TEAL, "button text, normal state and focus"],
	[PAPER, TEAL_HOVER, "button text, hover state"],
	[PAPER, TEAL_DEEP, "button text, pressed state"],
	[PAPER, DISABLED, "button text, disabled state (locked courses)"],
]
