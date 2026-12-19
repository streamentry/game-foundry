extends Control
## Playable engineering reference: verified offline puzzles, daily mode, undo/redo,
## hints, local save/resume and a reduce-motion setting. Not a validated App Store
## market opportunity.

const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Rules = preload("res://scripts/binary_rules.gd")
const Conflicts = preload("res://scripts/conflicts.gd")
const Factory = preload("res://scripts/puzzle_factory.gd")
const Store = preload("res://scripts/progress_store.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Journey = preload("res://scripts/journey.gd")
const ChapterPips = preload("res://scripts/chapter_pips.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const Display = preload("res://scripts/display.gd")

const SETTINGS_PATH: String = "user://settings.json"

# Palette sampled from icon.png (slate field, cream tiles, coral and dark-slate tokens).
const BG := Color("#2F4858")
const BG_MUTED := Color("#B7C3CB")
const SURFACE := Color("#EFEADF")
const SURFACE_ALT := Color("#E2DACA")
const SURFACE_HOVER := Color("#F7F3EA")
const SURFACE_PRESSED := Color("#CFC4AE")
const GIVEN_TILE := Color("#D5CBB8")
const TILE_BORDER := Color("#BFB39A")
const BUTTON_HOVER := Color("#F3EEE3")
const INK := Color("#1C2D3A")
const INK_MUTED := Color("#4A5B66")
const INK_ON_BG := Color("#EFEADF")
const ACCENT := Color("#EA6854")
const ACCENT_INK := Color("#14212B")
const ACCENT_SOFT := Color("#F6B8A6")
const SUCCESS := Color("#2E6B57")
const ERROR := Color("#A33A2C")
## Disabled navigation text on BG: 3.35:1 (non-text 3:1 met), readable without an outline.
const NAV_DISABLED := Color("#8A9BA8")

var motion := Motion.new()
var reduced_motion: bool = false
var puzzle: Dictionary = {}
var board: Array = []
var mode: String = "daily"
var day: String = ""
var undo_stack: Array = []
var redo_stack: Array = []
var cell_buttons: Array = []
var status_label: Label
var puzzle_label: Label
var chapter_label: Label
var board_grid: GridContainer
var reduced_toggle: CheckButton
var level_prev: Button
var level_next: Button
var hint_button: Button
var undo_button: Button
var daily_button: Button
var daily_label: Label
var help_button: Button
var help_panel: Control              # the HelpSheet (untyped access to open/close/reduced_motion)
## The last hint's sentence on the current board, shown under "Why?" on the help sheet.
var last_why: String = ""
## The three mode segments by key: "daily", "small", "large".
var mode_buttons: Dictionary = {}
var segment_fonts: Dictionary = {}
## Milestone line for the level just solved; shown in its solve message until the board changes.
var last_milestone: String = ""
## Flat indices of the squares in the broken rule named by the status line; empty when none.
var conflict_cells: Array = []
## True while the journey "Next level" button is styled as the primary action (after a journey solve).
var next_is_primary: bool = false
## Solved journey levels, read from the milestones file once at start and after each solve.
var journey_solved: Array = []
var chapter_pips: ChapterPips
## The centred text column (labels, board panel, action rows); width refit on viewport change.
var column_box: VBoxContainer

## Page margins (18 px each side), board plate padding (10 px each side) and the grid gap.
const PAGE_INSET: float = 36.0
const PLATE_INSET: float = 20.0
const CELL_GAP: int = 6
const COLUMN_MAX: float = 344.0
const CELL_MIN: int = 44


func _ready() -> void:
    get_viewport().size_changed.connect(_fit_layout)
    motion.watch_buttons(self)
    motion.owner = self
    reduced_motion = _load_reduced_motion()
    motion.reduced_motion = reduced_motion
    var restored: Dictionary = Store.restore()
    if restored.is_empty():
        day = _today()
        puzzle = Factory.for_day(day, 4)
        board = puzzle["givens"].duplicate(true)
    else:
        mode = restored["mode"]
        day = restored["day"]
        puzzle = restored["puzzle"]
        board = restored["board"]
    _reload_journey()
    _build_view()
    _refresh()
    if DailyBoard.was_open(Daily.today()):
        _open_daily()


func _today() -> String:
    var today: Dictionary = Time.get_date_dict_from_system()
    return "%04d-%02d-%02d" % [today["year"], today["month"], today["day"]]


## Today's board. Its progress is kept per day, so re-entering the same day resumes it.
func _open_daily() -> void:
    var resume: Array = _resumable_daily_board()
    _close_daily()
    mode = "daily"
    day = _today()
    puzzle = Factory.for_day(day, 4)
    _begin_puzzle()
    if not resume.is_empty():
        board = resume
        _refresh()
        _save()


## Entries of today's board saved before, or [] to start fresh. The saved copy goes
## through the game's own save validation; a board for another day is never returned.
func _resumable_daily_board() -> Array:
    var raw: Dictionary = DailyBoard.state_for(_today())
    if raw.is_empty():
        return []
    var clean: Dictionary = Store.validate(raw)
    if clean.is_empty() or clean["mode"] != "daily" or clean["day"] != _today():
        return []
    return clean["board"]


## Leaving today's board (to a level or free play) remembers it as closed.
func _close_daily() -> void:
    if mode == "daily" and not puzzle.is_empty():
        DailyBoard.save(day, false, _daily_snapshot())


func _daily_snapshot() -> Dictionary:
    return {"version": Store.SAVE_VERSION, "mode": "daily", "day": day, "level": 0,
        "size": puzzle["size"], "seed": puzzle["seed"], "board": board}


## level is 1-based and matches the on-screen "LEVEL n of COUNT" text.
func _open_level(level: int) -> void:
    _close_daily()
    mode = "level"
    day = ""
    puzzle = Factory.make_level(level - 1)
    _begin_puzzle()


func _step_level(delta: int) -> void:
    var in_level: bool = mode == "level"
    var current: int = int(puzzle.get("level", 0)) if in_level else 0
    var target: int = clampi(current + delta, 1, Factory.COUNT)
    if not in_level and delta > 0:
        target = _journey_target()
    if target != current:
        _open_level(target)


## The first journey board the player has not solved yet (1-based).
func _journey_target() -> int:
    return Journey.first_unsolved(journey_solved, Factory.COUNT)


## Reads the solved journey levels once; _refresh() never touches the file.
func _reload_journey() -> void:
    journey_solved = Journey.solved_levels()


func _open_practice(size: int) -> void:
    _close_daily()
    mode = "free"
    day = ""
    var rng := RandomNumberGenerator.new()
    rng.randomize()
    puzzle = Factory.make(int(rng.randi()), size)
    _begin_puzzle()


func _begin_puzzle() -> void:
    if puzzle.is_empty():
        return
    board = puzzle["givens"].duplicate(true)
    undo_stack.clear()
    redo_stack.clear()
    HintLog.reset_pending()
    last_milestone = ""
    last_why = ""
    _build_view()
    motion.slide_swap(board_grid, 1)
    _refresh()
    _save()


## Width of the text column: the screen minus page margins, never wider than the 414 px design.
func _column_px() -> float:
    var width: float = get_viewport().get_visible_rect().size.x if is_inside_tree() else COLUMN_MAX + PAGE_INSET
    return minf(COLUMN_MAX, width - PAGE_INSET)


## Square side for an n x n board: fits the column, clamped to [CELL_MIN, the design size].
func _cell_px(n: int) -> int:
    var design: int = 74 if n <= 4 else 49
    var fit: int = int(floor((_column_px() - PLATE_INSET - float((n - 1) * CELL_GAP)) / float(n)))
    return clampi(fit, CELL_MIN, design)


## Re-fits the column and board cells after a viewport size change (rotation, split view).
func _fit_layout() -> void:
    if column_box != null:
        column_box.custom_minimum_size.x = _column_px()
    if board_grid == null or cell_buttons.is_empty():
        return
    var side: int = _cell_px(board_grid.columns)
    for button in cell_buttons:
        (button as Button).custom_minimum_size = Vector2(side, side)


func _build_view() -> void:
    for child in get_children():
        remove_child(child)
        child.queue_free()
    cell_buttons.clear()

    var background := ColorRect.new()
    add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    background.color = BG
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE

    var scroll := ScrollContainer.new()
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    (func() -> void: Feedback.attach_toggles(self)).call_deferred()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER

    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    margin.add_theme_constant_override("margin_left", 18)
    margin.add_theme_constant_override("margin_right", 18)
    margin.add_theme_constant_override("margin_top", 28)
    margin.add_theme_constant_override("margin_bottom", 28)
    scroll.add_child(margin)

    var center := CenterContainer.new()
    center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    margin.add_child(center)

    var column := VBoxContainer.new()
    column.custom_minimum_size = Vector2(_column_px(), 0)
    column.add_theme_constant_override("separation", 17)
    center.add_child(column)
    column_box = column

    # Header: the short title, with the round "?" button at its right (the rules live behind it).
    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", 10)
    column.add_child(header)
    var title := _label(tr("Takuzu Lab"), 25, INK_ON_BG)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    header.add_child(title)
    help_button = _help_button()
    header.add_child(help_button)

    var board_panel := PanelContainer.new()
    board_panel.add_theme_stylebox_override("panel", _panel_box())
    column.add_child(board_panel)

    var panel_column := VBoxContainer.new()
    panel_column.add_theme_constant_override("separation", 12)
    board_panel.add_child(panel_column)

    puzzle_label = _label("", 16, INK)
    panel_column.add_child(puzzle_label)
    # One muted meta line: the chapter (journey only) and the badge goal.
    chapter_label = _label("", 16, INK_MUTED)
    panel_column.add_child(chapter_label)
    chapter_pips = ChapterPips.new()
    chapter_pips.ink = INK
    chapter_pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel_column.add_child(chapter_pips)

    board_grid = GridContainer.new()
    var size: int = puzzle["size"]
    board_grid.columns = size
    board_grid.add_theme_constant_override("h_separation", 6)
    board_grid.add_theme_constant_override("v_separation", 6)
    board_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    panel_column.add_child(board_grid)

    var cell_side: int = _cell_px(size)
    for r in range(size):
        for c in range(size):
            var button := Button.new()
            button.custom_minimum_size = Vector2(cell_side, cell_side)
            button.focus_mode = Control.FOCUS_ALL
            button.pressed.connect(_press_cell.bind(r, c))
            board_grid.add_child(button)
            cell_buttons.append(button)

    status_label = _label("", 16, INK_MUTED)
    status_label.custom_minimum_size = Vector2(0, 24)  # keeps the layout still when the line is empty
    panel_column.add_child(status_label)

    var actions := HFlowContainer.new()
    actions.add_theme_constant_override("h_separation", 7)
    actions.add_theme_constant_override("v_separation", 7)
    column.add_child(actions)
    undo_button = _action("Undo", _undo)
    _tonal(undo_button)
    actions.add_child(undo_button)
    actions.add_child(_action("Redo", _redo))
    hint_button = _action("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to fill in one square.")
    actions.add_child(hint_button)
    actions.add_child(_action("Restart", _restart))

    # The board choice is one quiet text row: the current board is bold with an underline bar.
    var segments := HFlowContainer.new()  # wraps, rather than widening the column, when the text grows (QA Z4)
    segments.add_theme_constant_override("h_separation", 16)
    segments.add_theme_constant_override("v_separation", 2)
    column.add_child(segments)
    daily_button = _segment("Today", _open_daily, "daily")
    segments.add_child(daily_button)
    segments.add_child(_segment("Small board", _open_practice.bind(4), "small"))
    segments.add_child(_segment("Large board", _open_practice.bind(6), "large"))

    daily_label = _label("", 16, INK_ON_BG)
    column.add_child(daily_label)

    var levels := HFlowContainer.new()
    levels.add_theme_constant_override("h_separation", 7)
    levels.add_theme_constant_override("v_separation", 7)
    column.add_child(levels)
    level_prev = _quiet("Previous level", _step_level.bind(-1))
    level_next = _quiet("Next level", _step_level.bind(1))
    levels.add_child(level_prev)
    levels.add_child(level_next)

    reduced_toggle = CheckButton.new()
    reduced_toggle.text = "Reduce motion"
    reduced_toggle.accessibility_name = tr("Reduce motion")
    reduced_toggle.add_theme_color_override("font_color", INK_ON_BG)
    reduced_toggle.add_theme_color_override("font_focus_color", INK_ON_BG)
    reduced_toggle.add_theme_color_override("font_hover_pressed_color", INK_ON_BG)
    reduced_toggle.add_theme_color_override("font_hover_color", INK_ON_BG)
    reduced_toggle.add_theme_color_override("font_pressed_color", INK_ON_BG)
    reduced_toggle.button_pressed = reduced_motion
    reduced_toggle.toggled.connect(_on_reduce_motion_toggled)
    column.add_child(reduced_toggle)

    motion.stagger_in(cell_buttons)

    # Added last so it sits above the scroll; hidden until the "?" button opens it.
    help_panel = HelpSheet.new()
    add_child(help_panel)
    help_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(help_panel)


## The "?" button in the header: a round icon button (48 px) that opens the help sheet.
func _help_button() -> Button:
    var item := Button.new()
    item.text = "?"
    item.accessibility_name = tr("Help")
    item.custom_minimum_size = Vector2(48, 48)
    item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    item.add_theme_font_size_override("font_size", 22)
    item.add_theme_stylebox_override("normal", _ring(BG_MUTED, 24))
    item.add_theme_stylebox_override("hover", _ring(INK_ON_BG, 24))
    item.add_theme_stylebox_override("pressed", _ring(INK_ON_BG, 24))
    var focus := _ring(INK_ON_BG, 24)
    focus.set_expand_margin_all(4)  # the focus outline sits outside the round edge
    item.add_theme_stylebox_override("focus", focus)
    for key in ["font_color", "font_pressed_color", "font_focus_color", "font_hover_color"]:
        item.add_theme_color_override(key, INK_ON_BG)
    item.pressed.connect(open_help)
    return item


## Opens the help sheet with the last hint's sentence. Focus returns to the control that
## had it (or to the "?" button when nothing had focus).
func open_help() -> void:
    if help_panel.visible:
        return
    var focus: Control = get_viewport().gui_get_focus_owner()
    help_panel.reduced_motion = reduced_motion
    help_panel.open(last_why, focus if focus != null else help_button)


func help_sheet() -> Control:
    return help_panel


func _panel_box() -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = SURFACE
    box.set_corner_radius_all(16)
    box.set_border_width_all(1)
    box.border_color = SURFACE_PRESSED
    box.shadow_size = 6
    box.shadow_color = Color(0.06, 0.10, 0.13, 0.35)
    box.set_content_margin_all(10)
    return box


func _box(fill: Color, radius: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.set_corner_radius_all(radius)
    return box


func _ring(color: Color, radius: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = Color.TRANSPARENT
    box.border_color = color
    box.set_border_width_all(3)
    box.set_corner_radius_all(radius)
    return box


## Day-of-month and short English month name for a "YYYY-MM-DD" key, e.g. "30 Nov".
func _short_date(key: String) -> String:
    var parts: PackedStringArray = key.split("-")
    if parts.size() != 3:
        return key
    var names: Array = [tr("Jan"), tr("Feb"), tr("Mar"), tr("Apr"), tr("May"), tr("Jun"),
        tr("Jul"), tr("Aug"), tr("Sep"), tr("Oct"), tr("Nov"), tr("Dec")]
    var month: int = clampi(int(parts[1]), 1, 12)
    return tr("%d %s") % [int(parts[2]), names[month - 1]]


## Secondary action: no fill, a 2 px light outline, light text. Hover and press thicken the outline.
func _action(title: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = tr(title)
    button.accessibility_name = tr(title)
    button.custom_minimum_size = Vector2(64, 48)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        button.add_theme_color_override(key, INK_ON_BG)
    button.add_theme_color_override("font_disabled_color", BG_MUTED)
    button.add_theme_stylebox_override("normal", _outline_box(Color.TRANSPARENT, BG_MUTED, 2))
    button.add_theme_stylebox_override("hover", _outline_box(Color.TRANSPARENT, INK_ON_BG, 2))
    button.add_theme_stylebox_override("pressed", _outline_box(Color.TRANSPARENT, INK_ON_BG, 3))
    button.add_theme_stylebox_override("disabled", _outline_box(Color.TRANSPARENT, Color(BG_MUTED, 0.5), 1))
    button.add_theme_stylebox_override("focus", _ring(INK_ON_BG, 12))
    button.pressed.connect(callback)
    return button

## Undo: the one tonal utility. A light fill with dark ink reads as the heavier button in
## grayscale, and the outlines around it stay light lines on the slate.
func _tonal(button: Button) -> void:
    for key in ["font_color", "font_hover_color", "font_pressed_color"]:
        button.add_theme_color_override(key, INK)
    button.add_theme_color_override("font_focus_color", INK)
    button.add_theme_color_override("font_disabled_color", INK_MUTED)
    button.add_theme_stylebox_override("normal", _outline_box(SURFACE_ALT, INK, 1))
    button.add_theme_stylebox_override("hover", _outline_box(BUTTON_HOVER, INK, 1))
    button.add_theme_stylebox_override("pressed", _outline_box(SURFACE_PRESSED, INK, 2))
    button.add_theme_stylebox_override("disabled", _outline_box(SURFACE_ALT, Color(INK, 0.5), 1))
    button.add_theme_stylebox_override("focus", _ring(INK, 12))

## Quiet text-style navigation: no fill or border, muted text.
func _quiet(title: String, callback: Callable) -> Button:
    var button := _action(title, callback)
    for key in ["normal", "hover", "pressed", "disabled"]:
        button.add_theme_stylebox_override(key, _box(Color.TRANSPARENT, 12))
    for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        button.add_theme_color_override(key, BG_MUTED)
    button.add_theme_color_override("font_disabled_color", NAV_DISABLED)
    return button

## One board in the choice row. The key is remembered so _refresh can mark the current one.
func _segment(title: String, callback: Callable, key: String) -> Button:
    var button := _action(title, callback)
    button.custom_minimum_size = Vector2(0, 48)
    button.size_flags_horizontal = Control.SIZE_FILL
    mode_buttons[key] = button
    return button

## Shows the current board by weight and an underline bar, never by colour alone: bold light
## ink with a 3 px bar under it. The others are plain muted text with no box.
func _style_segment(button: Button, selected: bool) -> void:
    var underline := StyleBoxFlat.new()
    underline.bg_color = Color.TRANSPARENT
    underline.content_margin_left = 6.0
    underline.content_margin_right = 6.0
    if selected:
        underline.border_width_bottom = 3
        underline.border_color = INK_ON_BG
    for key in ["normal", "hover", "pressed", "disabled"]:
        button.add_theme_stylebox_override(key, underline)
    var text_color: Color = INK_ON_BG if selected else BG_MUTED
    for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        button.add_theme_color_override(key, text_color)
    button.add_theme_font_override("font", _segment_font(700 if selected else 400))

## One SystemFont per weight, created once: a new font on every refresh breaks text shaping.
func _segment_font(weight: int) -> SystemFont:
    if not segment_fonts.has(weight):
        var font := SystemFont.new()
        font.font_names = PackedStringArray(["Helvetica Neue", "Arial", "sans-serif"])  # z4: not ui (SystemFont only, no bundled files)
        font.font_weight = weight
        segment_fonts[weight] = font
    return segment_fonts[weight]

func _outline_box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
    var box := _box(fill, 12)
    box.set_border_width_all(width)
    box.border_color = border
    return box


func _label(message: String, size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = message
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_focus_color", color)
    label.add_theme_color_override("font_hover_pressed_color", color)
    return label


func _press_cell(r: int, c: int) -> void:
    if puzzle["givens"][r][c] != -1:
        return
    var next_value: int = -1
    if board[r][c] == -1:
        next_value = 0
    elif board[r][c] == 0:
        next_value = 1
    motion.press(_cell_at(r, c))
    _apply_move(r, c, next_value)


func _cell_at(r: int, c: int) -> Button:
    return cell_buttons[r * int(puzzle["size"]) + c]


func _apply_move(r: int, c: int, value: int) -> void:
    if board[r][c] == value:
        return
    undo_stack.append(board.duplicate(true))
    if undo_stack.size() > 100:
        undo_stack.pop_front()
    redo_stack.clear()
    board[r][c] = value
    _record_completion()
    _refresh()
    var cell := _cell_at(r, c)
    if value != -1:
        motion.pop(cell)
    if not Rules.is_valid(board):
        motion.shake(cell)
    elif Rules.is_solved(board):
        motion.sweep(cell_buttons)
        motion.celebrate(self, board_grid.get_global_rect().get_center(), [ACCENT, SUCCESS, SURFACE])
        if mode == "level":
            motion.pop(chapter_pips)
        if mode == "level" and int(puzzle["level"]) < Factory.COUNT:
            level_next.grab_focus()
    else:
        _sweep_completed_lines(r, c)
    _save()


## Records a finished board once. A daily board feeds the forgiving streak; a journey
## level feeds the badges, and any new milestone line joins its solve message.
func _record_completion() -> void:
    if not Rules.is_solved(board):
        return
    if mode == "daily":
        Daily.record_solve(day)
    elif mode == "level":
        var level_number: int = int(puzzle["level"])
        last_milestone = Milestones.record(str(level_number), Factory.COUNT)
        _reload_journey()
        if Chapters.is_last_in_chapter(level_number, Factory.COUNT):
            var chapter_note: String = str(TranslationServer.translate("Chapter complete: %s.")) % Chapters.name_of(level_number)
            last_milestone = (last_milestone + " " + chapter_note).strip_edges()


func _sweep_completed_lines(r: int, c: int) -> void:
    var size: int = puzzle["size"]
    if not board[r].has(-1):
        var row_cells: Array = []
        for col in range(size):
            row_cells.append(_cell_at(r, col))
        motion.sweep(row_cells, ACCENT_SOFT)
    var column: Array = []
    for row in range(size):
        column.append(board[row][c])
    if not column.has(-1):
        var column_cells: Array = []
        for row in range(size):
            column_cells.append(_cell_at(row, c))
        motion.sweep(column_cells, ACCENT_SOFT)


func _undo() -> void:
    if undo_stack.is_empty():
        return
    redo_stack.append(board.duplicate(true))
    board = undo_stack.pop_back()
    _refresh()
    _save()


func _redo() -> void:
    if redo_stack.is_empty():
        return
    undo_stack.append(board.duplicate(true))
    board = redo_stack.pop_back()
    _refresh()
    _save()


func _restart() -> void:
    undo_stack.append(board.duplicate(true))
    redo_stack.clear()
    board = puzzle["givens"].duplicate(true)
    _refresh()
    motion.stagger_in(cell_buttons)
    _save()


## First press points at a mistake or the next deducible step; second press fills in one square.
@warning_ignore("integer_division")
func _hint() -> void:
    var size: int = puzzle["size"]
    var hint: Dictionary = Hints.next_hint(board, puzzle["solution"])
    var action: String = HintLog.step(_hint_key(), str(board), hint)
    if action == "none":
        _refresh()
        return
    last_why = str(hint["text"])
    var cell_index: int = int(hint["cells"][0])
    if action == "reveal":
        _apply_move(cell_index / size, cell_index % size, int(hint["value"]))
        if not Rules.is_solved(board):
            _set_status(str(hint["reveal_text"]), INK)
        _cell_at(cell_index / size, cell_index % size).grab_focus()
        return
    _set_status(str(hint["text"]), INK)
    Feedback.play("tap", self)
    for i in hint["area"]:
        motion.pulse(_cell_at(int(i) / size, int(i) % size), 0.08)
    _cell_at(cell_index / size, cell_index % size).grab_focus()


## Hint counts are kept per board: the day, the level number, or size and seed for free play.
func _hint_key() -> String:
    if mode == "daily":
        return Daily.level_key(day)
    if mode == "level":
        return "level-%d" % int(puzzle["level"])
    return "free-%d-%d" % [int(puzzle["size"]), int(puzzle["seed"])]


## Badges earned and the next goal on one line, e.g. "Badges: First Ten  •  9 more boards ...".
func _progress_line() -> String:
    var parts: Array[String] = []
    var badges: String = Milestones.badges_text(Factory.COUNT)
    var next_goal: String = Milestones.next_text(Factory.COUNT)
    if not badges.is_empty():
        parts.append(badges)
    if not next_goal.is_empty():
        parts.append(next_goal)
    return "  •  ".join(parts)


func _set_status(message: String, color: Color) -> void:
    status_label.text = message
    status_label.add_theme_color_override("font_color", color)
    status_label.add_theme_color_override("font_focus_color", color)
    status_label.add_theme_color_override("font_hover_pressed_color", color)


func _on_reduce_motion_toggled(on: bool) -> void:
    reduced_motion = on
    motion.reduced_motion = on
    _save_reduced_motion(on)


func _load_reduced_motion() -> bool:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return false
    var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
    if decoded is Dictionary and (decoded as Dictionary).get("reduced_motion") is bool:
        return bool((decoded as Dictionary)["reduced_motion"])
    return false


func _save_reduced_motion(on: bool) -> void:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Could not save Takuzu Lab settings; reduce motion applies to this session only.")
        return
    file.store_string(JSON.stringify({"reduced_motion": on}))
    file.close()


func _save() -> void:
    if not Store.write(mode, day, puzzle, board):
        push_warning("Could not persist Takuzu Lab progress; the board remains playable.")
    if mode == "daily" and not puzzle.is_empty():
        DailyBoard.save(day, true, _daily_snapshot())


## Board content on screen that is not UI text: the current level's name.
func localization_exempt() -> Array:
    var board_name: String = str(puzzle.get("name", ""))
    return [] if board_name == "" else [board_name]


func _refresh() -> void:
    var valid: bool = Rules.is_valid(board)
    var conflict: Dictionary = Conflicts.find(board)
    conflict_cells = conflict.get("cells", [])
    var size: int = puzzle["size"]
    var heading: String = tr("FREE PLAY")
    if mode == "daily":
        puzzle_label.text = tr("Today's board · %s") % _short_date(day)
    else:
        if mode == "level":
            heading = tr("LEVEL %d of %d · %s") % [int(puzzle["level"]), Factory.COUNT, puzzle["name"]]
        puzzle_label.text = tr("%s • %d×%d • %d starting clues") % [heading, size, size, puzzle["given_count"]]
    # The date line is meta on today's board; on the other boards the name is the heading.
    puzzle_label.add_theme_color_override("font_color", INK_MUTED if mode == "daily" else INK)
    _refresh_meta()
    chapter_pips.visible = mode == "level"
    if mode == "level":
        var pips: Dictionary = ChapterPips.states_for(int(puzzle["level"]), journey_solved, Factory.COUNT, Chapters.SIZE)
        var pip_states: Array = pips["states"]
        chapter_pips.show_states(pip_states, int(pips["current"]))
        chapter_pips.accessibility_name = tr("Chapter progress: %d of %d boards solved.") % [int(pips["solved_count"]), pip_states.size()]
    var selected_key: String = ""
    if mode == "daily":
        selected_key = "daily"
    elif mode == "free":
        selected_key = "small" if size == 4 else ("large" if size == 6 else "")
    for key in mode_buttons:
        _style_segment(mode_buttons[key], key == selected_key)
    var level_number: int = int(puzzle.get("level", 0)) if mode == "level" else 0
    level_prev.disabled = level_number <= 1
    level_next.disabled = mode == "level" and level_number >= Factory.COUNT
    var in_level: bool = mode == "level"
    if in_level:
        level_next.text = tr("Next level")
        level_next.accessibility_name = tr("Next level")
        level_next.accessibility_description = ""
    else:
        level_next.text = tr("Continue journey")
        level_next.accessibility_name = tr("Continue journey")
        level_next.accessibility_description = tr("Opens board %d: the first one you have not solved yet.") % _journey_target()
    _style_next(in_level and Rules.is_solved(board) and level_number < Factory.COUNT)
    for r in range(size):
        for c in range(size):
            var cell: Button = _cell_at(r, c)
            var given: bool = puzzle["givens"][r][c] != -1
            cell.disabled = given
            cell.text = ""
            var spoken_value: String = tr("empty") if board[r][c] == -1 else str(board[r][c])
            cell.accessibility_name = tr("Row %d, column %d: %s") % [r + 1, c + 1, spoken_value]
            cell.accessibility_description = tr("Fixed clue") if given else tr("Empty square you can change. Tap to switch between empty, ring (0) and disc (1).")
            cell.tooltip_text = tr("Row %d, column %d, %s") % [
                r + 1, c + 1, tr("fixed clue") if given else tr("editable")
            ]
            _style_cell(cell, given)
            if conflict_cells.has(r * size + c):
                _mark_conflict(cell, given)
            _style_token(cell, board[r][c], given, size)

    hint_button.disabled = Rules.is_solved(board)
    daily_label.text = Daily.status_text(Daily.today())
    if Rules.is_solved(board):
        var parts: Array[String] = [tr("Complete. Every rule checks out.")]
        var note: String = HintLog.solved_note(_hint_key())
        if not note.is_empty():
            parts.append(note)
        if not last_milestone.is_empty():
            parts.append(last_milestone)
        status_label.text = " ".join(parts)
        status_label.add_theme_color_override("font_color", SUCCESS)
        status_label.add_theme_color_override("font_focus_color", SUCCESS)
        status_label.add_theme_color_override("font_hover_pressed_color", SUCCESS)
    elif not valid or Factory.count_solutions(board, 1) == 0:
        if conflict.is_empty():
            status_label.text = tr("Contradiction: this board cannot be completed. Undo or change a cell.")
        else:
            status_label.text = str(conflict["text"])
        status_label.add_theme_color_override("font_color", ERROR)
        status_label.add_theme_color_override("font_focus_color", ERROR)
        status_label.add_theme_color_override("font_hover_pressed_color", ERROR)
    else:
        # Nothing to report. On the first journey board, until the first move, the line
        # teaches the one tap the game needs; the full rules live behind "?".
        var first_board: bool = mode == "level" and int(puzzle.get("level", 0)) == 1
        status_label.text = tr("Tap a square to place a ring.") if first_board and undo_stack.is_empty() else ""
        status_label.add_theme_color_override("font_color", INK_MUTED)
        status_label.add_theme_color_override("font_focus_color", INK_MUTED)
        status_label.add_theme_color_override("font_hover_pressed_color", INK_MUTED)

## One meta line under the board name: the chapter (journey only), then the badges and next goal.
func _refresh_meta() -> void:
    var parts: Array[String] = []
    if mode == "level":
        parts.append(Chapters.line(int(puzzle["level"]), Factory.COUNT))
    var progress: String = _progress_line()
    if progress != "":
        parts.append(progress)
    chapter_label.text = "  •  ".join(parts)
    chapter_label.visible = not parts.is_empty()


## Primary (accent) look for "Next level" after a journey solve; the secondary look otherwise, as _action() sets it.
func _style_next(primary: bool) -> void:
    next_is_primary = primary
    var font_keys := ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]
    if primary:
        level_next.add_theme_stylebox_override("normal", _box(ACCENT, 12))
        level_next.add_theme_stylebox_override("hover", _box(ACCENT.lightened(0.08), 12))
        level_next.add_theme_stylebox_override("pressed", _box(ACCENT.darkened(0.08), 12))
        for key in font_keys:
            level_next.add_theme_color_override(key, ACCENT_INK)
    else:
        level_next.add_theme_stylebox_override("normal", _box(SURFACE_ALT, 12))
        level_next.add_theme_stylebox_override("hover", _box(BUTTON_HOVER, 12))
        level_next.add_theme_stylebox_override("pressed", _box(SURFACE_PRESSED, 12))
        for key in font_keys:
            level_next.add_theme_color_override(key, INK)


## Every cell always draws a visible tile (empty or filled); tokens sit on top of it.
func _tile(fill: Color) -> StyleBoxFlat:
    var box := _box(fill, 9)
    box.set_border_width_all(1)
    box.border_color = TILE_BORDER
    return box


## A fixed clue has a heavy ink tile border as well as the darker tile, so it reads without colour.
func _given_tile() -> StyleBoxFlat:
    var box := _tile(GIVEN_TILE)
    box.set_border_width_all(3)
    box.border_color = INK
    return box


func _style_cell(cell: Button, given: bool) -> void:
    if given:
        cell.add_theme_stylebox_override("normal", _given_tile())
        cell.add_theme_stylebox_override("disabled", _given_tile())
    else:
        cell.add_theme_stylebox_override("normal", _tile(SURFACE_ALT))
        cell.add_theme_stylebox_override("hover", _tile(SURFACE_HOVER))
        cell.add_theme_stylebox_override("pressed", _tile(SURFACE_PRESSED))
        cell.add_theme_stylebox_override("disabled", _tile(SURFACE_ALT))
    cell.add_theme_stylebox_override("focus", _ring(INK, 9))


## Same fill as _style_cell, with a 3 px ERROR ring on squares in the named conflict.
func _mark_conflict(cell: Button, given: bool) -> void:
    if given:
        cell.add_theme_stylebox_override("normal", _conflict_tile(GIVEN_TILE))
        cell.add_theme_stylebox_override("disabled", _conflict_tile(GIVEN_TILE))
        return
    # The focus ring moves outside the tile so it never covers the conflict ring.
    var focus := _ring(INK, 12)
    focus.set_expand_margin_all(3)
    cell.add_theme_stylebox_override("focus", focus)
    cell.add_theme_stylebox_override("normal", _conflict_tile(SURFACE_ALT))
    cell.add_theme_stylebox_override("hover", _conflict_tile(SURFACE_HOVER))
    cell.add_theme_stylebox_override("pressed", _conflict_tile(SURFACE_PRESSED))
    cell.add_theme_stylebox_override("disabled", _conflict_tile(SURFACE_ALT))


func _conflict_tile(fill: Color) -> StyleBoxFlat:
    var box := _tile(fill)
    box.set_border_width_all(3)
    box.border_color = ERROR
    return box


func _style_token(cell: Button, value: int, given: bool, size: int) -> void:
    var token := _token_for(cell)
    token.visible = value != -1
    if value == -1:
        return
    # The two tokens differ by shape, not only colour: value 1 is a solid disc, value 0 is an
    # open ring. Fixed clues are marked on the tile (see _given_tile), not on the token.
    var box := StyleBoxFlat.new()
    box.set_corner_radius_all(999)
    if value == 1:
        box.bg_color = ACCENT
    else:
        box.bg_color = Color.TRANSPARENT
        box.set_border_width_all(6)
        box.border_color = BG
    token.add_theme_stylebox_override("panel", box)


func _token_for(cell: Button) -> Panel:
    if cell.has_node("Token"):  # z4: not ui
        return cell.get_node("Token") as Panel
    var token := Panel.new()
    token.name = "Token"
    token.mouse_filter = Control.MOUSE_FILTER_IGNORE
    token.anchor_left = 0.15
    token.anchor_top = 0.15
    token.anchor_right = 0.85
    token.anchor_bottom = 0.85
    cell.add_child(token)
    return token


## QA-only capture states for tools/qa_shot.gd; never called in play.
##   "first" = journey board 1 before any move; "help" = board 1 after one hint, with "?" open;
##   "large" = board 1 with Larger text and High contrast on.
func qa_mode(qa: String) -> void:
    _open_level(1)
    match qa:
        "help":
            _hint()
            help_button.pressed.emit()
        "large":
            Display.set_large_text(true)
            Display.set_high_contrast(true)
            Display.apply(self)
