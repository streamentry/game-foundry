extends Control
## Quiet Camp: one tap cycles tent, grass, blank; all rules are enforced
## by the independent tent_rules.gd engine. A solved grid is NOT compared
## to a hidden answer; alternative matching is handled correctly.

const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/tent_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const CampCell = preload("res://scripts/camp_cell.gd")
const Motion = preload("res://scripts/motion.gd")
const Settings = preload("res://scripts/settings.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Coach = preload("res://scripts/coach.gd")

const PAPER = Color("#F4F8EF")
const INK = Color("#273F37")
const MUTED = Color("#52665D")
const ACCENT = Color("#2E6955")
const WHITE = Color("#FFFFFF")
const GROUND = Color("#FDFBF3")
const FOREST_BG = Color("#CCE0D1")
const TENT_BG = Color("#F4DCCB")
const TENT_HOVER = Color("#EFCDB8")
const TENT_PRESSED = Color("#E9BFA5")
const DISABLED = Color("#EADFD2")
const WARNING = Color("#9A5244")
const FOREST_PALE = Color("#78A489")
const SHADOW = Color(0.153, 0.247, 0.216, 0.22)
const SWEEP_GLOW = Color(0.86, 1.0, 0.92)

var state: Dictionary = {}
var level: Dictionary = {}
var history: Array = []
var grid: GridContainer
var cells: Array = []
var top_counts: Array = []
var right_counts: Array = []
var heading: Label
var tap_help: Label
var daily_button: Button
var daily_label: Label
var chapter_label: Label
## Step 3 means the coach is finished or hidden; see coach.gd.
var coach_step: int = 3
var coach_label: Label
var coach_skip: Button
## While today's board is open, `state` is a working copy of it and `journey_state`
## holds the saved journey exactly as it was; saves always write the journey copy.
var in_daily: bool = false
var journey_state: Dictionary = {}
var daily_date: String = ""
var status_label: Label
var progress_label: Label
var undo_button: Button
var hint_button: Button
var grass_button: Button
var next_button: Button
var prev_button: Button
var reduce_toggle: CheckButton
var motion := Motion.new()


func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    motion.reduced_motion = Settings.load_reduced_motion()
    var linked: int = _linked_level()
    if linked >= 0:
        Progress.change_level(state, linked)
    _build_ui()
    _load_level()
    get_viewport().size_changed.connect(_fit_board)
    if Coach.should_show(Coach.load_done(), state, in_daily):
        coach_step = 0
    _refresh_coach()
    # A player who closed the app mid-daily comes back to today's board (G7).
    if DailyBoard.was_open(Daily.today()):
        _enter_daily()


func _linked_level() -> int:
    if not OS.has_feature("web"):
        return -1
    var query: Variant = JavaScriptBridge.eval("window.location.search", true)
    if typeof(query) != TYPE_STRING:
        return -1
    for part in str(query).trim_prefix("?").split("&"):
        var pair: PackedStringArray = part.split("=")
        if pair.size() == 2 and pair[0] == "level" and pair[1].is_valid_int():
            var id: int = int(pair[1]) - 1
            if id >= 0 and id < Factory.COUNT:
                return id
    return -1


func _text(message: String, size_px: int, color: Color = INK, centered: bool = false) -> Label:
    var item := Label.new()
    item.text = message
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", size_px)
    item.add_theme_color_override("font_color", color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    if centered:
        item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    return item


## Raised surface: rounded, with a soft shadow that disappears when pressed.
func _raised(bg: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = bg
    style.set_corner_radius_all(12)
    style.content_margin_left = 7
    style.content_margin_right = 7
    style.shadow_color = SHADOW
    style.shadow_size = 4
    style.shadow_offset = Vector2(0, 2)
    return style


func _flat(bg: Color) -> StyleBoxFlat:
    var style := _raised(bg)
    style.shadow_size = 0
    style.shadow_offset = Vector2.ZERO
    return style


## Focus ring drawn outside the control so it reads on both paper and accent fills.
func _focus_ring(radius: int) -> StyleBoxFlat:
    var ring := StyleBoxFlat.new()
    ring.draw_center = false
    ring.border_color = ACCENT
    ring.set_border_width_all(3)
    ring.set_corner_radius_all(radius)
    ring.set_expand_margin_all(3)
    return ring


## Button weights (DESIGN.md section 5): one filled primary action at most; outline for
## the tools; quiet text for navigation and sharing.
const KIND_PRIMARY := "primary"
const KIND_TONAL := "tonal"
const KIND_OUTLINE := "outline"
const KIND_QUIET := "quiet"


func _button(message: String, callback: Callable, kind: String = KIND_OUTLINE) -> Button:
    var item := Button.new()
    item.text = message
    item.accessibility_name = tr(message)
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    item.add_theme_stylebox_override("focus", _focus_ring(12))
    item.pressed.connect(callback)
    _restyle(item, kind)
    return item


## Applies a button weight. Safe to call again: Next becomes the primary action once solved.
func _restyle(item: Button, kind: String) -> void:
    var text_color: Color = WHITE if kind == KIND_PRIMARY else (MUTED if kind == KIND_QUIET else INK)
    if kind == KIND_PRIMARY:
        item.add_theme_stylebox_override("normal", _raised(ACCENT))
        item.add_theme_stylebox_override("hover", _raised(Color("#245341")))
        item.add_theme_stylebox_override("pressed", _flat(Color("#1C4236")))
        item.add_theme_stylebox_override("disabled", _flat(Color("#EADFD2")))
    elif kind == KIND_TONAL:
        # Undo: the one tonal utility, heavier than its outline neighbours in grayscale too.
        item.add_theme_stylebox_override("normal", _box(TENT_BG, INK, 1))
        item.add_theme_stylebox_override("hover", _box(TENT_HOVER, INK, 1))
        item.add_theme_stylebox_override("pressed", _box(TENT_PRESSED, INK, 1))
        item.add_theme_stylebox_override("disabled", _box(DISABLED, MUTED, 1))
    elif kind == KIND_OUTLINE:
        item.add_theme_stylebox_override("normal", _box(GROUND, INK, 2))
        item.add_theme_stylebox_override("hover", _box(TENT_BG, INK, 2))
        item.add_theme_stylebox_override("pressed", _box(Color("#E9BFA5"), INK, 2))
        item.add_theme_stylebox_override("disabled", _box(Color("#EADFD2"), MUTED, 2))
    else:
        item.add_theme_stylebox_override("normal", _box(Color.TRANSPARENT, Color.TRANSPARENT, 0))
        item.add_theme_stylebox_override("hover", _box(TENT_BG, Color.TRANSPARENT, 0))
        item.add_theme_stylebox_override("pressed", _box(Color("#E9BFA5"), Color.TRANSPARENT, 0))
        item.add_theme_stylebox_override("disabled", _box(Color.TRANSPARENT, Color.TRANSPARENT, 0))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
        item.add_theme_color_override(mode, text_color)
    item.add_theme_color_override("font_disabled_color", MUTED)


## Flat rounded box with an optional border; used by the outline and quiet weights.
func _box(bg: Color, border: Color, border_px: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = bg
    style.set_corner_radius_all(12)
    style.content_margin_left = 7
    style.content_margin_right = 7
    style.set_border_width_all(border_px)
    style.border_color = border
    return style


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
    for data in [["margin_left", 16], ["margin_right", 16],
                 ["margin_top", 20], ["margin_bottom", 26]]:
        margin.add_theme_constant_override(data[0], data[1])
    scroll.add_child(margin)

    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 11)
    margin.add_child(column)

    column.add_child(_text("QUIET CAMP  /  TENTS AND TREES", 16, ACCENT))
    column.add_child(_text("Find a place for every tent.", 27))
    column.add_child(_text("One tent beside each tree, never touching another tent—even diagonally. Match the numbers above columns and beside rows.", 16, MUTED))

    heading = _text("", 16, INK)
    column.add_child(heading)
    # One muted meta line: the chapter, then the badges and the next goal.
    chapter_label = _text("", 16, MUTED)
    column.add_child(chapter_label)

    var center := CenterContainer.new()
    center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(center)
    grid = GridContainer.new()
    grid.add_theme_constant_override("h_separation", 3)
    grid.add_theme_constant_override("v_separation", 3)
    center.add_child(grid)

    coach_label = _text("", 16, ACCENT)
    column.add_child(coach_label)
    coach_skip = _button("Skip the tips", _skip_coach)
    column.add_child(coach_skip)
    progress_label = _text("", 16, INK, true)
    column.add_child(progress_label)
    status_label = _text("", 16, MUTED, true)
    column.add_child(status_label)
    tap_help = _text("Tap a blank square to change it: tent → grass → blank. Trees stay put. No timer.", 16, MUTED)
    column.add_child(tap_help)

    var actions := _row()
    undo_button = _button("Undo", _undo, KIND_TONAL)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to place one tent.")
    actions.add_child(undo_button)
    actions.add_child(hint_button)
    actions.add_child(_button("Restart", _restart))
    # Three buttons share one row: a long translation or Larger text wraps a label inside its
    # button instead of widening the row past the screen edge.
    for action in actions.get_children():
        (action as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(actions)
    grass_button = _button("Grass the finished lines", _grass_lines)
    # A long translation, Larger text or a wide font wraps the label instead of widening the page.
    grass_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    grass_button.accessibility_description = tr("Marks grass on every empty square in rows and columns that already have all their tents. Undo removes it.")
    column.add_child(grass_button)


    # One quiet navigation row: Previous, Next clearing and Today's board. A flow row, so
    # at large text sizes an item wraps instead of pushing the column off screen.
    var navigation := HFlowContainer.new()
    navigation.alignment = FlowContainer.ALIGNMENT_CENTER
    navigation.add_theme_constant_override("h_separation", 16)
    navigation.add_theme_constant_override("v_separation", 0)
    prev_button = _button("Previous", _previous, KIND_QUIET)
    next_button = _button("Next clearing", _next, KIND_QUIET)
    daily_button = _button("Today's board", _toggle_daily, KIND_QUIET)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    for item in [prev_button, next_button, daily_button]:
        item.size_flags_horizontal = Control.SIZE_FILL
        navigation.add_child(item)
    column.add_child(navigation)
    column.add_child(_button("Copy this challenge", _share, KIND_QUIET))

    daily_label = _text("", 16, MUTED)
    column.add_child(daily_label)
    reduce_toggle = CheckButton.new()
    reduce_toggle.text = "Reduce motion"
    reduce_toggle.accessibility_name = tr("Reduce motion")
    reduce_toggle.custom_minimum_size = Vector2(0, 54)
    reduce_toggle.add_theme_font_size_override("font_size", 16)
    reduce_toggle.add_theme_color_override("font_color", INK)
    reduce_toggle.add_theme_color_override("font_focus_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_color", INK)
    reduce_toggle.add_theme_color_override("font_pressed_color", INK)
    reduce_toggle.add_theme_stylebox_override("focus", _focus_ring(12))
    reduce_toggle.button_pressed = motion.reduced_motion
    reduce_toggle.toggled.connect(set_reduced_motion)
    column.add_child(reduce_toggle)
    column.add_child(_text("Top numbers count tents in each column; right numbers count tents in each row. A tree may be next to more than one tent, but every tree must be paired with its own distinct tent.", 16, MUTED))


## Board content on screen that is not UI text: the clearing name, which the table never translates.
func localization_exempt() -> Array:
    return [str(level["name"])] if level.has("name") else []


func _count_cell(value: String, side: int, narrow: bool = false) -> Label:
    var item := _text(value, 19, INK, true)
    item.draw.connect(_draw_count_check.bind(item))
    # Count labels are not tap targets, so on 7×7 the right-hand column is
    # narrower and the squares keep the full 44 pt (QA U3).
    item.custom_minimum_size = Vector2(28 if narrow else side, side)
    item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    return item


func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    history.clear()
    HintLog.reset_pending()
    for child in grid.get_children():
        grid.remove_child(child)
        child.queue_free()
    cells.clear()
    top_counts.clear()
    right_counts.clear()

    var n: int = int(level["size"])
    var side: int = 56 if n == 5 else (49 if n == 6 else 44)
    grid.columns = n + 1
    # Column counts first, then the empty corner: row counts sit at the right end of each
    # row, so the corner belongs at the right end of the header row too.
    for c in range(n):
        var header: Label = _count_cell("", side)
        header.set_meta("column", true)
        grid.add_child(header)
        top_counts.append(header)
    grid.add_child(_count_cell("", side, n >= 7))
    for r in range(n):
        for c in range(n):
            var index: int = r * n + c
            var item = CampCell.new()
            item.custom_minimum_size = Vector2(side, side)
            item.focus_mode = Control.FOCUS_ALL
            item.pressed.connect(_tap.bind(index))
            grid.add_child(item)
            cells.append(item)
        var count_label: Label = _count_cell("", side, n >= 7)
        grid.add_child(count_label)
        right_counts.append(count_label)
    _fit_board()
    _refresh()
    # A journey board saved as solved (for example before badges existed) still counts once.
    if not in_daily and Rules.complete(level, state["marks"]):
        Milestones.record(str(int(state["level"])), Factory.COUNT)
        _refresh_meta()
    motion.stagger_in(cells)


const BOARD_MIN_CELL := 44
const BOARD_PAGE_MARGIN := 32.0  # 16 px each side, matching the page MarginContainer


## Picks the square size and gutters for an n x n board. Squares keep the 44 px touch
## floor; on 7 x 7 the count column and gutters tighten first so a 375 px phone fits.
func _board_layout(n: int) -> Dictionary:
    var preferred: int = 56 if n == 5 else (49 if n == 6 else 44)
    var avail: float = get_viewport().get_visible_rect().size.x - BOARD_PAGE_MARGIN
    var gap: int = 3
    var count_w: int = 28
    var side: int = 0
    if n >= 7:
        side = floori((avail - count_w - n * gap) / float(n))
        if side < BOARD_MIN_CELL:
            gap = 2
            count_w = 20
            side = floori((avail - count_w - n * gap) / float(n))
    else:
        # The count column is as wide as a square here, so n + 1 squares share the width.
        side = floori((avail - n * gap) / float(n + 1))
        count_w = side
    side = clampi(side, BOARD_MIN_CELL, preferred)
    if n < 7:
        count_w = side
    return {"side": side, "count_w": count_w, "gap": gap}


## Re-applies board square and gutter sizes for the current viewport. Runs after a board
## is built and whenever the viewport changes size (rotation, split view).
func _fit_board() -> void:
    if grid == null or level.is_empty():
        return
    var layout: Dictionary = _board_layout(int(level["size"]))
    var side: int = layout["side"]
    var count_w: int = layout["count_w"]
    grid.add_theme_constant_override("h_separation", int(layout["gap"]))
    for child in grid.get_children():
        if child is CampCell:
            child.custom_minimum_size = Vector2(side, side)
        elif child is Label:
            var is_column: bool = child.has_meta("column")
            child.custom_minimum_size = Vector2(side if is_column else count_w, side)


func _cell_box(bg: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = bg
    style.border_color = Color("#A7C0AB")
    style.set_border_width_all(1)
    style.set_corner_radius_all(10)
    return style


## Draws a check for a met count, so met and unmet differ by shape in grayscale (QA A2).
## A column clue gets its check centred above its own number; a row clue gets it in its
## top-right corner. The number itself is the target and nothing else.
func _draw_count_check(item: Label) -> void:
    if not item.has_meta("met") or not bool(item.get_meta("met")):
        return
    var x: float = item.size.x - 5.0
    var y: float = 8.0
    if item.has_meta("column"):
        x = item.size.x * 0.5 + 0.5
        y = 9.0
    var check: PackedVector2Array = PackedVector2Array([
        Vector2(x - 5.0, y), Vector2(x - 1.5, y + 3.5), Vector2(x + 4.0, y - 4.0)])
    item.draw_polyline(check, ACCENT, 2.2, true)


## Fixed trees keep one look in every state; tents and blanks get distinct hover and pressed tints.
func _cell_style(item: Button, mark: int) -> void:
    var base: Color = FOREST_BG if mark == -1 else (TENT_BG if mark == 1 else GROUND)
    var hover: Color = base if mark == -1 else (Color("#EFCDB8") if mark == 1 else Color("#F7F4E6"))
    var pressed: Color = base if mark == -1 else (Color("#E9BFA5") if mark == 1 else Color("#EEEAD8"))
    item.add_theme_stylebox_override("normal", _cell_box(base))
    item.add_theme_stylebox_override("disabled", _cell_box(base))
    item.add_theme_stylebox_override("hover", _cell_box(hover))
    item.add_theme_stylebox_override("pressed", _cell_box(pressed))
    item.add_theme_stylebox_override("focus", _focus_ring(10))


func _tap(index: int) -> void:
    if level["trees"].has(index):
        return
    _set_mark(index, (int(state["marks"][index]) + 1) % 3)


## One square changes through this path for taps and hints alike, so Undo covers both.
func _set_mark(index: int, next: int) -> void:
    if level["trees"].has(index):
        return
    var cell: Button = cells[index]
    motion.press(cell)
    var was_solved: bool = Rules.complete(level, state["marks"])
    var was_lines: Dictionary = _line_matches(state["marks"])
    var prev_marks: Array = state["marks"].duplicate()
    history.append(state["marks"].duplicate())
    if history.size() > 50:
        history.pop_front()
    if not Progress.update(state, index, next):
        history.pop_back()
        return
    if in_daily:
        # Today's board never unlocks journey boards.
        state["unlocked"] = journey_state["unlocked"]
    _save()
    _refresh()
    _advance_coach(prev_marks)
    motion.pop(cell)
    if int(state["marks"][index]) == 1 and _has_conflict():
        motion.shake(cell)
    if Rules.complete(level, state["marks"]):
        if not was_solved:
            _on_solved()
            _celebrate()
    else:
        _sweep_new_lines(was_lines)


func _advance_coach(prev_marks: Array) -> void:
    if coach_step >= 3 or in_daily:
        return
    coach_step = Coach.advance(coach_step, prev_marks, state["marks"], Rules.complete(level, state["marks"]))
    if coach_step == 3:
        Coach.save_done()
    _refresh_coach()


func _refresh_coach() -> void:
    var shown: bool = _coach_shown()
    coach_label.visible = shown
    coach_skip.visible = shown
    coach_label.text = tr(Coach.text_for(coach_step))
    _refresh_tap_help()


func _coach_shown() -> bool:
    return coach_step < 3 and not in_daily


## The tap help is for the first journey board only, and it repeats the coach's first tip,
## so it shows only once the coach is finished or skipped.
func _refresh_tap_help() -> void:
    tap_help.visible = not in_daily and int(state["level"]) == 0 and not _coach_shown()


func _skip_coach() -> void:
    coach_step = 3
    Coach.save_done()
    _refresh_coach()


## Runs once when a board is first solved in this move: a daily solve is recorded for
## today, a journey solve counts toward badges and any new badge line joins the message.
func _on_solved() -> void:
    if in_daily:
        Daily.record_solve(daily_date)
        daily_label.text = Daily.status_text(daily_date)
        return
    var line: String = Milestones.record(str(int(state["level"])), Factory.COUNT)
    _refresh_meta()
    if line != "":
        status_label.text += " " + line
    var board_number: int = int(state["level"]) + 1
    if Chapters.is_last_in_chapter(board_number, Factory.COUNT):
        status_label.text += " " + tr("Chapter complete: %s.") % Chapters.name_of(board_number)


## One muted meta line under the heading: the chapter (journey only), then the badges
## earned and the next goal.
func _refresh_meta() -> void:
    var parts: Array[String] = []
    if not in_daily:
        parts.append(Chapters.line(int(state["level"]) + 1, Factory.COUNT))
    for part in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if part != "":
            parts.append(part)
    chapter_label.text = "  •  ".join(parts)
    chapter_label.visible = chapter_label.text != ""


## Key for hint and reveal counts: today's board has its own key, each journey board its index.
func _level_key() -> String:
    if in_daily:
        return Daily.level_key(daily_date)
    return str(int(state["level"]))


## Rows and columns whose tent count has just reached its target get a light sweep.
func _sweep_new_lines(was: Dictionary) -> void:
    var now: Dictionary = _line_matches(state["marks"])
    var n: int = int(level["size"])
    for r in range(n):
        if now["rows"][r] and not was["rows"][r]:
            var row_cells: Array = []
            for c in range(n):
                row_cells.append(cells[r * n + c])
            motion.sweep(row_cells, SWEEP_GLOW)
    for c in range(n):
        if now["cols"][c] and not was["cols"][c]:
            var col_cells: Array = []
            for r in range(n):
                col_cells.append(cells[r * n + c])
            motion.sweep(col_cells, SWEEP_GLOW)


func _celebrate() -> void:
    motion.sweep(cells, SWEEP_GLOW)
    motion.celebrate(self, grid.get_global_rect().get_center(), [ACCENT, FOREST_PALE, GROUND])


func _line_matches(marks: Array) -> Dictionary:
    var n: int = int(level["size"])
    var counts: Dictionary = Rules.line_counts(level, Rules.tents_from_marks(marks))
    var rows: Array = []
    var cols: Array = []
    for i in range(n):
        rows.append(counts["rows"][i] == level["rows"][i])
        cols.append(counts["cols"][i] == level["cols"][i])
    return {"rows": rows, "cols": cols}


## True when the status cue reports a rule violation the last tap may have caused.
func _has_conflict() -> bool:
    return Rules.conflict(level, state["marks"])


func _hint() -> void:
    var index: int = int(state["level"])
    var hint: Dictionary = Hints.next_hint(level, state["marks"], Factory.reference_tents(index))
    var action: String = HintLog.step(_level_key(), str(state["marks"]), hint)
    if action == "reveal":
        var cell_index: int = int(hint["cells"][0])
        _set_mark(cell_index, int(hint["value"]))
        if not Rules.complete(level, state["marks"]):
            status_label.text = str(hint["reveal_text"])
            status_label.add_theme_color_override("font_color", ACCENT)
            status_label.add_theme_color_override("font_focus_color", ACCENT)
            status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)
        (cells[cell_index] as Button).grab_focus()
        return
    status_label.text = str(hint["text"])
    status_label.add_theme_color_override("font_color", ACCENT)
    status_label.add_theme_color_override("font_focus_color", ACCENT)
    status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)
    Feedback.play("tap", self)
    for i in hint["area"]:
        motion.pulse(cells[int(i)], 0.08)
    if not hint["cells"].is_empty():
        (cells[int(hint["cells"][0])] as Button).grab_focus()


## Marks grass on empty squares in finished rows and columns in one undoable step.
func _grass_lines() -> void:
    var next: Array = Rules.grass_for_met_lines(level, state["marks"])
    if next == state["marks"]:
        return
    var was_solved: bool = Rules.complete(level, state["marks"])
    var changed: Array = []
    for i in range(next.size()):
        if int(next[i]) != int(state["marks"][i]):
            changed.append(i)
    var prev_marks: Array = state["marks"].duplicate()
    history.append(prev_marks.duplicate())
    if history.size() > 50:
        history.pop_front()
    state["marks"] = next
    if in_daily:
        state["unlocked"] = journey_state["unlocked"]
    _save()
    _refresh()
    Feedback.play("place", self)
    for i in changed:
        motion.pulse(cells[int(i)], 0.06)
    _advance_coach(prev_marks)
    if Rules.complete(level, state["marks"]) and not was_solved:
        _on_solved()
        _celebrate()


func _undo() -> void:
    if history.is_empty():
        return
    state["marks"] = history.pop_back()
    _save()
    _refresh()


func _restart() -> void:
    history.clear()
    HintLog.reset_pending()
    state["marks"] = Rules.blank_marks(level)
    _save()
    _refresh()
    motion.stagger_in(cells)


func _previous() -> void:
    if in_daily or int(state["level"]) <= 0:
        return
    Progress.change_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(grid, -1)


func _next() -> void:
    if in_daily or not Progress.can_advance(state):
        return
    if coach_step < 3:
        coach_step = 3
        Coach.save_done()
        _refresh_coach()
    Progress.change_level(state, int(state["level"]) + 1)
    _save()
    _load_level()
    motion.slide_swap(grid, 1)


func set_reduced_motion(on: bool) -> void:
    motion.reduced_motion = on
    if reduce_toggle != null and reduce_toggle.button_pressed != on:
        reduce_toggle.button_pressed = on
    if not Settings.save_reduced_motion(on):
        push_warning("Quiet Camp could not save the motion setting locally.")


## Today's board starts a session that is not saved as the journey: enter and leave
## restore the journey copy exactly. Daily play never unlocks or moves journey boards.
func _toggle_daily() -> void:
    if in_daily:
        _leave_daily()
    else:
        _enter_daily()


func _enter_daily() -> void:
    journey_state = state.duplicate(true)
    daily_date = Daily.today()
    in_daily = true
    state = journey_state.duplicate(true)
    state["level"] = Daily.index_for(daily_date, Factory.COUNT)
    state["marks"] = Rules.blank_marks(Factory.make(int(state["level"])))
    var saved: Array = _saved_daily_marks(int(state["level"]))
    if not saved.is_empty():
        state["marks"] = saved
    DailyBoard.save(daily_date, true, state)
    _load_level()
    _refresh_coach()


## Today's entries saved when the app last closed (G7). Used only for the same board and
## only after the game's own validation; a saved board for another date is ignored.
func _saved_daily_marks(index: int) -> Array:
    var raw: Dictionary = DailyBoard.state_for(Daily.today())
    if raw.is_empty():
        return []
    var checked: Dictionary = Progress.validated(raw)
    if int(checked["level"]) != index or not Rules.valid_marks(Factory.make(index), raw.get("marks")):
        return []
    return checked["marks"]


func _leave_daily() -> void:
    DailyBoard.save(daily_date, false, state)
    in_daily = false
    state = journey_state
    journey_state = {}
    _load_level()
    _save()
    _refresh_coach()


func _refresh() -> void:
    var n: int = int(level["size"])
    if in_daily:
        heading.text = tr("TODAY'S BOARD  •  %s  •  %d × %d") % [level["name"], n, n]
    else:
        heading.text = tr("CLEARING %d OF %d  •  %s  •  %d × %d") % [
            int(state["level"]) + 1, Factory.COUNT, level["name"], n, n]
    _refresh_meta()
    _refresh_tap_help()
    daily_button.text = "Back to my boards" if in_daily else "Today's board"
    daily_button.accessibility_name = tr(daily_button.text)
    daily_label.text = Daily.status_text(Daily.today())
    var bad: Array = Rules.conflict_cells(level, state["marks"])
    var solved_now: bool = Rules.complete(level, state["marks"])
    for index in range(cells.size()):
        var mark: int = int(state["marks"][index])
        var item = cells[index]
        item.set_mark(mark)
        item.set_conflict(bad.has(index))
        item.set_lit(solved_now and mark == 1)
        item.disabled = mark == -1
        _cell_style(item, mark)
        var label: String = tr("fixed tree") if mark == -1 else (
            tr("tent") if mark == 1 else (tr("grass mark") if mark == 2 else tr("empty space")))
        item.accessibility_name = tr("Row %d, column %d: %s") % [
            int(index / n) + 1, index % n + 1, label]
        if bad.has(index):
            item.accessibility_name += tr(", breaks a rule")
        item.accessibility_description = tr("Tap to cycle tent, grass, blank; fixed trees cannot be edited.")

    var tents: Array = Rules.tents_from_marks(state["marks"])
    var counts: Dictionary = Rules.line_counts(level, tents)
    for r in range(n):
        var right: Label = right_counts[r]
        var row_match: bool = counts["rows"][r] == level["rows"][r]
        _set_count(right, int(level["rows"][r]), row_match)
        right.accessibility_name = tr("Row %d: %s, %s") % [
            r + 1, _tents(int(level["rows"][r])), tr("target met") if row_match else tr("not met yet")]
        right.add_theme_color_override("font_color", ACCENT if row_match else INK)
        right.add_theme_color_override("font_focus_color", ACCENT if row_match else INK)
        right.add_theme_color_override("font_hover_pressed_color", ACCENT if row_match else INK)
    for c in range(n):
        var top: Label = top_counts[c]
        var col_match: bool = counts["cols"][c] == level["cols"][c]
        _set_count(top, int(level["cols"][c]), col_match)
        top.accessibility_name = tr("Column %d: %s, %s") % [
            c + 1, _tents(int(level["cols"][c])), tr("target met") if col_match else tr("not met yet")]
        top.add_theme_color_override("font_color", ACCENT if col_match else INK)
        top.add_theme_color_override("font_focus_color", ACCENT if col_match else INK)
        top.add_theme_color_override("font_hover_pressed_color", ACCENT if col_match else INK)

    progress_label.text = tr("%s, %d needed") % [_tents(tents.size()), level["trees"].size()]
    var completed: bool = Rules.complete(level, state["marks"])
    status_label.text = Rules.status(level, state["marks"])
    if completed and HintLog.used(_level_key()) > 0:
        status_label.text += " " + HintLog.solved_note(_level_key())
    status_label.add_theme_color_override("font_color", ACCENT if completed else MUTED)
    status_label.add_theme_color_override("font_focus_color", ACCENT if completed else MUTED)
    status_label.add_theme_color_override("font_hover_pressed_color", ACCENT if completed else MUTED)
    undo_button.disabled = history.is_empty()
    hint_button.disabled = completed
    grass_button.disabled = completed or Rules.grass_for_met_lines(level, state["marks"]) == state["marks"]
    next_button.disabled = in_daily or not Progress.can_advance(state)
    prev_button.disabled = in_daily or int(state["level"]) == 0
    # After a solve, Next is the one primary action; before it, the board is the action.
    _restyle(next_button, KIND_PRIMARY if completed and not next_button.disabled else KIND_QUIET)


## "1 tent" or "N tents" for the count labels that screen readers announce.
func _tents(count: int) -> String:
    return tr("1 tent") if count == 1 else tr("%d tents") % count


## The count is the target alone; a met count gets a drawn check (see _draw_count_check).
func _set_count(item: Label, value: int, met: bool) -> void:
    item.text = str(value)
    item.set_meta("met", met)
    item.queue_redraw()


## Always the journey copy while today's board is open, so the journey is never overwritten.
func _save() -> void:
    var saved: Dictionary = journey_state if in_daily else state
    if not Progress.save(saved):
        push_warning("Quiet Camp could not save progress locally.")
    if in_daily:
        DailyBoard.save(daily_date, true, state)


func _share() -> void:
    # Today's board is shared as the journey clearing it is on, never as a daily index.
    var shown: int = int((journey_state if in_daily else state)["level"]) + 1
    var message: String = tr("Quiet Camp: can you find the tents on clearing %d?") % shown
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(shown)
    DisplayServer.clipboard_set(message)
    status_label.text = "Challenge text prepared. Clipboard access depends on browser permissions."
