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

const MODE: String = "numberlink-paths"
const TITLE: String = "Numberlink Paths"
const SETTINGS_PATH: String = "user://settings.json"
# Design tokens (see games/numberlink-paths/DESIGN.md). Route A teal, route B amber, both from the icon.
const PAPER: Color = Color("#FAF8F0")     # bg
const WHITE: Color = Color("#FFFFFF")     # surface
const SOFT: Color = Color("#DFEDEA")      # surface_alt
const INK: Color = Color("#1D3F46")       # ink
const MUTED: Color = Color("#4D6670")     # ink_muted
const ACCENT: Color = Color("#1E5F68")    # accent, route A
const SECONDARY: Color = Color("#A6520E") # route B, focus ring
const SUCCESS: Color = Color("#2D6A4F")   # success
const ERROR: Color = Color("#A23B2C")     # error, conflict outline
const BORDER: Color = Color("#7A9493")    # idle cell and control outline
const RADIUS: int = 12
const CELL_SIDE: int = 76
const CHIP_HEIGHT: int = 44
const GAP: int = 4
## Pen colours, one per pair. Every chip and painted square also shows its number.
const PEN_COLOURS: Array = [Color("#1E5F68"), Color("#A6520E"), Color("#5B3F9E"), Color("#A8345E"), Color("#4C6B12")]

var state: Dictionary = {}
## The saved journey while today's board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
var daily_index: int = -1
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note: String = ""
var motion := Motion.new()
var reduced_motion: bool = false
var reduce_check: CheckButton
var level: Dictionary = {}
var history: Array = []
var pen: int = 1
var palette_row: HBoxContainer
var cells: Array = []
var grid: GridContainer
var heading: Label
var badge_label: Label
var daily_button: Button
var daily_label: Label
var chapter_label: Label
var status_label: Label
var progress_label: Label
var how_label: Label
var undo_button: Button
var next_button: Button
var prev_button: Button
var hint_button: Button

func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    reduced_motion = _load_reduced_motion()
    motion.reduced_motion = reduced_motion
    var linked: int = _linked_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    _build_ui()
    _load_level()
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

func _label(value: String, px: int, color: Color = INK) -> Label:
    var item := Label.new()
    item.text = value
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", px)
    item.add_theme_color_override("font_color", color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    return item

func _box(background: Color, border: Color, width: int, raised: bool) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = background
    box.border_color = border
    box.set_border_width_all(width)
    box.set_corner_radius_all(RADIUS)
    # Subtle lift on resting surfaces only; pressed states sit flush.
    box.shadow_color = Color(0.11, 0.25, 0.27, 0.16) if raised else Color(0, 0, 0, 0)
    box.shadow_size = 4 if raised else 0
    box.shadow_offset = Vector2(0, 2)
    return box

func _style(item: Button, background: Color, foreground: Color, conflict: bool = false) -> void:
    var border: Color = ERROR if conflict else BORDER
    var width: int = 3 if conflict else 1
    item.add_theme_stylebox_override("normal", _box(background, border, width, true))
    item.add_theme_stylebox_override("hover", _box(background.darkened(0.05), border, width, true))
    item.add_theme_stylebox_override("pressed", _box(background.darkened(0.12), border, width, false))
    item.add_theme_stylebox_override("disabled", _box(background, border, width, false))
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = SECONDARY
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(RADIUS)
    item.add_theme_stylebox_override("focus", focus)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, foreground)

func _button(value: String, callback: Callable, primary: bool = false) -> Button:
    var item := Button.new()
    item.text = value
    item.accessibility_name = tr(value)
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    _style(item, ACCENT if primary else SOFT, WHITE if primary else INK)
    item.pressed.connect(callback)
    return item

## Secondary actions: paper fill, 2 px ink outline, ink text (the pen palette is the one filled group).
func _outline(item: Button) -> void:
    _style(item, PAPER, INK)
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var box := StyleBoxFlat.new()
        box.bg_color = WHITE if mode == "hover" else (SOFT if mode == "pressed" else PAPER)
        box.border_color = INK if mode != "disabled" else BORDER
        box.set_border_width_all(2 if mode != "disabled" else 1)
        box.set_corner_radius_all(RADIUS)
        item.add_theme_stylebox_override(mode, box)

## Undo only: the one tonal button. Soft tint fill, 1 px ink edge, ink text, so it reads as the heavier one.
func _tonal(item: Button) -> void:
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var box := StyleBoxFlat.new()
        box.bg_color = SOFT
        if mode == "hover":
            box.bg_color = SOFT.darkened(0.04)
        elif mode == "pressed":
            box.bg_color = SOFT.darkened(0.12)
        box.border_color = BORDER if mode == "disabled" else INK
        box.set_border_width_all(1)
        box.set_corner_radius_all(RADIUS)
        item.add_theme_stylebox_override(mode, box)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
        item.add_theme_color_override(mode, INK)
    item.add_theme_color_override("font_disabled_color", MUTED)

## Navigation and copy: no fill, no border, muted ink text (4.5:1 or better on the paper colour), 54 px tall.
func _quiet(item: Button) -> void:
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var box := StyleBoxFlat.new()
        box.bg_color = Color(0, 0, 0, 0)
        box.set_border_width_all(0)
        box.set_corner_radius_all(RADIUS)
        item.add_theme_stylebox_override(mode, box)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, MUTED)

## Join the non-empty meta pieces (chapter, badges) with the header separator.
func _join_meta(parts: Array) -> String:
    var kept: PackedStringArray = []
    for part in parts:
        if str(part) != "":
            kept.append(str(part))
    return "  •  ".join(kept)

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
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(margin)
    for kv in [["margin_left", 16], ["margin_right", 16], ["margin_top", 20], ["margin_bottom", 24]]:
        margin.add_theme_constant_override(kv[0], kv[1])
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)
    column.add_child(_label("NUMBERLINK PATHS / CONNECTION", 16, ACCENT))
    column.add_child(_label("Join every pair.", 28))
    column.add_child(_label("Join each pair of matching numbers with one path that moves up, down, left or right. Cover every square. Paths never split, cross themselves or share a square.", 16))
    heading = _label("", 16)
    column.add_child(heading)
    chapter_label = _label("", 16, MUTED)
    column.add_child(chapter_label)
    badge_label = _label("", 16, MUTED)
    column.add_child(badge_label)
    palette_row = _row()
    column.add_child(palette_row)
    var centered := CenterContainer.new()
    centered.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(centered)
    grid = GridContainer.new()
    grid.add_theme_constant_override("h_separation", GAP)
    grid.add_theme_constant_override("v_separation", GAP)
    # The board is a soft plate; routes are drawn on it, so empty squares show as white tiles.
    var plate := PanelContainer.new()
    plate.add_theme_stylebox_override("panel", _box(SOFT, SOFT, 0, true))
    centered.add_child(plate)
    var plate_pad := MarginContainer.new()
    for kv in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
        plate_pad.add_theme_constant_override(kv, 8)
    plate.add_child(plate_pad)
    plate_pad.add_child(grid)
    progress_label = _label("", 16)
    column.add_child(progress_label)
    status_label = _label("", 16)
    column.add_child(status_label)
    how_label = _label("Choose a pen, then tap squares to paint them.", 16, MUTED)
    column.add_child(how_label)
    # One utility row: Undo (tonal), then Hint and Restart (outlines), Restart always last.
    var actions := _row()
    undo_button = _button("Undo", _undo)
    actions.add_child(undo_button)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to paint one square.")
    actions.add_child(hint_button)
    actions.add_child(_button("Restart", _restart))
    for item in actions.get_children():
        _outline(item)
    _tonal(undo_button)
    column.add_child(actions)
    # One quiet flow row: Previous, Next and Today's board, wrapping (never clipping) at larger text.
    var nav := HFlowContainer.new()
    nav.add_theme_constant_override("h_separation", 16)
    nav.add_theme_constant_override("v_separation", 0)
    prev_button = _button("Previous", _previous)
    next_button = _button("Next puzzle", _next)
    daily_button = _button("Today's board", _toggle_daily)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    nav.add_child(prev_button)
    nav.add_child(next_button)
    nav.add_child(daily_button)
    for item in nav.get_children():
        _quiet(item)
    column.add_child(nav)
    daily_label = _label("", 16, MUTED)
    column.add_child(daily_label)
    reduce_check = CheckButton.new()
    reduce_check.text = "Reduce motion"
    reduce_check.accessibility_name = tr("Reduce motion")
    reduce_check.custom_minimum_size = Vector2(0, 54)
    reduce_check.add_theme_font_size_override("font_size", 16)
    reduce_check.add_theme_color_override("font_color", INK)
    reduce_check.add_theme_color_override("font_focus_color", INK)
    reduce_check.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_check.set_pressed_no_signal(reduced_motion)
    reduce_check.toggled.connect(set_reduced_motion)
    column.add_child(reduce_check)
    var share_button := _button("Copy this challenge", _share)
    _quiet(share_button)
    column.add_child(share_button)
    column.add_child(_label("No timer, no account, no ads or tracking. Your progress stays on this device.", 16))

## Pen chips: one per pair, each labelled with its number so colour is never the only cue.
func _build_palette() -> void:
    for old in palette_row.get_children():
        palette_row.remove_child(old)
        old.queue_free()
    palette_row.alignment = BoxContainer.ALIGNMENT_CENTER
    for colour in range(1, Rules.pair_count(level) + 1):
        var chip := Button.new()
        chip.text = tr("Pen %d") % colour
        chip.custom_minimum_size = Vector2(88, CHIP_HEIGHT)
        chip.add_theme_font_size_override("font_size", 16)
        chip.pressed.connect(_select_pen.bind(colour))
        palette_row.add_child(chip)

## A compact pill: filled with its pen colour when chosen (with a check mark), outlined in
## that colour otherwise. The check mark and the "Pen N" words carry the state without colour.
func _chip_style(item: Button, colour: Color, selected: bool) -> void:
    var fill: Color = colour if selected else WHITE
    var edge: Color = INK if selected else colour
    var text_colour: Color = WHITE if selected else INK
    item.text = ("✓ " if selected else "") + item.text.trim_prefix("✓ ")
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var box := StyleBoxFlat.new()
        box.bg_color = fill.darkened(0.08) if mode == "pressed" else fill
        box.border_color = edge
        box.set_border_width_all(2)
        box.set_corner_radius_all(CHIP_HEIGHT / 2)
        item.add_theme_stylebox_override(mode, box)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = SECONDARY
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(CHIP_HEIGHT / 2)
    item.add_theme_stylebox_override("focus", focus)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, text_colour)

func _select_pen(colour: int) -> void:
    pen = colour
    _refresh()

## Cell side for an n x n board: 76 px up to 4 columns, shrinking so that the
## usable width (414-px phone minus 16-px gutters, 4-px gaps) keeps every cell
## at 44 px or more; 8 columns is the largest board the layout supports.
func _cell_side(n: int) -> int:
    return clampi(int((382.0 - 4.0 * (n - 1)) / n), 44, CELL_SIDE)

func _add_cell(index: int) -> void:
    var item := Button.new()
    var side: int = _cell_side(int(level["size"]))
    item.custom_minimum_size = Vector2(side, side)
    item.focus_mode = Control.FOCUS_ALL
    item.pressed.connect(_tap.bind(index))
    item.draw.connect(_draw_routes.bind(index))
    grid.add_child(item)
    # The caption is a child label, so it draws above the route lines.
    var caption := Label.new()
    caption.name = "Caption"
    caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    caption.add_theme_font_size_override("font_size", 21 if side >= 64 else 16)
    caption.add_theme_color_override("font_outline_color", SOFT)
    caption.add_theme_constant_override("outline_size", 4)
    item.add_child(caption)
    cells.append(item)

func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    solve_note = ""
    pen = 1
    _build_palette()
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
    motion.press(cells[index])
    _paint(index)

## Which routes (colour 1 and 2) currently form a complete single path.
func _route_states(entries: Array) -> Array:
    return [Rules.route_complete(level, entries, 1), Rules.route_complete(level, entries, 2)]

## Paint with the selected pen; the same pen on a painted square clears it.
func _paint(index: int) -> void:
    _set_entry(index, 0 if int(state["entries"][index]) == pen else pen)

## The one move path for painting and Hint reveals, so Undo, saving and feedback all apply.
func _set_entry(index: int, next_value: int) -> void:
    var before: Array = _route_states(state["entries"])
    var was_solved: bool = Rules.complete(level, state["entries"])
    history.append(state["entries"].duplicate())
    if history.size() > 60:
        history.pop_front()
    if not Progress.update(state, index, next_value):
        history.pop_back()
        return
    if _in_daily():
        state["unlocked"] = journey_state["unlocked"]   # a daily board never unlocks journey boards
    if not was_solved and Rules.complete(level, state["entries"]):
        _on_solved()
    _save()
    _refresh()
    _animate_change(index, before)

## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved() -> void:
    solve_note = ""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        solve_note = Milestones.record(str(int(state["level"])), Factory.COUNT)
        if Chapters.is_last_in_chapter(int(state["level"]), Factory.COUNT):
            solve_note = (solve_note + " " + tr("Chapter complete: %s.") % Chapters.name_of(int(state["level"]))).strip_edges()

## Board content on screen that is not UI text (translators leave these as they are).
func localization_exempt() -> Array:
    var board_name: String = str(level.get("name", ""))
    return [] if board_name == "" else [board_name]

## Hint: the first press points at a wrong pen or at the trail to look at; the second
## press (same board) paints one square with its pen through _set_entry, so Undo works.
func _hint() -> void:
    var index: int = int(state["level"])
    var hint: Dictionary = Hints.next_hint(level, state["entries"], Factory.reference_solution(index))
    var action: String = HintLog.step(_level_key(), str(state["entries"]), hint)
    if action == "reveal":
        var cell_index: int = int(hint["cells"][0])
        _select_pen(int(hint["value"]))
        _paint(cell_index)
        if not Rules.complete(level, state["entries"]):
            status_label.text = str(hint["reveal_text"])
            status_label.add_theme_color_override("font_color", ACCENT)
            status_label.add_theme_color_override("font_focus_color", ACCENT)
            status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)
        cells[cell_index].grab_focus()
        return
    status_label.text = str(hint["text"])
    status_label.add_theme_color_override("font_color", ACCENT)
    status_label.add_theme_color_override("font_focus_color", ACCENT)
    status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)
    Feedback.play("tap", self)
    for i in hint["area"]:
        motion.pulse(cells[int(i)], 0.08)
    if not hint["cells"].is_empty():
        cells[int(hint["cells"][0])].grab_focus()

## Feedback after a placed mark. Game state is already final; this only animates it.
## Solved: sweep the whole board and celebrate. Branch: shake the cell. A route newly
## closed: seal it with a wave that runs along the line in path order.
func _animate_change(index: int, before: Array) -> void:
    var cell: Control = cells[index]
    motion.pop(cell)
    if Rules.complete(level, state["entries"]):
        motion.sweep(cells, Color(1.0, 0.97, 0.88))
        motion.celebrate(self, grid.get_global_rect().get_center(), [ACCENT, SUCCESS, SECONDARY])
        return
    if Rules.branches_at(level, state["entries"], index):
        motion.shake(cell)
        return
    var after: Array = _route_states(state["entries"])
    for color in [1, 2]:
        if after[color - 1] and not before[color - 1]:
            var glow := Color(0.80, 0.92, 0.90) if color == 1 else Color(1.0, 0.86, 0.70)
            motion.sweep(_route_cells(color), glow)

## Cells of one route in path order, starting at its first endpoint.
func _route_cells(color: int) -> Array:
    var entries: Array = state["entries"]
    var here: int = -1
    for pair in level["endpoints"]:
        if int(pair[1]) == color:
            here = int(pair[0])
            break
    var ordered: Array = []
    var seen: Dictionary = {}
    while here >= 0:
        ordered.append(cells[here])
        seen[here] = true
        var next_cell: int = -1
        for other in Rules.neighbors(here, int(level["size"])):
            if int(entries[other]) == color and not seen.has(other):
                next_cell = other
                break
        here = next_cell
    return ordered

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
    motion.slide_swap(grid, 1)

func _previous() -> void:
    if _in_daily() or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(grid, -1)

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
    daily_index = Daily.index_for(Daily.today(), Factory.COUNT)
    state = state.duplicate(true)
    Progress.set_level(state, daily_index)
    var saved: Dictionary = _saved_daily(daily_index)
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

func _leave_daily() -> void:
    DailyBoard.save(Daily.today(), false, state)
    state = journey_state
    journey_state = {}
    daily_index = -1
    _load_level()

## Badges earned and the next goal, joined on one line under the heading.
## Badges earned and the next goal. On a journey board they join the chapter line above the board;
## on today's board the badge goal is the one meta line under the heading.
func _refresh_badges() -> void:
    var parts: PackedStringArray = []
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if line != "":
            parts.append(line)
    var badges: String = "  •  ".join(parts)
    var journey: bool = not _in_daily()
    chapter_label.visible = journey
    chapter_label.text = _join_meta([Chapters.line(int(state["level"]), Factory.COUNT), badges]) if journey else ""
    badge_label.visible = not journey
    badge_label.text = badges
    how_label.visible = journey and int(state["level"]) == 0

func _refresh_daily() -> void:
    var caption := "Back to my boards" if _in_daily() else "Today's board"
    daily_button.text = caption
    daily_button.accessibility_name = caption
    daily_label.text = Daily.status_text(Daily.today())

func _lookup_fixed(index: int) -> bool:
    return int(Rules.blank(level)[index]) != 0

## Endpoints show their number and a dot line; route squares show only the line.
func _cell_caption(index: int, value: int) -> String:
    if value > 0 and _lookup_fixed(index):
        return str(value) + "\n●"
    return ""

## Endpoints are discs in their pen colour; route squares are transparent (the line shows);
## empty squares are white tiles. Returns [fill, border, radius, text colour].
func _cell_look(index: int, value: int) -> Array:
    if value > 0 and _lookup_fixed(index):
        return [PEN_COLOURS[value - 1], PEN_COLOURS[value - 1], 40, WHITE]
    if value > 0:
        return [WHITE, BORDER, RADIUS, INK]
    return [WHITE, BORDER, RADIUS, INK]

## One square's box: fill, border and corner radius, with the same look in every state
## except pressed, which darkens the fill a little.
func _cell_style(item: Button, fill: Color, border: Color, border_width: int, radius: int) -> void:
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var box := StyleBoxFlat.new()
        box.bg_color = fill.darkened(0.08) if mode == "pressed" and fill.a > 0.0 else fill
        box.border_color = border
        box.set_border_width_all(border_width)
        box.set_corner_radius_all(radius)
        item.add_theme_stylebox_override(mode, box)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    # The selection ring is a neutral ink ring, not a pen colour (Pen 2's orange read as the selected pen).
    focus.border_color = INK
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(RADIUS)
    item.add_theme_stylebox_override("focus", focus)

## The route lines of one square, drawn inside the square and its gap (the neighbour
## draws its half). Each line joins this square to a neighbour of the same pen; an
## endpoint's line starts at its disc's edge. Even pens are hollow (a paper core), so
## they differ from odd pens in shape as well as colour, and the endpoints keep their numbers.
func _draw_routes(index: int) -> void:
    var value: int = int(state["entries"][index])
    if value <= 0:
        return
    var n: int = int(level["size"])
    var item: Button = cells[index]
    var side: float = item.size.x
    var middle := Vector2(side, side) * 0.5
    var reach: float = side * 0.5 + GAP * 0.5
    var width: float = clampf(side * 0.2, 8.0, 16.0)
    var fixed: bool = _lookup_fixed(index)
    var starts: Array = []
    var ends: Array = []
    var dirs: Array = []
    for offset in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
        var r2: int = int(index / n) + offset.y
        var c2: int = index % n + offset.x
        if r2 < 0 or r2 >= n or c2 < 0 or c2 >= n:
            continue
        if int(state["entries"][r2 * n + c2]) != value:
            continue
        var dir := Vector2(offset)
        dirs.append(dir)
        starts.append(middle + dir * (side * 0.5 - 1.0) if fixed else middle)
        ends.append(middle + dir * reach)
    # Every painted square gets a round join at its centre, so a route reads as one line through the centres.
    if not fixed:
        item.draw_circle(middle, width * 0.5, PEN_COLOURS[value - 1])
    for i in range(dirs.size()):
        item.draw_line(starts[i], ends[i], PEN_COLOURS[value - 1], width, true)
    if value % 2 == 0:
        # Hollow pens: a paper-coloured core along the same lines, drawn after the outer stroke.
        var core: Color = SOFT if fixed else WHITE   # the hollow core shows the tile under the route
        if not fixed:
            item.draw_circle(middle, width * 0.2, core)
        for i in range(dirs.size()):
            item.draw_line(starts[i], ends[i], core, width * 0.4, true)

func _refresh() -> void:
    var n: int = int(level["size"])
    if _in_daily():
        heading.text = tr("TODAY'S BOARD  •  %s") % str(level["name"])
    else:
        heading.text = tr("PUZZLE %d OF %d  •  %s") % [
            int(state["level"]) + 1, Factory.COUNT, str(level["name"])]
    _refresh_badges()
    _refresh_daily()
    var filled: int = 0
    var conflicts: int = 0
    for index in range(cells.size()):
        var value: int = int(state["entries"][index])
        if value != 0:
            filled += 1
        var item: Button = cells[index]
        var fixed: bool = _lookup_fixed(index)
        item.disabled = fixed
        # A branching route is marked by a "!" as well as the red outline, so it is not colour alone.
        var conflict: bool = Rules.branches_at(level, state["entries"], index)
        if conflict:
            conflicts += 1
        var caption: Label = item.get_node("Caption")
        caption.text = _cell_caption(index, value) + (" !" if conflict else "")
        var look: Array = _cell_look(index, value)
        var border: Color = ERROR if conflict else look[1]
        var border_width: int = 3 if conflict else (0 if look[1].a == 0.0 else 1)
        _cell_style(item, look[0], border, border_width, look[2])
        caption.add_theme_color_override("font_color", look[3])
        caption.add_theme_color_override("font_focus_color", look[3])
        caption.add_theme_color_override("font_hover_pressed_color", look[3])
        caption.add_theme_constant_override("outline_size", 4 if conflict else 0)
        caption.add_theme_color_override("font_outline_color", SOFT)
        var spoken: String = str(value) if value > 0 else tr("empty")
        item.accessibility_name = tr("Row %d, column %d, %s%s%s") % [
            int(index / n) + 1, index % n + 1,
            (tr("fixed") if fixed else tr("editable")) + " ", spoken,
            (", " + tr("branch conflict")) if conflict else ""]
        item.queue_redraw()
        item.accessibility_description = (
            tr("Fixed number, cannot change") if fixed else
            tr("Tap to paint with the selected pen; tap again with the same pen to clear"))
    for i in range(palette_row.get_child_count()):
        var chip: Button = palette_row.get_child(i)
        _chip_style(chip, PEN_COLOURS[i], i + 1 == pen)
        chip.accessibility_name = (tr("Pen %d, selected") if i + 1 == pen else tr("Pen %d")) % (i + 1)
    progress_label.text = tr("%d of %d cells decided") % [filled, n * n]
    var solved: bool = Rules.complete(level, state["entries"])
    status_label.text = Rules.status(level, state["entries"])
    if solved:
        # "Solved" is said once: the hint count when hints were used, otherwise a plain "Solved.".
        status_label.text += " " + (HintLog.solved_note(_level_key()) if HintLog.used(_level_key()) > 0 else tr("Solved."))
    if solved and solve_note != "":
        status_label.text += " " + solve_note
    status_label.add_theme_color_override("font_color", ERROR if conflicts > 0 else INK)
    status_label.add_theme_color_override("font_focus_color", ERROR if conflicts > 0 else INK)
    status_label.add_theme_color_override("font_hover_pressed_color", ERROR if conflicts > 0 else INK)
    undo_button.disabled = history.is_empty()
    hint_button.disabled = solved
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    prev_button.disabled = _in_daily() or int(state["level"]) == 0

func _save() -> void:
    # While today's board is open, the journey copy is the one that is written.
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning(TITLE + " could not save progress locally.")
    if _in_daily():
        DailyBoard.save(Daily.today(), true, state)

## Reduce-motion preference lives in its own settings file; progress format is untouched.
func _load_reduced_motion() -> bool:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return false
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        return false
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return false
    var value: Variant = (parser.data as Dictionary).get("reduced_motion", false)
    return typeof(value) == TYPE_BOOL and bool(value)

func set_reduced_motion(on: bool) -> void:
    reduced_motion = on
    motion.reduced_motion = on
    if reduce_check != null:
        reduce_check.set_pressed_no_signal(on)
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning(TITLE + " could not save the motion setting.")
        return
    file.store_string(JSON.stringify({"reduced_motion": on}))
    file.close()

func _share() -> void:
    var message: String = tr("%s: can you solve puzzle %d?") % [TITLE, int(state["level"]) + 1]
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    status_label.text = "Challenge text prepared. Clipboard access may vary."
