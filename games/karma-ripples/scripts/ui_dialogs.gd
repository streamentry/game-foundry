extends RefCounted
## Builds the overlay dialogs for Ripples: centred, at most 90% of the screen in each
## direction, with a scrolling body and a footer whose buttons stay on screen.
## Footer buttons join group "primary" so the layout audit checks them too.

const Palette = preload("res://scripts/palette.gd")

const GUTTER: float = 16.0
const BUTTON_HEIGHT: float = 48.0


## Returns {root, margin, panel, title, body, footer, scroll}.
static func make(title_text: String) -> Dictionary:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.4)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(margin)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var title := Label.new()
	title.text = title_text
	title.theme_type_variation = "Title"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	var footer := VBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	column.add_child(footer)
	return {"root": root, "margin": margin, "panel": panel, "title": title,
		"body": body, "footer": footer, "scroll": scroll}


## Keeps the dialog inside 90% of the screen (5% margin each side, never under GUTTER).
static func fit(dialog: Dictionary, screen: Vector2) -> void:
	var margin: MarginContainer = dialog["margin"]
	var side: float = maxf(GUTTER, screen.x * 0.05)
	var edge: float = maxf(GUTTER, screen.y * 0.05)
	margin.add_theme_constant_override("margin_left", roundi(side))
	margin.add_theme_constant_override("margin_right", roundi(side))
	margin.add_theme_constant_override("margin_top", roundi(edge))
	margin.add_theme_constant_override("margin_bottom", roundi(edge))


static func text(value: String, variation: String = "") -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if variation != "":
		label.theme_type_variation = variation
	return label


static func button(value: String, callback: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = value
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(callback)
	if primary:
		b.add_to_group("primary")
	return b
