extends Control
## Attention Span (GF-109) touch-first prototype. Rules live in rules.gd, saving in
## progress.gd and the board drawing in board_view.gd. This file only wires input,
## layout and dialogs to those pure pieces.
const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardView = preload("res://scripts/board_view.gd")
const TITLE: String = "Attention Span"
const SWIPE_MIN: float = 40.0
const ARROW_SIZE: Vector2 = Vector2(72, 56)
const PACE_KEYS: Array = ["standard", "gentle"]
const KEY_MOVES: Dictionary = {KEY_LEFT: "left", KEY_A: "left", KEY_RIGHT: "right",
	KEY_D: "right", KEY_UP: "up", KEY_W: "up", KEY_DOWN: "down", KEY_S: "down"}
const BG: Color = Color("#F4F1E9")
const SURFACE: Color = Color("#E6E0D2")
const SURFACE_ALT: Color = Color("#D8D1C0")
const INK: Color = Color("#1F2933")
const ACCENT: Color = Color("#0F5E58")
const WHITE: Color = Color("#FFFFFF")
const HOW_TO: String = "Slide every tile with a swipe, an arrow button, or the arrow keys / W A S D. " \
	+ "Two equal noise tiles (Clip, Meme, Hot Take) merge into the next tier. " \
	+ "Noise counts down each move that changes the board. A tile that reaches zero rots into " \
	+ "a dead Doomscroll block that never moves again. " \
	+ "A focus tile (Essay and above) pauses the countdown on the noise tiles beside it, and " \
	+ "making one clears the Doomscroll next to it for points. " \
	+ "The run ends when no swipe changes the board. Undo is unlimited. " \
	+ "Gentle pace (the default) gives noise 6 moves; Standard gives 4."

var state: Dictionary = {}
var history: Array = []
var doc: Dictionary = {}
var best: int = 0
var pace: String = Rules.DEFAULT_PACE
var reduced_motion: bool = false
var pending_pace: String = Rules.DEFAULT_PACE
var board_view: BoardView
var board_frame: PanelContainer
var score_label: Label
var best_label: Label
var moves_label: Label
var status_label: Label
var over_panel: PanelContainer
var over_label: Label
var undo_button: Button
var pace_option: OptionButton
var reduce_check: CheckButton
var how_panel: PanelContainer
var restart_dialog: ConfirmationDialog
var pace_dialog: ConfirmationDialog
var arrow_buttons: Array = []
var drag_from: Vector2 = Vector2.ZERO
var dragging: bool = false


## Direction for a finished drag. The dominant axis must travel at least SWIPE_MIN px.
static func swipe_direction(delta: Vector2) -> String:
	if absf(delta.x) >= absf(delta.y):
		if absf(delta.x) < SWIPE_MIN:
			return ""
		return "right" if delta.x > 0.0 else "left"
	if absf(delta.y) < SWIPE_MIN:
		return ""
	return "down" if delta.y > 0.0 else "up"


func _ready() -> void:
	doc = Progress.load_saved()
	best = int(doc["best"])
	pace = str(doc["pace"])
	reduced_motion = bool(doc["reduced_motion"])
	var saved: Variant = doc["game"]
	state = _new_run_state(pace) if saved == null else saved
	_build_ui()
	_render()
	_persist()


func _new_run_state(run_pace: String) -> Dictionary:
	return Rules.new_game(randi(), {"pace": run_pace})


## Replaces the whole state and clears Undo history (used by tests).
func load_state(next: Dictionary) -> void:
	state = next
	history.clear()
	_render()


func _label(value: String, px: int = 16, color: Color = INK) -> Label:
	var item := Label.new()
	item.text = value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", color)
	return item


func _button(title: String, cb: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = title
	button.accessibility_name = title
	button.custom_minimum_size = Vector2(0, 54)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 17)
	_style_button(button, ACCENT if primary else SURFACE_ALT, WHITE if primary else INK)
	button.pressed.connect(cb)
	return button


func _style_button(item: Button, bg: Color, ink: Color) -> void:
	var shape := StyleBoxFlat.new()
	shape.bg_color = bg
	shape.border_color = Color("#8A8170")
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(12)
	shape.shadow_color = Color(0, 0, 0, 0.2)
	shape.shadow_size = 3
	shape.shadow_offset = Vector2(0, 2)
	var hover := shape.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.06)
	var pressed := shape.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.08)
	pressed.shadow_size = 1
	item.add_theme_stylebox_override("normal", shape)
	item.add_theme_stylebox_override("hover", hover)
	item.add_theme_stylebox_override("pressed", pressed)
	item.add_theme_stylebox_override("disabled", shape)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Color("#B45309")
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(12)
	item.add_theme_stylebox_override("focus", focus)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		item.add_theme_color_override(mode, ink)


func _panel(bg: Color, radius: int = 16, pad: int = 12) -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = bg
	shape.set_corner_radius_all(radius)
	shape.set_content_margin_all(pad)
	return shape


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	return row


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = BG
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
	for kv in [["margin_left", 12], ["margin_right", 12], ["margin_top", 20], ["margin_bottom", 24]]:
		margin.add_theme_constant_override(kv[0], kv[1])
	var column := VBoxContainer.new()
	margin.add_child(column)
	column.add_theme_constant_override("separation", 12)
	column.add_child(_label("ATTENTION SPAN  /  A SLIDING MERGE PUZZLE", 16, ACCENT))
	column.add_child(_label("Turn noise into something that lasts.", 28))
	column.add_child(_label("Merge fleeting clips into longer work. Anything left to rot becomes a dead Doomscroll block.", 16))
	var stats := _row()
	score_label = _label("", 16)
	best_label = _label("", 16)
	moves_label = _label("", 16)
	for item in [score_label, best_label, moves_label]:
		item.autowrap_mode = TextServer.AUTOWRAP_OFF
		stats.add_child(item)
	column.add_child(stats)
	status_label = _label("", 16)
	column.add_child(status_label)
	board_frame = _build_board_frame()
	column.add_child(board_frame)
	over_panel = _build_over_panel()
	column.add_child(over_panel)
	column.add_child(_build_arrow_pad())
	var actions := _row()
	undo_button = _button("Undo", _undo)
	actions.add_child(undo_button)
	actions.add_child(_button("Restart", _ask_restart))
	column.add_child(actions)
	column.add_child(_build_pace_row())
	reduce_check = CheckButton.new()
	reduce_check.text = "Reduce motion"
	reduce_check.accessibility_name = "Reduce motion"
	reduce_check.custom_minimum_size = Vector2(0, 48)
	reduce_check.add_theme_font_size_override("font_size", 17)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		reduce_check.add_theme_color_override(mode, INK)
	reduce_check.button_pressed = reduced_motion
	reduce_check.toggled.connect(_on_reduce_toggled)
	column.add_child(reduce_check)
	column.add_child(_build_how_to())
	column.add_child(_label("No timer, no account, no ads, no network. Progress stays on this device.", 16, INK))
	_build_dialogs()


func _build_board_frame() -> PanelContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _panel(SURFACE, 16, 0))
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.gui_input.connect(_on_board_input)
	board_view = BoardView.new()
	board_view.build()
	frame.add_child(board_view)
	return frame


func _build_over_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel(SURFACE_ALT, 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	over_label = _label("", 17)
	box.add_child(over_label)
	box.add_child(_button("New run", _new_run_now, true))
	panel.visible = false
	return panel


func _build_arrow_pad() -> CenterContainer:
	var center := CenterContainer.new()
	var pad := GridContainer.new()
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 6)
	pad.add_theme_constant_override("v_separation", 6)
	center.add_child(pad)
	var layout: Array = [["", ""], ["up", "↑"], ["", ""], ["left", "←"], ["", ""], ["right", "→"],
		["", ""], ["down", "↓"], ["", ""]]
	for slot in layout:
		if str(slot[0]) == "":
			var gap := Control.new()
			gap.custom_minimum_size = ARROW_SIZE
			pad.add_child(gap)
			continue
		var dir: String = str(slot[0])
		var button := Button.new()
		button.text = str(slot[1])
		button.accessibility_name = "Swipe " + dir
		button.custom_minimum_size = ARROW_SIZE
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 24)
		_style_button(button, SURFACE_ALT, INK)
		button.pressed.connect(_move.bind(dir))
		pad.add_child(button)
		arrow_buttons.append(button)
	return center


func _build_pace_row() -> HBoxContainer:
	var row := _row()
	row.add_child(_label("Pace", 16))
	pace_option = OptionButton.new()
	pace_option.accessibility_name = "Pace"
	pace_option.custom_minimum_size = Vector2(0, 48)
	pace_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pace_option.add_theme_font_size_override("font_size", 17)
	pace_option.add_item("Standard: 4 moves", 0)
	pace_option.add_item("Gentle: 6 moves (default)", 1)
	pace_option.item_selected.connect(_on_pace_selected)
	row.add_child(pace_option)
	return row


func _build_how_to() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var toggle := _button("How to play", _toggle_how_to)
	box.add_child(toggle)
	how_panel = PanelContainer.new()
	how_panel.add_theme_stylebox_override("panel", _panel(SURFACE, 16))
	how_panel.add_child(_label(HOW_TO, 16))
	how_panel.visible = false
	box.add_child(how_panel)
	return box


func _build_dialogs() -> void:
	restart_dialog = ConfirmationDialog.new()
	restart_dialog.title = "Start a new run?"
	restart_dialog.dialog_text = "This run ends now. Your best score is kept."
	restart_dialog.ok_button_text = "New run"
	restart_dialog.confirmed.connect(_confirm_restart)
	add_child(restart_dialog)
	pace_dialog = ConfirmationDialog.new()
	pace_dialog.title = "Change pace?"
	pace_dialog.dialog_text = "This ends the current run and starts a new one at the new pace."
	pace_dialog.ok_button_text = "Change pace"
	pace_dialog.confirmed.connect(_confirm_pace)
	pace_dialog.canceled.connect(_cancel_pace)
	add_child(pace_dialog)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if restart_dialog.visible or pace_dialog.visible:
		return
	if KEY_MOVES.has(key.keycode):
		_move(str(KEY_MOVES[key.keycode]))
		get_viewport().set_input_as_handled()


func _on_board_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var click := event as InputEventMouseButton
	if click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		dragging = true
		drag_from = click.position
	elif dragging:
		dragging = false
		var dir: String = swipe_direction(click.position - drag_from)
		if dir != "":
			_move(dir)
	get_viewport().set_input_as_handled()


func _move(dir: String) -> void:
	var before: Array = state["board"]
	var result: Dictionary = Rules.apply_move(state, dir)
	if not bool(result["changed"]):
		_render()
		status_label.text = "That swipe changes nothing. Try another direction."
		return
	history.append(state)
	state = result["state"]
	var after: Array = state["board"]
	var changed: Array = []
	for i in after.size():
		if before[i] != after[i]:
			changed.append(i)
	best = maxi(best, int(state["score"]))
	_persist()
	_render()
	board_view.pulse(changed)


func _undo() -> void:
	if history.is_empty():
		return
	state = history.pop_back()
	_persist()
	_render()


func _ask_restart() -> void:
	restart_dialog.popup_centered(Vector2i(360, 220))


func _confirm_restart() -> void:
	_new_run_now()


func _new_run_now() -> void:
	history.clear()
	state = _new_run_state(pace)
	_persist()
	_render()


func _on_pace_selected(index: int) -> void:
	var wanted: String = str(PACE_KEYS[index])
	if wanted == pace:
		return
	pending_pace = wanted
	pace_dialog.dialog_text = "Start a new run at the %s pace? This run ends now." % \
		("Gentle" if wanted == "gentle" else "Standard")
	pace_dialog.popup_centered(Vector2i(360, 220))


func _confirm_pace() -> void:
	pace = pending_pace
	_new_run_now()


func _cancel_pace() -> void:
	_sync_pace_option()


func _on_reduce_toggled(on: bool) -> void:
	reduced_motion = on
	board_view.reduced_motion = on
	_persist()


func _toggle_how_to() -> void:
	how_panel.visible = not how_panel.visible


func _sync_pace_option() -> void:
	pace_option.select(PACE_KEYS.find(pace))


func _status_text(over: bool) -> String:
	if over:
		return "No swipe changes the board. Undo, or start a new run."
	if not Rules.aura_cells(state["board"]).is_empty():
		return "Focus tiles pause the countdown on the noise tiles beside them."
	return "Merge equal noise tiles. Unmerged noise rots into Doomscroll."


func _render() -> void:
	var over: bool = bool(state["over"])
	board_view.show_board(state["board"], str(state["pace"]))
	score_label.text = "Score %d" % int(state["score"])
	best_label.text = "Best %d" % best
	moves_label.text = "Moves %d" % int(state["moves"])
	over_panel.visible = over
	over_label.text = "Run over. Score %d, best %d." % [int(state["score"]), best]
	status_label.text = _status_text(over)
	undo_button.disabled = history.is_empty()
	for button in arrow_buttons:
		(button as Button).disabled = over
	_sync_pace_option()


func _persist() -> void:
	doc = {"version": Progress.VERSION, "best": best, "pace": pace,
		"reduced_motion": reduced_motion, "game": state}
	if not Progress.save(doc):
		push_warning(TITLE + " failed to save local progress.")
