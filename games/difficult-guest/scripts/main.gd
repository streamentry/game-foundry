extends Control
## Builds the tea-stall screen in code and drives the pure rules in guest_rules.gd.

const Rules = preload("res://scripts/guest_rules.gd")
const Data = preload("res://scripts/guests.gd")
const Progress = preload("res://scripts/progress.gd")
const StallBoard = preload("res://scripts/stall_board.gd")

const MARGIN: int = 16
const FONT_BODY: int = 22
const FONT_TITLE: int = 30
const OPTION_HEIGHT: float = 96.0
const ACTION_HEIGHT: float = 60.0
const OPTION_SLOTS: int = 4
const NIGHT_BASE_SEED: int = 1000
const NIGHT_SEED_STEP: int = 7919
const OUTCOME_CUES: Dictionary = {"revealed": "Revealed", "stormed": "Walked out", "left": "Left"}
const WITTY_FILL: Color = Color("#F3DDBF")
const WITTY_EDGE: Color = Color("#A4561A")
const LISTEN_FILL: Color = Color("#DCEBE6")
const LISTEN_EDGE: Color = Color("#2E6F6A")
const INK: Color = Color("#22203A")

var data: Dictionary = {}
var state: Dictionary = {}
var options_now: Array = []
var option_buttons: Array = []
var tea_button: Button
var pace_button: Button
var restart_button: Button
var next_button: Button
var board: Control
var header_label: Label
var line_label: Label
var note_label: Label
var progress_label: Label
var ledger_label: Label


func _ready() -> void:
    data = Progress.load_saved()
    state = _new_night()
    _build_ui()
    _refresh()


func _process(delta: float) -> void:
    if state.is_empty() or Rules.is_night_over(state):
        return
    var before: float = float(state["typed"])
    state = Rules.step(state, delta, String(data["pace"]))
    if float(state["typed"]) != before:
        line_label.text = Rules.visible_text(state)


func _new_night() -> Dictionary:
    var seed_value: int = NIGHT_BASE_SEED + int(data["nights"]) * NIGHT_SEED_STEP
    return Rules.new_night(seed_value, data["revealed"])


func _build_ui() -> void:
    var margin := MarginContainer.new()
    margin.set_anchors_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "top", "right", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, MARGIN)
    add_child(margin)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    margin.add_child(scroll)
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 10)
    scroll.add_child(column)
    _add_label(column, "The Difficult Guest", FONT_TITLE)
    _add_label(column, "A late-night tea stall at a crossroads. Guests come one at a time. Listen to find the worry under the complaint. Witty replies win the moment and lose the guest.", FONT_BODY)
    header_label = _add_label(column, "", FONT_BODY)
    board = StallBoard.new()
    board.custom_minimum_size = Vector2(0, 170)
    column.add_child(board)
    line_label = _add_label(column, "", FONT_BODY)
    line_label.mouse_filter = Control.MOUSE_FILTER_STOP
    line_label.gui_input.connect(_on_line_input)
    for slot in range(OPTION_SLOTS):
        var button := _make_option_button()
        button.pressed.connect(_on_option_pressed.bind(slot))
        column.add_child(button)
        option_buttons.append(button)
    tea_button = _make_button(ACTION_HEIGHT)
    tea_button.text = "Pour tea (a quiet beat)"
    tea_button.pressed.connect(_on_tea_pressed)
    column.add_child(tea_button)
    note_label = _add_label(column, "", FONT_BODY)
    next_button = _make_button(ACTION_HEIGHT)
    next_button.pressed.connect(_on_next_pressed)
    column.add_child(next_button)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    column.add_child(row)
    pace_button = _make_button(ACTION_HEIGHT)
    pace_button.pressed.connect(_on_pace_pressed)
    row.add_child(pace_button)
    restart_button = _make_button(ACTION_HEIGHT)
    restart_button.text = "Restart night"
    restart_button.pressed.connect(_on_restart_pressed)
    row.add_child(restart_button)
    progress_label = _add_label(column, "", FONT_BODY)
    ledger_label = _add_label(column, "", FONT_BODY)


func _add_label(parent: Control, text: String, font_size: int) -> Label:
    var label := Label.new()
    label.text = text
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    label.add_theme_font_size_override("font_size", font_size)
    parent.add_child(label)
    return label


func _make_button(height: float) -> Button:
    var button := Button.new()
    button.custom_minimum_size = Vector2(0, height)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", FONT_BODY)
    return button


func _make_option_button() -> Button:
    var button := _make_button(OPTION_HEIGHT)
    var caption := Label.new()
    caption.set_anchors_preset(Control.PRESET_FULL_RECT)
    caption.offset_left = 14.0
    caption.offset_right = -14.0
    caption.offset_top = 6.0
    caption.offset_bottom = -6.0
    caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    caption.add_theme_font_size_override("font_size", FONT_BODY)
    caption.add_theme_color_override("font_color", INK)
    button.add_child(caption)
    button.set_meta("caption", caption)
    return button


func _refresh() -> void:
    var over: bool = Rules.is_night_over(state)
    var done: bool = String(state["phase"]) == "done"
    options_now = Rules.options(state)
    header_label.text = _header_text(over)
    board.call("set_view", _board_view())
    line_label.text = "The night is over. The kettle is cold and the lantern is low." if over else Rules.visible_text(state)
    note_label.text = String(state["note"])
    for slot in range(option_buttons.size()):
        _set_option(option_buttons[slot], slot)
    tea_button.disabled = over or done
    next_button.visible = over or done
    next_button.text = "Start a new night" if over else "Next guest"
    pace_button.text = "Pace: " + ("Slow" if String(data["pace"]) == "slow" else "Normal")
    progress_label.text = "Guests revealed across nights: %d of %d" % [_revealed_count(), Data.IDS.size()]
    ledger_label.text = _ledger_text()


func _header_text(over: bool) -> String:
    if over:
        return "Night complete. Read the ledger, then start a new night."
    var guest_id: String = Rules.current_guest(state)
    var guest: Dictionary = Data.GUESTS[guest_id]
    return "Guest %d of %d: %s, %s. Openness %d; they open up at %d." % [
        int(state["index"]) + 1, Data.IDS.size(), guest["name"], guest["role"],
        int(state["openness"]), int(guest["threshold"])]


func _board_view() -> Dictionary:
    var guest_id: String = Rules.current_guest(state)
    var threshold: int = 0
    if not guest_id.is_empty():
        threshold = int(Data.GUESTS[guest_id]["threshold"])
    return {
        "openness": int(state["openness"]),
        "threshold": threshold,
        "calm": int(state["calm"]),
        "over": Rules.is_night_over(state),
        "outcome": String(state["outcome"]),
    }


func _set_option(button: Button, slot: int) -> void:
    var shown: bool = slot < options_now.size()
    button.visible = shown
    if not shown:
        return
    var option: Dictionary = options_now[slot]
    var witty: bool = String(option["kind"]) == "react"
    var caption: Label = button.get_meta("caption")
    caption.text = ("Witty: " if witty else "Listen: ") + String(option["text"])
    button.accessibility_name = caption.text
    var fill: Color = WITTY_FILL if witty else LISTEN_FILL
    var edge: Color = WITTY_EDGE if witty else LISTEN_EDGE
    var border: int = 4 if witty else 2
    for style_name in ["normal", "hover", "pressed", "focus"]:
        button.add_theme_stylebox_override(style_name, _style(fill, edge, border))


func _style(fill: Color, edge: Color, border: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.border_color = edge
    box.set_border_width_all(border)
    box.set_corner_radius_all(10)
    box.content_margin_left = 12.0
    box.content_margin_right = 12.0
    return box


func _ledger_text() -> String:
    var lines: Array = ["Ledger of the night"]
    for entry in state["ledger"]:
        var guest: Dictionary = Data.GUESTS[String(entry["guest"])]
        lines.append("%s (%s): %s" % [guest["name"], OUTCOME_CUES[String(entry["outcome"])], entry["line"]])
    if lines.size() == 1:
        lines.append("Nobody has settled yet.")
    return "\n".join(PackedStringArray(lines))


func _revealed_count() -> int:
    var revealed: Dictionary = data["revealed"]
    return revealed.size()


func _save() -> void:
    Progress.save(data)


func _on_option_pressed(slot: int) -> void:
    if slot >= options_now.size():
        return
    var result: Dictionary = Rules.choose(state, String(options_now[slot]["id"]))
    if not bool(result["ok"]):
        return
    state = result["state"]
    if String(state["phase"]) == "done":
        data["revealed"] = state["revealed"]
        _save()
    _refresh()


func _on_tea_pressed() -> void:
    var result: Dictionary = Rules.pour_tea(state)
    if bool(result["ok"]):
        state = result["state"]
        _refresh()


func _on_next_pressed() -> void:
    if Rules.is_night_over(state):
        data["nights"] = int(data["nights"]) + 1
        _save()
        state = _new_night()
    else:
        var result: Dictionary = Rules.next_guest(state)
        if not bool(result["ok"]):
            return
        state = result["state"]
    _refresh()


func _on_pace_pressed() -> void:
    data["pace"] = "normal" if String(data["pace"]) == "slow" else "slow"
    _save()
    _refresh()


func _on_restart_pressed() -> void:
    state = _new_night()
    _refresh()


func _on_line_input(event: InputEvent) -> void:
    if not (event is InputEventMouseButton or event is InputEventScreenTouch):
        return
    if event.get("pressed") != true:
        return
    state = Rules.skip_typing(state)
    line_label.text = Rules.visible_text(state)
