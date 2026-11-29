extends Control
## Pneuma screen. Builds its UI in code and feeds hold/release into the pure rules.

const Rules = preload("res://scripts/breath_rules.gd")
const Courses = preload("res://scripts/courses.gd")
const Progress = preload("res://scripts/progress.gd")
const KiteBoard = preload("res://scripts/kite_board.gd")

const INK: Color = Color("#1f2a2e")
const PAPER: Color = Color("#f4efe3")
const TEAL: Color = Color("#2f6f73")
const TEAL_DEEP: Color = Color("#24565a")
const BUTTON_FONT: int = 22
const BODY_FONT: int = 22
const MAX_FRAME: float = 0.1

var progress: Dictionary = Progress.fresh()
var course_level: int = 0
var flight: Dictionary = {}
var running: bool = false
var pointer_holding: bool = false
var key_holding: bool = false
var wind_seed: int = 1
var previous_guide: float = 0.0
var guide_rising: bool = true

var board: Control
var course_label: Label
var status_label: Label
var wind_label: Label
var hold_button: Button
var start_button: Button
var restart_button: Button
var previous_button: Button
var next_button: Button
var pace_button: Button


func _ready() -> void:
	progress = Progress.load_saved()
	course_level = int(progress["level"])
	_build_ui()
	_new_flight(false)


func _process(delta: float) -> void:
	if running and not flight.is_empty():
		var result: Dictionary = Rules.step(flight, minf(delta, MAX_FRAME), _is_holding())
		if result["ok"]:
			flight = result["state"]
		if Rules.finished(flight) or Rules.crashed(flight):
			_on_flight_ended()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.keycode == KEY_SPACE and not key.echo:
		key_holding = key.pressed
		if key_holding:
			_begin_if_idle()


func _on_flight_ended() -> void:
	running = false
	if Rules.finished(flight):
		progress = Progress.record_clear(progress, course_level)
		Progress.save(progress)


func _is_holding() -> bool:
	return pointer_holding or key_holding


func _begin_if_idle() -> void:
	if not Rules.finished(flight) and not Rules.crashed(flight):
		running = true


func _new_flight(start_now: bool) -> void:
	wind_seed += 1
	flight = Rules.new_flight(Rules.new_course(course_level), String(progress["pace"]), wind_seed)
	running = start_now
	previous_guide = 0.0


func _on_start() -> void:
	if Rules.finished(flight) or Rules.crashed(flight):
		_new_flight(true)
	else:
		running = true


func _on_restart() -> void:
	_new_flight(false)


func _on_previous_course() -> void:
	_on_change_course(-1)


func _on_next_course() -> void:
	_on_change_course(1)


func _on_hold_down() -> void:
	pointer_holding = true
	_begin_if_idle()


func _on_hold_up() -> void:
	pointer_holding = false


func _on_change_course(step_by: int) -> void:
	var target: int = course_level + step_by
	if target < 0 or target >= int(progress["unlocked"]):
		return
	course_level = target
	progress = Progress.set_level(progress, course_level)
	Progress.save(progress)
	_new_flight(false)


func _on_toggle_pace() -> void:
	var next_pace: String = "slow" if progress["pace"] == "normal" else "normal"
	progress = Progress.set_pace(progress, next_pace)
	Progress.save(progress)
	_new_flight(false)


func _refresh() -> void:
	if flight.is_empty():
		return
	var level: float = Rules.breath_level(flight)
	guide_rising = level >= previous_guide
	previous_guide = level
	board.call("show_flight", flight, level)
	course_label.text = "Course %d of %d: %s" % [course_level + 1, Courses.COUNT,
		String(flight["course"]["name"])]
	status_label.text = _status_text()
	wind_label.text = "Turbulence %d%%  |  Gates passed %d of %d  |  Pace %s" % [
		roundi(Rules.turbulence(flight) * 100.0), Rules.passed_gates(flight),
		flight["course"]["gates"].size(), String(progress["pace"]).capitalize()]
	hold_button.text = "Holding: the kite rises" if _is_holding() else "HOLD to breathe in"
	pace_button.text = "Pace: %s" % String(progress["pace"]).capitalize()
	previous_button.disabled = course_level <= 0 or running
	next_button.disabled = course_level + 1 >= int(progress["unlocked"]) or running


func _status_text() -> String:
	if Rules.crashed(flight):
		return "%s Press Restart to try this course again." % String(flight["reason"])
	if Rules.finished(flight):
		return "Course cleared. Next course is open. Press Start to fly it again."
	if not running:
		return "Press Start, or hold the big button, to begin."
	if guide_rising:
		return "Breathe in: hold to rise. Let go to glide and sink."
	return "Breathe out: let go to glide and sink."


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	column.add_child(_label("Pneuma", 32))
	column.add_child(_label("Hold to breathe in: the kite rises. Let go to breathe out: "
		+ "it glides forward and sinks. Steady holds and releases keep turbulence low. "
		+ "Quick switching raises it.", BODY_FONT))
	course_label = _label("", BODY_FONT)
	column.add_child(course_label)
	board = KiteBoard.new()
	board.custom_minimum_size = Vector2(382.0, 240.0)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(board)
	wind_label = _label("", BODY_FONT)
	column.add_child(wind_label)
	status_label = _label("", BODY_FONT)
	column.add_child(status_label)

	previous_button = _button("Previous course", _on_previous_course)
	next_button = _button("Next course", _on_next_course)
	column.add_child(_row([previous_button, next_button]))
	start_button = _button("Start", _on_start)
	restart_button = _button("Restart", _on_restart)
	column.add_child(_row([start_button, restart_button]))
	pace_button = _button("Pace: Normal", _on_toggle_pace)
	column.add_child(pace_button)

	hold_button = _button("HOLD to breathe in", Callable())
	hold_button.custom_minimum_size.y = 120.0
	hold_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hold_button.button_down.connect(_on_hold_down)
	hold_button.button_up.connect(_on_hold_up)
	column.add_child(hold_button)


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	return label


func _button(text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 56.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", BUTTON_FONT)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_disabled_color", Color("#9aa7a5"))
	var style := StyleBoxFlat.new()
	style.bg_color = TEAL
	style.set_corner_radius_all(10)
	button.add_theme_stylebox_override("normal", style)
	var pressed_style: StyleBoxFlat = style.duplicate()
	pressed_style.bg_color = TEAL_DEEP
	button.add_theme_stylebox_override("pressed", pressed_style)
	if handler.is_valid():
		button.pressed.connect(handler)
	return button


func _row(buttons: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for button in buttons:
		row.add_child(button)
	return row
