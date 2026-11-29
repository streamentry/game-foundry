extends Control
## The Gateless Gate: builds its screen in code and drives the pure rules.

const Rules = preload("res://scripts/rules.gd")
const RoomData = preload("res://scripts/room_data.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardView = preload("res://scripts/board_view.gd")

const PAPER: Color = Color("#F6F1E7")
const INK: Color = Color("#26302E")
const MUTED: Color = Color("#4D5752")
const BUTTON_FILL: Color = Color("#FFFDF8")
const BUTTON_PRESSED: Color = Color("#E4DACB")
const BUTTON_FOCUS: Color = Color("#1F5C55")
const BUTTON_DISABLED: Color = Color("#E9E4DA")
const TEXT_DISABLED: Color = Color("#7A817D")
const FONT_BODY: int = 22
const FONT_TITLE: int = 30
const BUTTON_HEIGHT: float = 56.0

var state: Dictionary = {}
var progress: Dictionary = {}
var slow_pace: bool = false
var message: String = ""
var board
var buttons: Dictionary = {}
var room_label: Label
var riddle_label: Label
var status_label: Label
var hint_label: Label


func _ready() -> void:
	progress = Progress.load_saved()
	state = Rules.new_room(int(progress["room"]), slow_pace)
	_build_ui()
	_refresh()


func _process(delta: float) -> void:
	state = Rules.step(state, delta)
	_refresh()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = PAPER
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	scroll.add_child(column)
	column.add_child(_label("The Gateless Gate", FONT_TITLE, INK))
	room_label = _label("", FONT_BODY, MUTED)
	column.add_child(room_label)
	riddle_label = _label("", FONT_BODY, INK)
	column.add_child(riddle_label)
	board = BoardView.new()
	board.custom_minimum_size = Vector2(340.0, 404.0)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.cell_tapped.connect(_on_cell_tapped)
	column.add_child(board)
	status_label = _label("", FONT_BODY, INK)
	column.add_child(status_label)
	hint_label = _label("", FONT_BODY, MUTED)
	column.add_child(hint_label)
	column.add_child(_direction_pad())
	column.add_child(_action_grid())
	column.add_child(_nav_row())


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(key: String, text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, BUTTON_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", FONT_BODY)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_disabled_color", TEXT_DISABLED)
	button.add_theme_color_override("font_focus_color", INK)
	button.add_theme_stylebox_override("normal", _box(BUTTON_FILL, INK))
	button.add_theme_stylebox_override("hover", _box(BUTTON_FILL, BUTTON_FOCUS))
	button.add_theme_stylebox_override("pressed", _box(BUTTON_PRESSED, INK))
	button.add_theme_stylebox_override("focus", _box(BUTTON_FILL, BUTTON_FOCUS))
	button.add_theme_stylebox_override("disabled", _box(BUTTON_DISABLED, TEXT_DISABLED))
	button.pressed.connect(handler)
	buttons[key] = button
	return button


func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(8)
	return box


func _spacer() -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, BUTTON_HEIGHT)
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return spacer


func _direction_pad() -> Control:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.add_child(_spacer())
	grid.add_child(_button("up", "UP", _do.bind("up")))
	grid.add_child(_spacer())
	grid.add_child(_button("left", "LEFT", _do.bind("left")))
	grid.add_child(_spacer())
	grid.add_child(_button("right", "RIGHT", _do.bind("right")))
	grid.add_child(_spacer())
	grid.add_child(_button("down", "DOWN", _do.bind("down")))
	grid.add_child(_spacer())
	return grid


func _action_grid() -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.add_child(_button("sit", "SIT", _do.bind("sit")))
	grid.add_child(_button("put_down", "PUT DOWN", _do.bind("put_down")))
	grid.add_child(_button("wait", "WAIT", _do.bind("wait")))
	grid.add_child(_button("hint", "HINT", _on_hint))
	grid.add_child(_button("open_chest", "OPEN CHEST", _do.bind("open_chest")))
	grid.add_child(_button("close_chest", "CLOSE CHEST", _do.bind("close_chest")))
	grid.add_child(_button("pace", "PACE", _on_pace))
	grid.add_child(_button("restart", "RESTART ROOM", _on_restart))
	return grid


func _nav_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_button("previous", "PREVIOUS ROOM", _on_previous))
	row.add_child(_button("next", "NEXT ROOM", _on_next))
	return row


func _do(action: String, arg: Variant = null) -> void:
	var was_solved: bool = Rules.is_solved(state)
	var result: Dictionary = Rules.act(state, action, arg)
	state = result["state"]
	message = "" if bool(result["ok"]) else str(result["reason"])
	if bool(result["ok"]) and not was_solved and Rules.is_solved(state):
		Progress.record_solved(progress, int(state["room"]))
		Progress.save(progress)
		message = "Passed. Continue when you are ready."
	_refresh()


func _on_cell_tapped(cell: Vector2i) -> void:
	_do("tap", cell)


func _on_hint() -> void:
	var result: Dictionary = Rules.hint(state)
	state = result["state"]
	message = "" if bool(result["ok"]) else str(result["reason"])
	_refresh()


func _on_pace() -> void:
	slow_pace = not slow_pace
	state = Rules.set_pace(state, slow_pace)["state"]
	message = "Pace set to %s." % ("slow" if slow_pace else "normal")
	_refresh()


func _on_restart() -> void:
	_go_room(int(state["room"]))
	message = "Room restarted."
	_refresh()


func _on_previous() -> void:
	_go_room(int(state["room"]) - 1)


func _on_next() -> void:
	if Rules.is_solved(state):
		_go_room(int(state["room"]) + 1)


func _go_room(index: int) -> void:
	Progress.set_room(progress, index)
	Progress.save(progress)
	state = Rules.new_room(int(progress["room"]), slow_pace)
	message = ""
	_refresh()


func _refresh() -> void:
	var index: int = int(state["room"])
	var def: Dictionary = RoomData.definition(index)
	room_label.text = "Room %d of %d: %s" % [index + 1, Rules.room_count(), def["name"]]
	riddle_label.text = str(def["riddle"])
	board.set_state(state)
	status_label.text = _status_text(def)
	hint_label.text = Rules.hint_text(state)
	_sync_buttons(index)


func _status_text(def: Dictionary) -> String:
	var text: String = ""
	if message != "":
		text += message + "\n"
	if Rules.is_solved(state):
		text += "The way is passed."
	elif def["mechanic"] == "stillness" and not bool(state["revealed"]):
		text += "Stay still: %.1f of %.0f seconds. Any press starts the count again." % [
			minf(float(state["still"]), float(state["wait_needed"])),
			float(state["wait_needed"]),
		]
	else:
		text += str(def["tip"])
	return text


func _sync_buttons(index: int) -> void:
	var solved: bool = Rules.is_solved(state)
	var is_chest: bool = state["mechanic"] == "chest"
	for key in ["up", "down", "left", "right"]:
		buttons[key].disabled = solved
	buttons["put_down"].disabled = state["held"] != "staff"
	buttons["open_chest"].visible = is_chest and not bool(state["chest_open"])
	buttons["close_chest"].visible = is_chest and bool(state["chest_open"])
	buttons["hint"].disabled = not Rules.hint_ready(state)
	buttons["hint"].text = "HINT (%d OF %d)" % [int(state["hints"]), Rules.HINT_LIMIT]
	buttons["pace"].text = "PACE: SLOW" if slow_pace else "PACE: NORMAL"
	buttons["previous"].disabled = index <= 0
	buttons["next"].disabled = not (solved and index < Rules.room_count() - 1)
