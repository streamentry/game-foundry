extends Control
## Cage Hearth: standalone Godot 4.7.2 player scene; no account or timer.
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
const CageArt = preload("res://scripts/cage_art.gd")
const HearthWall = preload("res://scripts/hearth_wall.gd")
const SETTINGS_PATH: String = "user://settings.json"
const PAPER = Color("#FBF5EC")
const CAGE_EMBER = Color("#F3CDB0")
const CAGE_TERRACOTTA = Color("#E6A886")
const CAGE_SANDSTONE = Color("#C0956A")
const INK = Color("#4A1E14")
const INK_MUTED = Color("#7A5246")
const ACCENT = Color("#A8401E")
const PALE = Color("#F3E4D6")
const FIXED = Color("#E8D2BE")
const WHITE = Color("#FFFFFF")
const SUCCESS = Color("#2E6B45")
const ERROR = Color("#A31F1F")
const FOCUS = Color("#4A1E14")
const BORDER = Color("#C9B3A4")
const SELECTED = Color("#FFF6DC")
const SEAL_GLOW = Color("#FFEBB0")

var state: Dictionary = {}
var level: Dictionary = {}
var selected: int = -1
## Undo steps, newest last: each is {"entries": squares, "selected": square index}.
var history: Array = []
var cells: Array = []
var arts: Array = []
## The saved journey while today's board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
## Milestone line for the latest journey solve, added to the solve message once.
var solve_note: String = ""
var grid: GridContainer
var heading: Label
var chapter_label: Label
var progress_label: Label
var feedback: Label
var undo_button: Button
var prev_button: Button
var next_button: Button
var daily_button: Button
var daily_label: Label
var wall_label: Label
var wall: Control
var reduce_toggle: CheckButton
var hint_button: Button
var motion := Motion.new()

func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    motion.reduced_motion = _load_reduced_motion()
    var link: int = _linked_level()
    if link >= 0:
        Progress.set_level(state, link)
    _build_ui()
    _load_level()
    if DailyBoard.was_open(Daily.today()):
        _enter_daily()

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

func _load_reduced_motion() -> bool:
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

func _set_reduced_motion(on: bool) -> void:
    motion.reduced_motion = on
    if reduce_toggle != null:
        reduce_toggle.set_pressed_no_signal(on)
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Cage Hearth could not save the motion setting.")
        return
    file.store_string(JSON.stringify({"reduced_motion": on}))
    file.close()

func _label(value: String, size_px: int, color: Color = INK, centered: bool = false) -> Label:
    var item := Label.new()
    item.text = value
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_color_override("font_color", color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    item.add_theme_font_size_override("font_size", size_px)
    if centered:
        item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    return item

func _box(fill: Color, border: Color, border_width: int, raised: bool) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.border_color = border
    box.set_border_width_all(border_width)
    box.set_corner_radius_all(12)
    if raised:
        box.shadow_color = Color(INK, 0.14)
        box.shadow_size = 2
        box.shadow_offset = Vector2(0, 1)
    return box

func _focus_box() -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = Color.TRANSPARENT
    box.border_color = FOCUS
    box.set_border_width_all(3)
    box.set_corner_radius_all(12)
    return box

func _set_font_colors(item: Control, normal: Color, muted: Color) -> void:
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
            "font_hover_pressed_color"]:
        item.add_theme_color_override(mode, normal)
    item.add_theme_color_override("font_disabled_color", muted)

func _style_button(item: Button, background: Color, foreground: Color, primary: bool = false) -> void:
    var border: Color = ACCENT if primary else BORDER
    var hover: Color = ACCENT.lightened(0.06) if primary else background.darkened(0.05)
    var pressed: Color = ACCENT.darkened(0.08) if primary else background.darkened(0.10)
    var disabled_fill: Color = PALE if primary else PAPER
    item.add_theme_stylebox_override("normal", _box(background, border, 1, true))
    item.add_theme_stylebox_override("hover", _box(hover, border, 1, true))
    item.add_theme_stylebox_override("pressed", _box(pressed, border, 1, false))
    item.add_theme_stylebox_override("disabled", _box(disabled_fill, BORDER, 1, false))
    item.add_theme_stylebox_override("focus", _focus_box())
    _set_font_colors(item, foreground, INK_MUTED)

## Quiet controls: no fill at rest, so the keypad stays the only primary action. The
## action row keeps a thin outline so each control still reads as a button; the
## navigation row is text only.
func _style_quiet(item: Button, bordered: bool) -> void:
    var edge: Color = INK if bordered else Color(0, 0, 0, 0)
    var width: int = 1 if bordered else 0
    item.add_theme_stylebox_override("normal", _box(Color(0, 0, 0, 0), edge, width, false))
    item.add_theme_stylebox_override("hover", _box(Color(INK, 0.06), edge, width, false))
    item.add_theme_stylebox_override("pressed", _box(Color(INK, 0.12), edge, width, false))
    item.add_theme_stylebox_override("disabled", _box(Color(0, 0, 0, 0), edge, width, false))
    item.add_theme_stylebox_override("focus", _focus_box())
    _set_font_colors(item, INK, INK_MUTED)

## Undo is the one tonal utility button: a soft fill, the same 1 px ink edge as the
## outlines, so it reads as the heavier of the four in grayscale too.
func _style_tonal(item: Button) -> void:
    item.add_theme_stylebox_override("normal", _box(FIXED, INK, 1, false))
    item.add_theme_stylebox_override("hover", _box(FIXED.darkened(0.05), INK, 1, false))
    item.add_theme_stylebox_override("pressed", _box(FIXED.darkened(0.10), INK, 1, false))
    item.add_theme_stylebox_override("disabled", _box(Color(0, 0, 0, 0), INK, 1, false))
    item.add_theme_stylebox_override("focus", _focus_box())
    _set_font_colors(item, INK, INK_MUTED)

## Headline face: a serif with character, falling back to the system serif.
func _make_headline_face() -> SystemFont:
    var face := SystemFont.new()
    face.font_names = PackedStringArray(["Georgia", "Noto Serif", "serif"]) # z4: not ui
    face.font_weight = 600
    return face

func _flat_box(fill: Color) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.set_corner_radius_all(0)
    return box

func _cell_box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
    var box := _flat_box(fill)
    box.border_color = border
    box.set_border_width_all(width)
    return box

## The cage outline is drawn by cage_art.gd on the cage's edge only. The cell's own box
## records its state in its border colour: full ink for the selected square and its cage
## mates, muted ink otherwise. A clashing square gets a 3 px error frame, a shape the
## cage outline never makes, and is announced as clashing.
func _style_cell(cell: Button, background: Color, border: Color, clashing: bool) -> void:
    var width: int = 3 if clashing else 0
    var color: Color = ERROR if clashing else border
    cell.add_theme_stylebox_override("normal", _cell_box(background, color, width))
    cell.add_theme_stylebox_override("hover", _cell_box(background.darkened(0.05), color, width))
    cell.add_theme_stylebox_override("pressed", _cell_box(background.darkened(0.10), color, width))
    cell.add_theme_stylebox_override("disabled", _cell_box(background, color, width))
    cell.add_theme_stylebox_override("focus", _focus_box())
    _set_font_colors(cell, INK, INK)

## Top, right, bottom, left: true where the neighbour is another cage or off the board.
func _cage_edges(id: int, owners: Array) -> Array:
    var row: int = int(id / 4)
    var col: int = id % 4
    var sides: Array = []
    for near in [[row - 1, col], [row, col + 1], [row + 1, col], [row, col - 1]]:
        var r: int = int(near[0])
        var c: int = int(near[1])
        var same: bool = r >= 0 and r < 4 and c >= 0 and c < 4 and owners[r * 4 + c] == owners[id]
        sides.append(not same)
    return sides

func _cage_owners() -> Array:
    var owners: Array = []
    for id in range(16):
        owners.append(level["cages"].find(_cage_at(id)))
    return owners

func _button(text_value: String, callback: Callable, primary: bool = false) -> Button:
    var button := Button.new()
    button.text = text_value
    button.accessibility_name = tr(text_value)
    button.custom_minimum_size = Vector2(0, 54)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 17)
    _style_button(button, ACCENT if primary else PALE, WHITE if primary else INK, primary)
    button.pressed.connect(callback)
    return button

func _quiet_button(text_value: String, callback: Callable, bordered: bool) -> Button:
    var button := Button.new()
    button.text = text_value
    button.accessibility_name = tr(text_value)
    button.custom_minimum_size = Vector2(56, 48)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 17)
    _style_quiet(button, bordered)
    button.pressed.connect(callback)
    return button

func _row() -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    return row

func _flow() -> HFlowContainer:
    var flow := HFlowContainer.new()
    flow.add_theme_constant_override("h_separation", 18)
    flow.add_theme_constant_override("v_separation", 4)
    return flow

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
    for token in [["margin_left", 17], ["margin_right", 17], ["margin_top", 21], ["margin_bottom", 22]]:
        margin.add_theme_constant_override(token[0], token[1])
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)
    column.add_child(_label("CAGE HEARTH / QUIET ARITHMETIC", 16, ACCENT))
    var headline := _label("Numbers that belong together.", 27)
    headline.add_theme_font_override("font", _make_headline_face())
    column.add_child(headline)
    column.add_child(_label("Fill 1–4 once per row and column. Each outlined cage must meet its addition, multiplication, subtraction or division clue.", 16))
    heading = _label("", 16)
    column.add_child(heading)
    chapter_label = _label("", 16, INK_MUTED)
    column.add_child(chapter_label)
    var centered := CenterContainer.new()
    centered.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(centered)
    grid = GridContainer.new()
    grid.columns = 4
    grid.add_theme_constant_override("h_separation", 0)
    grid.add_theme_constant_override("v_separation", 0)
    centered.add_child(grid)
    progress_label = _label("", 16)
    column.add_child(progress_label)
    feedback = _label("", 16)
    column.add_child(feedback)
    var pad := GridContainer.new()
    pad.columns = 4
    pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    pad.add_theme_constant_override("h_separation", 7)
    pad.add_theme_constant_override("v_separation", 7)
    column.add_child(pad)
    for digit in range(1, 5):
        pad.add_child(_button(str(digit), _enter.bind(digit), true))
    # Four equal outlined buttons across the width, under the keypad's four columns.
    var actions := GridContainer.new()
    actions.columns = 4
    actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    actions.add_theme_constant_override("h_separation", 7)
    actions.add_theme_constant_override("v_separation", 7)
    undo_button = _quiet_button("Undo", _undo, true)
    _style_tonal(undo_button)
    var erase_button := _quiet_button("Erase", _enter.bind(0), true)
    hint_button = _quiet_button("Hint", _hint, true)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to fill in one square.")
    var restart_button := _quiet_button("Restart", _restart, true)
    for item in [undo_button, erase_button, hint_button, restart_button]:
        item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        actions.add_child(item)
    column.add_child(actions)
    var navigation := _flow()
    prev_button = _quiet_button("Previous", _previous, false)
    next_button = _quiet_button("Next puzzle", _next, false)
    daily_button = _quiet_button("Today's board", _toggle_daily, false)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    for item in [prev_button, next_button, daily_button]:
        item.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
        navigation.add_child(item)
    column.add_child(navigation)
    daily_label = _label("", 16, INK_MUTED)
    column.add_child(daily_label)
    wall_label = _label("", 16, INK_MUTED)
    column.add_child(wall_label)
    wall = HearthWall.new()
    column.add_child(wall)
    reduce_toggle = CheckButton.new()
    reduce_toggle.text = "Reduce motion"
    reduce_toggle.accessibility_name = tr("Reduce motion")
    reduce_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_toggle.add_theme_font_size_override("font_size", 16)
    _set_font_colors(reduce_toggle, INK, INK_MUTED)
    reduce_toggle.add_theme_stylebox_override("focus", _focus_box())
    reduce_toggle.set_pressed_no_signal(motion.reduced_motion)
    reduce_toggle.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_toggle)
    column.add_child(_button("Copy this challenge", _share))
    column.add_child(_label("Outlined cages are groups. A target such as 6× means multiply the values; 2÷ means divide the larger by the smaller. No timer or forced assistance.", 16, INK_MUTED))

func _clue(label: String) -> Label:
    var item := _label(label, 18, INK, true)
    item.custom_minimum_size = Vector2(75, 75)
    return item

func _add_cell(index: int) -> void:
    var cell := Button.new()
    cell.custom_minimum_size = Vector2(75, 75)
    cell.focus_mode = Control.FOCUS_ALL
    cell.add_theme_font_size_override("font_size", 22)
    cell.pressed.connect(_select.bind(index))
    cell.draw.connect(_draw_blank.bind(cell))
    var art := CageArt.new()
    art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    cell.add_child(art)
    arts.append(art)
    grid.add_child(cell)
    cells.append(cell)
    if selected < 0 and int(Rules.blank(level)[index]) == 0:
        selected = index

func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    selected = -1
    solve_note = ""
    history.clear()
    HintLog.reset_pending()
    for child in grid.get_children():
        grid.remove_child(child)
        child.queue_free()
    cells.clear()
    arts.clear()
    for index in range(16):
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
    if selected < 0:
        return
    _set_entry(selected, digit)

## One place for every change to a square, so a tap and a hint reveal share undo and feedback.
func _set_entry(index: int, digit: int) -> void:
    if int(state["entries"][index]) == digit:
        return
    var conflict_before: bool = Rules.has_conflict(level, state["entries"])
    var solved_before: bool = Rules.complete(level, state["entries"])
    var done_before: Array = _done_cages()
    _push_history()
    if not Progress.update(state, index, digit):
        history.pop_back()
        return
    if _in_daily():
        state["unlocked"] = journey_state["unlocked"]   # a daily board never unlocks journey boards
    if not solved_before and Rules.complete(level, state["entries"]):
        _on_solved()
    _save()
    _refresh()
    motion.pop(cells[index])
    _entry_motion(index, conflict_before, solved_before, done_before)

## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved() -> void:
    solve_note = ""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        var board_number: int = int(state["level"]) + 1
        var line: String = Milestones.record(str(int(state["level"])), Factory.COUNT)
        if Chapters.is_last_in_chapter(board_number, Factory.COUNT):
            var done: String = tr("Chapter complete: %s.") % Chapters.name_of(board_number)
            line = done if line == "" else line + " " + done
        solve_note = line

## Visual feedback only: runs after the state has already changed.
func _entry_motion(index: int, conflict_before: bool, solved_before: bool, done_before: Array) -> void:
    var entries: Array = state["entries"]
    if Rules.complete(level, entries):
        if not solved_before:
            motion.sweep(cells)
            motion.celebrate(self, grid.get_global_rect().get_center(), [ACCENT, SUCCESS, PAPER])
        return
    for i in range(level["cages"].size()):
        if not done_before.has(i) and Rules.cage_done(level["cages"][i], entries):
            motion.sweep(_cage_cells(level["cages"][i]), SEAL_GLOW)
    if not conflict_before and Rules.has_conflict(level, entries):
        motion.shake(cells[index])

func _done_cages() -> Array:
    var done: Array = []
    for i in range(level["cages"].size()):
        if Rules.cage_done(level["cages"][i], state["entries"]):
            done.append(i)
    return done

func _cage_cells(cage: Dictionary) -> Array:
    var out: Array = []
    for id in cage["cells"]:
        out.append(cells[int(id)])
    return out

## Nudge first (highlight the cage, or point at a wrong digit); a second press on the
## same board fills in one square through _set_entry, so Undo works on it.
func _hint() -> void:
    var index: int = int(state["level"])
    var hint: Dictionary = Hints.next_hint(level, state["entries"], Factory.reference_solution(index))
    var action: String = HintLog.step(_level_key(), str(state["entries"]), hint)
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
    elif action == "nudge":
        for i in hint["area"]:
            motion.pulse(cells[int(i)], 0.08)
    Feedback.play("tap", self)
    feedback.text = str(hint["text"])
    feedback.add_theme_color_override("font_color", INK)
    feedback.add_theme_color_override("font_focus_color", INK)
    feedback.add_theme_color_override("font_hover_pressed_color", INK)

## One undo step: the squares and the selected square before the change.
func _push_history() -> void:
    history.append({"entries": state["entries"].duplicate(), "selected": selected})
    if history.size() > 50:
        history.pop_front()

func _has_entries() -> bool:
    for value in state["entries"]:
        if int(value) != 0:
            return true
    return false

func _undo() -> void:
    if history.is_empty():
        return
    var item: Dictionary = history.pop_back()
    state["entries"] = item["entries"]
    selected = int(item["selected"])
    HintLog.reset_pending()
    _save()
    _refresh()

## Clearing the board is one undoable step, so an accidental Restart can be undone.
## A board that is already empty has nothing to clear and adds no step.
func _restart() -> void:
    if not _has_entries():
        return
    _push_history()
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
    motion.slide_swap(grid, 1)

func _previous() -> void:
    if _in_daily() or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(grid, -1)

## Board content on screen that is not UI text: the board name in the heading.
func localization_exempt() -> Array:
    var board_name: String = str(level.get("name", ""))
    return [] if board_name == "" else [board_name]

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
    var owners: Array = _cage_owners()
    var clash: Dictionary = {}
    for found in Rules.problems(level, state["entries"]):
        for id in found["cells"]:
            # Only squares holding a number are marked; an empty square is never "wrong".
            if int(state["entries"][int(id)]) != 0:
                clash[int(id)] = true
    # Squares of the selected square's cage, which the other squares of that cage mark.
    var focus_cells: Array = _cage_at(selected).get("cells", []) if selected >= 0 else []
    var filled: int = 0
    for id in range(16):
        var cell: Button = cells[id]
        var digit: int = int(state["entries"][id])
        var fixed: bool = int(Rules.blank(level)[id]) != 0
        if digit > 0:
            filled += 1
        cell.disabled = fixed
        var background: Color = PALE if fixed else WHITE
        var caption: String = ""
        var cage: Dictionary = _cage_at(id)
        var anchor: int = 16
        for member in cage["cells"]:
            anchor = mini(anchor, int(member))
        var palette: Array = [CAGE_EMBER, CAGE_TERRACOTTA, CAGE_SANDSTONE]
        var serial: int = level["cages"].find(cage)
        background = palette[serial % palette.size()]
        if id == anchor:
            caption = "%d%s" % [int(cage["target"]), str(cage["op"])]

        if id == selected:
            background = SELECTED if not fixed else FIXED
        cell.text = str(digit) if digit > 0 else ""
        cell.set_meta(&"blank", digit == 0)
        cell.queue_redraw()
        var clashing: bool = clash.has(id)
        cell.accessibility_name = tr("Row %d, column %d, %s%s%s") % [
            int(id / 4) + 1, id % 4 + 1,
            str(digit) if digit > 0 else tr("empty"),
            tr(", fixed clue") if fixed else "",
            tr(", selected") if id == selected else ""] + (tr(", clashes") if clashing else "")
        var cage_mate: bool = id != selected and focus_cells.has(id)
        var description: String = tr("Cage target %d %s, %d cells") % [
            int(cage["target"]), str(cage["op"]), cage["cells"].size()]
        if Rules.cage_done(cage, state["entries"]):
            description += tr(", met")
        if cage_mate:
            description += tr(", in the selected cage")
        cell.accessibility_description = description
        var in_focus: bool = id == selected or cage_mate
        var line: Color = INK if in_focus else INK_MUTED
        _style_cell(cell, background, line, clashing)
        arts[id].show_cell(_cage_edges(id, owners), id == selected, caption, line, INK)
    progress_label.text = tr("%d of 16 squares filled") % filled
    feedback.text = Rules.status(level, state["entries"])
    var solved: bool = Rules.complete(level, state["entries"])
    if solved and HintLog.used(_level_key()) > 0:
        feedback.text += " " + HintLog.solved_note(_level_key())
    if solved and solve_note != "":
        feedback.text += " " + solve_note
    hint_button.disabled = solved
    var status_color: Color = INK
    if Rules.complete(level, state["entries"]):
        status_color = SUCCESS
    elif Rules.has_conflict(level, state["entries"]):
        status_color = ERROR
    feedback.add_theme_color_override("font_color", status_color)
    feedback.add_theme_color_override("font_focus_color", status_color)
    feedback.add_theme_color_override("font_hover_pressed_color", status_color)
    undo_button.disabled = history.is_empty()
    prev_button.disabled = _in_daily() or int(state["level"]) == 0
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    _refresh_meta()
    _refresh_daily()
    _refresh_wall()

## Hearth wall: one tile per journey board. Daily boards are not journey tiles, so no tile is current then.
func _refresh_wall() -> void:
    var count: int = Factory.COUNT
    var keys: Dictionary = HearthWall.solved_keys()
    var current: int = -1 if _in_daily() else int(state["level"])
    wall.set_tiles(HearthWall.tiles(keys, current, count))
    wall_label.text = tr("Hearth wall: %d of %d tiles laid") % [mini(keys.size(), count), count]
    wall.accessibility_name = wall_label.text
    # The grid appears with the first laid tile; until then the count line alone is shown.
    wall.visible = not keys.is_empty()

## One muted meta line under the heading: the chapter (journey boards only), then the badges
## earned and the next goal, joined by "  •  ".
func _refresh_meta() -> void:
    var parts: Array[String] = []
    if not _in_daily():
        parts.append(Chapters.line(int(state["level"]) + 1, Factory.COUNT))
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if line != "":
            parts.append(line)
    chapter_label.text = "  •  ".join(parts)

func _refresh_daily() -> void:
    var caption := "Back to my boards" if _in_daily() else "Today's board"
    daily_button.text = caption
    daily_button.accessibility_name = tr(caption)
    daily_label.text = Daily.status_text(Daily.today())

func _in_daily() -> bool:
    return not journey_state.is_empty()

## Hint bookkeeping key: the journey board number, or today's daily key.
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
    _resume_daily_entries(index)
    DailyBoard.save(Daily.today(), true, state)
    _load_level()

## Restores today's saved entries when they belong to today's board and pass validation.
## The journey's unlocked count stays as it is.
func _resume_daily_entries(index: int) -> void:
    var saved: Dictionary = DailyBoard.state_for(Daily.today())
    if saved.is_empty():
        return
    var checked: Dictionary = Progress.validated(saved)
    if int(saved.get("level", -1)) != index or int(checked["level"]) != index:
        return
    state["entries"] = checked["entries"]

func _leave_daily() -> void:
    DailyBoard.save(Daily.today(), false, state)
    state = journey_state
    journey_state = {}
    _load_level()

func _save() -> void:
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning("Cage Hearth could not save locally.")
    if _in_daily():
        DailyBoard.save(Daily.today(), true, state)

func _share() -> void:
    var message: String = tr("Cage Hearth: can you solve puzzle %d?") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    feedback.text = tr("Challenge text prepared where browser clipboard access is allowed.")

## An empty square shows a faint dot grid: blank paper, not unrendered text.
func _draw_blank(cell: Button) -> void:
    if not bool(cell.get_meta(&"blank", false)):
        return
    var tone := Color(INK.r, INK.g, INK.b, 0.3)
    var step: float = 9.0
    var y: float = step * 0.5
    while y < cell.size.y:
        var x: float = step * 0.5
        while x < cell.size.x:
            cell.draw_circle(Vector2(x, y), 1.0, tone)
            x += step
        y += step
