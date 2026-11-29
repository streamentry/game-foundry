extends RefCounted
## UI colours from DESIGN.md, plus every text colour on every background it appears on.
## tests/test_contrast.gd checks each pair against WCAG 4.5:1. Garden colour sets live in palettes.gd.

const PAPER: Color = Color("#F6F1E4")
const INK: Color = Color("#2B2620")
const BUTTON_FILL: Color = Color("#FFFDF7")
const BUTTON_HOVER: Color = Color("#F2EBDB")
const BUTTON_PRESSED: Color = Color("#E4D8BC")
const BUTTON_DISABLED: Color = Color("#E6E1D5")
const DISABLED_INK: Color = Color("#5C5448")
const FOCUS_RING: Color = Color("#8A6A1F")
const EDGE: Color = Color("#5E5547")

## [text colour, background colour, where it is used]. Every text colour the game draws.
const TEXT_PAIRS: Array = [
	[INK, PAPER, "labels, title and status on paper"],
	[INK, BUTTON_FILL, "button text, normal"],
	[INK, BUTTON_HOVER, "button text, hover"],
	[INK, BUTTON_PRESSED, "button text, pressed"],
	[INK, BUTTON_FILL, "button text, focus"],
	[DISABLED_INK, BUTTON_DISABLED, "button text, disabled"],
	[INK, Color("#E6DAC0"), "board captions on Sand plot"],
	[INK, Color("#D5DEC3"), "board captions on Moss plot"],
	[INK, Color("#F0D9C4"), "board captions on Koi plot"],
	[INK, Color("#D3D9E4"), "board captions on Moon plot"],
]
