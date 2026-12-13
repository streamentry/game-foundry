extends RefCounted
## Help sheet for Word Square Studio (play-first rule: a "?" on every play screen).
## It holds the rules in three short steps, a key for every mark on the board, and
## "Why?" for the last hint. main.gd builds it once and shows or hides it; nothing here
## changes the board, the saves or the hints.

const SCRIM := Color(0.06, 0.02, 0.14, 0.78)
const PANEL := Color("#2A1252")
const PANEL_EDGE := Color("#4E2A86")
const BUTTON := Color("#4E2A86")
const INK := Color("#FBF5E6")
const INK_MUTED := Color("#DCCFF0")
const TILE := Color("#FBF5E6")
const TILE_EDGE := Color("#D9CFB8")
const GOLD := Color("#ECB84C")
const GOLD_EDGE := Color("#D39B33")
const WELL := Color("#CDBFA0")
const WELL_SHADE := Color("#5E4A2A")
const FOCUS := Color("#FFE08A")
const DARK_INK := Color("#2E1656")


## Builds the sheet under `Control` and returns its nodes for main.gd to fill in:
## root (hidden at first), intro (this board's rule line), why (the last hint),
## why_button and close_button. `on_why` and `on_close` are called by the buttons.
static func build(on_why: Callable, on_close: Callable) -> Dictionary:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	var scrim := ColorRect.new()
	scrim.color = SCRIM
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(scrim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for token in [["margin_left", 16], ["margin_right", 16], ["margin_top", 32], ["margin_bottom", 32]]:
		margin.add_theme_constant_override(token[0], token[1])
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(margin)
	var panel := PanelContainer.new()
	var shape := StyleBoxFlat.new()
	shape.bg_color = PANEL
	shape.border_color = PANEL_EDGE
	shape.set_border_width_all(2)
	shape.set_corner_radius_all(20)
	shape.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", shape)
	margin.add_child(panel)
	# The rules scroll on small phones; Close stays pinned under them.
	var panel_box := VBoxContainer.new()
	panel_box.add_theme_constant_override("separation", 14)
	panel.add_child(panel_box)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel_box.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 14)
	scroll.add_child(column)

	column.add_child(_text(_t("How to play"), 28, INK))
	var intro := _text("", 17, INK_MUTED)
	column.add_child(intro)
	var steps := [
		_t("Tap a word card. It fills the next empty row."),
		_t("Each column, read down, must spell the same word as its row."),
		_t("Any square that reads the same across and down counts. Undo steps back one move."),
	]
	for i in steps.size():
		column.add_child(_step(i + 1, steps[i]))

	column.add_child(_text(_t("What the marks mean"), 22, INK))
	column.add_child(_key(_tile_icon(false), _t("Filled row: a word you placed.")))
	column.add_child(_key(_tile_icon(true), _t("Gold diagonal: the square is complete.")))
	column.add_child(_key(_ring_icon(), _t("Gold ring: the next empty row.")))
	column.add_child(_key(_shake_icon(), _t("Shaking card: it does not fit here.")))

	column.add_child(_text(_t("Hint shows where to look. Press it again to fill in one row."), 17, INK_MUTED))
	var why_button := _button(_t("Why?"), on_why, false)
	why_button.accessibility_description = _t("Explains the last hint in one sentence.")
	column.add_child(why_button)
	var why := _text("", 17, INK)
	column.add_child(why)

	var close_button := _button(_t("Close"), on_close, true)
	close_button.accessibility_description = _t("Returns to the board. Escape also closes this sheet.")
	panel_box.add_child(close_button)
	return {"root": root, "intro": intro, "why": why, "why_button": why_button, "close_button": close_button}


## Translated UI sentence. Static, so it cannot use Object.tr(); the table holds the keys.
static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))


static func _text(message: String, px: int, color: Color) -> Label:
	var item := Label.new()
	item.text = message
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", color)
	return item


## One numbered rule: a drawn number chip and a short sentence.
static func _step(number: int, message: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var chip := PanelContainer.new()
	chip.custom_minimum_size = Vector2(44, 44)
	var shape := StyleBoxFlat.new()
	shape.bg_color = GOLD
	shape.set_corner_radius_all(22)
	chip.add_theme_stylebox_override("panel", shape)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var figure := _text(str(number), 20, DARK_INK)
	figure.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	figure.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_child(figure)
	row.add_child(chip)
	var sentence := _text(message, 18, INK)
	sentence.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sentence)
	return row


## One key entry: the drawn mark on the left, what it means on the right.
static func _key(icon: Control, message: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(icon)
	var meaning := _text(message, 17, INK)
	meaning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(meaning)
	return row


static func _mark(fill: Color, edge: Color, border: int) -> Panel:
	var icon := Panel.new()
	icon.custom_minimum_size = Vector2(44, 44)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shape := StyleBoxFlat.new()
	shape.bg_color = fill
	shape.border_color = edge
	shape.set_border_width_all(border)
	shape.set_corner_radius_all(12)
	icon.add_theme_stylebox_override("panel", shape)
	return icon


## Same look as a placed tile; the gold version is the solved diagonal.
static func _tile_icon(gold: bool) -> Panel:
	if gold:
		return _mark(GOLD, GOLD_EDGE, 4)
	return _mark(TILE, TILE_EDGE, 2)


## Same look as the next empty row: a sunk well with a thick gold ring.
static func _ring_icon() -> Panel:
	return _mark(WELL, FOCUS, 4)


## A card that does not fit gets a dark chip with a "!" so it is not colour-only.
static func _shake_icon() -> Panel:
	var icon := _mark(DARK_INK, GOLD, 3)
	var bang := _text("!", 22, GOLD)
	bang.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bang.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bang.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.add_child(bang)
	return icon


static func _button(message: String, handler: Callable, primary: bool) -> Button:
	var item := Button.new()
	item.text = message
	item.accessibility_name = message
	item.custom_minimum_size = Vector2(0, 58)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.add_theme_font_size_override("font_size", 19)
	var fill := GOLD if primary else BUTTON
	var ink := DARK_INK if primary else INK
	for mode in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = fill
		box.border_color = FOCUS if mode == "hover" else GOLD_EDGE
		box.set_border_width_all(2 if mode == "hover" else 1)
		box.set_corner_radius_all(14)
		item.add_theme_stylebox_override(mode, box)
	item.add_theme_stylebox_override("focus", _focus_ring())
	item.add_theme_color_override("font_color", ink)
	item.add_theme_color_override("font_hover_color", ink)
	item.add_theme_color_override("font_pressed_color", ink)
	item.add_theme_color_override("font_focus_color", ink)
	item.pressed.connect(handler)
	return item


static func _focus_ring() -> StyleBoxFlat:
	var ring := StyleBoxFlat.new()
	ring.bg_color = Color(0, 0, 0, 0)
	ring.draw_center = false
	ring.border_color = FOCUS
	ring.set_border_width_all(4)
	ring.set_corner_radius_all(14)
	return ring
