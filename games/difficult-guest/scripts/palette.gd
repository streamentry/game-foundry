extends RefCounted
## Colour tokens from DESIGN.md, plus every text/background pair the game draws.
## test_contrast.gd requires each pair to reach 4.5:1.

const PAPER: Color = Color("#F6F0E4")
const INK: Color = Color("#22203A")
const CARD: Color = Color("#FFFCF5")
const CARD_HOVER: Color = Color("#EFE6D3")
const CARD_PRESSED: Color = Color("#E3D6BD")
const CARD_DISABLED: Color = Color("#E9E2D4")
const INK_MUTED: Color = Color("#5B5770")
const HINT_FILL: Color = Color("#F3DDBF")
const PANEL: Color = Color("#FFFCF5")
const FOCUS: Color = Color("#A4561A")
const TRACK: Color = Color("#E6DCCB")
const GRABBER: Color = Color("#8E879F")
const COUNTER: Color = Color("#C9B79B")
const CELL_EMPTY: Color = Color("#D8CCB6")
const CELL_FILL: Color = Color("#2E6F6A")
const CELL_STORM: Color = Color("#A4561A")
const GUEST: Color = Color("#4B4870")
const LANTERN: Color = Color("#E0A24A")
const CUP: Color = Color("#FFFFFF")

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
