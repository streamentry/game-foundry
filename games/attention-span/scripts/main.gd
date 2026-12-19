extends Control
## Attention Span (GF-109) touch-first prototype. Rules live in rules.gd, saving in
## progress.gd and the board drawing in board_view.gd. This file wires input, layout,
## dialogs and the QA hooks used by tools/qa_capture.gd and the iOS simulator check.
const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardView = preload("res://scripts/board_view.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const TITLE: String = "Attention Span"
const SWIPE_MIN: float = 40.0
const SWIPE_LENGTH: float = 140.0
const SWIPE_STEPS: int = 7
const AUTOPLAY_CAP: int = 200
const AUTOPLAY_STEP: float = 0.3
const AUTOPLAY_MARKER: String = "user://qa_autoplay_done.txt"
const QA_SEED: int = 20261129
## Four arrows and three action buttons share the 390 px column in one row at 100%.
const BOARD_PAD: int = 4
const ARROW_WIDTH: float = 88.0
const ACTION_WIDTH: float = 118.0
const PACE_KEYS: Array = ["standard", "gentle"]
const TEXT_SCALES: Array = [1.0, 1.25, 1.5]
const ARROW_WORDS: Dictionary = {"left": "Left", "up": "Up", "down": "Down", "right": "Right"}
const KEY_MOVES: Dictionary = {KEY_LEFT: "left", KEY_A: "left", KEY_RIGHT: "right",
	KEY_D: "right", KEY_UP: "up", KEY_W: "up", KEY_DOWN: "down", KEY_S: "down"}
const Palette = preload("res://scripts/palette.gd")
const RESET_NOTICE: String = "Saved progress could not be read, so this device starts fresh. Your best score was reset."
const DAILY_NOTICE: String = "Today's board is the same for everyone on this date."
const HOW_TO: String = "Slide every tile with a swipe, an arrow button, or the arrow keys / W A S D. " \
	+ "Two equal noise tiles (Clip, Meme, Hot Take) merge into the next tier. " \
	+ "Noise counts down each move that changes the board. A tile that reaches zero rots into " \
	+ "a dead Doomscroll block that never moves again. " \
	+ "A focus tile (Essay and above) pauses the countdown on the noise tiles beside it, and " \
	+ "making one clears the Doomscroll next to it for points. " \
	+ "The run ends when no swipe changes the board. Undo is unlimited. " \
	+ "Gentle pace (the default) gives noise 6 moves; Standard gives 4. " \
	+ "Text size scales every label. No timer, no account, no ads. " \
	+ "Progress stays on this device. Sends anonymous usage statistics (you can switch this off under Reduce motion)."

var state: Dictionary = {}
var history: Array = []
var doc: Dictionary = {}
var best: int = 0
var pace: String = Rules.DEFAULT_PACE
var reduced_motion: bool = false
var high_contrast: bool = false
## Palette in use, from palette.gd. Re-read whenever high_contrast changes.
var pal: Dictionary = Palette.for_mode(false)
## One calm sentence shown in the status line until the next move, undo or new run.
var notice: String = ""
var text_scale: float = 1.0
var pending_pace: String = Rules.DEFAULT_PACE
var cursor: int = 0
var autoplay_made: int = -1
var ui: Control
var scroll: ScrollContainer
var page: MarginContainer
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
var text_option: OptionButton
var reduce_check: CheckButton
var how_panel: PanelContainer
var restart_dialog: ConfirmationDialog
var contrast_check: CheckButton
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


## Debug-only autoplay length from QA_AUTOPLAY. Zero when unset, invalid or not positive.
static func autoplay_moves() -> int:
	var raw: String = OS.get_environment("QA_AUTOPLAY").strip_edges()
	if not raw.is_valid_int():
		return 0
	return clampi(raw.to_int(), 0, AUTOPLAY_CAP)


## Events for one swipe of SWIPE_LENGTH px starting at a window position: a touch
## press, drags and release. With emulate_mouse the same gesture is sent as the mouse
## events a device emulates from touch instead.
static func swipe_events(start: Vector2, dir: String, emulate_mouse: bool = false) -> Array:
	var delta: Vector2 = Vector2.ZERO
	match dir:
		"left":
			delta = Vector2(-SWIPE_LENGTH, 0)
		"right":
			delta = Vector2(SWIPE_LENGTH, 0)
		"up":
			delta = Vector2(0, -SWIPE_LENGTH)
		_:
			delta = Vector2(0, SWIPE_LENGTH)
	var out: Array = []
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.pressed = true
	down.position = start
	out.append(down)
	var previous: Vector2 = start
	for i in range(1, SWIPE_STEPS + 1):
		var at: Vector2 = start + delta * float(i) / float(SWIPE_STEPS)
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = at
		drag.relative = at - previous
		previous = at
		out.append(drag)
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.pressed = false
	up.position = previous
	out.append(up)
	if emulate_mouse:
		out = _with_mouse(out, start, previous)
	return out


static func _with_mouse(touch_events: Array, start: Vector2, end: Vector2) -> Array:
	var out: Array = []
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = start
	out.append(press)
	for ev in touch_events:
		if ev is InputEventScreenDrag:
			var motion := InputEventMouseMotion.new()
			motion.position = (ev as InputEventScreenDrag).position
			motion.relative = (ev as InputEventScreenDrag).relative
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			out.append(motion)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = end
	out.append(release)
	return out


func _ready() -> void:
	var loaded: Dictionary = Progress.load_result()
	doc = loaded["doc"]
	best = int(doc["best"])
	pace = str(doc["pace"])
	reduced_motion = bool(doc["reduced_motion"])
	high_contrast = bool(doc["high_contrast"])
	pal = Palette.for_mode(high_contrast)
	if bool(loaded["reset"]):
		notice = RESET_NOTICE
	text_scale = float(doc["text_scale"])
	var saved: Variant = doc["game"]
	state = _new_run_state(pace) if saved == null else saved
	_build_ui()
	_render()
	_persist()
	var moves: int = autoplay_moves()
	if OS.is_debug_build() and moves > 0:
		_run_autoplay(moves)


func _new_run_state(run_pace: String) -> Dictionary:
	return Rules.new_game(randi(), {"pace": run_pace})


## Replaces the whole state and clears Undo history (used by tests).
func load_state(next: Dictionary) -> void:
	state = next
	history.clear()
	_render()


func _px(base: int) -> int:
	return roundi(base * text_scale)


func _label(value: String, px: int = 16, color: Variant = null) -> Label:
	var item := Label.new()
	item.text = value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", _px(px))
	item.add_theme_color_override("font_color", pal["ink"] if color == null else color)
	return item


func _button(title: String, cb: Callable, primary: bool = false, spoken: String = "") -> Button:
	var button := Button.new()
	button.text = title
	button.accessibility_name = spoken if spoken != "" else title
	button.custom_minimum_size = Vector2(ACTION_WIDTH, 54)
	button.add_theme_font_size_override("font_size", _px(17))
	_style_button(button, pal["accent"] if primary else pal["surface_alt"], pal["accent_ink"] if primary else pal["ink"])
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


func _select(bg_color: Color, width: int = 0) -> OptionButton:
	var option := OptionButton.new()
	option.custom_minimum_size = Vector2(0, 48)
	option.add_theme_font_size_override("font_size", _px(17))
	option.get_popup().add_theme_font_size_override("font_size", _px(17))
	_style_button(option, bg_color, pal["ink"])
	return option


func _panel(bg: Color, radius: int = 16, pad: int = 12) -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = bg
	shape.set_corner_radius_all(radius)
	shape.set_content_margin_all(pad)
	return shape


func _row() -> HFlowContainer:
	## Wraps to a second line instead of overflowing when text scale grows.
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	return row


func _build_ui() -> void:
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ui)
	var background := ColorRect.new()
	background.color = pal["bg"]
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll = ScrollContainer.new()
	ui.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page = MarginContainer.new()
	scroll.add_child(page)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for kv in [["margin_left", 12], ["margin_right", 12], ["margin_top", 8], ["margin_bottom", 8]]:
		page.add_theme_constant_override(kv[0], kv[1])
	var column := VBoxContainer.new()
	page.add_child(column)
	column.add_theme_constant_override("separation", 5)
	column.add_child(_label("Attention Span", 28))
	column.add_child(_label("Turn noise into lasting work.", 16, pal["accent_text"]))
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
	column.add_child(_build_arrow_row())
	column.add_child(_build_action_row())
	column.add_child(_build_settings_row())
	reduce_check = CheckButton.new()
	reduce_check.text = "Reduce motion"
	reduce_check.accessibility_name = "Reduce motion"
	reduce_check.custom_minimum_size = Vector2(0, 48)
	reduce_check.add_theme_font_size_override("font_size", _px(17))
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		reduce_check.add_theme_color_override(mode, pal["ink"])
	reduce_check.button_pressed = reduced_motion
	reduce_check.toggled.connect(_on_reduce_toggled)
	contrast_check = _check("High contrast", high_contrast, _on_contrast_toggled)
	## Both switches share one wrapping row, so the column stays inside the phone budget.
	var switches := _row()
	switches.add_child(reduce_check)
	switches.add_child(contrast_check)
	column.add_child(switches)
	## The usage switch wraps a long label, so it takes its own line under the row.
	var share := Telemetry.switch_after(contrast_check)
	if share != null:
		share.reparent(column)
	how_panel = _build_how_to()
	column.add_child(how_panel)
	_build_dialogs()


func _build_board_frame() -> PanelContainer:
	var frame := PanelContainer.new()
	## Equal inner padding on all four sides, so no tile touches the frame edge.
	frame.add_theme_stylebox_override("panel", _panel(pal["surface"], 16, BOARD_PAD))
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.gui_input.connect(_on_board_input)
	board_view = BoardView.new()
	board_view.font_scale = text_scale
	board_view.set_palette(high_contrast)
	board_view.build()
	frame.add_child(board_view)
	return frame


func _build_over_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel(pal["surface_alt"], 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	over_label = _label("", 17)
	box.add_child(over_label)
	box.add_child(_button("New run", _new_run_now, true, "Start a new run"))
	box.add_child(_button("Today's board", _confirm_today, false, "Start today's board"))
	panel.visible = false
	return panel


func _build_arrow_row() -> HFlowContainer:
	var row := _row()
	for dir in ["left", "up", "down", "right"]:
		var button := Button.new()
		button.text = str(ARROW_WORDS[dir])
		button.accessibility_name = "Swipe " + dir
		button.custom_minimum_size = Vector2(ARROW_WIDTH, 54)
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", _px(17))
		_style_button(button, pal["surface_alt"], pal["ink"])
		button.pressed.connect(_move.bind(dir))
		row.add_child(button)
		arrow_buttons.append(button)
	return row


func _build_action_row() -> HFlowContainer:
	var actions := _row()
	undo_button = _button("Undo", _undo, false, "Undo last move")
	actions.add_child(undo_button)
	actions.add_child(_button("Restart", _ask_restart, false, "Restart run"))
	actions.add_child(_button("How to play", _toggle_how_to, false, "How to play"))

	return actions


func _build_settings_row() -> HFlowContainer:
	var row := _row()
	pace_option = _select(pal["surface_alt"])
	pace_option.accessibility_name = "Pace"
	pace_option.add_item("Standard: 4 moves", 0)
	pace_option.add_item("Gentle: 6 moves", 1)
	pace_option.item_selected.connect(_on_pace_selected)
	row.add_child(pace_option)
	text_option = _select(pal["surface_alt"])
	text_option.accessibility_name = "Text size"
	text_option.add_item("Text 100%", 0)
	text_option.add_item("Text 125%", 1)
	text_option.add_item("Text 150%", 2)
	text_option.item_selected.connect(_on_text_selected)
	row.add_child(text_option)
	return row


func _build_how_to() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel(pal["surface"], 16))
	panel.add_child(_label(HOW_TO, 16))
	panel.visible = false
	return panel


func _build_dialogs() -> void:
	restart_dialog = ConfirmationDialog.new()
	restart_dialog.title = "Start a new run?"
	restart_dialog.dialog_text = "This run ends now. Your best score is kept. Today's board is the same for everyone on this date."
	restart_dialog.ok_button_text = "New run"
	restart_dialog.confirmed.connect(_confirm_restart)
	restart_dialog.add_button("Today's board", false, "today")
	restart_dialog.custom_action.connect(_on_restart_action)
	ui.add_child(restart_dialog)
	pace_dialog = ConfirmationDialog.new()
	pace_dialog.title = "Change pace?"
	pace_dialog.dialog_text = "This ends the current run and starts a new one at the new pace."
	pace_dialog.ok_button_text = "Change pace"
	pace_dialog.confirmed.connect(_confirm_pace)
	pace_dialog.canceled.connect(_cancel_pace)
	ui.add_child(pace_dialog)


## Rebuilds the whole screen so every font size and tile size follows the text scale.
func _rebuild_ui() -> void:
	if ui != null:
		remove_child(ui)
		ui.queue_free()
	arrow_buttons.clear()
	_build_ui()
	_render()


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


## Board touch and mouse input. Every touch or drag that reaches the board is handled
## here, so the root ScrollContainer never scrolls from a board gesture.
func _on_board_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_begin_drag(touch.position)
		else:
			_end_drag(touch.position)
	elif event is InputEventScreenDrag:
		pass
	elif event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index != MOUSE_BUTTON_LEFT:
			return
		if click.pressed:
			_begin_drag(click.position)
		else:
			_end_drag(click.position)
	else:
		return
	get_viewport().set_input_as_handled()


func _begin_drag(at: Vector2) -> void:
	dragging = true
	drag_from = at


func _end_drag(at: Vector2) -> void:
	if not dragging:
		return
	dragging = false
	var dir: String = swipe_direction(at - drag_from)
	if dir != "":
		_move(dir)


func _move(dir: String) -> void:
	notice = ""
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
	## Noise a new focus tile has just paused gets the same pulse, so the rule is seen.
	for i in Rules.newly_paused(before, after):
		if not changed.has(i):
			changed.append(i)
	best = maxi(best, int(state["score"]))
	_persist()
	_render()
	board_view.pulse(changed)


func _undo() -> void:
	notice = ""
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
	notice = ""
	history.clear()
	state = _new_run_state(pace)
	_persist()
	_render()


## The extra button in the Restart dialog starts Today's board instead of a random run.
func _on_restart_action(action: StringName) -> void:
	if action == &"today":
		restart_dialog.hide()
		_confirm_today()


## Today's board: the same seed for everyone on this local date. Reached from the Restart
## dialog (which asks first) or from the run-over panel (nothing left to lose).
func _confirm_today() -> void:
	var today: Dictionary = Time.get_date_dict_from_system()
	history.clear()
	state = Rules.new_game(Rules.daily_seed(int(today["year"]), int(today["month"]), int(today["day"])), {"pace": pace})
	notice = DAILY_NOTICE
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


func _on_text_selected(index: int) -> void:
	_apply_text_scale(float(TEXT_SCALES[index]))


## Shared by the Text size control and qa_set_text_scale. Unknown values become 100%.
func _apply_text_scale(value: float) -> void:
	text_scale = Progress.text_scale_from(value)
	_persist()
	_rebuild_ui()


func _on_contrast_toggled(on: bool) -> void:
	high_contrast = on
	pal = Palette.for_mode(on)
	_persist()
	_rebuild_ui()


func _check(title: String, on: bool, cb: Callable) -> CheckButton:
	var check := CheckButton.new()
	check.text = title
	check.accessibility_name = title
	check.custom_minimum_size = Vector2(0, 48)
	check.add_theme_font_size_override("font_size", _px(17))
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		check.add_theme_color_override(mode, pal["ink"])
	check.button_pressed = on
	check.toggled.connect(cb)
	return check


func _on_reduce_toggled(on: bool) -> void:
	reduced_motion = on
	board_view.reduced_motion = on
	_persist()


func _toggle_how_to() -> void:
	how_panel.visible = not how_panel.visible


func _sync_pace_option() -> void:
	pace_option.select(PACE_KEYS.find(pace))
	text_option.select(TEXT_SCALES.find(text_scale))


func _status_text(over: bool) -> String:
	if notice != "":
		return notice
	if over:
		return "No swipe changes the board. Undo or restart."
	if not Rules.aura_cells(state["board"]).is_empty():
		return "Focus tiles pause the noise beside them."
	return "Merge equal noise. Unmerged noise rots."


func _render() -> void:
	if ui == null:
		return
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
		"reduced_motion": reduced_motion, "high_contrast": high_contrast, "text_scale": text_scale, "game": state}
	if not Progress.save(doc):
		push_warning(TITLE + " failed to save local progress.")


## QA hook: a fresh deterministic run with this seed at the current pace. Like New run,
## it keeps the saved best score and settings.
func qa_reset(seed_value: int) -> void:
	history.clear()
	cursor = 0
	state = Rules.new_game(seed_value, {"pace": pace})
	_persist()
	_render()


## QA hook: same path as the Text size control.
func qa_set_text_scale(value: float) -> void:
	_apply_text_scale(value)


## QA hook: n changing moves through the normal move path, stopping at game over.
func qa_play_moves(n: int) -> void:
	var made: int = 0
	while made < n:
		var dir: String = _next_changing_direction()
		if dir == "":
			break
		_move(dir)
		made += 1


## First direction, from the rotating cursor, that changes the board. Empty when none does.
func _next_changing_direction() -> String:
	var count: int = Rules.DIRECTIONS.size()
	for k in count:
		var index: int = (cursor + k) % count
		if bool(Rules.apply_move(state, Rules.DIRECTIONS[index])["changed"]):
			cursor = (index + 1) % count
			return str(Rules.DIRECTIONS[index])
	return ""


## Debug-only autoplay: real touch events over the board, one changing swipe at a time.
## When a run ends early it starts the next seed, so exactly n changing moves are made.
func _run_autoplay(n: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var runs: int = 0
	qa_reset(QA_SEED)
	var made: int = 0
	while made < n:
		await get_tree().create_timer(AUTOPLAY_STEP).timeout
		if bool(state["over"]):
			runs += 1
			qa_reset(QA_SEED + runs)
		var dir: String = _next_changing_direction()
		if dir == "":
			break
		var before: int = int(state["moves"])
		_inject_swipe(dir)
		await get_tree().process_frame
		await get_tree().process_frame
		if int(state["moves"]) != before + 1:
			break
		made += 1
	autoplay_made = made
	print("QA_AUTOPLAY_DONE moves=%d" % made)
	var file := FileAccess.open(AUTOPLAY_MARKER, FileAccess.WRITE)
	if file != null:
		file.store_string("moves=%d" % made)
		file.close()


func _inject_swipe(dir: String) -> void:
	var xf: Transform2D = get_viewport().get_final_transform()
	var start: Vector2 = xf * board_frame.get_global_rect().get_center()
	for ev in swipe_events(start, dir):
		Input.parse_input_event(ev)
