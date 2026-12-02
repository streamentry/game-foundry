extends Control
## Independently branded and controlled GDScript Hitori Grove research prototype.
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const PeerDot = preload("res://scripts/peer_dot.gd")
const Coach = preload("res://scripts/coach.gd")
const LeafMark = preload("res://scripts/leaf_mark.gd")
const SETTINGS_PATH: String = "user://settings.json"
# Tokens from DESIGN.md (icon-matched dark forest palette).
const BG = Color("#0F2A1F")
const SURFACE = Color("#173A2B")
const SURFACE_ALT = Color("#22503C")
const SHADE = Color("#061510")
const INK = Color("#E6F2DF")
const INK_MUTED = Color("#A8C6B0")
const ACCENT = Color("#A6E05A")
const ACCENT_INK = Color("#0B1F16")
const SUCCESS = Color("#7BD9A0")
const ERROR = Color("#FF9D8A")
const FOCUS = Color("#F5E68A")

var state: Dictionary = {}
## The saved journey while a daily board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note: String = ""
var level: Dictionary = {}
var history: Array = []
var cells: Array = []
## One PeerDot per cell, in cell order. Shown on the repeats of the focused number.
var peer_dots: Array = []
## One LeafMark per cell, in cell order. Visible only on the shaded squares of a solved board.
var leaf_marks: Array = []
## Square last tapped or focused, or -1. Drives the repeat dots and the status sentence.
var focus_index: int = -1
var grid: GridContainer
var board_box: Control
## Settled-line ticks: one per row (right of the grid) and one per column (below it).
var row_ticks: Array = []
var col_ticks: Array = []
var right_ticks: VBoxContainer
var bottom_ticks: HBoxContainer
## Settled result of the last refresh; a tap that adds a settled line compares against it.
var settled_prev: Dictionary = {}
const TICK_WIDTH: float = 20.0
const TICK_HEIGHT: float = 24.0
const BOARD_GAP: float = 4.0
var heading: Label
var chapter_label: Label
var caption_label: Label
var status_label: Label
var progress_label: Label
var prev_button: Button
var next_button: Button
var undo_button: Button
var hint_button: Button
var badge_label: Label
var daily_button: Button
var daily_label: Label
var reduce_motion_toggle: CheckButton
var motion := Motion.new()
## First-board coach (scripts/coach.gd): the step shown, and whether it is finished for good.
var coach_step: int = Coach.STEP_SHADE
var coach_done: bool = false
var coach_panel: PanelContainer
var coach_label: Label
var coach_skip: Button

func _ready() -> void:
    state = Progress.load_saved()
    motion.reduced_motion = _load_settings()
    var linked: int = _query_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    _build_ui()
    reduce_motion_toggle.set_pressed_no_signal(motion.reduced_motion)
    _load_level()
    # A player who closed the app while today's board was open comes back to it.
    if DailyBoard.was_open(Daily.today()):
        _enter_daily()

func _query_level() -> int:
    if not OS.has_feature("web"):
        return -1
    var query: Variant = JavaScriptBridge.eval("window.location.search", true)
    if typeof(query) != TYPE_STRING:
        return -1
    for component in str(query).trim_prefix("?").split("&"):
        var pair: PackedStringArray = component.split("=")
        if pair.size() == 2 and pair[0] == "level" and pair[1].is_valid_int():
            var index: int = int(pair[1]) - 1
            if index >= 0 and index < Factory.COUNT:
                return index
    return -1


## Reads settings.json once. Returns the reduced-motion flag and sets coach_done in the same pass.
## A missing, unreadable or invalid key counts as its default (false), so older files still load.
func _load_settings() -> bool:
    var saved: Dictionary = _read_settings()
    var coach_value: Variant = saved.get("coach_done", false)
    coach_done = typeof(coach_value) == TYPE_BOOL and coach_value
    var value: Variant = saved.get("reduced_motion", false)
    return typeof(value) == TYPE_BOOL and value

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

func _save_settings() -> void:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Hitori Grove could not save settings.")
        return
    file.store_string(JSON.stringify({"reduced_motion": motion.reduced_motion, "coach_done": coach_done}))
    file.close()

func _on_reduce_motion_toggled(on: bool) -> void:
    motion.reduced_motion = on
    _save_settings()

func _text(message: String, size_px: int, color: Color = INK) -> Label:
    var item := Label.new()
    item.text = message
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", size_px)
    item.add_theme_color_override("font_color", color)
    return item

func _box(fill: Color, radius: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.set_corner_radius_all(radius)
    return style

func _button(message: String, callback: Callable, primary: bool = false) -> Button:
    var item := Button.new()
    item.text = message
    item.accessibility_name = tr(message)
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    item.add_theme_stylebox_override("normal", _box(ACCENT if primary else SURFACE_ALT, 12))
    item.add_theme_stylebox_override("hover", _box(Color("#B8E86E") if primary else Color("#2C6149"), 12))
    item.add_theme_stylebox_override("pressed", _box(Color("#8FC94A") if primary else Color("#1A4232"), 12))
    item.add_theme_stylebox_override("disabled", _box(SURFACE, 12))
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    item.add_theme_stylebox_override("focus", focus)
    var text_color := ACCENT_INK if primary else INK
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        item.add_theme_color_override(mode, text_color)
    item.add_theme_color_override("font_disabled_color", INK_MUTED)
    item.pressed.connect(callback)
    return item

func _row() -> HBoxContainer:
    var item := HBoxContainer.new()
    item.add_theme_constant_override("separation", 8)
    return item

## The first-board coach line above the board: the current step text and a Skip button.
func _build_coach() -> PanelContainer:
    coach_panel = PanelContainer.new()
    var style := _box(SURFACE_ALT, 12)
    style.set_content_margin_all(12)
    coach_panel.add_theme_stylebox_override("panel", style)
    var row := _row()
    coach_panel.add_child(row)
    coach_label = _text("", 16)
    coach_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(coach_label)
    coach_skip = _button("Skip", _on_coach_skip)
    coach_skip.custom_minimum_size = Vector2(88, 48)
    coach_skip.size_flags_horizontal = Control.SIZE_SHRINK_END   # the step text takes the width
    coach_skip.add_theme_stylebox_override("normal", _box(SURFACE, 12))   # stands out from the SURFACE_ALT panel
    row.add_child(coach_skip)
    return coach_panel

func _coach_showing() -> bool:
    return Coach.should_show(coach_done, int(state["level"]), _in_daily()) and coach_step < Coach.STEP_DONE

func _refresh_coach() -> void:
    var showing: bool = _coach_showing()
    coach_panel.visible = showing
    if showing:
        coach_label.text = (tr("Step %d of 3: ") % (coach_step + 1)) + tr(Coach.text_for(coach_step))

func _on_coach_skip() -> void:
    coach_step = Coach.advance(coach_step, "skip")
    coach_done = true
    _save_settings()
    _refresh_coach()

func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = BG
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
    scroll.add_child(margin)
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for item in [["margin_left", 18], ["margin_right", 18], ["margin_top", 24], ["margin_bottom", 24]]:
        margin.add_theme_constant_override(item[0], item[1])
    var column := VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation", 12)
    column.add_child(_text("HITORI GROVE / QUIET INK", 16, ACCENT))
    column.add_child(_text("Leave only one of each.", 27))
    column.add_child(_text("Shade repeated numbers, but never two touching sides. Unshaded squares must stay connected. Tap: shade → keep mark → plain.", 16))
    heading = _text("", 16)
    column.add_child(heading)
    chapter_label = _text("", 16, INK_MUTED)
    column.add_child(chapter_label)
    badge_label = _text("", 16, INK_MUTED)
    column.add_child(badge_label)
    column.add_child(_build_coach())
    var centered := CenterContainer.new()
    column.add_child(centered)
    board_box = centered
    # Board area: grid with the row ticks on its right, and the column ticks below.
    var board_stack := VBoxContainer.new()
    board_stack.add_theme_constant_override("separation", int(BOARD_GAP))
    centered.add_child(board_stack)
    var top_row := HBoxContainer.new()
    top_row.add_theme_constant_override("separation", int(BOARD_GAP))
    board_stack.add_child(top_row)
    grid = GridContainer.new()
    grid.columns = 4
    grid.add_theme_constant_override("h_separation", 4)
    # Columns and cell sides are set per level in _load_level().
    grid.add_theme_constant_override("v_separation", 4)
    top_row.add_child(grid)
    right_ticks = VBoxContainer.new()
    right_ticks.add_theme_constant_override("separation", 4)
    top_row.add_child(right_ticks)
    bottom_ticks = HBoxContainer.new()
    bottom_ticks.add_theme_constant_override("separation", 4)
    board_stack.add_child(bottom_ticks)
    caption_label = _text(tr("✓ marks a row or column with no repeated unshaded number."), 16, INK_MUTED)
    column.add_child(caption_label)
    progress_label = _text("", 16)
    column.add_child(progress_label)
    status_label = _text("", 16)
    column.add_child(status_label)
    var buttons := _row()
    undo_button = _button("Undo", _undo)
    buttons.add_child(undo_button)
    buttons.add_child(_button("Restart", _restart))
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to shade one square.")
    buttons.add_child(hint_button)
    column.add_child(buttons)
    var nav := _row()
    prev_button = _button("Previous", _previous)
    next_button = _button("Next puzzle", _next, true)
    nav.add_child(prev_button)
    nav.add_child(next_button)
    column.add_child(nav)
    daily_button = _button("Today's board", _toggle_daily)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    column.add_child(daily_button)
    daily_label = _text("", 16, INK_MUTED)
    column.add_child(daily_label)
    column.add_child(_button("Copy challenge", _share))
    reduce_motion_toggle = CheckButton.new()
    reduce_motion_toggle.text = "Reduce motion"
    reduce_motion_toggle.accessibility_name = tr("Reduce motion")
    reduce_motion_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_motion_toggle.add_theme_font_size_override("font_size", 16)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        reduce_motion_toggle.add_theme_color_override(mode, INK)
    reduce_motion_toggle.toggled.connect(_on_reduce_motion_toggled)
    column.add_child(reduce_motion_toggle)
    column.add_child(_text("Shade duplicates while protecting the connected white path. No countdown, ads, or score penalty.", 16, INK_MUTED))

func _style_cell(cell: Button, mark: int) -> void:
    var fill := SHADE if mark == 1 else (SURFACE_ALT if mark == 2 else SURFACE)
    var border := ACCENT if mark == 1 else SURFACE_ALT
    for mode in ["normal", "disabled"]:
        var style := _box(fill, 8)
        style.border_color = border
        style.set_border_width_all(2)
        cell.add_theme_stylebox_override(mode, style)
    # Hover and pressed brighten or deepen the fill so touch feedback is visible.
    var hover := _box(fill.lightened(0.08), 8)
    hover.border_color = border
    hover.set_border_width_all(2)
    cell.add_theme_stylebox_override("hover", hover)
    var pressed := _box(fill.darkened(0.06), 8)
    pressed.border_color = border
    pressed.set_border_width_all(2)
    cell.add_theme_stylebox_override("pressed", pressed)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(8)
    cell.add_theme_stylebox_override("focus", focus)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        cell.add_theme_color_override(mode, INK)

## Cell side for an n x n board. The grid plus the row ticks (tick width and gap) must fit
## a 360-px content width, so the grid itself gets 336 px; no cell drops below 44 px and
## 4x4 keeps 77 px.
func _cell_side(side: int) -> float:
    var gap: float = 4.0
    var grid_budget: float = 360.0 - TICK_WIDTH - BOARD_GAP
    var fit: float = floorf((grid_budget - gap * float(side - 1)) / float(side))
    return clampf(fit, 44.0, 77.0)

## Tick labels for an n x n board: one per row on the right, one per column below.
func _build_ticks(side: int, cell_px: float) -> void:
    _clear_children(right_ticks)
    _clear_children(bottom_ticks)
    row_ticks.clear()
    col_ticks.clear()
    for i in range(side):
        var row_tick := _tick(Vector2(TICK_WIDTH, cell_px))
        right_ticks.add_child(row_tick)
        row_ticks.append(row_tick)
    for i in range(side):
        var col_tick := _tick(Vector2(cell_px, TICK_HEIGHT))
        bottom_ticks.add_child(col_tick)
        col_ticks.append(col_tick)

func _tick(min_size: Vector2) -> Label:
    var tick := Label.new()
    tick.custom_minimum_size = min_size
    tick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tick.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
    tick.add_theme_font_size_override("font_size", 16)
    tick.add_theme_color_override("font_color", ACCENT)
    return tick

func _clear_children(box: Container) -> void:
    for old in box.get_children():
        box.remove_child(old)
        old.queue_free()

## Shows the check and its spoken name on settled lines, and nothing on the others.
func _refresh_ticks() -> void:
    var lines: Dictionary = Rules.settled_lines(level, state["entries"])
    var rows: Array = lines["rows"]
    var cols: Array = lines["cols"]
    for i in range(row_ticks.size()):
        var settled: bool = i < rows.size() and bool(rows[i])
        row_ticks[i].text = "✓" if settled else ""
        row_ticks[i].accessibility_name = tr("Row %d has no repeated numbers") % (i + 1) if settled else ""
    for i in range(col_ticks.size()):
        var settled: bool = i < cols.size() and bool(cols[i])
        col_ticks[i].text = "✓" if settled else ""
        col_ticks[i].accessibility_name = tr("Column %d has no repeated numbers") % (i + 1) if settled else ""
    settled_prev = lines

## True when this tap made a row or column settled that was not settled before it.
## Call before _refresh(), which stores the new result as the previous one.
func _gained_settled_line() -> bool:
    var now: Dictionary = Rules.settled_lines(level, state["entries"])
    for key in ["rows", "cols"]:
        var after: Array = now.get(key, [])
        var before: Array = settled_prev.get(key, [])
        for i in range(after.size()):
            if bool(after[i]) and not (i < before.size() and bool(before[i])):
                return true
    return false

func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    history.clear()
    solve_note = ""
    for old in grid.get_children():
        grid.remove_child(old)
        old.queue_free()
    cells.clear()
    peer_dots.clear()
    leaf_marks.clear()
    focus_index = -1
    settled_prev = {}
    HintLog.reset_pending()
    var side: int = int(level["size"])
    grid.columns = side
    var cell_px: float = _cell_side(side)
    for index in range(side * side):
        var cell := Button.new()
        cell.custom_minimum_size = Vector2(cell_px, cell_px)
        cell.focus_mode = Control.FOCUS_ALL
        cell.add_theme_font_size_override("font_size", mini(24, floori(cell_px * 0.36)))
        cell.pressed.connect(_tap.bind(index))
        cell.focus_entered.connect(_on_cell_focused.bind(index))
        var leaf := LeafMark.new()
        leaf.name = "LeafMark"
        leaf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        leaf.visible = false
        cell.add_child(leaf)
        leaf_marks.append(leaf)
        var dot := PeerDot.new()
        dot.name = "PeerDot"
        dot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
        dot.visible = false
        cell.add_child(dot)
        peer_dots.append(dot)
        grid.add_child(cell)
        cells.append(cell)
    _build_ticks(side, cell_px)
    _refresh()
    motion.stagger_in(cells)

func _tap(index: int) -> void:
    focus_index = index
    motion.press(cells[index])
    var next: int = (int(state["entries"][index]) + 1) % 3
    _set_entry(index, next)

## One undoable mark change, used by taps and by Hint reveals.
func _set_entry(index: int, next: int) -> void:
    history.append({"entries": state["entries"].duplicate(), "unlocked": int(state["unlocked"])})
    if history.size() > 64:
        history.pop_front()
    var was_solved: bool = Rules.complete(level, state["entries"])
    var old_mark: int = int(state["entries"][index])
    var coach_was_showing: bool = _coach_showing()
    if not Progress.update(state, index, next):
        history.pop_back()
        return
    if _in_daily():
        state["unlocked"] = journey_state["unlocked"]   # a daily board never unlocks journey boards
    var solved_now: bool = not was_solved and Rules.complete(level, state["entries"])
    if solved_now:
        _on_solved()
    if coach_was_showing:
        var event: String = Coach.event_for(old_mark, int(state["entries"][index]), solved_now)
        coach_step = Coach.advance(coach_step, event)
        if coach_step == Coach.STEP_DONE:
            coach_done = true
            _save_settings()
    var line_settled: bool = _gained_settled_line()
    _save()
    _refresh()
    motion.pop(cells[index])
    if Rules.complete(level, state["entries"]):
        if not was_solved:
            motion.sweep(cells, ACCENT)
            motion.celebrate(self, grid.get_global_rect().get_center(), [ACCENT, SUCCESS, INK])
    elif _has_conflict():
        motion.shake(cells[index])
    # The row-complete sound marks a line that just became settled; the solve has its own.
    if line_settled and not Rules.complete(level, state["entries"]):
        Feedback.play("chime", self)


## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved() -> void:
    solve_note = ""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        var notes: PackedStringArray = []
        var milestone: String = Milestones.record(str(int(state["level"])), Factory.COUNT)
        if milestone != "":
            notes.append(milestone)
        var number: int = int(state["level"]) + 1
        if Chapters.is_last_in_chapter(number, Factory.COUNT):
            notes.append(str(TranslationServer.translate("Chapter complete: %s.")) % Chapters.name_of(number))
        solve_note = " ".join(notes)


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
    state = state.duplicate(true)
    Progress.set_level(state, Daily.index_for(Daily.today(), Factory.COUNT))
    _restore_daily()
    _load_level()
    DailyBoard.save(Daily.today(), true, state)


func _leave_daily() -> void:
    DailyBoard.save(Daily.today(), false, state)
    state = journey_state
    journey_state = {}
    _load_level()


## Resumes today's board saved earlier the same day, if it passes the same validation as
## the journey save and is for this board. Only its entries are used; unlocked stays.
func _restore_daily() -> void:
    var raw: Dictionary = DailyBoard.state_for(Daily.today())
    if raw.is_empty():
        return
    var saved: Dictionary = Progress.validated(raw)
    if int(saved["level"]) == int(state["level"]):
        state["entries"] = saved["entries"]


func _refresh_chapter() -> void:
    if _in_daily():
        chapter_label.text = ""
        chapter_label.visible = false
    else:
        chapter_label.text = Chapters.line(int(state["level"]) + 1, Factory.COUNT)
        chapter_label.visible = true

## First press points at a wrong mark or the line with the next shade; second press
## shades that one square through _set_entry, so Undo and saving still work.
func _hint() -> void:
    if Rules.complete(level, state["entries"]):
        return
    var index: int = int(state["level"])
    var hint: Dictionary = Hints.next_hint(level, state["entries"], Factory.reference_shades(index))
    var action: String = HintLog.step(_level_key(), str(state["entries"]), hint)
    if action == "reveal":
        var cell_index: int = int(hint["cells"][0])
        _set_entry(cell_index, int(hint["value"]))
        if not Rules.complete(level, state["entries"]):
            status_label.text = str(hint["reveal_text"])
            status_label.add_theme_color_override("font_color", ACCENT)
        (cells[cell_index] as Button).grab_focus()
        return
    status_label.text = str(hint["text"])
    status_label.add_theme_color_override("font_color", ACCENT)
    Feedback.play("tap", self)
    for i in hint["area"]:
        motion.pulse(cells[int(i)], 0.08)
    if hint["kind"] == "mistake":
        (cells[int(hint["cells"][0])] as Button).grab_focus()
    elif not hint["area"].is_empty():
        (cells[int(hint["area"][0])] as Button).grab_focus()

## Keyboard focus moves the repeat dots. Only the marks change here: a full refresh would
## overwrite a hint message that is set right after its cell gains focus.
func _on_cell_focused(index: int) -> void:
    focus_index = index
    _refresh_peers()

## Dots sit on the repeats of the focused number, and none show on a solved board.
func _refresh_peers() -> void:
    var marked: Array = []
    if focus_index >= 0 and not Rules.complete(level, state["entries"]):
        marked = Rules.peers(level, focus_index)
    for index in range(peer_dots.size()):
        (peer_dots[index] as Control).visible = marked.has(index)

## One sentence counting the unshaded repeats of the focused number, or "" when it does not apply.
func _peer_sentence() -> String:
    if focus_index < 0 or _has_conflict() or Rules.complete(level, state["entries"]):
        return ""
    if int(state["entries"][focus_index]) == 1:
        return ""
    var unshaded: int = 0
    for peer in Rules.peers(level, focus_index):
        if int(state["entries"][peer]) != 1:
            unshaded += 1
    if unshaded == 0:
        return ""
    return tr("Number %d: %d more unshaded in this row and column.") % [int(level["numbers"][focus_index]), unshaded]

func _has_conflict() -> bool:
    # A tap that creates a touching pair or cuts the white path is a rule conflict.
    return not Rules.no_adjacent_shades(state["entries"]) or not Rules.whites_connected(state["entries"])

func _undo() -> void:
    if history.is_empty():
        return
    var before: Array = state["entries"]
    var snapshot: Dictionary = history.pop_back()
    state["entries"] = snapshot["entries"]
    state["unlocked"] = snapshot["unlocked"]
    _save()
    _refresh()
    for index in range(cells.size()):
        if int(before[index]) != int(state["entries"][index]):
            motion.pop(cells[index])

func _restart() -> void:
    history.clear()
    HintLog.reset_pending()
    state["entries"] = Rules.blank(level)
    focus_index = -1
    settled_prev = {}
    _save()
    _refresh()
    motion.stagger_in(cells)

func _next() -> void:
    if _in_daily() or not Progress.can_advance(state):
        return
    Progress.set_level(state, int(state["level"]) + 1)
    _save()
    _load_level()
    motion.slide_swap(board_box, 1)

func _previous() -> void:
    if _in_daily() or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(board_box, -1)

func _refresh() -> void:
    if _in_daily():
        heading.text = tr("TODAY'S BOARD   •   %s") % str(level["name"])
    else:
        heading.text = tr("ROUND %d OF %d   •   %s") % [
            int(state["level"]) + 1, Factory.COUNT, str(level["name"])]
    _refresh_badges()
    _refresh_daily()
    _refresh_chapter()
    _refresh_coach()
    var solved: bool = Rules.complete(level, state["entries"])
    for index in range(cells.size()):
        var cell: Button = cells[index]
        var value: int = int(level["numbers"][index])
        var mark: int = int(state["entries"][index])
        if solved and mark == 1:
            cell.text = str(value) + "\n "   # digit stays in the upper half; the leaf sits below it
        else:
            cell.text = str(value) + ("\n×" if mark == 1 else ("\n" + tr("KEEP") if mark == 2 else ""))
        (leaf_marks[index] as Control).visible = solved and mark == 1
        var side: int = int(level["size"])
        cell.accessibility_name = tr("Row %d, column %d, number %d, %s") % [
            int(index / side) + 1, index % side + 1, value,
            tr("shaded") if mark == 1 else (tr("marked keep") if mark == 2 else tr("unmarked"))]
        var repeats: int = Rules.peers(level, index).size()
        if repeats > 0:
            cell.accessibility_description = tr("Repeated %d times in its row and column.") % repeats
        else:
            cell.accessibility_description = ""
        _style_cell(cell, mark)
    var shades: int = 0
    for entry in state["entries"]:
        if int(entry) == 1:
            shades += 1
    progress_label.text = tr("%d shaded squares") % shades
    status_label.text = Rules.status(level, state["entries"])
    var peer_line: String = _peer_sentence()
    if peer_line != "":
        status_label.text += " " + peer_line
    if solved and HintLog.used(_level_key()) > 0:
        status_label.text += " " + HintLog.solved_note(_level_key())
    if solved and solve_note != "":
        status_label.text += " " + solve_note
    var status_color := SUCCESS if solved else (ERROR if _has_conflict() else INK)
    status_label.add_theme_color_override("font_color", status_color)
    hint_button.disabled = solved
    undo_button.disabled = history.is_empty()
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    prev_button.disabled = _in_daily() or int(state["level"]) == 0
    _refresh_ticks()
    _refresh_peers()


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
    # Today's board keeps its own copy (G7); the journey save is only written from the journey copy.
    if _in_daily():
        DailyBoard.save(Daily.today(), true, state)
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning("Hitori Grove could not save locally.")

func _share() -> void:
    var message: String = tr("Hitori Grove: can you solve round %d?") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    status_label.text = tr("Challenge text copied where clipboard access is allowed.")

## Board content on screen that is not UI text: the current board name.
func localization_exempt() -> Array:
    var board_name: String = str(level.get("name", ""))
    return [] if board_name == "" else [board_name]
