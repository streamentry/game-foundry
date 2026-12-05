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
const Coach = preload("res://scripts/coach.gd")

const TITLE: String = "Ripple Rooms"
const SETTINGS_PATH: String = "user://settings.json"
const PAPER: Color = Color("#F3F7FB")
const INK: Color = Color("#15355A")
const ACCENT: Color = Color("#2F6DA3")
const SECONDARY: Color = Color("#8A5A00")
const SOFT: Color = Color("#D3E8F7")
const CREAM: Color = Color("#FBF4E3")
const RULE: Color = Color("#6F8CA6")
const ERROR: Color = Color("#A4352F")
const SUCCESS: Color = Color("#2E6B4F")
const WHITE: Color = Color("#FFFFFF")
const GLOW: Color = Color("#FFF3C4")
const CELL_SIDE: int = 76

var motion := Motion.new()
var reduced_motion: bool = false
var reduce_check: CheckButton
var board_holder: Control
var state: Dictionary = {}
var level: Dictionary = {}
var history: Array = []
var selected: int = -1
var cells: Array = []
var grid: GridContainer
var heading: Label
var status_label: Label
var progress_label: Label
var info_label: Label
var undo_button: Button
var hint_button: Button
var next_button: Button
var prev_button: Button
var journey_label: Label
var chapter_label: Label
var house_label: Label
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
## First-board coach step: 0 to 2 while it runs, 3 when finished (saved in settings.json).
var coach_step: int = 3

func _ready() -> void:
    state = Progress.load_saved()
    var linked: int = _linked_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    _load_settings()
    motion.reduced_motion = reduced_motion
    _build_ui()
    _load_level()
    # A player who closed the app mid-daily comes back to today's board (G7).
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()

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

func _label(value: String, px: int, color: Color = INK) -> Label:
    var item := Label.new()
    item.text = value
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", px)
    item.add_theme_color_override("font_color", color)
    return item

func _style(item: Button, background: Color, foreground: Color, active: bool = false, raised: bool = false, given: bool = false, edges: Array = [], clash: bool = false) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = background
    normal.border_color = ACCENT if active else (INK if given else RULE)
    normal.set_border_width_all(3 if active else (2 if given else 1))
    # Room edges (ripple-rooms): [left, top, right, bottom] widths, thicker where the room ends.
    if edges.size() == 4 and not active:
        normal.border_width_left = maxi(int(edges[0]), 2 if given else 1)
        normal.border_width_top = maxi(int(edges[1]), 2 if given else 1)
        normal.border_width_right = maxi(int(edges[2]), 2 if given else 1)
        normal.border_width_bottom = maxi(int(edges[3]), 2 if given else 1)
    # Clash marks: a 3 px error border that does not depend on colour alone (the caption also gets "! ").
    if clash and not active:
        normal.border_color = ERROR
        normal.set_border_width_all(3)
    normal.set_corner_radius_all(12)
    if raised:
        normal.shadow_color = Color(INK, 0.22)
        normal.shadow_size = 4
        normal.shadow_offset = Vector2(0, 2)
    var hover: StyleBoxFlat = normal.duplicate()
    hover.bg_color = background.lightened(0.06)
    var pressed: StyleBoxFlat = normal.duplicate()
    pressed.bg_color = background.darkened(0.08)
    pressed.shadow_size = 0
    var disabled: StyleBoxFlat = normal.duplicate()
    if not given:
        disabled.bg_color = background.lerp(PAPER, 0.45)
    disabled.shadow_size = 0
    item.add_theme_stylebox_override("normal", normal)
    item.add_theme_stylebox_override("hover", hover)
    item.add_theme_stylebox_override("pressed", pressed)
    item.add_theme_stylebox_override("disabled", disabled)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = SECONDARY
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    item.add_theme_stylebox_override("focus", focus)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, foreground)

func _button(value: String, callback: Callable, primary: bool = false) -> Button:
    var item := Button.new()
    item.text = value
    item.accessibility_name = tr(value)
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    _style(item, ACCENT if primary else SOFT, WHITE if primary else INK, false, primary)
    item.pressed.connect(callback)
    return item

## Buttons wrap onto a second line instead of overflowing when text grows (QA Z4).
func _row() -> HFlowContainer:
    var item := HFlowContainer.new()
    item.add_theme_constant_override("h_separation", 8)
    item.add_theme_constant_override("v_separation", 8)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return item

func _build_ui() -> void:
    var background := ColorRect.new()
    background.color = PAPER
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var scroll := ScrollContainer.new()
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
    column.add_child(_label("RIPPLE ROOMS / DISTANCE", 16, ACCENT))
    column.add_child(_label("Every number leaves space.", 28))
    column.add_child(_label("Each labeled room uses 1 through its number of squares once. Two equal k's in a row or column need at least k squares between them.", 16))
    heading = _label("", 16)
    column.add_child(heading)
    chapter_label = _label("", 16, SECONDARY)
    column.add_child(chapter_label)
    house_label = _label("", 16, SECONDARY)
    column.add_child(house_label)
    journey_label = _label("", 16, INK)
    column.add_child(journey_label)
    var centered := CenterContainer.new()
    centered.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(centered)
    board_holder = centered
    grid = GridContainer.new()
    grid.add_theme_constant_override("h_separation", 4)
    grid.add_theme_constant_override("v_separation", 4)
    centered.add_child(grid)
    progress_label = _label("", 16)
    column.add_child(progress_label)
    status_label = _label("", 16)
    column.add_child(status_label)
    info_label = _label("", 16, INK)
    column.add_child(info_label)
    var keypad := GridContainer.new()
    keypad.columns = 4
    keypad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    keypad.add_theme_constant_override("h_separation", 7)
    keypad.add_theme_constant_override("v_separation", 7)
    for digit in range(1, 5):
        keypad.add_child(_button(str(digit), _enter.bind(digit), true))
    column.add_child(keypad)
    column.add_child(_label("Tap a square, then a number. The colored room letters remain visible; there is no timer.", 16))
    var actions := _row()
    undo_button = _button("Undo", _undo)
    actions.add_child(undo_button)
    actions.add_child(_button("Erase", _enter.bind(0)))
    actions.add_child(_button("Restart", _restart))
    column.add_child(actions)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to fill in one number.")
    column.add_child(hint_button)
    var nav := _row()
    prev_button = _button("Previous", _previous)
    next_button = _button("Next puzzle", _next, true)
    nav.add_child(prev_button)
    nav.add_child(next_button)
    column.add_child(nav)
    daily_button = _button("Today's board", _toggle_daily)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    column.add_child(daily_button)
    daily_label = _label("", 16, INK)
    column.add_child(daily_label)
    column.add_child(_button("Copy this challenge", _share))
    reduce_check = CheckButton.new()
    reduce_check.text = "Reduce motion"
    reduce_check.custom_minimum_size = Vector2(0, 48)
    reduce_check.add_theme_font_size_override("font_size", 16)
    reduce_check.add_theme_color_override("font_color", INK)
    reduce_check.button_pressed = reduced_motion
    reduce_check.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_check)
    column.add_child(_label("No timer, no account, no ads or tracking. Your progress stays on this device.", 16))

func _add_cell(index: int) -> void:
    var item := Button.new()
    item.custom_minimum_size = Vector2(CELL_SIDE, CELL_SIDE)
    # Long captions (translated "fixed") wrap inside the square instead of widening the board (QA Z4).
    item.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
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

func _tap(index: int) -> void:
    if int(Rules.blank(level)[index]) != 0:
        return
    selected = index
    _coach("select")
    _refresh()
    motion.press(cells[index])

func _enter(value: int) -> void:
    if selected < 0 or int(_entries()[selected]) == value:
        return
    _set_entry(selected, value)

## The one move path for typed digits, the keypad and Hint reveals (undoable).
func _set_entry(index: int, value: int) -> void:
    var before: Array = _entries().duplicate()
    var rooms_before: Array = _completed_rooms(before)
    var conflict_before: bool = Rules.conflicts(level, before)
    history.append(before.duplicate())
    if history.size() > 60:
        history.pop_front()
    if not _place(index, value):
        history.pop_back()
        return
    var solved_now: bool = Rules.complete(level, _entries()) and not Rules.complete(level, before)
    if solved_now:
        var line: String = _on_solved()
        if line != "":
            solve_message = line
    _save()
    if value > 0:
        _coach("place")
    if solved_now or _new_room_done(rooms_before):
        _coach("room")
    _refresh()
    _react_to_entry(index, rooms_before, conflict_before)

func _react_to_entry(index: int, rooms_before: Array, conflict_before: bool) -> void:
    var cell: Control = cells[index]
    if Rules.complete(level, _entries()):
        motion.pop(cell)
        motion.sweep(cells, GLOW)
        motion.celebrate(self, grid.get_global_rect().get_center(), [ACCENT, SUCCESS, CREAM])
        return
    if not conflict_before and Rules.conflicts(level, _entries()):
        motion.shake(cell)
        return
    motion.pop(cell)
    for room in _completed_rooms(_entries()):
        if not rooms_before.has(room):
            motion.sweep(_room_cells(room), GLOW)

func _completed_rooms(entries: Array) -> Array:
    var done: Array = []
    for i in range(level["rooms"].size()):
        var full: bool = true
        for p in level["rooms"][i]:
            if int(entries[int(p)]) == 0:
                full = false
                break
        if full:
            done.append(i)
    return done

## The first-board coach runs only on the journey's first board, until it is finished once.
func _coach_active() -> bool:
    return coach_step < Coach.DONE and not daily_session and int(state["level"]) == 0

## Moves the coach on a real action ("select", "place" or "room"); saves once it finishes.
func _coach(event: String) -> void:
    if not _coach_active():
        return
    coach_step = Coach.advance(coach_step, event)
    if coach_step >= Coach.DONE:
        _save_settings()

## True when this move completed a room that was not complete before.
func _new_room_done(rooms_before: Array) -> bool:
    for room in _completed_rooms(_entries()):
        if not rooms_before.has(room):
            return true
    return false

func _room_cells(room: int) -> Array:
    var out: Array = []
    for p in level["rooms"][room]:
        out.append(cells[int(p)])
    return out

## Hint: the first press points at a wrong digit or at the room to look at; the
## second press (same board) fills in one square through _set_entry, so Undo works.
func _hint() -> void:
    var hint: Dictionary = Hints.next_hint(level, _entries(), Factory.reference_solution(_board_index()))
    var action: String = HintLog.step(_hint_key(), str(_entries()), hint)
    if action == "reveal":
        var cell_index: int = int(hint["cells"][0])
        selected = cell_index
        _set_entry(cell_index, int(hint["value"]))
        if not Rules.complete(level, _entries()):
            _say(str(hint["reveal_text"]))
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
    _say(str(hint["text"]))

## Hint text is ordinary ink, never the error colour.
func _say(text: String) -> void:
    status_label.text = text
    status_label.add_theme_color_override("font_color", INK)

func _undo() -> void:
    if history.is_empty():
        return
    _store_entries(history.pop_back())
    HintLog.reset_pending()
    _save()
    _refresh()

func _restart() -> void:
    history.clear()
    HintLog.reset_pending()
    _store_entries(Rules.blank(level))
    _save()
    _refresh()
    motion.stagger_in(cells)

## Today's board. Opening it keeps the journey level; "Back to my boards" returns to it.
## Today's entries are kept in memory for the day (not saved between launches).
func _toggle_daily() -> void:
    if daily_session:
        _save_daily(false)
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
            daily_entries = _restored_daily_entries(today, daily_index)
        _save_daily(true)
    _load_level()

## Today's board survives closing the app (G7). The saved copy is used only for the same
## date and board index, and only after the game's own validation; otherwise the board starts fresh.
func _restored_daily_entries(date: String, index: int) -> Array:
    var saved: Dictionary = DailyBoard.state_for(date)
    if not saved.is_empty() and int(saved.get("level", -1)) == index:
        var valid: Dictionary = Progress.validated(saved)
        if int(valid["level"]) == index:
            return valid["entries"]
    return Rules.blank(Factory.make(index))

## The daily copy in the journey's save shape; the journey's own unlocked count is kept.
func _daily_state() -> Dictionary:
    return {"version": Progress.VERSION, "level": daily_index,
        "unlocked": int(state["unlocked"]), "entries": daily_entries.duplicate()}

func _save_daily(open: bool) -> void:
    if daily_date == "":
        return
    if not DailyBoard.save(daily_date, open, _daily_state()):
        push_warning(TITLE + " could not save today's board locally.")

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
    var board: int = int(state["level"]) + 1
    if Chapters.is_last_in_chapter(board, Factory.COUNT):
        var done: String = tr("Chapter complete: %s.") % Chapters.name_of(board)
        line = done if line == "" else line + " " + done
    return line

## "Badges: ...  •  N more boards to the ... badge." for the level heading.
## Boards solved in the journey: each solve unlocks the next, so unlocked - 1, plus the final
## board when it is open and complete (it unlocks nothing).
func _journey_solved() -> int:
    var solved: int = int(state["unlocked"]) - 1
    if int(state["level"]) == Factory.COUNT - 1 and Rules.complete(Factory.make(Factory.COUNT - 1), state["entries"]):
        solved += 1
    return solved

func _journey_text() -> String:
    var parts: PackedStringArray = []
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
    motion.slide_swap(board_holder, 1)

func _previous() -> void:
    if daily_session or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(board_holder, -1)

## Ripple-rooms border widths [left, top, right, bottom]: 3 px where a room ends
## (another room or the board edge), 1 px between squares of the same room.
func _room_edges(index: int) -> Array:
    var map: Array = Rules.room_map(level)
    var room: int = int(map[index])
    var row: int = int(index / 4)
    var col: int = index % 4
    var widths: Array = []
    for other in [index - 1 if col > 0 else -1, index - 4 if row > 0 else -1,
            index + 1 if col < 3 else -1, index + 4 if row < 3 else -1]:
        widths.append(1 if other >= 0 and int(map[int(other)]) == room else 3)
    return widths

## Board content on screen that is not UI text: the current board's name (QA Z4).
func localization_exempt() -> Array:
    var board_name: String = str(level.get("name", ""))
    return [] if board_name == "" else [board_name]

func _lookup_fixed(index: int) -> bool:
    return int(Rules.blank(level)[index]) != 0

func _cell_caption(index: int, value: int) -> String:
    var region: int = 0
    var size: int = 0
    for i in range(level["rooms"].size()):
        if level["rooms"][i].has(index):
            region = i
            size = level["rooms"][i].size()
            break
    var digit: String = str(value) if value > 0 else "·"
    if _lookup_fixed(index):
        digit = str(value) + " " + tr("fixed")
    return digit + "\n" + char(65 + region) + str(size)

func _cell_colors(index: int) -> Array:
    var palette: Array = [Color("#D3E8F7"), Color("#FBF4E3"),
        Color("#BFDDF2"), Color("#F4E4C1"), Color("#E0ECF6")]
    for i in range(level["rooms"].size()):
        if level["rooms"][i].has(index):
            return [palette[i % palette.size()], INK]
    return [SOFT if _lookup_fixed(index) else WHITE, INK]

func _refresh() -> void:
    var n: int = int(level["size"])
    if daily_session:
        heading.text = tr("TODAY'S BOARD  •  %s") % str(level["name"])
    else:
        heading.text = tr("PUZZLE %d OF %d  •  %s") % [
            int(state["level"]) + 1, Factory.COUNT, str(level["name"])]
    journey_label.text = _journey_text()
    chapter_label.visible = not daily_session
    chapter_label.text = "" if daily_session else Chapters.line(int(state["level"]) + 1, Factory.COUNT)
    house_label.visible = not daily_session
    house_label.text = "" if daily_session else Chapters.house_line(_journey_solved(), Factory.COUNT)
    var filled: int = 0
    var clash_cells: Array = Rules.conflict_cells(level, _entries())
    var reach: Array = []
    var selected_value: int = 0
    if selected >= 0:
        selected_value = int(_entries()[selected])
    if selected >= 0 and selected_value > 0:
        reach = Rules.reach_cells(selected, selected_value)
    for index in range(cells.size()):
        var value: int = int(_entries()[index])
        if value != 0:
            filled += 1
        var item: Button = cells[index]
        var fixed: bool = _lookup_fixed(index)
        var clashing: bool = clash_cells.has(index)
        item.disabled = fixed
        item.text = _cell_caption(index, value)
        if clashing:
            item.text = "! " + item.text
        var in_reach: bool = reach.has(index)
        if in_reach:
            item.text += " ~"
        var colors: Array = _cell_colors(index)
        var edges: Array = _room_edges(index)
        _style(item, colors[0], colors[1], index == selected, false, fixed, edges, clashing)
        item.accessibility_name = tr("Row %d, column %d, %s %s") % [
            int(index / n) + 1, index % n + 1,
            tr("fixed") if fixed else tr("editable"), item.text.replace("\n", " ")]
        if clashing:
            item.accessibility_name += ", " + tr("clash")
        if in_reach:
            item.accessibility_name += ", " + tr("in reach")
        item.accessibility_description = tr("Tap to select, then use keypad")
    progress_label.text = tr("%d of 16 cells decided") % filled
    var room_name: String = ""
    for i in range(level["rooms"].size()):
        if level["rooms"][i].has(selected):
            room_name = tr("%s, %d squares") % [char(65 + i), level["rooms"][i].size()]
    info_label.text = tr("Selected r%dc%d: room %s. A repeated k needs k spaces in the same row or column.") % [
        int(selected / 4) + 1, selected % 4 + 1, room_name]
    if not reach.is_empty():
        info_label.text += " " + tr("A %d here keeps other %ds out of the squares marked ~.") % [selected_value, selected_value]
    if _coach_active():
        info_label.text = Coach.text(coach_step) + " " + info_label.text
    var status_text: String = Rules.status(level, _entries())
    var solved: bool = Rules.complete(level, _entries())
    var clash: bool = Rules.conflicts(level, _entries())
    if solved:
        if solve_message != "":
            status_text += " " + solve_message
        if HintLog.used(_hint_key()) > 0:
            status_text += " " + HintLog.solved_note(_hint_key())
    status_label.text = status_text
    status_label.add_theme_color_override("font_color", SUCCESS if solved else (ERROR if clash else INK))
    daily_button.text = "Back to my boards" if daily_session else "Today's board"
    daily_button.accessibility_name = daily_button.text
    daily_label.text = Daily.status_text(Daily.today())
    hint_button.disabled = solved
    undo_button.disabled = history.is_empty()
    next_button.disabled = daily_session or not Progress.can_advance(state)
    prev_button.disabled = daily_session or int(state["level"]) == 0

func _load_settings() -> void:
    reduced_motion = false
    coach_step = 0
    if not FileAccess.file_exists(SETTINGS_PATH):
        return
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        return
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return
    var saved: Variant = parser.data.get("reduced_motion", false)
    if typeof(saved) == TYPE_BOOL:
        reduced_motion = saved
    var coach_done: Variant = parser.data.get("coach_done", false)
    if typeof(coach_done) == TYPE_BOOL and coach_done:
        coach_step = Coach.DONE

func _save_settings() -> void:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning(TITLE + " could not save settings locally.")
        return
    file.store_string(JSON.stringify({"reduced_motion": reduced_motion, "coach_done": coach_step >= Coach.DONE}))
    file.close()

func _set_reduced_motion(on: bool) -> void:
    reduced_motion = on
    motion.reduced_motion = on
    _save_settings()
    if reduce_check != null and reduce_check.button_pressed != on:
        reduce_check.button_pressed = on

func _save() -> void:
    if not Progress.save(state):
        push_warning(TITLE + " could not save progress locally.")
    if daily_session:
        _save_daily(true)

func _share() -> void:
    var message: String = tr("%s: can you solve puzzle %d?") % [TITLE, int(state["level"]) + 1]
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    status_label.text = tr("Challenge text prepared. Clipboard access may vary.")
