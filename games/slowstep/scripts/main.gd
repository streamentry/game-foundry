extends Control
## Slowstep screen. Builds its UI in code and turns taps (or the space bar)
## into timestamps for the pure rules. No sensors, permissions or network.

const Rules = preload("res://scripts/slowstep_rules.gd")
const Painting = preload("res://scripts/painting.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardScript = preload("res://scripts/board.gd")

const MARGIN: int = 16
const SEPARATION: int = 10
const BODY_SIZE: int = 22
const TITLE_SIZE: int = 30
const STEP_SIZE: int = 32
const BUTTON_MIN_HEIGHT: float = 52.0
const STEP_MIN_HEIGHT: float = 112.0
const BOARD_MIN_HEIGHT: float = 300.0
const MESSAGE_MIN_HEIGHT: float = 72.0
const PANEL_FILL: Color = Color("e6e0d2")
const INSTRUCTIONS: String = "One slow step per tap of Step, or the space bar. Keep the steps even. Look ahead, not at the screen."

var state: Dictionary = {}
var board = null
var message_label: Label
var progress_bar: ProgressBar
var step_button: Button
var pace_button: Button
var switch_button: Button
var restart_button: Button
var _landscape_seed: int = -1
var _landscape: Dictionary = {}
var _clock_base: float = 0.0
var _ramp: float = 1.0


func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    _build_ui()
    _load_walk()
    _refresh()


func _process(delta: float) -> void:
    _ramp = minf(1.0, _ramp + delta * 2.0)
    if not Rules.current_prompt(state).is_empty():
        state = Rules.tick(state, _now())
    _refresh()


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
        _on_step_pressed()
        accept_event()


func _build_ui() -> void:
    var margin := MarginContainer.new()
    margin.set_anchors_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, MARGIN)
    add_child(margin)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", SEPARATION)
    margin.add_child(column)
    column.add_child(_label("Slowstep", TITLE_SIZE, false))
    column.add_child(_label(INSTRUCTIONS, BODY_SIZE, true))
    board = BoardScript.new()
    board.custom_minimum_size = Vector2(0.0, BOARD_MIN_HEIGHT)
    column.add_child(board)
    column.add_child(_build_message_panel())
    progress_bar = ProgressBar.new()
    progress_bar.show_percentage = false
    progress_bar.custom_minimum_size = Vector2(0.0, 18.0)
    column.add_child(progress_bar)
    step_button = _button("Step", STEP_MIN_HEIGHT, STEP_SIZE)
    step_button.pressed.connect(_on_step_pressed)
    column.add_child(step_button)
    column.add_child(_build_secondary_controls())


func _build_message_panel() -> PanelContainer:
    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(0.0, MESSAGE_MIN_HEIGHT)
    var style := StyleBoxFlat.new()
    style.bg_color = PANEL_FILL
    style.set_corner_radius_all(12)
    panel.add_theme_stylebox_override("panel", style)
    message_label = _label("", BODY_SIZE, true)
    panel.add_child(message_label)
    return panel


func _build_secondary_controls() -> VBoxContainer:
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", SEPARATION)
    var row := GridContainer.new()
    row.columns = 2
    row.add_theme_constant_override("h_separation", SEPARATION)
    pace_button = _button("", BUTTON_MIN_HEIGHT, BODY_SIZE)
    pace_button.pressed.connect(_on_pace_pressed)
    row.add_child(pace_button)
    switch_button = _button("App switched", BUTTON_MIN_HEIGHT, BODY_SIZE)
    switch_button.pressed.connect(_on_switch_pressed)
    row.add_child(switch_button)
    box.add_child(row)
    restart_button = _button("Restart walk", BUTTON_MIN_HEIGHT, BODY_SIZE)
    restart_button.pressed.connect(_on_restart_pressed)
    box.add_child(restart_button)
    return box


func _label(text: String, font_size: int, wrap: bool) -> Label:
    var label := Label.new()
    label.text = text
    label.add_theme_font_size_override("font_size", font_size)
    if wrap:
        label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return label


func _button(text: String, min_height: float, font_size: int) -> Button:
    var button := Button.new()
    button.text = text
    button.custom_minimum_size = Vector2(0.0, min_height)
    button.add_theme_font_size_override("font_size", font_size)
    return button


func _raw_seconds() -> float:
    return Time.get_ticks_msec() / 1000.0


## Rule timestamps: the clock keeps running from the last saved event on relaunch.
func _now() -> float:
    return _raw_seconds() + _clock_base


func _load_walk() -> void:
    var data: Dictionary = Progress.load_saved()
    if (data["events"] as Array).is_empty():
        state = Rules.new_walk(randi(), str(data["pace"]), int(data["target"]))
    else:
        state = Progress.to_state(data)
    _clock_base = maxf(0.0, float(state["last_event_t"]) + 1.0 - _raw_seconds())


func _save() -> void:
    Progress.save(Progress.data_from_state(state))


func _start_walk(seed_value: int, pace: String) -> void:
    state = Rules.new_walk(seed_value, pace, Rules.DEFAULT_TARGET)
    _ramp = 1.0
    _save()
    _refresh()


func _on_step_pressed() -> void:
    var result: Dictionary = Rules.add_step(state, _now())
    if not result["ok"]:
        return
    state = result["state"]
    _ramp = 0.0
    _save()
    _refresh()


func _on_switch_pressed() -> void:
    state = Rules.app_switched(state, _now())
    _save()
    _refresh()


func _on_pace_pressed() -> void:
    var next_pace: String = "slow" if state["pace"] == "normal" else "normal"
    _start_walk(int(state["seed"]), next_pace)


func _on_restart_pressed() -> void:
    _start_walk(randi(), str(state["pace"]))


func _refresh() -> void:
    var done: bool = Rules.is_done(state)
    if int(state["seed"]) != _landscape_seed:
        _landscape_seed = int(state["seed"])
        _landscape = Painting.landscape(_landscape_seed)
    board.landscape = _landscape
    board.strokes = Rules.strokes(state)
    board.smudges = Rules.smudges(state)
    board.ramp = _ramp
    board.queue_redraw()
    progress_bar.value = Rules.progress(state) * 100.0
    step_button.disabled = done
    step_button.text = "Walk finished" if done else "Step"
    switch_button.disabled = done
    restart_button.text = "New walk" if done else "Restart walk"
    pace_button.text = "Pace: Slow" if state["pace"] == "slow" else "Pace: Normal"
    _set_message(_message_text(done))


func _message_text(done: bool) -> String:
    if done:
        return "Walk finished. Clean strokes: %d. Smudges: %d. The painting keeps its marks." % [
            Rules.clean_count(state), Rules.smudge_count(state)]
    var prompt: String = Rules.current_prompt(state)
    if not prompt.is_empty():
        return prompt
    return "Take the next step when it feels natural."


func _set_message(text: String) -> void:
    if message_label.text != text:
        message_label.text = text
