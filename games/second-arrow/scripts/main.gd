extends Control
## Builds the screen in code. Buttons and board taps call the pure rules;
## _tick advances the run only while it is running.

const Rules = preload("res://scripts/second_arrow_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const RidgeBoard = preload("res://scripts/ridge_board.gd")

const INK: Color = Color("f4f1e8")
const INK_DARK: Color = Color("13191b")
const PANEL: Color = Color("2a3a3e")
const PANEL_HOVER: Color = Color("3a4f54")
const ACCENT: Color = Color("8fb8a8")
const ACCENT_HOVER: Color = Color("a8ccbd")
const BACKGROUND: Color = Color("1f2a2e")
const MARGIN: int = 16
const TEXT_SIZE: int = 22
const TITLE_SIZE: int = 32
const BUTTON_HEIGHT: float = 56.0
const TAP_REACH: float = 0.3
const CALM_LINE: String = "Some things just happen. What you add afterwards is up to you."
const RULE_LINE: String = "First Arrows always land. Tap a Second Arrow, or press DISSOLVE NEAREST, before it reaches the centre."

var progress: Dictionary = {}
var state: Dictionary = {}
var running: bool = false
var recorded: bool = false
var board: RidgeBoard
var status_label: Label
var hint_label: Label
var message_label: Label
var absorb_button: Button
var dodge_button: Button
var dissolve_button: Button
var start_button: Button
var restart_button: Button
var pace_button: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	progress = Progress.load_saved()
	_build_screen()
	_restart()


func _process(delta: float) -> void:
	_tick(delta)


## Advances the run by delta seconds while it is running. Returns true if time moved.
func _tick(delta: float) -> bool:
	if not running or not Rules.is_playing(state):
		return false
	state = Rules.step(state, delta)["state"]
	_refresh()
	return true


func _build_screen() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = BACKGROUND
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, MARGIN)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	column.add_child(_text_label("The Second Arrow", TITLE_SIZE))
	column.add_child(_text_label(CALM_LINE, TEXT_SIZE))
	column.add_child(_text_label(RULE_LINE, TEXT_SIZE))
	status_label = _text_label("", TEXT_SIZE)
	column.add_child(status_label)
	hint_label = _text_label("", TEXT_SIZE)
	column.add_child(hint_label)
	board = RidgeBoard.new()
	board.custom_minimum_size = Vector2(0.0, 300.0)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.tapped.connect(_on_board_tapped)
	board.accessibility_name = "Ridge board. Tap a Second Arrow to dissolve it."
	column.add_child(board)
	message_label = _text_label("", TEXT_SIZE)
	column.add_child(message_label)
	absorb_button = _make_button("ABSORB the First Arrow", _on_absorb, ACCENT, INK_DARK,
		"Absorb the incoming First Arrow")
	dodge_button = _make_button("DODGE (brace)", _on_dodge, PANEL, INK,
		"Dodge: brace. The First Arrow still lands and brings more Second Arrows")
	column.add_child(_button_row([absorb_button, dodge_button]))
	dissolve_button = _make_button("DISSOLVE NEAREST", _on_dissolve_nearest, PANEL, INK,
		"Dissolve the Second Arrow nearest the centre")
	column.add_child(dissolve_button)
	start_button = _make_button("Start", _on_start, PANEL, INK, "Start or pause the run")
	restart_button = _make_button("Restart", _on_restart, PANEL, INK, "Start a new run")
	column.add_child(_button_row([start_button, restart_button]))
	pace_button = _make_button("", _on_pace, PANEL, INK, "Change pace. Starts a new run")
	column.add_child(pace_button)


func _text_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	return label


func _button_row(buttons: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for button in buttons:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	return row


func _make_button(text: String, handler: Callable, fill: Color, ink: Color, spoken: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, BUTTON_HEIGHT)
	button.accessibility_name = spoken
	button.add_theme_font_size_override("font_size", TEXT_SIZE)
	button.add_theme_color_override("font_color", ink)
	button.add_theme_color_override("font_hover_color", ink)
	button.add_theme_color_override("font_pressed_color", ink)
	button.add_theme_stylebox_override("normal", _panel_style(fill))
	button.add_theme_stylebox_override("hover", _panel_style(ACCENT_HOVER if fill == ACCENT else PANEL_HOVER))
	button.add_theme_stylebox_override("pressed", _panel_style(ACCENT_HOVER if fill == ACCENT else PANEL_HOVER))
	button.add_theme_stylebox_override("focus", _panel_style(fill))
	button.pressed.connect(handler)
	return button


func _panel_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(12)
	style.set_content_margin_all(10)
	return style


func _restart() -> void:
	state = Rules.new_run(randi(), str(progress["pace"]))
	running = false
	recorded = false
	_show_message("Press Start when ready. Nothing is due yet.")
	_refresh()


func _on_start() -> void:
	if Rules.is_over(state):
		_restart()
	running = not running
	if running:
		_show_message("")
	_refresh()


func _on_restart() -> void:
	_restart()


func _on_pace() -> void:
	var next_pace: String = Progress.PACE_SLOW if progress["pace"] == Progress.PACE_NORMAL else Progress.PACE_NORMAL
	progress = Progress.with_pace(progress, next_pace)
	Progress.save(progress)
	_restart()
	_show_message("Pace set to %s. A new run starts with Start." % _pace_name())


func _on_absorb() -> void:
	_act(Rules.absorb(state), "Absorbed. It still lands; what follows is up to you.")


func _on_dodge() -> void:
	_act(Rules.dodge(state), "Bracing. The First Arrow still lands, and this brings more Second Arrows.")


func _on_dissolve_nearest() -> void:
	var id: int = Rules.nearest_arrow_id(state)
	if id < 0:
		_show_message("No Second Arrows are on the ridge right now.")
		return
	_act(Rules.dissolve(state, id), "Dissolved.")


func _on_board_tapped(point: Vector2) -> void:
	var best_id: int = -1
	var best_distance: float = TAP_REACH
	for arrow in state["arrows"]:
		var distance: float = Rules.arrow_offset(arrow).distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best_id = int(arrow["id"])
	if best_id >= 0:
		_act(Rules.dissolve(state, best_id), "Dissolved.")


func _act(result: Dictionary, success_text: String) -> void:
	if result["ok"]:
		state = result["state"]
		_show_message(success_text)
	else:
		_show_message("Not now. Wait for an arrow to telegraph, or for the run to be running.")
	_refresh()


func _record_result() -> void:
	if recorded:
		return
	recorded = true
	progress = Progress.with_result(progress, Rules.is_won(state))
	Progress.save(progress)


func _show_message(text: String) -> void:
	if message_label != null:
		message_label.text = text


func _pace_name() -> String:
	return "Slow" if progress["pace"] == Progress.PACE_SLOW else "Normal"


func _refresh() -> void:
	if status_label == null:
		return
	if Rules.is_over(state):
		running = false
		_record_result()
	status_label.text = "Steadiness %d of %d.  Waves %d of %d." % [
		roundi(float(state["steadiness"])), int(Rules.STEADINESS_MAX),
		int(state["landed"]), Rules.WAVES,
	]
	hint_label.text = _hint_text()
	board.set_state(state)
	start_button.text = "Pause" if running else ("Start" if not Rules.is_over(state) else "New run")
	pace_button.text = "Pace: %s (starts a new run)" % _pace_name()


func _hint_text() -> String:
	if Rules.is_won(state):
		return "The ridge is clear after %d waves. Restart to play again." % Rules.WAVES
	if Rules.is_lost(state):
		return "Steadiness ran out. Restart whenever you are ready."
	if state["incoming"]:
		return "Incoming: %s, lands in %.1f s. ABSORB or DODGE, or let it land." % [
			Rules.first_label(int(state["incoming_label"])), Rules.seconds_until_landing(state),
		]
	return "The next First Arrow is on its way."
