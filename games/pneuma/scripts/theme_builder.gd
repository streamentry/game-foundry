extends RefCounted
## Builds the one Pneuma Theme from palette.gd. No control falls back to
## Godot's default theme. Font sizes are base values scaled by apply_scale().
## Typeface: Nunito (fonts/, SIL OFL 1.1). Titles and buttons use weight 700.

const Palette = preload("res://scripts/palette.gd")

const BODY_PATH: String = "res://fonts/body.tres"   ## Nunito at weight 400 (the raw .ttf defaults to 200)
const BOLD_WEIGHT: int = 700
const BASE_BODY: int = 22
const BASE_SMALL: int = 18
const BASE_TITLE: int = 32
const BASE_BUTTON: int = 22
const BORDER: int = 2
const FOCUS_BORDER: int = 4
const PANEL_RADIUS: int = 24
const CAPSULE_RADIUS: int = 999   ## clamped by the renderer to half the height: a full capsule
const PANEL_MARGIN: int = 12

static var _body_font: Font = null
static var _bold_font: Font = null


## The game's regular face. Used by the Theme and by any custom _draw code.
static func body_font() -> Font:
	if _body_font == null:
		_body_font = load(BODY_PATH) as Font
	return _body_font


## The same face at weight 700, for titles and button labels.
static func bold_font() -> Font:
	if _bold_font == null:
		var variation := FontVariation.new()
		variation.base_font = body_font()
		variation.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): BOLD_WEIGHT}
		_bold_font = variation
	return _bold_font


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = body_font()
	theme.set_font("font", "TitleLabel", bold_font())
	theme.set_font("font", "Button", bold_font())
	theme.set_color("font_color", "Label", Palette.INK)
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_type_variation("SmallLabel", "Label")
	theme.set_color("font_color", "Button", Palette.INK)
	theme.set_color("font_hover_color", "Button", Palette.INK)
	theme.set_color("font_pressed_color", "Button", Palette.PANEL)
	theme.set_color("font_focus_color", "Button", Palette.INK)
	theme.set_color("font_disabled_color", "Button", Palette.DISABLED)
	theme.set_stylebox("normal", "Button", _button(Palette.PANEL, Palette.TEAL, BORDER))
	theme.set_stylebox("hover", "Button", _button(Palette.TEAL_HOVER, Palette.TEAL, BORDER))
	theme.set_stylebox("pressed", "Button", _button(Palette.TEAL_DEEP, Palette.TEAL_DEEP, BORDER))
	theme.set_stylebox("disabled", "Button", _button(Palette.DISABLED_FACE, Palette.TEAL_SOFT, BORDER))
	theme.set_stylebox("focus", "Button", _button(Palette.PANEL, Palette.FOCUS, FOCUS_BORDER))
	theme.set_stylebox("panel", "PanelContainer", _panel())
	_scrollbar(theme, "VScrollBar")
	_scrollbar(theme, "HScrollBar")
	apply_scale(theme, 1.0)
	return theme


## Rescales every font size the game uses. scale is 1.0, 1.25 or 1.5.
static func apply_scale(theme: Theme, scale: float) -> void:
	theme.set_font_size("font_size", "Label", roundi(BASE_BODY * scale))
	theme.set_font_size("font_size", "TitleLabel", roundi(BASE_TITLE * scale))
	theme.set_font_size("font_size", "SmallLabel", roundi(BASE_SMALL * scale))
	theme.set_font_size("font_size", "Button", roundi(BASE_BUTTON * scale))


## Board frame for kite_board.gd: pale panel, soft teal edge; thicker and
## deeper while the hold is on.
static func board_box(holding: bool) -> StyleBoxFlat:
	var edge: Color = Palette.TEAL_DEEP if holding else Palette.TEAL_SOFT
	return _box(Palette.PANEL, edge, FOCUS_BORDER if holding else BORDER, PANEL_RADIUS)


## Thin track in a low-contrast tint of the palette, with a visible teal capsule grabber.
static func _scrollbar(theme: Theme, kind: String) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(Palette.TEAL_SOFT, 0.35)
	track.set_corner_radius_all(CAPSULE_RADIUS)
	theme.set_stylebox("scroll", kind, track)
	theme.set_stylebox("scroll_focus", kind, track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grip := StyleBoxFlat.new()
		grip.bg_color = Palette.TEAL_DEEP if state == "grabber_pressed" else Palette.TEAL
		grip.set_corner_radius_all(CAPSULE_RADIUS)
		theme.set_stylebox(state, kind, grip)


static func _button(fill: Color, edge: Color, border: int) -> StyleBoxFlat:
	var box := _box(fill, edge, border, CAPSULE_RADIUS)
	box.set_content_margin_all(PANEL_MARGIN)
	return box


static func _panel() -> StyleBoxFlat:
	var box := _box(Palette.PANEL, Palette.TEAL_SOFT, BORDER, PANEL_RADIUS)
	box.set_content_margin_all(PANEL_MARGIN)
	return box


## Flat fill, one border, no shadow.
static func _box(fill: Color, edge: Color, border: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(border)
	box.set_corner_radius_all(radius)
	box.shadow_size = 0
	return box
