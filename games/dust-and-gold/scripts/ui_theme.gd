extends RefCounted
## One Theme built in code from palette.gd. Text sizes scale with the chosen text size.
## Body text is 22 px at 100%, titles 34 px, small notes 18 px.

const Palette = preload("res://scripts/palette.gd")
const BODY_PX: int = 22
const SMALL_PX: int = 18
const TITLE_PX: int = 26
const RADIUS: int = 10


static func px(base: int, scale: float) -> int:
	return roundi(float(base) * scale)


static func make(scale: float) -> Theme:
	var theme := Theme.new()
	theme.default_font_size = px(BODY_PX, scale)
	theme.set_font_size("font_size", "Label", px(BODY_PX, scale))
	theme.set_color("font_color", "Label", Palette.INK)
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_font_size("font_size", "TitleLabel", px(TITLE_PX, scale))
	theme.set_type_variation("SmallLabel", "Label")
	theme.set_font_size("font_size", "SmallLabel", px(SMALL_PX, scale))
	theme.set_font_size("font_size", "Button", px(BODY_PX, scale))
	for colour_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(colour_name, "Button", Palette.INK)
	theme.set_color("font_disabled_color", "Button", Palette.DISABLED_INK)
	theme.set_stylebox("normal", "Button", _box(Palette.BUTTON_FILL, Palette.EDGE, 2))
	theme.set_stylebox("hover", "Button", _box(Palette.BUTTON_HOVER, Palette.EDGE, 2))
	theme.set_stylebox("pressed", "Button", _box(Palette.BUTTON_PRESSED, Palette.EDGE, 2))
	theme.set_stylebox("disabled", "Button", _box(Palette.BUTTON_DISABLED, Palette.EDGE, 1))
	theme.set_stylebox("focus", "Button", _box(Palette.BUTTON_FILL, Palette.FOCUS_RING, 4))
	theme.set_stylebox("hover_pressed", "Button", _box(Palette.BUTTON_PRESSED, Palette.EDGE, 2))
	for bar in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", bar, _rail(Palette.EDGE, 0.10, 4.0))
		theme.set_stylebox("grabber", bar, _rail(Palette.EDGE, 0.55, 6.0))
		theme.set_stylebox("grabber_highlight", bar, _rail(Palette.EDGE, 0.75, 6.0))
		theme.set_stylebox("grabber_pressed", bar, _rail(Palette.FOCUS_RING, 0.85, 6.0))
	return theme


## Thin scrollbar parts in the palette: a low-contrast track and a visible grabber.
static func _rail(colour: Color, alpha: float, margin: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(colour, alpha)
	box.set_corner_radius_all(3)
	box.content_margin_left = margin
	box.content_margin_right = margin
	return box


## The first-run overlay's panel: opaque paper with an ink edge, so nothing shows through it.
static func panel_box() -> StyleBoxFlat:
	var box := _box(Palette.PAPER, Palette.INK, 2)
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 12.0
	box.content_margin_bottom = 12.0
	return box


## The border a selected tile wears: thicker ink edge on the pressed fill, not colour alone.
static func selected_box() -> StyleBoxFlat:
	var box := _box(Palette.BUTTON_PRESSED, Palette.INK, 4)
	return box


static func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(RADIUS)
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 10.0
	box.content_margin_bottom = 10.0
	return box
