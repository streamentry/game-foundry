extends RefCounted
## Shared control styling for Made by Hand. Palette and contrast are listed in DESIGN.md.
## text_scale is set from the Text size setting before the UI is built. Every
## font size goes through scaled(), so base sizes (16 px and up) grow together.

const PAPER: Color = Color("#F5F0E6")
const TRAY: Color = Color("#E9E1D0")
const CARD: Color = Color("#FFFDF7")
const INK: Color = Color("#23211D")
const INK_MUTED: Color = Color("#4F473D")
const ACCENT: Color = Color("#F2C14E")
const EDGE: Color = Color("#6B5E4F")
const FOCUS: Color = Color("#1F5FAD")
const ALERT: Color = Color("#9B2C2C")
const GOOD: Color = Color("#2F6B3B")
const BUTTON_PX: int = 17

static var text_scale: float = 1.0
## High contrast: muted text becomes ink, and control outlines turn 3 px ink.
static var high_contrast: bool = false
const CONTRAST_WIDTH: int = 3


## A base font size (canvas px at 100%) multiplied by the current text scale.
static func scaled(base_px: int) -> int:
	return roundi(float(base_px) * text_scale)


static func label(text: String, px: int, color: Color = INK) -> Label:
	var item: Label = Label.new()
	item.text = text
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", scaled(px))
	var ink: Color = INK if high_contrast and color == INK_MUTED else color
	item.add_theme_color_override("font_color", ink)
	return item


## WCAG 2.x contrast ratio between two colours, from 1.0 to 21.0.
static func contrast_ratio(a: Color, b: Color) -> float:
	var lighter: float = maxf(_luminance(a), _luminance(b))
	var darker: float = minf(_luminance(a), _luminance(b))
	return (lighter + 0.05) / (darker + 0.05)


## Relative luminance of an sRGB colour (WCAG 2.x linearisation).
static func _luminance(c: Color) -> float:
	return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b)


static func _linear(channel: float) -> float:
	if channel <= 0.03928:
		return channel / 12.92
	return pow((channel + 0.055) / 1.055, 2.4)


static func box(bg: Color, border: Color, width: int = 1, radius: int = 12) -> StyleBoxFlat:
	var shape: StyleBoxFlat = StyleBoxFlat.new()
	shape.bg_color = bg
	shape.border_color = border
	shape.set_border_width_all(width)
	shape.set_corner_radius_all(radius)
	return shape


static func button(title: String, cb: Callable, primary: bool = false) -> Button:
	var item: Button = Button.new()
	item.text = title
	item.accessibility_name = title
	item.custom_minimum_size = Vector2(0, 52)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.add_theme_font_size_override("font_size", scaled(BUTTON_PX))
	style_button(item, ACCENT if primary else CARD, INK, primary)
	item.pressed.connect(cb)
	return item


## Dropdowns and toggles: same scaled size and the same ink as buttons.
## A dropdown styled like the game's buttons, with scaled text.
static func dropdown(item: OptionButton, base_px: int = BUTTON_PX) -> void:
	item.custom_minimum_size = Vector2(0, 52)
	style_button(item, CARD, INK)
	control_font(item, base_px)


static func control_font(item: Control, base_px: int = BUTTON_PX) -> void:
	item.add_theme_font_size_override("font_size", scaled(base_px))
	ink_text(item)


static func ink_text(item: Control, ink: Color = INK) -> void:
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		item.add_theme_color_override(mode, ink)
	item.add_theme_color_override("font_disabled_color", INK_MUTED)


static func style_button(item: Button, bg: Color, ink: Color, primary: bool = false) -> void:
	var edge: Color = ACCENT if primary else EDGE
	var width: int = 2
	if high_contrast:
		edge = INK
		width = CONTRAST_WIDTH
	var shape: StyleBoxFlat = box(bg, edge, width, 12)
	shape.content_margin_left = 10.0
	shape.content_margin_right = 10.0
	var hover: StyleBoxFlat = shape.duplicate()
	hover.bg_color = bg.lightened(0.06)
	var pressed: StyleBoxFlat = shape.duplicate()
	pressed.bg_color = bg.darkened(0.08)
	item.add_theme_stylebox_override("normal", shape)
	item.add_theme_stylebox_override("hover", hover)
	item.add_theme_stylebox_override("pressed", pressed)
	item.add_theme_stylebox_override("disabled", _disabled_box())
	item.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), FOCUS, 3, 12))
	ink_text(item, ink)


static func _disabled_box() -> StyleBoxFlat:
	if high_contrast:
		return box(TRAY, INK, CONTRAST_WIDTH, 12)
	return box(TRAY, EDGE, 1, 12)


## Switches (CheckButton) get the same frame as buttons under high contrast, and
## the default look otherwise.
static func frame_toggle(item: CheckButton) -> void:
	if not high_contrast:
		for mode in ["normal", "hover", "pressed", "hover_pressed"]:
			item.remove_theme_stylebox_override(mode)
		return
	var shape: StyleBoxFlat = box(CARD, INK, CONTRAST_WIDTH, 12)
	shape.content_margin_left = 10.0
	shape.content_margin_right = 10.0
	for mode in ["normal", "hover", "pressed", "hover_pressed"]:
		item.add_theme_stylebox_override(mode, shape.duplicate())
