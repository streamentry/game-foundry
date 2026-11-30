extends RefCounted
## Small builders so every label and button gets autowrap, a base font size that the
## text scale can rescale, and a palette colour.

const Palette = preload("res://scripts/palette.gd")

const MARGIN: int = 8
const BODY: int = 22
const SMALL: int = 18
const TITLE: int = 20
const BUTTON_HEIGHT: float = 48.0
const PIECE_HEIGHT: float = 48.0


static func label(text: String, base: int = BODY, color: Color = Palette.PAPER) -> Label:
	var node := Label.new()
	node.text = text
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_theme_color_override("font_color", color)
	_base(node, base)
	return node


## A heading: the theme's bold Heading variation of Label.
static func heading(text: String, base: int = TITLE) -> Label:
	var node := label(text, base)
	node.theme_type_variation = &"Heading"
	return node


static func button(text: String, height: float = BUTTON_HEIGHT, base: int = BODY) -> Button:
	var node := Button.new()
	node.text = text
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.custom_minimum_size = Vector2(0.0, height)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_base(node, base)
	return node


## A label that never takes clicks or drags, so it can sit over the board.
static func overlay_label(text: String, base: int = SMALL) -> Label:
	var node := label(text, base)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func _base(node: Control, base: int) -> void:
	node.set_meta("base_font", base)
	node.add_theme_font_size_override("font_size", base)
