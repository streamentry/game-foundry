extends Control
## Ripples: place at most one intention, then watch the village loop run on its own.

const Rules = preload("res://scripts/karma_rules.gd")
const Scenes = preload("res://scripts/karma_scenarios.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardView = preload("res://scripts/board_view.gd")

const INK: Color = Color("#1F2A30")
const PAPER: Color = Color("#F4EFE6")
const TEXT_SIZE: int = 22
const BUTTON_HEIGHT: float = 48.0

var progress: Dictionary = {}
var state: Dictionary = {}
var scene_index: int = 0
var kind: String = "patience"
var villager_id: String = "mara"
var seconds: int = 0
var placed: bool = false
var playing: bool = false
var clock: float = 0.0
var chain_built_for: int = -1

var board: BoardView
var scene_button: Button
var kind_buttons: Dictionary = {}
var person_buttons: Dictionary = {}
var moment_slider: HSlider
var moment_label: Label
var intent_note: Label
var place_button: Button
var play_button: Button
var step_button: Button
var pace_button: Button
var restart_button: Button
var status_label: Label
var result_label: Label
var chain_box: VBoxContainer


func _ready() -> void:
	progress = Progress.load_saved()
	scene_index = int(progress["last"])
	_build_ui()
	_new_run()


func _process(delta: float) -> void:
	if not playing or state.is_empty() or bool(state["finished"]):
		return
	clock += delta
	var interval: float = Rules.TICK_SECONDS * (2.0 if progress["pace"] == "slow" else 1.0)
	if clock >= interval:
		clock -= interval
		_advance()


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 16)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	scroll.add_child(column)

	column.add_child(_label("Ripples", 32))
	column.add_child(_label("Place one small intention on one villager at one moment. "
		+ "Then the square runs on its own. You cannot move anyone.", TEXT_SIZE))
	scene_button = _button("", _on_scene)
	column.add_child(scene_button)

	board = BoardView.new()
	board.custom_minimum_size = Vector2(382, 382)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(board)
	column.add_child(_label("Shapes: circle = calm, square = irritated, triangle = upset. "
		+ "Ring = your intention.", TEXT_SIZE))
	status_label = _label("", TEXT_SIZE)
	column.add_child(status_label)

	column.add_child(_label("1. Pick an intention", TEXT_SIZE))
	column.add_child(_kind_grid())
	column.add_child(_label("2. Pick a villager", TEXT_SIZE))
	column.add_child(_person_grid())
	column.add_child(_label("3. Pick a moment", TEXT_SIZE))
	moment_slider = HSlider.new()
	moment_slider.min_value = 0
	moment_slider.max_value = 59
	moment_slider.step = 1
	moment_slider.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	moment_slider.value_changed.connect(_on_moment)
	column.add_child(moment_slider)
	moment_label = _label("", TEXT_SIZE)
	column.add_child(moment_label)
	intent_note = _label("No intention placed yet. Placing one is optional.", TEXT_SIZE)
	column.add_child(intent_note)
	place_button = _button("Place intention", _on_place)
	column.add_child(place_button)

	column.add_child(_label("4. Watch", TEXT_SIZE))
	column.add_child(_control_grid())
	result_label = _label("", TEXT_SIZE)
	column.add_child(result_label)
	column.add_child(_label("What caused what", TEXT_SIZE))
	chain_box = VBoxContainer.new()
	chain_box.add_theme_constant_override("separation", 6)
	column.add_child(chain_box)


func _kind_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var group := ButtonGroup.new()
	for option in Rules.KINDS:
		var button := _button(Rules.KIND_LABELS[option], _on_kind.bind(option), true)
		button.button_group = group
		kind_buttons[option] = button
		grid.add_child(button)
	kind_buttons["patience"].button_pressed = true
	return grid


func _person_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var group := ButtonGroup.new()
	for person in Scenes.scene(0)["villagers"]:
		var label := "%s (%s)" % [person["name"], person["role"]]
		var button := _button(label, _on_person.bind(str(person["id"])), true)
		button.button_group = group
		person_buttons[str(person["id"])] = button
		grid.add_child(button)
	person_buttons["mara"].button_pressed = true
	return grid


func _control_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	play_button = _button("Play", _on_play)
	step_button = _button("Step one tick", _on_step)
	pace_button = _button("", _on_pace)
	restart_button = _button("Restart", _new_run)
	for button in [play_button, step_button, pace_button, restart_button]:
		grid.add_child(button)
	return grid


func _label(value: String, size_px: int) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", INK)
	return label


func _button(value: String, callback: Callable, toggle: bool = false) -> Button:
	var button := Button.new()
	button.text = value
	button.toggle_mode = toggle
	button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", TEXT_SIZE)
	button.add_theme_color_override("font_color", INK)
	button.pressed.connect(callback)
	return button


# --- actions -----------------------------------------------------------------

func _new_run() -> void:
	state = Rules.new_scenario(scene_index)
	placed = false
	playing = false
	clock = 0.0
	chain_built_for = -1
	intent_note.text = "No intention placed yet. Placing one is optional."
	progress["last"] = scene_index
	_save()
	_refresh()


func _on_scene() -> void:
	scene_index = (scene_index + 1) % Scenes.COUNT
	_new_run()


func _on_kind(option: String) -> void:
	kind = option


func _on_person(id: String) -> void:
	villager_id = id


func _on_moment(value: float) -> void:
	seconds = int(value)
	_refresh()


func _on_place() -> void:
	if placed or int(state["tick"]) != 0:
		return
	var result: Dictionary = Rules.place_intention(state, villager_id, kind, seconds * 2)
	if not bool(result["ok"]):
		intent_note.text = "Not placed: %s." % result["error"]
		return
	state = result["state"]
	placed = true
	intent_note.text = "Placed: %s on %s at %d s. One intention only." % [
		Rules.KIND_LABELS[kind], _villager_name(villager_id), seconds]
	_refresh()


func _on_play() -> void:
	if bool(state["finished"]):
		return
	playing = not playing
	_refresh()


func _on_step() -> void:
	playing = false
	_advance()


func _on_pace() -> void:
	progress["pace"] = "normal" if progress["pace"] == "slow" else "slow"
	_save()
	_refresh()


func _advance() -> void:
	state = Rules.step(state)
	if bool(state["finished"]):
		playing = false
		if placed and Rules.upset_count(state) == 0:
			Progress.mark_solved(progress, scene_index)
			_save()
	_refresh()


func _save() -> void:
	Progress.save(progress)


# --- display -----------------------------------------------------------------

func _refresh() -> void:
	var tick: int = int(state["tick"])
	var finished: bool = bool(state["finished"])
	var marked: String = villager_id if placed else ""
	var scene_title: String = str(Scenes.scene(scene_index)["title"])
	scene_button.text = "Scene %d of %d: %s (tap for next)" % [scene_index + 1, Scenes.COUNT, scene_title]
	board.show_state(state, marked)
	status_label.text = "Time %.1f s of 60 s. Upset now: %d. Irritated now: %d." % [
		tick * Rules.TICK_SECONDS, Rules.upset_count(state), _count_mood(Rules.MOOD_IRRITATED)]
	moment_label.text = "Intention moment: %d s" % seconds
	play_button.text = "Pause" if playing else ("Resume" if tick > 0 and not finished else "Play")
	play_button.disabled = finished
	step_button.disabled = finished or playing
	pace_button.text = "Pace: slow" if progress["pace"] == "slow" else "Pace: normal"
	var locked: bool = placed or tick > 0
	place_button.disabled = locked
	moment_slider.editable = not locked
	for button in kind_buttons.values():
		button.disabled = locked
	for button in person_buttons.values():
		button.disabled = locked
	_refresh_result(finished)


func _refresh_result(finished: bool) -> void:
	if not finished:
		result_label.text = "The loop runs for 60 seconds. Watch who is upset at the end."
		return
	var upset: int = Rules.upset_count(state)
	result_label.text = "End of the loop: %d upset %s." % [upset, "villager" if upset == 1 else "villagers"]
	if upset == 0:
		result_label.text += " The square is untangled."
	if chain_built_for == scene_index:
		return
	chain_built_for = scene_index
	for child in chain_box.get_children():
		child.queue_free()
	var lines: Array = Rules.chain_lines(state)
	if lines.is_empty():
		chain_box.add_child(_label("Nothing caused anything else.", TEXT_SIZE))
	for line in lines.slice(0, 60):
		chain_box.add_child(_label(str(line), TEXT_SIZE))


func _count_mood(mood: int) -> int:
	var count: int = 0
	for index in range(state["villagers"].size()):
		if Rules.mood_of(state, index) == mood:
			count += 1
	return count


func _villager_name(id: String) -> String:
	var index: int = Rules.index_of(state, id)
	return str(state["villagers"][index]["name"]) if index >= 0 else id
