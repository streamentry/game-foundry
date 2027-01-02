extends Control
## Hidato Walk: standalone Godot 4.7.2 player scene; no account or timer.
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
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
## Rises with every store build; the store's review request is made at most once per release.
const RELEASE := 11
## A finished board has to rest this long, untouched, before the review request.
const REVIEW_REST_SECONDS := 2.5
const SETTINGS_PATH: String = "user://settings.json"
# Tokens from DESIGN.md (palette matched to the violet and gold icon).
const PAPER = Color("#FBF6E6")
const SURFACE = Color("#FFFDF6")
const SURFACE_ALT = Color("#E9DDF5")
const INK = Color("#2B0A52")
const INK_MUTED = Color("#5E4C7A")
const ACCENT = Color("#4B1487")
const ACCENT_INK = Color("#FFF8E1")
const TRAIL = Color("#FECB38")
const BOARD = Color("#3E026D")
const TILE = Color("#4B1487")
const TILE_SELECTED = Color("#5C2AA3")
const GIVEN = Color("#2B0A52")
const NUMERAL = Color("#FDF9D9")
const NUMERAL_MUTED = Color("#C9B8E6")
const GAP = 3
## Page margin on each side, board plate padding on each side, and the smallest square that
## still meets the 44 px touch target. Squares shrink to fit narrow phones; wider screens keep them.
const PAGE_MARGIN = 17
const PLATE_PAD = 10
const CELL_MIN = 44
const SUCCESS = Color("#1E6B45")
const ERROR = Color("#A3263A")
const DISABLED_BG = Color("#E2DAEA")
const BORDER = Color("#B9A8D0")

var state: Dictionary = {}
var level: Dictionary = {}
var selected: int = -1
var history: Array = []
var cells: Array = []
var grid: GridContainer
var trail_layer: Control
var pad: GridContainer
## Keypad buttons; index k is the button for number k+1.
var pad_buttons: Array = []
var intro: Label
var footnote: Label
var cell_px: int = 71
var heading: Label
var chapter_label: Label
var progress_label: Label
var feedback: Label
## True after a journey save fails; the player is told their board is still here.
var save_failed: bool = false
## True until the player's first move after loading a save restored from the backup copy.
var show_recovered: bool = false
var undo_button: Button
var prev_button: Button
var next_button: Button
var hint_button: Button
var reduce_toggle: CheckButton
var reduced_motion: bool = false
var motion := Motion.new()
## The saved journey while today's board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note: String = ""
var daily_button: Button
var daily_label: Label
var review := ReviewBridge.new()
var _review_rest := Timer.new()
## Boards (by level key) that were started from empty and are not finished yet.
var _from_empty: Dictionary = {}

func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    show_recovered = Progress.recovered_from_backup
    reduced_motion = _load_settings()
    motion.reduced_motion = reduced_motion
    var link: int = _linked_level()
    if link >= 0:
        Progress.set_level(state, link)
    _build_ui()
    _load_level()
    get_viewport().size_changed.connect(_fit_board)
    # A player who closed the app while today's board was open comes back to it.
    if DailyBoard.was_open(Daily.today()):
        _enter_daily()
    review.load_state()
    _review_rest.one_shot = true
    _review_rest.wait_time = REVIEW_REST_SECONDS
    _review_rest.timeout.connect(_ask_for_review)
    add_child(_review_rest)

func _linked_level() -> int:
    if not OS.has_feature("web"):
        return -1
    var value: Variant = JavaScriptBridge.eval("window.location.search", true)
    if typeof(value) != TYPE_STRING:
        return -1
    for part in str(value).trim_prefix("?").split("&"):
        var pair: PackedStringArray = part.split("=")
        if pair.size() == 2 and pair[0] == "level" and pair[1].is_valid_int():
            var result: int = int(pair[1]) - 1
            if result >= 0 and result < Factory.COUNT:
                return result
    return -1

func _load_settings() -> bool:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return false
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        return false
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return false
    var value: Variant = parser.data.get("reduced_motion", false)
    return typeof(value) == TYPE_BOOL and value

func _save_settings() -> void:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Hidato Walk could not save settings locally.")
        return
    file.store_string(JSON.stringify({"reduced_motion": reduced_motion}))
    file.close()

func _set_reduced_motion(on: bool) -> void:
    reduced_motion = on
    motion.reduced_motion = on
    if reduce_toggle != null:
        reduce_toggle.set_pressed_no_signal(on)
    _save_settings()

func _label(value: String, size_px: int, color: Color = INK, centered: bool = false) -> Label:
    var item := Label.new()
    item.text = value
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_color_override("font_color", color)
    item.add_theme_font_size_override("font_size", size_px)
    if centered:
        item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    return item

func _box(background: Color, border: Color, border_width: int, radius: int, shadow: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = background
    box.border_color = border
    box.set_border_width_all(border_width)
    box.set_corner_radius_all(radius)
    box.shadow_size = shadow
    box.shadow_color = Color(INK, 0.18)
    box.shadow_offset = Vector2(0, 1)
    return box

func _style_button(item: Button, background: Color, foreground: Color, border_width: int = 1,
        disabled_bg: Color = Color(0, 0, 0, 0), disabled_fg: Color = Color(0, 0, 0, 0),
        edge: Color = Color(0, 0, 0, 0)) -> void:
    var border: Color = edge if edge.a > 0.0 else (BORDER if border_width <= 1 else INK)
    var off_bg: Color = disabled_bg if disabled_bg.a > 0.0 else background
    var off_fg: Color = disabled_fg if disabled_fg.a > 0.0 else foreground
    item.add_theme_stylebox_override("normal", _box(background, border, border_width, 12, 2))
    item.add_theme_stylebox_override("hover", _box(background.lightened(0.05), border, border_width, 12, 3))
    item.add_theme_stylebox_override("pressed", _box(background.darkened(0.08), border, border_width, 12, 0))
    item.add_theme_stylebox_override("disabled", _box(off_bg, border, border_width, 12, 0))
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color(0, 0, 0, 0)
    focus.border_color = ACCENT
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    item.add_theme_stylebox_override("focus", focus)
    item.add_theme_color_override("font_color", foreground)
    item.add_theme_color_override("font_hover_pressed_color", foreground)
    item.add_theme_color_override("font_hover_color", foreground)
    item.add_theme_color_override("font_pressed_color", foreground)
    item.add_theme_color_override("font_focus_color", foreground)
    item.add_theme_color_override("font_disabled_color", off_fg)

## Control hierarchy: the number pad is the one filled group (keys still to place); Undo is the
## one tonal button; Erase, Hint and Restart are outlines of the same size; navigation is quiet text.
const STYLE_PRIMARY := "primary"
const STYLE_TONAL := "tonal"
const STYLE_SECONDARY := "secondary"
const STYLE_NAV := "nav"

func _button(text_value: String, callback: Callable, style: String = STYLE_SECONDARY) -> Button:
    var button := Button.new()
    button.text = text_value
    button.accessibility_name = tr(text_value)
    button.custom_minimum_size = Vector2(0, 54)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 17)
    if style == STYLE_PRIMARY:
        _style_button(button, ACCENT, ACCENT_INK, 1, DISABLED_BG, INK_MUTED)
    elif style == STYLE_TONAL:
        _style_button(button, SURFACE_ALT, INK, 2, DISABLED_BG, INK_MUTED, INK)
    elif style == STYLE_NAV:
        _style_button(button, Color(0, 0, 0, 0), INK_MUTED, 0, Color(0, 0, 0, 0), INK_MUTED)
    else:
        # Outline: the paper page shows through (a paper fill), 2 px ink border, ink label.
        _style_button(button, PAPER, INK, 2, DISABLED_BG, INK_MUTED)
    # A disabled key or action keeps its place as a quiet outline: no fill, so it reads as
    # unavailable by weight. Navigation has no outline to lose, so it keeps its text style.
    if style != STYLE_NAV:
        _quiet_disabled(button)
    button.pressed.connect(callback)
    return button

## Disabled look for keys and actions: transparent, 1 px muted-ink outline, muted-ink label.
func _quiet_disabled(button: Button) -> void:
    var quiet := _box(Color(0, 0, 0, 0), INK_MUTED, 1, 12, 0)
    button.add_theme_stylebox_override("disabled", quiet)
    button.add_theme_color_override("font_disabled_color", INK_MUTED)

## Utility buttons share one width so the four read as one row (four fit a 343 px column at 78 px).
func _utility(item: Button) -> Button:
    item.custom_minimum_size.x = 78.0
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
    scroll.add_child(margin)
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for token in [["margin_left", PAGE_MARGIN], ["margin_right", PAGE_MARGIN], ["margin_top", 21], ["margin_bottom", 22]]:
        margin.add_theme_constant_override(token[0], token[1])
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)
    column.add_child(_label("HIDATO WALK / NUMBER TRAILS", 16, ACCENT))
    column.add_child(_label("Every step touches the next.", 27))
    intro = _label("", 16)
    column.add_child(intro)
    heading = _label("", 16)
    column.add_child(heading)
    # One muted meta line: chapter, then the badge and next-goal text.
    chapter_label = _label("", 16, INK_MUTED)
    column.add_child(chapter_label)
    var centered := CenterContainer.new()
    centered.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(centered)
    # The board is an object: a violet plate, with the tiles and trail stones on it.
    var plate := PanelContainer.new()
    plate.add_theme_stylebox_override("panel", _box(BOARD, BOARD, 0, 18, 4))
    centered.add_child(plate)
    var plate_pad := MarginContainer.new()
    for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
        plate_pad.add_theme_constant_override(side, PLATE_PAD)
    plate.add_child(plate_pad)
    grid = GridContainer.new()
    grid.add_theme_constant_override("h_separation", GAP)
    grid.add_theme_constant_override("v_separation", GAP)
    plate_pad.add_child(grid)
    trail_layer = Control.new()
    trail_layer.name = "TrailLayer"
    trail_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    trail_layer.focus_mode = Control.FOCUS_NONE
    trail_layer.draw.connect(_draw_trail)
    plate_pad.add_child(trail_layer)
    # Cells move when the grid lays out (new board, resize); redraw the stones then too.
    grid.sort_children.connect(trail_layer.queue_redraw)
    progress_label = _label("", 16)
    column.add_child(progress_label)
    feedback = _label("", 16)
    column.add_child(feedback)
    pad = GridContainer.new()
    pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    pad.add_theme_constant_override("h_separation", 5)
    pad.add_theme_constant_override("v_separation", 5)
    column.add_child(pad)
    # One utility row under the pad, in order Undo, Erase, Hint, Restart (Restart always last).
    # A flow row: at Larger text an item wraps instead of pushing the column off a 375 x 667 screen.
    # Undo is the one tonal button; the others are outlines of the same size.
    var actions := HFlowContainer.new()
    actions.add_theme_constant_override("h_separation", 8)
    actions.add_theme_constant_override("v_separation", 8)
    undo_button = _utility(_button("Undo", _undo, STYLE_TONAL))
    actions.add_child(undo_button)
    actions.add_child(_utility(_button("Erase", _enter.bind(0))))
    hint_button = _utility(_button("Hint", _hint))
    hint_button.accessibility_description = tr("First press shows where to look. Press again to fill in one number.")
    actions.add_child(hint_button)
    actions.add_child(_utility(_button("Restart", _restart)))
    column.add_child(actions)
    # Navigation: one quiet text row (Previous, Next puzzle, Today's board), wrapping at Larger text.
    var navigation := HFlowContainer.new()
    navigation.add_theme_constant_override("h_separation", 8)
    navigation.add_theme_constant_override("v_separation", 4)
    column.add_child(navigation)
    prev_button = _button("Previous", _previous, STYLE_NAV)
    next_button = _button("Next puzzle", _next, STYLE_NAV)
    daily_button = _button("Today's board", _toggle_daily, STYLE_NAV)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    navigation.add_child(prev_button)
    navigation.add_child(next_button)
    navigation.add_child(daily_button)
    daily_label = _label("", 16, INK_MUTED)
    column.add_child(daily_label)
    reduce_toggle = CheckButton.new()
    reduce_toggle.text = "Reduce motion"
    reduce_toggle.accessibility_name = tr("Reduce motion")
    reduce_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_toggle.add_theme_font_size_override("font_size", 16)
    reduce_toggle.add_theme_color_override("font_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_color", INK)
    reduce_toggle.add_theme_color_override("font_pressed_color", INK)
    reduce_toggle.add_theme_color_override("font_focus_color", INK)
    reduce_toggle.set_pressed_no_signal(reduced_motion)
    reduce_toggle.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_toggle)
    column.add_child(_button("Copy this challenge", _share, STYLE_NAV))
    footnote = _label("", 16)
    column.add_child(footnote)

## Default square size: 4 and 5 columns use 71 px, 6 columns 60 px.
func _default_cell_px(side: int) -> int:
    return 71 if side <= 5 else 60

## Square size for a board with `side` columns at the current viewport width. The default size is kept
## wherever the plate fits the page; otherwise the squares shrink so the plate stays inside the margins,
## never below CELL_MIN.
func _cell_px(side: int) -> int:
    var default_px: int = _default_cell_px(side)
    var width: float = get_viewport().get_visible_rect().size.x if is_inside_tree() else 414.0
    var column: float = width - 2.0 * PAGE_MARGIN - 2.0 * PLATE_PAD
    var gaps: float = float(maxi(side - 1, 0) * GAP)
    if float(side * default_px) + gaps <= column:
        return default_px
    var fit: int = int(floor((column - gaps) / float(side)))
    return clampi(fit, CELL_MIN, default_px)

## Re-applies square sizes after a viewport size change (rotation, split view).
func _fit_board() -> void:
    if grid == null or grid.columns <= 0:
        return
    cell_px = _cell_px(grid.columns)
    for cell in cells:
        (cell as Button).custom_minimum_size = Vector2(cell_px, cell_px)
    trail_layer.custom_minimum_size = grid.get_combined_minimum_size()
    trail_layer.queue_redraw()

func _clue(label: String) -> Label:
    var item := _label(label, 18, INK, true)
    item.custom_minimum_size = Vector2(71, 71)
    return item

func _add_cell(index: int) -> void:
    var cell := Button.new()
    cell.custom_minimum_size = Vector2(cell_px, cell_px)
    cell.focus_mode = Control.FOCUS_ALL
    cell.pressed.connect(_select.bind(index))
    cell.draw.connect(_draw_blank.bind(cell))
    # The numeral is a child label, so it sits on top of the tile and its faint blank dots.
    var numeral := Label.new()
    numeral.name = "Numeral"
    numeral.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    numeral.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    numeral.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    numeral.mouse_filter = Control.MOUSE_FILTER_IGNORE
    numeral.add_theme_font_size_override("font_size", 23)
    numeral.add_theme_color_override("font_outline_color", BOARD)
    numeral.add_theme_constant_override("outline_size", 4)
    cell.add_child(numeral)
    grid.add_child(cell)
    cells.append(cell)
    if selected < 0 and int(Rules.blank(level)[index]) == 0:
        selected = index

func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    selected = -1
    solve_note = ""
    history.clear()
    for child in grid.get_children():
        grid.remove_child(child)
        child.queue_free()
    cells.clear()
    var side: int = Rules.side(level)
    var total: int = side * side
    cell_px = _cell_px(side)
    grid.columns = side
    pad.columns = side
    for child in pad.get_children():
        pad.remove_child(child)
        child.queue_free()
    pad_buttons.clear()
    for digit in range(1, total + 1):
        var key: Button = _button(str(digit), _enter.bind(digit), STYLE_PRIMARY)
        # Compact keys: 44 px tall with 5 px gaps, so the pad and the utility row fit a 375 x 667 screen.
        key.custom_minimum_size.y = 44
        pad.add_child(key)
        pad_buttons.append(key)
    intro.text = tr("Fill 1 through %d. Each neighboring pair of numbers must touch—including diagonally. Tap a cell, then a number.") % total
    footnote.text = tr("A diagonal corner counts as touching. Every number from 1 through %d belongs exactly once. No timer or forced assistance.") % total
    for index in range(total):
        _add_cell(index)

    _refresh()
    motion.stagger_in(cells)

func _select(index: int) -> void:
    if int(Rules.blank(level)[index]) != 0:
        return
    selected = index
    motion.press(cells[index])
    _refresh()

func _enter(digit: int) -> void:
    if selected < 0 or int(state["entries"][selected]) == digit:
        return
    _set_entry(selected, digit)

## Every number change (tap or hint) goes through here so Undo and saving stay correct.
func _set_entry(index: int, digit: int) -> void:
    var was_solved: bool = Rules.complete(level, state["entries"])
    history.append(state["entries"].duplicate())
    if history.size() > 50:
        history.pop_front()
    if not Progress.update(state, index, digit):
        history.pop_back()
        return
    show_recovered = false
    if _in_daily():
        state["unlocked"] = journey_state["unlocked"]   # a daily board never unlocks journey boards
    # A number onto an empty board starts a new round.
    if history.back() == Rules.blank(level):
        _from_empty[_level_key()] = true
    var new_finish: bool = false
    if not was_solved and Rules.complete(level, state["entries"]):
        var first_solve: bool = _on_solved()
        # A replay from empty counts again; undo and redo of the last number do not.
        new_finish = _from_empty.erase(_level_key()) or first_solve
    _save()
    if new_finish and not save_failed:
        _round_finished()
    var cell: Button = cells[index]
    motion.pop(cell)
    if Rules.complete(level, state["entries"]):
        motion.sweep(_trail_order(), TRAIL)
        motion.celebrate(self, grid.get_global_rect().get_center(), [ACCENT, SUCCESS, TRAIL])
    elif digit > 0 and Rules.conflicting(level, state["entries"]):
        motion.shake(cell)
    _refresh()

func _hint() -> void:
    var index: int = int(state["level"])
    var hint: Dictionary = Hints.next_hint(level, state["entries"], Factory.reference_solution(index))
    var action: String = HintLog.step(_level_key(), str(state["entries"]), hint)
    if action == "reveal":
        var cell_index: int = int(hint["cells"][0])
        _set_entry(cell_index, int(hint["value"]))
        if not Rules.complete(level, state["entries"]):
            feedback.text = str(hint["reveal_text"])
            feedback.add_theme_color_override("font_color", ACCENT)
            feedback.add_theme_color_override("font_focus_color", ACCENT)
            feedback.add_theme_color_override("font_hover_pressed_color", ACCENT)
        (cells[cell_index] as Button).grab_focus()
        return
    feedback.text = str(hint["text"])
    feedback.add_theme_color_override("font_color", ACCENT)
    feedback.add_theme_color_override("font_focus_color", ACCENT)
    feedback.add_theme_color_override("font_hover_pressed_color", ACCENT)
    Feedback.play("tap", self)
    for i in hint["area"]:
        motion.pulse(cells[int(i)], 0.08)
    if action == "mistake":
        (cells[int(hint["cells"][0])] as Button).grab_focus()

## Cells in path order (the cell holding 1, then 2, ... 16) for the solve sweep.
func _trail_order() -> Array:
    var ordered: Array = []
    var total: int = Rules.cell_count(level)
    for n in range(1, total + 1):
        for id in range(total):
            if int(state["entries"][id]) == n:
                ordered.append(cells[id])
    return ordered

func _undo() -> void:
    if history.is_empty():
        return
    state["entries"] = history.pop_back()
    _save()
    _refresh()

func _restart() -> void:
    history.clear()
    state["entries"] = Rules.blank(level)
    _save()
    _refresh()
    motion.stagger_in(cells)

func _next() -> void:
    if _in_daily() or not Progress.can_advance(state):
        return
    Progress.set_level(state, int(state["level"]) + 1)
    _save()
    _load_level()
    motion.slide_swap(grid, 1)

func _previous() -> void:
    if _in_daily() or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(grid, -1)

func _cage_at(id: int) -> Dictionary:
    for cage in level.get("cages", []):
        if cage["cells"].has(id):
            return cage
    return {}

func _refresh() -> void:
    if _in_daily():
        heading.text = tr("TODAY'S BOARD  •  %s") % str(level["name"])
    else:
        heading.text = tr("PUZZLE %d OF %d  •  %s") % [
            int(state["level"]) + 1, Factory.COUNT, str(level["name"])]
    _refresh_daily()
    _refresh_chapter()
    # The how-to footnote explains the rules once, on the first journey board only.
    footnote.visible = not _in_daily() and int(state["level"]) == 0
    var solved: bool = Rules.complete(level, state["entries"])
    var side: int = Rules.side(level)
    var total: int = side * side
    var filled: int = 0
    for id in range(total):
        var cell: Button = cells[id]
        var digit: int = int(state["entries"][id])
        var fixed: bool = int(Rules.blank(level)[id]) != 0
        if digit > 0:
            filled += 1
        cell.disabled = fixed
        # Givens: dark tile with a heavy cream frame. Selected: gold frame. Entered: plain tile.
        var fill: Color = GIVEN if fixed else TILE
        var frame: Color = NUMERAL if fixed else TILE
        var frame_width: int = 3 if fixed else 0
        if id == selected:
            fill = TILE_SELECTED
            frame = TRAIL
            frame_width = 3
        var numeral: Label = cell.get_node("Numeral")
        numeral.text = str(digit) if digit > 0 else ""
        cell.set_meta(&"blank", digit == 0)
        numeral.add_theme_color_override("font_color", NUMERAL if digit > 0 else NUMERAL_MUTED)
        numeral.add_theme_color_override("font_focus_color", NUMERAL if digit > 0 else NUMERAL_MUTED)
        numeral.add_theme_color_override("font_hover_pressed_color", NUMERAL if digit > 0 else NUMERAL_MUTED)
        cell.accessibility_name = tr("Row %d, column %d, %s%s") % [
            int(id / side) + 1, id % side + 1,
            str(digit) if digit > 0 else tr("empty"),
            tr(", given") if fixed else ""]
        _style_cell(cell, fill, frame, frame_width)
    for cell in cells:
        (cell as Button).queue_redraw()
    progress_label.text = tr("%d of %d squares filled") % [filled, total]
    var message: String = Rules.status(level, state["entries"])
    if solved and HintLog.used(_level_key()) > 0:
        message += " " + HintLog.solved_note(_level_key())
    if solved and solve_note != "":
        message += " " + solve_note
    if save_failed:
        message += "\n" + tr("Progress could not be saved on this device. Your board is still here.")
    if show_recovered:
        message += "\n" + tr("Your last saved progress was restored.")
    feedback.text = message
    var message_color: Color = INK
    if solved:
        message_color = SUCCESS
    elif Rules.conflicting(level, state["entries"]):
        message_color = ERROR
    feedback.add_theme_color_override("font_color", message_color)
    feedback.add_theme_color_override("font_focus_color", message_color)
    feedback.add_theme_color_override("font_hover_pressed_color", message_color)
    undo_button.disabled = history.is_empty()
    hint_button.disabled = solved
    prev_button.disabled = _in_daily() or int(state["level"]) == 0
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    trail_layer.custom_minimum_size = grid.get_combined_minimum_size()
    trail_layer.queue_redraw()
    _refresh_pad()

## Keypad keys for numbers already on the board look placed (outlined) but stay enabled,
## so a player can still move a number. Restyled only when a key's state changes.
func _refresh_pad() -> void:
    var placed: Dictionary = Rules.placed_numbers(state["entries"])
    for k in range(pad_buttons.size()):
        var button: Button = pad_buttons[k]
        var is_placed: bool = placed.has(k + 1)
        if button.has_meta("placed") and bool(button.get_meta("placed")) == is_placed:
            continue
        button.set_meta("placed", is_placed)
        if is_placed:
            _style_button(button, SURFACE, INK, 1, DISABLED_BG, INK_MUTED)
            button.accessibility_description = tr("Already on the board")
        else:
            _style_button(button, ACCENT, ACCENT_INK, 1, DISABLED_BG, INK_MUTED)
            button.accessibility_description = ""

## Keypad keys currently marked as already on the board (for tests).
func pad_placed_count() -> int:
    var count: int = 0
    for button in pad_buttons:
        if button.has_meta("placed") and bool(button.get_meta("placed")):
            count += 1
    return count

## A tile: its own fill and frame, with no hover tint. Focus shows a gold ring.
func _style_cell(cell: Button, fill: Color, frame: Color, frame_width: int) -> void:
    var radius: int = 12
    for item in ["normal", "hover", "pressed", "disabled"]:
        var box := StyleBoxFlat.new()
        box.bg_color = fill.darkened(0.08) if item == "pressed" else fill
        box.border_color = frame
        box.set_border_width_all(frame_width)
        box.set_corner_radius_all(radius)
        cell.add_theme_stylebox_override(item, box)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color(0, 0, 0, 0)
    focus.border_color = TRAIL
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(radius)
    cell.add_theme_stylebox_override("focus", focus)

## An empty square shows a faint dot grid: blank paper, not unrendered text.
func _draw_blank(cell: Button) -> void:
    if not bool(cell.get_meta(&"blank", false)):
        return
    var tone := Color(NUMERAL_MUTED.r, NUMERAL_MUTED.g, NUMERAL_MUTED.b, 0.3)
    var step: float = 9.0
    var y: float = step * 0.5
    while y < cell.size.y:
        var x: float = step * 0.5
        while x < cell.size.x:
            cell.draw_circle(Vector2(x, y), 1.0, tone)
            x += step
        y += step

## Draws a gold stone with an ink ring on the midpoint between each touching pair of numbers.
func _draw_trail() -> void:
    if cells.is_empty():
        return
    for pair in Rules.links(level, state["entries"]):
        var a: int = int(pair[0])
        var b: int = int(pair[1])
        if a >= cells.size() or b >= cells.size():
            continue
        var mid: Vector2 = (_trail_centre(a) + _trail_centre(b)) / 2.0
        trail_layer.draw_circle(mid, 7.0, INK)
        trail_layer.draw_circle(mid, 5.0, TRAIL)

## Centre of a cell in the trail layer's own coordinates.
func _trail_centre(index: int) -> Vector2:
    var cell: Control = cells[index]
    return cell.get_global_rect().get_center() - trail_layer.get_global_position()

func trail_stone_count() -> int:
    return Rules.links(level, state["entries"]).size()

## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
## True the first time this board is solved.
func _on_solved() -> bool:
    solve_note = ""
    if _in_daily():
        var first_today: bool = not Daily.is_solved(Daily.today())
        Daily.record_solve(Daily.today())
        return first_today
    var boards_before: int = Milestones.solved_count()
    var notes: PackedStringArray = []
    var milestone: String = Milestones.record(str(int(state["level"])), Factory.COUNT)
    if milestone != "":
        notes.append(milestone)
    var number: int = int(state["level"]) + 1
    if Chapters.is_last_in_chapter(number, Factory.COUNT):
        notes.append(str(TranslationServer.translate("Chapter complete: %s.")) % Chapters.name_of(number))
    solve_note = " ".join(notes)
    return Milestones.solved_count() > boards_before

## Every finished board counts. Only counts and days are kept, on the device.
func _round_finished() -> void:
    review.record_completion(review.completions() + 1)
    _review_rest.start()

## A tap or key means the player is busy; the request then waits for the next finished board.
func _input(event: InputEvent) -> void:
    if event.is_pressed():
        _review_rest.stop()

## The store's own review prompt, only at a pause over a finished board (foundry/review_gate.gd).
## This game has no sheets or menus: the board and its settings are one page.
func _ask_for_review() -> void:
    if Rules.complete(level, state["entries"]) and not save_failed:
        review.maybe_request_review(RELEASE, true)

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
    # The daily copy must not see journey work: with no boards and a blank current board,
    # set_level neither stores nor reloads a journey board, even on the same index.
    state["boards"] = {}
    state["entries"] = Rules.blank(Factory.make(int(state["level"])))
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

## The meta line: the chapter (journey boards only), then badges earned and the next goal.
func _refresh_chapter() -> void:
    var parts: Array[String] = []
    if not _in_daily():
        parts.append(Chapters.line(int(state["level"]) + 1, Factory.COUNT))
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if line != "":
            parts.append(line)
    chapter_label.text = "  •  ".join(parts)
    chapter_label.visible = true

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
        save_failed = true
        push_warning("Hidato Walk could not save locally.")
    else:
        save_failed = false

func _share() -> void:
    var message: String = tr("Hidato Walk: can you solve puzzle %d?") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    feedback.text = tr("Challenge text prepared where browser clipboard access is allowed.")

## Board content on screen that is not UI text: the current board name.
func localization_exempt() -> Array:
    var board_name: String = str(level.get("name", ""))
    return [] if board_name == "" else [board_name]
