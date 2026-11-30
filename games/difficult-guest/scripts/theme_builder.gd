extends RefCounted
## Builds the one Theme the whole game uses, from palette.gd, at a given text scale.
## No control uses Godot's default theme: every font size and button state is set here.
## Typeface: Source Serif 4 (OFL 1.1). Body text is regular weight; titles and buttons are bold (wght 700).

const Palette = preload("res://scripts/palette.gd")

const FONT_PATH: String = "res://fonts/SourceSerif4-Variable.ttf"
const WEIGHT_BOLD: int = 700

const SIZE_BODY: int = 22
const SIZE_MENU: int = 20
const SIZE_SMALL: int = 18
const SIZE_REPLY: int = 18
const SIZE_TITLE: int = 26
const BORDER: int = 1
const FOCUS_RING: int = 3
const CORNER: int = 8
const SHADOW_SIZE: int = 6

static var _regular: Font
static var _bold: Font


static func body_font() -> Font:
	if _regular == null:
		_regular = load(FONT_PATH) as Font
	return _regular


static func bold_font() -> Font:
	if _bold == null:
		var variation := FontVariation.new()
		variation.base_font = body_font()
		variation.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): WEIGHT_BOLD}
		_bold = variation
	return _bold


static func build(scale: float) -> Theme:
	var theme := Theme.new()
	theme.default_font = body_font()
	theme.set_color("font_color", "Label", Palette.INK)
	theme.set_font_size("font_size", "Label", _px(SIZE_MENU, scale))
	for variation in ["Body", "Menu", "Small", "Reply", "Title"]:
		theme.set_type_variation(variation + "Label", "Label")
		theme.set_color("font_color", variation + "Label", Palette.INK)
	theme.set_font_size("font_size", "BodyLabel", _px(SIZE_BODY, scale))
	theme.set_font_size("font_size", "MenuLabel", _px(SIZE_MENU, scale))
	theme.set_font_size("font_size", "SmallLabel", _px(SIZE_SMALL, scale))
	theme.set_font_size("font_size", "ReplyLabel", _px(SIZE_REPLY, scale))
	theme.set_font_size("font_size", "TitleLabel", _px(SIZE_TITLE, scale))
	theme.set_font("font", "TitleLabel", bold_font())
	_button(theme)
	_scrollbars(theme)
	return theme


static func _px(base: int, scale: float) -> int:
	return roundi(float(base) * scale)


static func _button(theme: Theme) -> void:
	theme.set_font("font", "Button", bold_font())
	theme.set_font_size("font_size", "Button", _px(SIZE_REPLY, 1.0))
	theme.set_color("font_color", "Button", Palette.INK)
	theme.set_color("font_hover_color", "Button", Palette.INK)
	theme.set_color("font_pressed_color", "Button", Palette.INK)
	theme.set_color("font_focus_color", "Button", Palette.INK)
	theme.set_color("font_disabled_color", "Button", Palette.INK_MUTED)
	theme.set_stylebox("normal", "Button", _box(Palette.CARD, Palette.INK, false))
	theme.set_stylebox("hover", "Button", _box(Palette.CARD_HOVER, Palette.INK, false))
	theme.set_stylebox("pressed", "Button", _box(Palette.CARD_PRESSED, Palette.INK, false))
	theme.set_stylebox("disabled", "Button", _box(Palette.CARD_DISABLED, Palette.INK_MUTED, false))
	theme.set_stylebox("focus", "Button", _box(Palette.CARD, Palette.FOCUS, true))


static func _box(fill: Color, edge: Color, focus_ring: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_border_width_all(FOCUS_RING if focus_ring else BORDER)
	box.border_color = edge
	box.set_corner_radius_all(CORNER)
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	if focus_ring:
		box.draw_center = false
	else:
		box.shadow_color = Palette.SHADOW
		box.shadow_size = SHADOW_SIZE
		box.shadow_offset = Vector2(0.0, 3.0)
	return box


static func _scrollbars(theme: Theme) -> void:
	for bar in ["VScrollBar", "HScrollBar"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Palette.TRACK
		track.set_corner_radius_all(4)
		track.content_margin_left = 2.0
		track.content_margin_right = 2.0
		var grab := StyleBoxFlat.new()
		grab.bg_color = Palette.GRABBER
		grab.set_corner_radius_all(4)
		theme.set_stylebox("scroll", bar, track)
		theme.set_stylebox("grabber", bar, grab)
		theme.set_stylebox("grabber_highlight", bar, grab)
		theme.set_stylebox("grabber_pressed", bar, grab)
