extends RefCounted
## Builds the one Pneuma Theme from palette.gd. No control falls back to
## Godot's default theme. Font sizes are base values scaled by apply_scale().

const Palette = preload("res://scripts/palette.gd")

const BASE_BODY: int = 22
const BASE_SMALL: int = 18
const BASE_TITLE: int = 32
const BASE_BUTTON: int = 22
const BORDER: int = 2
const FOCUS_BORDER: int = 4
const CORNER: int = 10
const SCROLL_RADIUS: int = 4


static func build() -> Theme:
	var theme := Theme.new()
	theme.set_color("font_color", "Label", Palette.INK)
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_type_variation("SmallLabel", "Label")
	theme.set_color("font_color", "Button", Palette.PAPER)
	theme.set_color("font_hover_color", "Button", Palette.PAPER)
	theme.set_color("font_pressed_color", "Button", Palette.PAPER)
	theme.set_color("font_focus_color", "Button", Palette.PAPER)
	theme.set_color("font_disabled_color", "Button", Palette.PAPER)
	theme.set_stylebox("normal", "Button", _box(Palette.TEAL, false))
	theme.set_stylebox("hover", "Button", _box(Palette.TEAL_HOVER, false))
	theme.set_stylebox("pressed", "Button", _box(Palette.TEAL_DEEP, false))
	theme.set_stylebox("disabled", "Button", _box(Palette.DISABLED, false))
	theme.set_stylebox("focus", "Button", _box(Palette.TEAL, true))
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


## Thin track in a low-contrast tint of the palette, with a visible teal grabber.
static func _scrollbar(theme: Theme, kind: String) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(Palette.MIST, 0.45)
	track.set_corner_radius_all(SCROLL_RADIUS)
	theme.set_stylebox("scroll", kind, track)
	theme.set_stylebox("scroll_focus", kind, track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grip := StyleBoxFlat.new()
		grip.bg_color = Palette.TEAL_DEEP if state == "grabber_pressed" else Palette.TEAL
		grip.set_corner_radius_all(SCROLL_RADIUS)
		theme.set_stylebox(state, kind, grip)


static func _box(fill: Color, focus: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(CORNER)
	box.set_content_margin_all(12)
	if focus:
		box.set_border_width_all(FOCUS_BORDER)
		box.border_color = Palette.KRAFT
	return box


static func _panel() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.PAPER
	box.set_border_width_all(BORDER)
	box.border_color = Palette.INK
	box.set_corner_radius_all(CORNER)
	box.set_content_margin_all(12)
	return box
