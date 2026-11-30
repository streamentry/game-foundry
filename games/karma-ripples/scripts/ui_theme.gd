extends RefCounted
## One Theme built in code from palette.gd (no control uses Godot's default theme).
## Text size is a theme setting: apply_scale() rescales every label and button at once.

const Palette = preload("res://scripts/palette.gd")

const BODY_SIZE: int = 22
const TITLE_SIZE: int = 32
const SMALL_SIZE: int = 18
## Chunky friendly shape: 14 px corners, 3 px ink borders on buttons, soft shadows.
const CORNER: int = 14
const PILL: int = 6
const BUTTON_BORDER: int = 3
const FOCUS_WIDTH: int = 3
const SHADOW_SIZE: int = 4
const SHADOW_OFFSET: Vector2 = Vector2(0, 3)
const FONT_REGULAR: String = "res://fonts/AtkinsonHyperlegible-Regular.ttf"
const FONT_BOLD: String = "res://fonts/AtkinsonHyperlegible-Bold.ttf"

static var _body: Font
static var _bold: Font


## Atkinson Hyperlegible Regular, shared by the theme and by custom-drawn text.
static func body_font() -> Font:
	if _body == null:
		_body = load(FONT_REGULAR)
	return _body


## Atkinson Hyperlegible Bold, for titles and button labels.
static func bold_font() -> Font:
	if _bold == null:
		_bold = load(FONT_BOLD)
	return _bold


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = body_font()
	theme.default_font_size = BODY_SIZE
	theme.set_font("font", "Title", bold_font())
	theme.set_color("font_color", "Label", Palette.INK)
	theme.set_type_variation("Title", "Label")
	theme.set_type_variation("Small", "Label")
	theme.set_color("font_color", "Title", Palette.INK)
	theme.set_color("font_color", "Small", Palette.INK)
	_buttons(theme, "Button")
	_buttons(theme, "OptionButton")
	theme.set_color("font_color", "PopupMenu", Palette.INK)
	theme.set_stylebox("panel", "PopupMenu", _box(Palette.PANEL, Palette.LINE, 1))
	theme.set_color("font_hover_color", "PopupMenu", Palette.INK)
	theme.set_color("font_color", "PopupMenu", Palette.INK)
	theme.set_stylebox("panel", "PanelContainer", _box(Palette.PANEL, Palette.LINE, 2))
	theme.set_stylebox("panel", "Overlay", _box(Palette.PANEL, Palette.LINE, 2))
	_slider(theme)
	_scrollbar(theme)
	apply_scale(theme, 1.0)
	return theme


## Rescales body, title and small text. 1.0, 1.25 or 1.5.
static func apply_scale(theme: Theme, scale: float) -> void:
	theme.default_font_size = roundi(BODY_SIZE * scale)
	theme.set_font_size("font_size", "Title", roundi(TITLE_SIZE * scale))
	theme.set_font_size("font_size", "Small", roundi(SMALL_SIZE * scale))


static func _buttons(theme: Theme, kind: String) -> void:
	theme.set_font("font", kind, bold_font())
	theme.set_color("font_color", kind, Palette.INK)
	theme.set_color("font_hover_color", kind, Palette.INK)
	theme.set_color("font_pressed_color", kind, Palette.INK)
	theme.set_color("font_focus_color", kind, Palette.INK)
	theme.set_color("font_disabled_color", kind, Palette.DISABLED_INK)
	theme.set_stylebox("normal", kind, _box(Palette.FACE, Palette.INK, BUTTON_BORDER))
	theme.set_stylebox("hover", kind, _box(Palette.HOVER, Palette.INK, BUTTON_BORDER))
	theme.set_stylebox("pressed", kind, _box(Palette.PRESSED, Palette.INK, BUTTON_BORDER, 1, 1))
	theme.set_stylebox("disabled", kind, _box(Palette.DISABLED_FACE, Palette.GRABBER, BUTTON_BORDER, 0))
	theme.set_stylebox("focus", kind, _focus_box())
	theme.set_constant("h_separation", kind, 8)


static func _slider(theme: Theme) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Palette.TRACK
	track.set_corner_radius_all(PILL)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	theme.set_stylebox("slider", "HSlider", track)
	var filled := StyleBoxFlat.new()
	filled.bg_color = Palette.GRABBER
	filled.set_corner_radius_all(PILL)
	theme.set_stylebox("grabber_area", "HSlider", filled)
	theme.set_stylebox("grabber_area_highlight", "HSlider", filled)
	theme.set_icon("grabber", "HSlider", _dot(Palette.INK, 22))
	theme.set_icon("grabber_highlight", "HSlider", _dot(Palette.INK, 24))
	theme.set_icon("grabber_disabled", "HSlider", _dot(Palette.GRABBER, 22))


static func _scrollbar(theme: Theme) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Palette.TRACK
	track.set_corner_radius_all(PILL)
	track.content_margin_left = 3
	track.content_margin_right = 3
	theme.set_stylebox("scroll", "VScrollBar", track)
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Palette.GRABBER
	grabber.set_corner_radius_all(PILL)
	grabber.content_margin_left = 3
	grabber.content_margin_right = 3
	theme.set_stylebox("grabber", "VScrollBar", grabber)
	theme.set_stylebox("grabber_highlight", "VScrollBar", grabber)
	theme.set_stylebox("grabber_pressed", "VScrollBar", grabber)
	theme.set_constant("width", "VScrollBar", 10)


## A panel or button face. shadow_size 0 means flat (used for disabled buttons);
## a pressed face uses a smaller shadow so it reads as sunk.
static func _box(fill: Color, border: Color, width: int, shadow: int = SHADOW_SIZE, lift: int = 3) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(CORNER)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	box.shadow_color = Palette.SHADOW
	box.shadow_size = shadow
	box.shadow_offset = Vector2(0, lift)
	return box


static func _focus_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = Palette.INK
	box.set_border_width_all(FOCUS_WIDTH)
	box.set_corner_radius_all(CORNER + 2)
	return box


static func _dot(color: Color, diameter: int) -> ImageTexture:
	var image := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var centre: float = diameter * 0.5
	for x in range(diameter):
		for y in range(diameter):
			if Vector2(x + 0.5 - centre, y + 0.5 - centre).length() <= centre:
				image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)
