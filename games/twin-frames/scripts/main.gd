extends Control
## Twin Frames: two 4x4 frames of light. Swipe slides both frames together;
## tap a ringed pair to expose it. Rules live in rules.gd; this file only wires UI.

const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Gesture = preload("res://scripts/gesture.gd")
const Palette = preload("res://scripts/palette.gd")
const Hint = preload("res://scripts/hint.gd")
const Events = preload("res://scripts/events.gd")
const Records = preload("res://scripts/records.gd")
const Feedback = preload("res://scripts/feedback.gd")
const LightStrip = preload("res://scripts/light_strip.gd")

const TITLE: String = "Twin Frames"
const DIRECTION_KEYS: Dictionary = {
    KEY_LEFT: "left", KEY_A: "left", KEY_RIGHT: "right", KEY_D: "right",
    KEY_UP: "up", KEY_W: "up", KEY_DOWN: "down", KEY_S: "down",
}
const GESTURE_NONE: int = 0
const GESTURE_TOUCH: int = 1
const GESTURE_MOUSE: int = 2
const BUTTON_HEIGHT: float = 48.0
const COLUMN_GAP: int = 6
const ROW_GAP: int = 8
const AUTOPLAY_ENV: String = "QA_AUTOPLAY"
const QA_SEED: int = 20261129
const AUTOPLAY_GAP_SECONDS: float = 0.3
const AUTOPLAY_FRAME_LIMIT: int = 12
const SWIPE_TRAVEL_PX: float = 140.0
const DRAG_STEPS: int = 6

## Every sentence and template a player can read. test_glyphs.gd checks each one.
const MSG_START: String = "Swipe to slide both frames. Tap a ringed pair to expose it."
const MSG_MOVED: String = "Slid both frames. A new tile arrived."
const MSG_EXPOSED: String = "Exposed a pair. The stronger frame climbed one tier."
const MSG_NO_PAIR: String = "Those squares differ. Look for a ringed pair."
const MSG_NO_MOVE: String = "Nothing moves that way. Try another direction."
const MSG_NEW_GAME: String = "New game. Both frames are empty except for four starting tiles."
const MSG_UNDO: String = "Undid the last action. Undo is unlimited."
const MSG_UNDO_EMPTY: String = "Nothing to undo yet."
const MSG_OVER: String = "No move is left. Undo or start a new game."
const MSG_NO_SUGGESTION: String = "No move is left."
const MSG_SUGGEST_AGAIN: String = " Press Suggest again to play it."
const MSG_SUGGEST_HINT: String = "First press names a move. Press again to play it."
const MSG_FIRST_EVER: String = " First %s ever."
const MSG_LIGHT_LOG: String = "Light log"
const LABEL_RULES: String = "Rules"
const LABEL_SUGGEST: String = "Suggest"
const LABEL_SOUND: String = "Sound"
const LABEL_VIBRATION: String = "Vibration"
const SPOKEN_RULES: String = "How to play and settings"
const SPOKEN_SUGGEST: String = "Suggest a move"
const SOUND_HINT: String = "Plays soft sounds for slides, exposes and blocked moves."
const VIBRATION_HINT: String = "Gives a light vibration for slides, exposes and blocked moves."
const SCORE_TEMPLATE: String = "Score %d    Best %d"
const MOVES_TEMPLATE: String = "Moves %d    Ready pairs %d"
const OVER_TEMPLATE: String = "Score %d. Best %d."
const OVER_HELP: String = "Undo takes back the last swipe or exposure. A new game starts fresh."
const CONFIRM_TEXT: String = "Start a new game? The current board and its score will be lost."
const HELP_LINES: Array = [
    "Two frames, A and B, each hold light tiers. A swipe slides both frames the same way at once. Equal tiles in the same frame do not merge; they just bump.",
    "Tap a square where A and B hold the same tier to expose it. The stronger frame (higher total of tiers; ties go to A) climbs one tier there. The weaker frame loses that tile and its lowest neighbour.",
    "Swipe on the frames to slide them. A swipe that starts outside the frames scrolls the page. Each swipe that moves something adds one tile. Exposing costs no move. Undo is unlimited.",
    "The game ends when no swipe moves either frame and no square matches.",
]

var state: Dictionary = {}
var best: int = 0
var reduce_motion: bool = false
var text_scale: float = 1.0
var notice: String = MSG_START
var persist: bool = true
var autoplay_started: bool = false
var pending_hint: Dictionary = {}
var records: Dictionary = {}
var records_seen_before: bool = false
var board: TwinFramesBoard
var arrow_grid: GridContainer
var action_grid: GridContainer
var scroll: ScrollContainer
var score_label: Label
var status_label: Label
var undo_button: Button
var suggest_button: Button
var help_layer: Control
var over_layer: Control
var over_score_label: Label
var over_light_label: Label
var reduce_check: CheckButton
var sound_check: CheckButton
var vibration_check: CheckButton
var light_summary_label: Label
var light_counts_label: Label
var light_strip: LightStrip
var confirm: ConfirmationDialog
var text_size_buttons: Array = []
var gesture_kind: int = GESTURE_NONE
var gesture_touch_index: int = -1
var press_pos: Vector2 = Vector2.ZERO
var press_was_swipe: bool = false


func _ready() -> void:
    var saved: Dictionary = Progress.load_saved(randi())
    state = saved["state"]
    best = maxi(int(saved["best"]), int(state["score"]))
    reduce_motion = bool(saved["reduce_motion"])
    text_scale = float(saved["text_scale"])
    var light_log: Dictionary = Records.load_records()
    records_seen_before = int(light_log["games_finished"]) > 0 or int(light_log["top_tier"]) > 0
    records = Records.note_state(light_log, state)
    Feedback.load_settings()
    _build_ui()
    _apply_text_scale()
    _sync_text_size_buttons()
    _apply_row_columns()
    _refresh()
    _maybe_start_autoplay()


func _input(event: InputEvent) -> void:
    if event is InputEventKey:
        _handle_key(event as InputEventKey)
    elif event is InputEventScreenTouch:
        _handle_touch(event as InputEventScreenTouch)
    elif event is InputEventScreenDrag:
        _handle_drag(event as InputEventScreenDrag)
    elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
        _handle_mouse(event as InputEventMouseButton)
    elif event is InputEventMouseMotion and gesture_kind == GESTURE_MOUSE:
        if ((event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
            get_viewport().set_input_as_handled()


## Public entry for a slide (keys, swipes, arrow buttons, tests).
func move(direction: String) -> void:
    if _blocked():
        return
    pending_hint = {}
    _commit(Rules.apply_move(state, direction), MSG_MOVED, "move")


## Public entry for an expose tap on a cell index 0..15.
func expose_cell(cell: int) -> void:
    if _blocked():
        return
    pending_hint = {}
    if Rules.can_expose(state, cell):
        _commit(Rules.expose(state, cell), MSG_EXPOSED, "expose")
    else:
        _say(MSG_NO_PAIR)


## QA hook: a fresh, deterministic run. Never loads or writes the saved game;
## the best score and reduce-motion setting are kept as they are.
func qa_reset(seed_value: int) -> void:
    persist = false
    help_layer.visible = false
    confirm.hide()
    state = Rules.new_game(seed_value)
    pending_hint = {}
    notice = MSG_START
    _refresh()


## QA hook: the same path as the Text size control.
func qa_set_text_scale(value: float) -> void:
    _set_text_scale(value)


## QA hook: makes up to n changing moves through the normal move path.
func qa_play_moves(n: int) -> void:
    var made: int = 0
    var turn: int = 0
    var guard: int = 0
    while made < n and not bool(state["over"]) and guard < n * 8 + 8:
        guard += 1
        var direction: String = Rules.DIRECTIONS[turn % Rules.DIRECTIONS.size()]
        turn += 1
        if not bool(Rules.apply_move(state, direction)["changed"]):
            continue
        var before: int = int(state["moves"])
        move(direction)
        if int(state["moves"]) > before:
            made += 1


## Debug builds only, and only when QA_AUTOPLAY holds a positive integer.
static func autoplay_moves(debug_build: bool, env_value: String) -> int:
    if not debug_build or not env_value.is_valid_int():
        return 0
    return maxi(0, env_value.to_int())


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


## A touch that starts on the board may tap a cell (the cell receives the press)
## or swipe (the release decides). Drags that belong to a board gesture are
## consumed so the page never scrolls under a swipe.
func _handle_touch(touch: InputEventScreenTouch) -> void:
    if touch.pressed:
        if gesture_kind == GESTURE_NONE and _can_start_at(touch.position):
            _begin_gesture(GESTURE_TOUCH, touch.position, touch.index)
    elif gesture_kind == GESTURE_TOUCH and touch.index == gesture_touch_index:
        _end_gesture(touch.position)


func _handle_drag(drag: InputEventScreenDrag) -> void:
    if gesture_kind == GESTURE_TOUCH and drag.index == gesture_touch_index:
        get_viewport().set_input_as_handled()


## Emulated mouse events from a touch arrive while a touch gesture is active,
## so they are ignored there and never start a second gesture.
func _handle_mouse(mouse: InputEventMouseButton) -> void:
    if mouse.pressed:
        if gesture_kind == GESTURE_NONE and _can_start_at(mouse.position):
            _begin_gesture(GESTURE_MOUSE, mouse.position, -1)
    elif gesture_kind == GESTURE_MOUSE:
        _end_gesture(mouse.position)


func _can_start_at(point: Vector2) -> bool:
    if board == null or _blocked():
        return false
    return board.get_global_rect().has_point(point)


func _begin_gesture(kind: int, point: Vector2, touch_index: int) -> void:
    gesture_kind = kind
    gesture_touch_index = touch_index
    press_pos = point
    press_was_swipe = false


func _end_gesture(release_pos: Vector2) -> void:
    gesture_kind = GESTURE_NONE
    gesture_touch_index = -1
    var direction: String = Gesture.direction_for(release_pos - press_pos)
    if direction == "":
        return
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


func _commit(next_state: Dictionary, message: String, action: String) -> void:
    if not bool(next_state["changed"]):
        _say(MSG_NO_MOVE)
        return
    var before: Dictionary = state
    var best_before: int = best
    state = next_state
    best = maxi(best, int(state["score"]))
    _save()
    var next_log: Dictionary = Records.note_state(records, state)
    var tiers: Array = Records.newly_reached(records, next_log)
    if bool(state["over"]):
        next_log = Records.note_finished(next_log, state)
    records = next_log
    if persist and not Records.save_records(records):
        push_warning(TITLE + " could not save the light log.")
    var line: String = Events.describe(before, state, action, best_before)
    if line == "":
        line = message
    if not tiers.is_empty() and records_seen_before and not line.begins_with("First"):
        line += MSG_FIRST_EVER % Palette.TIER_NAMES[int(tiers.back())]
    _refresh()
    if not reduce_motion:
        board.pulse_new_tiles(before, state)
        if action == "expose":
            _bloom_exposed(before)
    Feedback.play("chime" if action == "expose" else "place", self)
    _say(line)


## The cell that climbed gets its bloom on the frame whose tier went up.
func _bloom_exposed(before: Dictionary) -> void:
    var cell: int = Events.exposed_cell(before, state)
    if cell < 0:
        return
    var frame: int = 0 if int(state["a"][cell]) > int(before["a"][cell]) else 1
    board.bloom(frame, cell)


func _on_undo_pressed() -> void:
    var before_size: int = (state["history"] as Array).size()
    state = Rules.undo(state)
    pending_hint = {}
    if (state["history"] as Array).size() == before_size:
        _say(MSG_UNDO_EMPTY)
        return
    _save()
    _refresh()
    Feedback.play("tap", self)
    _say(MSG_UNDO)


## First press names a move; a second press with the same suggestion plays it.
func _on_suggest_pressed() -> void:
    if _blocked():
        return
    var suggestion: Dictionary = Hint.suggest(state)
    if suggestion.is_empty():
        pending_hint = {}
        _say(MSG_NO_SUGGESTION)
        return
    if not pending_hint.is_empty() and pending_hint == suggestion:
        pending_hint = {}
        if String(suggestion["kind"]) == "expose":
            expose_cell(int(suggestion["cell"]))
        else:
            move(String(suggestion["direction"]))
        return
    pending_hint = suggestion
    if String(suggestion["kind"]) == "expose":
        var cell_button: Button = board.frame_cells[0][int(suggestion["cell"])]
        cell_button.grab_focus()
    Feedback.play("tap", self)
    _say(String(suggestion["text"]) + MSG_SUGGEST_AGAIN)


func _on_restart_pressed() -> void:
    confirm.popup_centered()


func _start_new_game() -> void:
    state = Rules.new_game(randi())
    pending_hint = {}
    _save()
    _refresh()
    Feedback.play("page", self)
    _say(MSG_NEW_GAME)


func _on_reduce_toggled(on: bool) -> void:
    reduce_motion = on
    _save()


func _on_sound_toggled(on: bool) -> void:
    Feedback.set_sound(on)


func _on_vibration_toggled(on: bool) -> void:
    Feedback.set_haptics(on)


func _set_text_scale(value: float) -> void:
    text_scale = Progress.valid_scale(value)
    _apply_text_scale()
    _sync_text_size_buttons()
    _apply_row_columns()
    _save()
    _refresh()


func _toggle_help() -> void:
    help_layer.visible = not help_layer.visible
    _refresh()


func _blocked() -> bool:
    return help_layer.visible or over_layer.visible or confirm.visible


func _say(message: String) -> void:
    notice = message
    if message == MSG_NO_MOVE or message == MSG_NO_PAIR:
        Feedback.play("error", self)
    _refresh()


func _save() -> void:
    if not persist:
        return
    if not Progress.save(best, reduce_motion, state, text_scale):
        push_warning(TITLE + " could not save local progress.")


func _refresh() -> void:
    if board == null:
        return
    score_label.text = SCORE_TEMPLATE % [int(state["score"]), best]
    var matches: Array = Rules.matches(state)
    board.render(state, matches, text_scale <= 1.0)
    undo_button.disabled = (state["history"] as Array).is_empty()
    reduce_check.set_pressed_no_signal(reduce_motion)
    var over: bool = bool(state["over"])
    over_layer.visible = over
    over_score_label.text = OVER_TEMPLATE % [int(state["score"]), best]
    var summary: String = Records.summary_line(records)
    over_light_label.text = summary
    light_summary_label.text = summary
    light_counts_label.text = Records.counts_line(records)
    light_strip.set_reached(records["reached"])
    light_strip.accessibility_name = summary
    var hint: String = MSG_OVER if over else notice
    status_label.text = "%s\n%s" % [hint, MOVES_TEMPLATE % [int(state["moves"]), matches.size()]]


## Font size in px for a base size at the current text scale.
func _font(base_px: int) -> int:
    return roundi(float(base_px) * text_scale)


## Re-applies every font size from its base size. Controls carry a "base_font"
## meta (their 100% size), so one walk covers the whole tree.
func _apply_text_scale() -> void:
    for node in find_children("*", "", true, false):
        if node.has_meta("base_font") and node.has_method("add_theme_font_size_override"):
            node.call("add_theme_font_size_override", "font_size", _font(int(node.get_meta("base_font"))))


func _sync_text_size_buttons() -> void:
    for i in range(text_size_buttons.size()):
        var button: Button = text_size_buttons[i]
        var percent: int = roundi(float(Progress.TEXT_SCALES[i]) * 100.0)
        var selected: bool = is_equal_approx(float(Progress.TEXT_SCALES[i]), text_scale)
        button.set_pressed_no_signal(selected)
        button.accessibility_name = "Text size %d percent%s" % [percent, ", selected" if selected else ""]
        Palette.style_button(button, Palette.FRAME_B if selected else Palette.BUTTON,
            Palette.DARK_INK if selected else Palette.INK)


func _maybe_start_autoplay() -> void:
    var target: int = autoplay_moves(OS.is_debug_build(), OS.get_environment(AUTOPLAY_ENV))
    if target <= 0:
        return
    autoplay_started = true
    qa_reset(QA_SEED)
    _run_autoplay(target)


## Swipes only, through real touch events, so the path matches a finger.
func _run_autoplay(target: int) -> void:
    var made: int = 0
    var turn: int = 0
    var guard: int = 0
    while made < target and not bool(state["over"]) and guard < target * 8 + 8:
        guard += 1
        var direction: String = Rules.DIRECTIONS[turn % Rules.DIRECTIONS.size()]
        turn += 1
        if not bool(Rules.apply_move(state, direction)["changed"]):
            continue
        await get_tree().create_timer(AUTOPLAY_GAP_SECONDS).timeout
        var before: int = int(state["moves"])
        _inject_swipe(direction)
        await _await_move(before)
        if int(state["moves"]) > before:
            made += 1
    print("QA_AUTOPLAY_DONE moves=%d" % made)
    # iOS does not route print() to the simulator log; the sim check polls this file.
    var marker := FileAccess.open("user://qa_autoplay_done.txt", FileAccess.WRITE)
    if marker != null:
        marker.store_string("moves=%d\n" % made)


func _await_move(before: int) -> void:
    for _i in range(AUTOPLAY_FRAME_LIMIT):
        await get_tree().process_frame
        if int(state["moves"]) > before:
            return


func _inject_swipe(direction: String) -> void:
    var start: Vector2 = board.get_global_rect().get_center()
    var travel: Vector2 = _vector_for(direction) * SWIPE_TRAVEL_PX
    _send_touch(start, true)
    var previous: Vector2 = start
    for step in range(1, DRAG_STEPS + 1):
        var here: Vector2 = start + travel * (float(step) / float(DRAG_STEPS))
        _send_drag(here, here - previous)
        previous = here
    _send_touch(previous, false)


## Input.parse_input_event takes window coordinates; the board is in canvas
## coordinates, so each point goes through the viewport transform first.
func _to_window(canvas_point: Vector2) -> Vector2:
    return get_viewport().get_final_transform() * canvas_point


func _send_touch(at: Vector2, down: bool) -> void:
    var ev := InputEventScreenTouch.new()
    ev.index = 0
    ev.position = _to_window(at)
    ev.pressed = down
    Input.parse_input_event(ev)


func _send_drag(at: Vector2, step: Vector2) -> void:
    var ev := InputEventScreenDrag.new()
    ev.index = 0
    ev.position = _to_window(at)
    ev.relative = step * get_viewport().get_final_transform().get_scale()
    Input.parse_input_event(ev)


static func _vector_for(direction: String) -> Vector2:
    match direction:
        "left":
            return Vector2.LEFT
        "right":
            return Vector2.RIGHT
        "up":
            return Vector2.UP
    return Vector2.DOWN


func _build_ui() -> void:
    var background := ColorRect.new()
    background.color = Palette.BG
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    scroll = ScrollContainer.new()
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    var margin := MarginContainer.new()
    scroll.add_child(margin)
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for pair in [["margin_left", 16], ["margin_right", 16], ["margin_top", 10], ["margin_bottom", 14]]:
        margin.add_theme_constant_override(pair[0], pair[1])
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", COLUMN_GAP)
    margin.add_child(column)
    column.add_child(_heading_block())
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
    confirm.dialog_text = CONFIRM_TEXT
    confirm.ok_button_text = "Start new game"
    confirm.set_meta("base_font", 16)
    confirm.add_theme_font_size_override("font_size", _font(16))
    confirm.confirmed.connect(_start_new_game)
    add_child(confirm)


func _heading_block() -> VBoxContainer:
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 2)
    box.add_child(_label(TITLE, 28, Palette.INK))
    score_label = _label("", 18, Palette.INK)
    box.add_child(score_label)
    return box


func _arrow_row() -> GridContainer:
    arrow_grid = _button_grid(4)
    for pair in [["Up", "up"], ["Left", "left"], ["Down", "down"], ["Right", "right"]]:
        arrow_grid.add_child(_button(pair[0], move.bind(pair[1]), Palette.BUTTON, "Swipe %s" % pair[1]))
    return arrow_grid


func _action_row() -> GridContainer:
    action_grid = _button_grid(4)
    undo_button = _button("Undo", _on_undo_pressed, Palette.BUTTON, "Undo last move")
    action_grid.add_child(undo_button)
    action_grid.add_child(_button("Restart", _on_restart_pressed, Palette.BUTTON, "Restart game"))
    action_grid.add_child(_button(LABEL_RULES, _toggle_help, Palette.BUTTON, SPOKEN_RULES))
    suggest_button = _button(LABEL_SUGGEST, _on_suggest_pressed, Palette.BUTTON, SPOKEN_SUGGEST)
    suggest_button.accessibility_description = MSG_SUGGEST_HINT
    action_grid.add_child(suggest_button)
    return action_grid


func _button_grid(columns: int) -> GridContainer:
    var grid := GridContainer.new()
    grid.columns = columns
    grid.add_theme_constant_override("h_separation", ROW_GAP)
    grid.add_theme_constant_override("v_separation", ROW_GAP)
    return grid


## Four buttons per row at 100% and 125%; two per row at 150% so the
## larger labels still fit the 414 px canvas.
func _apply_row_columns() -> void:
    var wide: bool = text_scale <= 1.25
    arrow_grid.columns = 4 if wide else 2
    action_grid.columns = 4 if wide else 2


func _build_help_layer() -> void:
    var parts: Dictionary = _overlay()
    var column: VBoxContainer = parts["column"]
    help_layer = parts["layer"]
    help_layer.visible = false
    column.add_child(_label("How to play", 24, Palette.INK))
    for line in HELP_LINES:
        column.add_child(_label(line, 16, Palette.INK))
    column.add_child(_label("Settings", 18, Palette.INK))
    column.add_child(_text_size_block())
    reduce_check = CheckButton.new()
    reduce_check.text = "Reduce motion"
    reduce_check.accessibility_name = "Reduce motion"
    reduce_check.custom_minimum_size = Vector2(0, 48)
    reduce_check.set_meta("base_font", 17)
    reduce_check.add_theme_font_size_override("font_size", _font(17))
    reduce_check.add_theme_color_override("font_color", Palette.INK)
    reduce_check.add_theme_color_override("font_hover_color", Palette.INK)
    reduce_check.add_theme_color_override("font_pressed_color", Palette.INK)
    reduce_check.add_theme_color_override("font_focus_color", Palette.INK)
    reduce_check.toggled.connect(_on_reduce_toggled)
    column.add_child(reduce_check)
    sound_check = _setting_check(LABEL_SOUND, "FeedbackSoundToggle", Feedback.sound_on, SOUND_HINT)
    sound_check.toggled.connect(_on_sound_toggled)
    column.add_child(sound_check)
    vibration_check = _setting_check(LABEL_VIBRATION, "FeedbackVibrationToggle", Feedback.haptics_on, VIBRATION_HINT)
    vibration_check.toggled.connect(_on_vibration_toggled)
    column.add_child(vibration_check)
    column.add_child(_label(MSG_LIGHT_LOG, 18, Palette.INK))
    light_summary_label = _label("", 16, Palette.INK)
    column.add_child(light_summary_label)
    light_strip = LightStrip.new()
    light_strip.name = "LightStrip"
    column.add_child(light_strip)
    light_counts_label = _label("", 16, Palette.INK)
    column.add_child(light_counts_label)
    column.add_child(_button("Close", _toggle_help, Palette.BUTTON, "Close how to play"))


## A switch styled like "Reduce motion": 48 px tall, same ink and type size.
func _setting_check(title: String, node_name: String, on: bool, description: String) -> CheckButton:
    var check := CheckButton.new()
    check.name = node_name
    check.text = title
    check.accessibility_name = title
    check.accessibility_description = description
    check.custom_minimum_size = Vector2(0, 48)
    check.set_meta("base_font", 17)
    check.add_theme_font_size_override("font_size", _font(17))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        check.add_theme_color_override(mode, Palette.INK)
    check.set_pressed_no_signal(on)
    return check


func _text_size_block() -> VBoxContainer:
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 8)
    box.add_child(_label("Text size", 17, Palette.INK))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    var group := ButtonGroup.new()
    for option in Progress.TEXT_SCALES:
        var percent: int = roundi(float(option) * 100.0)
        var button: Button = _button("%d%%" % percent, _set_text_scale.bind(option), Palette.BUTTON, "")
        button.toggle_mode = true
        button.button_group = group
        row.add_child(button)
        text_size_buttons.append(button)
    box.add_child(row)
    return box


func _build_over_layer() -> void:
    var parts: Dictionary = _overlay()
    var column: VBoxContainer = parts["column"]
    over_layer = parts["layer"]
    over_layer.visible = false
    column.add_child(_label("No moves left", 24, Palette.INK))
    over_score_label = _label("", 18, Palette.INK)
    column.add_child(over_score_label)
    over_light_label = _label("", 16, Palette.INK)
    column.add_child(over_light_label)
    column.add_child(_label(OVER_HELP, 16, Palette.INK))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    row.add_child(_button("Undo", _on_undo_pressed, Palette.BUTTON, "Undo last move"))
    row.add_child(_button("New game", _start_new_game, Palette.FRAME_B, "Start new game"))
    column.add_child(row)


## Full-screen dimmed layer with a centred card that scrolls when text is large.
## Returns {layer, column}. The layer blocks touches underneath while visible.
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
    var sheet := ScrollContainer.new()
    sheet.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    layer.add_child(sheet)
    sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var center := CenterContainer.new()
    center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    center.size_flags_vertical = Control.SIZE_EXPAND_FILL
    sheet.add_child(center)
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
    item.set_meta("base_font", size_px)
    item.add_theme_font_size_override("font_size", _font(size_px))
    item.add_theme_color_override("font_color", color)
    return item


func _button(title: String, callback: Callable, fill: Color, spoken: String) -> Button:
    var button := Button.new()
    button.text = title
    button.accessibility_name = spoken if spoken != "" else title
    button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.set_meta("base_font", 17)
    button.add_theme_font_size_override("font_size", _font(17))
    Palette.style_button(button, fill, Palette.INK if fill == Palette.BUTTON else Palette.DARK_INK)
    button.pressed.connect(callback)
    return button
