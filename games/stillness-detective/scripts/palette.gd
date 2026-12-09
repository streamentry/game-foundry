extends RefCounted
## Colours for Stillness Detective (dusk lavender-grey identity plus control states).
## TEXT_PAIRS lists every text colour with the background it is drawn on; the
## contrast audit (tests/test_contrast.gd) requires 4.5:1 for each. The high
## contrast set (suffix _HC) has its own pairs, TEXT_PAIRS_HC, held to 7:1.

const PAPER: Color = Color("#E6E3EC")
const PANEL: Color = Color("#F2F0F6")
const INK: Color = Color("#2B2A33")
const ACCENT: Color = Color("#3D5A80")
const WALL: Color = Color("#CBC5DA")
const MARK: Color = Color("#3A6145")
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

## High contrast set: white paper, near-black ink, deeper accent, firmer control edges.
const PAPER_HC: Color = Color("#FFFFFF")
const PANEL_HC: Color = Color("#FFFFFF")
const INK_HC: Color = Color("#0E0D12")
const ACCENT_HC: Color = Color("#1F3354")
const BUTTON_HC: Color = Color("#EEEAF5")
const BUTTON_HOVER_HC: Color = Color("#E2DCEE")
const BUTTON_PRESSED_HC: Color = Color("#D3CBE3")
const BUTTON_DISABLED_HC: Color = Color("#F4F2F8")
const DISABLED_TEXT_HC: Color = Color("#3E3946")
const BORDER_HC: Color = Color("#0E0D12")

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

const TEXT_PAIRS_HC: Array = [
	[INK_HC, PAPER_HC, "HC body text on the paper background"],
	[ACCENT_HC, PAPER_HC, "HC status and hint text on the paper background"],
	[INK_HC, PANEL_HC, "HC text in the menu and the how-to panel"],
	[ACCENT_HC, PANEL_HC, "HC hint text in the how-to panel"],
	[INK_HC, BUTTON_HC, "HC button label, normal state"],
	[INK_HC, BUTTON_HOVER_HC, "HC button label, hover state"],
	[INK_HC, BUTTON_PRESSED_HC, "HC button label, pressed state"],
	[INK_HC, BUTTON_HC, "HC button label, focus state (outline is ACCENT_HC)"],
	[DISABLED_TEXT_HC, BUTTON_DISABLED_HC, "HC button label, disabled state"],
]


## The colour tokens the theme and the room use, in the normal or high contrast set.
## Track and grabber are scrollbar tones with no high contrast variant.
static func colors(high_contrast: bool) -> Dictionary:
	if high_contrast:
		return {
			"paper": PAPER_HC,
			"panel": PANEL_HC,
			"ink": INK_HC,
			"accent": ACCENT_HC,
			"button": BUTTON_HC,
			"button_hover": BUTTON_HOVER_HC,
			"button_pressed": BUTTON_PRESSED_HC,
			"button_disabled": BUTTON_DISABLED_HC,
			"disabled_text": DISABLED_TEXT_HC,
			"border": BORDER_HC,
			"track": TRACK,
			"grabber": GRABBER,
		}
	return {
		"paper": PAPER,
		"panel": PANEL,
		"ink": INK,
		"accent": ACCENT,
		"button": BUTTON,
		"button_hover": BUTTON_HOVER,
		"button_pressed": BUTTON_PRESSED,
		"button_disabled": BUTTON_DISABLED,
		"disabled_text": DISABLED_TEXT,
		"border": BORDER,
		"track": TRACK,
		"grabber": GRABBER,
	}
