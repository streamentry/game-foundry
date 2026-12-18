extends Control
## Playable no-timer Kakuro with a persistent visible intersection inspector.
## Every number preview is derived from the same exact-run rules as CI.
## Motion is visual only (scripts/motion.gd); game state updates before any animation.

const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/kakuro_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const UndoStack = preload("res://scripts/undo_stack.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CompassMark = preload("res://scripts/compass_mark.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")
const Display = preload("res://scripts/display.gd")
const SolveGlow = preload("res://scripts/solve_glow.gd")

const SETTINGS_PATH: String = "user://settings.json"
## Cell px per board size, chosen so a 414 px portrait screen keeps cells at 44 px or more.
const CELL_PX_BY_SIZE: Dictionary = {5: 69, 6: 58, 7: 50}

# Navy, cream and gold, drawn from the icon. Tokens are documented in DESIGN.md section 2.
const PAPER := Color("#F2E9D2")
const SURFACE := Color("#FBF6E8")
const SURFACE_HOVER := Color("#F6F0DE")
const SURFACE_ALT := Color("#E6D9B8")
const SECONDARY_HOVER := Color("#DCCBA6")
const SECONDARY_PRESSED := Color("#CDB98E")
const HAIRLINE := Color("#A7B3BD")
const INK := Color("#0B1A3B")
const INK_MUTED := Color("#4B4F63")
const ACCENT := Color("#C9A24B")
const ACCENT_HOVER := Color("#D9B25E")
const ACCENT_PRESSED := Color("#B8903A")
const CLUE := Color("#0E2550")
const CLUE_INK := Color("#E9C974")       # brass sums on the navy clue tile (about 9:1)
const BOARD_FRAME := Color("#081733")   # deeper navy behind the grid
const CLUE_EDGE := Color("#2A4A7A")     # hairline bevel on clue tiles
const OPEN_LIP := Color("#B9B08E")      # bottom lip that makes an open tile read as set into the board
const SELECTED := Color("#F4DE95")
const PEER := Color("#EDE3C8")
const SUCCESS := Color("#2F6B4A")
const ERROR := Color("#9C2F2A")
const FOCUS := Color("#0B1A3B")
const SHADOW := Color(0.04, 0.10, 0.23, 0.16)
const CLEAR := Color(0.0, 0.0, 0.0, 0.0)
# High contrast (X4) palette: every text pair reaches 7:1 (tests/test_contrast.gd lists them).
const INK_MUTED_HC := Color("#2B2F3F")   # muted text on SURFACE, PAPER and SURFACE_ALT (8:1 or more)
const CLUE_INK_HC := Color("#FFE9A8")    # brass sums on the navy clue tile (about 12:1)
const ERROR_HC := Color("#7A1F1B")
const SUCCESS_HC := Color("#1F4D35")

var state: Dictionary = {}
## The saved journey while a daily board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
var daily_index: int = -1
## Milestone and chapter lines for the latest journey solve, shown with the solve message.
var solve_note: String = ""
var level: Dictionary = {}
var selected: int = -1
## Undo snapshots of the board (capped by UndoStack). Restart pushes one too.
var history: Array = []
var reduced_motion: bool = false
var motion := Motion.new()
var serif: Font
var board_frame: PanelContainer
var board_grid: GridContainer
var cells: Array = []
var heading: Label
var progress_chip: PanelContainer
var chip_label: Label
var title_label: Label
var chapter_label: Label
var badge_label: Label
var daily_button: Button
var daily_label: Label
var progress_label: Label
var inspector_card: PanelContainer
var inspector_title: Label
var inspector_across: Label
var inspector_down: Label
var inspector_both: Label
var feedback: Label
var prev_button: Button
var next_button: Button
var undo_button: Button
var hint_button: Button
var reduce_toggle: CheckButton
var help_button: Button
var help_panel: Control              # the HelpSheet (untyped access to open/close/reduced_motion)
var compass_mark: Control            # the faint compass watermark on the board (settles on a solve)
## The last hint's sentence on the current board, shown under "Why?" on the help sheet.
var last_why: String = ""


func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    var linked: int = _linked_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    _load_settings()
    motion.reduced_motion = reduced_motion
    serif = _make_serif()
    _build_ui()
    _load_level()
    get_viewport().size_changed.connect(_fit_board)
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()   # the player closed the app while today's board was on screen


func _linked_level() -> int:
    if not OS.has_feature("web"):
        return -1
    var search: Variant = JavaScriptBridge.eval("window.location.search", true)
    if typeof(search) != TYPE_STRING:
        return -1
    for component in str(search).trim_prefix("?").split("&"):
        var pair: PackedStringArray = component.split("=")
        if pair.size() == 2 and pair[0] == "level" and pair[1].is_valid_int():
            var candidate: int = int(pair[1]) - 1
            if candidate >= 0 and candidate < Factory.COUNT:
                return candidate
    return -1


func _load_settings() -> void:
    reduced_motion = false
    if not FileAccess.file_exists(SETTINGS_PATH):
        return
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        return
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK:
        return
    if typeof(parser.data) == TYPE_DICTIONARY and typeof(parser.data.get("reduced_motion")) == TYPE_BOOL:
        reduced_motion = bool(parser.data["reduced_motion"])


func _save_settings() -> void:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Kakuro Compass settings could not be saved.")
        return
    file.store_string(JSON.stringify({"reduced_motion": reduced_motion}))
    file.close()


func _set_reduced_motion(on: bool) -> void:
    reduced_motion = on
    motion.reduced_motion = on
    if reduce_toggle != null:
        reduce_toggle.set_pressed_no_signal(on)
    _save_settings()


func _make_serif() -> Font:
    # Literata (OFL) at a pinned weight: the board numbers, sums and headline.
    return Look.font("res://fonts/Literata-Variable.ttf", 700, {"opsz": 24})


## One rounded box. Margins are the content inset for buttons, frames and cards.
func _box(bg: Color, border: Color = CLEAR, border_width: int = 0,
        radius: int = 12, margin: int = 0) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = bg
    box.border_color = border
    box.set_border_width_all(border_width)
    box.set_corner_radius_all(radius)
    box.content_margin_left = margin
    box.content_margin_right = margin
    box.content_margin_top = margin
    box.content_margin_bottom = margin
    return box


## Soft lift for raised surfaces (keypad, buttons, inspector card).
func _raise(box: StyleBoxFlat, size_px: int) -> void:
    box.shadow_color = SHADOW
    box.shadow_size = size_px
    box.shadow_offset = Vector2(0, 2)


func _label(value: String, size_px: int, color: Color = INK,
        centered: bool = false, face_serif: bool = false) -> Label:
    var label := Label.new()
    label.text = value
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.add_theme_font_size_override("font_size", size_px)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_focus_color", color)
    label.add_theme_color_override("font_hover_pressed_color", color)
    if face_serif:
        label.add_theme_font_override("font", serif)
    if centered:
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    return label


func _style_button(item: Button, primary: bool = false) -> void:
    var fill: Color = ACCENT if primary else SURFACE_ALT
    var normal := _box(fill, CLEAR, 0, 12, 7)
    _raise(normal, 4)
    var hover := _box(ACCENT_HOVER if primary else SECONDARY_HOVER, CLEAR, 0, 12, 7)
    _raise(hover, 6)
    var pressed := _box(ACCENT_PRESSED if primary else SECONDARY_PRESSED, CLEAR, 0, 12, 7)
    _raise(pressed, 1)
    item.add_theme_stylebox_override("normal", normal)
    item.add_theme_stylebox_override("hover", hover)
    item.add_theme_stylebox_override("pressed", pressed)
    item.add_theme_stylebox_override("disabled", _box(SURFACE_ALT, CLEAR, 0, 12, 7))
    item.add_theme_stylebox_override("focus", _box(CLEAR, FOCUS, 3, 12, 7))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        item.add_theme_color_override(mode, INK)
    item.add_theme_color_override("font_disabled_color", INK_MUTED)


func _button(text_value: String, callback: Callable, primary: bool = false) -> Button:
    var item := Button.new()
    item.text = text_value
    item.accessibility_name = tr(text_value)
    item.custom_minimum_size = Vector2(0, 52)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 17)
    if text_value.is_valid_int():
        item.add_theme_font_override("font", serif)
        item.add_theme_font_size_override("font_size", 22)
    _style_button(item, primary)
    item.pressed.connect(callback)
    return item


func _style_toggle(item: CheckButton) -> void:
    item.add_theme_stylebox_override("focus", _box(CLEAR, FOCUS, 3, 12, 7))
    item.add_theme_font_size_override("font_size", 16)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        item.add_theme_color_override(mode, INK)


func _row() -> HBoxContainer:
    var item := HBoxContainer.new()
    item.add_theme_constant_override("separation", 8)
    return item


## Button row that wraps onto a second line when text is too wide for one.
func _flow() -> HFlowContainer:
    var item := HFlowContainer.new()
    item.add_theme_constant_override("h_separation", 8)
    item.add_theme_constant_override("v_separation", 8)
    return item


func _card_box() -> StyleBoxFlat:
    var card := _box(SURFACE, CLEAR, 0, 12, 14)
    _raise(card, 4)
    return card


## High contrast (X4) is the shared Display switch (saved in user://display.json), so the
## game follows it rather than adding a second toggle. Display itself paints text white or
## black; the game's own palette steps up to the 7:1 pairs below for the ink it sets.
func _hc() -> bool:
    Display.load_settings()
    return Display.high_contrast


func _muted() -> Color:
    return INK_MUTED_HC if _hc() else INK_MUTED


func _clue_ink() -> Color:
    return CLUE_INK_HC if _hc() else CLUE_INK


func _error_ink() -> Color:
    return ERROR_HC if _hc() else ERROR


func _success_ink() -> Color:
    return SUCCESS_HC if _hc() else SUCCESS


## Switching the toggle restyles the board and status at once. Display connects its own
## handler first, so its pass runs before the game's colours are set again.
func _connect_contrast_toggle() -> void:
    var toggle := find_child("DisplayHighContrastToggle", true, false)
    if toggle is BaseButton and not (toggle as BaseButton).toggled.is_connected(_on_contrast_toggled):
        (toggle as BaseButton).toggled.connect(_on_contrast_toggled)


func _on_contrast_toggled(_on: bool) -> void:
    _refresh()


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
    (func() -> void:
        Feedback.attach_toggles(self)
        _connect_contrast_toggle()).call_deferred()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for setting in [["margin_left", 16], ["margin_right", 16],
                    ["margin_top", 17], ["margin_bottom", 25]]:
        margin.add_theme_constant_override(setting[0], setting[1])
    scroll.add_child(margin)

    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 10)
    margin.add_child(column)

    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", 10)
    column.add_child(header)
    title_label = _label("Two clues. One number.", 24, INK, false, true)
    title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    header.add_child(title_label)
    progress_chip = PanelContainer.new()
    progress_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    progress_chip.add_theme_stylebox_override("panel", _box(SURFACE_ALT, CLEAR, 0, 12, 6))
    header.add_child(progress_chip)
    chip_label = _label("", 16, INK, true)
    chip_label.autowrap_mode = TextServer.AUTOWRAP_OFF
    progress_chip.add_child(chip_label)
    help_button = _help_button()
    header.add_child(help_button)

    heading = _label("", 16, INK)
    column.add_child(heading)
    var center := CenterContainer.new()
    center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(center)
    board_frame = PanelContainer.new()
    var frame_box := _box(BOARD_FRAME, Color(ACCENT, 0.6), 1, 14, 6)
    _raise(frame_box, 8)
    board_frame.add_theme_stylebox_override("panel", frame_box)
    center.add_child(board_frame)
    board_grid = GridContainer.new()
    board_grid.add_theme_constant_override("h_separation", 3)
    board_grid.add_theme_constant_override("v_separation", 3)
    board_frame.add_child(board_grid)
    compass_mark = CompassMark.new()
    board_frame.add_child(compass_mark)

    # Primary input first: the keypad and its edit row sit directly under the board.
    var number_pad := GridContainer.new()
    number_pad.columns = 3
    number_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    number_pad.add_theme_constant_override("h_separation", 7)
    number_pad.add_theme_constant_override("v_separation", 7)
    column.add_child(number_pad)
    for digit in range(1, 10):
        number_pad.add_child(_button(str(digit), _enter.bind(digit), true))

    var edit := _flow()
    undo_button = _button("Undo", _undo)
    edit.add_child(undo_button)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to fill in one square.")
    edit.add_child(hint_button)
    edit.add_child(_button("Erase", _enter.bind(0)))
    edit.add_child(_button("Restart", _restart))
    column.add_child(edit)

    progress_label = _label("", 16, INK, true)
    column.add_child(progress_label)

    inspector_card = PanelContainer.new()
    inspector_card.add_theme_stylebox_override("panel", _card_box())
    column.add_child(inspector_card)
    var inspector := VBoxContainer.new()
    inspector.add_theme_constant_override("separation", 6)
    inspector_card.add_child(inspector)
    inspector_title = _label("", 17, INK, false, true)
    inspector.add_child(inspector_title)
    inspector_across = _label("", 16, INK_MUTED)
    inspector.add_child(inspector_across)
    inspector_down = _label("", 16, INK_MUTED)
    inspector.add_child(inspector_down)
    inspector_both = _label("", 16, INK)
    inspector.add_child(inspector_both)

    # Status sits under the helper; once solved the helper hides (see _refresh), so
    # the success message and Next puzzle rise to just under the digit count.
    feedback = _label("", 16, INK_MUTED, true)
    column.add_child(feedback)
    var navigation := _flow()
    prev_button = _button("Previous", _previous)
    next_button = _button("Next puzzle", _next, true)
    navigation.add_child(prev_button)
    navigation.add_child(next_button)
    column.add_child(navigation)

    chapter_label = _label("", 16, INK_MUTED, true)
    column.add_child(chapter_label)
    badge_label = _label("", 16, INK_MUTED, true)
    column.add_child(badge_label)

    daily_button = _button("Today's board", _toggle_daily)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    column.add_child(daily_button)
    daily_label = _label("", 16, INK_MUTED)
    column.add_child(daily_label)

    reduce_toggle = CheckButton.new()
    reduce_toggle.text = "Reduce motion"
    reduce_toggle.accessibility_name = tr("Reduce motion")
    _style_toggle(reduce_toggle)
    reduce_toggle.set_pressed_no_signal(reduced_motion)
    reduce_toggle.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_toggle)

    column.add_child(_button("Copy this challenge", _share))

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
    item.add_theme_stylebox_override("normal", _box(CLEAR, INK, 2, 24))
    item.add_theme_stylebox_override("hover", _box(CLEAR, INK_MUTED, 2, 24))
    item.add_theme_stylebox_override("pressed", _box(CLEAR, INK, 2, 24))
    item.add_theme_stylebox_override("focus", _box(CLEAR, FOCUS, 3, 24))
    for mode in ["font_color", "font_pressed_color", "font_focus_color"]:
        item.add_theme_color_override(mode, INK)
    item.add_theme_color_override("font_hover_color", INK_MUTED)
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


func _clue_description(index: int) -> Dictionary:
    var sums: Dictionary = {"A": 0, "D": 0}
    for run in level["runs"]:
        if int(run["clue"]) == index:
            sums[run["direction"]] = int(run["target"])
    return sums


## slide_direction: 0 = fresh load or restart (cells fade in), +1 / -1 = next / previous board.
func _load_level(slide_direction: int = 0) -> void:
    level = Factory.make(int(state["level"]))
    selected = -1
    history.clear()
    HintLog.reset_pending()
    solve_note = ""
    last_why = ""
    for child in board_grid.get_children():
        board_grid.remove_child(child)
        child.queue_free()
    cells.clear()
    var board_size: int = int(level["size"])
    var cell_px: int = int(CELL_PX_BY_SIZE.get(board_size, 50))
    board_grid.columns = board_size
    for index in range(board_size * board_size):
        var item := Button.new()
        item.custom_minimum_size = Vector2(cell_px, cell_px)
        item.focus_mode = Control.FOCUS_ALL
        item.add_theme_font_override("font", serif)
        item.add_theme_font_size_override("font_size", 24)
        item.pressed.connect(_select.bind(index))
        board_grid.add_child(item)
        cells.append(item)
        if selected == -1 and Rules.open_cell(level, index):
            selected = index
    _refresh()
    _fit_board()
    if slide_direction != 0:
        motion.slide_swap(board_frame, slide_direction)
    else:
        motion.stagger_in(cells)


func _cell_style(item: Button, open: bool, active: bool, peer: bool, conflict: bool) -> void:
    var fill: Color = CLUE
    var border: Color = CLUE_EDGE
    var border_width: int = 1
    var ink: Color = _clue_ink()
    var hover_fill: Color = CLUE
    var glow: Color = CLEAR
    var lip: bool = false
    var hc: bool = _hc()
    if hc:
        border_width = 2   # clue tiles and open squares carry heavier outlines at high contrast
    if open:
        ink = INK
        # Peers differ from plain open cells by an outline as well as the tint (X1).
        border = INK if active else (_muted() if peer else HAIRLINE)
        border_width = (4 if hc else 3) if active else ((3 if hc else 2) if peer else (2 if hc else 1))
        fill = SELECTED if active else (PEER if peer else SURFACE)
        hover_fill = fill if active else SURFACE_HOVER
        lip = not active
        if active:
            glow = ACCENT   # brass ring around the selected square
        if conflict:
            border = _error_ink()
            border_width = 4 if hc else 3
    var normal := _tile(fill, border, border_width, glow, lip)
    item.add_theme_stylebox_override("normal", normal)
    item.add_theme_stylebox_override("hover", _tile(hover_fill, border, border_width, glow, lip))
    item.add_theme_stylebox_override("pressed", _tile(SELECTED if open else CLUE, border, border_width, glow, lip))
    item.add_theme_stylebox_override("disabled", normal)
    item.add_theme_stylebox_override("focus", _box(CLEAR, FOCUS, 3, 7))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
        item.add_theme_color_override(mode, ink)


## Squares keep the table size, and shrink only when the screen is too narrow for it.
func _cell_px(board_size: int) -> int:
    var table_px: int = int(CELL_PX_BY_SIZE.get(board_size, 50))
    var room: float = get_viewport_rect().size.x - 32.0 - 12.0 - 3.0 * float(board_size - 1)
    return mini(table_px, int(floor(room / float(board_size))))


func _fit_board() -> void:
    if level.is_empty() or cells.is_empty():
        return
    var px: int = _cell_px(int(level["size"]))
    for item in cells:
        (item as Button).custom_minimum_size = Vector2(px, px)
    # The headline steps down a size on narrow phones so it stays on one line with the chip.
    title_label.add_theme_font_size_override("font_size", 24 if get_viewport_rect().size.x >= 400.0 else 21)


## One board square: radius 7, optional brass halo (selected) and a thicker bottom lip (open squares).
func _tile(fill: Color, border: Color, width: int, glow: Color, lip: bool) -> StyleBoxFlat:
    var box := _box(fill, border, width, 7)
    if lip:
        box.border_width_bottom = width + 1
        if width == 1:
            box.border_color = OPEN_LIP
    if glow.a > 0.0:
        box.shadow_color = Color(glow, 0.85)
        box.shadow_size = 5
        box.shadow_offset = Vector2.ZERO
    return box


func _select(index: int) -> void:
    if not Rules.open_cell(level, index):
        return
    selected = index
    motion.press(cells[index])
    _refresh()


## Runs whose cells are all filled and sum correctly (no repeats, exact target).
func _completed_runs(entries: Array) -> Array:
    var done: Array = []
    for run_index in range(level["runs"].size()):
        var run: Dictionary = level["runs"][run_index]
        var filled: bool = true
        for index in run["cells"]:
            if int(entries[int(index)]) == 0:
                filled = false
                break
        if filled and Rules.run_possible(run, entries):
            done.append(run_index)
    return done


## For the solve sweep: one group per clue tile in reading order, holding the clue tile and
## the open squares of its runs. A square shared by two runs joins the first group only.
func _solve_groups() -> Array:
    var by_clue: Dictionary = {}
    for run in level["runs"]:
        var clue: int = int(run["clue"])
        if not by_clue.has(clue):
            by_clue[clue] = [clue]
        for index in run["cells"]:
            if not by_clue[clue].has(int(index)):
                by_clue[clue].append(int(index))
    var seen: Dictionary = {}
    var clues: Array = by_clue.keys()
    clues.sort()
    var groups: Array = []
    for clue in clues:
        var group: Array = []
        for index in by_clue[clue]:
            if not seen.has(index):
                seen[index] = true
                group.append(cells[int(index)])
        groups.append(group)
    return groups


func _cells_of(indices: Array) -> Array:
    var group: Array = []
    for index in indices:
        group.append(cells[int(index)])
    return group


## Cells sharing the selected cell's across and down runs.
func _peer_indices() -> Dictionary:
    var peers: Dictionary = {}
    if selected < 0:
        return peers
    var crossing: Dictionary = Rules.intersecting(level, selected)
    for direction in ["across", "down"]:
        var run: Dictionary = crossing[direction]
        for index in run.get("cells", []):
            peers[int(index)] = true
    return peers


func _enter(digit: int) -> void:
    if selected < 0 or not Rules.open_cell(level, selected):
        return
    _set_entry(selected, digit)


## The one move path for typed digits, the keypad and Hint reveals (undoable).
func _set_entry(index: int, digit: int) -> void:
    if not Rules.open_cell(level, index) or int(state["entries"][index]) == digit:
        return
    var runs_before: Array = _completed_runs(state["entries"])
    var was_solved: bool = Rules.complete(level, state["entries"])
    UndoStack.push(history, state["entries"])
    Progress.place(state, index, digit)
    if _in_daily():
        state["unlocked"] = journey_state["unlocked"]   # a daily board never unlocks journey boards
    if not was_solved and Rules.complete(level, state["entries"]):
        _on_solved()
    _save()
    _refresh()
    _react_to_entry(index, runs_before, was_solved)


## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges and, at a chapter's end, the chapter note. Neither changes the
## other or the journey's unlocked boards.
func _on_solved() -> void:
    solve_note = ""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        solve_note = Milestones.record(str(int(state["level"])), Factory.COUNT)
        var chapter_note: String = Chapters.completion_note(int(state["level"]) + 1, Factory.COUNT)
        if chapter_note != "":
            solve_note = chapter_note if solve_note == "" else solve_note + " " + chapter_note


## Visual reaction only; the state above is already final.
func _react_to_entry(index: int, runs_before: Array, was_solved: bool) -> void:
    var entry_cell: Button = cells[index]
    motion.pop(entry_cell)
    var crossing: Dictionary = Rules.intersecting(level, index)
    if not Rules.run_possible(crossing["across"], state["entries"]) \
            or not Rules.run_possible(crossing["down"], state["entries"]):
        motion.shake(entry_cell)
    var solved_now: bool = Rules.complete(level, state["entries"]) and not was_solved
    if solved_now:
        SolveGlow.play(self, _solve_groups(), ACCENT, compass_mark, motion.reduced_motion)
        motion.celebrate(self, board_frame.get_global_rect().get_center(), [ACCENT, SUCCESS, SURFACE])
        return
    for run_index in _completed_runs(state["entries"]):
        if not runs_before.has(run_index):
            motion.sweep(_cells_of(level["runs"][run_index]["cells"]), ACCENT)


## Hint: the first press points at a wrong digit or at the square and run to look at;
## the second press (same board) fills in one square through _set_entry, so Undo works.
func _hint() -> void:
    var index: int = int(state["level"])
    var solution: Array = Hints.solution_grid(level, Factory.reference_answer(index))
    var hint: Dictionary = Hints.hint_for_board(level, state["entries"], solution)
    var action: String = HintLog.step(_level_key(), str(state["entries"]), hint)
    if action != "none":
        last_why = str(hint.get("text", ""))
    if action == "reveal":
        var cell_index: int = int(hint["cells"][0])
        selected = cell_index
        _set_entry(cell_index, int(hint["value"]))
        if not Rules.complete(level, state["entries"]):
            feedback.text = str(hint["reveal_text"])
            feedback.add_theme_color_override("font_color", INK)
            feedback.add_theme_color_override("font_focus_color", INK)
            feedback.add_theme_color_override("font_hover_pressed_color", INK)
        cells[cell_index].grab_focus()
        return
    if action == "mistake":
        selected = int(hint["cells"][0])
        _refresh()
        motion.pulse(cells[selected], 0.08)
        cells[selected].grab_focus()
        Feedback.play("tap", self)
    elif action == "nudge":
        for i in hint["area"]:
            motion.pulse(cells[int(i)], 0.08)
        Feedback.play("tap", self)
    feedback.text = str(hint["text"])
    feedback.add_theme_color_override("font_color", INK)
    feedback.add_theme_color_override("font_focus_color", INK)
    feedback.add_theme_color_override("font_hover_pressed_color", INK)


func _undo() -> void:
    var before: Array = state["entries"].duplicate()
    var previous: Array = UndoStack.pop(history)
    if previous.is_empty():
        return
    state["entries"] = previous
    HintLog.reset_pending()
    _save()
    var changed: int = _first_changed_open(before, previous)
    if changed >= 0:
        selected = changed
        _refresh()
        motion.pop(cells[selected])
    else:
        _refresh()


## Restart is undoable: the cleared digits go onto the undo history first.
func _restart() -> void:
    HintLog.reset_pending()
    if not _has_digits():
        motion.stagger_in(cells)
        return
    UndoStack.push(history, state["entries"])
    state["entries"] = Rules.empty_entries(level)
    _save()
    _refresh()
    motion.stagger_in(cells)
    feedback.text = tr("Board cleared. Undo brings your digits back.")
    feedback.add_theme_color_override("font_color", _muted())
    feedback.add_theme_color_override("font_focus_color", _muted())
    feedback.add_theme_color_override("font_hover_pressed_color", _muted())


func _has_digits() -> bool:
    for index in range(state["entries"].size()):
        if Rules.open_cell(level, index) and int(state["entries"][index]) != 0:
            return true
    return false


func _first_changed_open(before: Array, after: Array) -> int:
    for index in range(after.size()):
        if Rules.open_cell(level, index) and int(before[index]) != int(after[index]):
            return index
    return -1


func _previous() -> void:
    if _in_daily() or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level(-1)


func _next() -> void:
    if _in_daily() or not Progress.can_advance(state):
        return
    Progress.set_level(state, int(state["level"]) + 1)
    _save()
    _load_level(1)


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
    daily_index = Daily.index_for(Daily.today(), Factory.COUNT)
    state = state.duplicate(true)
    Progress.set_level(state, daily_index)
    _resume_saved_daily()
    _load_level(0)
    DailyBoard.save(Daily.today(), true, state)


## Uses today's saved entries when they are for this same board and pass the game's own
## save check. Otherwise the board stays fresh. The journey's unlocked count is kept.
func _resume_saved_daily() -> void:
    var saved: Dictionary = DailyBoard.state_for(Daily.today())
    if saved.is_empty() or int(saved.get("level", -1)) != daily_index:
        return
    var candidate: Dictionary = {
        "version": Progress.VERSION,
        "level": daily_index,
        "unlocked": int(state["unlocked"]),
        "entries": saved.get("entries", null)
    }
    var checked: Dictionary = Progress.validated(candidate)
    if int(checked["level"]) == daily_index:
        state["entries"] = checked["entries"]


func _leave_daily() -> void:
    DailyBoard.save(Daily.today(), false, state)
    state = journey_state
    journey_state = {}
    daily_index = -1
    _load_level(0)


func _format_candidates(options: Array) -> String:
    if options.is_empty():
        return tr("none")
    var parts: PackedStringArray = []
    for value in options:
        parts.append(str(value))
    return ", ".join(parts)


## Conflicting runs, as two lookups: open cells in them, and clue sums ("<clue index>:<A|D>").
func _conflict_maps() -> Array:
    var cell_hits: Dictionary = {}
    var sum_hits: Dictionary = {}
    for run_index in Rules.conflicts(level, state["entries"]):
        var run: Dictionary = level["runs"][run_index]
        sum_hits["%d:%s" % [int(run["clue"]), str(run["direction"])]] = true
        for index in run["cells"]:
            cell_hits[int(index)] = true
    return [cell_hits, sum_hits]


func _refresh() -> void:
    if _in_daily():
        heading.text = tr("TODAY'S BOARD  •  %s") % level["name"]
    else:
        heading.text = tr("BOARD %d OF %d  •  %s") % [
            int(state["level"]) + 1, Factory.COUNT, level["name"]]
    progress_chip.visible = not _in_daily()
    chip_label.text = "%d / %d" % [int(state["level"]) + 1, Factory.COUNT]
    chapter_label.visible = not _in_daily()
    chapter_label.text = "" if _in_daily() else Chapters.line(int(state["level"]) + 1, Factory.COUNT)
    _refresh_badges()
    _refresh_daily()
    var peers: Dictionary = _peer_indices()
    var hits: Array = _conflict_maps()
    var cell_conflicts: Dictionary = hits[0]
    var sum_conflicts: Dictionary = hits[1]
    var board_size: int = int(level["size"])
    var filled: int = 0
    var total: int = 0
    for index in range(cells.size()):
        var item: Button = cells[index]
        var editable: bool = Rules.open_cell(level, index)
        _cell_style(item, editable, index == selected, peers.has(index), cell_conflicts.has(index))
        item.disabled = not editable
        if editable:
            total += 1
            var number: int = int(state["entries"][index])
            if number > 0:
                filled += 1
            item.text = str(number) if number > 0 else ""
            item.add_theme_font_size_override("font_size", 24)
            var digit_text: String = (tr("digit %d") % number) if number > 0 else tr("empty")
            item.accessibility_name = tr("Row %d, column %d, %s") % [
                int(index / board_size) + 1, index % board_size + 1, digit_text] \
                + (tr(", in a conflicting run") if cell_conflicts.has(index) else "")
            item.accessibility_description = tr("Select this cell; the two crossing clues appear beneath the grid.")
        else:
            var sums: Dictionary = _clue_description(index)
            var across_hit: bool = sum_conflicts.has("%d:A" % index)
            var down_hit: bool = sum_conflicts.has("%d:D" % index)
            var mark: PackedStringArray = []
            if sums["D"] > 0:
                mark.append("↓%d%s" % [sums["D"], "!" if down_hit else ""])
            if sums["A"] > 0:
                mark.append("→%d%s" % [sums["A"], "!" if across_hit else ""])
            item.text = "\n".join(mark)
            item.add_theme_font_size_override("font_size", 16)
            item.accessibility_name = tr("Clue row %d, col %d: down %d, across %d") % [
                int(index / board_size) + 1, index % board_size + 1, sums["D"], sums["A"]] \
                + (tr(", conflict") if (across_hit or down_hit) else "")

    progress_label.text = tr("%d of %d digits placed") % [filled, total]
    undo_button.disabled = history.is_empty()
    prev_button.disabled = _in_daily() or int(state["level"]) == 0
    next_button.disabled = _in_daily() or not Progress.can_advance(state)

    if selected >= 0:
        var info: Dictionary = Rules.candidates(level, state["entries"], selected)
        var crossing: Dictionary = Rules.intersecting(level, selected)
        inspector_title.text = tr("Compass  •  row %d, column %d") % [
            int(selected / board_size) + 1, selected % board_size + 1]
        inspector_across.text = tr("→ Across %d: possible %s") % [
            crossing["across"]["target"], _format_candidates(info["across"])]
        inspector_down.text = tr("↓ Down %d: possible %s") % [
            crossing["down"]["target"], _format_candidates(info["down"])]
        inspector_both.text = tr("Both sums allow: %s") % _format_candidates(info["both"])

    var solved: bool = Rules.complete(level, state["entries"])
    hint_button.disabled = solved
    # A finished board has nothing left to inspect; the success line and Next take its place.
    inspector_card.visible = not solved
    if solved:
        feedback.text = tr("All crossing sums agree. The puzzle is solved.")
        feedback.text += " " + HintLog.solved_note(_level_key())
        if solve_note != "":
            feedback.text += " " + solve_note
        feedback.add_theme_color_override("font_color", _success_ink())
        feedback.add_theme_color_override("font_focus_color", _success_ink())
        feedback.add_theme_color_override("font_hover_pressed_color", _success_ink())
    else:
        feedback.text = Rules.status(level, state["entries"])
        var status_ink: Color = _error_ink() if not cell_conflicts.is_empty() else _muted()
        feedback.add_theme_color_override("font_color", status_ink)
        feedback.add_theme_color_override("font_focus_color", status_ink)
        feedback.add_theme_color_override("font_hover_pressed_color", status_ink)
    for muted in [chapter_label, badge_label, daily_label, inspector_across, inspector_down]:
        muted.add_theme_color_override("font_color", _muted())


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
        push_warning("Kakuro Compass progress could not be saved.")
    if _in_daily():
        # Today's board is kept apart from the journey save, so it survives an app restart.
        DailyBoard.save(Daily.today(), true, state)


func _share() -> void:
    var message: String = tr("Kakuro Compass: solve the crossing sums on board %d.") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    feedback.text = tr("Challenge text prepared. Clipboard access depends on browser permissions.")


func _unhandled_key_input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    if event.keycode >= KEY_1 and event.keycode <= KEY_9:
        _enter(int(event.keycode - KEY_0))
        get_viewport().set_input_as_handled()
    elif event.keycode in [KEY_BACKSPACE, KEY_DELETE]:
        _enter(0)
        get_viewport().set_input_as_handled()


## Board content on screen that is not UI text: the current board name.
func localization_exempt() -> Array:
    var board_name: String = str(level.get("name", ""))
    return [] if board_name == "" else [board_name]


## Store/QA captures only (tools/qa_shot.gd): one fixed state per mode.
func qa_mode(mode: String) -> void:
    match mode:
        "mid":
            _qa_fill(5)
        "solved":
            _qa_fill(-1)
        "menu":
            _qa_scroll_to(reduce_toggle)
        "hint":
            _qa_fill(5)
            _hint()
        "help":
            _qa_fill(5)
            _hint()
            help_button.pressed.emit()


## Fills the first `count` open squares with the reference answer (all when negative),
## then selects the next empty square so its two runs are shown.
func _qa_fill(count: int) -> void:
    var answer: Array = Hints.solution_grid(level, Factory.reference_answer(int(state["level"])))
    var filled := 0
    for index in range(cells.size()):
        if not Rules.open_cell(level, index):
            continue
        if count >= 0 and filled >= count:
            break
        _set_entry(index, int(answer[index]))
        filled += 1
    for index in range(cells.size()):
        if Rules.open_cell(level, index) and int(state["entries"][index]) == 0:
            selected = index
            break
    _refresh()


## Scrolls the page so `control` sits near the top of the visible area.
func _qa_scroll_to(control: Control) -> void:
    for node in find_children("*", "ScrollContainer", true, false):
        var scroller := node as ScrollContainer
        var offset: float = control.get_global_rect().position.y - scroller.get_global_rect().position.y
        scroller.scroll_vertical = int(offset + scroller.scroll_vertical - 90.0)
