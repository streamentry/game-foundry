extends RefCounted
## Colours for Stillness Detective (dusk lavender-grey identity plus control states).
## TEXT_PAIRS lists every text colour with the background it is drawn on; the
## contrast audit (tests/test_contrast.gd) requires 4.5:1 for each.

const PAPER: Color = Color("#E6E3EC")
const PANEL: Color = Color("#F2F0F6")
const INK: Color = Color("#2B2A33")
const ACCENT: Color = Color("#3D5A80")
const WALL: Color = Color("#CBC5DA")
const MARK: Color = Color("#4F7A5A")
const WAVE: Color = Color("#F2B873")
const NIGHT: Color = Color(0.05, 0.05, 0.07, 0.94)
const SCRIM: Color = Color(0.17, 0.16, 0.2, 0.45)
const BUTTON: Color = Color("#DCD6E6")
const BUTTON_HOVER: Color = Color("#CFC7DD")
const BUTTON_PRESSED: Color = Color("#BDB3CF")
const BUTTON_DISABLED: Color = Color("#ECEAF2")
const DISABLED_TEXT: Color = Color("#6B6573")
const BORDER: Color = Color("#8D85A3")
const TRACK: Color = Color("#D2CCDF")
const GRABBER: Color = Color("#7F7695")

## Wall colours for each case room (lavender-grey, one tint per room).
const WALL_BOATHOUSE: Color = Color("#C9C3D6")
const WALL_ATTIC: Color = Color("#BDB6CC")
const WALL_SLEEPER: Color = Color("#D3CCDD")
const WALL_BOOKBINDER: Color = Color("#CCC4D8")
const WALL_TEAHOUSE: Color = Color("#DAD4E4")

const TEXT_PAIRS: Array = [
	[INK, PAPER, "body text on the paper background"],
	[ACCENT, PAPER, "status and hint text on the paper background"],
	[INK, PANEL, "text in the menu and the how-to panel"],
	[ACCENT, PANEL, "hint text in the how-to panel"],
	[INK, BUTTON, "button label, normal state"],
	[INK, BUTTON_HOVER, "button label, hover state"],
	[INK, BUTTON_PRESSED, "button label, pressed state"],
	[INK, BUTTON, "button label, focus state (outline is ACCENT)"],
	[DISABLED_TEXT, BUTTON_DISABLED, "button label, disabled state"],
]
