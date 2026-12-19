extends Control
## Heat Run screen: builds the layout in code and routes input to the pure rules.
const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardView = preload("res://scripts/board_view.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

## Order used by the QA helpers and the debug autoplay when looking for a move.
const SWIPE_ORDER: Array = ["left", "up", "right", "down"]
const QA_SEED: int = 20261129
const AUTOPLAY_STEP_SECONDS: float = 0.3
const AUTOPLAY_SWIPE_PX: float = 140.0
const AUTOPLAY_DRAG_STEPS: int = 6
## A new best job at this tier or above is celebrated ("New job").
const CELEBRATE_TIER: int = 3

## First-run coach lines, shown in brass while the coach step is below Progress.COACH_DONE.
const COACH_LINES: Array = [
	"Swipe the board or tap an arrow to slide every job.",
	"Two equal jobs merge into the next one up. Make a merge.",
	"Big jobs raise Heat. At 5 Heat a Patrol rolls in and moves against your swipe.",
]
## Shown once on the first screen after a save could not be read.
const RECOVERED_LINE: String = "Your saved run could not be read, so a new run has started."

var data: Dictionary = {}
var game: Dictionary = {}
var text_scale: float = 1.0
var board: BoardView
var score_label: Label
var heat_label: Label
var heat_pips: Array = []
var best_label: Label
var status_label: Label
var hint_button: Button
## Arrow outlined by the last hint, and the stylebox it replaced.
var hinted_dir: String = ""
var _hint_original: StyleBox = null
var undo_button: Button
var reduce_check: CheckButton
var text_buttons: Dictionary = {}
var pad: Dictionary = {}
var how_root: Control
var over_root: Control
var over_label: Label
var confirm: ConfirmationDialog
var autoplay_running: bool = false
var autoplay_made: int = 0
var _shown: Array = []
## True after qa_reset: QA runs never write the player's save file.
var _qa_session: bool = false


func _ready() -> void:
	data = Progress.load_saved(_new_seed())
	var recovered: bool = bool(data.get("recovered", false))
	data.erase("recovered")
	game = data["game"]
	text_scale = float(data["text_scale"])
	_build_ui()
	_refresh(false)
	if recovered:
		_show_status(RECOVERED_LINE, Catalog.INK)
	_start_debug_autoplay()


## Public entry for swipes, arrows and keys. Returns true when the board moved.
func apply_direction(dir: String) -> bool:
	if _overlay_open():
		return false
	var next: Dictionary = Rules.apply_move(game, {"dir": dir})
	if not Rules.changed(game, next):
		board.nudge()
		_show_status("Nothing can slide %s. Try another way." % dir, Catalog.INK)
		return false
	var score_before: int = int(game["score"])
	game = next
	_clear_hint()
	_advance_coach(score_before)
	var job_line: String = _record_job()
	_commit()
	_refresh(true)
	if job_line != "" and coach_step() >= Progress.COACH_DONE:
		_show_status("%s %s" % [str(game["note"]), job_line], Catalog.INK)
	return true


## Raises the saved best job when the board now holds a higher tier. A new best
## at CELEBRATE_TIER or above shows the ribbon and returns the status sentence.
## Only moves call this: undo, restart and QA resets never celebrate.
func _record_job() -> String:
	var top: int = Rules.max_tier(game["cells"])
	if top <= int(data["best_tier"]):
		return ""
	data["best_tier"] = top
	if top < CELEBRATE_TIER:
		return ""
	var job_name: String = Catalog.name_of(top)
	board.celebrate("New job: %s" % job_name)
	return "New job: %s." % job_name


## First-run coach step: 0 to 2 still teaching, Progress.COACH_DONE when finished.
func coach_step() -> int:
	return int(data["coach_step"])


## Moves the coach on after a real move. One move advances it at most one step.
## Nothing moves it back: undo leaves the step alone.
func _advance_coach(score_before: int) -> void:
	var step: int = coach_step()
	if step == 0:
		data["coach_step"] = 1
	elif step == 1 and int(game["score"]) > score_before:
		data["coach_step"] = 2
	elif step == 2:
		data["coach_step"] = Progress.COACH_DONE


func undo_last() -> void:
	if (game["history"] as Array).is_empty():
		return
	game = Rules.undo(game)
	_clear_hint()
	_commit()
	_refresh(false)


func restart_run() -> void:
	game = Rules.new_game(_new_seed(), {})
	_clear_hint()
	_shown = []
	_commit()
	_refresh(false)


## QA hook: a fresh deterministic run. It keeps the saved best and settings in
## memory and never writes the save file for the rest of this screen's life.
func qa_reset(seed_value: int) -> void:
	_qa_session = true
	how_root.visible = false
	confirm.hide()
	## QA captures look like normal play, so the coach is finished in memory only.
	data["coach_step"] = Progress.COACH_DONE
	## The top tier as the best means no QA move can set a new record, so no ribbon.
	data["best_tier"] = Rules.MAX_TIER
	game = Rules.new_game(seed_value, {})
	_clear_hint()
	_shown = []
	_refresh(false)


## QA hook: the same path as the Text size buttons.
func qa_set_text_scale(value: float) -> void:
	set_text_scale(value)


## QA hook: n changing moves through the normal move path. Stops at game over.
func qa_play_moves(n: int) -> void:
	var made: int = 0
	while made < n and not bool(game["over"]):
		var dir: String = _changing_direction()
		if dir == "" or not apply_direction(dir):
			break
		made += 1


## Sets the text size, saves it with the other settings and rebuilds the screen.
func set_text_scale(value: float) -> void:
	if not Catalog.valid_scale(value):
		return
	text_scale = value
	data["text_scale"] = value
	_persist()
	_rebuild_ui()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo or _overlay_open():
		return
	var dir: String = _direction_for_key(key.keycode)
	if dir == "":
		return
	get_viewport().set_input_as_handled()
	apply_direction(dir)


static func _direction_for_key(code: int) -> String:
	match code:
		KEY_UP, KEY_W:
			return "up"
		KEY_DOWN, KEY_S:
			return "down"
		KEY_LEFT, KEY_A:
			return "left"
		KEY_RIGHT, KEY_D:
			return "right"
	return ""


static func _new_seed() -> int:
	return randi() & Rules.SEED_MASK


func _overlay_open() -> bool:
	return how_root.visible or over_root.visible or confirm.visible


func _changing_direction() -> String:
	for dir in SWIPE_ORDER:
		if Rules.changed(game, Rules.apply_move(game, {"dir": dir})):
			return dir
	return ""


## Hint button: names the safest slide and outlines its arrow. Returns that
## direction, or "" when an overlay is open. Never changes the run or the save.
func show_hint() -> String:
	if _overlay_open():
		return ""
	var suggestion: Dictionary = Rules.suggest_move(game)
	var dir: String = str(suggestion["dir"])
	if dir == "":
		_show_status("No slide can move a tile.", Catalog.INK)
		return ""
	_clear_hint()
	_show_status(str(suggestion["reason"]), Catalog.INK)
	_outline_arrow(dir)
	hinted_dir = dir
	return dir


func _outline_arrow(dir: String) -> void:
	var arrow: Button = pad[dir]
	_hint_original = arrow.get_theme_stylebox("normal")
	var outlined: StyleBoxFlat = (_hint_original as StyleBoxFlat).duplicate() as StyleBoxFlat
	outlined.border_color = Catalog.BRASS
	outlined.set_border_width_all(3)
	arrow.add_theme_stylebox_override("normal", outlined)


## Puts back the outlined arrow's own stylebox. Safe when nothing is outlined.
func _clear_hint() -> void:
	if hinted_dir != "" and _hint_original != null and pad.has(hinted_dir):
		(pad[hinted_dir] as Button).add_theme_stylebox_override("normal", _hint_original)
	hinted_dir = ""
	_hint_original = null


func _commit() -> void:
	data["game"] = game
	data["best"] = maxi(int(data["best"]), int(game["score"]))
	if not _persist():
		push_warning("Heat Run could not save this run on the device.")


## Writes the save unless this is a QA session.
func _persist() -> bool:
	return true if _qa_session else Progress.save(data)


## Sets the status line text and colour together. Brass marks the coach lines.
func _show_status(text_value: String, color: Color) -> void:
	status_label.text = text_value
	status_label.add_theme_color_override("font_color", color)


func _px(base: int) -> int:
	return Catalog.px(base, text_scale)


func _refresh(animate: bool) -> void:
	var heat: int = int(game["heat"])
	score_label.text = "Score %d" % int(game["score"])
	heat_label.text = "Heat %d of %d" % [heat, Rules.HEAT_LIMIT]
	for i in range(heat_pips.size()):
		var pip: ColorRect = heat_pips[i]
		pip.color = Catalog.heat_color(heat) if i < heat else Catalog.PIP_OFF
	best_label.text = "Best %d" % int(data["best"])
	var cells: Array = game["cells"]
	var motion_on: bool = bool(data["reduce_motion"])
	board.reduce_motion = motion_on
	board.render(cells, _shown, animate and not motion_on)
	_shown = cells.duplicate()
	var step: int = coach_step()
	if step < Progress.COACH_DONE:
		_show_status(COACH_LINES[step], Catalog.BRASS)
	else:
		_show_status(str(game["note"]), Catalog.INK)
	undo_button.disabled = (game["history"] as Array).is_empty()
	reduce_check.set_pressed_no_signal(motion_on)
	for value in text_buttons:
		(text_buttons[value] as Button).set_pressed_no_signal(absf(float(value) - text_scale) < 0.001)
	over_label.text = _over_text()
	over_root.visible = bool(game["over"])


## Run-over card text. The job lines appear only once a job exists.
func _over_text() -> String:
	var text_value: String = "No slide can move a tile.\nScore %d. Best %d." % [int(game["score"]), int(data["best"])]
	var top: int = Rules.max_tier(game["cells"])
	if top >= 1:
		text_value += "\nBiggest job on the board: %s." % Catalog.name_of(top)
	if int(data["best_tier"]) >= 1:
		text_value += "\nBest job ever: %s." % Catalog.name_of(int(data["best_tier"]))
	return text_value


func _toggle_motion(on: bool) -> void:
	data["reduce_motion"] = on
	board.reduce_motion = on
	_persist()


func _rebuild_ui() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	heat_pips = []
	pad = {}
	hinted_dir = ""
	_hint_original = null
	text_buttons = {}
	_build_ui()
	_refresh(false)


func _build_ui() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = Catalog.BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll: ScrollContainer = ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin: MarginContainer = MarginContainer.new()
	scroll.add_child(margin)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for kv in [["margin_left", 16], ["margin_right", 16], ["margin_top", 8], ["margin_bottom", 8]]:
		margin.add_theme_constant_override(kv[0], kv[1])
	var column: VBoxContainer = VBoxContainer.new()
	margin.add_child(column)
	column.add_theme_constant_override("separation", 4)
	column.add_child(_label("Heat Run", _px(30), Catalog.INK, false))
	column.add_child(_score_row())
	board = BoardView.new()
	board.build(text_scale)
	board.swipe_requested.connect(apply_direction)
	column.add_child(board)
	status_label = _label("", _px(16), Catalog.INK)
	status_label.custom_minimum_size = Vector2(0, 44.0 * text_scale)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var status_row: HBoxContainer = HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 8)
	status_row.add_child(status_label)
	hint_button = _button("Hint", show_hint)
	hint_button.custom_minimum_size = Vector2(72, 48 * text_scale)
	hint_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hint_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_button.accessibility_name = "Suggest a move"
	status_row.add_child(hint_button)
	column.add_child(status_row)
	column.add_child(_controls_row())
	column.add_child(_text_size_row())
	column.add_child(_footer_row())
	## The usage switch wraps a long label, so it takes its own line under the footer.
	var share: BaseButton = Telemetry.switch_after(reduce_check)
	if share != null:
		share.reparent(column)
	_build_how_panel()
	_build_over_panel()
	confirm = ConfirmationDialog.new()
	confirm.title = "Restart this run?"
	confirm.dialog_text = "Your current run ends. Your best score stays saved."
	confirm.ok_button_text = "Restart run"
	confirm.cancel_button_text = "Keep playing"
	confirm.confirmed.connect(restart_run)
	confirm.get_ok_button().accessibility_name = "Restart run"
	confirm.get_cancel_button().accessibility_name = "Keep playing"
	add_child(confirm)


## Stacked above 100% text so no row is wider than the screen.
func _score_row() -> BoxContainer:
	score_label = _label("", _px(18), Catalog.INK, false)
	var right: HBoxContainer = HBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	heat_label = _label("", _px(18), Catalog.INK, false)
	right.add_child(heat_label)
	var pips: HBoxContainer = HBoxContainer.new()
	pips.add_theme_constant_override("separation", 4)
	for i in range(Rules.HEAT_LIMIT):
		var pip: ColorRect = ColorRect.new()
		pip.custom_minimum_size = Vector2(14, 14)
		pip.color = Catalog.PIP_OFF
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.add_child(pip)
		heat_pips.append(pip)
	right.add_child(pips)
	return _row([score_label, null, right], text_scale > 1.0, 8)


func _row(items: Array, stacked: bool, sep: int) -> BoxContainer:
	var box: BoxContainer = VBoxContainer.new() if stacked else HBoxContainer.new()
	box.add_theme_constant_override("separation", sep)
	for item in items:
		if item == null:
			var spacer: Control = Control.new()
			spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.add_child(spacer)
		else:
			box.add_child(item)
	return box


## Arrow pad beside the side buttons at 100% text. At larger text the side
## buttons drop below the pad so nothing is pushed off the right edge.
func _controls_row() -> BoxContainer:
	var stacked: bool = text_scale > 1.0
	var row: BoxContainer = VBoxContainer.new() if stacked else HBoxContainer.new()
	row.add_theme_constant_override("separation", 8 if stacked else 12)
	var arrows: GridContainer = GridContainer.new()
	arrows.columns = 3
	arrows.add_theme_constant_override("h_separation", 6)
	arrows.add_theme_constant_override("v_separation", 6)
	if stacked:
		arrows.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var layout: Array = [["", ""], ["Up", "up"], ["", ""], ["Left", "left"], ["", ""],
		["Right", "right"], ["", ""], ["Down", "down"], ["", ""]]
	for item in layout:
		if str(item[1]) == "":
			var gap: Control = Control.new()
			gap.custom_minimum_size = Vector2(68, 50 * text_scale)
			arrows.add_child(gap)
			continue
		var direction: String = str(item[1])
		var arrow: Button = _button(str(item[0]), apply_direction.bind(direction))
		arrow.custom_minimum_size = Vector2(68, 50 * text_scale)
		arrow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if stacked else Control.SIZE_FILL
		arrow.accessibility_name = "Slide %s" % direction
		pad[direction] = arrow
		arrows.add_child(arrow)
	row.add_child(arrows)
	var side: VBoxContainer = VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 6)
	undo_button = _button("Undo", undo_last)
	undo_button.accessibility_name = "Undo last move"
	side.add_child(undo_button)
	side.add_child(_named(_button("Restart", confirm_restart), "Restart run"))
	side.add_child(_named(_button("How to play", _show_how.bind(true)), "How to play"))
	row.add_child(side)
	return row


func _text_size_row() -> BoxContainer:
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	buttons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for value in Catalog.TEXT_SCALES:
		var percent: int = roundi(float(value) * 100.0)
		var option: Button = _button("%d%%" % percent, set_text_scale.bind(float(value)))
		option.toggle_mode = true
		option.custom_minimum_size = Vector2(0, 50 * text_scale)
		option.accessibility_name = "Text size %d percent" % percent
		_style_selected(option)
		text_buttons[value] = option
		buttons.add_child(option)
	return _row([_label("Text size", _px(16), Catalog.MUTED, false), buttons], text_scale > 1.0, 6)


func _footer_row() -> BoxContainer:
	best_label = _label("", _px(16), Catalog.MUTED, false)
	reduce_check = CheckButton.new()
	reduce_check.text = "Reduce motion"
	reduce_check.accessibility_name = "Reduce motion"
	reduce_check.custom_minimum_size = Vector2(0, 48 * text_scale)
	reduce_check.add_theme_font_size_override("font_size", _px(16))
	reduce_check.add_theme_color_override("font_color", Catalog.INK)
	reduce_check.add_theme_color_override("font_hover_color", Catalog.INK)
	reduce_check.toggled.connect(_toggle_motion)
	return _row([best_label, null, reduce_check], text_scale > 1.0, 12)


func confirm_restart() -> void:
	confirm.popup_centered(Vector2i(360, 200))


func _build_how_panel() -> void:
	var body: Label = _label("", _px(16), Catalog.INK)
	body.text = ("Slide every job with a swipe on the board or the arrows. Two equal jobs merge into the next one up.\n"
		+ "Merges at Boost Car and above add Heat. At 5 Heat a Patrol car rolls into an empty square.\n"
		+ "Patrols move the opposite way to your swipe. A Patrol that reaches a job busts it two levels; level 1 and 2 jobs are removed.\n"
		+ "Drive a Getaway Car into a Patrol and both are removed. A Driver and a Planner that meet form a Crew, which clears every Patrol in its row.\n"
		+ "Heat cools by 1 after 8 quiet moves in a row. The run ends when no swipe can move anything.\n"
		+ "Undo is unlimited. Nothing here is timed.")
	how_root = _overlay("How to play", body, [["Got it", _show_how.bind(false)]], 240.0)


func _build_over_panel() -> void:
	over_label = _label("", _px(18), Catalog.INK)
	over_root = _overlay("Run over", over_label, [["Undo last move", undo_last], ["New run", confirm_restart]], 0.0)


func _show_how(on: bool) -> void:
	how_root.visible = on


## Full-screen dimmer with a centred card. actions: Array of [text, Callable].
## body_height is the scrollable body's minimum height (0 for short text).
func _overlay(title: String, body: Control, actions: Array, body_height: float) -> Control:
	var root: Control = Control.new()
	root.visible = false
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dimmer: ColorRect = ColorRect.new()
	dimmer.color = Color(0, 0, 0, 0.6)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dimmer)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center: CenterContainer = CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(340, 0)
	var shape: StyleBoxFlat = StyleBoxFlat.new()
	shape.bg_color = Catalog.PANEL
	shape.border_color = Catalog.BRASS
	shape.set_border_width_all(2)
	shape.set_corner_radius_all(16)
	shape.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", shape)
	center.add_child(card)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	column.add_child(_label(title, _px(22), Catalog.BRASS))
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if body_height <= 0.0:
		column.add_child(body)
	else:
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0, body_height)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		column.add_child(scroll)
		scroll.add_child(body)
	for action in actions:
		column.add_child(_button(str(action[0]), action[1]))
	return root


func _label(text_value: String, px: int, color: Color, wrap: bool = true) -> Label:
	var label: Label = Label.new()
	label.text = text_value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	return label


func _named(button: Button, accessible: String) -> Button:
	button.accessibility_name = accessible
	return button


func _button(title: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = title
	button.accessibility_name = title
	button.custom_minimum_size = Vector2(0, 50 * text_scale)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", _px(17))
	var shape: StyleBoxFlat = StyleBoxFlat.new()
	shape.bg_color = Catalog.BUTTON
	shape.border_color = Catalog.EDGE
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(12)
	shape.set_content_margin_all(6)
	var hover: StyleBoxFlat = shape.duplicate() as StyleBoxFlat
	hover.bg_color = Catalog.BUTTON.lightened(0.08)
	var pressed: StyleBoxFlat = shape.duplicate() as StyleBoxFlat
	pressed.bg_color = Catalog.BUTTON.darkened(0.1)
	var focus: StyleBoxFlat = StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Catalog.BRASS
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(12)
	button.add_theme_stylebox_override("normal", shape)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", shape)
	button.add_theme_stylebox_override("focus", focus)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(mode, Catalog.INK)
	button.add_theme_color_override("font_disabled_color", Catalog.MUTED)
	button.pressed.connect(action)
	return button


## Selected text size shows a brass border so the choice is not colour-only.
func _style_selected(button: Button) -> void:
	var selected: StyleBoxFlat = (button.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
	selected.border_color = Catalog.BRASS
	selected.set_border_width_all(3)
	button.add_theme_stylebox_override("pressed", selected)


# ---------------------------------------------------------------- debug autoplay

## Debug builds only, and only when QA_AUTOPLAY is a positive integer. Makes
## that many changing moves with real touch swipes over the board. Inert otherwise.
func _start_debug_autoplay() -> void:
	if not OS.is_debug_build():
		return
	var raw: String = OS.get_environment("QA_AUTOPLAY")
	if not raw.is_valid_int() or int(raw) <= 0:
		return
	qa_reset(QA_SEED)
	_autoplay(int(raw))


func _autoplay(n: int) -> void:
	autoplay_running = true
	var made: int = 0
	while made < n and not bool(game["over"]):
		await get_tree().create_timer(AUTOPLAY_STEP_SECONDS).timeout
		var dir: String = _changing_direction()
		if dir == "":
			break
		var before: int = int(game["moves"])
		_inject_swipe(dir)
		var waited: int = 0
		while int(game["moves"]) == before and waited < 60:
			await get_tree().process_frame
			waited += 1
		if int(game["moves"]) == before:
			break
		made += 1
	autoplay_made = made
	autoplay_running = false
	print("QA_AUTOPLAY_DONE moves=%d" % made)
	_write_autoplay_marker(made)


## iOS does not route print() to the simulator log, so the sim script polls this file.
## Skipped silently when the file cannot be opened.
func _write_autoplay_marker(made: int) -> void:
	var file: FileAccess = FileAccess.open("user://qa_autoplay_done.txt", FileAccess.WRITE)
	if file == null:
		return
	file.store_string("moves=%d\n" % made)
	file.close()


## One touch press, several drags and a release across the board, in window pixels.
func _inject_swipe(dir: String) -> void:
	var to_window: Transform2D = get_viewport().get_final_transform()
	var v: Vector2 = _unit_for(dir)
	var centre: Vector2 = board.get_global_rect().get_center()
	var start: Vector2 = to_window * (centre - v * AUTOPLAY_SWIPE_PX * 0.5)
	var step: Vector2 = to_window.basis_xform(v) * AUTOPLAY_SWIPE_PX / float(AUTOPLAY_DRAG_STEPS)
	var down: InputEventScreenTouch = InputEventScreenTouch.new()
	down.index = 0
	down.pressed = true
	down.position = start
	Input.parse_input_event(down)
	var at: Vector2 = start
	for i in range(AUTOPLAY_DRAG_STEPS):
		var drag: InputEventScreenDrag = InputEventScreenDrag.new()
		drag.index = 0
		drag.position = at + step
		drag.relative = step
		drag.velocity = step * 60.0
		Input.parse_input_event(drag)
		at = drag.position
	var up: InputEventScreenTouch = InputEventScreenTouch.new()
	up.index = 0
	up.pressed = false
	up.position = at
	Input.parse_input_event(up)


static func _unit_for(dir: String) -> Vector2:
	match dir:
		"up":
			return Vector2(0, -1)
		"down":
			return Vector2(0, 1)
		"left":
			return Vector2(-1, 0)
	return Vector2(1, 0)
