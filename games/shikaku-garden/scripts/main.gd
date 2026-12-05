extends Control
## Shikaku Garden: one tap for each opposite corner of the intended rectangle.

const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rectangle_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const GardenMap = preload("res://scripts/garden_map.gd")
const GardenThumb = preload("res://scripts/garden_thumb.gd")

const SETTINGS_PATH: String = "user://settings.json"
const HISTORY_LIMIT: int = 64
const OUTER_STROKE: int = 3
const PAPER = Color("#F7F7EF")
const INK = Color("#293C36")
const MUTED = Color("#54665E")
const GREEN = Color("#277A65")
const ACCENT_HOVER = Color("#185C4B")
const PALE = Color("#E5EDDC")
const SURFACE_ALT_HOVER = Color("#D5E1CE")
const SURFACE_ALT_PRESSED = Color("#C4D6BA")
const WHITE = Color("#FFFFFF")
const GRID_STROKE = Color("#BDCFC1")
const SUCCESS = Color("#2D6A4F")
const ERROR = Color("#9E3E40")
const GLOW = Color("#FFF1B8")
const COLORS: Array = [
    Color("#D1E6CA"), Color("#F0D4AC"), Color("#D2E3ED"), Color("#ECD4D8"),
    Color("#DCCBEA"), Color("#F0E6B5"), Color("#C6E7DF"), Color("#E2DBCF")
]

var state: Dictionary = {}
var puzzle: Dictionary = {}
var starting_cell: int = -1
var cell_buttons: Array = []
var grid: GridContainer
var board_box: CenterContainer
var heading: Label
var status: Label
var progress_label: Label
var next_button: Button
var prev_button: Button
var undo_button: Button
var hint_button: Button
var restart_button: Button
var reduce_toggle: CheckButton
var badge_label: Label
var chapter_label: Label
var daily_button: Button
var daily_label: Label
var map_button: Button
var map_overlay: ColorRect
var map_chapter_title: Label
var map_grid: GridContainer
var map_prev_chapter: Button
var map_next_chapter: Button
## Chapter shown by the garden map. Browsing it never changes the saved journey.
var map_chapter: int = 0
var motion := Motion.new()
## The saved journey while today's board is open (empty otherwise). The journey is never
## written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
## Snapshots before each change on the open board, so Undo returns the exact state.
var history: Array = []
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note: String = ""


func _ready() -> void:
    state = Progress.load_saved()
    motion.reduced_motion = _load_reduced_motion()
    var linked: int = _linked_level()
    if linked >= 0:
        Progress.change_level(state, linked)
    _build_view()
    _load_puzzle()
    # A player who closed the app mid-daily comes back to today's board (G7).
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()


func _linked_level() -> int:
    if not OS.has_feature("web"):
        return -1
    var search: Variant = JavaScriptBridge.eval("window.location.search", true)
    if typeof(search) != TYPE_STRING:
        return -1
    for pair in str(search).trim_prefix("?").split("&"):
        var entry: PackedStringArray = pair.split("=")
        if entry.size() == 2 and entry[0] == "level" and entry[1].is_valid_int():
            var index: int = int(entry[1]) - 1
            if index >= 0 and index < Factory.COUNT:
                return index
    return -1


## Board content on screen that is not UI text: the current garden's name (QA Z4).
func localization_exempt() -> Array:
    var garden_name: String = str(puzzle.get("name", ""))
    return [] if garden_name == "" else [garden_name]


func _label(message: String, font_size: int, color: Color = INK, center: bool = false) -> Label:
    var item := Label.new()
    item.text = message
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", font_size)
    item.add_theme_color_override("font_color", color)
    if center:
        item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    return item


func _button(message: String, callback: Callable, primary: bool = false) -> Button:
    var button := Button.new()
    button.text = message
    button.accessibility_name = tr(message)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.custom_minimum_size = Vector2(0, 54)
    button.add_theme_font_size_override("font_size", 16)
    var regular := StyleBoxFlat.new()
    regular.bg_color = GREEN if primary else PALE
    regular.set_corner_radius_all(12)
    regular.content_margin_left = 7
    regular.content_margin_right = 7
    regular.shadow_size = 2
    regular.shadow_color = Color(0, 0, 0, 0.12)
    regular.shadow_offset = Vector2(0, 1)
    button.add_theme_stylebox_override("normal", regular)
    var hover: StyleBoxFlat = regular.duplicate()
    hover.bg_color = ACCENT_HOVER if primary else SURFACE_ALT_HOVER
    button.add_theme_stylebox_override("hover", hover)
    var pressed: StyleBoxFlat = regular.duplicate()
    pressed.bg_color = ACCENT_HOVER if primary else SURFACE_ALT_PRESSED
    pressed.shadow_size = 0
    button.add_theme_stylebox_override("pressed", pressed)
    var disabled: StyleBoxFlat = regular.duplicate()
    disabled.bg_color = Color(PALE.r, PALE.g, PALE.b, 0.55)
    disabled.shadow_size = 0
    button.add_theme_stylebox_override("disabled", disabled)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = GREEN
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    button.add_theme_stylebox_override("focus", focus)
    button.add_theme_color_override("font_color", WHITE if primary else INK)
    button.add_theme_color_override("font_hover_color", WHITE if primary else INK)
    button.add_theme_color_override("font_pressed_color", WHITE if primary else INK)
    button.add_theme_color_override("font_disabled_color", MUTED)
    button.pressed.connect(callback)
    return button


func _row() -> HBoxContainer:
    var value := HBoxContainer.new()
    value.add_theme_constant_override("separation", 8)
    return value


func _build_view() -> void:
    var bg := ColorRect.new()
    bg.color = PAPER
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
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for setting in [["margin_left", 18], ["margin_right", 18],
            ["margin_top", 22], ["margin_bottom", 22]]:
        margin.add_theme_constant_override(setting[0], setting[1])
    scroll.add_child(margin)

    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)

    column.add_child(_label("SHIKAKU GARDEN   /   A QUIET LOGIC PUZZLE", 16, GREEN))
    column.add_child(_label("Make room for every number.", 27))
    column.add_child(_label("Select two opposite corners. Each rectangle must contain exactly one number, equal to its area.", 16, MUTED))

    heading = _label("", 16, INK)
    column.add_child(heading)
    chapter_label = _label("", 16, MUTED)
    column.add_child(chapter_label)
    badge_label = _label("", 16, MUTED)
    column.add_child(badge_label)

    board_box = CenterContainer.new()
    board_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(board_box)

    grid = GridContainer.new()
    grid.add_theme_constant_override("h_separation", 4)
    grid.add_theme_constant_override("v_separation", 4)
    board_box.add_child(grid)

    progress_label = _label("", 16, INK, true)
    column.add_child(progress_label)
    status = _label("", 16, MUTED, true)
    column.add_child(status)

    var actions := _row()
    undo_button = _button("Undo", _undo)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to place one rectangle.")
    restart_button = _button("Restart", _restart)
    actions.add_child(undo_button)
    actions.add_child(hint_button)
    actions.add_child(restart_button)
    column.add_child(actions)

    var navigate := _row()
    prev_button = _button("Previous", _previous)
    next_button = _button("Next garden", _next, true)
    navigate.add_child(prev_button)
    navigate.add_child(next_button)
    column.add_child(navigate)

    map_button = _button("Garden map", _open_map)
    map_button.accessibility_description = tr("Choose any unlocked garden in this chapter.")
    column.add_child(map_button)

    daily_button = _button("Today's board", _toggle_daily)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    column.add_child(daily_button)
    daily_label = _label("", 16, MUTED)
    column.add_child(daily_label)

    column.add_child(_button("Copy this challenge", _share))

    reduce_toggle = CheckButton.new()
    reduce_toggle.text = "Reduce motion"
    reduce_toggle.accessibility_name = tr("Reduce motion")
    reduce_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_toggle.add_theme_font_size_override("font_size", 16)
    reduce_toggle.add_theme_color_override("font_color", INK)
    reduce_toggle.set_pressed_no_signal(motion.reduced_motion)
    reduce_toggle.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_toggle)

    column.add_child(_label("No clock, no guessing: make rectangles that do not overlap. Undo is always available.", 16, MUTED))

    _build_map()


## The garden map sits above the board, so its own controls get the taps while it is open.
func _build_map() -> void:
    map_overlay = ColorRect.new()
    map_overlay.color = PAPER
    map_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    map_overlay.visible = false
    add_child(map_overlay)
    map_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    map_overlay.add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)

    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for setting in [["margin_left", 18], ["margin_right", 18],
            ["margin_top", 22], ["margin_bottom", 22]]:
        margin.add_theme_constant_override(setting[0], setting[1])
    scroll.add_child(margin)

    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)

    column.add_child(_label("Garden map", 27))
    map_chapter_title = _label("", 16, GREEN)
    column.add_child(map_chapter_title)
    column.add_child(_label("Finish a garden to open the next one. Browsing does not change your place.", 16, MUTED))

    var chapters := _row()
    map_prev_chapter = _button("Previous chapter", _map_previous_chapter)
    map_next_chapter = _button("Next chapter", _map_next_chapter)
    chapters.add_child(map_prev_chapter)
    chapters.add_child(map_next_chapter)
    column.add_child(chapters)

    map_grid = GridContainer.new()
    map_grid.columns = 4
    map_grid.add_theme_constant_override("h_separation", 8)
    map_grid.add_theme_constant_override("v_separation", 8)
    column.add_child(map_grid)

    column.add_child(_button("Close", _close_map, true))


func _open_map() -> void:
    if _in_daily():
        return
    map_chapter = Chapters.index_of(int(state["level"]) + 1)
    _refresh_map()
    map_overlay.visible = true
    for tile in map_grid.get_children():
        if tile.get_meta("current", false):
            (tile as Button).grab_focus()
            return
    if not map_prev_chapter.disabled:
        map_prev_chapter.grab_focus()
    else:
        map_next_chapter.grab_focus()


## Closing changes nothing. Focus returns to the control that opened it, unless a garden was chosen.
func _close_map(focus_target: Control = null) -> void:
    map_overlay.visible = false
    var target: Control = focus_target if focus_target != null else map_button
    target.grab_focus()


func _map_previous_chapter() -> void:
    map_chapter = GardenMap.clamp_chapter(map_chapter - 1, Factory.COUNT)
    _refresh_map()


func _map_next_chapter() -> void:
    map_chapter = GardenMap.clamp_chapter(map_chapter + 1, Factory.COUNT)
    _refresh_map()


func _refresh_map() -> void:
    map_chapter = GardenMap.clamp_chapter(map_chapter, Factory.COUNT)
    map_chapter_title.text = Chapters.line(map_chapter * Chapters.SIZE + 1, Factory.COUNT)
    map_prev_chapter.disabled = map_chapter == 0
    map_next_chapter.disabled = map_chapter >= GardenMap.chapter_count(Factory.COUNT) - 1
    for child in map_grid.get_children():
        map_grid.remove_child(child)
        child.queue_free()
    var level: int = int(state["level"])
    var unlocked: int = int(state["unlocked"])
    var complete: bool = Rules.complete(puzzle, state["rectangles"])
    for tile in GardenMap.chapter_tiles(map_chapter, Factory.COUNT, unlocked, level, complete):
        var index: int = int(tile["index"])
        var current: bool = tile["state"] == "current"
        var button := _button("%d\n%s" % [int(tile["number"]), str(tile["word"])],
            _choose_garden.bind(index), current)
        button.custom_minimum_size = GardenThumb.TILE_SIZE
        button.accessibility_name = tr("Garden %d, %s") % [int(tile["number"]), str(tile["word"])]
        button.disabled = not GardenMap.can_enter(index, unlocked)
        button.set_meta("current", current)
        if tile["state"] == "solved":
            GardenThumb.attach(button, index, int(tile["number"]), str(tile["word"]), COLORS)
        map_grid.add_child(button)


## Jumps to an unlocked garden. Tapping the garden already on the board only closes the map,
## so a board in progress is not cleared.
func _choose_garden(index: int) -> void:
    if _in_daily() or not GardenMap.can_enter(index, int(state["unlocked"])):
        return
    var old: int = int(state["level"])
    if index != old:
        Progress.change_level(state, index)
        _save()
        _load_puzzle()
        motion.slide_swap(board_box, 1 if index > old else -1)
    _close_map(cell_buttons[0])


func _load_puzzle() -> void:
    puzzle = Factory.make(int(state["level"]))
    starting_cell = -1
    solve_note = ""
    history.clear()
    HintLog.reset_pending()
    for child in grid.get_children():
        grid.remove_child(child)
        child.queue_free()
    cell_buttons.clear()
    var n: int = puzzle["size"]
    grid.columns = n
    var cell_size: int = 70 if n == 4 else (61 if n == 5 else (52 if n == 6 else 50))
    for r in range(n):
        for c in range(n):
            var cell := Button.new()
            cell.custom_minimum_size = Vector2(cell_size, cell_size)
            cell.focus_mode = Control.FOCUS_ALL
            cell.add_theme_font_size_override("font_size", 21 if n <= 5 else 19)
            cell.pressed.connect(_tap_cell.bind(r, c))
            grid.add_child(cell)
            cell_buttons.append(cell)
    _refresh()
    motion.stagger_in(cell_buttons)


func _clue_at(r: int, c: int) -> int:
    for clue in puzzle["clues"]:
        if clue[0] == r and clue[1] == c:
            return clue[2]
    return 0


func _region_index(r: int, c: int) -> int:
    for i in range(state["rectangles"].size()):
        var rect: Array = state["rectangles"][i]
        if r >= rect[0] and r < rect[0] + rect[2] and c >= rect[1] and c < rect[1] + rect[3]:
            return i
    return -1


func _cells_in(rect: Array) -> Array:
    var n: int = puzzle["size"]
    var cells: Array = []
    for r in range(rect[0], rect[0] + rect[2]):
        for c in range(rect[1], rect[1] + rect[3]):
            cells.append(cell_buttons[r * n + c])
    return cells


func _tap_cell(r: int, c: int) -> void:
    if Rules.complete(puzzle, state["rectangles"]):
        status.text = tr("All gardens are filled. Choose Next garden.")
        return
    var n: int = puzzle["size"]
    var index: int = r * n + c
    var cell: Button = cell_buttons[index]
    if starting_cell < 0:
        _remember()
        starting_cell = index
        motion.press(cell)
        _refresh(tr("First corner selected. Choose the opposite corner."))
        return
    if starting_cell == index:
        _remember()
        starting_cell = -1
        motion.press(cell)
        _refresh(tr("Selection cleared."))
        return
    var start: Vector2i = Vector2i(starting_cell % n, starting_cell / n)
    var ending: Vector2i = Vector2i(c, r)
    var rect: Array = Rules.rect_from_corners(start, ending)
    var outcome: Dictionary = _place(rect)
    if outcome["ok"]:
        _show_placed(rect, str(outcome["message"]))
        return
    _refresh(str(outcome["message"]))
    status.add_theme_color_override("font_color", ERROR)
    motion.shake(cell)


## The one placement path: a corner tap pair and a Hint reveal both go through here.
## A rejected rectangle changes nothing. An accepted one is remembered for Undo first.
func _place(rect: Array) -> Dictionary:
    var error: String = Rules.valid_rectangle(puzzle, state["rectangles"], rect)
    if not error.is_empty():
        return {"ok": false, "message": error}
    var was_solved: bool = Rules.complete(puzzle, state["rectangles"])
    _remember()
    var outcome: Dictionary = Rules.place(puzzle, state["rectangles"], rect)
    starting_cell = -1
    if not _in_daily():
        Progress.mark_complete(state, puzzle)
    _save()
    if not was_solved and Rules.complete(puzzle, state["rectangles"]):
        _on_solved()
    return outcome


## A daily board feeds the streak; a journey board feeds the badges. Neither changes the other.
func _on_solved() -> void:
    solve_note = ""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        solve_note = Milestones.record(str(int(state["level"])), Factory.COUNT)
        var garden: int = int(state["level"]) + 1
        if Chapters.is_last_in_chapter(garden, Factory.COUNT):
            var done: String = tr("Chapter complete: %s.") % Chapters.name_of(garden)
            solve_note = done if solve_note == "" else solve_note + " " + done


## Snapshot of everything a move can change, taken before the move.
func _remember() -> void:
    history.append({
        "rectangles": state["rectangles"].duplicate(true),
        "starting": starting_cell,
        "unlocked": int(state["unlocked"]),
    })
    if history.size() > HISTORY_LIMIT:
        history.pop_front()


func _show_placed(rect: Array, message: String) -> void:
    _refresh(message)
    if Rules.complete(puzzle, state["rectangles"]):
        motion.sweep(cell_buttons, GLOW)
        motion.celebrate(self, board_box.get_global_rect().get_center(), [GREEN, SUCCESS, PAPER])
    else:
        motion.sweep(_cells_in(rect), GLOW)


func _hint() -> void:
    var index: int = int(state["level"])
    var hint: Dictionary = Hints.next_hint(puzzle, state["rectangles"], Factory.solution(index))
    var action: String = HintLog.step(_level_key(), str(state["rectangles"]), hint)
    if action == "reveal":
        var outcome: Dictionary = _place(hint["rect"])
        if not outcome["ok"]:
            status.text = str(outcome["message"])
            return
        _show_placed(hint["rect"], str(hint["reveal_text"]))
        (cell_buttons[int(hint["cells"][0])] as Button).grab_focus()
        return
    status.add_theme_color_override("font_color", INK)
    status.text = str(hint["text"])
    if action == "none":
        return
    Feedback.play("tap", self)
    for i in hint["area"]:
        motion.pulse(cell_buttons[int(i)], 0.08)
    (cell_buttons[int(hint["cells"][0])] as Button).grab_focus()


## Returns the board, pending corner and unlocked count to the snapshot taken before the last move.
func _undo() -> void:
    if history.is_empty():
        _refresh(tr("Nothing to undo."))
        return
    var before: Dictionary = history.pop_back()
    var had_corner: bool = starting_cell >= 0
    var removed: Array = []
    if state["rectangles"].size() > before["rectangles"].size():
        removed = state["rectangles"].back()
    state["rectangles"] = before["rectangles"]
    starting_cell = int(before["starting"])
    state["unlocked"] = int(before["unlocked"])
    solve_note = ""
    _save()
    var message: String = tr("Previous step restored.")
    if not removed.is_empty():
        message = tr("Last rectangle removed.")
    elif had_corner and starting_cell < 0:
        message = tr("Corner selection cleared.")
    _refresh(message)
    if not removed.is_empty():
        for cell in _cells_in(removed):
            motion.pop(cell)


func _restart() -> void:
    starting_cell = -1
    state["rectangles"] = []
    history.clear()
    solve_note = ""
    HintLog.reset_pending()
    _save()
    _refresh(tr("Starting again. Try your first rectangle."))
    motion.stagger_in(cell_buttons)


func _next() -> void:
    if _in_daily() or not Progress.can_advance(state):
        return
    Progress.change_level(state, int(state["level"]) + 1)
    _save()
    _load_puzzle()
    motion.slide_swap(board_box, 1)


func _previous() -> void:
    if _in_daily() or int(state["level"]) == 0:
        return
    Progress.change_level(state, int(state["level"]) - 1)
    _save()
    _load_puzzle()
    motion.slide_swap(board_box, -1)


func _in_daily() -> bool:
    return not journey_state.is_empty()


## Key for hint bookkeeping: the journey board number, or today's daily key.
func _level_key() -> String:
    if _in_daily():
        return Daily.level_key(Daily.today())
    return str(int(state["level"]))


## Today's board: remember the journey, then play the shared board in a copy of the
## state. Pressing the same button again returns to the journey board.
func _toggle_daily() -> void:
    if _in_daily():
        _leave_daily()
    else:
        _enter_daily()


func _enter_daily() -> void:
    map_overlay.visible = false
    journey_state = state.duplicate(true)
    state = state.duplicate(true)
    var today: String = Daily.today()
    Progress.change_level(state, Daily.index_for(today, Factory.COUNT))
    state["rectangles"] = _restored_rectangles(today, int(state["level"]))
    _save_daily(true)
    _load_puzzle()

## Today's board survives closing the app (G7). The saved copy is used only for the same
## date and board index, and only after the game's own validation; otherwise the board starts empty.
func _restored_rectangles(date: String, index: int) -> Array:
    var saved: Dictionary = DailyBoard.state_for(date)
    if saved.is_empty() or int(saved.get("level", -1)) != index:
        return []
    var valid: Dictionary = Progress.validated(saved)
    if int(valid["level"]) != index:
        return []
    return valid["rectangles"]

## The daily copy is kept in the journey's save shape; the journey's own unlocked count is kept.
func _save_daily(open: bool) -> void:
    if not DailyBoard.save(Daily.today(), open, state):
        push_warning("Shikaku Garden could not save today's board locally.")


func _leave_daily() -> void:
    _save_daily(false)
    state = journey_state
    journey_state = {}
    _load_puzzle()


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
    daily_button.accessibility_name = caption
    daily_label.text = Daily.status_text(Daily.today())


## Outer edges of a placed bed get a 3 px ink outline; inner edges stay open. The bed
## reads as one shape even where two beds share a colour.
func _outline_bed(style: StyleBoxFlat, rect: Array, r: int, c: int) -> void:
    style.border_color = INK
    style.border_width_top = OUTER_STROKE if r == rect[0] else 0
    style.border_width_bottom = OUTER_STROKE if r == rect[0] + rect[2] - 1 else 0
    style.border_width_left = OUTER_STROKE if c == rect[1] else 0
    style.border_width_right = OUTER_STROKE if c == rect[1] + rect[3] - 1 else 0


func _refresh(message: String = "") -> void:
    var n: int = puzzle["size"]
    if _in_daily():
        heading.text = tr("TODAY'S GARDEN  •  %s  •  %d×%d") % [puzzle["name"], n, n]
    else:
        heading.text = tr("GARDEN %d OF %d  •  %s  •  %d×%d") % [
            int(state["level"]) + 1, Factory.COUNT, puzzle["name"], n, n]
    _refresh_badges()
    _refresh_daily()
    chapter_label.visible = not _in_daily()
    chapter_label.text = "" if _in_daily() else Chapters.line(int(state["level"]) + 1, Factory.COUNT)
    var occupied: int = 0
    for rect in state["rectangles"]:
        occupied += rect[2] * rect[3]
    progress_label.text = tr("%d of %d squares filled  •  %d of %d rectangles") % [
        occupied, n * n, state["rectangles"].size(), puzzle["clues"].size()]
    for r in range(n):
        for c in range(n):
            var index: int = r * n + c
            var cell: Button = cell_buttons[index]
            var region: int = _region_index(r, c)
            var selected: bool = index == starting_cell
            var clue: int = _clue_at(r, c)
            var number: String = str(clue) if clue > 0 else ""
            # The pending first corner carries a dot as well as its green fill and border.
            cell.text = ("%s •" % number).strip_edges() if selected else number
            var cover: String = tr("selected first corner") if selected else (tr("covered") if region >= 0 else tr("uncovered"))
            cell.accessibility_name = tr("Row %d, column %d, %s, %s") % [
                r + 1, c + 1,
                tr("clue %d") % clue if clue > 0 else tr("empty"),
                cover]
            cell.accessibility_description = tr("Select this cell as a rectangle corner.")
            var style := StyleBoxFlat.new()
            style.set_corner_radius_all(7)
            if selected:
                style.bg_color = GREEN
                style.border_color = GREEN
                style.set_border_width_all(3)
            elif region >= 0:
                style.bg_color = COLORS[region % COLORS.size()]
                _outline_bed(style, state["rectangles"][region], r, c)
            else:
                style.bg_color = WHITE
                style.border_color = GRID_STROKE
                style.set_border_width_all(1)
            for state_name in ["normal", "hover", "pressed"]:
                cell.add_theme_stylebox_override(state_name, style)
            var focus := StyleBoxFlat.new()
            focus.bg_color = Color.TRANSPARENT
            focus.border_color = INK
            focus.set_border_width_all(3)
            focus.set_corner_radius_all(7)
            cell.add_theme_stylebox_override("focus", focus)
            cell.add_theme_color_override("font_color", WHITE if selected else INK)
            cell.add_theme_color_override("font_hover_color", WHITE if selected else INK)
            cell.add_theme_color_override("font_pressed_color", WHITE if selected else INK)
    undo_button.disabled = history.is_empty()
    restart_button.disabled = state["rectangles"].is_empty() and starting_cell < 0
    var solved: bool = Rules.complete(puzzle, state["rectangles"])
    hint_button.disabled = solved
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    prev_button.disabled = _in_daily() or int(state["level"]) == 0
    map_button.disabled = _in_daily()
    status.add_theme_color_override("font_color", MUTED)
    if solved:
        status.text = tr("Beautifully done. Every square is covered.")
        for line in [HintLog.solved_note(_level_key()), solve_note]:
            if not str(line).is_empty():
                status.text += " " + str(line)
        status.add_theme_color_override("font_color", SUCCESS)
    elif not message.is_empty():
        status.text = message
    else:
        status.text = tr("Choose the first corner of a rectangle.")


func _save() -> void:
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning("Shikaku Garden could not save locally. The board stays playable.")
    if _in_daily():
        _save_daily(true)


func _load_reduced_motion() -> bool:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return false
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        return false
    var json := JSON.new()
    if json.parse(file.get_as_text()) != OK or typeof(json.data) != TYPE_DICTIONARY:
        return false
    return (json.data as Dictionary).get("reduced_motion", false) == true


func _save_reduced_motion(on: bool) -> void:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Shikaku Garden could not save the motion setting. It applies for this session.")
        return
    file.store_string(JSON.stringify({"reduced_motion": on}))
    file.close()


func _set_reduced_motion(on: bool) -> void:
    motion.reduced_motion = on
    reduce_toggle.set_pressed_no_signal(on)
    _save_reduced_motion(on)


func _share() -> void:
    var message: String = tr("Shikaku Garden: can you divide garden %d into numbered rectangles?") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    status.text = tr("Challenge text prepared; clipboard access depends on browser permissions.")
