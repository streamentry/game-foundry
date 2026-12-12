extends Control
## Futoshiki Terrace: four-value inequality Latin puzzle, no timer.
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Milestones = preload("res://scripts/milestones.gd")
const SETTINGS_PATH: String = "user://settings.json"
const GAP: int = 14
## Cell size fits the viewport: 70 px at 414+ wide, down to CELL_MIN (touch target) on 375 wide phones.
const CELL_MAX: int = 70
const CELL_MIN: int = 56
## Page margins (16 + 16) plus the stone plate's content margins (14 + 14).
const PAGE_AND_PLATE_INSET: int = 2 * 16 + 2 * 14

# Tokens from DESIGN.md section 2 (drawn from the icon's olive, gold and ivory).
const PAPER = Color("#F8F2DC")
const INK = Color("#262E10")
const INK_MUTED = Color("#4F5536")
const ACCENT = Color("#3F5A17")
const ACCENT_HOVER = Color("#2E4410")
const ACCENT_PRESSED = Color("#243610")
const PALE = Color("#E3E9C8")
const PALE_HOVER = Color("#D0DEB0")
const PALE_PRESSED = Color("#C4D49C")
const CHALK = Color("#FFFBEA")
const FIXED = Color("#EADFB8")
const ACTIVE = Color("#E3E9C8")
const CELL_BORDER = Color("#B5C3AC")
const GOLD = Color("#DAB047")
const BAND = Color("#26350F")
const STONE = Color("#D8CFB4")
const STONE_EDGE = Color("#B9AE8E")
const MOSS = Color("#4E7A22")
const MOSS_EDGE = Color("#22380C")
const SATISFIED_EDGE = Color("#1B3A0C")
const SUCCESS = Color("#2F6018")
const ERROR = Color("#9E3E40")
const WHITE = Color("#FFFFFF")
## Disabled navigation text: ink-muted blended toward the paper, 3.4:1 on bg (legible, clearly unavailable).
const QUIET_DISABLED = Color("#828468")

var state: Dictionary = {}
var level: Dictionary = {}
var selected: int = -1
var history: Array = []
var cells: Array = []
var grid: GridContainer
var board_overlay: Control
var board_holder: CenterContainer
var board_square: Control
var slab: PanelContainer
var display_face: SystemFont
var digit_face: SystemFont
var heading: Label
var chapter_label: Label
var inspector: Label
var feedback: Label
var progress_label: Label
var next_button: Button
var prev_button: Button
var chapter_button: Button
var latest_button: Button
var undo_button: Button
var hint_button: Button
var reduce_toggle: CheckButton
var reduced_motion: bool = false
var motion := Motion.new()
## The saved journey while a daily board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note: String = ""
var badge_label: Label
var daily_button: Button
var daily_label: Label
## Share of the terrace wall's perimeter drawn: 0 open, 1 closed around the board.
var wall_progress: float = 0.0
var wall_tween: Tween = null
const WALL_SECONDS: float = 0.9
const WALL_CORNER_STEPS: int = 6
const WALL_INSET: float = 4.0
const WALL_RADIUS: float = 12.0

func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    var linked: int = _query_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    reduced_motion = _load_settings()
    motion.reduced_motion = reduced_motion
    _build_ui()
    _load_level()
    get_viewport().size_changed.connect(_fit_board)
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()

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


## Display face for the headline and the fixed clues: system serif with fallbacks (no font file).
func _make_faces() -> void:
    display_face = SystemFont.new()
    display_face.font_names = PackedStringArray(["Georgia", "Noto Serif", "serif"])  # z4: not ui
    display_face.font_weight = 700
    digit_face = SystemFont.new()
    digit_face.font_names = PackedStringArray(["Georgia", "Noto Serif", "serif"])  # z4: not ui
    digit_face.font_weight = 700

func _slab(content: Control) -> PanelContainer:
    var box := StyleBoxFlat.new()
    box.bg_color = STONE
    box.border_color = STONE_EDGE
    box.set_border_width_all(2)
    box.set_corner_radius_all(16)
    box.set_content_margin_all(14)
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", box)
    panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    panel.add_child(content)
    return panel

func _label(value: String, size_px: int, color: Color = INK) -> Label:
    var item := Label.new()
    item.text = value
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", size_px)
    item.add_theme_color_override("font_color", color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    return item

func _focus_box(radius: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = Color.TRANSPARENT
    box.border_color = ACCENT
    box.set_border_width_all(3)
    box.set_corner_radius_all(radius)
    return box

func _raised(color: Color, shadow: int = 4) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = color
    box.set_corner_radius_all(12)
    box.shadow_size = shadow
    box.shadow_color = Color(0, 0, 0, 0.12)
    box.shadow_offset = Vector2(0, 2)
    return box

## Three button roles (DESIGN.md section 5). primary: the one filled group (the digit pad, and
## Next once solved). Default: an outline (Erase, Hint, Restart). Undo and navigation use the
## tonal and quiet helpers below. Every role keeps the same node and callback.
func _button(value: String, callback: Callable, primary: bool = false) -> Button:
    var item := _base_button(value, callback)
    if primary:
        _style_primary(item)
    else:
        _style_outline(item)
    return item

## Utility buttons share one width so the row reads evenly (four fit 343 px at 78 px each).
func _utility(item: Button) -> Button:
    item.custom_minimum_size.x = 78.0
    return item

func _tonal_button(value: String, callback: Callable) -> Button:
    var item := _base_button(value, callback)
    _style_tonal(item)
    return item

func _quiet_button(value: String, callback: Callable) -> Button:
    var item := _base_button(value, callback)
    _style_quiet(item)
    return item

func _base_button(value: String, callback: Callable) -> Button:
    var item := Button.new()
    item.text = value
    item.accessibility_name = tr(value)
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 17)
    item.add_theme_stylebox_override("focus", _focus_box(12))
    item.pressed.connect(callback)
    return item

func _box(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.border_color = edge
    box.set_border_width_all(width)
    box.set_corner_radius_all(12)
    # Side padding is kept small so four utility buttons fit one row, even at Larger text.
    box.content_margin_left = 6.0
    box.content_margin_right = 6.0
    return box

func _set_ink(item: Button, ink: Color, disabled: Color) -> void:
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
        item.add_theme_color_override(mode, ink)
    item.add_theme_color_override("font_disabled_color", disabled)

## Primary: the filled accent. Only the digit pad, and Next once the board is solved.
func _style_primary(item: Button) -> void:
    item.add_theme_stylebox_override("normal", _raised(ACCENT))
    item.add_theme_stylebox_override("hover", _raised(ACCENT_HOVER))
    item.add_theme_stylebox_override("pressed", _raised(ACCENT_PRESSED, 0))
    item.add_theme_stylebox_override("disabled", _raised(PALE, 0))
    _set_ink(item, WHITE, INK_MUTED)

## Undo only: the one tonal button. Pale fill with a 1 px ink edge, so it reads as the heavier one.
func _style_tonal(item: Button) -> void:
    item.add_theme_stylebox_override("normal", _box(PALE, INK, 1))
    item.add_theme_stylebox_override("hover", _box(PALE_HOVER, INK, 1))
    item.add_theme_stylebox_override("pressed", _box(PALE_PRESSED, INK, 1))
    item.add_theme_stylebox_override("disabled", _box(FIXED, INK_MUTED, 1))
    _set_ink(item, INK, INK_MUTED)

## Erase, Hint, Restart: outline. Transparent, 2 px ink edge, ink text.
func _style_outline(item: Button) -> void:
    item.add_theme_stylebox_override("normal", _box(Color(0, 0, 0, 0), INK, 2))
    item.add_theme_stylebox_override("hover", _box(PALE, INK, 2))
    item.add_theme_stylebox_override("pressed", _box(PALE_PRESSED, INK, 2))
    item.add_theme_stylebox_override("disabled", _box(Color(0, 0, 0, 0), INK_MUTED, 2))
    _set_ink(item, INK, INK_MUTED)

## Navigation: no fill, no border, ink-muted text. Disabled keeps 3:1 contrast and drops to a
## paler text tone with no outline.
func _style_quiet(item: Button) -> void:
    var empty := StyleBoxEmpty.new()
    item.add_theme_stylebox_override("normal", empty)
    item.add_theme_stylebox_override("disabled", empty)
    item.add_theme_stylebox_override("hover", _box(Color(INK, 0.06), Color(0, 0, 0, 0), 0))
    item.add_theme_stylebox_override("pressed", _box(Color(INK, 0.12), Color(0, 0, 0, 0), 0))
    _set_ink(item, INK_MUTED, QUIET_DISABLED)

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
    scroll.add_child(margin)
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for setting in [["margin_left", 16], ["margin_right", 16], ["margin_top", 22], ["margin_bottom", 24]]:
        margin.add_theme_constant_override(setting[0], setting[1])
    var column := VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation", 12)
    _make_faces()
    column.add_child(_band())
    column.add_child(_label("Fill 1–4 once in each row and column. The open side of each < or > faces the larger number, like 2 < 3.", 16))
    heading = _label("", 16)
    column.add_child(heading)
    chapter_label = _label("", 16, INK_MUTED)
    column.add_child(chapter_label)
    badge_label = _label("", 16)
    column.add_child(badge_label)
    board_holder = CenterContainer.new()
    slab = _slab(board_holder)
    column.add_child(slab)
    board_square = Control.new()
    board_square.custom_minimum_size = Vector2(_board_px(_cell_px()), _board_px(_cell_px()))
    board_holder.add_child(board_square)
    grid = GridContainer.new()
    grid.columns = 4
    grid.add_theme_constant_override("h_separation", GAP)
    grid.add_theme_constant_override("v_separation", GAP)
    grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    board_square.add_child(grid)
    board_overlay = Control.new()
    board_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    board_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    board_overlay.draw.connect(_on_overlay_draw.bind(board_overlay))
    board_square.add_child(board_overlay)
    grid.resized.connect(board_overlay.queue_redraw)
    progress_label = _label("", 16)
    column.add_child(progress_label)
    inspector = _label("", 16)
    column.add_child(inspector)
    feedback = _label("", 16)
    column.add_child(feedback)
    var digits := _row()
    for digit in range(1, 5):
        digits.add_child(_button(str(digit), _enter.bind(digit), true))
    column.add_child(digits)
    # One utility row: Undo (tonal), then the outlines, with Restart always last.
    # Four buttons share one row at normal text; the row wraps only when Larger text needs the room.
    var actions := HFlowContainer.new()
    actions.add_theme_constant_override("h_separation", 8)
    actions.add_theme_constant_override("v_separation", 8)
    undo_button = _utility(_tonal_button("Undo", _undo))
    actions.add_child(undo_button)
    actions.add_child(_utility(_button("Erase", _enter.bind(0))))
    hint_button = _utility(_button("Hint", _hint))
    hint_button.accessibility_description = tr("First press shows where to look. Press again to fill in one number.")
    actions.add_child(hint_button)
    actions.add_child(_utility(_button("Restart", _restart)))
    column.add_child(actions)
    # One quiet flow row: Previous, Next and Today's board, wrapping (never clipping) at larger text.
    var navigation := HFlowContainer.new()
    navigation.add_theme_constant_override("h_separation", 16)
    navigation.add_theme_constant_override("v_separation", 0)
    prev_button = _quiet_button("Previous", _previous)
    next_button = _quiet_button("Next", _next)
    daily_button = _quiet_button("Today's board", _toggle_daily)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    navigation.add_child(prev_button)
    navigation.add_child(next_button)
    navigation.add_child(daily_button)
    column.add_child(navigation)
    # Journey jumps: quiet navigation too, wrapping at larger text, never clipping.
    var jumps := HFlowContainer.new()
    jumps.add_theme_constant_override("h_separation", 16)
    jumps.add_theme_constant_override("v_separation", 0)
    chapter_button = _quiet_button("Chapter start", _chapter_start)
    chapter_button.accessibility_description = tr("Goes to the first board of this chapter, or of the chapter before when you are already there.")
    latest_button = _quiet_button("Latest board", _latest_board)
    latest_button.accessibility_description = tr("Goes to the newest board you have opened up.")
    jumps.add_child(chapter_button)
    jumps.add_child(latest_button)
    column.add_child(jumps)
    column.add_child(_quiet_button("Copy this challenge", _share))
    daily_label = _label("", 16)
    column.add_child(daily_label)
    reduce_toggle = CheckButton.new()
    reduce_toggle.text = "Reduce motion"
    reduce_toggle.accessibility_name = tr("Reduce motion")
    reduce_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_toggle.add_theme_font_size_override("font_size", 16)
    reduce_toggle.add_theme_color_override("font_color", INK)
    reduce_toggle.add_theme_color_override("font_focus_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_color", INK)
    reduce_toggle.add_theme_color_override("font_pressed_color", INK)
    reduce_toggle.add_theme_stylebox_override("focus", _focus_box(8))
    reduce_toggle.set_pressed_no_signal(reduced_motion)
    reduce_toggle.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_toggle)
    column.add_child(_label("A chevron between two squares points toward the smaller number. Solid moss green: not yet known. Solid green with a pale centre line: satisfied. Dashed red: broken. Select a square to read its relationships.", 16))

## Largest cell that fits the viewport width (less page and plate insets and grid gaps), clamped.
func _cell_px() -> int:
    var width: float = get_viewport().get_visible_rect().size.x if is_inside_tree() else 414.0
    var fit: int = int(floor((width - PAGE_AND_PLATE_INSET - 3 * GAP) / 4.0))
    return clampi(fit, CELL_MIN, CELL_MAX)

func _board_px(cell: int) -> float:
    return float(4 * cell + 3 * GAP)

## Re-applies the cell and board sizes after a viewport size change (rotation, split view).
func _fit_board() -> void:
    if board_square == null:
        return
    var cell: int = _cell_px()
    for item in cells:
        (item as Button).custom_minimum_size = Vector2(cell, cell)
    board_square.custom_minimum_size = Vector2(_board_px(cell), _board_px(cell))

func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    selected = -1
    history.clear()
    solve_note = ""
    _stop_wall()
    for old in grid.get_children():
        grid.remove_child(old)
        old.queue_free()
    cells.clear()
    HintLog.reset_pending()
    for i in range(16):
        var cell := Button.new()
        cell.custom_minimum_size = Vector2(_cell_px(), _cell_px())
        cell.accessibility_name = tr("Row %d, column %d") % [int(i / 4) + 1, i % 4 + 1]
        cell.pressed.connect(_select.bind(i))
        grid.add_child(cell)
        cells.append(cell)
        if selected < 0 and not Rules.givens(level).has(i):
            selected = i
    _refresh()
    # A board that is already solved when loaded shows its wall closed (no animation).
    if Rules.complete(level, state["entries"]):
        _set_wall(1.0)
    motion.stagger_in(cells)

func _style_cell(item: Button, fixed: bool, active: bool) -> void:
    var surface := StyleBoxFlat.new()
    surface.bg_color = ACTIVE if active else (FIXED if fixed else CHALK)
    surface.border_color = ACCENT if active else (INK if fixed else CELL_BORDER)
    surface.set_border_width_all(3 if active else (3 if fixed else 1))
    surface.set_corner_radius_all(12)
    for mode in ["normal", "hover", "pressed", "disabled"]:
        item.add_theme_stylebox_override(mode, surface)
    item.add_theme_stylebox_override("focus", _focus_box(12))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, INK)
    item.add_theme_font_size_override("font_size", 19)
    if fixed:
        item.add_theme_font_override("font", digit_face)
    else:
        item.remove_theme_font_override("font")

func _band() -> PanelContainer:
    var box := StyleBoxFlat.new()
    box.bg_color = BAND
    box.set_corner_radius_all(16)
    box.content_margin_left = 18
    box.content_margin_right = 18
    box.content_margin_top = 16
    box.content_margin_bottom = 18
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", box)
    var stack := VBoxContainer.new()
    stack.add_theme_constant_override("separation", 6)
    panel.add_child(stack)
    stack.add_child(_label("FUTOSHIKI TERRACE / ORDER & BALANCE", 16, GOLD))
    var title := _label("Every number has its place.", 28, PAPER)
    title.add_theme_font_override("font", display_face)
    stack.add_child(title)
    return panel

func _select(index: int) -> void:
    if Rules.givens(level).has(index):
        return
    selected = index
    _refresh()
    motion.press(cells[index])

func _enter(digit: int) -> void:
    if selected >= 0:
        _set_entry(selected, digit)

## One undoable entry change, shared by the keypad and by Hint reveals.
func _set_entry(index: int, digit: int) -> void:
    if int(state["entries"][index]) == digit:
        return
    var was_solved: bool = Rules.complete(level, state["entries"])
    var before: Array = state["entries"].duplicate()
    history.append({"entries": before, "unlocked": int(state["unlocked"])})
    if history.size() > 64:
        history.pop_front()
    if not Progress.update(state, index, digit):
        history.pop_back()
        return
    if _in_daily():
        state["unlocked"] = journey_state["unlocked"]   # a daily board never unlocks journey boards
    if not was_solved and Rules.complete(level, state["entries"]):
        _on_solved()
    _save()
    _refresh()
    _react_to_entry(before, index)

## Visual feedback only: state has already changed above, these tweens follow it.
func _react_to_entry(before: Array, index: int) -> void:
    var now: Array = state["entries"]
    motion.pop(cells[index])
    if Rules.complete(level, now):
        motion.sweep(cells)
        motion.celebrate(self, grid.get_global_rect().get_center(), [ACCENT, SUCCESS, CHALK])
        _start_wall()
        return
    if Rules.conflicting(level, now) and not Rules.conflicting(level, before):
        motion.shake(cells[index])
    var done_before: Array = _finished_groups(before)
    for group in _finished_groups(now):
        if not done_before.has(group):
            motion.sweep(_cells_of(group), GOLD)

func _groups() -> Array:
    var all: Array = []
    for r in range(4):
        all.append([r * 4, r * 4 + 1, r * 4 + 2, r * 4 + 3])
    for c in range(4):
        all.append([c, c + 4, c + 8, c + 12])
    return all

## Rows and columns that are fully filled with four distinct values.
func _finished_groups(values: Array) -> Array:
    var done: Array = []
    for group in _groups():
        var seen: Dictionary = {}
        var full: bool = true
        for i in group:
            var value: int = int(values[i])
            if value == 0 or seen.has(value):
                full = false
                break
            seen[value] = true
        if full:
            done.append(group)
    return done

func _cells_of(group: Array) -> Array:
    var picked: Array = []
    for i in group:
        picked.append(cells[i])
    return picked

func _undo() -> void:
    if history.is_empty():
        return
    var item: Dictionary = history.pop_back()
    state["entries"] = item["entries"]
    state["unlocked"] = int(item["unlocked"])
    if solve_note != "" and not Rules.complete(level, state["entries"]):
        solve_note = ""   # the board is open again; the milestone already recorded stays
    _save()
    _stop_wall()
    _refresh()
    if Rules.complete(level, state["entries"]):
        _set_wall(1.0)

func _restart() -> void:
    history.clear()
    HintLog.reset_pending()
    state["entries"] = Rules.blank(level)
    _save()
    _stop_wall()
    _refresh()
    motion.stagger_in(cells)

## First press nudges (points at a wrong number or the next square), second press
## on the same board fills in one number through _set_entry, so Undo still works.
func _hint() -> void:
    var index: int = int(state["level"])
    var hint: Dictionary = Hints.next_hint(level, state["entries"], Factory.reference_answer(index))
    var action: String = HintLog.step(_level_key(), str(state["entries"]), hint)
    if action == "reveal":
        var cell_index: int = int(hint["cells"][0])
        selected = cell_index
        _set_entry(cell_index, int(hint["value"]))
        if not Rules.complete(level, state["entries"]):
            feedback.text = str(hint["reveal_text"])
            feedback.add_theme_color_override("font_color", ACCENT)
            feedback.add_theme_color_override("font_focus_color", ACCENT)
            feedback.add_theme_color_override("font_hover_pressed_color", ACCENT)
        cells[cell_index].grab_focus()
        return
    if not hint["cells"].is_empty():
        selected = int(hint["cells"][0])
    _refresh()
    feedback.text = str(hint["text"])
    feedback.add_theme_color_override("font_color", ACCENT)
    feedback.add_theme_color_override("font_focus_color", ACCENT)
    feedback.add_theme_color_override("font_hover_pressed_color", ACCENT)
    Feedback.play("tap", self)
    for i in hint["area"]:
        motion.pulse(cells[int(i)], 0.08)
    if not hint["cells"].is_empty():
        cells[selected].grab_focus()

func _next() -> void:
    if _in_daily() or not Progress.can_advance(state):
        return
    Progress.set_level(state, int(state["level"]) + 1)
    _save()
    _load_level()
    motion.slide_swap(slab, 1)

func _previous() -> void:
    if _in_daily() or int(state["level"]) == 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(slab, -1)

## Zero-based first board of the chapter holding level_index. From a chapter's first
## board (or from board 1) it goes back one chapter instead.
static func chapter_target(level_index: int) -> int:
    if level_index % Chapters.SIZE != 0:
        return level_index - level_index % Chapters.SIZE
    return maxi(level_index - Chapters.SIZE, 0)

## Zero-based newest board the player has unlocked.
static func latest_target(unlocked: int) -> int:
    return clampi(unlocked - 1, 0, Factory.COUNT - 1)

func _chapter_start() -> void:
    _jump_to(chapter_target(int(state["level"])), -1)

func _latest_board() -> void:
    var target: int = latest_target(int(state["unlocked"]))
    _jump_to(target, 1 if target > int(state["level"]) else -1)

## Shared jump for the chapter and latest buttons. Does nothing in today's board or
## when the target is the current board.
func _jump_to(target: int, direction: int) -> void:
    if _in_daily() or target == int(state["level"]):
        return
    Progress.set_level(state, target)
    _save()
    _load_level()
    motion.slide_swap(slab, direction)

func _refresh() -> void:
    if _in_daily():
        heading.text = tr("TODAY'S BOARD  •  %s") % str(level["name"])
    else:
        heading.text = tr("TERRACE %d OF %d  •  %s") % [int(state["level"]) + 1, Factory.COUNT, level["name"]]
    _refresh_badges()
    _refresh_daily()
    _refresh_chapter()
    var known: Dictionary = Rules.givens(level)
    var fits: Array = Rules.candidates(level, state["entries"], selected)
    var filled: int = 0
    for i in range(16):
        var cell: Button = cells[i]
        var fixed: bool = known.has(i)
        cell.disabled = fixed
        _style_cell(cell, fixed, i == selected)
        var entry: int = int(state["entries"][i])
        if entry > 0:
            filled += 1
        var phrases: PackedStringArray = _relation_phrases(i)
        cell.text = str(entry) if entry > 0 else ""
        cell.tooltip_text = "; ".join(phrases)
        var state_text: String = tr("Fixed clue") if fixed else tr("Editable")
        var value_text: String = str(entry) if entry > 0 else tr("empty")
        var description: String = tr("%s, value %s") % [state_text, value_text]
        if i == selected:
            # Coordinates, sign relations and candidates live here for screen readers only.
            description += "; " + _fit_sentence(fits)
            if phrases.is_empty():
                description += "; " + tr("No < or > sign on this square")
        if not phrases.is_empty():
            description += "; " + "; ".join(phrases)
        cell.accessibility_description = description
    progress_label.text = tr("%d of 16 numbers filled") % filled
    inspector.text = _fit_sentence(fits)
    var solved: bool = Rules.complete(level, state["entries"])
    if not solved:
        _stop_wall()
    feedback.text = Rules.status(level, state["entries"])
    if solved and HintLog.used(_level_key()) > 0:
        feedback.text += " " + HintLog.solved_note(_level_key())
    if solved and solve_note != "":
        feedback.text += " " + solve_note
    var conflict: bool = Rules.conflicting(level, state["entries"])
    feedback.add_theme_color_override("font_color", SUCCESS if solved else (ERROR if conflict else INK))
    feedback.add_theme_color_override("font_focus_color", SUCCESS if solved else (ERROR if conflict else INK))
    feedback.add_theme_color_override("font_hover_pressed_color", SUCCESS if solved else (ERROR if conflict else INK))
    undo_button.disabled = history.is_empty()
    hint_button.disabled = solved
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    prev_button.disabled = _in_daily() or int(state["level"]) == 0
    chapter_button.disabled = _in_daily() or chapter_target(int(state["level"])) == int(state["level"])
    latest_button.disabled = _in_daily() or latest_target(int(state["unlocked"])) == int(state["level"])
    # After a solve, Next is the one filled action; otherwise it reads as navigation.
    if solved and not next_button.disabled:
        _style_primary(next_button)
    else:
        _style_quiet(next_button)
    board_overlay.queue_redraw()

## One plain sentence saying which numbers can go in the selected square.
func _fit_sentence(fits: Array) -> String:
    if fits.is_empty():
        return tr("Nothing fits here: check the row, column and signs.")
    if fits.size() == 4:
        return tr("Any of 1 to 4 fits here.")
    var numbers: PackedStringArray = []
    for value in fits:
        numbers.append(str(value))
    var head: String = ", ".join(numbers.slice(0, numbers.size() - 1))
    var listed: String = tr("%s or %s") % [head, numbers[numbers.size() - 1]] if numbers.size() > 1 else numbers[0]
    return tr("This square can be %s.") % listed

## Chevrons drawn in the gap between each related pair, from the cells' live rects.
func _on_overlay_draw(overlay: Control) -> void:
    if cells.size() != 16:
        return
    var origin: Vector2 = overlay.get_global_rect().position
    var values: Array = state["entries"]
    for relation in level["inequalities"]:
        var a: int = int(relation[0])
        var b: int = int(relation[1])
        var sign_text: String = str(relation[2])
        var rect_a: Rect2 = cells[a].get_global_rect()
        rect_a.position -= origin
        var rect_b: Rect2 = cells[b].get_global_rect()
        rect_b.position -= origin
        var reach: float = 0.13 * rect_a.size.x  # half of ~26 % of the cell size
        var depth: float = 5.5
        var points := PackedVector2Array()
        if b == a + 1:
            var x: float = (rect_a.end.x + rect_b.position.x) / 2.0
            var y: float = rect_a.get_center().y
            var apex_x: float = x - depth if sign_text == "<" else x + depth
            var back_x: float = x + depth if sign_text == "<" else x - depth
            points = PackedVector2Array([Vector2(back_x, y - reach), Vector2(apex_x, y), Vector2(back_x, y + reach)])
        else:
            var cx: float = rect_a.get_center().x
            var gap_y: float = (rect_a.end.y + rect_b.position.y) / 2.0
            var apex_y: float = gap_y - depth if sign_text == "<" else gap_y + depth
            var back_y: float = gap_y + depth if sign_text == "<" else gap_y - depth
            points = PackedVector2Array([Vector2(cx - reach, back_y), Vector2(cx, apex_y), Vector2(cx + reach, back_y)])
        # Three states, told apart by shape as well as colour: solid moss (not yet
        # known), dark green with a pale centre line (satisfied), dashed red (broken).
        var va: int = int(values[a])
        var vb: int = int(values[b])
        var chevron_state: String = "unknown"
        if va != 0 and vb != 0:
            chevron_state = "satisfied" if (va < vb) == (sign_text == "<") else "broken"
        if chevron_state == "broken":
            _dashed(overlay, points, ERROR, 4.5)
            continue
        var fill: Color = SUCCESS if chevron_state == "satisfied" else MOSS
        var edge: Color = SATISFIED_EDGE if chevron_state == "satisfied" else MOSS_EDGE
        overlay.draw_polyline(points, edge, 6.5, true)
        overlay.draw_polyline(points, fill, 4.5, true)
        if chevron_state == "satisfied":
            overlay.draw_polyline(points, CHALK, 1.5, true)
    if wall_progress > 0.0:
        _draw_wall(overlay)

## The terrace wall: a rounded rail just outside the 4 x 4 grid, traced clockwise from
## its top-left corner. Only the first `wall_progress` share of its length is drawn.
func _draw_wall(overlay: Control) -> void:
    var origin: Vector2 = overlay.get_global_rect().position
    var rail: Rect2 = Rect2()
    var first: bool = true
    for item in cells:
        var cell: Control = item
        var rect: Rect2 = cell.get_global_rect()
        rail = rect if first else rail.merge(rect)
        first = false
    rail.position -= origin
    var path: PackedVector2Array = _rounded_loop(rail.grow(WALL_INSET), WALL_RADIUS)
    var part: PackedVector2Array = _partial_path(path, wall_progress)
    if part.size() < 2:
        return
    overlay.draw_polyline(part, Color("#6E5414"), 6.5, true)
    overlay.draw_polyline(part, GOLD, 4.0, true)

## Closed rounded-rectangle outline, clockwise on screen, starting at the top edge
## just right of the top-left corner. The last point equals the first.
func _rounded_loop(rect: Rect2, radius: float) -> PackedVector2Array:
    var points := PackedVector2Array([Vector2(rect.position.x + radius, rect.position.y)])
    var arcs: Array = [
        [Vector2(rect.end.x - radius, rect.position.y + radius), -PI / 2.0],
        [Vector2(rect.end.x - radius, rect.end.y - radius), 0.0],
        [Vector2(rect.position.x + radius, rect.end.y - radius), PI / 2.0],
        [Vector2(rect.position.x + radius, rect.position.y + radius), PI],
    ]
    for arc in arcs:
        var center: Vector2 = arc[0]
        var start_angle: float = arc[1]
        for s in range(WALL_CORNER_STEPS + 1):
            var angle: float = start_angle + (PI / 2.0) * s / WALL_CORNER_STEPS
            points.append(center + Vector2(cos(angle), sin(angle)) * radius)
    return points

## The leading `share` (0 to 1) of an open polyline's length, ending on the exact cut point.
func _partial_path(path: PackedVector2Array, share: float) -> PackedVector2Array:
    var part := PackedVector2Array()
    if path.size() < 2 or share <= 0.0:
        return part
    var total: float = 0.0
    for k in range(path.size() - 1):
        total += path[k].distance_to(path[k + 1])
    var budget: float = total * clampf(share, 0.0, 1.0)
    part.append(path[0])
    for k in range(path.size() - 1):
        var seg: float = path[k].distance_to(path[k + 1])
        if budget >= seg:
            part.append(path[k + 1])
            budget -= seg
        else:
            if seg > 0.0 and budget > 0.0:
                part.append(path[k].lerp(path[k + 1], budget / seg))
            break
    return part

func _set_wall(value: float) -> void:
    wall_progress = clampf(value, 0.0, 1.0)
    board_overlay.queue_redraw()

## Solved: the wall closes around the board over WALL_SECONDS. Reduced motion closes it at once.
func _start_wall() -> void:
    if wall_progress >= 1.0 or (wall_tween != null and wall_tween.is_valid()):
        return
    if motion.reduced_motion:
        _set_wall(1.0)
        return
    wall_tween = create_tween()
    wall_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    wall_tween.tween_method(_set_wall, 0.0, 1.0, WALL_SECONDS)
    wall_tween.finished.connect(_set_wall.bind(1.0))

## Removes the wall and any running wall tween (unsolved board, new board, undo, restart).
func _stop_wall() -> void:
    if wall_tween != null and wall_tween.is_valid():
        wall_tween.kill()
    wall_tween = null
    _set_wall(0.0)

func _relation_phrases(index: int) -> PackedStringArray:
    var phrases: PackedStringArray = []
    for relation in level["inequalities"]:
        var a: int = int(relation[0])
        var b: int = int(relation[1])
        var sign_text: String = str(relation[2])
        if a == index:
            var key: String = "less than %s" if sign_text == "<" else "greater than %s"
            phrases.append(tr(key) % _square_name(b))
        elif b == index:
            var key: String = "greater than %s" if sign_text == "<" else "less than %s"
            phrases.append(tr(key) % _square_name(a))
    return phrases

func _square_name(index: int) -> String:
    return tr("row %d, column %d") % [int(index / 4) + 1, index % 4 + 1]

## Board content on screen that is not UI text: the board name in the heading.
func localization_exempt() -> Array:
    var board_name: String = str(level.get("name", ""))
    return [] if board_name == "" else [board_name]

func _save() -> void:
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning("Futoshiki Terrace could not save progress.")
    if _in_daily():
        DailyBoard.save(Daily.today(), true, state)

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
    return typeof(value) == TYPE_BOOL and bool(value)

func _save_settings() -> void:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Futoshiki Terrace could not save settings.")
        return
    file.store_string(JSON.stringify({"reduced_motion": reduced_motion}))
    file.close()

func _set_reduced_motion(on: bool) -> void:
    reduced_motion = on
    motion.reduced_motion = on
    reduce_toggle.set_pressed_no_signal(on)
    _save_settings()

func _share() -> void:
    var challenge: String = tr("Futoshiki Terrace: can you solve board %d?") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            challenge += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(challenge)
    feedback.text = tr("Challenge text prepared, where clipboard access is allowed.")


## Daily board, badges and journey helpers (QA checklist P2, P3, P4).

func _on_solved() -> void:
    solve_note = ""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        solve_note = Milestones.record(str(int(state["level"])), Factory.COUNT)
        var board: int = int(state["level"]) + 1
        if Chapters.is_last_in_chapter(board, Factory.COUNT):
            var chapter: String = tr("Chapter complete: %s.") % Chapters.name_of(board)
            solve_note = chapter if solve_note == "" else solve_note + " " + chapter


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
    _restore_daily_entries(index)
    DailyBoard.save(Daily.today(), true, state)
    _load_level()


## Resumes today's half-finished board when the app was closed mid-daily. The saved
## copy is validated like the journey save and must be for the same board index.
func _restore_daily_entries(index: int) -> void:
    var raw: Dictionary = DailyBoard.state_for(Daily.today())
    if raw.is_empty():
        return
    var saved: Dictionary = Progress.validated(raw)
    if int(saved["level"]) != index:
        return
    state["entries"] = saved["entries"]


func _leave_daily() -> void:
    DailyBoard.save(Daily.today(), false, state)
    state = journey_state
    journey_state = {}
    _load_level()


func _refresh_badges() -> void:
    var parts: PackedStringArray = []
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if line != "":
            parts.append(line)
    badge_label.text = "  •  ".join(parts)


## Journey boards only: today's board has no chapter.
func _refresh_chapter() -> void:
    chapter_label.visible = not _in_daily()
    if _in_daily():
        chapter_label.text = ""
        return
    chapter_label.text = Chapters.line(int(state["level"]) + 1, Factory.COUNT)


func _refresh_daily() -> void:
    var caption: String = "Back to my boards" if _in_daily() else "Today's board"
    daily_button.text = caption
    daily_button.accessibility_name = tr(caption)
    daily_label.text = Daily.status_text(Daily.today())


## Dashed polyline: the broken-chevron shape, so the state does not depend on red alone.
func _dashed(overlay: Control, points: PackedVector2Array, color: Color, width: float) -> void:
    for k in range(points.size() - 1):
        var from_point: Vector2 = points[k]
        var to_point: Vector2 = points[k + 1]
        var length: float = from_point.distance_to(to_point)
        var start: float = 0.0
        while start < length:
            var stop: float = minf(start + 3.0, length)
            overlay.draw_line(from_point.lerp(to_point, start / length),
                from_point.lerp(to_point, stop / length), color, width, true)
            start += 6.0
