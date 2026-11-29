extends Control
## Right of Way: a turn-based sliding merge puzzle where every vehicle has an axis.
## Builds its whole UI in code. Rules live in rules.gd; this file only routes input.
const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Palette = preload("res://scripts/palette.gd")
const CellView = preload("res://scripts/cell_view.gd")

const TITLE: String = "Right of Way"
const SETTINGS_PATH: String = "user://settings.json"
const SWIPE_MIN: float = 40.0
const CELL_PX: int = 88
const GAP_PX: int = 4
const CUE_SECONDS: float = 0.9
const KEY_MOVES: Dictionary = {
	KEY_LEFT: "left", KEY_A: "left", KEY_RIGHT: "right", KEY_D: "right",
	KEY_UP: "up", KEY_W: "up", KEY_DOWN: "down", KEY_S: "down",
}
const HOW_TO: String = "Swipe, press an arrow button, or use the arrow keys or WASD. Every vehicle has an axis: H moves left and right, V moves up and down, and Free moves both ways. A vehicle off its axis is a wall for that swipe.\n\nEqual tiers merge whatever their axis. The merged tile keeps the axis of the tile that was already in place. Each tile merges at most once per swipe.\n\nOverrides never move. The first vehicle that reaches one uses it up, becomes Free, and stops in its cell.\n\nThe ring marks the roundabout. A tile that ends a swipe on it turns from H to V or from V to H. Free stays Free.\n\nTier 8 is the top. The game ends when no swipe can change the board. Undo is unlimited. No timer, no account, no ads: progress stays on this device."

var data: Dictionary = {}
var game: Dictionary = {}
var history: Array = []
var cells: Array = []
var status_label: Label
var score_label: Label
var best_label: Label
var moves_label: Label
var undo_button: Button
var over_text: Label
var over_holder: Control
var help_holder: Control
var confirm_dialog: ConfirmationDialog
var reduce_check: CheckButton
var reduce_motion: bool = false
var press_at: Vector2 = Vector2.ZERO
var pressing: bool = false


func _ready() -> void:
	data = Progress.load_saved()
	game = data["game"]
	reduce_motion = _load_reduce_motion()
	_build_ui()
	_refresh()


# ------------------------------------------------------------------ building

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Palette.BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	scroll.add_child(margin)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 16)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	column.add_child(_header())
	column.add_child(_score_row())
	status_label = _label("", 16)
	column.add_child(status_label)
	column.add_child(_build_board())
	column.add_child(_arrow_pad())
	column.add_child(_action_row())
	column.add_child(_settings_row())
	_build_overlays()


func _build_overlays() -> void:
	confirm_dialog = ConfirmationDialog.new()
	confirm_dialog.title = "Start a new game?"
	confirm_dialog.dialog_text = "The board resets and undo history is cleared. Your best score is kept."
	confirm_dialog.confirmed.connect(_restart)
	add_child(confirm_dialog)
	help_holder = _overlay("How to play", [
		_label(HOW_TO, 16),
		_button("Close", _toggle_help, true),
	])
	over_text = _label("", 16)
	over_holder = _overlay("Game over", [
		over_text,
		_button("Undo last move", _undo),
		_button("New game", _ask_restart, true),
	])


func _header() -> Control:
	var box := VBoxContainer.new()
	box.add_child(_label("NIGHT STREET MAP", 16, Palette.ACCENT))
	box.add_child(_label("Right of Way", 26))
	return box


func _score_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	score_label = _label("", 18)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	best_label = _label("", 16, Palette.MUTED)
	moves_label = _label("", 16, Palette.MUTED)
	best_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	moves_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(score_label)
	row.add_child(best_label)
	row.add_child(moves_label)
	return row


func _build_board() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _board_style())
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.gui_input.connect(_on_board_input)
	var grid := GridContainer.new()
	grid.columns = Rules.SIZE
	grid.add_theme_constant_override("h_separation", GAP_PX)
	grid.add_theme_constant_override("v_separation", GAP_PX)
	panel.add_child(grid)
	cells.clear()
	for _i in Rules.CELLS:
		var cell := CellView.new()
		cell.custom_minimum_size = Vector2(CELL_PX, CELL_PX)
		grid.add_child(cell)
		cells.append(cell)
	return panel


func _arrow_pad() -> Control:
	var pad := GridContainer.new()
	pad.columns = 3
	pad.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pad.add_theme_constant_override("h_separation", 6)
	pad.add_theme_constant_override("v_separation", 6)
	pad.add_child(_spacer())
	pad.add_child(_arrow("Up", "up"))
	pad.add_child(_spacer())
	pad.add_child(_arrow("Left", "left"))
	pad.add_child(_spacer())
	pad.add_child(_arrow("Right", "right"))
	pad.add_child(_spacer())
	pad.add_child(_arrow("Down", "down"))
	pad.add_child(_spacer())
	return pad


func _arrow(text_value: String, dir: String) -> Button:
	var button := _button(text_value, _move.bind(dir))
	button.custom_minimum_size = Vector2(112, 48)
	button.size_flags_horizontal = Control.SIZE_FILL
	return button


func _spacer() -> Control:
	var item := Control.new()
	item.custom_minimum_size = Vector2(112, 48)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item


func _action_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	undo_button = _button("Undo", _undo)
	row.add_child(undo_button)
	row.add_child(_button("Restart", _ask_restart))
	row.add_child(_button("How to play", _toggle_help, true))
	return row


func _settings_row() -> Control:
	reduce_check = CheckButton.new()
	reduce_check.text = "Reduce motion"
	reduce_check.accessibility_name = "Reduce motion"
	reduce_check.custom_minimum_size = Vector2(0, 48)
	reduce_check.add_theme_font_size_override("font_size", 17)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		reduce_check.add_theme_color_override(mode, Palette.INK)
	reduce_check.button_pressed = reduce_motion
	reduce_check.toggled.connect(_on_reduce_toggled)
	return reduce_check


func _overlay(title_text: String, body: Array) -> Control:
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.visible = false
	add_child(holder)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(344, 0)
	panel.add_theme_stylebox_override("panel", _panel_style())
	holder.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	col.add_child(_label(title_text, 22, Palette.ACCENT))
	for item in body:
		col.add_child(item)
	return holder


func _label(value: String, px: int, color: Color = Palette.INK) -> Label:
	var item := Label.new()
	item.text = value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", color)
	return item


func _button(title_text: String, cb: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = title_text
	button.accessibility_name = title_text
	button.custom_minimum_size = Vector2(0, 52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 17)
	_style_button(button, Palette.ACCENT if primary else Palette.BUTTON, Palette.DARK_INK if primary else Palette.INK)
	button.pressed.connect(cb)
	return button


func _style_button(item: Button, bg: Color, ink: Color) -> void:
	var shape := StyleBoxFlat.new()
	shape.bg_color = bg
	shape.border_color = Palette.ROAD_CELL
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(12)
	var hover := shape.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.08)
	var pressed := shape.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.1)
	item.add_theme_stylebox_override("normal", shape)
	item.add_theme_stylebox_override("hover", hover)
	item.add_theme_stylebox_override("pressed", pressed)
	item.add_theme_stylebox_override("disabled", shape)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Palette.ACCENT
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(12)
	item.add_theme_stylebox_override("focus", focus)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		item.add_theme_color_override(mode, ink)


func _board_style() -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = Palette.ROAD
	shape.border_color = Palette.ROAD_CELL
	shape.set_border_width_all(2)
	shape.set_corner_radius_all(18)
	shape.set_content_margin_all(8)
	shape.shadow_color = Color(0, 0, 0, 0.35)
	shape.shadow_size = 8
	shape.shadow_offset = Vector2(0, 4)
	return shape


func _panel_style() -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = Palette.PANEL
	shape.border_color = Palette.ACCENT
	shape.set_border_width_all(2)
	shape.set_corner_radius_all(16)
	shape.set_content_margin_all(18)
	return shape


# ------------------------------------------------------------------ state

func _refresh() -> void:
	var tiles: Array = game["cells"]
	var roundabout: int = int(game["roundabout"])
	for i in Rules.CELLS:
		cells[i].show_tile(tiles[i], i == roundabout)
		cells[i].accessibility_name = _cell_label(i, tiles[i], i == roundabout)
	score_label.text = "Score %d" % int(game["score"])
	best_label.text = "Best %d" % int(data["best"])
	moves_label.text = "Moves %d" % int(game["moves"])
	undo_button.disabled = history.is_empty()
	over_text.text = "No swipe can change the board. Final score: %d." % int(game["score"])
	over_holder.visible = bool(game["over"])


func _cell_label(index: int, t: Variant, roundabout: bool) -> String:
	var place: String = "Row %d, column %d" % [index / Rules.SIZE + 1, index % Rules.SIZE + 1]
	var extra: String = ", roundabout" if roundabout else ""
	if t == null:
		return place + ", empty" + extra
	if t["kind"] == "override":
		return place + ", override wall" + extra
	return "%s, %s, tier %d, %s%s" % [place, Rules.name_of(int(t["tier"])), int(t["tier"]),
		Rules.axis_word(str(t["axis"])), extra]


## Visual cues only: arrivals pop, refused tiles get the blocked cue.
func _animate(before: Dictionary, after: Dictionary) -> void:
	var was: Array = before["cells"]
	var now: Array = after["cells"]
	for i in Rules.CELLS:
		if now[i] != null and (was[i] == null or int(was[i]["tier"]) != int(now[i]["tier"])):
			cells[i].pop_in(reduce_motion)
	for c in after["blocked"]:
		cells[int(c)].flash_blocked(CUE_SECONDS, reduce_motion)


func _flash_refused(dir: String) -> void:
	for c in Rules.preview(game, dir)["blocked"]:
		cells[int(c)].flash_blocked(CUE_SECONDS, reduce_motion)


func _say(text: String) -> void:
	status_label.text = text


func _save() -> void:
	data = Progress.record(data, game)
	if not Progress.save(data):
		push_warning(TITLE + " could not save progress.")


func _move(dir: String) -> void:
	if bool(game["over"]):
		_say("No swipe is left. Undo, or start a new game.")
		return
	var next: Dictionary = Rules.apply_move(game, dir)
	if not bool(next["changed"]):
		_say("Nothing can move %s. Try another way." % dir)
		_flash_refused(dir)
		return
	history.append(game)
	var before: Dictionary = game
	game = next
	_save()
	_refresh()
	_animate(before, next)
	if bool(game["over"]):
		_say("Game over.")
	else:
		_say("Swiped %s. %d tiles stayed put." % [dir, next["blocked"].size()])


func _undo() -> void:
	if history.is_empty():
		return
	game = history.pop_back()
	_save()
	_refresh()
	_say("Undid the last move.")


func _restart() -> void:
	history.clear()
	game = Rules.new_game(Progress.new_seed())
	_save()
	_refresh()
	_say("New game. Swipe or press an arrow key.")


func _ask_restart() -> void:
	confirm_dialog.popup_centered()


func _toggle_help() -> void:
	help_holder.visible = not help_holder.visible


func _modal_open() -> bool:
	return help_holder.visible or confirm_dialog.visible


# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or _modal_open():
		return
	if not KEY_MOVES.has(key.keycode):
		return
	_move(str(KEY_MOVES[key.keycode]))
	get_viewport().set_input_as_handled()


func _on_board_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		press_at = button.position
		pressing = true
	elif pressing:
		pressing = false
		_swipe(button.position - press_at)


func _swipe(delta: Vector2) -> void:
	if _modal_open() or maxf(absf(delta.x), absf(delta.y)) < SWIPE_MIN:
		return
	if absf(delta.x) > absf(delta.y):
		_move("right" if delta.x > 0.0 else "left")
	else:
		_move("down" if delta.y > 0.0 else "up")


# ------------------------------------------------------------------ settings

func _on_reduce_toggled(on: bool) -> void:
	reduce_motion = on
	_save_settings()


func _load_reduce_motion() -> bool:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return false
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return false
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
		return false
	return (parser.data as Dictionary).get("reduced_motion", false) == true


func _save_settings() -> void:
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		push_warning(TITLE + " could not save display settings.")
		return
	file.store_string(JSON.stringify({"reduced_motion": reduce_motion}))
	file.close()
