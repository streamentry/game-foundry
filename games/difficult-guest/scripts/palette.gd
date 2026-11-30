extends RefCounted
## Colour tokens from DESIGN.md, plus every text/background pair the game draws.
## test_contrast.gd requires each pair to reach 4.5:1.

const PAPER: Color = Color("#F5E8E6")
const INK: Color = Color("#2A1F3A")
const CARD: Color = Color("#FDF7F6")
const CARD_HOVER: Color = Color("#F3E2DF")
const CARD_PRESSED: Color = Color("#E9D2CE")
const CARD_DISABLED: Color = Color("#E6D9D8")
const INK_MUTED: Color = Color("#5E4E6E")
const HINT_FILL: Color = Color("#F1D9D2")
const PANEL: Color = Color("#FDF7F6")
const FOCUS: Color = Color("#A4561A")
const SHADOW: Color = Color(0.165, 0.122, 0.227, 0.18)
const TRACK: Color = Color("#E5CDC9")
const GRABBER: Color = Color("#9C8AA8")
const COUNTER: Color = Color("#CDB4B1")
const CELL_EMPTY: Color = Color("#DCC3C0")
const CELL_FILL: Color = Color("#5B4278")
const CELL_STORM: Color = Color("#A4561A")
const GUEST: Color = Color("#6A5680")
const LANTERN: Color = Color("#E0A24A")
const CUP: Color = Color("#FFF8F4")

const TEXT_PAIRS: Array = [
	[INK, PAPER, "title and status line on paper"],
	[INK, PAPER, "conversation text on paper"],
	[INK, CARD, "reply and action buttons, normal"],
	[INK, CARD_HOVER, "reply and action buttons, hover"],
	[INK, CARD_PRESSED, "reply and action buttons, pressed"],
	[INK_MUTED, CARD_DISABLED, "buttons, disabled"],
	[INK, HINT_FILL, "hint line"],
	[INK, PANEL, "first-run and menu panels"],
]
