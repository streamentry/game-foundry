extends Control
## The "?" sheet: the rules in three small pictures, a key to every mark, and the reason for the
## last hint. The pictures are made from the game's own stones, so they match the board.

const Look = preload("res://scripts/look.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const TouchScroll = preload("res://scripts/touch_scroll.gd")

signal closed

const DIM := Color(0, 0, 0, 0.45)
const TOP_GAP := 40
const PICTURE := Vector2(60, 46)
const PICTURE_PX := 18
const HINT_EMPTY := "Tap Hint while you play. The reason will be here."

var close_button: Button
var _sheet: PanelContainer
var _column: VBoxContainer
var _mode := "journey"
var _why := ""


static func attach(host: Node) -> Control:
	var sheet: Control = load("res://scripts/help_sheet.gd").new()
	host.add_child(sheet)
	return sheet


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = DIM
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)
	# The frame is pushed below the top safe area; its gap above the sheet still shows the dim.
	var frame := MarginContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_constant_override("margin_top", TOP_GAP)
	add_child(frame)
	SafeArea.attach(frame)
	_sheet = PanelContainer.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.add_child(_sheet)
	_paint_sheet()
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet.add_child(scroll)
	TouchScroll.attach(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 20)
	scroll.add_child(margin)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 18)
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(_column)


func open(mode: String, why: String) -> void:
	_mode = mode
	_why = why
	_build()
	visible = true
	close_button.grab_focus(true)


func close() -> void:
	visible = false
	closed.emit()


func restyle() -> void:
	_paint_sheet()
	if visible:
		_build()
		close_button.grab_focus()


func retranslate() -> void:
	if visible:
		_build()
		close_button.grab_focus()


func _paint_sheet() -> void:
	var shape := StyleBoxFlat.new()
	shape.bg_color = Look.SHEET
	shape.corner_radius_top_left = 26
	shape.corner_radius_top_right = 26
	_sheet.add_theme_stylebox_override("panel", shape)


func _on_dim_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	var touch := event as InputEventScreenTouch
	if (press != null and press.pressed) or (touch != null and touch.pressed):
		close()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Rebuilds every text and picture: the sheet is short, and this keeps translations and modes exact.
func _build() -> void:
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	_column.add_child(_header())
	_column.add_child(_steps())
	_column.add_child(_heading("Marks"))
	_column.add_child(_marks())
	_column.add_child(_heading("Why?"))
	_column.add_child(_why_text())
	_column.add_child(Look.label(Look.t("No timer and no penalty. Hints are free."), 16))


func _header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var heading := Look.title(Look.t("How to play"), 24)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(heading)
	close_button = Look.round_button("", preload("res://assets/art/tool-close.svg"), "Close", close)
	row.add_child(close_button)
	return row


func _heading(text: String) -> Label:
	return Look.title(Look.t(text), 20)


func _steps() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	for step in _step_list():
		var block := VBoxContainer.new()
		block.add_theme_constant_override("separation", 8)
		block.add_child(_pyramid(step["rows"]))
		block.add_child(Look.label(Look.t(step["text"]), 17))
		box.add_child(block)
	return box


func _step_list() -> Array:
	var first := {"rows": [[_spec("13")], [_spec("8"), _spec("5")]], "text": "Each stone is the sum of the two below it."}
	if _mode == "big":
		return [
			first,
			{"rows": [[_spec("13")], [_spec("8"), _ring()]], "text": "Work down too: 13 − 8 = 5. You can write on every stone that is not carved."},
			{"rows": [[_spec("20")], [_faded(), _faded()], [_spec("4"), _ring(), _spec("6")]], "text": "The middle trick: 20 − 4 − 6 = 10. The middle stone counts twice, so it is 5."},
		]
	return [
		first,
		{"rows": [[_spec("9")], [_ring(), _spec("5")]], "text": "Carved stones are clues. Tap a bottom stone, then a number."},
		{"rows": [[_spec("7", "gold")], [_spec("3", "gold"), _spec("4", "gold")]], "text": "When every sum is right, the pyramid turns to gold."},
	]


## A small picture of stones, centred, built like the board.
func _pyramid(rows: Array) -> Control:
	var picture := VBoxContainer.new()
	picture.layout_direction = Control.LAYOUT_DIRECTION_LTR
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture.add_theme_constant_override("separation", 0)
	for row in rows:
		var line := HBoxContainer.new()
		line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		line.add_theme_constant_override("separation", 0)
		for spec in row:
			line.add_child(_picture(spec))
		picture.add_child(line)
	return picture


func _marks() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	for mark in _mark_list():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.add_child(_picture(mark["spec"]))
		var meaning := Look.label(Look.t(mark["meaning"]), 16)
		meaning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meaning.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(meaning)
		box.add_child(row)
	return box


## Journey adds the "=" and "?" marks; big pyramids do not show them.
func _mark_list() -> Array:
	var marks := [
		{"spec": _spec("9"), "meaning": "A clue. It never changes."},
		{"spec": _ring(), "meaning": "The stone you are writing on."},
	]
	if _mode == "journey":
		marks.append({"spec": _spec("= 9"), "meaning": "This clue matches your numbers."})
	marks.append({"spec": _spec("≠ 9", "clue", false, false, true), "meaning": "These numbers do not add up."})
	if _mode == "journey":
		marks.append({"spec": _faded_text("?"), "meaning": "A sum you do not know yet."})
	marks.append({"spec": _spec("", "gold"), "meaning": "Part of a finished pyramid."})
	return marks


func _why_text() -> Label:
	# The why text comes translated from the caller; the empty line is ours.
	var text := _why if _why != "" else Look.t(HINT_EMPTY)
	return Look.label(text, 17)


## One stone in a picture: text, kind (see Look.STONES) and the see-through, ringed or wrong state.
static func _spec(text: String, kind: String = "clue", faded: bool = false, chosen: bool = false, wrong: bool = false) -> Dictionary:
	return {"text": text, "kind": kind, "faded": faded, "chosen": chosen, "wrong": wrong}


static func _ring() -> Dictionary:
	return _spec("", "plain", false, true)


static func _faded() -> Dictionary:
	return _spec("", "plain", true)


static func _faded_text(text: String) -> Dictionary:
	return _spec(text, "plain", true)


## A picture stone is shown only: disabled, unfocusable and not hit by the mouse.
func _picture(spec: Dictionary) -> Button:
	var item := Look.stone(PICTURE, PICTURE_PX, Callable())
	item.text = spec["text"]
	item.layout_direction = Control.LAYOUT_DIRECTION_LTR
	Look.dress(item, spec["kind"], spec["faded"], spec["chosen"], spec["wrong"])
	item.disabled = true
	item.focus_mode = Control.FOCUS_NONE
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item
