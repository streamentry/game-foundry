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

const MODE: String = "battleship-harbor"
const TITLE: String = "Battleship Harbor"
const SETTINGS_PATH: String = "user://settings.json"
## Palette follows DESIGN.md tokens (sampled from the icon's navy chart, coral ships, mint).
const PAPER: Color = Color("#EEF4F6")
const INK: Color = Color("#0B2545")
const INK_MUTED: Color = Color("#3D5A73")
const CHART: Color = Color("#0B2545")
const ACCENT: Color = Color("#1F5F8B")
const SECONDARY: Color = Color("#F2C879")
const SHIP: Color = Color("#F0786F")
const SOFT: Color = Color("#DCE8ED")
const WHITE: Color = Color("#FFFFFF")
const SUCCESS: Color = Color("#2E6F5E")
const ERROR: Color = Color("#B3372F")
const MINT: Color = Color("#6BBFBB")
const BORDER: Color = Color("#6F8799")
const SHADOW: Color = Color(0.04, 0.15, 0.27, 0.22)
const CELL_SIDE: int = 53

var state: Dictionary = {}
var level: Dictionary = {}
var history: Array = []
var selected: int = -1
var cells: Array = []
var top_counts: Array = []
var right_counts: Array = []
var grid: GridContainer
var board_box: Control
var motion := Motion.new()
var reduced_motion: bool = false
var reduce_toggle: CheckButton
var heading: Label
var status_label: Label
var progress_label: Label
var info_label: Label
var undo_button: Button
var hint_button: Button
var next_button: Button
var prev_button: Button
## The saved journey while a daily board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note: String = ""
var chapter_label: Label
var badge_label: Label
var daily_button: Button
var daily_label: Label

func _ready() -> void:
    state = Progress.load_saved()
    var linked: int = _linked_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    reduced_motion = _load_reduced_motion()
    motion.reduced_motion = reduced_motion
    _build_ui()
    _load_level()
    if DailyBoard.was_open(Daily.today()):
        _enter_daily()

func _load_reduced_motion() -> bool:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return false
    var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        return false
    var parser: JSON = JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return false
    var value: Variant = (parser.data as Dictionary).get("reduced_motion", false)
    return typeof(value) == TYPE_BOOL and bool(value)

func _set_reduced_motion(on: bool) -> void:
    reduced_motion = on
    motion.reduced_motion = on
    var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning(TITLE + " could not save the motion setting.")
        return
    file.store_string(JSON.stringify({"reduced_motion": on}))
    file.close()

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
    if center:
        item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    return item

func _style(item: Button, background: Color, foreground: Color, active: bool = false, raised: bool = false, focus_color: Color = INK) -> void:
    var radius: int = 12 if raised else 10
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var box := StyleBoxFlat.new()
        box.bg_color = background
        if mode == "hover":
            box.bg_color = background.lightened(0.08)
        elif mode == "pressed":
            box.bg_color = background.darkened(0.12)
        box.border_color = SECONDARY if active else BORDER
        box.set_border_width_all(3 if active else 1)
        box.set_corner_radius_all(radius)
        if raised and mode != "disabled" and mode != "pressed":
            box.shadow_color = SHADOW
            box.shadow_size = 6 if mode == "hover" else 4
            box.shadow_offset = Vector2(0, 2)
        item.add_theme_stylebox_override(mode, box)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = focus_color
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(radius)
    item.add_theme_stylebox_override("focus", focus)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, foreground)

func _button(value: String, callback: Callable, primary: bool = false) -> Button:
    var item := Button.new()
    item.text = value
    item.accessibility_name = value
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    _style(item, ACCENT if primary else SOFT, WHITE if primary else INK, false, true)
    item.pressed.connect(callback)
    return item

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
    column.add_child(_label("BATTLESHIP HARBOR / FLEET LOGIC", 16, ACCENT))
    column.add_child(_label("Find the hidden fleet.", 28))
    column.add_child(_label("Place one straight 3-cell ship, one 2-cell ship, and one 1-cell ship. Ships cannot touch, even diagonally. Match row/column totals.", 16))
    heading = _label("", 16)
    column.add_child(heading)
    chapter_label = _label("", 16, INK_MUTED)
    column.add_child(chapter_label)
    badge_label = _label("", 16, INK_MUTED)
    column.add_child(badge_label)
    var centered := CenterContainer.new()
    centered.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(centered)
    board_box = PanelContainer.new()
    var chart_frame := StyleBoxFlat.new()
    chart_frame.bg_color = CHART
    chart_frame.set_corner_radius_all(16)
    chart_frame.set_content_margin_all(10)
    chart_frame.shadow_color = SHADOW
    chart_frame.shadow_size = 8
    chart_frame.shadow_offset = Vector2(0, 3)
    board_box.add_theme_stylebox_override("panel", chart_frame)
    centered.add_child(board_box)
    grid = GridContainer.new()
    grid.add_theme_constant_override("h_separation", 4)
    grid.add_theme_constant_override("v_separation", 4)
    board_box.add_child(grid)
    progress_label = _label("", 16)
    column.add_child(progress_label)
    status_label = _label("", 16)
    column.add_child(status_label)
    info_label = _label("", 16, INK)
    column.add_child(info_label)
    if MODE in ["kropki-pairs", "ripple-rooms"]:
        var keypad := GridContainer.new()
        keypad.columns = 4
        keypad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        keypad.add_theme_constant_override("h_separation", 7)
        keypad.add_theme_constant_override("v_separation", 7)
        for digit in range(1, 5):
            keypad.add_child(_button(str(digit), _enter.bind(digit), true))
        column.add_child(keypad)
    column.add_child(_label("Tap a square: ship → water note → empty. Water notes are optional; only the six ship cells need placing to solve.", 16))
    var actions := _row()
    undo_button = _button("Undo", _undo)
    actions.add_child(undo_button)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = "First press shows where to look. Press again to fill in one ship square."
    actions.add_child(hint_button)
    if MODE in ["kropki-pairs", "ripple-rooms"]:
        actions.add_child(_button("Erase", _enter.bind(0)))
    actions.add_child(_button("Restart", _restart))
    column.add_child(actions)
    reduce_toggle = CheckButton.new()
    reduce_toggle.text = "Reduce motion"
    reduce_toggle.accessibility_name = "Reduce motion"
    reduce_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_toggle.add_theme_font_size_override("font_size", 16)
    reduce_toggle.add_theme_color_override("font_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_color", INK)
    reduce_toggle.add_theme_color_override("font_pressed_color", INK)
    reduce_toggle.button_pressed = reduced_motion
    reduce_toggle.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_toggle)
    var nav := _row()
    prev_button = _button("Previous", _previous)
    next_button = _button("Next puzzle", _next, true)
    nav.add_child(prev_button)
    nav.add_child(next_button)
    column.add_child(nav)
    daily_button = _button("Today's board", _toggle_daily)
    daily_button.accessibility_description = "Plays the same board as everyone today. Does not change your progress."
    column.add_child(daily_button)
    daily_label = _label("", 16, INK_MUTED)
    column.add_child(daily_label)
    column.add_child(_button("Copy this challenge", _share))
    column.add_child(_label("No timer, no account, no ads or tracking. Your progress stays on this device.", 16))

func _clue() -> Label:
    var item := _label("", 16, PAPER, true)
    item.custom_minimum_size = Vector2(CELL_SIDE, CELL_SIDE)
    return item

func _add_cell(index: int) -> void:
    var item := Button.new()
    item.custom_minimum_size = Vector2(CELL_SIDE, CELL_SIDE)
    item.add_theme_font_size_override("font_size", 16 if MODE == "battleship-harbor" else (17 if MODE in ["kropki-pairs", "ripple-rooms"] else 21))
    item.focus_mode = Control.FOCUS_ALL
    item.pressed.connect(_tap.bind(index))
    grid.add_child(item)
    cells.append(item)
    if selected < 0 and int(Rules.blank(level)[index]) == 0:
        selected = index

func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    selected = -1
    solve_note = ""
    history.clear()
    HintLog.reset_pending()
    for old in grid.get_children():
        grid.remove_child(old)
        old.queue_free()
    cells.clear()
    top_counts.clear()
    right_counts.clear()
    var n: int = int(level["size"])
    grid.columns = n + 1 if MODE == "battleship-harbor" else n
    if MODE == "battleship-harbor":
        for col in range(n):
            var number: Label = _clue()
            grid.add_child(number)
            top_counts.append(number)
        grid.add_child(_clue())
        for row in range(n):
            for col in range(n):
                _add_cell(row * n + col)
            var label: Label = _clue()
            right_counts.append(label)
            grid.add_child(label)
    else:
        for index in range(n * n):
            _add_cell(index)
    _refresh()
    motion.stagger_in(cells)

func _tap(index: int) -> void:
    if int(Rules.blank(level)[index]) != 0:
        return
    if MODE in ["kropki-pairs", "ripple-rooms"]:
        selected = index
        _refresh()
        return
    motion.press(cells[index])
    var next_value: int = (int(state["entries"][index]) + 1) % 3
    _set_entry(index, next_value)

## The one move path for taps and Hint reveals (undoable, saved, celebrated).
## Returns false when the square is fixed or the move is refused.
func _set_entry(index: int, value: int) -> bool:
    history.append(state["entries"].duplicate())
    if history.size() > 60:
        history.pop_front()
    var was_solved: bool = Rules.complete(level, state["entries"])
    var done_before: Array = _done_groups()
    if not Progress.update(state, index, value):
        history.pop_back()
        return false
    if _in_daily():
        state["unlocked"] = journey_state["unlocked"]   # a daily board never unlocks journey boards
    if not was_solved and Rules.complete(level, state["entries"]):
        _on_solved()
    _save()
    motion.pop(cells[index])
    if Rules.status(level, state["entries"]).to_lower().contains("too many"):
        motion.shake(cells[index])
    if Rules.complete(level, state["entries"]):
        if not was_solved:
            motion.sweep(cells, MINT)
            motion.celebrate(self, board_box.get_global_rect().get_center(), [ACCENT, SUCCESS, WHITE])
    else:
        for group in _done_groups():
            if not done_before.has(group):
                motion.sweep(_group_cells(group), MINT)
    _refresh()
    return true

## Hint: the first press points at a wrong mark or at the line to look at; the second
## press (same board) places one ship square through _set_entry, so Undo works.
func _hint() -> void:
    if Rules.complete(level, state["entries"]):
        return
    var index: int = int(state["level"])
    var solution: Array = Rules.ship_cells(Factory.reference_solution(index))
    var hint: Dictionary = Hints.next_hint(level, state["entries"], solution)
    var action: String = HintLog.step(_level_key(), str(state["entries"]), hint)
    if action == "reveal":
        var cell_index: int = int(hint["cells"][0])
        _set_entry(cell_index, int(hint["value"]))
        if not Rules.complete(level, state["entries"]):
            status_label.text = str(hint["reveal_text"])
            status_label.add_theme_color_override("font_color", ACCENT)
        cells[cell_index].grab_focus()
        return
    for i in hint["area"]:
        motion.pulse(cells[int(i)], 0.08)
    if not hint["cells"].is_empty():
        (cells[int(hint["cells"][0])] as Button).grab_focus()
    if action != "none":
        Feedback.play("tap", self)
    status_label.text = str(hint["text"])
    status_label.add_theme_color_override("font_color", ACCENT)

## Row and column keys ("r0".."r4", "c0".."c4") whose ship count equals the clue.
func _done_groups() -> Array:
    var done: Array = []
    var counts: Dictionary = Rules.counts(state["entries"])
    for i in range(5):
        if int(counts["rows"][i]) == int(level["rows"][i]):
            done.append("r%d" % i)
        if int(counts["cols"][i]) == int(level["cols"][i]):
            done.append("c%d" % i)
    return done

func _group_cells(group: String) -> Array:
    var out: Array = []
    var n: int = int(group.substr(1))
    for k in range(5):
        var index: int = n * 5 + k if group.begins_with("r") else k * 5 + n
        out.append(cells[index])
    return out

func _enter(value: int) -> void:
    if MODE not in ["kropki-pairs", "ripple-rooms"]:
        return
    if selected < 0 or int(state["entries"][selected]) == value:
        return
    history.append(state["entries"].duplicate())
    if history.size() > 60:
        history.pop_front()
    if not Progress.update(state, selected, value):
        history.pop_back()
        return
    _save()
    _refresh()

func _undo() -> void:
    if history.is_empty():
        return
    state["entries"] = history.pop_back()
    HintLog.reset_pending()
    _save()
    _refresh()

func _restart() -> void:
    history.clear()
    HintLog.reset_pending()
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
    motion.slide_swap(board_box, 1)

func _previous() -> void:
    if _in_daily() or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(board_box, -1)

## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved() -> void:
    solve_note = ""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        solve_note = Milestones.record(str(int(state["level"])), Factory.COUNT)
        if Chapters.is_last_in_chapter(int(state["level"]), Factory.COUNT):
            var chapter_note: String = "Chapter complete: %s." % Chapters.name_of(int(state["level"]))
            solve_note = (solve_note + " " + chapter_note) if solve_note != "" else chapter_note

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
    _load_level()
    DailyBoard.save(Daily.today(), true, state)

## Keeps the entries saved for today's board when they pass the journey's own
## validation and belong to this board; otherwise today's board starts fresh.
func _restore_daily_entries(index: int) -> void:
    var saved: Dictionary = DailyBoard.state_for(Daily.today())
    if saved.is_empty():
        return
    var checked: Dictionary = Progress.validated(saved)
    if int(checked["level"]) == index:
        state["entries"] = checked["entries"]

func _leave_daily() -> void:
    DailyBoard.save(Daily.today(), false, state)
    state = journey_state
    journey_state = {}
    _load_level()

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

func _lookup_fixed(index: int) -> bool:
    return int(Rules.blank(level)[index]) != 0

func _cell_caption(index: int, value: int) -> String:
    if MODE == "numberlink-paths":
        return ("A" if value == 1 else ("B" if value == 2 else "·")) + ("\n● END" if _lookup_fixed(index) else "")
    if MODE == "kropki-pairs":
        var arrows: PackedStringArray = []
        for dot in level["dots"]:
            if int(dot[0]) == index:
                var symbol: String = "→" if int(dot[1]) == index + 1 else "↓"
                arrows.append(symbol + str(dot[2]))
        return (str(value) if value > 0 else "·") + ("\n" + " ".join(arrows) if not arrows.is_empty() else "")
    if MODE == "ripple-rooms":
        var region: int = 0
        var size: int = 0
        for i in range(level["rooms"].size()):
            if level["rooms"][i].has(index):
                region = i
                size = level["rooms"][i].size()
                break
        return (str(value) if value > 0 else "·") + "\n" + char(65 + region) + str(size)
    if MODE == "battleship-harbor":
        # "~" keeps the 6-column board within the phone width at Larger text;
        # the word WATER is still spoken (see _refresh).
        return ("SHIP" if value == 1 else ("~" if value == 2 else "·"))
    if MODE == "kuromasu-windows":
        if _lookup_fixed(index):
            for pair in level["clues"]:
                if int(pair[0]) == index:
                    return str(pair[1])
        return "BLACK" if value == 1 else ("WHITE" if value == 2 else "·")
    return "·"

func _cell_colors(index: int, value: int) -> Array:
    if MODE == "numberlink-paths":
        if value == 1:
            return [ACCENT, WHITE]
        if value == 2:
            return [SECONDARY, WHITE]
        return [WHITE, INK]
    if MODE == "ripple-rooms":
        var palette: Array = [Color("#E2F0D9"), Color("#F5E6D7"),
            Color("#E1E6F2"), Color("#F1DDEB"), Color("#EBE9CE")]
        for i in range(level["rooms"].size()):
            if level["rooms"][i].has(index):
                return [palette[i % palette.size()], INK]
    if MODE == "kuromasu-windows":
        if value == 1:
            return [ACCENT, WHITE]
        if value == 2:
            return [Color("#F7F1E3"), INK]
    if MODE == "battleship-harbor":
        if value == 1:
            return [SHIP, INK]
        if value == 2:
            return [SOFT, INK]
    return [SOFT if _lookup_fixed(index) else WHITE, INK]

func _refresh() -> void:
    var n: int = int(level["size"])
    if _in_daily():
        heading.text = "TODAY'S BOARD  •  %s" % str(level["name"])
    else:
        heading.text = "PUZZLE %d OF %d  •  %s" % [
            int(state["level"]) + 1, Factory.COUNT, str(level["name"])]
    chapter_label.visible = not _in_daily()
    chapter_label.text = Chapters.line(int(state["level"]), Factory.COUNT) if not _in_daily() else ""
    _refresh_badges()
    _refresh_daily()
    var filled: int = 0
    var ships: int = 0
    var current_rows: Array = [0,0,0,0,0]
    var current_cols: Array = [0,0,0,0,0]
    for index in range(cells.size()):
        var value: int = int(state["entries"][index])
        if value != 0:
            filled += 1
        if MODE == "battleship-harbor" and value == 1:
            ships += 1
            current_rows[int(index / 5)] += 1
            current_cols[index % 5] += 1
        var item: Button = cells[index]
        var fixed: bool = _lookup_fixed(index)
        item.disabled = fixed
        item.text = _cell_caption(index, value)
        var colors: Array = _cell_colors(index, value)
        _style(item, colors[0], colors[1], index == selected and MODE in ["kropki-pairs","ripple-rooms"], false, SECONDARY)
        if fixed:
            # Given squares carry a heavy ink frame, so they differ from
            # player marks by shape, not only by being untappable (QA A2).
            var given_box := (item.get_theme_stylebox("disabled") as StyleBoxFlat).duplicate() as StyleBoxFlat
            given_box.border_color = INK
            given_box.set_border_width_all(3)
            item.add_theme_stylebox_override("disabled", given_box)
        var spoken: String = item.text.replace("\n", " ")
        if MODE == "battleship-harbor" and value == 2:
            spoken = "WATER"
        if MODE == "battleship-harbor" and value == 0:
            spoken = "EMPTY"
        item.accessibility_name = "Row %d, column %d, %s%s" % [
            int(index / n) + 1, index % n + 1,
            "fixed " if fixed else "editable ", spoken]
        item.accessibility_description = (
            "Tap to select, then use keypad" if MODE in ["kropki-pairs","ripple-rooms"]
            else "Tap to cycle marks; fixed endpoints or numbered clues cannot change")
    if MODE == "battleship-harbor":
        for i in range(5):
            top_counts[i].text = "%d/%d" % [int(current_cols[i]), int(level["cols"][i])]
            right_counts[i].text = "%d/%d" % [int(current_rows[i]), int(level["rows"][i])]
        progress_label.text = "%d of 6 ship squares marked" % ships
    else:
        progress_label.text = "%d of 16 cells decided" % filled
    if MODE == "kropki-pairs":
        var details: PackedStringArray = []
        for dot in level["dots"]:
            if selected == int(dot[0]) or selected == int(dot[1]):
                details.append("r%dc%d %s r%dc%d (%s)" % [
                    int(int(dot[0]) / 4) + 1, int(dot[0]) % 4 + 1,
                    "→" if int(dot[1]) == int(dot[0]) + 1 else "↓",
                    int(int(dot[1]) / 4) + 1, int(dot[1]) % 4 + 1,
                    "consecutive" if dot[2] == "W" else "double"])
        info_label.text = "Selected r%dc%d: %s" % [
            int(selected / 4) + 1, selected % 4 + 1,
            "; ".join(details) if not details.is_empty() else "No dot on this square"]
    elif MODE == "ripple-rooms":
        var room_name: String = ""
        for i in range(level["rooms"].size()):
            if level["rooms"][i].has(selected):
                room_name = "%s, %d squares" % [char(65 + i), level["rooms"][i].size()]
        info_label.text = "Selected r%dc%d: room %s. A repeated k needs k spaces in the same row or column." % [
            int(selected / 4) + 1, selected % 4 + 1, room_name]
    else:
        info_label.text = "Changes are reversible. No precision swipe is required."
    var status_text: String = Rules.status(level, state["entries"])
    var solved: bool = Rules.complete(level, state["entries"])
    if solved and HintLog.used(_level_key()) > 0:
        status_text += " " + HintLog.solved_note(_level_key())
    if solved and solve_note != "":
        status_text += " " + solve_note
    status_label.text = status_text
    var status_color: Color = INK
    if solved:
        status_color = SUCCESS
    elif status_text.to_lower().contains("too many"):
        status_color = ERROR
    status_label.add_theme_color_override("font_color", status_color)
    undo_button.disabled = history.is_empty()
    hint_button.disabled = solved
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    prev_button.disabled = _in_daily() or int(state["level"]) == 0

func _save() -> void:
    if _in_daily() and not DailyBoard.save(Daily.today(), true, state):
        push_warning(TITLE + " could not save today's board locally.")
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning(TITLE + " could not save progress locally.")

func _share() -> void:
    var message: String = TITLE + ": can you solve puzzle %d?" % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    status_label.text = "Challenge text prepared. Clipboard access may vary."
