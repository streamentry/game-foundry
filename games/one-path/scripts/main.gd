extends Control
## Independent, offline-friendly One Path Euler trail puzzle.

const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory = preload("res://scripts/graph_factory.gd")
const Rules = preload("res://scripts/trail_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const GraphBoard = preload("res://scripts/graph_board.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Coach = preload("res://scripts/coach.gd")
const ChapterProgress = preload("res://scripts/chapter_progress.gd")
const ChapterStrip = preload("res://scripts/chapter_strip.gd")
const SETTINGS_PATH: String = "user://settings.json"

## Design tokens (games/one-path/DESIGN.md section 2).
const PAPER = Color("#FBF4EB")
const SURFACE = Color("#F1E9DE")
const INK = Color("#22393E")
const MUTED = Color("#5A5552")
const ACCENT = Color("#A25138")
const ACCENT_HOVER = Color("#8A4330")
const WHITE = Color("#FFFFFF")
const PALE = Color("#F0DFD2")
const OUTLINE = Color("#B9B6AD")
const DISABLED = Color("#EAE0D4")
const SUCCESS = Color("#2A6F68")
const ERROR = Color("#9B2C2C")
const FOCUS = Color("#2A6F68")
const GLOW = Color("#F6D98A")

var state: Dictionary = {}
var graph: Dictionary = {}
var board
var name_label: Label
var chapter_label: Label
var chapter_strip: Control
## Solved journey keys (see chapter_progress.gd), re-read only on load and solve.
var chapter_solved: Dictionary = {}
var progress_label: Label
var status_label: Label
var next_button: Button
var undo_button: Button
var restart_button: Button
var hint_button: Button
var back_button: Button
var badge_label: Label
var daily_button: Button
var daily_label: Label
var reduce_motion_toggle: CheckButton
var node_buttons: Array = []
var motion := Motion.new()
## The saved journey while a daily board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
## Milestone line for the latest journey solve, shown with the solve message.
var solve_line: String = ""
## First-board coach tips (see coach.gd) and the widgets that show them.
var coach_state: Dictionary = {}
var coach_panel: PanelContainer
var coach_label: Label
var node_grid: GridContainer
var dot_letters_toggle: Button
var dot_letters_mark: DisclosureMark
var node_instructions: Label
## Whether the A-H letter chips are shown under the board (remembered in settings).
var show_dot_letters: bool = false


func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    var share_level: int = _query_level()
    if share_level >= 0:
        Progress.set_level(state, share_level)
    var settings: Dictionary = _read_settings()
    motion.reduced_motion = _setting_bool(settings, "reduced_motion")
    show_dot_letters = _setting_bool(settings, "dot_letters")
    coach_state = Coach.load_state()
    _build_ui()
    if DailyBoard.was_open(Daily.today()):
        _enter_daily()
    else:
        _load_level()


func _query_level() -> int:
    if not OS.has_feature("web"):
        return -1
    var raw: Variant = JavaScriptBridge.eval("window.location.search", true)
    if typeof(raw) != TYPE_STRING:
        return -1
    for component in str(raw).trim_prefix("?").split("&"):
        var pair: PackedStringArray = component.split("=")
        if pair.size() == 2 and pair[0] == "level" and pair[1].is_valid_int():
            var candidate: int = int(pair[1])
            if candidate >= 1 and candidate <= Factory.COUNT:
                return candidate - 1
    return -1


func _label(value: String, size_px: int, color: Color, centered: bool = false) -> Label:
    var label := Label.new()
    label.text = value
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.add_theme_font_size_override("font_size", size_px)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_focus_color", color)
    label.add_theme_color_override("font_hover_pressed_color", color)
    if centered:
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    return label


## Button weights (DESIGN.md section 5): one primary action at most; Undo is the tonal
## tool; Hint and Restart are outline; navigation is quiet text; dot letters are chips.
const KIND_PRIMARY := "primary"
const KIND_TONAL := "tonal"
const KIND_OUTLINE := "outline"
const KIND_QUIET := "quiet"
const KIND_DOT := "dot"


## Drawn disclosure triangle: points right when closed, down when open. Drawn, not a glyph,
## so it never shows as a missing-character box in the default font.
class DisclosureMark extends Control:
    var open: bool = false:
        set(value):
            open = value
            queue_redraw()
    var color: Color = Color.BLACK

    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        custom_minimum_size = Vector2(14, 14)

    func _draw() -> void:
        var points := PackedVector2Array([Vector2(4, 3), Vector2(11, 7), Vector2(4, 11)])
        if open:
            points = PackedVector2Array([Vector2(3, 4), Vector2(11, 4), Vector2(7, 11)])
        draw_colored_polygon(points, color)


## The disclosure toggle: a quiet 1 px outline, a drawn chevron at the left and the label left-aligned.
## Open shows the pale hover fill (the pressed look of a toggle), so the state is also a shape and fill cue.
func _style_disclosure(button: Button) -> void:
    button.alignment = HORIZONTAL_ALIGNMENT_LEFT
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color.TRANSPARENT
    normal.set_corner_radius_all(12)
    normal.set_border_width_all(1)
    normal.border_color = OUTLINE
    normal.content_margin_left = 44.0
    button.add_theme_stylebox_override("normal", normal)
    var hover: StyleBoxFlat = normal.duplicate()
    hover.bg_color = PALE
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", hover)
    dot_letters_mark = DisclosureMark.new()
    dot_letters_mark.color = MUTED
    dot_letters_mark.anchor_top = 0.5
    dot_letters_mark.anchor_bottom = 0.5
    dot_letters_mark.offset_left = 18
    dot_letters_mark.offset_right = 32
    dot_letters_mark.offset_top = -7
    dot_letters_mark.offset_bottom = 7
    dot_letters_mark.open = show_dot_letters
    button.add_child(dot_letters_mark)


func _button(value: String, callback: Callable, kind: String = KIND_OUTLINE) -> Button:
    var button := Button.new()
    button.text = value
    button.accessibility_name = tr(value)
    button.custom_minimum_size = Vector2(0, 48 if kind == KIND_DOT else 54)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.focus_mode = Control.FOCUS_ALL
    button.add_theme_font_size_override("font_size", 16)
    button.pressed.connect(callback)
    _style_button(button, kind)
    return button


## Applies one of the button weights. Safe to call again, so a button can change
## weight (Next becomes the primary action once a board is solved).
func _style_button(button: Button, kind: String) -> void:
    var text_color: Color = WHITE if kind == KIND_PRIMARY else (MUTED if kind == KIND_QUIET else INK)
    for name in ["font_color", "font_focus_color", "font_hover_pressed_color", "font_hover_color", "font_pressed_color"]:
        button.add_theme_color_override(name, text_color)
    button.add_theme_color_override("font_disabled_color", MUTED)
    var style := StyleBoxFlat.new()
    # Dot letters are pills (half the 48 px height); every other button has 12 px corners.
    var radius: int = 24 if kind == KIND_DOT else 12
    style.set_corner_radius_all(radius)
    style.content_margin_left = 6
    style.content_margin_right = 6
    var hover: StyleBoxFlat = style.duplicate()
    var disabled: StyleBoxFlat = style.duplicate()
    match kind:
        KIND_PRIMARY:
            style.bg_color = ACCENT
            style.shadow_color = Color(0.13, 0.22, 0.24, 0.18)
            style.shadow_size = 4
            style.shadow_offset = Vector2(0, 2)
            hover.bg_color = ACCENT_HOVER
            disabled.bg_color = DISABLED
        KIND_TONAL:
            style.bg_color = SURFACE
            style.set_border_width_all(1)
            style.border_color = INK
            hover.bg_color = PALE
            hover.set_border_width_all(1)
            hover.border_color = INK
            disabled.bg_color = DISABLED
            disabled.set_border_width_all(1)
            disabled.border_color = OUTLINE
        KIND_OUTLINE, KIND_DOT:
            style.bg_color = PAPER
            style.set_border_width_all(2)
            style.border_color = INK
            hover.bg_color = PALE
            disabled.bg_color = PAPER
            disabled.set_border_width_all(2)
            disabled.border_color = OUTLINE
        _:
            style.bg_color = Color.TRANSPARENT
            hover.bg_color = PALE
            disabled.bg_color = Color.TRANSPARENT
    button.add_theme_stylebox_override("normal", style)
    button.add_theme_stylebox_override("hover", hover)
    # Pressed sinks: smaller shadow, nudged down, so a tap reads as a physical press.
    var pressed: StyleBoxFlat = hover.duplicate()
    pressed.shadow_size = 1
    pressed.shadow_offset = Vector2(0, 1)
    button.add_theme_stylebox_override("pressed", pressed)
    disabled.shadow_size = 0
    disabled.shadow_offset = Vector2.ZERO
    button.add_theme_stylebox_override("disabled", disabled)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(radius)
    button.add_theme_stylebox_override("focus", focus)


func _row() -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    return row


func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = PAPER
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(bg)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var scroll := ScrollContainer.new()
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    (func() -> void: Feedback.attach_toggles(self)).call_deferred()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for item in [["margin_left", 18], ["margin_right", 18],
        ["margin_top", 20], ["margin_bottom", 26]]:
        margin.add_theme_constant_override(item[0], item[1])
    scroll.add_child(margin)

    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 11)
    margin.add_child(column)

    column.add_child(_label("ONE PATH  /  A QUIET LOGIC CHALLENGE", 16, ACCENT))
    column.add_child(_label("Connect every line, once.", 29, INK))
    column.add_child(_label("You can revisit dots, but never reuse a line. No timer.", 16, MUTED))
    name_label = _label("", 16, INK)
    column.add_child(name_label)
    chapter_label = _label("", 16, MUTED)
    column.add_child(chapter_label)
    chapter_strip = ChapterStrip.new()
    column.add_child(chapter_strip)
    badge_label = _label("", 16, MUTED)
    column.add_child(badge_label)

    coach_panel = PanelContainer.new()
    var coach_style := StyleBoxFlat.new()
    coach_style.bg_color = PALE
    coach_style.set_corner_radius_all(12)
    coach_style.set_content_margin_all(12)
    coach_panel.add_theme_stylebox_override("panel", coach_style)
    var coach_row := _row()
    coach_label = _label("", 16, INK)
    coach_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    coach_row.add_child(coach_label)
    var got_it := _button("Got it", _dismiss_coach)
    got_it.custom_minimum_size = Vector2(96, 54)
    got_it.size_flags_horizontal = Control.SIZE_SHRINK_END
    coach_row.add_child(got_it)
    coach_panel.add_child(coach_row)
    coach_panel.visible = false
    column.add_child(coach_panel)

    board = GraphBoard.new()
    board.custom_minimum_size = Vector2(0, 338)
    board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    board.mouse_filter = Control.MOUSE_FILTER_STOP
    board.clip_contents = true
    board.accessibility_name = tr("Graph of dots and connecting lines")
    board.accessibility_description = tr("Tap or drag along connected dots. For precise access use the named letter buttons underneath.")
    board.node_selected.connect(_select_node)
    column.add_child(board)

    progress_label = _label("", 16, INK, true)
    column.add_child(progress_label)
    status_label = _label("", 16, MUTED, true)
    column.add_child(status_label)

    # The one board-1 help line: how to tap, and that a crossing is not a turn.
    node_instructions = _label("Tap a dot, or choose dots by letter below. A crossing is never a turn unless there is a dot.", 16, MUTED)
    column.add_child(node_instructions)
    # The letter chips duplicate tapping the board, so they sit behind one quiet toggle.
    # They stay in the focus order (keyboard and switch access) once shown.
    dot_letters_toggle = _button("Choose dots by letter", _on_dot_letters_pressed, KIND_QUIET)
    dot_letters_toggle.toggle_mode = true
    # A long translation, Larger text or a wide font wraps the label instead of widening the page.
    dot_letters_toggle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    dot_letters_toggle.button_pressed = show_dot_letters
    dot_letters_toggle.accessibility_description = tr("Shows or hides the letter buttons for dots A to H.")
    _style_disclosure(dot_letters_toggle)
    column.add_child(dot_letters_toggle)
    node_grid = GridContainer.new()
    node_grid.columns = 4
    node_grid.add_theme_constant_override("h_separation", 8)
    node_grid.add_theme_constant_override("v_separation", 8)
    node_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    node_grid.visible = show_dot_letters
    column.add_child(node_grid)
    for i in range(8):
        var label_name: String = char(65 + i)
        var node_button := _button(tr("Dot %s") % label_name, _select_node.bind(i), KIND_DOT)
        node_button.accessibility_name = tr("Select dot %s") % label_name
        node_grid.add_child(node_button)
        node_buttons.append(node_button)

    var controls := _row()
    undo_button = _button("Undo", _undo, KIND_TONAL)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look next, or which line to check. Press again to draw one line.")
    restart_button = _button("Restart", _restart)
    controls.add_child(undo_button)
    controls.add_child(hint_button)
    controls.add_child(restart_button)
    # Three buttons share one row: a long translation or Larger text wraps a label inside its
    # button instead of widening the row past the screen edge.
    for action in controls.get_children():
        (action as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(controls)

    # One quiet navigation row: Previous, Next puzzle and Today's board. A flow row, so
    # at large text sizes an item wraps instead of pushing the whole column off screen.
    var travel := HFlowContainer.new()
    travel.alignment = FlowContainer.ALIGNMENT_CENTER
    travel.add_theme_constant_override("h_separation", 16)
    travel.add_theme_constant_override("v_separation", 0)
    back_button = _button("Previous", _previous, KIND_QUIET)
    next_button = _button("Next puzzle", _next, KIND_QUIET)
    daily_button = _button("Today's board", _toggle_daily, KIND_QUIET)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    back_button.size_flags_horizontal = Control.SIZE_FILL
    next_button.size_flags_horizontal = Control.SIZE_FILL
    daily_button.size_flags_horizontal = Control.SIZE_FILL
    travel.add_child(back_button)
    travel.add_child(next_button)
    travel.add_child(daily_button)
    column.add_child(travel)
    daily_label = _label("", 16, MUTED)
    column.add_child(daily_label)

    reduce_motion_toggle = CheckButton.new()
    reduce_motion_toggle.text = "Reduce motion"
    reduce_motion_toggle.accessibility_name = tr("Reduce motion")
    reduce_motion_toggle.accessibility_description = tr("Turns off board animations. Puzzle rules are unchanged.")
    reduce_motion_toggle.add_theme_font_size_override("font_size", 16)
    for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        reduce_motion_toggle.add_theme_color_override(color_name, INK)
    reduce_motion_toggle.button_pressed = motion.reduced_motion
    reduce_motion_toggle.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_motion_toggle)

    column.add_child(_button("Copy challenge", _share, KIND_QUIET))
    column.add_child(_label("Highlighted end dots show where an open trail can begin. A crossing is never a turn unless there is a dot.", 16, MUTED))


func _load_level() -> void:
    graph = Factory.make(state["level"])
    board.show_graph(graph, state["path"])
    HintLog.reset_pending()
    solve_line = ""
    chapter_solved = ChapterProgress.solved_keys()
    for i in range(node_buttons.size()):
        node_buttons[i].visible = i < graph["nodes"].size()
    motion.stagger_in(_visible_dots())
    _refresh()


func _select_node(index: int) -> void:
    board.clear_hint()
    var dot := _dot(index)
    var result: Dictionary = Rules.attempt(graph, state["path"], index)
    if dot != null:
        motion.press(dot)
    if result["ok"]:
        board.update_path(state["path"])
        if dot != null:
            motion.pop(dot)
        if Rules.complete(graph, state["path"]):
            _on_solved()
            _celebrate()
        _advance_coach()
        _save()
    else:
        motion.shake(board)
    _refresh(str(result["message"]), not result["ok"])


## Moves the first-board coach on the real moves it teaches. Saves only on change.
func _advance_coach() -> void:
    if not _coach_shown():
        return
    var next: Dictionary = coach_state
    if state["path"].size() == 1:
        next = Coach.advance(next, "first_dot")
    if state["path"].size() >= 2:
        next = Coach.advance(next, "first_line")
    if Rules.complete(graph, state["path"]):
        next = Coach.advance(next, "solved")
    if next == coach_state:
        return
    coach_state = next
    Coach.save_state(coach_state)


func _coach_shown() -> bool:
    return Coach.should_show(coach_state, int(state["level"]), int(state["unlocked"]), _in_daily())


func _dismiss_coach() -> void:
    coach_state = Coach.dismiss(coach_state)
    Coach.save_state(coach_state)
    _refresh()


## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved() -> void:
    solve_line = ""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        Progress.record_win(state)
        solve_line = Milestones.record(str(int(state["level"])), Factory.COUNT)
        chapter_solved = ChapterProgress.solved_keys()
        var number: int = int(state["level"]) + 1
        if Chapters.is_last_in_chapter(number, Factory.COUNT):
            solve_line = (solve_line + " " if not solve_line.is_empty() else "") \
                + tr("Chapter complete: %s.") % Chapters.name_of(number)


func _undo() -> void:
    board.clear_hint()
    var was_complete: bool = Rules.complete(graph, state["path"])
    var message: String = _undo_message(was_complete)
    if Rules.undo(state["path"]):
        board.update_path(state["path"])
        _save()
    if was_complete:
        solve_line = ""
    _refresh(message)


## Undo after a solve keeps the unlock (or the daily streak credit); say so plainly.
func _undo_message(was_complete: bool) -> String:
    if not was_complete:
        return tr("Last connection undone.")
    if _in_daily():
        return tr("Last connection undone. Today's solve still counts.")
    if int(state["level"]) + 1 < Factory.COUNT:
        return tr("Last connection undone. Puzzle %d stays unlocked.") % (int(state["level"]) + 2)
    return tr("Last connection undone. Your solve still counts.")


func _restart() -> void:
    state["path"] = []
    HintLog.reset_pending()
    board.clear_hint()
    board.update_path(state["path"])
    motion.stagger_in(_visible_dots())
    _save()
    _refresh(tr("Start again. Choose any valid starting dot."))


## Hint: the first press names the next dot to look at, or the line to check;
## the second press draws that one line through the normal tap path (undoable).
func _hint() -> void:
    var hint: Dictionary = Hints.next_hint(graph, state["path"])
    var action: String = HintLog.step(_level_key(), str(state["path"]), hint)
    if action == "reveal":
        var dot_index: int = int(hint["cells"][0])
        _select_node(dot_index)
        var dot := _dot(dot_index)
        if dot != null:
            dot.grab_focus()
        _refresh(str(hint["reveal_text"]))
        if not Rules.complete(graph, state["path"]):
            status_label.add_theme_color_override("font_color", INK)
            status_label.add_theme_color_override("font_focus_color", INK)
            status_label.add_theme_color_override("font_hover_pressed_color", INK)
        return
    if action == "none":
        _refresh(str(hint["text"]))
        return
    # Nudge or mistake: nothing on the board changes.
    board.show_hint(hint["area"], hint["edge"])
    for index in hint["area"]:
        var dot := _dot(int(index))
        if dot != null:
            motion.pulse(dot, 0.08)
    Feedback.play("tap", self)
    _refresh(str(hint["text"]))
    status_label.add_theme_color_override("font_color", INK)
    status_label.add_theme_color_override("font_focus_color", INK)
    status_label.add_theme_color_override("font_hover_pressed_color", INK)


func _next() -> void:
    if _in_daily() or not Progress.can_advance(state):
        return
    Progress.set_level(state, state["level"] + 1)
    _save()
    _load_level()
    motion.slide_swap(board, 1)


func _previous() -> void:
    if _in_daily() or state["level"] <= 0:
        return
    Progress.set_level(state, state["level"] - 1)
    _save()
    _load_level()
    motion.slide_swap(board, -1)


func _in_daily() -> bool:
    return not journey_state.is_empty()


## Key for hint bookkeeping: the journey board number, or today's daily key.
func _level_key() -> String:
    if _in_daily():
        return Daily.level_key(Daily.today())
    return str(int(state["level"]))


## Today's board: remember the journey, then play the shared daily board in a copy
## of the state. Pressing the same button again returns to the journey board.
func _toggle_daily() -> void:
    if _in_daily():
        _leave_daily()
    else:
        _enter_daily()


func _enter_daily() -> void:
    journey_state = state.duplicate(true)
    state = _daily_start()
    DailyBoard.save(Daily.today(), true, state)
    _load_level()


## Today's board resumes the path saved for today when it passes the game's own validation
## and is for today's board; otherwise it starts fresh. The journey unlocks are kept.
func _daily_start() -> Dictionary:
    var index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    var fresh: Dictionary = Progress.fresh()
    Progress.set_level(fresh, index)
    fresh["unlocked"] = journey_state["unlocked"]
    var saved: Dictionary = DailyBoard.state_for(Daily.today())
    if saved.is_empty():
        return fresh
    var checked: Dictionary = Progress.validated(saved)
    if int(checked["level"]) != index:
        return fresh
    checked["unlocked"] = journey_state["unlocked"]
    return checked


func _leave_daily() -> void:
    DailyBoard.save(Daily.today(), false, state)
    state = journey_state
    journey_state = {}
    _load_level()


func _dot(index: int) -> Control:
    if index < 0 or index >= node_buttons.size() or not node_buttons[index].visible:
        return null
    return node_buttons[index]


func _visible_dots() -> Array:
    var dots: Array = []
    for button in node_buttons:
        if button.visible:
            dots.append(button)
    return dots


func _celebrate() -> void:
    motion.sweep(_visible_dots(), GLOW)
    motion.celebrate(self, board.get_global_rect().get_center(), [ACCENT, SUCCESS, SURFACE])


func _read_settings() -> Dictionary:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return {}
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        return {}
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return {}
    return parser.data


func _load_settings() -> bool:
    return _setting_bool(_read_settings(), "reduced_motion")


func _setting_bool(settings: Dictionary, key: String) -> bool:
    var value: Variant = settings.get(key, false)
    return typeof(value) == TYPE_BOOL and bool(value)


## Writes every setting at once, so one switch never erases the other.
func _save_settings() -> bool:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify({"reduced_motion": motion.reduced_motion, "dot_letters": show_dot_letters}))
    file.close()
    return true


func _set_reduced_motion(on: bool) -> void:
    motion.reduced_motion = on
    if not _save_settings():
        push_warning("One Path reduce-motion setting could not be saved; it applies for this session.")


## The toggle's own state is the choice; its pressed signal carries no value.
func _on_dot_letters_pressed() -> void:
    show_dot_letters = dot_letters_toggle.button_pressed
    dot_letters_mark.open = show_dot_letters
    node_grid.visible = show_dot_letters
    if not _save_settings():
        push_warning("One Path letter-button choice could not be saved; it applies for this session.")


func _refresh(message: String = "", is_error: bool = false) -> void:
    if _in_daily():
        name_label.text = tr("TODAY'S BOARD  •  %s") % graph["name"]
    else:
        name_label.text = tr("PUZZLE %d OF %d  •  %s") % [state["level"] + 1, Factory.COUNT, graph["name"]]
    chapter_label.visible = not _in_daily()
    chapter_strip.visible = chapter_label.visible
    if chapter_label.visible:
        var level1: int = int(state["level"]) + 1
        chapter_label.text = Chapters.line(level1, Factory.COUNT) + "  •  " \
            + ChapterProgress.count_text(level1, Factory.COUNT, chapter_solved)
        chapter_strip.show_marks(ChapterProgress.chapter_marks(level1, Factory.COUNT, chapter_solved))
        chapter_strip.accessibility_name = ChapterProgress.summary(level1, Factory.COUNT, chapter_solved)
    else:
        chapter_label.text = ""
    # The first journey board is the only one that explains how to tap.
    var first_board: bool = not _in_daily() and int(state["level"]) == 0
    node_instructions.visible = first_board
    _refresh_badges()
    _refresh_daily()
    coach_panel.visible = _coach_shown()
    coach_label.text = Coach.text_for(int(coach_state["step"]))
    var done: int = maxi(0, state["path"].size() - 1)
    if state["path"].is_empty():
        progress_label.text = tr("%d of %d lines connected") % [done, graph["edges"].size()]
    else:
        progress_label.text = tr("%d of %d lines connected  •  Trail starts at dot %s") % [
            done, graph["edges"].size(), Hints.letter(int(state["path"][0]))]
    undo_button.disabled = state["path"].is_empty()
    restart_button.disabled = state["path"].is_empty()
    hint_button.disabled = Rules.complete(graph, state["path"])
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    back_button.disabled = _in_daily() or state["level"] == 0
    var solved: bool = Rules.complete(graph, state["path"])
    # After a solve, Next is the one primary action; before it, the board is the action.
    _style_button(next_button, KIND_PRIMARY if solved and not next_button.disabled else KIND_QUIET)
    var color: Color = MUTED
    if Rules.complete(graph, state["path"]):
        status_label.text = tr("Complete! Every line used exactly once.")
        var note: String = HintLog.solved_note(_level_key())
        if not note.is_empty():
            status_label.text += " " + note
        if not solve_line.is_empty():
            status_label.text += " " + solve_line
        color = SUCCESS
    elif not message.is_empty():
        status_label.text = message
        color = ERROR if is_error else MUTED
    elif state["path"].is_empty():
        # A fresh board shows its own tip (later boards only): each one introduces what is new.
        # Board 1 is covered by the help line above, so its tip stays hidden.
        status_label.text = "" if first_board else tr(str(graph["tip"]))
    else:
        var options: Array = Rules.available(graph, state["path"])
        if options.is_empty():
            status_label.text = Rules.dead_end_text(graph, state["path"])
            color = ERROR
        else:
            # Nothing to report: the progress count above says where the trail is.
            status_label.text = ""
    status_label.add_theme_color_override("font_color", color)
    status_label.add_theme_color_override("font_focus_color", color)
    status_label.add_theme_color_override("font_hover_pressed_color", color)


## Badges earned and the next goal, joined on one line under the heading.
func _refresh_badges() -> void:
    var parts: PackedStringArray = []
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if line != "":
            parts.append(line)
    badge_label.text = "  •  ".join(parts)


func _refresh_daily() -> void:
    var caption := "Back to my boards" if _in_daily() else "Today's board"
    daily_button.text = caption
    daily_button.accessibility_name = tr(caption)
    daily_label.text = Daily.status_text(Daily.today())


func _save() -> void:
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning("One Path progress could not be saved; the puzzle remains playable.")
    if _in_daily():
        DailyBoard.save(Daily.today(), true, state)


func _share() -> void:
    var message: String = tr("One Path: can you use every line once on puzzle %d?") % (state["level"] + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(state["level"] + 1)
    DisplayServer.clipboard_set(message)
    status_label.text = tr("Challenge text copied where your browser allows it.")


## Board content that is not UI text: the current board's name, shown in the heading.
func localization_exempt() -> Array:
    var board_name: String = str(graph.get("name", ""))
    return [] if board_name == "" else [board_name]


func _unhandled_key_input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    if event.keycode >= KEY_A and event.keycode <= KEY_H:
        _select_node(event.keycode - KEY_A)
        get_viewport().set_input_as_handled()
