extends RefCounted
## Builds the one Theme for Stillness Detective from palette.gd at a text scale.
## Controls take their colours, font sizes and case-file shapes from here; none
## keeps Godot's default theme. Type variations: TitleLabel, HeaderLabel,
## SmallLabel, HintLabel. Typeface: IBM Plex Serif (fonts/, SIL OFL 1.1).

const Palette = preload("res://scripts/palette.gd")

const BASE_BODY: int = 22
const BASE_TITLE: int = 28
const BASE_SMALL: int = 18
const BASE_HEADER: int = 26
const FONT_REGULAR: String = "res://fonts/IBMPlexSerif-Regular.ttf"
const FONT_BOLD: String = "res://fonts/IBMPlexSerif-Bold.ttf"
## Case-file shape language: small corner radius, 1 px ink rule, 4 px indigo top rule.
const RADIUS: int = 4
const RULE_WIDTH: int = 1
const TOP_RULE_WIDTH: int = 4

static var _body_font: Font
static var _bold_font: Font


static func body_font() -> Font:
	if _body_font == null:
		_body_font = _load_font(FONT_REGULAR)
	return _body_font


static func bold_font() -> Font:
	if _bold_font == null:
		_bold_font = _load_font(FONT_BOLD)
	return _bold_font


static func _load_font(path: String) -> Font:
	var font: Font = load(path) as Font
	if font == null:
		push_warning("Font missing: " + path + "; falling back to the engine default.")
		return ThemeDB.fallback_font
	return font


static func build(scale: float, high_contrast: bool = false) -> Theme:
	var c: Dictionary = Palette.colors(high_contrast)
	var border_width: int = 2 if high_contrast else RULE_WIDTH
	var theme := Theme.new()
	theme.default_font = body_font()
	theme.default_font_size = roundi(BASE_BODY * scale)

	theme.set_type_variation("TitleLabel", "Label")
	theme.set_font("font", "TitleLabel", bold_font())
	theme.set_font_size("font_size", "TitleLabel", roundi(BASE_TITLE * scale))
	theme.set_type_variation("HeaderLabel", "Label")
	theme.set_font("font", "HeaderLabel", bold_font())
	theme.set_font_size("font_size", "HeaderLabel", roundi(BASE_HEADER * scale))
	theme.set_type_variation("SmallLabel", "Label")
	theme.set_font_size("font_size", "SmallLabel", roundi(BASE_SMALL * scale))
	theme.set_type_variation("HintLabel", "Label")
	theme.set_color("font_color", "HintLabel", c["accent"])

	theme.set_color("font_color", "Label", c["ink"])
	theme.set_stylebox("panel", "PanelContainer", _card(c["panel"], c["ink"]))
	theme.set_font("font", "Button", bold_font())
	theme.set_stylebox("normal", "Button", _box(c["button"], c["border"], RADIUS, 10, border_width))
	theme.set_stylebox("hover", "Button", _box(c["button_hover"], c["border"], RADIUS, 10, border_width))
	theme.set_stylebox("pressed", "Button", _box(c["button_pressed"], c["border"], RADIUS, 10, border_width))
	theme.set_stylebox("disabled", "Button", _box(c["button_disabled"], c["border"], RADIUS, 10, border_width))
	theme.set_stylebox("focus", "Button", _outline(c["accent"]))
	theme.set_color("font_color", "Button", c["ink"])
	theme.set_color("font_hover_color", "Button", c["ink"])
	theme.set_color("font_pressed_color", "Button", c["ink"])
	theme.set_color("font_focus_color", "Button", c["ink"])
	theme.set_color("font_disabled_color", "Button", c["disabled_text"])
	theme.set_stylebox("background", "ProgressBar", _box(c["track"], c["track"], RADIUS, 0))
	theme.set_stylebox("fill", "ProgressBar", _box(c["accent"], c["accent"], RADIUS, 0))

	theme.set_stylebox("scroll", "VScrollBar", _track(c["track"]))
	theme.set_stylebox("grabber", "VScrollBar", _grab(c["grabber"]))
	theme.set_stylebox("grabber_highlight", "VScrollBar", _grab(c["grabber"]))
	theme.set_stylebox("grabber_pressed", "VScrollBar", _grab(c["ink"]))
	return theme


static func _box(fill: Color, border: Color, radius: int, pad: int, width: int = RULE_WIDTH) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(pad)
	return box


## File-card panel: ink rule on the sides and bottom, thicker top rule, no shadow.
## StyleBoxFlat takes one border colour, so the top rule uses the ink colour as well.
static func _card(fill: Color, ink: Color) -> StyleBoxFlat:
	var box := _box(fill, ink, RADIUS, 12)
	box.border_width_top = TOP_RULE_WIDTH
	box.shadow_size = 0
	return box


static func _outline(accent: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = accent
	box.set_border_width_all(3)
	box.set_corner_radius_all(RADIUS)
	return box


static func _track(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(RADIUS)
	box.content_margin_left = 3.0
	box.content_margin_right = 3.0
	return box


static func _grab(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(RADIUS)
	return box
