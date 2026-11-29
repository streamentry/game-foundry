extends Control
## Twin Frames: two 4x4 frames of light. Swipe slides both frames together;
## tap a ringed pair to expose it. Rules live in rules.gd; this file only wires UI.

const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Gesture = preload("res://scripts/gesture.gd")
const Palette = preload("res://scripts/palette.gd")

const TITLE: String = "Twin Frames"
const DIRECTION_KEYS: Dictionary = {
    KEY_LEFT: "left", KEY_A: "left", KEY_RIGHT: "right", KEY_D: "right",
    KEY_UP: "up", KEY_W: "up", KEY_DOWN: "down", KEY_S: "down",
}

var state: Dictionary = {}
var best: int = 0
var reduce_motion: bool = false
var notice: String = "Swipe to slide both frames."
var board: TwinFramesBoard
var score_label: Label
var status_label: Label
var undo_button: Button
var help_layer: Control
var over_layer: Control
var over_score_label: Label
var reduce_check: CheckButton
var confirm: ConfirmationDialog
var pressing: bool = false
var press_pos: Vector2 = Vector2.ZERO
var press_was_swipe: bool = false


func _ready() -> void:
    var saved: Dictionary = Progress.load_saved(randi())
    state = saved["state"]
    best = maxi(int(saved["best"]), int(state["score"]))
    reduce_motion = bool(saved["reduce_motion"])
    _build_ui()
    _refresh()


func _input(event: InputEvent) -> void:
    if event is InputEventKey:
        _handle_key(event as InputEventKey)
    elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
        _handle_mouse(event as InputEventMouseButton)


## Public entry for a slide (keys, swipes, arrow buttons, tests).
func move(direction: String) -> void:
    if _blocked():
        return
    _commit(Rules.apply_move(state, direction), "Slid both frames. A new tile arrived.")


## Public entry for an expose tap on a cell index 0..15.
func expose_cell(cell: int) -> void:
    if _blocked():
        return
    if Rules.can_expose(state, cell):
        _commit(Rules.expose(state, cell), "Exposed a pair. The stronger frame climbed one tier.")
    else:
        _say("That square does not match in both frames. Look for a ringed pair.")


func _handle_key(key: InputEventKey) -> void:
    if not key.pressed or key.echo:
        return
    if key.keycode == KEY_ESCAPE and help_layer.visible:
        help_layer.visible = false
        _refresh()
        get_viewport().set_input_as_handled()
        return
    var direction: String = DIRECTION_KEYS.get(key.keycode, "")
    if direction == "":
        return
    get_viewport().set_input_as_handled()
    move(direction)


func _handle_mouse(mouse: InputEventMouseButton) -> void:
    if mouse.pressed:
        pressing = true
        press_pos = mouse.position
        press_was_swipe = false
        return
    if not pressing:
        return
    pressing = false
    var direction: String = Gesture.direction_for(mouse.position - press_pos)
    if direction != "":
        press_was_swipe = true
        _clear_swipe_flag.call_deferred()
        move(direction)


## Runs after this release event's GUI pass, so a keyboard tap later is not blocked.
func _clear_swipe_flag() -> void:
    press_was_swipe = false


## Called by a cell Button's pressed signal. A swipe that ends on a cell is not a tap.
func _on_cell_tapped(_frame: int, cell: int) -> void:
    if press_was_swipe:
        return
    expose_cell(cell)


func _commit(next_state: Dictionary, message: String) -> void:
    if not bool(next_state["changed"]):
        _say("Nothing moves that way. Try another direction, or tap a ringed pair.")
        return
    var before: Dictionary = state
    state = next_state
    best = maxi(best, int(state["score"]))
    _save()
    _refresh()
    if not reduce_motion:
        board.pulse_new_tiles(before, state)
    _say(message)


func _on_undo_pressed() -> void:
    var before_size: int = (state["history"] as Array).size()
    state = Rules.undo(state)
    if (state["history"] as Array).size() == before_size:
        _say("Nothing to undo yet.")
        return
    _save()
    _refresh()
    _say("Undid the last action. Undo is unlimited.")


func _on_restart_pressed() -> void:
    confirm.popup_centered()


func _start_new_game() -> void:
    state = Rules.new_game(randi())
    _save()
    _refresh()
    _say("New game. Both frames are empty except for four starting tiles.")


func _on_reduce_toggled(on: bool) -> void:
    reduce_motion = on
    _save()


func _toggle_help() -> void:
    help_layer.visible = not help_layer.visible
    _refresh()


func _blocked() -> bool:
    return help_layer.visible or over_layer.visible or confirm.visible


func _say(message: String) -> void:
    notice = message
    _refresh()


func _save() -> void:
    if not Progress.save(best, reduce_motion, state):
        push_warning(TITLE + " could not save local progress.")


func _refresh() -> void:
    if board == null:
        return
    score_label.text = "Score %d    Best %d" % [int(state["score"]), best]
    var matches: Array = Rules.matches(state)
    board.render(state, matches)
    undo_button.disabled = (state["history"] as Array).is_empty()
    reduce_check.set_pressed_no_signal(reduce_motion)
    var over: bool = bool(state["over"])
    over_layer.visible = over
    over_score_label.text = "Score %d. Best %d." % [int(state["score"]), best]
    status_label.text = "%s\nMoves %d    Ready pairs %d" % [_status_hint(over, matches), int(state["moves"]), matches.size()]


func _status_hint(over: bool, matches: Array) -> String:
    if over:
        return "No move is left. Undo or start a new game."
    if not matches.is_empty():
        return "%s Tap a ringed pair to expose it." % notice
    return notice


func _build_ui() -> void:
    var background := ColorRect.new()
    background.color = Palette.BG
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var scroll := ScrollContainer.new()
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    var margin := MarginContainer.new()
    scroll.add_child(margin)
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for pair in [["margin_left", 16], ["margin_right", 16], ["margin_top", 12], ["margin_bottom", 20]]:
        margin.add_theme_constant_override(pair[0], pair[1])
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 8)
    margin.add_child(column)
    column.add_child(_heading_row())
    board = TwinFramesBoard.new()
    column.add_child(board)
    board.build(_on_cell_tapped)
    status_label = _label("", 16, Palette.INK_MUTED)
    column.add_child(status_label)
    column.add_child(_arrow_row())
    column.add_child(_action_row())
    _build_help_layer()
    _build_over_layer()
    confirm = ConfirmationDialog.new()
    confirm.dialog_text = "Start a new game? The current board and its score will be lost."
    confirm.ok_button_text = "Start new game"
    confirm.confirmed.connect(_start_new_game)
    add_child(confirm)


func _heading_row() -> VBoxContainer:
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 2)
    box.add_child(_label("Twin Frames", 28, Palette.INK))
    score_label = _label("", 18, Palette.INK)
    box.add_child(score_label)
    return box


func _arrow_row() -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    for pair in [["Up", "up"], ["Left", "left"], ["Down", "down"], ["Right", "right"]]:
        row.add_child(_button(pair[0], move.bind(pair[1]), Palette.BUTTON))
    return row


func _action_row() -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    undo_button = _button("Undo", _on_undo_pressed, Palette.BUTTON)
    row.add_child(undo_button)
    row.add_child(_button("Restart", _on_restart_pressed, Palette.BUTTON))
    row.add_child(_button("How to play", _toggle_help, Palette.BUTTON))
    return row


func _build_help_layer() -> void:
    var parts: Dictionary = _overlay()
    var column: VBoxContainer = parts["column"]
    help_layer = parts["layer"]
    help_layer.visible = false
    column.add_child(_label("How to play", 24, Palette.INK))
    column.add_child(_label("Two frames, A and B, each hold light tiers. A swipe slides both frames the same way at once. Equal tiles in the same frame do not merge; they just bump.", 16, Palette.INK))
    column.add_child(_label("Tap a square where A and B hold the same tier to expose it. The stronger frame (higher total of tiers; ties go to A) climbs one tier there. The weaker frame loses that tile and its lowest neighbour.", 16, Palette.INK))
    column.add_child(_label("After each swipe that moves something, one tile appears, alternating frames. Exposing costs no move. Undo is unlimited.", 16, Palette.INK))
    column.add_child(_label("The game ends when no swipe moves either frame and no square matches.", 16, Palette.INK))
    reduce_check = CheckButton.new()
    reduce_check.text = "Reduce motion"
    reduce_check.accessibility_name = "Reduce motion"
    reduce_check.custom_minimum_size = Vector2(0, 48)
    reduce_check.add_theme_font_size_override("font_size", 17)
    reduce_check.add_theme_color_override("font_color", Palette.INK)
    reduce_check.add_theme_color_override("font_hover_color", Palette.INK)
    reduce_check.add_theme_color_override("font_pressed_color", Palette.INK)
    reduce_check.add_theme_color_override("font_focus_color", Palette.INK)
    reduce_check.toggled.connect(_on_reduce_toggled)
    column.add_child(reduce_check)
    column.add_child(_button("Close", _toggle_help, Palette.BUTTON))


func _build_over_layer() -> void:
    var parts: Dictionary = _overlay()
    var column: VBoxContainer = parts["column"]
    over_layer = parts["layer"]
    over_layer.visible = false
    column.add_child(_label("No moves left", 24, Palette.INK))
    over_score_label = _label("", 18, Palette.INK)
    column.add_child(over_score_label)
    column.add_child(_label("Undo takes back the last swipe or exposure. A new game starts fresh.", 16, Palette.INK))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    row.add_child(_button("Undo", _on_undo_pressed, Palette.BUTTON))
    row.add_child(_button("New game", _start_new_game, Palette.FRAME_B))
    column.add_child(row)


## Full-screen dimmed layer with a centred card. Returns {layer, column}.
## The layer blocks touches underneath while it is visible.
func _overlay() -> Dictionary:
    var layer := Control.new()
    layer.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(layer)
    layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var shade := ColorRect.new()
    shade.color = Color(0, 0, 0, 0.6)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(shade)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var center := CenterContainer.new()
    layer.add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var card := PanelContainer.new()
    card.custom_minimum_size = Vector2(340, 0)
    card.add_theme_stylebox_override("panel", Palette.box(Palette.PANEL, Palette.PANEL_EDGE, 2, 16))
    center.add_child(card)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    card.add_child(column)
    return {"layer": layer, "column": column}


func _label(text_value: String, size_px: int, color: Color) -> Label:
    var item := Label.new()
    item.text = text_value
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", size_px)
    item.add_theme_color_override("font_color", color)
    return item


func _button(title: String, callback: Callable, fill: Color) -> Button:
    var button := Button.new()
    button.text = title
    button.accessibility_name = title
    button.custom_minimum_size = Vector2(0, 52)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 17)
    Palette.style_button(button, fill, Palette.INK if fill == Palette.BUTTON else Palette.DARK_INK)
    button.pressed.connect(callback)
    return button


