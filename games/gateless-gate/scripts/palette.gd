extends RefCounted
## Colour tokens for The Gateless Gate, and the Theme built from them.
## TEXT_PAIRS lists every text colour with the background it is drawn on; the
## contrast test requires each pair to reach 4.5:1.

const PAPER: Color = Color("#F6F1E7")
const INK: Color = Color("#26302E")
const MUTED: Color = Color("#4D5752")
const FLOOR: Color = Color("#FFFDF8")
const LINE: Color = Color("#C9BFAE")
const WALL: Color = Color("#3E4A46")
const GATE_OPEN: Color = Color("#E9C46A")
const GATE_SHUT: Color = Color("#8E2F2F")
const FIGURE: Color = Color("#1F5C55")
const GUARD: Color = Color("#8A4B2A")
const STAFF: Color = Color("#6B4A2B")
const CHEST: Color = Color("#7A5A3A")
const PAD: Color = Color("#A7C4B9")
const RING_TRACK: Color = Color("#D8CDBB")
const RING_FILL: Color = Color("#1F5C55")
const BUTTON_PRESSED: Color = Color("#E4DACB")
const BUTTON_DISABLED: Color = Color("#E9E4DA")
const TEXT_DISABLED: Color = Color("#5B635F")
const FOCUS: Color = Color("#1F5C55")
const SCROLL_TRACK: Color = Color("#E6DDCD")
const SCROLL_GRABBER: Color = Color("#A89D8A")
const SCROLL_GRABBER_HOVER: Color = Color("#7F7565")
const DIM: Color = Color(0.149, 0.188, 0.18, 0.45)
const CARD_PAD: float = 16.0

const TEXT_PAIRS: Array = [
	[INK, PAPER, "title and room label on the paper background"],
	[MUTED, PAPER, "secondary text on the paper background"],
	[INK, FLOOR, "riddle, status and how-to text on the panel surface"],
	[MUTED, FLOOR, "secondary text on the panel surface"],
	[INK, FLOOR, "button label, normal state"],
	[INK, FLOOR, "button label, hover state"],
	[INK, FLOOR, "button label, focus state"],
	[INK, BUTTON_PRESSED, "button label, pressed state"],
	[TEXT_DISABLED, BUTTON_DISABLED, "button label, disabled state"],
	[INK, GATE_OPEN, "gate label drawn over the open-gate colour"],
]


static func build_theme(scale: float) -> Theme:
	var theme := Theme.new()
	theme.default_font_size = _px(22, scale)
	theme.set_font_size("font_size", "Label", _px(22, scale))
	theme.set_font_size("font_size", "Button", _px(22, scale))
	theme.set_color("font_color", "Label", INK)
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", INK)
	theme.set_color("font_focus_color", "Button", INK)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", TEXT_DISABLED)
	theme.set_stylebox("normal", "Button", _button_box(FLOOR, INK, 2))
	theme.set_stylebox("hover", "Button", _button_box(FLOOR, FOCUS, 3))
	theme.set_stylebox("pressed", "Button", _button_box(BUTTON_PRESSED, INK, 2))
	theme.set_stylebox("focus", "Button", _button_box(FLOOR, FOCUS, 4))
	theme.set_stylebox("disabled", "Button", _button_box(BUTTON_DISABLED, MUTED, 2))
	theme.set_stylebox("panel", "PanelContainer", _box(FLOOR, INK, 2))
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_font_size("font_size", "TitleLabel", _px(24, scale))
	theme.set_color("font_color", "TitleLabel", INK)
	theme.set_stylebox("scroll", "VScrollBar", _box(SCROLL_TRACK, SCROLL_TRACK, 0, 4))
	theme.set_stylebox("grabber", "VScrollBar", _box(SCROLL_GRABBER, SCROLL_GRABBER, 0, 4))
	theme.set_stylebox("grabber_highlight", "VScrollBar", _box(SCROLL_GRABBER_HOVER, SCROLL_GRABBER_HOVER, 0, 4))
	theme.set_stylebox("grabber_pressed", "VScrollBar", _box(SCROLL_GRABBER_HOVER, SCROLL_GRABBER_HOVER, 0, 4))
	return theme


static func restyle_font(theme: Theme, scale: float) -> void:
	theme.set_font_size("font_size", "Label", _px(22, scale))
	theme.set_font_size("font_size", "Button", _px(22, scale))
	theme.set_font_size("font_size", "TitleLabel", _px(24, scale))
	theme.default_font_size = _px(22, scale)


static func _px(base: int, scale: float) -> int:
	return int(roundf(float(base) * scale))


static func body_px(scale: float) -> int:
	return _px(22, scale)


static func title_px(scale: float) -> int:
	return _px(24, scale)


## The card behind the How to play and Menu overlays: opaque, with 16 px of inner
## padding on every side so text never sits on the edge.
static func card_box() -> StyleBoxFlat:
	var box := _box(FLOOR, INK, 2, 10)
	box.set_content_margin(SIDE_LEFT, CARD_PAD)
	box.set_content_margin(SIDE_RIGHT, CARD_PAD)
	box.set_content_margin(SIDE_TOP, CARD_PAD)
	box.set_content_margin(SIDE_BOTTOM, CARD_PAD)
	return box


## Buttons get at least 12 px of horizontal padding so labels never touch the border.
static func _button_box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := _box(fill, border, width)
	box.set_content_margin(SIDE_LEFT, 12.0)
	box.set_content_margin(SIDE_RIGHT, 12.0)
	box.set_content_margin(SIDE_TOP, 6.0)
	box.set_content_margin(SIDE_BOTTOM, 6.0)
	return box


static func _box(fill: Color, border: Color, width: int, radius_px: int = 8) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius_px)
	box.set_content_margin_all(4)
	return box
