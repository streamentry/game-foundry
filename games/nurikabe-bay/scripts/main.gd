extends Control
## Nurikabe Bay: no-timer sea/island deduction with true flood-fill rules.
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
const SETTINGS_PATH: String = "user://settings.json"
const DAILY_HELP: String = "Plays the same board as everyone today. Does not change your progress."
const BACK_HELP: String = "Returns to your place in the bays. Your progress is unchanged."
const PAPER = Color("#F7F6EE")
const SURFACE = Color("#FFFFFF")
const INK = Color("#304543")
const INK_MUTED = Color("#4D5F5D")
const ACCENT = Color("#28617A")
const SAND = Color("#F1DFB9")
const TONAL = Color("#CFE0E8")
const SEA = Color("#315D79")
const SUCCESS = Color("#2E6B4E")
const ERROR = Color("#9B2D2D")
const BORDER = Color("#BBC8BB")
const LIT_SEA = Color(1.15, 1.2, 1.3)
const PENDING = Color("#FFFFFF")
const WHITE = Color("#FFFFFF")
## Board width budget for a 414-px phone after 18-px side gutters. Tiles shrink
## with the board side (never below 44 px) and tile numbers stay at least 16 px.
## On narrower screens (375 px) the budget shrinks to fit the page gutters and the tray padding.
const BOARD_WIDTH_BUDGET: float = 360.0
const PAGE_GUTTER: float = 18.0
const TRAY_PADDING: float = 12.0
const TILE_MAX: float = 76.0
const TILE_MIN: float = 44.0

var state: Dictionary = {}
var level: Dictionary = {}
var side: int = 4
var cells: Array = []
var history: Array = []
var board_grid: GridContainer
var board_frame: PanelContainer
var heading: Label
var feedback: Label
var progress_label: Label
var undo_button: Button
var hint_button: Button
var next_button: Button
var prev_button: Button
var daily_button: Button
var daily_label: Label
var badge_label: Label
var chapter_label: Label
var help_label: Label
var reduce_toggle: CheckButton
var motion := Motion.new()
## Today's board runs on a copy of the journey save that is never written to disk.
## `journey_state` keeps the journey position and unlocks while it is active.
var daily_active: bool = false
var journey_state: Dictionary = {}
## First-bay coach step (1-3 while teaching, 4 when finished or dismissed).
var coach_step: int = 4
var coach_panel: PanelContainer
var coach_label: Label

func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    var linked: int = _linked_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    motion.reduced_motion = _load_reduced_motion()
    coach_step = Coach.load_step()
    # A player who already solved bay 1 never sees the coach; this is not saved.
    if int(state["unlocked"]) > 1:
        coach_step = Coach.DONE
    _build_ui()
    reduce_toggle.set_pressed_no_signal(motion.reduced_motion)
    _load_level()
    get_viewport().size_changed.connect(_fit_board)
    # A player who closed the app mid-daily comes back to today's board (QA G7).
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

func _load_reduced_motion() -> bool:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return false
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        return false
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return false
    return (parser.data as Dictionary).get("reduced_motion", false) == true

func _save_settings(on: bool) -> void:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Nurikabe Bay settings could not be saved locally.")
        return
    file.store_string(JSON.stringify({"reduced_motion": on}))
    file.close()

func _set_reduced_motion(on: bool) -> void:
    motion.reduced_motion = on
    reduce_toggle.set_pressed_no_signal(on)
    _save_settings(on)

func _label(value: String, size_px: int, color: Color = INK) -> Label:
    var item := Label.new()
    item.text = value
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", size_px)
    item.add_theme_color_override("font_color", color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    return item

func _raised(color: Color, shadow: int = 3) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.set_corner_radius_all(12)
    style.shadow_color = Color(0.08, 0.16, 0.2, 0.18)
    style.shadow_size = shadow
    style.shadow_offset = Vector2(0, 2)
    return style

## Three roles (DESIGN.md section 5): primary (the one filled action), outline (secondary, the
## default) and quiet (text-only navigation). Nodes and callbacks never change with the role.
func _button(value: String, callback: Callable, primary: bool = false, quiet: bool = false) -> Button:
    var item := Button.new()
    item.text = value
    item.accessibility_name = tr(value)
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = ACCENT
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    item.add_theme_stylebox_override("focus", focus)
    if quiet:
        _style_quiet(item)
    elif primary:
        _style_primary(item)
    else:
        _style_outline(item)
    item.pressed.connect(callback)
    return item

func _style_primary(item: Button) -> void:
    item.add_theme_stylebox_override("normal", _raised(ACCENT))
    item.add_theme_stylebox_override("hover", _raised(ACCENT.lightened(0.08)))
    item.add_theme_stylebox_override("pressed", _raised(ACCENT.darkened(0.12), 1))
    item.add_theme_stylebox_override("disabled", _raised(ACCENT.lerp(PAPER, 0.55), 0))
    _paint_text(item, WHITE)

## Outline: transparent fill, 2 px ink border, ink text.
func _style_outline(item: Button) -> void:
    var edge := StyleBoxFlat.new()
    edge.bg_color = Color(0, 0, 0, 0)
    edge.border_color = INK
    edge.set_border_width_all(2)
    edge.set_corner_radius_all(12)
    item.add_theme_stylebox_override("normal", edge)
    item.add_theme_stylebox_override("hover", _veil(edge, 0.08))
    item.add_theme_stylebox_override("pressed", _veil(edge, 0.16))
    var off := edge.duplicate() as StyleBoxFlat
    off.border_color = INK_MUTED
    item.add_theme_stylebox_override("disabled", off)
    _paint_text(item, INK)

## Tonal (Undo only, DESIGN.md section 5): pale accent-blue fill, 1 px ink border, ink label.
func _style_tonal(item: Button) -> void:
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var box := StyleBoxFlat.new()
        box.bg_color = TONAL
        if mode == "hover":
            box.bg_color = TONAL.lightened(0.08)
        elif mode == "pressed":
            box.bg_color = TONAL.darkened(0.12)
        elif mode == "disabled":
            box.bg_color = Color(TONAL, 0.5)
        box.border_color = INK_MUTED if mode == "disabled" else INK
        box.set_border_width_all(1)
        box.set_corner_radius_all(12)
        item.add_theme_stylebox_override(mode, box)
    _paint_text(item, INK)
    item.add_theme_color_override("font_disabled_color", INK_MUTED)

## Quiet: no fill, no border, muted text; the hit area stays 54 px tall.
func _style_quiet(item: Button) -> void:
    var empty := StyleBoxEmpty.new()
    item.add_theme_stylebox_override("normal", empty)
    item.add_theme_stylebox_override("disabled", empty)
    var clear := StyleBoxFlat.new()
    clear.bg_color = Color(0, 0, 0, 0)
    item.add_theme_stylebox_override("hover", _veil(clear, 0.08))
    item.add_theme_stylebox_override("pressed", _veil(clear, 0.16))
    _paint_text(item, INK_MUTED)

func _veil(base: StyleBoxFlat, alpha: float) -> StyleBoxFlat:
    var veil := base.duplicate() as StyleBoxFlat
    veil.bg_color = Color(INK, alpha)
    veil.set_corner_radius_all(12)
    return veil

func _paint_text(item: Button, color: Color) -> void:
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
        item.add_theme_color_override(mode, color)
    item.add_theme_color_override("font_disabled_color", INK_MUTED)

func _row() -> HBoxContainer:
    var result := HBoxContainer.new()
    result.add_theme_constant_override("separation", 8)
    return result

func _build_coach_panel() -> PanelContainer:
    var style := StyleBoxFlat.new()
    style.bg_color = SAND
    style.set_corner_radius_all(12)
    style.set_content_margin_all(10)
    style.set_border_width_all(2)
    style.border_color = ACCENT
    coach_panel = PanelContainer.new()
    coach_panel.add_theme_stylebox_override("panel", style)
    # One compact row (tip, then "Got it") so the board stays in view on a 667-pt phone.
    var line := _row()
    coach_panel.add_child(line)
    coach_label = _label("", 16, INK)
    coach_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    coach_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    line.add_child(coach_label)
    var dismiss := _button("Got it", _dismiss_coach, true)
    dismiss.accessibility_description = tr("Hides these tips for good.")
    dismiss.size_flags_horizontal = Control.SIZE_SHRINK_END
    dismiss.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    dismiss.custom_minimum_size = Vector2(88, 48)
    line.add_child(dismiss)
    return coach_panel

func _dismiss_coach() -> void:
    coach_step = Coach.DONE
    Coach.save_step(Coach.DONE)
    _update_coach()

func _update_coach() -> void:
    if coach_panel == null or coach_label == null:
        return
    coach_panel.visible = coach_step < Coach.DONE and not daily_active and int(state["level"]) == 0
    coach_label.text = Coach.text_for(coach_step)
    if help_label != null:
        help_label.visible = _help_visible()

## The first-bay help line repeats the coach's first tip, so it waits until the coach is done.
func _help_visible() -> bool:
    return not daily_active and int(state["level"]) == 0 and coach_step >= Coach.DONE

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
    for kv in [["margin_left", 18], ["margin_right", 18], ["margin_top", 24], ["margin_bottom", 22]]:
        margin.add_theme_constant_override(kv[0], kv[1])
    var column := VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation", 13)
    column.add_child(_label("NURIKABE BAY / ISLANDS & SEA", 16, INK_MUTED))
    column.add_child(_label("Let every island find its shore.", 28))
    column.add_child(_label("Each number sits in its own island of exactly that many squares. Islands never touch along an edge. The sea stays connected without any 2×2 all-sea block.", 16))
    heading = _label("", 16)
    column.add_child(heading)
    chapter_label = _label("", 16, INK_MUTED)
    column.add_child(chapter_label)
    badge_label = _label("", 16, INK_MUTED)
    column.add_child(badge_label)
    column.add_child(_build_coach_panel())
    var centered := CenterContainer.new()
    column.add_child(centered)
    # The board is one tray with the cells set edge to edge, so sea reads as one body of water.
    board_frame = PanelContainer.new()
    var tray := StyleBoxFlat.new()
    tray.bg_color = INK
    tray.set_corner_radius_all(14)
    tray.shadow_color = Color(0.08, 0.16, 0.2, 0.28)
    tray.shadow_size = 8
    tray.shadow_offset = Vector2(0, 4)
    tray.content_margin_left = 6
    tray.content_margin_top = 6
    tray.content_margin_right = 6
    tray.content_margin_bottom = 6
    board_frame.add_theme_stylebox_override("panel", tray)
    centered.add_child(board_frame)
    board_grid = GridContainer.new()
    board_grid.columns = 4
    board_grid.add_theme_constant_override("h_separation", 0)
    board_grid.add_theme_constant_override("v_separation", 0)
    board_frame.add_child(board_grid)
    progress_label = _label("", 16)
    column.add_child(progress_label)
    feedback = _label("", 16)
    column.add_child(feedback)
    # Shown on journey bay 1 only (see _refresh).
    help_label = _label("Tap each blank square: sea → island → blank.", 16, INK_MUTED)
    column.add_child(help_label)
    var controls := _row()
    undo_button = _button("Undo", _undo)
    _style_tonal(undo_button)
    controls.add_child(undo_button)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to fill in one square.")
    controls.add_child(hint_button)
    controls.add_child(_button("Restart", _restart))
    column.add_child(controls)
    # One quiet flow row: one line at normal text, wrapping (never clipping) at larger text.
    var navigation := HFlowContainer.new()
    navigation.add_theme_constant_override("h_separation", 16)
    navigation.add_theme_constant_override("v_separation", 0)
    prev_button = _button("Previous", _previous, false, true)
    next_button = _button("Next bay", _next, false, true)
    daily_button = _button("Today's board", _toggle_daily, false, true)
    daily_button.accessibility_description = DAILY_HELP
    navigation.add_child(prev_button)
    navigation.add_child(next_button)
    navigation.add_child(daily_button)
    column.add_child(navigation)
    daily_label = _label("", 16, INK_MUTED)
    column.add_child(daily_label)
    # Settings sit below the navigation row, never between the actions and the bay.
    reduce_toggle = CheckButton.new()
    reduce_toggle.text = "Reduce motion"
    reduce_toggle.accessibility_name = tr("Reduce motion")
    reduce_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_toggle.add_theme_font_size_override("font_size", 16)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        reduce_toggle.add_theme_color_override(mode, INK)
    reduce_toggle.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_toggle)
    column.add_child(_button("Copy this challenge", _share, false, true))
    column.add_child(_label(tr("No timer, no penalty."), 16, INK_MUTED))

func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    side = int(level["size"])
    history.clear()
    for child in board_grid.get_children():
        board_grid.remove_child(child)
        child.queue_free()
    cells.clear()
    board_grid.columns = side
    for i in range(side * side):
        var item := Button.new()
        item.focus_mode = Control.FOCUS_ALL
        item.pressed.connect(_tap.bind(i))
        board_grid.add_child(item)
        cells.append(item)
    _fit_board()
    _refresh()
    motion.stagger_in(cells)

## Tile edge in px: the board budget split across the columns, clamped to the touch floor
## and the design maximum. 414 px and wider keep the original size; 375 px shrinks to fit.
func _tile_px() -> float:
    var viewport_w: float = get_viewport().get_visible_rect().size.x
    var page_budget: float = viewport_w - 2.0 * PAGE_GUTTER - TRAY_PADDING
    var budget: float = minf(BOARD_WIDTH_BUDGET, page_budget)
    return clampf(floorf(budget / side), TILE_MIN, TILE_MAX)

## Re-applies the tile size and number size to every cell (on load and on resize).
func _fit_board() -> void:
    if cells.is_empty() or side <= 0:
        return
    var tile: float = _tile_px()
    var number_size: int = clampi(int(tile * 0.36), 16, 27)
    for item in cells:
        (item as Button).custom_minimum_size = Vector2(tile, tile)
        (item as Button).add_theme_font_size_override("font_size", number_size)

func _tile_style(item: Button, color: Color, foreground: Color, alert: bool = false) -> void:
    var surface := _raised(color, 2)
    surface.border_color = ERROR if alert else BORDER
    surface.set_border_width_all(3 if alert else 2)
    surface.set_corner_radius_all(12)
    for mode in ["normal", "hover", "pressed", "disabled"]:
        item.add_theme_stylebox_override(mode, surface)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    # Focus ring must contrast with the tile it sits on: white on sea, accent elsewhere.
    focus.border_color = WHITE if color == SEA else ACCENT
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    item.add_theme_stylebox_override("focus", focus)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, foreground)

func _tap(id: int) -> void:
    if Rules.clues_by_cell(level).has(id):
        return
    motion.press(cells[id])
    _set_entry(id, (int(state["entries"][id]) + 1) % 3)

## One classification change through the undo history. Taps and hints both use it.
func _set_entry(id: int, value: int) -> void:
    var was_complete: bool = Rules.complete(level, state["entries"])
    var before_islands: Dictionary = Rules.sized_islands(level, state["entries"])
    history.append({"entries": state["entries"].duplicate(), "unlocked": int(state["unlocked"])})
    if history.size() > 50:
        history.pop_front()
    if not Progress.update(state, id, value):
        history.pop_back()
        return
    var milestone: String = _record_solve(Rules.complete(level, state["entries"]) and not was_complete)
    if not daily_active and int(state["level"]) == 0 and coach_step < Coach.DONE:
        var nxt: int = Coach.advance(coach_step, state["entries"], Rules.clues_by_cell(level), Rules.complete(level, state["entries"]))
        if nxt != coach_step:
            coach_step = nxt
            Coach.save_step(nxt)
    _save()
    _refresh()
    if milestone != "":
        feedback.text += " " + milestone
    motion.pop(cells[id])
    _react(id, was_complete, before_islands)

## A newly solved board: a daily board updates the streak, a journey board
## updates the badges. Returns the badge line to show, or "".
func _record_solve(newly_solved: bool) -> String:
    if not newly_solved:
        return ""
    if daily_active:
        Daily.record_solve(Daily.today())
        return ""
    var note: String = Milestones.record(str(int(state["level"])), Factory.COUNT)
    if Chapters.is_last_in_chapter(int(state["level"]), Factory.COUNT):
        note = (note + " " + (tr("Chapter complete: %s.") % Chapters.name_of(int(state["level"])))).strip_edges()
    return note

## Key for hints and solve notes: the daily key on today's board, else the bay index.
func _level_key() -> String:
    if daily_active:
        return Daily.level_key(Daily.today())
    return str(int(state["level"]))

func _toggle_daily() -> void:
    if daily_active:
        _back_to_journey()
    else:
        _start_daily()

## Plays today's board without touching the journey save. The board index is
## computed from the date, so every device shows the same board.
func _start_daily() -> void:
    journey_state = state.duplicate(true)
    state = journey_state.duplicate(true)
    daily_active = true
    HintLog.reset_pending()
    var index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    Progress.set_level(state, index)
    var saved: Dictionary = _saved_daily(index)
    if not saved.is_empty():
        state["entries"] = saved["entries"]
    _load_level()
    DailyBoard.save(Daily.today(), true, state)

## Today's saved entries for board `index`, when they pass the journey's own save
## validation (never trusted as read). Returns {} otherwise, so the board starts fresh.
func _saved_daily(index: int) -> Dictionary:
    var raw: Dictionary = DailyBoard.state_for(Daily.today())
    if raw.is_empty():
        return {}
    raw["unlocked"] = Factory.COUNT   # validation only; the journey's unlocked is kept
    var checked: Dictionary = Progress.validated(raw)
    # validated() falls back to fresh() (unlocked 1) when the save is not valid.
    if int(checked["unlocked"]) != Factory.COUNT or int(checked["level"]) != index:
        return {}
    return checked

func _back_to_journey() -> void:
    DailyBoard.save(Daily.today(), false, state)
    daily_active = false
    HintLog.reset_pending()
    state = journey_state
    journey_state = {}
    _load_level()

func _hint() -> void:
    var index: int = int(state["level"])
    var key: String = _level_key()
    var hint: Dictionary = Hints.next_hint(level, state["entries"], Factory.reference_solution(index))
    var action: String = HintLog.step(key, str(state["entries"]), hint)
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
    if not hint["cells"].is_empty():
        (cells[int(hint["cells"][0])] as Button).grab_focus()

func _react(id: int, was_complete: bool, before_islands: Dictionary) -> void:
    if _is_conflict(Rules.status_code(level, state["entries"])):
        motion.shake(cells[id])
    if Rules.complete(level, state["entries"]):
        if not was_complete:
            motion.sweep(cells, LIT_SEA)
            motion.celebrate(self, board_grid.get_global_rect().get_center(), [ACCENT, SUCCESS, SURFACE])
        return
    var after_islands: Dictionary = Rules.sized_islands(level, state["entries"])
    for clue_id in after_islands:
        if not before_islands.has(clue_id):
            motion.sweep(_cells_for(after_islands[clue_id]), LIT_SEA)

func _cells_for(ids: Array) -> Array:
    var result: Array = []
    for id in ids:
        result.append(cells[int(id)])
    return result

## True for the three rule-breaking status codes from rules.gd (language-free).
func _is_conflict(code: String) -> bool:
    return code in ["block", "touching", "too_big"]

func _undo() -> void:
    if history.is_empty():
        return
    var past: Dictionary = history.pop_back()
    state["entries"] = past["entries"]
    # Undoing the solving move also re-locks the next bay, so Next never skips an unsolved board.
    state["unlocked"] = past["unlocked"]
    _save()
    _refresh()

## Restart clears every classified square as one undoable step, so a mistaken reset can be taken back.
func _restart() -> void:
    var blank: Array = Rules.blank(level)
    if state["entries"] == blank:
        _refresh()
        return
    history.append({"entries": state["entries"].duplicate(), "unlocked": int(state["unlocked"])})
    if history.size() > 50:
        history.pop_front()
    state["entries"] = blank
    _save()
    _refresh()
    motion.stagger_in(cells)
    feedback.text = tr("Squares cleared. Undo brings them back.")

func _next() -> void:
    if daily_active or not Progress.can_advance(state):
        return
    Progress.set_level(state, int(state["level"]) + 1)
    _save()
    _load_level()
    motion.slide_swap(board_frame, 1)

func _previous() -> void:
    if daily_active or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(board_frame, -1)

func _refresh() -> void:
    if daily_active:
        heading.text = tr("TODAY'S BOARD  •  %s") % str(level["name"])
    else:
        heading.text = tr("BAY %d OF %d  •  %s") % [
            int(state["level"]) + 1, Factory.COUNT, str(level["name"])]
    chapter_label.visible = not daily_active
    chapter_label.text = "" if daily_active else Chapters.line(int(state["level"]), Factory.COUNT)
    help_label.visible = _help_visible()
    var known: Dictionary = Rules.clues_by_cell(level)
    var bad: Array = Rules.conflict_cells(level, state["entries"])
    var finished: Dictionary = Rules.sized_islands(level, state["entries"])
    var decided: int = 0
    for id in range(side * side):
        var item: Button = cells[id]
        var fixed: bool = known.has(id)
        var v: int = int(state["entries"][id])
        var land: bool = fixed or v == 2
        var fill: Color = SEA if v == 1 else (SAND if land else PENDING)
        var ink: Color = WHITE if v == 1 else INK
        if v != 0:
            decided += 1
        var alert: bool = bad.has(id)
        item.disabled = fixed
        item.text = str(known[id]) if fixed else ("≈" if v == 1 else ("◆" if v == 2 else "·"))
        item.accessibility_name = tr("Row %d, column %d, %s") % [
            int(id / side) + 1, id % side + 1,
            ((tr("fixed island %d, finished") if finished.has(id) else tr("fixed island %d")) % known[id]) if fixed else (tr("sea") if v == 1 else (tr("island") if v == 2 else tr("empty")))]
        if alert:
            item.text += "!"
            item.accessibility_name += tr(", breaks a rule")
        _tile_style(item, fill, ink, alert)
    progress_label.text = tr("%d of %d squares classified") % [decided, side * side] + "  •  " + tr("%d of %d islands finished") % [finished.size(), known.size()]
    var code: String = Rules.status_code(level, state["entries"])
    var message: String = Rules.status_text(code)
    var solved: bool = Rules.complete(level, state["entries"])
    if solved and HintLog.used(_level_key()) > 0:
        message += " " + HintLog.solved_note(_level_key())
    feedback.text = message
    var message_color: Color = SUCCESS if solved else (ERROR if _is_conflict(code) else INK)
    feedback.add_theme_color_override("font_color", message_color)
    feedback.add_theme_color_override("font_focus_color", message_color)
    feedback.add_theme_color_override("font_hover_pressed_color", message_color)
    undo_button.disabled = history.is_empty()
    hint_button.disabled = solved
    prev_button.disabled = daily_active or int(state["level"]) == 0
    next_button.disabled = daily_active or not Progress.can_advance(state)
    # After a solve, Next is the one filled action; otherwise it reads as navigation.
    if solved and not next_button.disabled:
        _style_primary(next_button)
    else:
        _style_quiet(next_button)
    _refresh_daily_and_badges()
    _update_coach()

## Today's board button, its streak line, and the badge and next-goal line.
func _refresh_daily_and_badges() -> void:
    daily_button.text = tr("Back to my boards") if daily_active else tr("Today's board")
    daily_button.accessibility_name = daily_button.text
    daily_button.accessibility_description = tr(BACK_HELP) if daily_active else tr(DAILY_HELP)
    daily_label.text = Daily.status_text(Daily.today())
    var parts := PackedStringArray()
    var badges: String = Milestones.badges_text(Factory.COUNT)
    if badges != "":
        parts.append(badges)
    var goal: String = Milestones.next_text(Factory.COUNT)
    if goal != "":
        parts.append(goal)
    badge_label.text = "  •  ".join(parts)
    badge_label.visible = badge_label.text != ""

func _save() -> void:
    if daily_active:
        # Today's board is never written to the journey save; only its own daily save is kept (QA G7).
        DailyBoard.save(Daily.today(), true, state)
        return
    if not Progress.save(state):
        push_warning("Nurikabe Bay progress could not be saved locally.")

func localization_exempt() -> Array:
    if level.has("name"):
        return [str(level["name"])]
    return []

func _share() -> void:
    var message: String = tr("Nurikabe Bay: solve island puzzle %d.") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    feedback.text = tr("Challenge text prepared. Browser clipboard access may vary.")
