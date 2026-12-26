extends RefCounted
## Colours, plates and controls of the country lane (DESIGN.md sections 2 and 3).
const BOLD := preload("res://theme/bold.tres")
const SERIF := preload("res://fonts/IBMPlexSerif-Bold.ttf")

const GROUND := Color("#173526")
const SKY := Color("#F6E8CB")
const RAIL := Color("#9A5F2C")
const RAIL_DARK := Color("#6F4119")
const SIGN := Color("#5B3413")
const SURFACE := Color("#FFF8E8")
const SURFACE_ALT := Color("#DDE6CF")
const INK := Color("#183626")
const ACCENT := Color("#EDB93F")
const ACCENT_INK := Color("#2A1D05")
const CHANGED := Color("#B5341F")
const SUCCESS := Color("#2F7A3C")
const TOOL := Color("#24503A")
const TEXT_OFF := Color("#9FB39F")


static func plate(fill: Color, radius := 6, edge := 0, edge_color := Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.set_border_width_all(edge)
	box.border_color = edge_color
	return box


static func label(text: String, px: int, color := SURFACE, font: Font = null) -> Label:
	var item := Label.new()
	item.text = text
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.text_direction = Control.TEXT_DIRECTION_INHERITED   # a sentence may begin with an English word
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", color)
	if font != null:
		item.add_theme_font_override("font", font)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item


## One puzzle letter, centred, never wrapped.
static func glyph(letter: String, px: int, color: Color) -> Label:
	var item := label(letter, px, color, SERIF)
	item.autowrap_mode = TextServer.AUTOWRAP_OFF
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return item


## The same ink in every state, so a pressed or focused control never loses its text.
static func ink(item: Control, color: Color, off := TEXT_OFF) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		item.add_theme_color_override(state, color)
	item.add_theme_color_override("font_disabled_color", off)


static func faces(item: Button, normal: StyleBox, pressed: StyleBox, off: StyleBox, ring: Color, radius: int) -> void:
	for state in ["normal", "hover"]:
		item.add_theme_stylebox_override(state, normal)
	for state in ["pressed", "hover_pressed"]:
		item.add_theme_stylebox_override(state, pressed)
	item.add_theme_stylebox_override("disabled", off)
	item.add_theme_stylebox_override("focus", plate(Color.TRANSPARENT, radius, 3, ring))


## variant: "primary" (mustard), "tool" (green) or "quiet" (text only).
static func button(text: String, action: Callable, variant := "tool") -> Button:
	var item := Button.new()
	item.text = text
	item.accessibility_name = str(TranslationServer.translate(text))
	item.custom_minimum_size = Vector2(48, 52)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", 20 if variant == "primary" else 18)
	item.add_theme_font_override("font", BOLD)
	if variant == "primary":
		faces(item, plate(ACCENT, 8), plate(ACCENT.darkened(0.1), 8), plate(ACCENT.darkened(0.3), 8), SURFACE, 8)
		ink(item, ACCENT_INK, ACCENT_INK)
	elif variant == "tool":
		faces(item, plate(TOOL, 8), plate(TOOL.darkened(0.2), 8), plate(TOOL.darkened(0.25), 8), ACCENT, 8)
		ink(item, SURFACE)
	else:
		faces(item, plate(Color.TRANSPARENT), plate(Color(SURFACE, 0.1)), plate(Color.TRANSPARENT), ACCENT, 8)
		ink(item, SURFACE)
	item.pressed.connect(action)
	return item


## A round header button with a drawn icon or one character.
static func round_button(text: String, name: String, action: Callable) -> Button:
	var item := button(text, action)
	item.accessibility_name = str(TranslationServer.translate(name))
	item.autowrap_mode = TextServer.AUTOWRAP_OFF
	item.custom_minimum_size = Vector2(50, 50)
	item.add_theme_font_size_override("font_size", 24)
	faces(item, plate(INK, 25), plate(INK.lightened(0.15), 25), plate(INK, 25), CHANGED, 25)
	item.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return item
