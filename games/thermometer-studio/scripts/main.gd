extends Control
## Thermometer Studio: fill bulb-first tubes so row and column totals match.
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Motion = preload("res://scripts/motion.gd")
const Palette = preload("res://scripts/palette.gd")
const TubeView = preload("res://scripts/tube_view.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const ChapterStrip = preload("res://scripts/chapter_strip.gd")
const SETTINGS_PATH: String = "user://settings.json"
const CELL: float = 65.0
const GAP: float = 4.0
const FILL_SECONDS: float = 0.16
const DAILY_HELP: String = "Plays the same board as everyone today. Does not change your progress."
const DAILY_BACK_HELP: String = "Returns to your journey board. Your progress there is unchanged."

var state: Dictionary = {}
var level: Dictionary = {}
## Undo snapshots: {"entries": [...], "unlocked": int}, newest last.
var history: Array = []
## Journey position while Today's board is on screen; empty when playing the journey.
var journey: Dictionary = {}
var cells: Array = []
var tube_views: Array = []
var counter_ok: Array = []
var reduced_motion: bool = false
var motion := Motion.new()
var board: Control
var tube_layer: Control
var board_grid: GridContainer
var stamp: PanelContainer
var row_labels: Array = []
var col_labels: Array = []
var heading: Label
var chapter_label: Label
var chapter_strip: Control
var solved_label: Label
var feedback: Label
var progress_label: Label
var undo_button: Button
var prev_button: Button
var next_button: Button
var help_label: Label
var hint_button: Button
var daily_button: Button
var daily_label: Label
var reduce_toggle: CheckButton

## The feedback line folds away when there is no message, so the status never shows an
## empty line. Cheaper to check here than at every place that sets it.
func _process(_delta: float) -> void:
    if feedback != null:
        var has_text: bool = feedback.text != ""
        if feedback.visible != has_text:
            feedback.visible = has_text

func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    var linked: int = _linked_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    reduced_motion = _load_reduced_motion()
    motion.reduced_motion = reduced_motion
    _build_ui()
    reduce_toggle.button_pressed = reduced_motion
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
        var fields: PackedStringArray = part.split("=")
        if fields.size() == 2 and fields[0] == "level" and fields[1].is_valid_int():
            var n: int = int(fields[1]) - 1
            if n >= 0 and n < Factory.COUNT:
                return n
    return -1

func _label(value: String, size_px: int, color: Color = Palette.TEXT_ON_BG, centered: bool = false) -> Label:
    var item := Label.new()
    item.text = value
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", size_px)
    item.add_theme_color_override("font_color", color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    if centered:
        item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    return item

func _box(color: Color, radius: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = color
    box.set_corner_radius_all(radius)
    box.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
    box.shadow_size = 4
    box.shadow_offset = Vector2(0, 2)
    return box

## Primary: the one filled action (used only for an enabled Next after a solve).
## Otherwise the outline style. Quiet navigation text is _style_quiet.
func _style_button(item: Button, primary: bool) -> void:
    if not primary:
        _style_outline(item)
        return
    for mode in ["normal", "hover", "pressed"]:
        var fill: Color = {"normal": Palette.ACCENT, "hover": Palette.ACCENT_HOVER, "pressed": Palette.ACCENT_PRESSED}[mode]
        item.add_theme_stylebox_override(mode, _box(fill, 12))
    item.add_theme_stylebox_override("disabled", _box(Palette.BG, 12))
    item.add_theme_stylebox_override("focus", _focus_ring())
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        item.add_theme_color_override(mode, Palette.ACCENT_INK)
    item.add_theme_color_override("font_disabled_color", Palette.TEXT_DISABLED)

## Secondary: transparent, 2 px cream outline, cream text on the red field.
func _style_outline(item: Button) -> void:
    for mode in ["normal", "pressed", "disabled"]:
        var border: Color = Palette.TEXT_DISABLED if mode == "disabled" else Palette.TEXT_ON_BG
        item.add_theme_stylebox_override(mode, _outline_box(border))
    item.add_theme_stylebox_override("hover", _outline_box(Palette.HIGHLIGHT))
    item.add_theme_stylebox_override("focus", _focus_ring())
    for mode in ["font_color", "font_pressed_color", "font_focus_color"]:
        item.add_theme_color_override(mode, Palette.TEXT_ON_BG)
    item.add_theme_color_override("font_hover_color", Palette.HIGHLIGHT)
    item.add_theme_color_override("font_disabled_color", Palette.TEXT_DISABLED)

## Navigation and utility: no fill, no border, cream text; disabled reads clearly off.
func _style_quiet(item: Button) -> void:
    var empty := StyleBoxEmpty.new()
    for mode in ["normal", "pressed", "disabled"]:
        item.add_theme_stylebox_override(mode, empty)
    item.add_theme_stylebox_override("hover", empty)
    item.add_theme_stylebox_override("focus", _focus_ring())
    for mode in ["font_color", "font_pressed_color", "font_focus_color"]:
        item.add_theme_color_override(mode, Palette.TEXT_ON_BG)
    item.add_theme_color_override("font_hover_color", Palette.HIGHLIGHT)
    item.add_theme_color_override("font_disabled_color", Palette.TEXT_DISABLED)

## Undo: the one tonal utility. A muted rose fill (a token between the field and the cream)
## with dark ink reads heavier than the cream outlines beside it, and stays below the primary.
func _style_tonal(item: Button) -> void:
    item.add_theme_stylebox_override("normal", _tonal_box(Palette.TONAL, Palette.INK))
    item.add_theme_stylebox_override("hover", _tonal_box(Palette.SURFACE_ALT, Palette.INK))
    item.add_theme_stylebox_override("pressed", _tonal_box(Palette.SURFACE_ALT, Palette.INK))
    item.add_theme_stylebox_override("disabled", _tonal_box(Palette.SURFACE_ALT, Palette.INK_MUTED))
    var ring := _focus_ring()
    ring.border_color = Palette.INK
    item.add_theme_stylebox_override("focus", ring)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        item.add_theme_color_override(mode, Palette.INK)
    item.add_theme_color_override("font_disabled_color", Palette.INK_MUTED)

func _tonal_box(fill: Color, border: Color) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.border_color = border
    box.set_border_width_all(1)
    box.set_corner_radius_all(12)
    return box

func _outline_box(border: Color) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = Color.TRANSPARENT
    box.border_color = border
    box.set_border_width_all(2)
    box.set_corner_radius_all(12)
    return box

func _focus_ring() -> StyleBoxFlat:
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = Palette.FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    return focus

func _button(value: String, callback: Callable, primary: bool = false) -> Button:
    var item := Button.new()
    item.text = value
    item.accessibility_name = tr(value)
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    _style_button(item, primary)
    item.pressed.connect(callback)
    return item

func _row() -> HBoxContainer:
    var item := HBoxContainer.new()
    item.add_theme_constant_override("separation", 8)
    return item

func _cell_style(item: Button) -> void:
    # Cells are invisible hit areas; the drawn tube shows through them.
    var empty := StyleBoxEmpty.new()
    for mode in ["normal", "hover", "pressed", "disabled"]:
        item.add_theme_stylebox_override(mode, empty)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = Palette.FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(10)
    item.add_theme_stylebox_override("focus", focus)

func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = Palette.BG
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(bg)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
    for kv in [["margin_left", 17], ["margin_right", 17], ["margin_top", 22], ["margin_bottom", 22]]:
        margin.add_theme_constant_override(kv[0], kv[1])
    var column := VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation", 11)
    column.add_child(_label("THERMOMETER STUDIO / CALM EXPERIMENTS", 16, Palette.ACCENT))
    column.add_child(_label("Fill from the bulb.", 29))
    column.add_child(_label("Every glass tube is filled from its round bulb toward the tip, never the reverse. Match each row and column's amount of liquid.", 16))
    heading = _label("", 16)
    column.add_child(heading)
    chapter_label = _label("", 16, Palette.HIGHLIGHT)   # one muted meta line: chapter and badge goal
    column.add_child(chapter_label)
    chapter_strip = ChapterStrip.new()
    column.add_child(chapter_strip)
    solved_label = _label("", 16, Palette.HIGHLIGHT)
    column.add_child(solved_label)
    var centered := CenterContainer.new()
    column.add_child(centered)
    var side: float = CELL * 5.0 + GAP * 4.0
    board = Control.new()
    board.custom_minimum_size = Vector2(side, side)
    centered.add_child(board)
    tube_layer = Control.new()
    tube_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    board.add_child(tube_layer)
    tube_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    board_grid = GridContainer.new()
    board_grid.columns = 5
    board_grid.add_theme_constant_override("h_separation", int(GAP))
    board_grid.add_theme_constant_override("v_separation", int(GAP))
    board.add_child(board_grid)
    board_grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _build_stamp(side)
    # The status sits on a cream card: the progress count, then one message line.
    var card := PanelContainer.new()
    var card_style := _box(Palette.SURFACE, 14)
    card_style.set_content_margin_all(14)
    card.add_theme_stylebox_override("panel", card_style)
    column.add_child(card)
    var card_column := VBoxContainer.new()
    card_column.add_theme_constant_override("separation", 6)
    card.add_child(card_column)
    progress_label = _label("", 16, Palette.INK)
    card_column.add_child(progress_label)
    feedback = _label("", 16, Palette.INK)
    card_column.add_child(feedback)
    # First board only: the one instruction a new player needs; later boards show none.
    help_label = _label(tr("Tap a bulb or tip to fill. Tap again to empty."), 16)
    column.add_child(help_label)
    var actions := _row()
    undo_button = _button("Undo", _undo)
    _style_tonal(undo_button)
    actions.add_child(undo_button)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to fill in one thermometer.")
    actions.add_child(hint_button)
    actions.add_child(_button("Restart", _restart))
    column.add_child(actions)
    # One quiet navigation row: Previous, Next studio and Today's board. A flow row, so at
    # large text sizes an item wraps instead of pushing the column off screen.
    var navigation := HFlowContainer.new()
    navigation.alignment = FlowContainer.ALIGNMENT_CENTER
    navigation.add_theme_constant_override("h_separation", 16)
    navigation.add_theme_constant_override("v_separation", 0)
    prev_button = _button("Previous", _previous)
    _style_quiet(prev_button)
    next_button = _button("Next studio", _next)
    daily_button = _button("Today's board", _toggle_daily)
    _style_quiet(daily_button)
    daily_button.accessibility_description = tr(DAILY_HELP)
    for item in [prev_button, next_button, daily_button]:
        item.size_flags_horizontal = Control.SIZE_FILL
        navigation.add_child(item)
    column.add_child(navigation)
    daily_label = _label("", 16)
    column.add_child(daily_label)
    reduce_toggle = CheckButton.new()
    reduce_toggle.text = "Reduce motion"
    reduce_toggle.accessibility_name = tr("Reduce motion")
    reduce_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_toggle.add_theme_font_size_override("font_size", 16)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        reduce_toggle.add_theme_color_override(mode, Palette.TEXT_ON_BG)
    reduce_toggle.toggled.connect(_on_reduce_toggled)
    column.add_child(reduce_toggle)
    var share := _button("Copy this challenge", _share)
    _style_quiet(share)
    column.add_child(share)

## Rubber-stamp "BALANCED" shown on the board while the rack is solved. Added after
## board_grid so it draws on top; taps pass through to the cells underneath.
func _build_stamp(side: float) -> void:
    stamp = PanelContainer.new()
    stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var style := StyleBoxFlat.new()
    style.bg_color = Palette.SURFACE
    style.border_color = Palette.SUCCESS
    style.set_border_width_all(3)
    style.set_corner_radius_all(8)
    style.content_margin_left = 10.0
    style.content_margin_right = 10.0
    style.content_margin_top = 4.0
    style.content_margin_bottom = 4.0
    stamp.add_theme_stylebox_override("panel", style)
    var word := _label("BALANCED", 22, Palette.SUCCESS, true)
    word.autowrap_mode = TextServer.AUTOWRAP_OFF
    word.mouse_filter = Control.MOUSE_FILTER_IGNORE
    word.accessibility_name = tr("Balanced")
    stamp.add_child(word)
    board.add_child(stamp)
    stamp.visible = false
    stamp.reset_size()
    stamp.rotation = deg_to_rad(-8.0)
    stamp.pivot_offset = stamp.size / 2.0
    stamp.position = Vector2((side - stamp.size.x) / 2.0, side * 0.72 - stamp.size.y / 2.0)

func _count_cell() -> Label:
    var item := _label("", 16, Palette.TEXT_ON_BG, true)
    item.custom_minimum_size = Vector2(CELL, CELL)
    return item

## Top-left corner of a puzzle cell inside the board grid (header row and column are clues).
func _cell_rect(id: int) -> Rect2:
    var row: int = int(id / 4)
    var col: int = id % 4
    return Rect2(Vector2(col * (CELL + GAP), (row + 1) * (CELL + GAP)), Vector2(CELL, CELL))

func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    history.clear()
    HintLog.reset_pending()
    counter_ok = [false, false, false, false, false, false, false, false]
    for child in board_grid.get_children():
        board_grid.remove_child(child)
        child.queue_free()
    for child in tube_layer.get_children():
        tube_layer.remove_child(child)
        child.queue_free()
    cells.clear()
    row_labels.clear()
    col_labels.clear()
    tube_views.clear()
    for col in range(4):
        var clue: Label = _count_cell()
        col_labels.append(clue)
        board_grid.add_child(clue)
    board_grid.add_child(_count_cell())
    for row in range(4):
        for col in range(4):
            var id: int = row * 4 + col
            var item := Button.new()
            item.custom_minimum_size = Vector2(CELL, CELL)
            item.focus_mode = Control.FOCUS_ALL
            _cell_style(item)
            item.pressed.connect(_tap.bind(id))
            board_grid.add_child(item)
            cells.append(item)
        var right: Label = _count_cell()
        row_labels.append(right)
        board_grid.add_child(right)
    for pair in level["tubes"]:
        var view := TubeView.new()
        tube_layer.add_child(view)
        view.bulb_cell = int(pair[0])
        view.set_geometry(_cell_rect(int(pair[0])), _cell_rect(int(pair[1])))
        tube_views.append(view)
    _refresh(false)
    _stagger()

func _stagger() -> void:
    var reading: Array = tube_views.duplicate()
    reading.sort_custom(func(a, b): return a.bulb_cell < b.bulb_cell)
    motion.stagger_in(reading)

func _tap(id: int) -> void:
    var lookup: Dictionary = Rules.cell_map(level)
    if not lookup.has(id):
        return
    var info: Array = lookup[id]
    var tube: int = int(info[0])
    var position: int = int(info[1])
    var intended: int = position + 1
    var next_value: int = 0 if int(state["entries"][tube]) == intended else intended
    _set_entry(tube, next_value)

## The one move path for taps and Hint reveals (undoable, saved, celebrated).
func _set_entry(tube: int, value: int) -> void:
    var was_solved: bool = Rules.complete(level, state["entries"])
    var tube_view: Control = tube_views[tube]
    motion.press(tube_view)
    history.append({"entries": state["entries"].duplicate(), "unlocked": int(state["unlocked"])})
    if history.size() > 50:
        history.pop_front()
    if not Progress.update(state, tube, value):
        history.pop_back()
        return
    if not journey.is_empty():
        state["unlocked"] = journey["unlocked"]   # a daily board never unlocks journey boards
    _save()
    _refresh()
    motion.pop(tube_view)
    if Rules.over_target(level, state["entries"]):
        motion.shake(tube_view)
    if not was_solved and Rules.complete(level, state["entries"]):
        _on_solved()
        motion.sweep(tube_views, Palette.FOCUS)
        motion.pulse(stamp, 0.14)
        motion.celebrate(self, board.get_global_rect().get_center(),
            [Palette.ACCENT, Palette.SUCCESS, Palette.SURFACE])

## Hint: the first press points at an overfilled thermometer or at the row or
## column to look at; the second press (same board) sets one thermometer to its
## answer through _set_entry, so Undo works.
func _hint() -> void:
    var solution: Array = Factory.reference_solution(int(state["level"]))
    var hint: Dictionary = Hints.next_hint(level, state["entries"], solution)
    var action: String = HintLog.step(_level_key(), str(state["entries"]), hint)
    if action == "reveal":
        var tube: int = int(hint["tube"])
        _set_entry(tube, int(hint["value"]))
        if not Rules.complete(level, state["entries"]):
            feedback.text = str(hint["reveal_text"])
            feedback.add_theme_color_override("font_color", Palette.INK)
            feedback.add_theme_color_override("font_focus_color", Palette.INK)
            feedback.add_theme_color_override("font_hover_pressed_color", Palette.INK)
        for id in _tube_cell_ids(tube):
            motion.pulse(cells[id], 0.08)
        cells[int(hint["cells"][0])].grab_focus()
        return
    if action == "mistake":
        _refresh()
        motion.pulse(cells[int(hint["cells"][0])], 0.08)
        cells[int(hint["cells"][0])].grab_focus()
        Feedback.play("tap", self)
    elif action == "nudge":
        for id in hint["area"]:
            motion.pulse(cells[int(id)], 0.08)
        Feedback.play("tap", self)
    feedback.text = str(hint["text"])
    feedback.add_theme_color_override("font_color", Palette.INK)
    feedback.add_theme_color_override("font_focus_color", Palette.INK)
    feedback.add_theme_color_override("font_hover_pressed_color", Palette.INK)

## Solve bookkeeping. A journey board feeds the badges; Today's board feeds the streak.
## Runs after _refresh(), so it adds to the solve message and refreshes its labels.
func _on_solved() -> void:
    if journey.is_empty():
        var board: int = int(state["level"]) + 1
        if Chapters.is_last_in_chapter(board, Factory.COUNT):
            feedback.text += " " + (tr("Chapter complete: %s.") % Chapters.name_of(board))
        var line: String = Milestones.record(str(int(state["level"])), Factory.COUNT)
        _refresh_milestones()
        if not line.is_empty():
            feedback.text += " " + line
        return
    Daily.record_solve(Daily.today())
    daily_label.text = Daily.status_text(Daily.today())

func _toggle_daily() -> void:
    if journey.is_empty():
        _enter_daily()
    else:
        _leave_daily()

## Puts today's shared board on screen. The journey level, its progress and the
## unlocked count are kept aside in `journey` and saved unchanged until we return.
func _enter_daily() -> void:
    journey = {"level": int(state["level"]), "entries": state["entries"].duplicate(),
        "unlocked": int(state["unlocked"])}
    state["level"] = Daily.index_for(Daily.today(), Factory.COUNT)
    state["entries"] = _daily_entries(int(state["level"]))
    _load_level()
    _save()   # today's board is open: a closed app comes back to it
    motion.slide_swap(board, 1)

## Today's saved entries when they belong to this board and pass the save check;
## otherwise a blank board. The journey's unlocked count is never taken from it.
func _daily_entries(index: int) -> Array:
    var saved: Dictionary = DailyBoard.state_for(Daily.today())
    if saved.is_empty():
        return Rules.blank(Factory.make(index))
    var checked: Dictionary = Progress.validated(saved)
    if int(checked["level"]) != index:
        return Rules.blank(Factory.make(index))
    return (checked["entries"] as Array).duplicate()

func _leave_daily() -> void:
    DailyBoard.save(Daily.today(), false, state)
    state["level"] = journey["level"]
    state["entries"] = journey["entries"]
    state["unlocked"] = journey["unlocked"]
    journey = {}
    _save()
    _load_level()
    motion.slide_swap(board, -1)

func _level_key() -> String:
    if not journey.is_empty():
        return Daily.level_key(Daily.today())
    return str(int(state["level"]))

func _tube_cell_ids(tube: int) -> Array:
    var ids: Array = []
    for cell in level["tubes"][tube]:
        ids.append(int(cell))
    return ids

func _undo() -> void:
    if history.is_empty():
        return
    var snapshot: Dictionary = history.pop_back()
    state["entries"] = snapshot["entries"]
    state["unlocked"] = snapshot["unlocked"]
    _save()
    _refresh()

func _restart() -> void:
    history.clear()
    HintLog.reset_pending()
    state["entries"] = Rules.blank(level)
    _save()
    _refresh(false)
    _stagger()

func _next() -> void:
    if not journey.is_empty() or not Progress.can_advance(state):
        return
    Progress.set_level(state, int(state["level"]) + 1)
    _save()
    _load_level()
    motion.slide_swap(board, 1)

func _previous() -> void:
    if not journey.is_empty() or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(board, -1)

## Sets one counter label; returns true when it now matches its target.
## Over target reads "4/3 +1", so too much liquid is stated in text, not colour.
func _set_counter(item: Label, actual: int, target: int, line_name: String = "") -> bool:
    var ok: bool = actual == target
    item.text = counter_text(actual, target)
    item.add_theme_color_override("font_color", Palette.FOCUS if ok else Palette.TEXT_ON_BG)
    if not line_name.is_empty():
        var spoken: String = tr("%s: %d of %d") % [line_name, actual, target]
        if actual > target:
            spoken += ", " + (tr("%d too many") % (actual - target))
        elif ok:
            spoken += ", " + tr("matched")
        item.accessibility_name = spoken
    return ok

## Counter text: "2/3" below target, "3/3 OK" matched, "4/3 +1" over target.
static func counter_text(actual: int, target: int) -> String:
    if actual == target:
        return TranslationServer.translate("%d/%d OK") % [actual, target]
    if actual > target:
        return "%d/%d +%d" % [actual, target, actual - target]
    return "%d/%d" % [actual, target]

func _refresh(animate: bool = true) -> void:
    if journey.is_empty():
        heading.text = tr("EXPERIMENT %d OF %d  •  %s") % [
            int(state["level"]) + 1, Factory.COUNT, str(level["name"])]
        _refresh_chapter_strip()
    else:
        heading.text = tr("TODAY'S BOARD  •  %s") % str(level["name"])
        chapter_strip.visible = false
        solved_label.visible = false
    help_label.visible = journey.is_empty() and int(state["level"]) == 0
    _refresh_milestones()
    var instant: bool = reduced_motion or not animate
    for i in range(tube_views.size()):
        tube_views[i].animate_fill(float(state["entries"][i]), FILL_SECONDS, instant)
    var lookup: Dictionary = Rules.cell_map(level)
    for id in range(16):
        var info: Array = lookup[id]
        var tube: int = int(info[0])
        var pos: int = int(info[1])
        var filled: bool = pos < int(state["entries"][tube])
        var item: Button = cells[id]
        item.accessibility_name = tr("Row %d, col %d, tube %d, %s, %s") % [
            int(id / 4) + 1, id % 4 + 1, tube + 1,
            tr("bulb") if pos == 0 else tr("tip"), tr("filled") if filled else tr("empty")]
    var actual: Dictionary = Rules.counts(level, state["entries"])
    var matched_rows: int = 0
    var matched_cols: int = 0
    var newly: Array = []
    for index in range(4):
        var row_ok: bool = _set_counter(row_labels[index], int(actual["rows"][index]),
            int(level["rows"][index]), tr("Row %d") % (index + 1))
        var col_ok: bool = _set_counter(col_labels[index], int(actual["cols"][index]),
            int(level["cols"][index]), tr("Column %d") % (index + 1))
        if row_ok:
            matched_rows += 1
            if not counter_ok[index]:
                newly.append(row_labels[index])
        if col_ok:
            matched_cols += 1
            if not counter_ok[4 + index]:
                newly.append(col_labels[index])
        counter_ok[index] = row_ok
        counter_ok[4 + index] = col_ok
    if animate:
        for label in newly:
            motion.sweep([label], Palette.FOCUS)
    progress_label.text = tr("%d of 4 rows · %d of 4 columns matched") % [matched_rows, matched_cols]
    var message: String = Rules.status(level, state["entries"])
    var solved: bool = Rules.complete(level, state["entries"])
    if solved:
        var note: String = HintLog.solved_note(_level_key())
        if not note.is_empty():
            message += " " + note
    feedback.text = message
    stamp.visible = solved
    var color: Color = Palette.INK
    if solved:
        color = Palette.SUCCESS
    elif Rules.over_target(level, state["entries"]):
        color = Palette.ERROR
    feedback.add_theme_color_override("font_color", color)
    feedback.add_theme_color_override("font_focus_color", color)
    feedback.add_theme_color_override("font_hover_pressed_color", color)
    undo_button.disabled = history.is_empty()
    hint_button.disabled = solved
    _update_daily_controls()

## Ten miniature thermometers for the current chapter, plus "n of m solved" on the chapter line.
func _refresh_chapter_strip() -> void:
    var index: int = int(state["level"])
    var unlocked: int = int(state["unlocked"])
    var complete: bool = Rules.complete(level, state["entries"])
    var slots: Array = ChapterStrip.solved_slots(index, unlocked, complete, Factory.COUNT)
    var solved_count: int = ChapterStrip.summary(index, unlocked, complete, Factory.COUNT)
    var chapter_start: int = (index / Chapters.SIZE) * Chapters.SIZE
    var in_chapter: int = mini(Chapters.SIZE, Factory.COUNT - chapter_start)
    solved_label.text = tr("%d of %d solved") % [solved_count, in_chapter]
    solved_label.visible = true
    chapter_strip.visible = true
    chapter_strip.set_state(slots, index % Chapters.SIZE)
    chapter_strip.accessibility_name = tr("%s: %d of %d boards solved") % [
        Chapters.name_of(index + 1), solved_count, in_chapter]

func _on_reduce_toggled(on: bool) -> void:
    reduced_motion = on
    motion.reduced_motion = on
    if not _save_reduced_motion(on):
        push_warning("Thermometer Studio could not save the motion setting.")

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

func _save_reduced_motion(on: bool) -> bool:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify({"reduced_motion": on}))
    file.close()
    return true

## While Today's board is on screen, the saved file holds the journey position.
func _save() -> void:
    var saved: Dictionary = state
    if not journey.is_empty():
        saved = state.duplicate()
        saved["level"] = journey["level"]
        saved["entries"] = journey["entries"]
        saved["unlocked"] = journey["unlocked"]
        if not DailyBoard.save(Daily.today(), true, state):
            push_warning("Thermometer Studio could not save today's board.")
    if not Progress.save(saved):
        push_warning("Thermometer Studio could not save locally.")

## One muted meta line: the chapter (journey boards only), then the badges and next goal.
func _refresh_milestones() -> void:
    var parts := PackedStringArray()
    if journey.is_empty():
        parts.append(Chapters.line(int(state["level"]) + 1, Factory.COUNT))
    for text in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if not str(text).is_empty():
            parts.append(str(text))
    chapter_label.text = "  •  ".join(parts)
    chapter_label.visible = not parts.is_empty()

## Button text, its accessibility text, the status line and the level controls for
## the current mode. Previous and Next are off during Today's board.
func _update_daily_controls() -> void:
    var in_daily: bool = not journey.is_empty()
    daily_button.text = tr("Back to my boards") if in_daily else tr("Today's board")
    daily_button.accessibility_name = daily_button.text
    daily_button.accessibility_description = tr(DAILY_BACK_HELP) if in_daily else tr(DAILY_HELP)
    daily_label.text = Daily.status_text(Daily.today())
    next_button.disabled = in_daily or not Progress.can_advance(state)
    # After a solve an enabled Next is the one filled action; otherwise it is quiet text.
    var solved: bool = Rules.complete(level, state["entries"])
    if solved and not next_button.disabled:
        _style_button(next_button, true)
    else:
        _style_quiet(next_button)
    prev_button.disabled = in_daily or int(state["level"]) == 0

## Board content on screen that is not UI text: the current board's name.
func localization_exempt() -> Array:
    return [str(level["name"])]

func _share() -> void:
    var message: String = tr("Thermometer Studio: can you balance experiment %d?") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    feedback.text = tr("Challenge text prepared. Browser clipboard permission may vary.")
