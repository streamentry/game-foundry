extends Control
## Original independent offline-first mobile puzzle experiment.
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
const Skyline = preload("res://scripts/skyline.gd")

const TITLE: String = "Kuromasu Windows"
const SETTINGS_PATH: String = "user://settings.json"
## Palette follows icon.png: plum ground, rose lit cells, dark shaded cells.
const PAPER: Color = Color("#2A0A31")        # background
const INK: Color = Color("#FFF4F8")          # text, 14.3:1 on SOFT
const ACCENT: Color = Color("#F58DB9")       # primary button fill
const PANE: Color = Color("#FFF1DC")         # lit window pane (white cell)
const ACCENT_INK: Color = Color("#2A0A31")   # text on ACCENT and CLUE, 7.9:1; window frame
const SECONDARY: Color = Color("#FFE3A3")    # focus ring (gold), never a state
const SOFT: Color = Color("#3B1442")         # surface: unknown cells, secondary buttons
const SURFACE_ALT: Color = Color("#4F1E57")
const SHADE: Color = Color("#12030F")        # black (shaded) cell
const TONAL: Color = Color("#E8A9CB")        # Undo only: soft accent tint, ACCENT_INK text
const INK_MUTED: Color = Color("#E3B9D2")
const CLUE: Color = Color("#FFD3E6")         # fixed numbered clue
const SUCCESS: Color = Color("#9BE7C4")
const ERROR: Color = Color("#FF9E8C")
const CELL_SIDE: int = 76
## Smallest cell on a 375-px phone: a 7x7 board still fits 343 px (7 * 45 + 6 * 4 gaps).
const CELL_MIN: int = 44
## Two 16-px page gutters (see _build_ui). The board fits the viewport width minus these.
const PAGE_INSET: int = 32

var state: Dictionary = {}
var level: Dictionary = {}
var history: Array = []
var cells: Array = []
var grid: GridContainer
var heading: Label
var chapter_label: Label
var status_label: Label
var progress_label: Label
var info_label: Label
var help_label: Label
var undo_button: Button
var next_button: Button
var hint_button: Button
var prev_button: Button
var reduce_toggle: CheckButton
var board_holder: CenterContainer
var badge_label: Label
var skyline: Control
var daily_button: Button
var daily_label: Label
var motion := Motion.new()
## The saved journey while today's board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note: String = ""
## Numbered squares whose sight lines are settled and counted (see Rules.clue_done).
var done_clues: Array = []

func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    var linked: int = _linked_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    _load_settings()
    _build_ui()
    _load_level()
    get_viewport().size_changed.connect(_fit_board)
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()   # the player closed the app mid-daily: come back to it
    motion.stagger_in(cells)

func _load_settings() -> void:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        return
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return
    var saved: Variant = parser.data.get("reduced_motion", null)
    if typeof(saved) == TYPE_BOOL:
        motion.reduced_motion = saved

func _save_settings() -> bool:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify({"reduced_motion": motion.reduced_motion}))
    file.close()
    return true

func set_reduced_motion(on: bool) -> void:
    motion.reduced_motion = on
    if reduce_toggle != null and reduce_toggle.button_pressed != on:
        reduce_toggle.button_pressed = on
    if not _save_settings():
        push_warning(TITLE + " could not save the motion setting.")

func _linked_level() -> int:
    if not OS.has_feature("web"):
        return -1
    var query: Variant = JavaScriptBridge.eval("window.location.search", true)
    if typeof(query) != TYPE_STRING:
        return -1
    for part in str(query).trim_prefix("?").split("&"):
        var pair: PackedStringArray = part.split("=")
        if pair.size() == 2 and pair[0] == "level" and pair[1].is_valid_int():
            var n: int = int(pair[1]) - 1
            if n >= 0 and n < Factory.COUNT:
                return n
    return -1

func _label(value: String, px: int, color: Color = INK, center: bool = false) -> Label:
    var item := Label.new()
    item.text = value
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", px)
    item.add_theme_color_override("font_color", color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    if center:
        item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    return item

func _box(background: Color, border: Color, width: int, raised: bool) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = background
    box.border_color = border
    box.set_border_width_all(width)
    box.set_corner_radius_all(12)
    if raised:
        box.shadow_color = Color(0, 0, 0, 0.35)
        box.shadow_size = 4
        box.shadow_offset = Vector2(0, 2)
    return box

## Cells use the default (no dimming, no shadow); buttons pass raised and dim_disabled.
## ring draws a heavy ACCENT_INK border, the shape cue for a finished clue.
func _style(item: Button, background: Color, foreground: Color,
        raised: bool = false, dim_disabled: bool = false, ring: bool = false) -> void:
    var border: Color = ACCENT_INK if ring else Color(INK_MUTED, 0.35)
    var width: int = 3 if ring else 1
    var disabled_fill: Color = Color(background, 0.5) if dim_disabled else background
    var boxes: Dictionary = {
        "normal": _box(background, border, width, raised),
        "hover": _box(background.lightened(0.08), border, width, raised),
        "pressed": _box(background.darkened(0.10), border, width, false),
        "disabled": _box(disabled_fill, border, width, false),
    }
    for key in boxes:
        var box: StyleBoxFlat = boxes[key]
        if ring:
            # A light halo outside the dark ring, so the frame reads against the dark ground.
            box.shadow_color = background
            box.shadow_size = 3
            box.shadow_offset = Vector2.ZERO
        item.add_theme_stylebox_override(key, box)
    item.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, SECONDARY, 3, false))
    item.add_theme_color_override("font_color", foreground)
    item.add_theme_color_override("font_focus_color", foreground)
    item.add_theme_color_override("font_hover_pressed_color", foreground)
    item.add_theme_color_override("font_hover_color", foreground)
    item.add_theme_color_override("font_pressed_color", foreground)
    item.add_theme_color_override("font_disabled_color",
        Color(foreground, 0.6) if dim_disabled else foreground)

## Three roles (DESIGN.md section 5): primary (the one filled action), outline (secondary, the
## default) and quiet (text-only navigation). Nodes and callbacks never change with the role.
func _button(value: String, callback: Callable, primary: bool = false, quiet: bool = false) -> Button:
    var item := Button.new()
    item.text = value
    item.accessibility_name = value
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    if quiet:
        _style_quiet(item)
    elif primary:
        _style(item, ACCENT, ACCENT_INK, true, true)
    else:
        _style_outline(item)
    item.pressed.connect(callback)
    return item

## Outline: transparent fill, 2 px ink border, ink text. Focus keeps the gold ring.
func _style_outline(item: Button) -> void:
    var edge := _box(Color(0, 0, 0, 0), INK, 2, false)
    item.add_theme_stylebox_override("normal", edge)
    item.add_theme_stylebox_override("hover", _box(Color(INK, 0.08), INK, 2, false))
    item.add_theme_stylebox_override("pressed", _box(Color(INK, 0.16), INK, 2, false))
    item.add_theme_stylebox_override("disabled", _box(Color(0, 0, 0, 0), INK_MUTED, 2, false))
    item.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, SECONDARY, 3, false))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
        item.add_theme_color_override(mode, INK)
    item.add_theme_color_override("font_disabled_color", INK_MUTED)

## Tonal (Undo only, DESIGN.md section 5): soft accent tint, 1 px ink border, ACCENT_INK text.
func _style_tonal(item: Button) -> void:
    item.add_theme_stylebox_override("normal", _box(TONAL, INK, 1, false))
    item.add_theme_stylebox_override("hover", _box(TONAL.lightened(0.08), INK, 1, false))
    item.add_theme_stylebox_override("pressed", _box(TONAL.darkened(0.12), INK, 1, false))
    item.add_theme_stylebox_override("disabled", _box(SURFACE_ALT, INK_MUTED, 1, false))
    item.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, SECONDARY, 3, false))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
        item.add_theme_color_override(mode, ACCENT_INK)
    item.add_theme_color_override("font_disabled_color", INK_MUTED)

## Quiet: no fill, no border, muted text; the hit area stays 54 px tall.
func _style_quiet(item: Button) -> void:
    var empty := StyleBoxEmpty.new()
    item.add_theme_stylebox_override("normal", empty)
    item.add_theme_stylebox_override("disabled", empty)
    item.add_theme_stylebox_override("hover", _box(Color(INK, 0.08), Color(0, 0, 0, 0), 0, false))
    item.add_theme_stylebox_override("pressed", _box(Color(INK, 0.16), Color(0, 0, 0, 0), 0, false))
    item.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, SECONDARY, 3, false))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, INK_MUTED)

func _row() -> HBoxContainer:
    var item := HBoxContainer.new()
    item.add_theme_constant_override("separation", 8)
    return item

func _build_ui() -> void:
    var background := ColorRect.new()
    background.color = PAPER
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var scroll := ScrollContainer.new()
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # scrolls by touch; no permanent bar
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    (func() -> void: Feedback.attach_toggles(self)).call_deferred()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(margin)
    for kv in [["margin_left", 16], ["margin_right", 16], ["margin_top", 20], ["margin_bottom", 24]]:
        margin.add_theme_constant_override(kv[0], kv[1])
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)
    column.add_child(_label(tr("KUROMASU WINDOWS / WHITE SPACE"), 16, INK_MUTED))
    column.add_child(_label(tr("See around the corners."), 28))
    column.add_child(_label(tr("Black squares never touch side by side. All white squares stay connected. Each number counts visible white squares in its row and column, including itself."), 16))
    heading = _label("", 16)
    column.add_child(heading)
    chapter_label = _label("", 16, INK_MUTED)
    column.add_child(chapter_label)
    badge_label = _label("", 16, INK_MUTED)
    column.add_child(badge_label)
    skyline = Skyline.new()
    skyline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(skyline)
    board_holder = CenterContainer.new()
    board_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(board_holder)
    grid = GridContainer.new()
    grid.add_theme_constant_override("h_separation", 4)
    grid.add_theme_constant_override("v_separation", 4)
    board_holder.add_child(grid)
    progress_label = _label("", 16)
    column.add_child(progress_label)
    status_label = _label("", 16)
    column.add_child(status_label)
    info_label = _label("", 16, INK)
    column.add_child(info_label)
    # Shown on journey board 1 only (see _refresh).
    help_label = _label(tr("Tap blank cells: black → white → unknown."), 16)
    column.add_child(help_label)
    var actions := _row()
    undo_button = _button(tr("Undo"), _undo)
    _style_tonal(undo_button)
    actions.add_child(undo_button)
    hint_button = _button(tr("Hint"), _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to fill in one square.")
    actions.add_child(hint_button)
    actions.add_child(_button(tr("Restart"), _restart))
    column.add_child(actions)
    # One quiet flow row: one line at normal text, wrapping (never clipping) at larger text.
    var nav := HFlowContainer.new()
    nav.add_theme_constant_override("h_separation", 16)
    nav.add_theme_constant_override("v_separation", 0)
    prev_button = _button(tr("Previous"), _previous, false, true)
    next_button = _button(tr("Next puzzle"), _next, false, true)
    daily_button = _button(tr("Today's board"), _toggle_daily, false, true)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    nav.add_child(prev_button)
    nav.add_child(next_button)
    nav.add_child(daily_button)
    column.add_child(nav)
    daily_label = _label("", 16, INK_MUTED)
    column.add_child(daily_label)
    reduce_toggle = CheckButton.new()
    reduce_toggle.text = tr("Reduce motion")
    reduce_toggle.accessibility_name = tr("Reduce motion")
    reduce_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_toggle.button_pressed = motion.reduced_motion
    reduce_toggle.add_theme_font_size_override("font_size", 16)
    reduce_toggle.add_theme_color_override("font_color", INK)
    reduce_toggle.add_theme_color_override("font_focus_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_color", INK)
    reduce_toggle.add_theme_color_override("font_pressed_color", INK)
    reduce_toggle.toggled.connect(set_reduced_motion)
    column.add_child(reduce_toggle)
    column.add_child(_button(tr("Copy this challenge"), _share, false, true))
    column.add_child(_label(tr("No timer, no account, no ads. Your progress stays on this device. Sends anonymous usage statistics (you can switch this off)."), 16))

## Cell side for an n-column board: fills the viewport width between the page gutters,
## clamped to CELL_MIN..CELL_SIDE. At 414 px and up this equals the old fixed sizes.
func _cell_side(n: int) -> int:
    var width: float = get_viewport().get_visible_rect().size.x if is_inside_tree() else 414.0
    var fit: int = int(floor((width - PAGE_INSET - (n - 1) * 4) / float(n)))
    return clampi(fit, CELL_MIN, CELL_SIDE)

## Re-applies cell sizes after a viewport size change (rotation, split view).
func _fit_board() -> void:
    if level.is_empty() or cells.is_empty():
        return
    var side: int = _cell_side(int(level["size"]))
    for item in cells:
        (item as Button).custom_minimum_size = Vector2(side, side)

## Caption size shrinks with the board so "WHITE" still fits its cell.
func _cell_font(n: int) -> int:
    if n <= 4:
        return 21
    if n == 5:
        return 17
    return 16

func _add_cell(index: int) -> void:
    var n: int = int(level["size"])
    var item := Button.new()
    item.custom_minimum_size = Vector2(_cell_side(n), _cell_side(n))
    item.add_theme_font_size_override("font_size", _cell_font(n))
    item.focus_mode = Control.FOCUS_ALL
    item.pressed.connect(_tap.bind(index))
    item.draw.connect(_paint_cell.bind(item, index))
    grid.add_child(item)
    cells.append(item)

## Draws what the stylebox cannot: a white cell is a lit pane with a window frame
## and mullions. A black cell is a solid block (the stylebox alone); clue and
## unknown cells keep their text.
func _paint_cell(item: Button, index: int) -> void:
    if not _lookup_fixed(index) and int(state["entries"][index]) == 0:
        _draw_blank(item)
        return
    if _lookup_fixed(index) or int(state["entries"][index]) != 2:
        return
    var frame: Rect2 = Rect2(Vector2.ZERO, item.size).grow(-maxf(item.size.x * 0.11, 5.0))
    var mid: Vector2 = frame.get_center()
    item.draw_rect(frame, ACCENT_INK, false, 2.0)
    item.draw_line(Vector2(mid.x, frame.position.y), Vector2(mid.x, frame.end.y), ACCENT_INK, 2.0)
    item.draw_line(Vector2(frame.position.x, mid.y), Vector2(frame.end.x, mid.y), ACCENT_INK, 2.0)

func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    solve_note = ""
    history.clear()
    done_clues = Rules.done_clues(level, state["entries"])
    for old in grid.get_children():
        grid.remove_child(old)
        old.queue_free()
    cells.clear()
    HintLog.reset_pending()
    var n: int = int(level["size"])
    grid.columns = n
    for index in range(n * n):
        _add_cell(index)
    _refresh()

func _tap(index: int) -> void:
    if int(Rules.blank(level)[index]) != 0:
        return
    _set_entry(index, (int(state["entries"][index]) + 1) % 3)

## The one move path for taps and Hint reveals, so Undo works for both.
func _set_entry(index: int, value: int) -> void:
    if int(Rules.blank(level)[index]) != 0:
        return
    history.append({"entries": state["entries"].duplicate(), "unlocked": int(state["unlocked"])})
    if history.size() > 60:
        history.pop_front()
    var was_done: bool = Rules.complete(level, state["entries"])
    var previous_clues: Array = done_clues
    if not Progress.update(state, index, value):
        history.pop_back()
        return
    if _in_daily():
        state["unlocked"] = journey_state["unlocked"]   # a daily board never unlocks journey boards
    if not was_done and Rules.complete(level, state["entries"]):
        _on_solved()
    done_clues = Rules.done_clues(level, state["entries"])
    _save()
    _refresh()
    _animate_tap(index, value, was_done)
    _animate_new_clues(previous_clues)

## Pulses each numbered square that just became done; one soft "place" cue per move.
## The solving move is left to the solve sweep instead of the place cue.
func _animate_new_clues(previous: Array) -> void:
    var fresh: bool = false
    for i in done_clues:
        if not previous.has(i):
            motion.pulse(cells[int(i)], 0.08)
            fresh = true
    if fresh and not Rules.complete(level, state["entries"]):
        Feedback.play("place", self)


## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved() -> void:
    solve_note = ""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        solve_note = Milestones.record(str(int(state["level"])), Factory.COUNT)
        if Chapters.is_last_in_chapter(int(state["level"]), Factory.COUNT):
            solve_note = (solve_note + " " + tr("Chapter complete: %s.") % Chapters.name_of(int(state["level"]))).strip_edges()

## Hint: the first press points at a wrong mark or at the clue to look at; the
## second press (same board) fills in one square through _set_entry, so Undo works.
func _hint() -> void:
    if Rules.complete(level, state["entries"]):
        return
    var index: int = int(state["level"])
    var solution: Array = Factory.reference_solution(index)
    var hint: Dictionary = Hints.next_hint(level, state["entries"], solution)
    var action: String = HintLog.step(_level_key(), str(state["entries"]), hint)
    if action == "reveal":
        var cell_index: int = int(hint["cells"][0])
        _set_entry(cell_index, int(hint["value"]))
        if not Rules.complete(level, state["entries"]):
            status_label.text = str(hint["reveal_text"])
            status_label.add_theme_color_override("font_color", INK)
            status_label.add_theme_color_override("font_focus_color", INK)
            status_label.add_theme_color_override("font_hover_pressed_color", INK)
        cells[cell_index].grab_focus()
        return
    if action == "mistake":
        var wrong: Button = cells[int(hint["cells"][0])]
        motion.pulse(wrong, 0.08)
        wrong.grab_focus()
    if action != "none":
        for i in hint["area"]:
            motion.pulse(cells[int(i)], 0.08)
        Feedback.play("tap", self)
    status_label.text = str(hint["text"])
    status_label.add_theme_color_override("font_color", INK)
    status_label.add_theme_color_override("font_focus_color", INK)
    status_label.add_theme_color_override("font_hover_pressed_color", INK)

func _animate_tap(index: int, value: int, was_done: bool) -> void:
    var cell: Control = cells[index]
    motion.pop(cell)
    if value == 1 and _touches_black(index):
        motion.shake(cell)
    if not was_done and Rules.complete(level, state["entries"]):
        motion.sweep(cells, SECONDARY)
        motion.celebrate(self, board_holder.get_global_rect().get_center(), [ACCENT, SUCCESS, SECONDARY])

func _touches_black(index: int) -> bool:
    for q in Rules.neighbors(index, int(level["size"])):
        if int(state["entries"][q]) == 1:
            return true
    return false

func _undo() -> void:
    if history.is_empty():
        return
    var snap: Dictionary = history.pop_back()
    var was_done: bool = Rules.complete(level, state["entries"])
    state["entries"] = snap["entries"]
    state["unlocked"] = int(snap["unlocked"])
    if _in_daily():
        state["unlocked"] = journey_state["unlocked"]   # the daily board never changes journey unlocks
    if was_done and not Rules.complete(level, state["entries"]):
        solve_note = ""
    done_clues = Rules.done_clues(level, state["entries"])
    _save()
    _refresh()

func _restart() -> void:
    history.clear()
    HintLog.reset_pending()
    state["entries"] = Rules.blank(level)
    done_clues = Rules.done_clues(level, state["entries"])
    _save()
    _refresh()
    motion.stagger_in(cells)

func _next() -> void:
    if _in_daily() or not Progress.can_advance(state):
        return
    Progress.set_level(state, int(state["level"]) + 1)
    _save()
    _load_level()
    motion.slide_swap(board_holder, 1)

func _previous() -> void:
    if _in_daily() or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(board_holder, -1)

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
    var index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    Progress.set_level(state, index)
    _restore_daily(index)
    DailyBoard.save(Daily.today(), true, state)
    _load_level()

## Resumes today's saved entries when they are valid and for this board. The journey's
## unlocked count stays as it is; anything else starts the board fresh.
func _restore_daily(index: int) -> void:
    var saved: Dictionary = DailyBoard.state_for(Daily.today())
    if saved.is_empty() or int(saved.get("level", -1)) != index:
        return
    var checked: Dictionary = Progress.validated(saved)
    if int(checked["level"]) == index:
        state["entries"] = checked["entries"]

func _leave_daily() -> void:
    DailyBoard.save(Daily.today(), false, state)
    state = journey_state
    journey_state = {}
    _load_level()

func _lookup_fixed(index: int) -> bool:
    return int(Rules.blank(level)[index]) != 0

func _cell_caption(index: int, value: int) -> String:
    if _lookup_fixed(index):
        for pair in level["clues"]:
            if int(pair[0]) == index:
                return str(pair[1])
    # Black and white cells draw their own state; only an unmarked cell shows a dot.
    return ""

## The state in words, for screen readers only; the cell itself draws the state.
func _cell_word(index: int, value: int) -> String:
    if _lookup_fixed(index):
        return _cell_caption(index, value)
    return tr("BLACK") if value == 1 else (tr("WHITE") if value == 2 else tr("unmarked"))

func _cell_colors(index: int, value: int) -> Array:
    if _lookup_fixed(index):
        return [CLUE, ACCENT_INK]
    if value == 1:
        return [SHADE, INK]
    if value == 2:
        return [PANE, ACCENT_INK]
    return [SOFT, INK]

func _refresh() -> void:
    var n: int = int(level["size"])
    if _in_daily():
        heading.text = tr("TODAY'S BOARD  •  %s") % str(level["name"])
    else:
        heading.text = tr("PUZZLE %d OF %d  •  %s") % [
            int(state["level"]) + 1, Factory.COUNT, str(level["name"])]
    chapter_label.visible = not _in_daily()
    chapter_label.text = "" if _in_daily() else Chapters.line(int(state["level"]), Factory.COUNT)
    _refresh_badges()
    _refresh_skyline()
    _refresh_daily()
    help_label.visible = not _in_daily() and int(state["level"]) == 0
    var filled: int = 0
    for index in range(cells.size()):
        var value: int = int(state["entries"][index])
        if value != 0:
            filled += 1
        var item: Button = cells[index]
        var fixed: bool = _lookup_fixed(index)
        item.disabled = fixed
        item.text = _cell_caption(index, value)
        var colors: Array = _cell_colors(index, value)
        var finished: bool = fixed and Rules.clue_done(level, state["entries"], index)
        _style(item, colors[0], colors[1], false, false, finished)
        # A decided cell (black or white) keeps its one fill under the pointer, so every shaded
        # square looks the same. Only unknown cells take the hover and pressed fills.
        if value != 0:
            item.add_theme_stylebox_override("hover", item.get_theme_stylebox("normal"))
            item.add_theme_stylebox_override("pressed", item.get_theme_stylebox("normal"))
        item.queue_redraw()
        var label_text: String = tr("Row %d, column %d, %s%s") % [
            int(index / n) + 1, index % n + 1,
            tr("fixed") + " " if fixed else tr("editable") + " ", _cell_word(index, value).replace("\n", " ")]
        if fixed:
            label_text += tr(", sees %d so far") % Rules.visible(state["entries"], index)
        if finished:
            label_text += ", " + tr("done")
        item.accessibility_name = label_text
        if fixed:
            item.accessibility_description = tr("Numbered square. Counts the white squares it can see, itself included.")
        else:
            item.accessibility_description = tr("Tap to cycle: black, white, blank.")
    progress_label.text = tr("%d of %d cells decided") % [filled, cells.size()]
    info_label.text = tr("Undo takes back one square at a time, even the last one.")
    var solved: bool = Rules.complete(level, state["entries"])
    var message: String = Rules.status(level, state["entries"])
    if solved and HintLog.used(_level_key()) > 0:
        message += " " + HintLog.solved_note(_level_key())
    if solved and solve_note != "":
        message += " " + solve_note
    _set_status(message, Rules.verdict(level, state["entries"]))
    undo_button.disabled = history.is_empty()
    hint_button.disabled = solved
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    prev_button.disabled = _in_daily() or int(state["level"]) == 0
    # After a solve, Next is the one filled action; otherwise it reads as navigation.
    if solved and not next_button.disabled:
        _style(next_button, ACCENT, ACCENT_INK, true, true)
    else:
        _style_quiet(next_button)

## Badges earned and the next goal, joined on one line under the heading.
func _refresh_badges() -> void:
    var parts: PackedStringArray = []
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if line != "":
            parts.append(line)
    badge_label.text = "  •  ".join(parts)

## The night skyline shows the journey only; it is hidden on Today's board.
func _refresh_skyline() -> void:
    skyline.visible = not _in_daily()
    if skyline.visible:
        var lit: Array = Skyline.lit_windows(int(state["unlocked"]), Skyline.read_solved_keys(), Factory.COUNT)
        skyline.set_state(lit, int(state["level"]))

func _refresh_daily() -> void:
    var caption := tr("Back to my boards") if _in_daily() else tr("Today's board")
    daily_button.text = caption
    daily_button.accessibility_name = caption
    daily_label.text = Daily.status_text(Daily.today())

## Board content on screen that is not UI text: the board name, exempt from the translation check.
func localization_exempt() -> Array:
    return [str(level["name"])]

func _save() -> void:
    if _in_daily():
        DailyBoard.save(Daily.today(), true, state)
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning(TITLE + " could not save progress locally.")

func _share() -> void:
    var message: String = tr("%s: can you solve puzzle %d?") % [tr(TITLE), int(state["level"]) + 1]
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    _set_status(tr("Challenge text prepared. Clipboard access may vary."), "")

## verdict comes from Rules.verdict (a language-free code); "" for plain notes.
func _set_status(message: String, verdict: String) -> void:
    status_label.text = message
    var color: Color = INK
    if verdict == "solved":
        color = SUCCESS
    elif verdict in ["touching", "disconnected", "wrong_window"]:
        color = ERROR
    status_label.add_theme_color_override("font_color", color)
    status_label.add_theme_color_override("font_focus_color", color)
    status_label.add_theme_color_override("font_hover_pressed_color", color)

## An empty square shows a faint dot grid: blank paper, not unrendered text.
func _draw_blank(cell: Button) -> void:
    var tone := Color(INK.r, INK.g, INK.b, 0.3)
    var step: float = 9.0
    var y: float = step * 0.5
    while y < cell.size.y:
        var x: float = step * 0.5
        while x < cell.size.x:
            cell.draw_circle(Vector2(x, y), 1.0, tone)
            x += step
        y += step
