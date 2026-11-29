extends Control
## Single-room prototype: builds the UI in code and drives the pure rules.

const Content = preload("res://scripts/case_content.gd")
const Rules = preload("res://scripts/case_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const RoomView = preload("res://scripts/room_view.gd")

const FONT_BODY: int = 22
const FONT_TITLE: int = 28
const TOUCH_HEIGHT: float = 52.0
const MARGIN: int = 16
const DUST_THRESHOLD: float = 0.1
const SEED_RANGE: int = 1000000
const INK: Color = Color("#2B2A33")
const PAPER: Color = Color("#F4EEE3")
const INSTRUCTIONS: String = "A quiet dawn teahouse. Something happened here last night. Find five clues. Hold still to let dust settle. Close your eyes and keep the dot near the clock to hear it. Rest a finger on the steam, or lean in on the latch or the scroll. Quick taps and moving the dot start over."

var state: Dictionary = {}
var eyes_closed: bool = false
var room: RoomView
var eyes_button: Button
var pace_button: Button
var pace_label: Label
var restart_button: Button
var close_note_button: Button
var option_buttons: Array[Button] = []
var status_label: Label
var progress_bar: ProgressBar
var notebook_label: Label
var note_label: Label
var answer_box: VBoxContainer
var feedback_label: Label

var _last_peak: float = 0.0
var _last_found: int = 0


func _ready() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	_build_ui()
	state = Progress.to_case(Progress.load_saved())
	_sync_options()
	_last_found = Rules.revealed_clues(state).size()
	_refresh()


func _process(delta: float) -> void:
	if state.is_empty():
		return
	room.eyes_closed = eyes_closed
	var input: Dictionary = room.sample_input(eyes_closed)
	var before: int = Rules.revealed_clues(state).size()
	var result: Dictionary = Rules.step(state, minf(delta, Content.MAX_DT), input)
	if result["ok"]:
		state = result["state"]
	if Rules.revealed_clues(state).size() != before:
		_save()
	room.state = state
	_refresh()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = PAPER
	_fill(backdrop)
	add_child(backdrop)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	_fill(margin)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_fill(scroll)
	margin.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	scroll.add_child(column)
	_add_room_section(column)
	_add_notes_section(column)
	_add_controls(column)
	_add_answer_section(column)


func _add_room_section(column: VBoxContainer) -> void:
	column.add_child(_label("Stillness Detective", FONT_TITLE))
	column.add_child(_label(INSTRUCTIONS, FONT_BODY))
	room = RoomView.new()
	column.add_child(room)
	status_label = _label("", FONT_BODY)
	column.add_child(status_label)
	progress_bar = ProgressBar.new()
	progress_bar.max_value = 100.0
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size = Vector2(0.0, 28.0)
	column.add_child(progress_bar)


func _add_notes_section(column: VBoxContainer) -> void:
	notebook_label = _label("", FONT_BODY)
	column.add_child(notebook_label)
	note_label = _label("", FONT_BODY)
	column.add_child(note_label)
	close_note_button = _button("Close note")
	close_note_button.pressed.connect(_on_close_note_pressed)
	column.add_child(close_note_button)


func _add_controls(column: VBoxContainer) -> void:
	eyes_button = _button("Close eyes")
	eyes_button.toggle_mode = true
	eyes_button.toggled.connect(_on_eyes_toggled)
	pace_button = _button("Setting: Standard")
	pace_button.pressed.connect(_on_pace_pressed)
	column.add_child(_row([eyes_button, pace_button]))
	pace_label = _label("", FONT_BODY)
	column.add_child(pace_label)
	restart_button = _button("Restart case")
	restart_button.pressed.connect(_on_restart_pressed)
	column.add_child(restart_button)


func _add_answer_section(column: VBoxContainer) -> void:
	answer_box = VBoxContainer.new()
	answer_box.visible = false
	answer_box.add_theme_constant_override("separation", 8)
	answer_box.add_child(_label(Content.QUESTION, FONT_BODY))
	for i in range(Content.OPTION_IDS.size()):
		var button := _button("")
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(_on_option_pressed.bind(i))
		option_buttons.append(button)
		answer_box.add_child(button)
	feedback_label = _label("", FONT_BODY)
	answer_box.add_child(feedback_label)
	column.add_child(answer_box)


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	return label


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, TOUCH_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", FONT_BODY)
	return button


func _row(children: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for child in children:
		row.add_child(child)
	return row


func _fill(control: Control) -> void:
	control.set_anchors_preset(Control.PRESET_FULL_RECT)


func _refresh() -> void:
	var active: String = Rules.active_clue(state)
	var peak: float = Rules.progress_ratio(state, active) if active != "" else 0.0
	var found: int = Rules.revealed_clues(state).size()
	if found == _last_found and _last_peak >= DUST_THRESHOLD and peak == 0.0 \
			and not state["solved"]:
		feedback_label.text = "The dust stirs again. Start the hold over."
	_last_peak = peak
	_last_found = found
	progress_bar.value = peak * 100.0
	status_label.text = _status_text(active, peak)
	notebook_label.text = _notebook_text()
	note_label.text = _note_text()
	close_note_button.disabled = String(state["open_note"]) == ""
	answer_box.visible = Rules.is_complete(state)
	for button in option_buttons:
		button.disabled = bool(state["solved"])
	pace_button.text = "Setting: " + ("Gentle" if state["pace"] == "gentle" else "Standard")
	pace_label.text = _pace_text()
	room.queue_redraw()


func _status_text(active: String, peak: float) -> String:
	if state["solved"]:
		return "Case solved. The notebook holds all five clues."
	if active == "":
		return Content.IDLE_HINT
	var spec: Dictionary = Content.CLUES[active]
	return "%s: %d%%. %s" % [Content.CLUE_TITLES[active], roundi(peak * 100.0),
		Content.TECHNIQUE_HINTS[String(spec["technique"])]]


func _notebook_text() -> String:
	var found: Array = Rules.revealed_clues(state)
	if found.is_empty():
		return "Notebook: nothing found yet."
	var titles: PackedStringArray = []
	for id in found:
		titles.append(Content.CLUE_TITLES[String(id)])
	return "Notebook, %d of %d: %s" % [found.size(), Content.CLUE_IDS.size(), ", ".join(titles)]


func _note_text() -> String:
	var open: String = String(state["open_note"])
	if open == "":
		return "No note open. Found clues stay in the notebook."
	return "%s\n%s" % [Content.CLUE_TITLES[open], Content.CLUE_NOTES[open]]


func _pace_text() -> String:
	var rules: Dictionary = Rules.PACE_RULES[String(state["pace"])]
	var jitter: int = roundi(float(rules["jitter"]))
	var grace: String = "%.2f" % float(rules["lift_grace"])
	if state["pace"] == "gentle":
		var shorter: int = roundi((1.0 - float(rules["time_scale"])) * 100.0)
		return "Gentle: holds are %d%% shorter. Small movement under %d px is fine. A lift under %s s keeps watch and lean progress. One stray tap or large move halves progress; taps again within %.1f s restart it." % [shorter, jitter, grace, Rules.RESTLESS_WINDOW]
	return "Standard: holds as written. Movement over %d px, or a lift over %s s on watch or lean, restarts a hold." % [jitter, grace]


func _sync_options() -> void:
	var options: Array = state["options"]
	for i in range(option_buttons.size()):
		option_buttons[i].text = String(Content.OPTION_TEXT[String(options[i])])


func _save() -> void:
	Progress.save(Progress.from_case(state))


func _on_eyes_toggled(on: bool) -> void:
	eyes_closed = on
	eyes_button.text = "Open eyes" if on else "Close eyes"
	room.queue_redraw()


func _on_pace_pressed() -> void:
	var next_pace: String = "standard" if state["pace"] == "gentle" else "gentle"
	var result: Dictionary = Rules.set_pace(state, next_pace)
	if result["ok"]:
		state = result["state"]
		_save()
		_refresh()


func _on_restart_pressed() -> void:
	state = Rules.new_case(randi_range(0, SEED_RANGE), String(state["pace"]))
	_sync_options()
	eyes_button.button_pressed = false
	_last_found = 0
	_last_peak = 0.0
	feedback_label.text = "A new morning, the same quiet room. Begin with stillness."
	_save()


func _on_close_note_pressed() -> void:
	var result: Dictionary = Rules.close_note(state)
	if result["ok"]:
		state = result["state"]


func _on_option_pressed(index: int) -> void:
	var result: Dictionary = Rules.answer(state, index)
	if not result["ok"]:
		feedback_label.text = "Find all five clues before you answer."
		return
	state = result["state"]
	if result["correct"]:
		feedback_label.text = "Correct. The thread on the latch explains the window."
		_save()
	else:
		feedback_label.text = "Not quite. Check the notebook and try another answer."
