extends RefCounted
## Builds the overlay dialogs for Ripples: centred, at most 90% of the screen in each
## direction, with a scrolling body and a footer whose buttons stay on screen.
## Footer buttons join group "primary" so the layout audit checks them too.

const Palette = preload("res://scripts/palette.gd")

const GUTTER: float = 16.0
const BUTTON_HEIGHT: float = 48.0
const MAX_WIDTH: float = 520.0
const PANEL_PADDING: float = 40.0
const MIN_SCROLL: float = 48.0
const TEXT_INSET: float = 16.0
const LINE_SLACK: float = 8.0
const SEPARATION: float = 8.0


## Returns {root, margin, panel, title, body, footer, scroll, sized}. A sized dialog
## (for example How to play) shrinks to its content: centred, never above 90% of the screen,
## with its footer button directly under the text. Only its scroll box can scroll.
static func make(title_text: String, sized: bool = false) -> Dictionary:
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
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if sized else Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER if sized else Control.SIZE_EXPAND_FILL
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
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if sized else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_vertical = Control.SIZE_FILL if sized else Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	var footer := VBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	column.add_child(footer)
	return {"root": root, "margin": margin, "panel": panel, "title": title,
		"body": body, "footer": footer, "scroll": scroll, "sized": sized}


## Keeps the dialog inside 90% of the screen (5% margin each side, never under GUTTER).
static func fit(dialog: Dictionary, screen: Vector2) -> void:
	var margin: MarginContainer = dialog["margin"]
	var side: float = maxf(GUTTER, screen.x * 0.05)
	var edge: float = maxf(GUTTER, screen.y * 0.05)
	margin.add_theme_constant_override("margin_left", roundi(side))
	margin.add_theme_constant_override("margin_right", roundi(side))
	margin.add_theme_constant_override("margin_top", roundi(edge))
	margin.add_theme_constant_override("margin_bottom", roundi(edge))
	if dialog["sized"]:
		_fit_content(dialog, screen, side)


## Sizes a sized dialog to its text: the panel is at least 520 px wide (or the screen less
## the gutters), and the scroll box is as tall as the body text, up to the room left at 90%
## of the screen. Longer text (a larger text size) then scrolls inside the box.
static func _fit_content(dialog: Dictionary, screen: Vector2, side: float) -> void:
	var panel: PanelContainer = dialog["panel"]
	var scroll: ScrollContainer = dialog["scroll"]
	panel.custom_minimum_size = Vector2(minf(MAX_WIDTH, screen.x - 2.0 * side), 0)
	var inner: float = panel.custom_minimum_size.x - 2.0 * TEXT_INSET
	var chrome: float = _block_height(dialog["title"], inner) + _block_height(dialog["footer"], inner)
	var room: float = screen.y * 0.9 - chrome - PANEL_PADDING
	var wanted: float = _block_height(dialog["body"], inner)
	scroll.custom_minimum_size = Vector2(0, maxf(MIN_SCROLL, minf(wanted, room)))


## Height a block needs at the given width, measured from the fonts so it does not wait for
## a layout pass. Labels wrap to the width; buttons are at least BUTTON_HEIGHT tall. A narrower
## estimate only ever adds room, so text is never cut at the sizes the audit checks.
static func _block_height(node: Node, width: float) -> float:
	if node is Label:
		return _label_height(node, width)
	var total: float = 0.0
	var children: Array = node.get_children()
	for child in children:
		if child is Label:
			total += _label_height(child, width)
		elif child is BaseButton:
			total += maxf(BUTTON_HEIGHT, (child as Control).custom_minimum_size.y)
		elif child is Control:
			total += (child as Control).get_combined_minimum_size().y
	return total + SEPARATION * maxf(0.0, float(children.size() - 1))


static func _label_height(label: Label, width: float) -> float:
	var font: Font = label.get_theme_font("font")
	var size: int = label.get_theme_font_size("font_size")
	var text_h: float = font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, size).y
	var lines: float = maxf(1.0, roundf(text_h / font.get_height(size)))
	return text_h + lines * float(label.get_theme_constant("line_spacing")) + LINE_SLACK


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
