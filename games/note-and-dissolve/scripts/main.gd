extends Control
## Note & Dissolve screen. Builds its UI in code and drives the pure rules.

const Rules = preload("res://scripts/note_rules.gd")
const Catalog = preload("res://scripts/note_catalog.gd")
const Progress = preload("res://scripts/progress.gd")
const Board = preload("res://scripts/courtyard_board.gd")

const MARGIN: int = 16
const FONT_SIZE: int = 22
const TITLE_SIZE: int = 28
const BUTTON_HEIGHT: float = 56.0
const LABEL_BUTTON_HEIGHT: float = 72.0
const COLOR_SAND: Color = Color("#F4EFE6")
const COLOR_INK: Color = Color("#1D262B")
const COLOR_WHITE: Color = Color("#FFFFFF")
const COLOR_GROUND: Color = Color("#E9E1CF")

var state: Dictionary = {}
var progress: Dictionary = {}
var board = null
var status_label: Label = null
var message_label: Label = null
var label_buttons: Dictionary = {}
var pace_buttons: Dictionary = {}
var restart_button: Button = null
var _scored: bool = false


func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    progress = Progress.load_saved()
    _build_ui()
    _start_new_session()


func _process(delta: float) -> void:
    advance(delta)


## Moves the session forward by delta seconds and redraws the screen.
func advance(delta: float) -> void:
    if Rules.step(state, delta):
        _check_end()
    _refresh()


# --- Session flow ------------------------------------------------------------

func _start_new_session() -> void:
    var seed_value: int = Progress.take_seed(progress)
    _begin(seed_value)
    Progress.save(progress)


func _begin(seed_value: int) -> void:
    state = Rules.new_session(seed_value, int(progress["pace"]))
    _scored = false
    _refresh()


func _check_end() -> void:
    if not (Rules.is_over(state) or Rules.is_clear(state)) or _scored:
        return
    _scored = true
    if Rules.is_clear(state):
        Progress.record_clear(progress)
        _set_message("Cleared. Every thought was noted or dissolved. Start again when ready.")
    else:
        _set_message("The centre filled with clutter. Start again when ready.")
    Progress.save(progress)


func _on_label_pressed(label: String) -> void:
    var result: Dictionary = Rules.note(state, label)
    if result["ok"]:
        _set_message("Noted: the %s thought dissolved." % Catalog.text_of(label))
    else:
        _set_message(String(result["reason"]))
    _refresh()
    _check_end()


func _on_strike(id: int) -> void:
    _report(Rules.strike(state, id), "Struck: it split into two.")


func _on_grab(id: int) -> void:
    _report(Rules.grab(state, id), "Grabbed: it split into two. The number fades and is not a score.")


func _report(result: Dictionary, success: String) -> void:
    _set_message(success if result["ok"] else String(result["reason"]))
    _refresh()
    _check_end()


func _on_pace_pressed(pace: int) -> void:
    progress["pace"] = pace
    Progress.save(progress)
    _begin(int(state["seed"]))
    _set_message("Pace set to %s. This session restarts with the same thoughts." % _pace_name(pace))


func _on_restart_pressed() -> void:
    _start_new_session()
    _set_message("New session. Watch the ring.")


func _pace_name(pace: int) -> String:
    return "Slow" if pace == Rules.PACE_SLOW else "Normal"


# --- Display -----------------------------------------------------------------

func _refresh() -> void:
    if board == null or state.is_empty():
        return
    board.set_state(state)
    status_label.text = "Clutter %d of %d  |  To come %d" % [
        int(state["clutter"]), Rules.CLUTTER_LIMIT, Rules.remaining_to_arrive(state)]
    for pace in pace_buttons:
        pace_buttons[pace].button_pressed = (int(pace) == int(state["pace"]))


func _set_message(text: String) -> void:
    message_label.text = text


# --- UI construction ---------------------------------------------------------

func _build_ui() -> void:
    var backdrop := ColorRect.new()
    backdrop.color = COLOR_SAND
    backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(backdrop)
    var margin := MarginContainer.new()
    margin.set_anchors_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "top", "right", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, MARGIN)
    add_child(margin)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 8)
    margin.add_child(column)
    column.add_child(_text_label("Note & Dissolve", TITLE_SIZE))
    column.add_child(_text_label("Note a thought once it is inside the ring: press its label. "
        + "Hold a gold thought to grab it. Tap a red one to strike it. Both split it in two. "
        + "Keep the centre clear.", FONT_SIZE, true))
    status_label = _text_label("", FONT_SIZE)
    column.add_child(status_label)
    message_label = _text_label("", FONT_SIZE, true)
    column.add_child(message_label)
    column.add_child(_pace_row())
    board = Board.new()
    board.size_flags_vertical = Control.SIZE_EXPAND_FILL
    board.custom_minimum_size = Vector2(0, 240)
    board.strike_requested.connect(_on_strike)
    board.grab_requested.connect(_on_grab)
    board.hint_requested.connect(_set_message)
    column.add_child(board)
    column.add_child(_label_grid())
    restart_button = _plain_button("New session")
    restart_button.pressed.connect(_on_restart_pressed)
    column.add_child(restart_button)


func _text_label(text: String, font_size: int, wrap: bool = false) -> Label:
    var label := Label.new()
    label.text = text
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", COLOR_INK)
    return label


func _pace_row() -> Control:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    for pace in [Rules.PACE_SLOW, Rules.PACE_NORMAL]:
        var button := Button.new()
        button.text = _pace_name(pace)
        button.toggle_mode = true
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        _style(button, COLOR_GROUND, COLOR_INK, COLOR_INK, COLOR_SAND, BUTTON_HEIGHT)
        button.pressed.connect(_on_pace_pressed.bind(pace))
        pace_buttons[pace] = button
        row.add_child(button)
    return row


func _label_grid() -> Control:
    var grid := VBoxContainer.new()
    grid.add_theme_constant_override("separation", 8)
    var pairs: Array = [[Catalog.WANTING, Catalog.PLANNING],
        [Catalog.ANGER, Catalog.WORRY]]
    for pair in pairs:
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        for label in pair:
            row.add_child(_label_button(String(label)))
        grid.add_child(row)
    grid.add_child(_label_button(Catalog.REMEMBERING))
    return grid


func _label_button(label: String) -> Button:
    var button := Button.new()
    button.text = "%s\n%s" % [Catalog.text_of(label), Catalog.shape_of(label)]
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var group: String = Catalog.group_of(label)
    var background: Color = Board.COLOR_NEUTRAL
    var text_color: Color = COLOR_WHITE
    if group == Catalog.GROUP_CRAVING:
        background = Board.COLOR_CRAVING
        text_color = COLOR_INK
    elif group == Catalog.GROUP_AVERSION:
        background = Board.COLOR_AVERSION
    _style(button, background, text_color, background.darkened(0.2), text_color, LABEL_BUTTON_HEIGHT)
    button.pressed.connect(_on_label_pressed.bind(label))
    label_buttons[label] = button
    return button


func _plain_button(text: String) -> Button:
    var button := Button.new()
    button.text = text
    _style(button, COLOR_GROUND, COLOR_INK, COLOR_INK.lightened(0.15), COLOR_INK, BUTTON_HEIGHT)
    return button


func _style(button: Button, background: Color, text_color: Color,
        pressed_background: Color, pressed_text: Color, height: float) -> void:
    button.custom_minimum_size = Vector2(0, height)
    button.add_theme_font_size_override("font_size", FONT_SIZE)
    for colour_name in ["font_color", "font_hover_color", "font_focus_color"]:
        button.add_theme_color_override(colour_name, text_color)
    button.add_theme_color_override("font_pressed_color", pressed_text)
    button.add_theme_color_override("font_hover_pressed_color", pressed_text)
    button.add_theme_stylebox_override("normal", _box(background, COLOR_INK, 1))
    button.add_theme_stylebox_override("hover", _box(background.lightened(0.08), COLOR_INK, 1))
    button.add_theme_stylebox_override("pressed", _box(pressed_background, COLOR_INK, 1))
    button.add_theme_stylebox_override("focus", _box(background, COLOR_INK, 3))


func _box(background: Color, border: Color, border_width: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = background
    box.border_color = border
    box.set_border_width_all(border_width)
    box.set_corner_radius_all(10)
    return box
