extends RefCounted
## One Theme built in code from palette.gd. Text sizes scale with the chosen text size.
## Body text is 22 px at 100%, titles 34 px, small notes 18 px.

const Palette = preload("res://scripts/palette.gd")
const BODY_PX: int = 22
const SMALL_PX: int = 18
const TITLE_PX: int = 26
## Lacquer-and-gold shape: crisp corners, 1 px hairlines, no shadows.
const RADIUS: int = 2
const HAIRLINE: int = 1
const FONT_PATH: String = "res://fonts/Literata-Variable.ttf"
const WEIGHT_BOLD: int = 700

static var _body_font: Font = null
static var _bold_font: Font = null


## The game's regular face (Literata, OFL). Cached; every custom draw uses this too.
static func body_font() -> Font:
	if _body_font == null:
		_body_font = load(FONT_PATH)
	return _body_font


## Literata at weight 700, for titles and button labels.
static func bold_font() -> Font:
	if _bold_font == null:
		var variation := FontVariation.new()
		variation.base_font = body_font()
		variation.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): WEIGHT_BOLD}
		_bold_font = variation
	return _bold_font


static func px(base: int, scale: float) -> int:
	return roundi(float(base) * scale)


## strong: full ink text on disabled buttons and a 2 px ink border on buttons (7:1 mode).
## Sizes and content margins are the same in both modes, so the layout does not move.
static func make(scale: float, strong: bool = false) -> Theme:
	var theme := Theme.new()
	var edge: Color = Palette.INK if strong else Palette.EDGE
	var edge_width: int = 2 if strong else HAIRLINE
	theme.default_font = body_font()
	theme.default_font_size = px(BODY_PX, scale)
	theme.set_font_size("font_size", "Label", px(BODY_PX, scale))
	theme.set_color("font_color", "Label", Palette.INK)
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_font("font", "TitleLabel", bold_font())
	theme.set_font_size("font_size", "TitleLabel", px(TITLE_PX, scale))
	theme.set_type_variation("SmallLabel", "Label")
	theme.set_font_size("font_size", "SmallLabel", px(SMALL_PX, scale))
	theme.set_font("font", "Button", bold_font())
	theme.set_font_size("font_size", "Button", px(BODY_PX, scale))
	for colour_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(colour_name, "Button", Palette.INK)
	theme.set_color("font_disabled_color", "Button", Palette.INK if strong else Palette.DISABLED_INK)
	theme.set_stylebox("normal", "Button", _box(Palette.BUTTON_FILL, edge, edge_width))
	theme.set_stylebox("hover", "Button", _box(Palette.BUTTON_HOVER, edge, edge_width))
	theme.set_stylebox("pressed", "Button", _box(Palette.BUTTON_PRESSED, edge, edge_width))
	theme.set_stylebox("disabled", "Button", _box(Palette.BUTTON_DISABLED, edge, edge_width))
	theme.set_stylebox("focus", "Button", _box(Palette.BUTTON_FILL, Palette.FOCUS_RING, 3))
	theme.set_stylebox("hover_pressed", "Button", _box(Palette.BUTTON_PRESSED, edge, edge_width))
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
	var box := _box(Palette.PAPER, Palette.INK, HAIRLINE)
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 12.0
	box.content_margin_bottom = 12.0
	return box


## The border a selected tile wears: thicker ink edge on the pressed fill, not colour alone.
static func selected_box() -> StyleBoxFlat:
	var box := _box(Palette.BUTTON_PRESSED, Palette.INK, 3)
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
