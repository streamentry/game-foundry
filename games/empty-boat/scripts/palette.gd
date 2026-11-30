extends RefCounted
## Every colour, font and shape value the game uses, from DESIGN.md. One Theme is built here and
## set on the root Control, so no control falls back to Godot's default theme. The body face is
## Fraunces (OFL, fonts/OFL.txt); headings and button labels use its bold weight.

const BODY_FONT_PATH: String = "res://fonts/body.tres"
const BOLD_FONT_PATH: String = "res://fonts/bold.tres"

const INK: Color = Color("#0d1421")
const RIPPLE: Color = Color("#2a3857")
const BANK: Color = Color("#d9cfb8")
const PAPER: Color = Color("#f2ead8")
const LANTERN: Color = Color("#f2b35b")
const OUTLINE: Color = Color("#080c14")
const OTHER_BOAT: Color = Color("#7d7b74")
const DISABLED_TEXT: Color = Color("#a39e8f")
const MUTED: Color = Color("#b9b19e")
const WARN: Color = Color("#e0604e")
const CALM: Color = Color("#17213a")
const TRACK: Color = Color("#151d2e")
const GRABBER: Color = Color("#4a5876")
const PANEL: Color = Color("#151e32")
const PANEL_EDGE: Color = Color("#34456b")

## Shape language: soft 14 px corners on every panel, chip, band and button.
const RADIUS: int = 14
const FOCUS_WIDTH: int = 2
const SHADOW_SIZE: int = 10
const SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.4)

## Every text colour on every background it appears on. Normal text needs 4.5:1.
const TEXT_PAIRS: Array = [
	[PAPER, INK, "body text on the ink background"],
	[PAPER, RIPPLE, "button text, normal state"],
	[PAPER, RIPPLE, "button text, focus state"],
	[INK, LANTERN, "button text, hover state"],
	[INK, PAPER, "button text, pressed state"],
	[DISABLED_TEXT, INK, "button text, disabled state"],
	[MUTED, INK, "secondary label on the ink background"],
	[WARN, INK, "warning label on the ink background"],
	[PAPER, CALM, "calm water label on the board"],
	[PAPER, RIPPLE, "river mouth label on the bank"],
	[PAPER, PANEL, "dialog text on the panel"],
	[MUTED, PANEL, "secondary label on the panel"],
]

static var _body: Font
static var _bold: Font


## Regular weight (wght 400, opsz 14) of Fraunces, cached. Theme default and custom _draw text.
## Built as fonts/body.tres: the raw variable TTF defaults to Black with WONK on, so it is never used directly.
static func body_font() -> Font:
	if _body == null:
		_body = load(BODY_FONT_PATH) as Font
	return _body


## Bold weight (wght 700, opsz 24) of Fraunces, cached. Headings and button labels.
static func bold_font() -> Font:
	if _bold == null:
		_bold = load(BOLD_FONT_PATH) as Font
	return _bold


static func make_theme() -> Theme:
	var made := Theme.new()
	made.default_font = body_font()
	made.set_type_variation("Heading", "Label")
	made.set_font("font", "Heading", bold_font())
	made.set_font("font", "Button", bold_font())
	made.set_stylebox("normal", "Button", _box(RIPPLE, BANK, 2))
	made.set_stylebox("hover", "Button", _box(LANTERN, LANTERN, 2))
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
	made.set_stylebox("fill", "ProgressBar", _box(LANTERN, LANTERN, 0))
	made.set_stylebox("panel", "PanelContainer", _panel_box())
	made.set_stylebox("scroll", "VScrollBar", _box(TRACK, TRACK, 0))
	made.set_stylebox("grabber", "VScrollBar", _box(GRABBER, GRABBER, 0))
	made.set_stylebox("grabber_highlight", "VScrollBar", _box(BANK, BANK, 0))
	made.set_stylebox("grabber_pressed", "VScrollBar", _box(PAPER, PAPER, 0))
	return made


## Translucent ink behind the text that sits over the board.
static func band_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK, 0.86)
	box.set_corner_radius_all(RADIUS)
	box.set_content_margin_all(4.0)
	return box


## The "left behind" chip: outlined, quiet, and not a control.
static func chip_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = INK
	box.border_color = MUTED
	box.set_border_width_all(1)
	box.set_corner_radius_all(RADIUS)
	box.set_content_margin_all(2.0)
	return box


static func _box(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(RADIUS)
	box.set_content_margin_all(8.0)
	return box


## Dialog panels: a faint lighter-navy edge and a soft shadow lifting them off the river.
static func _panel_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL
	box.border_color = PANEL_EDGE
	box.set_border_width_all(1)
	box.set_corner_radius_all(RADIUS)
	box.set_content_margin_all(8.0)
	box.shadow_color = SHADOW_COLOR
	box.shadow_size = SHADOW_SIZE
	box.shadow_offset = Vector2(0.0, 4.0)
	return box


static func _focus_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = LANTERN
	box.set_border_width_all(FOCUS_WIDTH)
	box.set_corner_radius_all(RADIUS)
	return box
