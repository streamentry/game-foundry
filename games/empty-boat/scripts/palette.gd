extends RefCounted
## Every colour the game uses, from DESIGN.md. One Theme is built here and set on the root
## Control, so no control falls back to Godot's default theme.

const INK: Color = Color("#111722")
const RIPPLE: Color = Color("#2b3446")
const BANK: Color = Color("#d9cfb8")
const PAPER: Color = Color("#f2ead8")
const OUTLINE: Color = Color("#0b0e14")
const OTHER_BOAT: Color = Color("#7d7b74")
const DISABLED_TEXT: Color = Color("#a39e8f")
const MUTED: Color = Color("#b9b19e")
const WARN: Color = Color("#e0604e")
const CALM: Color = Color("#18202e")
const TRACK: Color = Color("#161c2a")
const GRABBER: Color = Color("#4a5468")

## Every text colour on every background it appears on. Normal text needs 4.5:1.
const TEXT_PAIRS: Array = [
	[PAPER, INK, "body text on the ink background"],
	[PAPER, RIPPLE, "button text, normal state"],
	[PAPER, RIPPLE, "button text, focus state"],
	[INK, BANK, "button text, hover state"],
	[INK, PAPER, "button text, pressed state"],
	[DISABLED_TEXT, INK, "button text, disabled state"],
	[MUTED, INK, "secondary label on the ink background"],
	[WARN, INK, "warning label on the ink background"],
	[PAPER, CALM, "calm water label on the board"],
	[PAPER, RIPPLE, "river mouth label on the bank"],
]


static func make_theme() -> Theme:
	var made := Theme.new()
	made.set_stylebox("normal", "Button", _box(RIPPLE, BANK, 2))
	made.set_stylebox("hover", "Button", _box(BANK, BANK, 2))
	made.set_stylebox("pressed", "Button", _box(PAPER, PAPER, 2))
	made.set_stylebox("disabled", "Button", _box(INK, RIPPLE, 2))
	made.set_stylebox("focus", "Button", _focus_box())
	made.set_color("font_color", "Button", PAPER)
	made.set_color("font_hover_color", "Button", INK)
	made.set_color("font_pressed_color", "Button", INK)
	made.set_color("font_focus_color", "Button", PAPER)
	made.set_color("font_disabled_color", "Button", DISABLED_TEXT)
	made.set_color("font_color", "Label", PAPER)
	made.set_stylebox("background", "ProgressBar", _box(INK, RIPPLE, 1))
	made.set_stylebox("fill", "ProgressBar", _box(BANK, BANK, 0))
	made.set_stylebox("panel", "PanelContainer", _box(INK, BANK, 2))
	made.set_stylebox("scroll", "VScrollBar", _box(TRACK, TRACK, 0))
	made.set_stylebox("grabber", "VScrollBar", _box(GRABBER, GRABBER, 0))
	made.set_stylebox("grabber_highlight", "VScrollBar", _box(BANK, BANK, 0))
	made.set_stylebox("grabber_pressed", "VScrollBar", _box(PAPER, PAPER, 0))
	return made


## Translucent ink behind the text that sits over the board.
static func band_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK, 0.86)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(4.0)
	return box


## The "left behind" chip: outlined, quiet, and not a control.
static func chip_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = INK
	box.border_color = MUTED
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(2.0)
	return box


static func _box(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(8.0)
	return box


static func _focus_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = PAPER
	box.set_border_width_all(3)
	box.set_corner_radius_all(4)
	return box
