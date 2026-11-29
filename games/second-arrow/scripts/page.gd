extends ScrollContainer
## Base for every screen: a vertical-only scroll with one column of content.
## Sets the page's side and top/bottom margin in canvas pixels.
func set_margin(px: int) -> void:
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin_node.add_theme_constant_override(side, px)


## Subclasses implement setup(app), show_page() and optionally on_text_scale().

const Palette = preload("res://scripts/palette.gd")
const MARGIN: int = 16
const BUTTON_SEPARATION: int = 10

var app: Node
var column: VBoxContainer
var text_scale: float = 1.0
var margin_node: MarginContainer


func setup(app_node: Node) -> void:
	app = app_node
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	margin_node = MarginContainer.new()
	margin_node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin_node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_margin(MARGIN)
	add_child(margin_node)
	column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	margin_node.add_child(column)
	build()


## Subclasses add their controls to column here.
func build() -> void:
	pass


## Called each time the page becomes the visible one.
func show_page() -> void:
	pass


## Called when the text size changes.
func on_text_scale(scale_value: float) -> void:
	text_scale = scale_value
	_refit_buttons(column)


func add_text(text: String, kind: String = "body") -> Label:
	var item := Label.new()
	item.text = text
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if kind == "title":
		item.theme_type_variation = "TitleLabel"
	elif kind == "small":
		item.theme_type_variation = "SmallLabel"
	column.add_child(item)
	return item


func make_button(text: String, handler: Callable, spoken: String, primary: bool = false) -> Button:
	var item := Button.new()
	item.text = text
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.custom_minimum_size = Vector2(0.0, Palette.BUTTON_HEIGHT)
	item.accessibility_name = spoken
	if primary:
		item.theme_type_variation = "PrimaryButton"
	if handler.is_valid():
		item.pressed.connect(handler)
	return item


func add_button(text: String, handler: Callable, spoken: String, primary: bool = false) -> Button:
	var item: Button = make_button(text, handler, spoken, primary)
	column.add_child(item)
	return item


func add_row(items: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", BUTTON_SEPARATION)
	for item in items:
		(item as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(item)
	column.add_child(row)
	return row


## Buttons grow with the text size so their labels stay inside them.
func _refit_buttons(node: Node) -> void:
	for child in node.get_children():
		if child is Button:
			var font_px: float = float(Palette.BODY_PX) * text_scale
			(child as Button).custom_minimum_size.y = maxf(Palette.BUTTON_HEIGHT, font_px * 2.4)
		_refit_buttons(child)
