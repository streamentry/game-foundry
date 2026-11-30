extends RefCounted
## Colour tokens, typeface and shape language for The Gateless Gate, and the Theme built from them.
## Identity: pale sage ground, forest ink, Alegreya serif, square architectural shapes.
## TEXT_PAIRS lists every text colour with the background it is drawn on; the
## contrast test requires each pair to reach 4.5:1.

const FONT_PATH: String = "res://fonts/Alegreya-Variable.ttf"
const BOLD_WEIGHT: int = 700

const PAPER: Color = Color("#E1E8DC")
const INK: Color = Color("#1F2E2A")
const MUTED: Color = Color("#3D4F48")
const FLOOR: Color = Color("#F3F7F1")
const LINE: Color = Color("#6E8377")
const WALL: Color = Color("#2E3F39")
const GATE_OPEN: Color = Color("#E9C46A")
const GATE_SHUT: Color = Color("#8E2F2F")
const FIGURE: Color = Color("#1F5C55")
const GUARD: Color = Color("#8A4B2A")
const STAFF: Color = Color("#6B4A2B")
const CHEST: Color = Color("#7A5A3A")
const PAD: Color = Color("#9DB8A9")
const RING_TRACK: Color = Color("#B4C6B6")
const RING_FILL: Color = Color("#1F5C55")
const BUTTON_PRESSED: Color = Color("#D3DDD0")
const BUTTON_DISABLED: Color = Color("#DCE4D8")
const TEXT_DISABLED: Color = Color("#4E5F58")
const FOCUS: Color = Color("#1F5C55")
const SCROLL_TRACK: Color = Color("#D2DDD0")
const SCROLL_GRABBER: Color = Color("#8E9E93")
const SCROLL_GRABBER_HOVER: Color = Color("#6C7D73")
const DIM: Color = Color(0.122, 0.180, 0.165, 0.45)
const SHADOW: Color = Color(0.122, 0.180, 0.165, 0.25)
const CARD_PAD: float = 16.0
const RADIUS: int = 0
const SHADOW_OFFSET: Vector2 = Vector2(4.0, 4.0)
const SHADOW_SIZE: int = 1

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

static var _regular_font: Font
static var _bold_font: Font


## The game's serif face at regular weight, loaded once.
static func body_font() -> Font:
	if _regular_font == null:
		_regular_font = load(FONT_PATH)
	return _regular_font


## The same face at bold weight (wght 700), used for titles and button labels.
static func bold_font() -> Font:
	if _bold_font == null:
		var variation := FontVariation.new()
		variation.base_font = body_font()
		var tag: int = TextServerManager.get_primary_interface().name_to_tag("wght")
		variation.variation_opentype = {tag: BOLD_WEIGHT}
		_bold_font = variation
	return _bold_font


static func build_theme(scale: float) -> Theme:
	var theme := Theme.new()
	theme.default_font = body_font()
	theme.default_font_size = _px(22, scale)
	theme.set_font("font", "Button", bold_font())
	theme.set_font("font", "TitleLabel", bold_font())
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
	theme.set_stylebox("scroll", "VScrollBar", _box(SCROLL_TRACK, SCROLL_TRACK, 0, RADIUS))
	theme.set_stylebox("grabber", "VScrollBar", _box(SCROLL_GRABBER, SCROLL_GRABBER, 0, RADIUS))
	theme.set_stylebox("grabber_highlight", "VScrollBar", _box(SCROLL_GRABBER_HOVER, SCROLL_GRABBER_HOVER, 0, RADIUS))
	theme.set_stylebox("grabber_pressed", "VScrollBar", _box(SCROLL_GRABBER_HOVER, SCROLL_GRABBER_HOVER, 0, RADIUS))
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


## The card behind the How to play and Menu overlays: opaque, square, with a 4 px hard
## forest shadow (1 px blur, so it draws as a hard edge) offset to the bottom right and 16 px of inner padding on every side.
static func card_box() -> StyleBoxFlat:
	var box := _box(FLOOR, INK, 2, RADIUS)
	box.shadow_color = SHADOW
	box.shadow_size = SHADOW_SIZE
	box.shadow_offset = SHADOW_OFFSET
	box.set_content_margin(SIDE_LEFT, CARD_PAD)
	box.set_content_margin(SIDE_RIGHT, CARD_PAD)
	box.set_content_margin(SIDE_TOP, CARD_PAD)
	box.set_content_margin(SIDE_BOTTOM, CARD_PAD)
	return box


## Buttons get at least 12 px of horizontal padding so labels never touch the border.
static func _button_box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := _box(fill, border, width, RADIUS)
	box.set_content_margin(SIDE_LEFT, 12.0)
	box.set_content_margin(SIDE_RIGHT, 12.0)
	box.set_content_margin(SIDE_TOP, 6.0)
	box.set_content_margin(SIDE_BOTTOM, 6.0)
	return box


static func _box(fill: Color, border: Color, width: int, radius_px: int = RADIUS) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius_px)
	box.set_content_margin_all(4)
	return box
