extends Control
## Original independent offline-first mobile puzzle experiment.
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Motion = preload("res://scripts/motion.gd")
const DotOverlay = preload("res://scripts/dot_overlay.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")

const TITLE: String = "Kropki Pairs"
const NAVY: Color = Color("#242949")
const INK: Color = Color("#FFF8E7")
const INK_MUTED: Color = Color("#B9C0DA")
const TILE: Color = Color("#4D547F")
const TILE_EDGE: Color = Color("#6E77A3")
const GIVEN: Color = Color("#E3E7F2")
const ACCENT: Color = Color("#EABB3A")
const GOLD: Color = Color("#EABB3A")
const FOCUS: Color = Color("#FFF8E7")
const SUCCESS: Color = Color("#7FD1B0")
const ERROR: Color = Color("#F08A84")
const WHITE: Color = Color("#FFF8E7")
const CELL_SIDE: int = 76  # largest board cell (414+ px phones)
const CELL_MIN: int = 56  # smallest board cell that keeps touch targets comfortable
const CELL_GAP: int = 14
const PAGE_AND_BED_INSET: int = 32  # 16 px page margin on each side
const SETTINGS_PATH: String = "user://settings.json"

var motion := Motion.new()
var dot_overlay = null
var title_face: SystemFont
var bold_face: SystemFont
var reduced_motion_pref: bool = false
var state: Dictionary = {}
var level: Dictionary = {}
var history: Array = []
var selected: int = -1
var cells: Array = []
var grid: GridContainer
var heading: Label
var chapter_label: Label
var status_label: Label
var progress_label: Label
var info_label: Label
var line_label: Label
var undo_button: Button
var next_button: Button
var prev_button: Button
var hint_button: Button
var daily_button: Button
var daily_label: Label
## Today's board session. While open, the journey (state["level"], state["entries"],
## state["unlocked"]) is untouched; the daily board keeps its own entries.
var daily_session: bool = false
var daily_date: String = ""
var daily_index: int = -1
var daily_entries: Array = []
var daily_entries_date: String = ""
## Extra line for the solve message (a newly earned badge), shown while solved.
var solve_message: String = ""

func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    _load_settings()
    motion.reduced_motion = reduced_motion_pref
    var linked: int = _linked_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    _build_ui()
    _load_level()
    get_viewport().size_changed.connect(_fit_board)
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()   # the player closed the app while today's board was on screen

func _load_settings() -> void:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        return
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return
    var stored: Variant = parser.data.get("reduced_motion", false)
    if typeof(stored) == TYPE_BOOL:
        reduced_motion_pref = stored

func _save_settings() -> bool:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify({"reduced_motion": reduced_motion_pref}))
    file.close()
    return true

func _set_reduced_motion(on: bool) -> void:
    reduced_motion_pref = on
    motion.reduced_motion = on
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

func _box(fill: Color, border: Color, border_px: int, radius: int, shadow: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.border_color = border
    box.set_border_width_all(border_px)
    box.set_corner_radius_all(radius)
    if shadow > 0:
        box.shadow_color = Color(NAVY, 0.6)
        box.shadow_size = shadow
        box.shadow_offset = Vector2(0, 2)
    return box

## Distinct normal / hover / pressed / focus / disabled looks. Raised surfaces (primary
## buttons, the selected cell) get a soft shadow; the pressed state drops it.
func _style(item: Button, background: Color, foreground: Color, active: bool = false, raised: bool = false, fixed: bool = false) -> void:
    # A given is a lighter tile with a heavier navy frame and a bold numeral (no colour alone).
    var border: Color = ACCENT if active else (NAVY if fixed else TILE_EDGE)
    var border_px: int = 3 if (active or fixed) else 1
    var radius: int = 12 if raised else 10
    var shadow: int = 4 if (raised or active) else 0
    item.add_theme_stylebox_override("normal", _box(background, border, border_px, radius, shadow))
    item.add_theme_stylebox_override("hover", _box(background.darkened(0.06), border, border_px, radius, shadow))
    item.add_theme_stylebox_override("pressed", _box(background.darkened(0.12), border, border_px, radius, 0))
    item.add_theme_stylebox_override("disabled", _box(background, border, border_px, radius, shadow))
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(radius)
    item.add_theme_stylebox_override("focus", focus)
    item.add_theme_color_override("font_color", foreground)
    item.add_theme_color_override("font_hover_pressed_color", foreground)
    item.add_theme_color_override("font_hover_color", foreground)
    item.add_theme_color_override("font_pressed_color", foreground)
    item.add_theme_color_override("font_focus_color", foreground)
    item.add_theme_color_override("font_disabled_color", foreground)

## Control hierarchy: the keypad is the one filled group; Undo is the one tonal utility button
## (slate fill, cream text); Erase, Hint and Restart are outlined secondary buttons of the same
## size; Previous, Next, Today's board and Copy are quiet text buttons.
const STYLE_PRIMARY: String = "primary"
const STYLE_SECONDARY: String = "secondary"
const STYLE_NAV: String = "nav"

## Undo: a soft slate fill with a 1 px cream edge, so it reads as the heavier utility button.
func _style_tonal(item: Button) -> void:
    item.add_theme_stylebox_override("normal", _box(TILE, INK, 1, 12, 0))
    item.add_theme_stylebox_override("hover", _box(TILE.lightened(0.08), INK, 1, 12, 0))
    item.add_theme_stylebox_override("pressed", _box(TILE.darkened(0.15), INK, 1, 12, 0))
    item.add_theme_stylebox_override("disabled", _box(NAVY, INK_MUTED, 1, 12, 0))
    item.add_theme_color_override("font_disabled_color", INK_MUTED)

func _button(value: String, callback: Callable, style: String = STYLE_SECONDARY) -> Button:
    var item := Button.new()
    item.text = value
    item.accessibility_name = value
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    if style == STYLE_PRIMARY:
        _style(item, ACCENT, NAVY, false, true)
    elif style == STYLE_NAV:
        _style(item, NAVY, INK_MUTED)
        item.add_theme_stylebox_override("normal", _box(NAVY, NAVY, 0, 10, 0))
        item.add_theme_stylebox_override("hover", _box(TILE, NAVY, 0, 10, 0))
        item.add_theme_stylebox_override("pressed", _box(TILE.darkened(0.15), NAVY, 0, 10, 0))
        # Muted text would fall to about 4:1 on the tile fill, so hover and pressed use full ink.
        item.add_theme_color_override("font_hover_color", INK)
        item.add_theme_color_override("font_pressed_color", INK)
    else:
        _style(item, NAVY, INK)
        item.add_theme_stylebox_override("normal", _box(NAVY, INK, 1, 12, 0))
        item.add_theme_stylebox_override("hover", _box(TILE, INK, 1, 12, 0))
        item.add_theme_stylebox_override("pressed", _box(TILE.darkened(0.15), INK, 1, 12, 0))
        item.add_theme_stylebox_override("disabled", _box(NAVY, INK_MUTED, 1, 12, 0))
    item.pressed.connect(callback)
    return item

func _row() -> HBoxContainer:
    var item := HBoxContainer.new()
    item.add_theme_constant_override("separation", 8)
    return item

func _build_ui() -> void:
    var background := ColorRect.new()
    background.color = NAVY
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
    column.add_child(_label(tr("KROPKI PAIRS / DOT LOGIC"), 16, ACCENT))
    title_face = SystemFont.new()
    title_face.font_names = PackedStringArray(["Georgia", "Noto Serif", "serif"])  # z4: not ui
    title_face.font_weight = 700
    bold_face = SystemFont.new()
    bold_face.font_names = PackedStringArray(["Avenir Next", "Roboto", "sans-serif"])  # z4: not ui
    bold_face.font_weight = 700
    var title := _label(tr("Numbers in conversation."), 28)
    title.add_theme_font_override("font", title_face)
    column.add_child(title)
    column.add_child(_label(tr("Each row and column uses 1–4 once. A hollow dot between squares means the numbers are next to each other, like 2 and 3. A solid dot means one number is double the other. An edge without a dot has no rule."), 16))
    heading = _label("", 16)
    column.add_child(heading)
    # One muted meta line: the chapter, then the badges and next goal.
    chapter_label = _label("", 16, INK_MUTED)
    column.add_child(chapter_label)
    var centered := CenterContainer.new()
    centered.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(centered)
    grid = GridContainer.new()
    grid.add_theme_constant_override("h_separation", CELL_GAP)
    grid.add_theme_constant_override("v_separation", CELL_GAP)
    centered.add_child(grid)
    progress_label = _label("", 16)
    column.add_child(progress_label)
    status_label = _label("", 16)
    column.add_child(status_label)
    info_label = _label("", 16, INK)
    column.add_child(info_label)
    line_label = _label("", 16, INK_MUTED)
    column.add_child(line_label)
    var keypad := GridContainer.new()
    keypad.columns = 4
    keypad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    keypad.add_theme_constant_override("h_separation", 7)
    keypad.add_theme_constant_override("v_separation", 7)
    for digit in range(1, 5):
        keypad.add_child(_button(str(digit), _enter.bind(digit), STYLE_PRIMARY))
    column.add_child(keypad)
    # Four secondary buttons in a 2 x 2 group: one row cannot hold them at Larger text on a 390 pt phone.
    var actions := GridContainer.new()
    actions.columns = 2
    actions.add_theme_constant_override("h_separation", 8)
    actions.add_theme_constant_override("v_separation", 8)
    undo_button = _button(tr("Undo"), _undo)
    _style_tonal(undo_button)
    actions.add_child(undo_button)
    actions.add_child(_button(tr("Erase"), _enter.bind(0)))
    hint_button = _button(tr("Hint"), _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to fill in one number.")
    actions.add_child(hint_button)
    actions.add_child(_button(tr("Restart"), _restart))
    column.add_child(actions)
    var motion_toggle := CheckButton.new()
    motion_toggle.text = tr("Reduce motion")
    motion_toggle.custom_minimum_size = Vector2(0, 48)
    motion_toggle.add_theme_font_size_override("font_size", 16)
    motion_toggle.add_theme_color_override("font_color", INK)
    motion_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    motion_toggle.add_theme_color_override("font_hover_color", INK)
    motion_toggle.add_theme_color_override("font_pressed_color", INK)
    motion_toggle.add_theme_color_override("font_focus_color", INK)
    motion_toggle.button_pressed = reduced_motion_pref
    motion_toggle.toggled.connect(_set_reduced_motion)
    column.add_child(motion_toggle)
    var nav := _row()
    prev_button = _button(tr("Previous"), _previous, STYLE_NAV)
    next_button = _button(tr("Next puzzle"), _next, STYLE_NAV)
    nav.add_child(prev_button)
    nav.add_child(next_button)
    column.add_child(nav)
    daily_button = _button(tr("Today's board"), _toggle_daily, STYLE_NAV)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    column.add_child(daily_button)
    daily_label = _label("", 16, INK_MUTED)
    column.add_child(daily_label)
    column.add_child(_button(tr("Copy this challenge"), _share, STYLE_NAV))
    column.add_child(_label(tr("No timer, no account, no ads. Your progress stays on this device. Sends anonymous usage statistics (you can switch this off)."), 16, INK_MUTED))
    dot_overlay = DotOverlay.new()
    dot_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dot_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(dot_overlay)
    grid.resized.connect(dot_overlay.queue_redraw)
    scroll.get_v_scroll_bar().value_changed.connect(_on_scrolled)

func _on_scrolled(_value: float) -> void:
    dot_overlay.queue_redraw()

func _update_overlay() -> void:
    dot_overlay.cells = cells
    dot_overlay.dots = level["dots"]
    dot_overlay.entries = _entries()
    dot_overlay.queue_redraw()

## One visible line for the selected square: which dots touch it, in plain words.
func _dot_sentence(index: int) -> String:
    var parts: PackedStringArray = []
    for dot in level["dots"]:
        var a: int = int(dot[0])
        var b: int = int(dot[1])
        if index != a and index != b:
            continue
        var other: int = b if index == a else a
        var colour: String = tr("hollow dot") if str(dot[2]) == "W" else tr("solid dot")
        var side: String = tr("below it")
        if other == index + 1:
            side = tr("to its right")
        elif other == index - 1:
            side = tr("to its left")
        elif other < index:
            side = tr("above it")
        parts.append(tr("a %s %s") % [colour, side])
    if parts.is_empty():
        return tr("No dot touches this square.")
    return tr("This square has %s.") % (" %s " % tr("and")).join(parts)

## Plain-words relation for one cell, used for tooltip and screen readers.
func _relation_text(index: int) -> String:
    var parts: PackedStringArray = []
    for dot in level["dots"]:
        var a: int = int(dot[0])
        var b: int = int(dot[1])
        if index != a and index != b:
            continue
        var other: int = b if index == a else a
        var direction: String = tr("below")
        if other == index + 1:
            direction = tr("to the right")
        elif other == index - 1:
            direction = tr("to the left")
        elif other < index:
            direction = tr("above")
        var colour: String = tr("hollow dot") if str(dot[2]) == "W" else tr("solid dot")
        var meaning: String = tr("consecutive") if str(dot[2]) == "W" else tr("double")
        parts.append(tr("%s %s: %s") % [colour, direction, meaning])
    return "; ".join(parts)

func _clue() -> Label:
    var item := _label("", 16, INK, true)
    item.custom_minimum_size = Vector2(CELL_SIDE, CELL_SIDE)
    return item

## Board cell side for the current width: fills the page inside the margins, clamped to [CELL_MIN, CELL_SIDE].
func _cell_px() -> int:
    var width: float = get_viewport().get_visible_rect().size.x if is_inside_tree() else 414.0
    var columns: int = maxi(1, int(level.get("size", 4)))
    var fit: int = int(floor((width - PAGE_AND_BED_INSET - (columns - 1) * CELL_GAP) / float(columns)))
    return clampi(fit, CELL_MIN, CELL_SIDE)

## Re-applies the fitted cell size to every board cell (called on load and on viewport resize).
func _fit_board() -> void:
    var side: int = _cell_px()
    for item in cells:
        (item as Button).custom_minimum_size = Vector2(side, side)

func _add_cell(index: int) -> void:
    var item := Button.new()
    var side: int = _cell_px()
    item.custom_minimum_size = Vector2(side, side)
    item.add_theme_font_size_override("font_size", 17)
    item.focus_mode = Control.FOCUS_ALL
    item.pressed.connect(_tap.bind(index))
    grid.add_child(item)
    cells.append(item)
    if selected < 0 and int(Rules.blank(level)[index]) == 0:
        selected = index

func _load_level() -> void:
    level = Factory.make(_board_index())
    selected = -1
    solve_message = ""
    history.clear()
    HintLog.reset_pending()
    for old in grid.get_children():
        grid.remove_child(old)
        old.queue_free()
    cells.clear()
    var n: int = int(level["size"])
    grid.columns = n
    for index in range(n * n):
        _add_cell(index)
    _refresh()
    motion.stagger_in(cells)
    # Cell rects are only final after the first layout pass; redraw the dot overlay then.
    dot_overlay.call_deferred("queue_redraw")

func _tap(index: int) -> void:
    if int(Rules.blank(level)[index]) != 0:
        return
    selected = index
    motion.press(cells[index])
    _refresh()

## Caption under the info line: which digits this row and column already hold (words, not colour).
func _line_text() -> String:
    if selected < 0:
        return ""
    var taken: Array = Rules.digits_in_line(int(level["size"]), _entries(), selected)
    if taken.is_empty():
        return tr("No other number in this row or column.")
    var listed: PackedStringArray = []
    for digit in taken:
        listed.append(str(digit))
    return tr("Already in this row or column: %s.") % ", ".join(listed)

func _enter(value: int) -> void:
    if selected < 0:
        return
    _set_entry(selected, value)

## The one move path for typed numbers, the keypad and Hint reveals (undoable).
func _set_entry(index: int, value: int) -> void:
    if int(_entries()[index]) == value:
        return
    history.append(_entries().duplicate())
    if history.size() > 60:
        history.pop_front()
    if not _place(index, value):
        history.pop_back()
        return
    var before: Array = history.back()
    var placed: Control = cells[index]
    var solved_now: bool = Rules.complete(level, _entries()) and not Rules.complete(level, before)
    if solved_now:
        var line: String = _on_solved()
        if line != "":
            solve_message = line
    _save()
    _refresh()
    motion.pop(placed)
    if value != 0 and _conflicted(_entries()) and not _conflicted(before):
        motion.shake(placed)
    _sweep_new_seals(before, _entries())
    if solved_now:
        _celebrate()

func _conflicted(entries: Array) -> bool:
    return Rules.broken(level, entries)

## A row or column is "sealed" when all four squares hold distinct values 1-4.
## Returns {"r0".."r3", "c0".."c3": Array of cell indices} for every sealed line.
func _sealed_lines(entries: Array) -> Dictionary:
    var lines: Dictionary = {}
    for k in range(4):
        var row: Array = [k * 4, k * 4 + 1, k * 4 + 2, k * 4 + 3]
        var col: Array = [k, k + 4, k + 8, k + 12]
        if _is_sealed(entries, row):
            lines["r%d" % k] = row
        if _is_sealed(entries, col):
            lines["c%d" % k] = col
    return lines

func _is_sealed(entries: Array, indices: Array) -> bool:
    var seen: Dictionary = {}
    for i in indices:
        var v: int = int(entries[i])
        if v == 0 or seen.has(v):
            return false
        seen[v] = true
    return true

func _sweep_new_seals(before: Array, after: Array) -> void:
    var was: Dictionary = _sealed_lines(before)
    var now: Dictionary = _sealed_lines(after)
    for key in now:
        if was.has(key):
            continue
        var group: Array = []
        for i in now[key]:
            group.append(cells[i])
        motion.sweep(group, GOLD)

func _celebrate() -> void:
    motion.sweep(cells, GOLD)
    motion.celebrate(self, grid.get_global_rect().get_center(), [ACCENT, SUCCESS, INK])

## Hint: the first press points at a wrong number or at the square to look at; the
## second press (same board) fills in one square through _set_entry, so Undo works.
func _hint() -> void:
    var hint: Dictionary = Hints.next_hint(level, _entries(), Factory.reference_solution(_board_index()))
    var action: String = HintLog.step(_hint_key(), str(_entries()), hint)
    if action == "reveal":
        var cell_index: int = int(hint["cells"][0])
        selected = cell_index
        _set_entry(cell_index, int(hint["value"]))
        if not Rules.complete(level, _entries()):
            status_label.text = str(hint["reveal_text"])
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
    status_label.text = str(hint["text"])

func _undo() -> void:
    if history.is_empty():
        return
    _store_entries(history.pop_back())
    HintLog.reset_pending()
    _save()
    _refresh()

## Restart clears the board but is one undoable step, so a wrong tap-through is never permanent.
func _restart() -> void:
    var blank: Array = Rules.blank(level)
    var had_numbers: bool = _entries() != blank
    if had_numbers:
        history.append(_entries().duplicate())
        if history.size() > 60:
            history.pop_front()
    HintLog.reset_pending()
    _store_entries(blank)
    _save()
    _refresh()
    if had_numbers:
        status_label.text = tr("Numbers cleared. Undo brings them back.")
    motion.stagger_in(cells)

## Today's board. Opening it keeps the journey level; "Back to my boards" returns to it.
## Today's entries are kept in memory for the day (not saved between launches).
func _toggle_daily() -> void:
    if daily_session:
        DailyBoard.save(Daily.today(), false, _daily_snapshot())
        daily_session = false
    else:
        var today: String = Daily.today()
        if daily_entries_date != today:
            daily_entries = []
            daily_entries_date = today
        daily_session = true
        daily_date = today
        daily_index = Daily.index_for(today, Factory.COUNT)
        if daily_entries.is_empty():
            daily_entries = _resumed_entries(today)
        DailyBoard.save(today, true, _daily_snapshot())
    _load_level()


## Today's saved entries when they are for this same board and pass the game's own save
## check (G7); otherwise a blank board. The journey's unlocked count is kept.
func _resumed_entries(today: String) -> Array:
    var saved: Dictionary = DailyBoard.state_for(today)
    if int(saved.get("level", -1)) == daily_index:
        var checked: Dictionary = Progress.validated({
            "version": Progress.VERSION, "level": daily_index,
            "unlocked": int(state["unlocked"]), "entries": saved.get("entries", null)})
        if int(checked["level"]) == daily_index:
            return checked["entries"]
    return Rules.blank(Factory.make(daily_index))


func _daily_snapshot() -> Dictionary:
    return {"version": Progress.VERSION, "level": daily_index,
        "unlocked": int(state["unlocked"]), "entries": daily_entries}

func _board_index() -> int:
    return daily_index if daily_session else int(state["level"])

func _hint_key() -> String:
    return Daily.level_key(daily_date) if daily_session else str(int(state["level"]))

func _entries() -> Array:
    return daily_entries if daily_session else state["entries"]

func _store_entries(entries: Array) -> void:
    if daily_session:
        daily_entries = entries
    else:
        state["entries"] = entries

func _place(index: int, value: int) -> bool:
    if daily_session:
        return Progress.place(daily_entries, level, index, value)
    return Progress.update(state, index, value)

## Solve bookkeeping for the board just completed. Returns a line for the solve message.
func _on_solved() -> String:
    if daily_session:
        Daily.record_solve(daily_date)
        return ""
    var line: String = Milestones.record(str(int(state["level"])), Factory.COUNT)
    var board_number: int = int(state["level"]) + 1
    if Chapters.is_last_in_chapter(board_number, Factory.COUNT):
        var chapter_note: String = tr("Chapter complete: %s.") % Chapters.name_of(board_number)
        line = chapter_note if line == "" else line + " " + chapter_note
    return line

## "Badges: ...  •  N more boards to the ... badge." for the level heading.
## The meta line: the chapter (journey boards only), then badges earned and the next goal.
func _meta_text() -> String:
    var parts: PackedStringArray = []
    if not daily_session:
        parts.append(Chapters.line(int(state["level"]) + 1, Factory.COUNT))
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if line != "":
            parts.append(line)
    return "  •  ".join(parts)

func _next() -> void:
    if daily_session or not Progress.can_advance(state):
        return
    Progress.set_level(state, int(state["level"]) + 1)
    _save()
    _load_level()
    motion.slide_swap(grid, 1)

func _previous() -> void:
    if daily_session or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(grid, -1)

func _lookup_fixed(index: int) -> bool:
    return int(Rules.blank(level)[index]) != 0

func _cell_caption(_index: int, value: int) -> String:
    return str(value) if value > 0 else ""

func _cell_colors(index: int) -> Array:
    return [GIVEN, NAVY] if _lookup_fixed(index) else [TILE, INK]

func _refresh() -> void:
    var n: int = int(level["size"])
    if daily_session:
        heading.text = tr("TODAY'S BOARD  •  %s") % str(level["name"])
    else:
        heading.text = tr("PUZZLE %d OF %d  •  %s") % [
            int(state["level"]) + 1, Factory.COUNT, str(level["name"])]
    chapter_label.text = _meta_text()
    var filled: int = 0
    for index in range(cells.size()):
        var value: int = int(_entries()[index])
        if value != 0:
            filled += 1
        var item: Button = cells[index]
        var fixed: bool = _lookup_fixed(index)
        item.disabled = fixed
        item.text = _cell_caption(index, value)
        var colors: Array = _cell_colors(index)
        _style(item, colors[0], colors[1], index == selected, false, fixed)
        if fixed:
            item.add_theme_font_override("font", bold_face)
        else:
            item.remove_theme_font_override("font")
        item.accessibility_name = tr("Row %d, column %d, %s%s") % [
            int(index / n) + 1, index % n + 1,
            tr("fixed") + " " if fixed else tr("editable") + " ", item.text.replace("\n", " ")]
        item.accessibility_description = tr("Tap to select, then use keypad")
        var relation: String = _relation_text(index)
        item.tooltip_text = relation
        if relation != "":
            item.accessibility_description += ". " + relation
    progress_label.text = tr("%d of 16 cells decided") % filled
    # The inspector names the dots on the selected square; the status line stays empty while all is well.
    info_label.text = _dot_sentence(selected)
    _update_overlay()
    line_label.text = _line_text()
    var solved: bool = Rules.complete(level, _entries())
    var status_text: String = Rules.status(level, _entries())
    var sealed_count: int = _sealed_lines(_entries()).size()
    if sealed_count > 0 and not solved:
        status_text += " " + (tr("%d row or column sealed.") if sealed_count == 1 else tr("%d rows or columns sealed.")) % sealed_count
    if solved:
        # "Solved" is said once: the hint count when hints were used, otherwise a plain "Solved.".
        status_text += " " + (HintLog.solved_note(_hint_key()) if HintLog.used(_hint_key()) > 0 else tr("Solved."))
        if solve_message != "":
            status_text += " " + solve_message
    status_label.text = status_text
    daily_button.text = tr("Back to my boards") if daily_session else tr("Today's board")
    daily_button.accessibility_name = daily_button.text
    daily_label.text = Daily.status_text(Daily.today())
    undo_button.disabled = history.is_empty()
    hint_button.disabled = solved
    next_button.disabled = daily_session or not Progress.can_advance(state)
    next_button.modulate.a = 0.5 if next_button.disabled else 1.0
    prev_button.disabled = daily_session or int(state["level"]) == 0
    prev_button.modulate.a = 0.5 if prev_button.disabled else 1.0

## Board content on screen that is not UI text: the board name, exempt from the translation check.
func localization_exempt() -> Array:
    return [str(level["name"])]

func _save() -> void:
    if not Progress.save(state):
        push_warning(TITLE + " could not save progress locally.")
    if daily_session:
        DailyBoard.save(Daily.today(), true, _daily_snapshot())

func _share() -> void:
    var message: String = tr("%s: can you solve puzzle %d?") % [tr(TITLE), int(state["level"]) + 1]
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    status_label.text = tr("Challenge text prepared. Clipboard access may vary.")
