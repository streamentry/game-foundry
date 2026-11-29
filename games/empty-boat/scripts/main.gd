extends Control
## Builds the Empty Boat screen in code. The rules do the work; this script routes
## buttons and pointer input into them and refreshes the labels.

const Rules = preload("res://scripts/river_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const RiverView = preload("res://scripts/river_view.gd")

const MARGIN: int = 16
const FONT_SIZE: int = 22
const TITLE_SIZE: int = 30
const BUTTON_HEIGHT: float = 52.0
const STEER_BUTTON_HEIGHT: float = 64.0
const DROP_BUTTON_HEIGHT: float = 64.0
const SEED_BASE: int = 4000
const DRAG_DEAD_ZONE: float = 2.0
const INK: Color = Color("#111722")
const RIPPLE: Color = Color("#2b3446")
const BANK: Color = Color("#d9cfb8")
const PAPER: Color = Color("#f2ead8")
const OTHER_BOAT: Color = Color("#7d7b74")
const MUTED: Color = Color("#b9b19e")

var profile: Dictionary = {}
var state: Dictionary = {}
var button_steer: int = 0
var drag_steer: int = 0
var paused: bool = false
var recorded: bool = false
var buttons: Array = []
var shed_buttons: Dictionary = {}
var river: RiverView
var status_label: Label
var captain_label: Label
var letting_go_label: Label
var fluster_bar: ProgressBar
var cooldown_bar: ProgressBar
var pace_button: Button
var pause_button: Button
var restart_button: Button
var left_button: Button
var right_button: Button


func _ready() -> void:
    profile = Progress.load_saved()
    theme = _make_theme()
    _build_ui()
    _new_run()


func _process(delta: float) -> void:
    _tick(delta)


## Palette from DESIGN.md. Every button state is a flat box, and colour is never the only cue:
## disabled buttons also carry the reason as text in the letting-go line.
func _make_theme() -> Theme:
    var made := Theme.new()
    made.set_stylebox("normal", "Button", _box(RIPPLE, BANK, 2))
    made.set_stylebox("hover", "Button", _box(BANK, BANK, 2))
    made.set_stylebox("pressed", "Button", _box(PAPER, PAPER, 2))
    made.set_stylebox("disabled", "Button", _box(INK, RIPPLE, 2))
    made.set_stylebox("focus", "Button", _focus_box())
    made.set_color("font_color", "Button", PAPER)
    made.set_color("font_hover_color", "Button", INK)
    made.set_color("font_pressed_color", "Button", INK)
    made.set_color("font_focus_color", "Button", PAPER)
    made.set_color("font_disabled_color", "Button", OTHER_BOAT)
    made.set_font_size("font_size", "Button", FONT_SIZE)
    made.set_stylebox("background", "ProgressBar", _box(INK, RIPPLE, 1))
    made.set_stylebox("fill", "ProgressBar", _box(BANK, BANK, 0))
    return made


func _box(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.border_color = edge
    box.set_border_width_all(width)
    box.set_corner_radius_all(4)
    box.set_content_margin_all(10.0)
    return box


func _focus_box() -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.draw_center = false
    box.border_color = PAPER
    box.set_border_width_all(3)
    box.set_corner_radius_all(4)
    return box


func _build_ui() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    var backdrop := ColorRect.new()
    backdrop.color = INK
    backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(backdrop)
    var column := VBoxContainer.new()
    column.set_anchors_preset(Control.PRESET_FULL_RECT)
    column.offset_left = MARGIN
    column.offset_top = MARGIN
    column.offset_right = -MARGIN
    column.offset_bottom = -MARGIN
    column.add_theme_constant_override("separation", 8)
    add_child(column)
    column.add_child(_label("Empty Boat", TITLE_SIZE, PAPER))
    column.add_child(_label("Steer up the river. Let go of cargo when the boat is calm.", FONT_SIZE, MUTED))
    status_label = _label("", FONT_SIZE, PAPER)
    column.add_child(status_label)
    fluster_bar = ProgressBar.new()
    fluster_bar.show_percentage = false
    fluster_bar.max_value = 100.0
    fluster_bar.custom_minimum_size = Vector2(0.0, 18.0)
    column.add_child(fluster_bar)
    river = RiverView.new()
    river.custom_minimum_size = Vector2(0.0, 200.0)
    river.size_flags_vertical = Control.SIZE_EXPAND_FILL
    river.pointer_target.connect(_on_pointer_target)
    river.pointer_released.connect(_on_pointer_released)
    column.add_child(river)
    captain_label = _label("", FONT_SIZE, PAPER)
    column.add_child(captain_label)
    column.add_child(_steer_row())
    letting_go_label = _label("", FONT_SIZE, MUTED)
    column.add_child(letting_go_label)
    cooldown_bar = ProgressBar.new()
    cooldown_bar.show_percentage = false
    cooldown_bar.max_value = 100.0
    cooldown_bar.custom_minimum_size = Vector2(0.0, 12.0)
    column.add_child(cooldown_bar)
    column.add_child(_shed_grid())
    column.add_child(_control_rows())


func _steer_row() -> Control:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    left_button = _button("< Left", STEER_BUTTON_HEIGHT)
    left_button.button_down.connect(_set_steer.bind(-1))
    left_button.button_up.connect(_set_steer.bind(0))
    right_button = _button("Right >", STEER_BUTTON_HEIGHT)
    right_button.button_down.connect(_set_steer.bind(1))
    right_button.button_up.connect(_set_steer.bind(0))
    row.add_child(left_button)
    row.add_child(right_button)
    return row


## Two columns. Labels wrap inside the button, so "Reputation" fits at 414 px width.
func _shed_grid() -> Control:
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 8)
    grid.add_theme_constant_override("v_separation", 8)
    for item in Rules.ITEMS:
        var button := _button("Drop " + str(Rules.ITEM_DATA[item]["label"]), DROP_BUTTON_HEIGHT)
        button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        button.pressed.connect(_shed.bind(item))
        shed_buttons[item] = button
        grid.add_child(button)
    return grid


func _control_rows() -> Control:
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 8)
    pace_button = _button("")
    pace_button.pressed.connect(_toggle_pace)
    column.add_child(pace_button)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    pause_button = _button("Pause")
    pause_button.pressed.connect(_toggle_pause)
    restart_button = _button("Restart")
    restart_button.pressed.connect(_restart)
    row.add_child(pause_button)
    row.add_child(restart_button)
    column.add_child(row)
    return column


func _label(text: String, size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = text
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    return label


func _button(text: String, height: float = BUTTON_HEIGHT) -> Button:
    var button := Button.new()
    button.text = text
    button.custom_minimum_size = Vector2(0.0, height)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", FONT_SIZE)
    buttons.append(button)
    return button


## Advances the run by a frame. Ignored while paused, finished or with dt <= 0.
func _tick(dt: float) -> void:
    if paused or state.is_empty() or Rules.is_over(state) or dt <= 0.0:
        return
    var result: Dictionary = Rules.step(state, minf(dt, Rules.MAX_DT), _steer())
    if not result["ok"]:
        return
    state = result["state"]
    if Rules.is_over(state):
        _record_end()
    _refresh()


func _steer() -> int:
    return button_steer if button_steer != 0 else drag_steer


func _set_steer(value: int) -> void:
    button_steer = value


func _on_pointer_target(world_x: float) -> void:
    var dx: float = world_x - float(state["x"])
    drag_steer = 0 if absf(dx) < DRAG_DEAD_ZONE else int(signf(dx))


func _on_pointer_released() -> void:
    drag_steer = 0


## The rules refuse drops that are not calm; a refused press changes nothing.
func _shed(item: String) -> void:
    var result: Dictionary = Rules.shed(state, item)
    if result["ok"]:
        state = result["state"]
    _refresh()


func _toggle_pace() -> void:
    profile["pace"] = "slow" if profile["pace"] == "normal" else "normal"
    _new_run()


func _toggle_pause() -> void:
    paused = not paused
    _refresh()


func _restart() -> void:
    _new_run()


func _new_run() -> void:
    profile["runs"] = int(profile["runs"]) + 1
    state = Rules.new_river(SEED_BASE + int(profile["runs"]), String(profile["pace"]))
    recorded = false
    paused = false
    button_steer = 0
    drag_steer = 0
    Progress.save(profile)
    _refresh()


func _record_end() -> void:
    if recorded:
        return
    recorded = true
    if Rules.is_won(state):
        profile["wins"] = int(profile["wins"]) + 1
    profile["best_dist"] = maxf(float(profile["best_dist"]), float(state["dist"]))
    Progress.save(profile)


func _refresh() -> void:
    if river == null:
        return
    river.show_state(state)
    var over: bool = Rules.is_over(state)
    var percent: int = int(round(Rules.progress_ratio(state) * 100.0))
    var fluster: int = int(round(float(state["fluster"])))
    var prefix: String = "Mouth %d%%   Fluster %d / 100" % [percent, fluster]
    if over:
        prefix = "Reached the mouth. " if Rules.is_won(state) else "Fluster full. "
        prefix += "Restart to try again."
    status_label.text = prefix
    fluster_bar.value = Rules.fluster_ratio(state) * 100.0
    captain_label.text = Rules.captain_line(state)
    letting_go_label.text = Rules.letting_go_hint(state)
    var ready: float = 1.0 - float(state["cooldown"]) / Rules.drop_cooldown(state)
    cooldown_bar.value = clampf(ready, 0.0, 1.0) * 100.0
    for item in Rules.ITEMS:
        var carried: bool = (state["cargo"] as Array).has(item)
        var button: Button = shed_buttons[item]
        var label: String = str(Rules.ITEM_DATA[item]["label"])
        button.text = ("Drop " if carried else "Dropped ") + label
        button.disabled = Rules.drop_block_reason(state, item) != ""
    pace_button.text = "Pace: %s" % String(profile["pace"]).capitalize()
    pause_button.text = "Resume" if paused else "Pause"
