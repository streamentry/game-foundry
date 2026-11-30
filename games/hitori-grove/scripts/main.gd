extends Control
## Independently branded and controlled GDScript Hitori Grove research prototype.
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
const SETTINGS_PATH: String = "user://settings.json"
# Tokens from DESIGN.md (icon-matched dark forest palette).
const BG = Color("#0F2A1F")
const SURFACE = Color("#173A2B")
const SURFACE_ALT = Color("#22503C")
# Quiet ink: a paper board with inked squares (DESIGN.md section 2).
const PAPER = Color("#F3EEDD")
const PAPER_CARD = Color("#D9D1B8")
const PAPER_EDGE = Color("#8E8666")
const INK_BOARD = Color("#1A2A21")
const BLOCK = Color("#0C1B14")
const BLOCK_NUMERAL = Color("#86A08F")
const RING = Color("#2D6A4F")
const INK = Color("#E6F2DF")
const INK_MUTED = Color("#A8C6B0")
const INK_DISABLED = Color("#7A9784")
const ACCENT = Color("#A6E05A")
const ACCENT_INK = Color("#0B1F16")
const SUCCESS = Color("#7BD9A0")
const ERROR = Color("#FF9D8A")
const FOCUS = Color("#F5E68A")
const GRAIN_SEED: int = 20261130

var state: Dictionary = {}
## The saved journey while a daily board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note: String = ""
var level: Dictionary = {}
var history: Array = []
var cells: Array = []
var grid: GridContainer
var board_box: Control
var heading: Label
var chapter_label: Label
var status_label: Label
var progress_label: Label
var prev_button: Button
var next_button: Button
var undo_button: Button
var hint_button: Button
var badge_label: Label
var daily_button: Button
var daily_label: Label
var reduce_motion_toggle: CheckButton
var motion := Motion.new()

func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    motion.reduced_motion = _load_settings()
    var linked: int = _query_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    _build_ui()
    reduce_motion_toggle.set_pressed_no_signal(motion.reduced_motion)
    _load_level()
    # A player who closed the app while today's board was open comes back to it.
    if DailyBoard.was_open(Daily.today()):
        _enter_daily()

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
        push_warning("Hitori Grove could not save settings.")
        return
    file.store_string(JSON.stringify({"reduced_motion": motion.reduced_motion}))
    file.close()

func _on_reduce_motion_toggled(on: bool) -> void:
    motion.reduced_motion = on
    _save_settings()

func _text(message: String, size_px: int, color: Color = INK) -> Label:
    var item := Label.new()
    item.text = message
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", size_px)
    item.add_theme_color_override("font_color", color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    return item

func _box(fill: Color, radius: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.set_corner_radius_all(radius)
    return style

## Three roles (DESIGN.md section 5): primary (the one filled action), outline (secondary, the
## default) and quiet (text-only navigation). Nodes and callbacks never change with the role.
func _button(message: String, callback: Callable, primary: bool = false, quiet: bool = false) -> Button:
    var item := Button.new()
    item.text = message
    item.accessibility_name = tr(message)
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    item.add_theme_stylebox_override("focus", focus)
    if quiet:
        item.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
        item.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
        item.add_theme_stylebox_override("hover", _box(Color(INK, 0.08), 12))
        item.add_theme_stylebox_override("pressed", _box(Color(INK, 0.16), 12))
        _paint_text(item, INK_MUTED)
        # Disabled navigation is dimmer than enabled (4.8:1 on the ground), so it reads as unavailable.
        item.add_theme_color_override("font_disabled_color", INK_DISABLED)
    elif primary:
        item.add_theme_stylebox_override("normal", _box(ACCENT, 12))
        item.add_theme_stylebox_override("hover", _box(Color("#B8E86E"), 12))
        item.add_theme_stylebox_override("pressed", _box(Color("#8FC94A"), 12))
        item.add_theme_stylebox_override("disabled", _box(SURFACE, 12))
        _paint_text(item, ACCENT_INK)
    else:
        # Outline: transparent, 2 px ink border, ink text.
        var edge := StyleBoxFlat.new()
        edge.bg_color = Color(0, 0, 0, 0)
        edge.border_color = INK
        edge.set_border_width_all(2)
        edge.set_corner_radius_all(12)
        item.add_theme_stylebox_override("normal", edge)
        item.add_theme_stylebox_override("hover", _outline_veil(edge, 0.08))
        item.add_theme_stylebox_override("pressed", _outline_veil(edge, 0.16))
        var off := edge.duplicate() as StyleBoxFlat
        off.border_color = INK_MUTED
        item.add_theme_stylebox_override("disabled", off)
        _paint_text(item, INK)
    item.pressed.connect(callback)
    return item

## Tonal (Undo only, DESIGN.md section 5): paper-card fill, 1 px ink border, dark board ink text.
func _style_tonal(item: Button) -> void:
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var box := StyleBoxFlat.new()
        box.bg_color = PAPER_CARD
        if mode == "hover":
            box.bg_color = PAPER_CARD.lightened(0.08)
        elif mode == "pressed":
            box.bg_color = PAPER_CARD.darkened(0.12)
        elif mode == "disabled":
            box.bg_color = SURFACE
        box.border_color = INK_MUTED if mode == "disabled" else INK
        box.set_border_width_all(1)
        box.set_corner_radius_all(12)
        item.add_theme_stylebox_override(mode, box)
    _paint_text(item, INK_BOARD)
    item.add_theme_color_override("font_disabled_color", INK_MUTED)

func _outline_veil(edge: StyleBoxFlat, alpha: float) -> StyleBoxFlat:
    var veil := edge.duplicate() as StyleBoxFlat
    veil.bg_color = Color(INK, alpha)
    return veil

func _paint_text(item: Button, color: Color) -> void:
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
        item.add_theme_color_override(mode, color)
    item.add_theme_color_override("font_disabled_color", INK_MUTED)

func _row() -> HBoxContainer:
    var item := HBoxContainer.new()
    item.add_theme_constant_override("separation", 8)
    return item

func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = BG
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
    scroll.add_child(margin)
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for item in [["margin_left", 18], ["margin_right", 18], ["margin_top", 24], ["margin_bottom", 24]]:
        margin.add_theme_constant_override(item[0], item[1])
    var column := VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation", 12)
    column.add_child(_text("HITORI GROVE / QUIET INK", 16, ACCENT))
    column.add_child(_text("Leave only one of each.", 27))
    column.add_child(_text("Shade repeated numbers, but never two touching sides. Unshaded squares must stay connected. Tap: shade → keep mark → plain.", 16))
    heading = _text("", 16)
    column.add_child(heading)
    # The chapter and badge lines share one muted meta line (chapter_label); badge_label keeps the badge text, hidden.
    chapter_label = _text("", 16, INK_MUTED)
    column.add_child(chapter_label)
    badge_label = _text("", 16, INK_MUTED)
    badge_label.visible = false
    column.add_child(badge_label)
    var centered := CenterContainer.new()
    column.add_child(centered)
    board_box = centered
    grid = GridContainer.new()
    grid.columns = 4
    grid.add_theme_constant_override("h_separation", 4)
    # Columns and cell sides are set per level in _load_level().
    grid.add_theme_constant_override("v_separation", 4)
    var card := PanelContainer.new()
    card.add_theme_stylebox_override("panel", _card_box())
    card.draw.connect(_draw_grain.bind(card))
    card.resized.connect(card.queue_redraw)
    centered.add_child(card)
    card.add_child(grid)
    progress_label = _text("", 16)
    column.add_child(progress_label)
    status_label = _text("", 16)
    column.add_child(status_label)
    # Utility row in the order Undo, Hint, Restart: Undo is the one tonal button, Restart always last.
    var buttons := _row()
    undo_button = _button("Undo", _undo)
    _style_tonal(undo_button)
    buttons.add_child(undo_button)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to shade one square.")
    buttons.add_child(hint_button)
    buttons.add_child(_button("Restart", _restart))
    column.add_child(buttons)
    # One quiet flow row: one line at normal text, wrapping (never clipping) at larger text.
    var nav := HFlowContainer.new()
    nav.add_theme_constant_override("h_separation", 16)
    nav.add_theme_constant_override("v_separation", 0)
    prev_button = _button("Previous", _previous, false, true)
    next_button = _button("Next puzzle", _next, false, true)
    daily_button = _button("Today's board", _toggle_daily, false, true)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    nav.add_child(prev_button)
    nav.add_child(next_button)
    nav.add_child(daily_button)
    column.add_child(nav)
    daily_label = _text("", 16, INK_MUTED)
    column.add_child(daily_label)
    column.add_child(_button("Copy challenge", _share, false, true))
    reduce_motion_toggle = CheckButton.new()
    reduce_motion_toggle.text = "Reduce motion"
    reduce_motion_toggle.accessibility_name = tr("Reduce motion")
    reduce_motion_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_motion_toggle.add_theme_font_size_override("font_size", 16)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        reduce_motion_toggle.add_theme_color_override(mode, INK)
    reduce_motion_toggle.toggled.connect(_on_reduce_motion_toggled)
    column.add_child(reduce_motion_toggle)
    column.add_child(_text(tr("No countdown, ads, or score penalty."), 16, INK_MUTED))

## A square's state is its shape, not only its colour: shaded = solid inked block with a
## knocked-back numeral and brushed strokes; kept = paper with a drawn ring; plain = paper.
func _style_cell(cell: Button, mark: int) -> void:
    var shaded := mark == 1
    var fill := BLOCK if shaded else PAPER
    var border := BLOCK if shaded else PAPER_EDGE
    for mode in ["normal", "disabled"]:
        var style := _box(fill, 6)
        style.border_color = border
        style.set_border_width_all(2)
        cell.add_theme_stylebox_override(mode, style)
    # Hover and pressed shift the fill so touch feedback is visible.
    var hover := _box(fill.lightened(0.08) if shaded else fill.darkened(0.04), 6)
    hover.border_color = border
    hover.set_border_width_all(2)
    cell.add_theme_stylebox_override("hover", hover)
    var pressed := _box(fill.lightened(0.04) if shaded else fill.darkened(0.1), 6)
    pressed.border_color = border
    pressed.set_border_width_all(2)
    cell.add_theme_stylebox_override("pressed", pressed)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = FOCUS if shaded else INK_BOARD
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(6)
    cell.add_theme_stylebox_override("focus", focus)
    var ink := BLOCK_NUMERAL if shaded else INK_BOARD
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        cell.add_theme_color_override(mode, ink)
    cell.set_meta(&"mark", mark)
    cell.queue_redraw()


## Drawn marks sit on top of the square's style: brushed strokes on a shaded square and
## a ring around the number on a kept square. Both are shapes, so grayscale keeps them.
func _draw_mark(cell: Button) -> void:
    var mark: int = int(cell.get_meta(&"mark", 0))
    var box := cell.size
    if mark == 1:
        var step: float = box.x * 0.18
        for i in range(-1, 8):
            var x: float = float(i) * step
            cell.draw_line(Vector2(x, box.y), Vector2(x + box.y * 0.6, 0.0), Color(1.0, 1.0, 1.0, 0.05), 2.0, true)
    elif mark == 2:
        cell.draw_arc(box * 0.5, minf(box.x, box.y) * 0.34, 0.0, TAU, 48, RING, 3.0, true)


func _card_box() -> StyleBoxFlat:
    var card := _box(PAPER_CARD, 10)
    card.set_content_margin_all(12)
    return card


## Faint paper grain under the squares, from a fixed seed so every redraw is the same.
func _draw_grain(card: Control) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = GRAIN_SEED
    var box := card.size
    for i in range(int(box.x * box.y / 160.0)):
        var at := Vector2(rng.randf() * box.x, rng.randf() * box.y)
        var speck := Vector2.ONE * (2.0 if rng.randf() < 0.15 else 1.0)
        var tone := Color(0.25, 0.2, 0.08, 0.08) if rng.randf() < 0.6 else Color(1.0, 1.0, 1.0, 0.14)
        card.draw_rect(Rect2(at, speck), tone)


## Cell side for an n x n board. Sized so the grid fits a 360-px content width
## (414-px phone minus margins) and no cell drops below 44 px; 4x4 keeps 77 px.
func _cell_side(side: int) -> float:
    var gap: float = 4.0
    var fit: float = floorf((360.0 - gap * float(side - 1)) / float(side))
    return clampf(fit, 44.0, 77.0)

func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    history.clear()
    solve_note = ""
    for old in grid.get_children():
        grid.remove_child(old)
        old.queue_free()
    cells.clear()
    HintLog.reset_pending()
    var side: int = int(level["size"])
    grid.columns = side
    var cell_px: float = _cell_side(side)
    for index in range(side * side):
        var cell := Button.new()
        cell.custom_minimum_size = Vector2(cell_px, cell_px)
        cell.clip_contents = true
        cell.focus_mode = Control.FOCUS_ALL
        cell.draw.connect(_draw_mark.bind(cell))
        cell.add_theme_font_size_override("font_size", mini(24, floori(cell_px * 0.36)))
        cell.pressed.connect(_tap.bind(index))
        grid.add_child(cell)
        cells.append(cell)
    _refresh()
    motion.stagger_in(cells)

func _tap(index: int) -> void:
    motion.press(cells[index])
    var next: int = (int(state["entries"][index]) + 1) % 3
    _set_entry(index, next)

## One undoable mark change, used by taps and by Hint reveals.
func _set_entry(index: int, next: int) -> void:
    history.append(state["entries"].duplicate())
    if history.size() > 64:
        history.pop_front()
    var was_solved: bool = Rules.complete(level, state["entries"])
    if not Progress.update(state, index, next):
        history.pop_back()
        return
    if _in_daily():
        state["unlocked"] = journey_state["unlocked"]   # a daily board never unlocks journey boards
    if not was_solved and Rules.complete(level, state["entries"]):
        _on_solved()
    _save()
    _refresh()
    motion.pop(cells[index])
    if Rules.complete(level, state["entries"]):
        if not was_solved:
            motion.sweep(cells, ACCENT)
            motion.celebrate(self, grid.get_global_rect().get_center(), [ACCENT, SUCCESS, INK])
    elif _has_conflict():
        motion.shake(cells[index])


## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved() -> void:
    solve_note = ""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        var notes: PackedStringArray = []
        var milestone: String = Milestones.record(str(int(state["level"])), Factory.COUNT)
        if milestone != "":
            notes.append(milestone)
        var number: int = int(state["level"]) + 1
        if Chapters.is_last_in_chapter(number, Factory.COUNT):
            notes.append(str(TranslationServer.translate("Chapter complete: %s.")) % Chapters.name_of(number))
        solve_note = " ".join(notes)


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


## One muted meta line: the chapter (journey only) and the badge goal, joined by "  •  ".
func _refresh_chapter() -> void:
    var parts: PackedStringArray = []
    if not _in_daily():
        parts.append(Chapters.line(int(state["level"]) + 1, Factory.COUNT))
    if badge_label.text != "":
        parts.append(badge_label.text)
    chapter_label.text = "  •  ".join(parts)
    chapter_label.visible = not parts.is_empty()

## First press points at a wrong mark or the line with the next shade; second press
## shades that one square through _set_entry, so Undo and saving still work.
func _hint() -> void:
    if Rules.complete(level, state["entries"]):
        return
    var index: int = int(state["level"])
    var hint: Dictionary = Hints.next_hint(level, state["entries"], Factory.reference_shades(index))
    var action: String = HintLog.step(_level_key(), str(state["entries"]), hint)
    if action == "reveal":
        var cell_index: int = int(hint["cells"][0])
        _set_entry(cell_index, int(hint["value"]))
        if not Rules.complete(level, state["entries"]):
            status_label.text = str(hint["reveal_text"])
            status_label.add_theme_color_override("font_color", ACCENT)
            status_label.add_theme_color_override("font_focus_color", ACCENT)
            status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)
        (cells[cell_index] as Button).grab_focus()
        return
    status_label.text = str(hint["text"])
    status_label.add_theme_color_override("font_color", ACCENT)
    status_label.add_theme_color_override("font_focus_color", ACCENT)
    status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)
    Feedback.play("tap", self)
    for i in hint["area"]:
        motion.pulse(cells[int(i)], 0.08)
    if hint["kind"] == "mistake":
        (cells[int(hint["cells"][0])] as Button).grab_focus()
    elif not hint["area"].is_empty():
        (cells[int(hint["area"][0])] as Button).grab_focus()

func _has_conflict() -> bool:
    # A tap that creates a touching pair or cuts the white path is a rule conflict.
    return not Rules.no_adjacent_shades(state["entries"]) or not Rules.whites_connected(state["entries"])

func _undo() -> void:
    if history.is_empty():
        return
    var before: Array = state["entries"]
    state["entries"] = history.pop_back()
    _save()
    _refresh()
    for index in range(cells.size()):
        if int(before[index]) != int(state["entries"][index]):
            motion.pop(cells[index])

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

func _refresh() -> void:
    if _in_daily():
        heading.text = tr("TODAY'S BOARD   •   %s") % str(level["name"])
    else:
        heading.text = tr("ROUND %d OF %d   •   %s") % [
            int(state["level"]) + 1, Factory.COUNT, str(level["name"])]
    _refresh_badges()
    _refresh_daily()
    _refresh_chapter()
    for index in range(cells.size()):
        var cell: Button = cells[index]
        var value: int = int(level["numbers"][index])
        var mark: int = int(state["entries"][index])
        cell.text = str(value)
        var side: int = int(level["size"])
        cell.accessibility_name = tr("Row %d, column %d, number %d, %s") % [
            int(index / side) + 1, index % side + 1, value,
            tr("shaded") if mark == 1 else (tr("marked keep") if mark == 2 else tr("unmarked"))]
        _style_cell(cell, mark)
    var shades: int = 0
    for entry in state["entries"]:
        if int(entry) == 1:
            shades += 1
    progress_label.text = tr("%d shaded squares") % shades
    status_label.text = Rules.status(level, state["entries"])
    var solved: bool = Rules.complete(level, state["entries"])
    if solved and HintLog.used(_level_key()) > 0:
        status_label.text += " " + HintLog.solved_note(_level_key())
    if solved and solve_note != "":
        status_label.text += " " + solve_note
    var status_color := SUCCESS if solved else (ERROR if _has_conflict() else INK)
    status_label.add_theme_color_override("font_color", status_color)
    status_label.add_theme_color_override("font_focus_color", status_color)
    status_label.add_theme_color_override("font_hover_pressed_color", status_color)
    hint_button.disabled = solved
    undo_button.disabled = history.is_empty()
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    prev_button.disabled = _in_daily() or int(state["level"]) == 0
    # After a solve, Next is the one filled action; otherwise it reads as navigation.
    if solved and not next_button.disabled:
        next_button.add_theme_stylebox_override("normal", _box(ACCENT, 12))
        next_button.add_theme_stylebox_override("hover", _box(Color("#B8E86E"), 12))
        next_button.add_theme_stylebox_override("pressed", _box(Color("#8FC94A"), 12))
        next_button.add_theme_stylebox_override("disabled", _box(SURFACE, 12))
        _paint_text(next_button, ACCENT_INK)
    else:
        next_button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
        next_button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
        next_button.add_theme_stylebox_override("hover", _box(Color(INK, 0.08), 12))
        next_button.add_theme_stylebox_override("pressed", _box(Color(INK, 0.16), 12))
        _paint_text(next_button, INK_MUTED)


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
    # Today's board keeps its own copy (G7); the journey save is only written from the journey copy.
    if _in_daily():
        DailyBoard.save(Daily.today(), true, state)
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning("Hitori Grove could not save locally.")

func _share() -> void:
    var message: String = tr("Hitori Grove: can you solve round %d?") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    status_label.text = tr("Challenge text copied where clipboard access is allowed.")

## Board content on screen that is not UI text: the current board name.
func localization_exempt() -> Array:
    var board_name: String = str(level.get("name", ""))
    return [] if board_name == "" else [board_name]
