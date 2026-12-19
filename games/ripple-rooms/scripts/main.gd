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
const RoomWalls = preload("res://scripts/room_walls.gd")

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
const WALL_SOFT: Color = Color("#B9C6D3")
## ink_muted: secondary captions, the progress count, helper and footnote lines.
const MUTED: Color = Color("#3E5E7A")
const CELL_SIDE: int = 76
## The board card's ink frame is the outer wall of the board; its corner radius is the
## card's outer radius, and the corner squares use the inner radius so they meet the frame.
const BOARD_WALL: int = 5
const BOARD_RADIUS: int = 12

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
var board_card: PanelContainer
var serif: SystemFont
var heading: Label
var status_label: Label
var progress_label: Label
var info_label: Label
var undo_button: Button
var hint_button: Button
var next_button: Button
var prev_button: Button
var chapter_label: Label
var house_label: Label
var daily_button: Button
var daily_label: Label
var help_label: Label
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
    motion.watch_buttons(self)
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
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    return item

## corners: [top-left, top-right, bottom-right, bottom-left] radii for a board square.
## A square has no border of its own: its walls (and any clash or selection frame) are drawn by
## its RoomWalls overlay, so its box only fills and rounds the board's outer corners.
## Other buttons keep the 1 px rule.
func _style(item: Button, background: Color, foreground: Color, active: bool = false, raised: bool = false, given: bool = false, corners: Array = []) -> void:
    var square: bool = corners.size() == 4
    var normal := StyleBoxFlat.new()
    normal.bg_color = background
    if not square:
        normal.border_color = ACCENT if active else INK
        normal.set_border_width_all(1)
    _round(normal, corners, 12)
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
    _round(focus, corners, 12)
    item.add_theme_stylebox_override("focus", focus)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, foreground)

func _round(box: StyleBoxFlat, corners: Array, radius: int) -> void:
    if corners.size() == 4:
        box.corner_radius_top_left = int(corners[0])
        box.corner_radius_top_right = int(corners[1])
        box.corner_radius_bottom_right = int(corners[2])
        box.corner_radius_bottom_left = int(corners[3])
    else:
        box.set_corner_radius_all(radius)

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

## Quieter controls: Undo, Erase, Restart and Hint use an outline on the page colour; the
## navigation row and Copy use text only (text_only). Still 48 px tall, with the same focus ring.
func _quiet_button(value: String, callback: Callable, text_only: bool = false, foreground: Color = INK, tonal: bool = false) -> Button:
    var item := Button.new()
    item.text = value
    item.accessibility_name = tr(value)
    item.custom_minimum_size = Vector2(0, 48)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    var normal := StyleBoxFlat.new()
    normal.set_corner_radius_all(12)
    if text_only:
        normal.bg_color = Color(SOFT, 0.0)
    else:
        # Undo is the one tonal utility button (soft fill); the other utilities stay outlines.
        normal.bg_color = SOFT if tonal else PAPER
        normal.border_color = RULE
        normal.set_border_width_all(1)
    var hover: StyleBoxFlat = normal.duplicate()
    hover.bg_color = SOFT.lightened(0.06) if tonal else Color(SOFT, 0.5)
    var pressed: StyleBoxFlat = normal.duplicate()
    pressed.bg_color = SOFT.darkened(0.08) if tonal else SOFT
    item.add_theme_stylebox_override("normal", normal)
    item.add_theme_stylebox_override("hover", hover)
    item.add_theme_stylebox_override("pressed", pressed)
    item.add_theme_stylebox_override("disabled", normal)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = SECONDARY
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    item.add_theme_stylebox_override("focus", focus)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
        item.add_theme_color_override(mode, foreground)
    item.add_theme_color_override("font_disabled_color", MUTED)
    item.pressed.connect(callback)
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
    column.add_child(_label("RIPPLE ROOMS / DISTANCE", 16, ACCENT))
    serif = SystemFont.new()
    serif.font_names = PackedStringArray(["Georgia", "Noto Serif", "serif"]) # z4: not ui
    var title := _label("Every number leaves space.", 28)
    title.add_theme_font_override("font", serif)
    column.add_child(title)
    column.add_child(_label("Each room holds the numbers 1 up to its size. Two equal numbers in a row or column need at least as many squares between them as the number itself.", 16))
    heading = _label("", 16)
    column.add_child(heading)
    chapter_label = _label("", 16, MUTED)
    column.add_child(chapter_label)
    # The house plan line (main): how many of the journey's boards are solved, under the chapter line.
    house_label = _label("", 16, SECONDARY)
    column.add_child(house_label)
    var centered := CenterContainer.new()
    centered.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(centered)
    board_holder = centered
    # The board is a card: its ink frame is the board's outer wall, with depth from a shadow.
    board_card = PanelContainer.new()
    var card := StyleBoxFlat.new()
    card.bg_color = CREAM
    card.border_color = INK
    card.set_border_width_all(BOARD_WALL)
    card.set_corner_radius_all(BOARD_RADIUS)
    card.set_content_margin_all(0)
    card.shadow_color = Color(INK, 0.22)
    card.shadow_size = 10
    card.shadow_offset = Vector2(0, 5)
    board_card.add_theme_stylebox_override("panel", card)
    centered.add_child(board_card)
    grid = GridContainer.new()
    # No gap between squares: rooms are separated by their walls (floor plan), not by space.
    grid.add_theme_constant_override("h_separation", 0)
    grid.add_theme_constant_override("v_separation", 0)
    board_card.add_child(grid)
    progress_label = _label("", 16, MUTED)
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
    # The how-to line is for board 1 only; later boards show just the board and its status.
    help_label = _label(tr("Tap a square, then a number. Each room shows its letter in its top-left square; there is no timer."), 16, MUTED)
    column.add_child(help_label)
    # Secondary actions: one compact outline row, quieter than the keypad above it.
    var actions := _row()
    undo_button = _quiet_button("Undo", _undo, false, INK, true)
    actions.add_child(undo_button)
    actions.add_child(_quiet_button("Erase", _enter.bind(0)))
    hint_button = _quiet_button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to fill in one number.")
    actions.add_child(hint_button)
    actions.add_child(_quiet_button("Restart", _restart))
    column.add_child(actions)
    # Navigation: text-only, so it reads as moving between boards, not as more entries.
    var nav := _row()
    prev_button = _quiet_button("Previous", _previous, true)
    next_button = _quiet_button("Next puzzle", _next, true, ACCENT)
    daily_button = _quiet_button("Today's board", _toggle_daily, true)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    nav.add_child(prev_button)
    nav.add_child(next_button)
    nav.add_child(daily_button)
    column.add_child(nav)
    daily_label = _label("", 16, MUTED)
    column.add_child(daily_label)
    column.add_child(_quiet_button("Copy this challenge", _share, true))
    reduce_check = CheckButton.new()
    reduce_check.text = "Reduce motion"
    reduce_check.custom_minimum_size = Vector2(0, 48)
    reduce_check.add_theme_font_size_override("font_size", 16)
    reduce_check.add_theme_color_override("font_color", INK)
    reduce_check.add_theme_color_override("font_focus_color", INK)
    reduce_check.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_check.button_pressed = reduced_motion
    reduce_check.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_check)
    column.add_child(_label("No timer, no account, no ads. Your progress stays on this device. Sends anonymous usage statistics (you can switch this off).", 16, MUTED))

func _add_cell(index: int) -> void:
    var item := Button.new()
    item.custom_minimum_size = Vector2(CELL_SIDE, CELL_SIDE)
    # Long captions (translated "fixed") wrap inside the square instead of widening the board (QA Z4).
    item.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
    item.add_theme_font_size_override("font_size", 17)
    item.focus_mode = Control.FOCUS_ALL
    item.pressed.connect(_tap.bind(index))
    # The room letter sits in the room's first square (reading order), top-left, and is shown only there.
    var letter := Label.new()
    letter.name = "RoomLetter"
    letter.add_theme_font_size_override("font_size", 16)
    letter.add_theme_color_override("font_color", INK)
    letter.add_theme_color_override("font_focus_color", INK)
    letter.add_theme_color_override("font_hover_pressed_color", INK)
    letter.position = Vector2(10, 8)  # inside the 3 px wall and the 12 px corner, never on a border
    letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
    letter.visible = false
    item.add_child(letter)
    # The walls and the selection frame are drawn over the square (drawn after the letter).
    var walls: Control = RoomWalls.new()
    walls.name = "RoomWalls"
    walls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    item.add_child(walls)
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
        help_label.visible = not daily_session and int(state["level"]) == 0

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
    status_label.visible = text != ""
    status_label.add_theme_color_override("font_color", INK)
    status_label.add_theme_color_override("font_focus_color", INK)
    status_label.add_theme_color_override("font_hover_pressed_color", INK)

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

## Boards solved in the journey: each solve unlocks the next, so unlocked - 1, plus the final
## board when it is open and complete (it unlocks nothing).
func _journey_solved() -> int:
    var solved: int = int(state["unlocked"]) - 1
    if int(state["level"]) == Factory.COUNT - 1 and Rules.complete(Factory.make(Factory.COUNT - 1), state["entries"]):
        solved += 1
    return solved

## One muted meta line under the heading: the chapter (journey boards only), then the badges
## earned and the next goal, e.g. "Chapter 1 of 13 · Kindling Hour  •  10 more boards to the First Ten badge."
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
    motion.slide_swap(board_holder, 1)

func _previous() -> void:
    if daily_session or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(board_holder, -1)

## Room edges per side [left, top, right, bottom] for the square's RoomWalls overlay:
## 2 where the neighbour is another room (a 5 px wall), 1 where it is the same room
## (a thin line), 0 on the board edge (the board card draws that wall).
func _room_edges(index: int) -> Array:
    var map: Array = Rules.room_map(level)
    var room: int = int(map[index])
    var row: int = int(index / 4)
    var col: int = index % 4
    var sides: Array = []
    for other in [index - 1 if col > 0 else -1, index - 4 if row > 0 else -1,
            index + 1 if col < 3 else -1, index + 4 if row < 3 else -1]:
        if other < 0:
            sides.append(0)
        elif int(map[int(other)]) == room:
            sides.append(1)
        else:
            sides.append(2)
    return sides

## Only the board's four outer corners are rounded, at the card's inner radius.
func _cell_corners(index: int) -> Array:
    var n: int = int(level["size"])
    var row: int = int(index / n)
    var col: int = index % n
    var inner: int = BOARD_RADIUS - BOARD_WALL
    return [
        inner if row == 0 and col == 0 else 0,
        inner if row == 0 and col == n - 1 else 0,
        inner if row == n - 1 and col == n - 1 else 0,
        inner if row == n - 1 and col == 0 else 0]

## Board content on screen that is not UI text: the current board's name (QA Z4).
func localization_exempt() -> Array:
    var board_name: String = str(level.get("name", ""))
    return [] if board_name == "" else [board_name]

func _lookup_fixed(index: int) -> bool:
    return int(Rules.blank(level)[index]) != 0

## The cell shows only its digit (a dot when empty). Rooms are read from the walls.
func _cell_caption(index: int, value: int) -> String:
    return str(value) if value > 0 else ""

## True for the first square (reading order) of its room: the square that carries the room letter.
func _is_room_head(index: int) -> bool:
    for room in level["rooms"]:
        if (room as Array).has(index):
            return int((room as Array).min()) == index
    return false

## Letter of the room that holds a square (A, B, ...), for screen readers and the inspector.
func _room_letter(index: int) -> String:
    for i in range(level["rooms"].size()):
        if level["rooms"][i].has(index):
            return Rules.room_letter(level, i)
    return "?"

var _bold_font: FontVariation = null

## Givens get a bold numeral: the default font, embolden only, no font file.
func _given_font() -> FontVariation:
    if _bold_font == null:
        _bold_font = FontVariation.new()
        _bold_font.base_font = get_theme_font(&"font")
        _bold_font.variation_embolden = 0.6
    return _bold_font

func _cell_colors(index: int) -> Array:
    var palette: Array = [Color("#D3E8F7"), Color("#FBF4E3"),
        Color("#BFDDF2"), Color("#F4E4C1"), Color("#E0ECF6")]
    var ranks: Array = Rules.room_letter_ranks(level)
    for i in range(level["rooms"].size()):
        if level["rooms"][i].has(index):
            return [palette[int(ranks[i]) % palette.size()], INK]
    return [SOFT if _lookup_fixed(index) else WHITE, INK]

func _refresh() -> void:
    var n: int = int(level["size"])
    if daily_session:
        heading.text = tr("TODAY'S BOARD  •  %s") % str(level["name"])
    else:
        heading.text = tr("PUZZLE %d OF %d  •  %s") % [
            int(state["level"]) + 1, Factory.COUNT, str(level["name"])]
    chapter_label.text = _meta_text()
    house_label.visible = not daily_session
    house_label.text = "" if daily_session else Chapters.house_line(_journey_solved(), Factory.COUNT)
    # The coach already teaches tapping; the help line waits until it is done.
    help_label.visible = not daily_session and int(state["level"]) == 0 and not _coach_active()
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
        _style(item, colors[0], colors[1], false, false, fixed, _cell_corners(index))
        # The walls, the selection frame and the clash frame are drawn by the square's overlay.
        var walls := item.get_node("RoomWalls") as Control
        walls.call("show_walls", _room_edges(index), index == selected, INK, WALL_SOFT, ACCENT, clashing, ERROR)
        var letter := item.get_node("RoomLetter") as Label
        letter.visible = _is_room_head(index)
        letter.text = _room_letter(index)
        if fixed:
            item.add_theme_font_override("font", _given_font())
        else:
            item.remove_theme_font_override("font")
        # Accessible name keeps main's structure: position, given or editable, value, room, then clash and reach.
        var value_text: String = str(value) if value > 0 else tr("empty")
        item.accessibility_name = tr("Row %d, column %d, %s %s") % [
            int(index / n) + 1, index % n + 1,
            tr("fixed") if fixed else tr("editable"),
            value_text + ", " + tr("room %s") % _room_letter(index)]
        if clashing:
            item.accessibility_name += ", " + tr("clash")
        if in_reach:
            item.accessibility_name += ", " + tr("in reach")
        item.accessibility_description = tr("Tap to select, then use keypad")
    progress_label.text = tr("%d of 16 cells decided") % filled
    var room_text: String = ""
    for i in range(level["rooms"].size()):
        if level["rooms"][i].has(selected):
            room_text = tr("This square is in room %s, which has %d squares.") % [Rules.room_letter(level, i), level["rooms"][i].size()]
    info_label.text = room_text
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
    # An ordinary board has no status text; hide the empty line so it takes no space.
    status_label.visible = status_text != ""
    status_label.add_theme_color_override("font_color", SUCCESS if solved else (ERROR if clash else INK))
    status_label.add_theme_color_override("font_focus_color", SUCCESS if solved else (ERROR if clash else INK))
    status_label.add_theme_color_override("font_hover_pressed_color", SUCCESS if solved else (ERROR if clash else INK))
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
    status_label.visible = true
