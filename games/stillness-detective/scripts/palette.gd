extends RefCounted
## Colours for Stillness Detective (the DESIGN.md palette, plus control states).
## TEXT_PAIRS lists every text colour with the background it is drawn on; the
## contrast audit (tests/test_contrast.gd) requires 4.5:1 for each.

const PAPER: Color = Color("#F4EEE3")
const PANEL: Color = Color("#FBF7EF")
const INK: Color = Color("#2B2A33")
const ACCENT: Color = Color("#3D5A80")
const WALL: Color = Color("#E8DCC6")
const MARK: Color = Color("#4F7A5A")
const WAVE: Color = Color("#F2B873")
const NIGHT: Color = Color(0.05, 0.05, 0.07, 0.94)
const SCRIM: Color = Color(0.17, 0.16, 0.2, 0.45)
const BUTTON: Color = Color("#EADFCB")
const BUTTON_HOVER: Color = Color("#DCCBAE")
const BUTTON_PRESSED: Color = Color("#CBB58F")
const BUTTON_DISABLED: Color = Color("#EFE9DE")
const DISABLED_TEXT: Color = Color("#6B6573")
const BORDER: Color = Color("#B9A98C")
const TRACK: Color = Color("#E4D8C2")
const GRABBER: Color = Color("#A08B6E")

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
