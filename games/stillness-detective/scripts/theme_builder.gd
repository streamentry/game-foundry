extends RefCounted
## Builds the one Theme for Stillness Detective from palette.gd at a text scale.
## Controls take their colours and font sizes from here; none keeps Godot's
## default theme. Type variations: TitleLabel, HeaderLabel, SmallLabel, HintLabel.

const Palette = preload("res://scripts/palette.gd")

const BASE_BODY: int = 22
const BASE_TITLE: int = 28
const BASE_SMALL: int = 18
const BASE_HEADER: int = 26
const SERIF: PackedStringArray = ["Iowan Old Style", "Palatino", "Georgia", "Times New Roman", "serif"]


static func build(scale: float) -> Theme:
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = SERIF
	theme.default_font = font
	theme.default_font_size = roundi(BASE_BODY * scale)

	theme.set_type_variation("TitleLabel", "Label")
	theme.set_font_size("font_size", "TitleLabel", roundi(BASE_TITLE * scale))
	theme.set_type_variation("HeaderLabel", "Label")
	theme.set_font_size("font_size", "HeaderLabel", roundi(BASE_HEADER * scale))
	theme.set_type_variation("SmallLabel", "Label")
	theme.set_font_size("font_size", "SmallLabel", roundi(BASE_SMALL * scale))
	theme.set_type_variation("HintLabel", "Label")
	theme.set_color("font_color", "HintLabel", Palette.ACCENT)

	theme.set_color("font_color", "Label", Palette.INK)
	theme.set_stylebox("panel", "PanelContainer", _box(Palette.PANEL, Palette.BORDER, 14, 12))
	theme.set_stylebox("normal", "Button", _box(Palette.BUTTON, Palette.BORDER, 10, 10))
	theme.set_stylebox("hover", "Button", _box(Palette.BUTTON_HOVER, Palette.BORDER, 10, 10))
	theme.set_stylebox("pressed", "Button", _box(Palette.BUTTON_PRESSED, Palette.BORDER, 10, 10))
	theme.set_stylebox("disabled", "Button", _box(Palette.BUTTON_DISABLED, Palette.BORDER, 10, 10))
	theme.set_stylebox("focus", "Button", _outline())
	theme.set_color("font_color", "Button", Palette.INK)
	theme.set_color("font_hover_color", "Button", Palette.INK)
	theme.set_color("font_pressed_color", "Button", Palette.INK)
	theme.set_color("font_focus_color", "Button", Palette.INK)
	theme.set_color("font_disabled_color", "Button", Palette.DISABLED_TEXT)
	theme.set_stylebox("background", "ProgressBar", _box(Palette.TRACK, Palette.TRACK, 6, 0))
	theme.set_stylebox("fill", "ProgressBar", _box(Palette.ACCENT, Palette.ACCENT, 6, 0))

	theme.set_stylebox("scroll", "VScrollBar", _track())
	theme.set_stylebox("grabber", "VScrollBar", _grab(Palette.GRABBER))
	theme.set_stylebox("grabber_highlight", "VScrollBar", _grab(Palette.GRABBER))
	theme.set_stylebox("grabber_pressed", "VScrollBar", _grab(Palette.INK))
	return theme


static func _box(fill: Color, border: Color, radius: int, pad: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(pad)
	return box


static func _outline() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = Palette.ACCENT
	box.set_border_width_all(3)
	box.set_corner_radius_all(10)
	return box


static func _track() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.TRACK
	box.set_corner_radius_all(4)
	box.content_margin_left = 3.0
	box.content_margin_right = 3.0
	return box


static func _grab(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(4)
	return box
