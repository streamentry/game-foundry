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
const CellArt = preload("res://scripts/cell_art.gd")
const FleetView = preload("res://scripts/fleet_view.gd")
const TITLE_FONT = preload("res://fonts/SourceSerif4-Variable.ttf")
const TABLE = preload("res://assets/art/table.png")
const CHART_PAPER = preload("res://assets/art/chart.png")

const TITLE: String = "Battleship Harbor"
const SETTINGS_PATH: String = "user://settings.json"
## Palette follows DESIGN.md: a paper sea chart on a dark walnut table.
const PAPER: Color = Color("#24160E")          # the table, behind all text
const INK: Color = Color("#FBEFD6")            # text on the table
const INK_MUTED: Color = Color("#D9C6A5")      # supporting text on the table
const CHART: Color = Color("#F0E1C0")          # chart paper
const CHART_INK: Color = Color("#17304A")      # drawing and numbers on the chart
const ACCENT: Color = Color("#F0C267")         # brass: the one filled action, hint text
const ACCENT_INK: Color = Color("#2A1708")
const SECONDARY: Color = Color("#B4471F")      # hint and focus ring on the chart
const SOFT: Color = Color("#3A2618")           # button leather
const SUCCESS: Color = Color("#C9E8B5")
const ERROR: Color = Color("#FFB9A3")
const MINT: Color = Color("#F6D98F")           # a finished line glows lamp-yellow
const BORDER: Color = Color("#8D6A3C")         # brass rim
const SHADOW: Color = Color(0.05, 0.02, 0.0, 0.45)
## Largest square, reached on tablets.
const CELL_SIDE: int = 96
## Height kept for everything on the first screen that is not the chart.
const AROUND_CHART: int = 392
## Smallest cell that still keeps a touch target at or above 48 px (test_scene floor).
const CELL_MIN: int = 48
## Page margins (16 + 16) and the chart plate's content margin (10 + 10) around the grid.
const PAGE_AND_PLATE_INSET: int = 52
const CELL_GAP: int = 0

var state: Dictionary = {}
var level: Dictionary = {}
var history: Array = []
var cells: Array = []
## One mark drawer per chart square (cell_art.gd), in the same order as cells.
var marks: Array = []
var top_counts: Array = []
var row_counts: Array = []
var grid: GridContainer
var board_box: Control
## The placed ships, drawn over the squares, and the tray of ships to find (fleet_view.gd).
var fleet: Control
var tray: Control
var _fleet_tween: Tween = null
## "Next puzzle" under the chart after a win; next_button stays in the bottom row.
var onward_button: Button
var motion := Motion.new()
var reduced_motion: bool = false
var reduce_toggle: CheckButton
var heading: Label
var status_label: Label
var progress_label: Label
var harbors_label: Label
## The first-board tap help line (journey board 1 only).
var help_label: Label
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
## The cell a clear deduction (Rules.hint) points at after a first Hint press, or -1.
## Cleared by any move, Undo, Restart and level change; it never changes the marks.
var hint_index: int = -1

func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    var linked: int = _linked_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    reduced_motion = _load_reduced_motion()
    motion.reduced_motion = reduced_motion
    _build_ui()
    get_viewport().size_changed.connect(_fit_board)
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
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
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
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, foreground)

## Three button roles (DESIGN.md section 5): primary (the one filled action), outline (the
## secondary row, the default) and quiet (text-only navigation). Callbacks and nodes never change.
func _button(value: String, callback: Callable, primary: bool = false, quiet: bool = false) -> Button:
    var item := Button.new()
    item.text = value
    item.accessibility_name = value
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    if quiet:
        _style_quiet(item)
    elif primary:
        _style(item, ACCENT, ACCENT_INK, false, true)
    else:
        _style_tonal(item)
    item.pressed.connect(callback)
    return item

## Tool: leather fill, thin brass rim, cream label.
func _style_tonal(item: Button) -> void:
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var box := StyleBoxFlat.new()
        box.content_margin_top = 8
        box.content_margin_bottom = 6
        box.bg_color = SOFT
        if mode == "hover":
            box.bg_color = SOFT.lightened(0.06)
        elif mode == "pressed":
            box.bg_color = SOFT.darkened(0.12)
        elif mode == "disabled":
            box.bg_color = Color(SOFT, 0.5)
        box.border_color = Color(BORDER, 0.45) if mode == "disabled" else BORDER
        box.set_border_width_all(1)
        box.set_corner_radius_all(14)
        item.add_theme_stylebox_override(mode, box)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = INK
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(10)
    item.add_theme_stylebox_override("focus", focus)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
        item.add_theme_color_override(mode, INK)
    item.add_theme_color_override("font_disabled_color", INK_MUTED)

## Quiet: no fill, no border, muted ink text; the hit area stays 54 px tall.
func _style_quiet(item: Button) -> void:
    var empty := StyleBoxEmpty.new()
    item.add_theme_stylebox_override("normal", empty)
    item.add_theme_stylebox_override("disabled", empty)
    for mode in ["hover", "pressed"]:
        var veil := StyleBoxFlat.new()
        veil.bg_color = Color(INK, 0.08) if mode == "hover" else Color(INK, 0.16)
        veil.set_corner_radius_all(10)
        item.add_theme_stylebox_override(mode, veil)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = INK
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(10)
    item.add_theme_stylebox_override("focus", focus)
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, INK_MUTED)

## A tool with a drawn icon above its word.
func _tool(value: String, icon: Texture2D, callback: Callable) -> Button:
    var item := _button(value, callback)
    item.icon = icon
    item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
    item.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
    item.custom_minimum_size.y = 72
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
    var wood := TextureRect.new()
    wood.texture = TABLE
    wood.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    wood.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    wood.mouse_filter = Control.MOUSE_FILTER_IGNORE
    background.add_child(wood)
    wood.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var scroll := ScrollContainer.new()
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    (func() -> void: Feedback.attach_toggles(self)).call_deferred()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # scrolls by touch; no permanent bar
    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(margin)
    for kv in [["margin_left", 16], ["margin_right", 16], ["margin_top", 20], ["margin_bottom", 24]]:
        margin.add_theme_constant_override(kv[0], kv[1])
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)
    # The board's name, then one line for the chapter and the next badge.
    var title := VBoxContainer.new()
    title.add_theme_constant_override("separation", 0)
    column.add_child(title)
    heading = _label("", 28)
    var face := FontVariation.new()
    face.base_font = TITLE_FONT
    face.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 640}
    heading.add_theme_font_override("font", face)
    title.add_child(heading)
    chapter_label = _label("", 16, INK_MUTED)
    title.add_child(chapter_label)
    badge_label = _label("", 16, INK_MUTED)
    title.add_child(badge_label)
    # The fleet to find replaces a rules paragraph: three ships, each ticked once it is placed.
    tray = FleetView.new()
    tray.tray = true
    tray.custom_minimum_size = Vector2(0, 58)
    tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(tray)
    var centered := CenterContainer.new()
    centered.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(centered)
    board_box = PanelContainer.new()
    var chart_frame := StyleBoxFlat.new()
    chart_frame.bg_color = CHART
    chart_frame.set_corner_radius_all(3)
    chart_frame.set_content_margin_all(0)
    chart_frame.shadow_color = SHADOW
    chart_frame.shadow_size = 14
    chart_frame.shadow_offset = Vector2(2, 7)
    board_box.add_theme_stylebox_override("panel", chart_frame)
    centered.add_child(board_box)
    var paper := TextureRect.new()
    paper.texture = CHART_PAPER
    paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
    board_box.add_child(paper)
    var chart_margin := MarginContainer.new()
    for side in ["margin_left", "margin_top"]:
        chart_margin.add_theme_constant_override(side, 4)
    for side in ["margin_right", "margin_bottom"]:
        chart_margin.add_theme_constant_override(side, 16)
    board_box.add_child(chart_margin)
    grid = GridContainer.new()
    grid.add_theme_constant_override("h_separation", CELL_GAP)
    grid.add_theme_constant_override("v_separation", CELL_GAP)
    chart_margin.add_child(grid)
    fleet = FleetView.new()
    fleet.mouse_filter = Control.MOUSE_FILTER_IGNORE
    board_box.add_child(fleet)
    status_label = _label("", 18, INK, true)
    column.add_child(status_label)
    onward_button = _button("Next puzzle", _onward, true)
    onward_button.custom_minimum_size.y = 60
    onward_button.add_theme_font_override("font", preload("res://theme/bold.tres"))
    onward_button.add_theme_font_size_override("font_size", 20)
    column.add_child(onward_button)
    var actions := _row()
    undo_button = _tool("Undo", preload("res://assets/art/tool-undo.svg"), _undo)
    actions.add_child(undo_button)
    hint_button = _tool("Hint", preload("res://assets/art/tool-hint.svg"), _hint)
    hint_button.accessibility_description = "First press shows where to look. Press again to fill in one ship square."
    actions.add_child(hint_button)
    actions.add_child(_tool("Restart", preload("res://assets/art/tool-restart.svg"), _restart))
    column.add_child(actions)
    help_label = _label("Tap a square: ship → water note → empty. Water notes are optional; only the six ship cells need placing to solve.", 16)
    column.add_child(help_label)
    column.add_child(_label("Place one straight 3-cell ship, one 2-cell ship, and one 1-cell ship. Ships cannot touch, even diagonally. Match row/column totals.", 16, INK_MUTED))
    progress_label = _label("", 16, INK_MUTED)
    column.add_child(progress_label)
    harbors_label = _label("", 16, ACCENT)
    column.add_child(harbors_label)
    # One quiet flow row: one line at normal text, wrapping (never clipping) at larger text.
    var nav := HFlowContainer.new()
    nav.add_theme_constant_override("h_separation", 16)
    nav.add_theme_constant_override("v_separation", 0)
    prev_button = _button("Previous", _previous, false, true)
    next_button = _button("Next puzzle", _next, false, true)
    daily_button = _button("Today's board", _toggle_daily, false, true)
    daily_button.accessibility_description = "Plays the same board as everyone today. Does not change your progress."
    nav.add_child(prev_button)
    nav.add_child(next_button)
    nav.add_child(daily_button)
    column.add_child(nav)
    column.add_child(_button("Copy this challenge", _share, false, true))
    daily_label = _label("", 16, INK_MUTED)
    column.add_child(daily_label)
    reduce_toggle = CheckButton.new()
    reduce_toggle.text = "Reduce motion"
    reduce_toggle.accessibility_name = "Reduce motion"
    reduce_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_toggle.add_theme_font_size_override("font_size", 16)
    reduce_toggle.add_theme_color_override("font_color", INK)
    reduce_toggle.add_theme_color_override("font_focus_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_color", INK)
    reduce_toggle.add_theme_color_override("font_pressed_color", INK)
    reduce_toggle.add_theme_icon_override("checked", preload("res://assets/art/switch-on.svg"))
    reduce_toggle.add_theme_icon_override("unchecked", preload("res://assets/art/switch-off.svg"))
    reduce_toggle.button_pressed = reduced_motion
    reduce_toggle.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_toggle)
    column.add_child(_label("No timer, no account, no ads. Your progress stays on this device. Sends anonymous usage statistics (you can switch this off).", 16))

## Cell side in px, fitted to the viewport width: the grid has grid.columns columns (cells plus
## the clue column) and must fit between the page margins and the chart plate's padding.
func _cell_px() -> int:
    if not is_inside_tree() or grid == null:
        return CELL_SIDE
    var view: Vector2 = get_viewport().get_visible_rect().size
    var columns: int = maxi(grid.columns, 1)
    var fit: int = int(floor(minf(view.x - PAGE_AND_PLATE_INSET, view.y - AROUND_CHART) / float(columns)))
    return clampi(fit, CELL_MIN, CELL_SIDE)

## Re-applies the fitted size to every cell and clue (on load, rotation and split view).
func _fit_board() -> void:
    if grid == null:
        return
    var cell: int = _cell_px()
    for item in grid.get_children():
        if item is Button or item is Label:
            (item as Control).custom_minimum_size = Vector2(cell, cell)
            if item is Label:
                (item as Label).queue_redraw()
    _place_fleet.call_deferred()

func _given_ships() -> Array:
    return Rules.ship_cells(Rules.blank(level))

## The ships fade in after the squares have settled, so they never float over an empty chart.
func _reveal_fleet() -> void:
    if _fleet_tween != null and _fleet_tween.is_valid():
        _fleet_tween.kill()
    fleet.modulate.a = 1.0
    if reduced_motion or not is_inside_tree():
        return
    fleet.modulate.a = 0.0
    _fleet_tween = create_tween()
    _fleet_tween.tween_interval(0.35)
    _fleet_tween.tween_property(fleet, "modulate:a", 1.0, 0.2)

## The ships are drawn over the squares, so they follow the grid's place and size.
func _place_fleet() -> void:
    if fleet == null or cells.is_empty() or not is_inside_tree():
        return
    fleet.show_fleet(state["entries"], _given_ships(), Rules.complete(level, state["entries"]), int(level["size"]), cells[0].get_global_rect().position - fleet.get_global_rect().position,
        cells[0].size.x)

func _clue() -> Label:
    var item := _label("", 24, CHART_INK, true)
    item.add_theme_font_override("font", TITLE_FONT)
    var cell: int = _cell_px()
    item.custom_minimum_size = Vector2(cell, cell)
    item.draw.connect(_draw_clue.bind(item))
    return item

## Draws a clue's progress with no slash: one pip per ship cell the line needs
## (filled once placed, hollow while missing). A met line also gets a drawn check in its
## corner, so met and unmet differ by shape in grayscale (QA A2).
func _draw_clue(item: Label) -> void:
    if not item.has_meta("target"):
        return
    var target: int = int(item.get_meta("target"))
    var placed: int = int(item.get_meta("placed"))
    var side: float = item.custom_minimum_size.x
    var gap: float = 9.0
    var x_start: float = side * 0.5 - float(maxi(target - 1, 0)) * gap * 0.5
    # Right under the number, at any text size, so the pips never look like the next row's.
    var y: float = minf(side * 0.5 + float(item.get_theme_font_size("font_size")) * 0.5 + 8.0, side - 4.0)
    for i in range(target):
        var center: Vector2 = Vector2(x_start + float(i) * gap, y)
        if i < placed:
            item.draw_circle(center, 3.5, CHART_INK)
        else:
            item.draw_arc(center, 3.5, 0.0, TAU, 16, CHART_INK, 1.5)
    if placed == target:
        var corner: Vector2 = Vector2(side - 11.0, 11.0)
        var check: PackedVector2Array = PackedVector2Array([
            corner + Vector2(-5.0, 0.0), corner + Vector2(-1.5, 4.0), corner + Vector2(5.0, -4.0)])
        item.draw_polyline(check, CHART_INK, 2.5, true)

func _add_cell(index: int) -> void:
    var item := Button.new()
    var cell: int = _cell_px()
    item.custom_minimum_size = Vector2(cell, cell)
    item.add_theme_font_size_override("font_size", 16)
    item.focus_mode = Control.FOCUS_ALL
    item.pressed.connect(_tap.bind(index))
    var art := CellArt.new()
    art.mouse_filter = Control.MOUSE_FILTER_IGNORE
    art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    item.add_child(art)
    grid.add_child(item)
    cells.append(item)
    marks.append(art)

func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    solve_note = ""
    hint_index = -1
    history.clear()
    HintLog.reset_pending()
    for old in grid.get_children():
        grid.remove_child(old)
        old.queue_free()
    cells.clear()
    marks.clear()
    top_counts.clear()
    row_counts.clear()
    var n: int = int(level["size"])
    grid.columns = n + 1
    grid.add_child(_clue())
    for col in range(n):
        var number: Label = _clue()
        grid.add_child(number)
        top_counts.append(number)
    for row in range(n):
        var label: Label = _clue()
        row_counts.append(label)
        grid.add_child(label)
        for col in range(n):
            _add_cell(row * n + col)
    _refresh()
    motion.stagger_in(cells)
    _reveal_fleet()

func _tap(index: int) -> void:
    if int(Rules.blank(level)[index]) != 0:
        return
    motion.press(cells[index])
    var next_value: int = (int(state["entries"][index]) + 1) % 3
    _set_entry(index, next_value)

## The one move path for taps and Hint reveals (undoable, saved, celebrated).
## Returns false when the square is fixed or the move is refused.
func _set_entry(index: int, value: int) -> bool:
    hint_index = -1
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
        state["solved"] = (journey_state["solved"] as Array).duplicate()   # nor counts as a harbor found
    if not was_solved and Rules.complete(level, state["entries"]):
        _on_solved()
    _save()
    motion.pop(cells[index])
    if _warned():
        motion.shake(cells[index])
        motion.shake(fleet)
    if Rules.complete(level, state["entries"]):
        if not was_solved:
            motion.sweep(cells, MINT)
            motion.celebrate(self, board_box.get_global_rect().get_center(), [ACCENT, CHART, SECONDARY])
    else:
        for group in _done_groups():
            if not done_before.has(group):
                motion.sweep(_group_cells(group), MINT)
    _refresh()
    return true

## One Hint button. The first press names a wrong mark first (a ship on water, or water on
## a ship). Otherwise it points at the row or column to look at, with a clear deduction from
## Rules.hint added when one applies (_with_clue). Nothing changes on the first press. The
## second press, on the same board, places one ship square through _set_entry, so Undo works.
## Water is named and highlighted, never placed.
func _hint() -> void:
    if Rules.complete(level, state["entries"]):
        return
    var index: int = int(state["level"])
    var solution: Array = Rules.ship_cells(Factory.reference_solution(index))
    var hint: Dictionary = Hints.next_hint(level, state["entries"], solution)
    var clue_cell: int = -1
    if str(hint["kind"]) != "mistake":
        var clue: Dictionary = Rules.hint(level, state["entries"])
        if not clue.is_empty():
            if int(clue["value"]) != Hints.SHIP:
                clue_cell = int(clue["index"])
            hint = _with_clue(hint, clue)
    var action: String = HintLog.step(_level_key(), str(state["entries"]), hint)
    if action == "reveal":
        var cell_index: int = int(hint["cells"][0])
        _set_entry(cell_index, int(hint["value"]))
        if not Rules.complete(level, state["entries"]):
            status_label.text = str(hint["reveal_text"])
            status_label.add_theme_color_override("font_color", ACCENT)
            status_label.add_theme_color_override("font_focus_color", ACCENT)
            status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)
        cells[cell_index].grab_focus()
        return
    hint_index = clue_cell if action == "nudge" else -1
    _refresh()
    for i in hint["area"]:
        motion.pulse(cells[int(i)], 0.08)
    # Focus goes to a wrong mark or to the square the words name, never to the answer itself.
    if str(hint["kind"]) == "mistake" and not hint["cells"].is_empty():
        (cells[int(hint["cells"][0])] as Button).grab_focus()
    elif clue_cell >= 0:
        (cells[clue_cell] as Button).grab_focus()
    if action != "none":
        Feedback.play("tap", self)
    status_label.text = str(hint["text"])
    status_label.add_theme_color_override("font_color", ACCENT)
    status_label.add_theme_color_override("font_focus_color", ACCENT)
    status_label.add_theme_color_override("font_hover_pressed_color", ACCENT)

## Adds a Rules.hint deduction to a line hint. A water deduction is appended to the text
## only. A ship deduction becomes the square the second press fills in; the first press does
## not mention it, because naming it would be the answer.
func _with_clue(line: Dictionary, clue: Dictionary) -> Dictionary:
    if str(line["kind"]) != "reveal":
        return line
    var text: String = str(line["text"]) + " " + str(clue["text"])
    if int(clue["value"]) != Hints.SHIP:
        var named: Dictionary = line.duplicate()
        named["text"] = text
        return named
    var cell: int = int(clue["index"])
    return {"kind": "reveal", "cells": [cell], "value": Hints.SHIP, "area": line["area"],
        "text": str(line["text"]),
        "reveal_text": TranslationServer.translate("Row %d, column %d is a ship square.") % [cell / 5 + 1, cell % 5 + 1]}

## True when the marks break the fleet rules in a way the player should see now:
## the counts and six-square limit (over_limit) or a touching, bent or long ship.
func _warned() -> bool:
    return Rules.over_limit(level, state["entries"]) or Rules.violation(level, state["entries"]) != ""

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

func _undo() -> void:
    hint_index = -1
    if history.is_empty():
        return
    state["entries"] = history.pop_back()
    HintLog.reset_pending()
    _save()
    _refresh()

## Restart is undoable: the marks it clears go onto the history, so Undo brings them back.
## Restart on a board with no marks to clear adds nothing.
func _restart() -> void:
    hint_index = -1
    HintLog.reset_pending()
    var blank: Array = Rules.blank(level)
    if state["entries"] != blank:
        history.append(state["entries"].duplicate())
        if history.size() > 60:
            history.pop_front()
    state["entries"] = blank
    _save()
    _refresh()
    motion.stagger_in(cells)
    _reveal_fleet()

func _next() -> void:
    if _in_daily() or not Progress.can_advance(state):
        return
    Progress.set_level(state, int(state["level"]) + 1)
    _save()
    _load_level()
    motion.slide_swap(board_box, 1)

## The main action after a win: the next puzzle, or back to the journey from today's board,
## or today's board after the last puzzle.
func _onward() -> void:
    var ring: bool = onward_button.has_focus(true)  # false after a touch: then no ring is shown
    if _in_daily():
        _leave_daily()
    elif Progress.can_advance(state):
        _next()
    else:
        _enter_daily()
    var target: Button = onward_button if hint_button.disabled else hint_button
    if target.is_visible_in_tree():
        target.grab_focus(not ring)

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
            var chapter_note: String = TranslationServer.translate("Chapter complete: %s.") % Chapters.name_of(int(state["level"]))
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

## The visible mark is drawn by cell_art.gd. This caption is the word a screen reader hears
## for a square (see _refresh): "~" keeps the old 6-column text short; WATER and EMPTY are
## spoken in full there.
func _cell_caption(value: int) -> String:
    return (str(TranslationServer.translate("SHIP")) if value == 1 else ("~" if value == 2 else "·"))

## Squares are clear paper; a water note adds a blue wash under its waves.
func _cell_colors(_index: int, value: int) -> Array:
    return [Color("#8FB8C2", 0.55) if value == 2 else Color(CHART, 0.0), CHART_INK]

## Ruled squares on paper: thin ink lines, a red-brown ring for the hinted square.
func _style_cell(item: Button, fill: Color, hinted: bool) -> void:
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var box := StyleBoxFlat.new()
        box.bg_color = fill
        if mode == "hover":
            box.bg_color = Color(CHART_INK, 0.08) if fill.a == 0.0 else fill.lightened(0.08)
        elif mode == "pressed":
            box.bg_color = Color(CHART_INK, 0.18)
        box.border_color = SECONDARY if hinted else Color(CHART_INK, 0.45)
        box.set_border_width_all(4 if hinted else 1)
        item.add_theme_stylebox_override(mode, box)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = SECONDARY
    focus.set_border_width_all(3)
    item.add_theme_stylebox_override("focus", focus)

func _refresh() -> void:
    var n: int = int(level["size"])
    if _in_daily():
        heading.text = TranslationServer.translate("Today's board · %s") % str(level["name"])
    else:
        heading.text = TranslationServer.translate("Puzzle %d · %s") % [int(state["level"]) + 1, str(level["name"])]
    chapter_label.visible = not _in_daily()
    chapter_label.text = Chapters.line(int(state["level"]), Factory.COUNT) if not _in_daily() else ""
    _refresh_badges()
    _refresh_daily()
    help_label.visible = not _in_daily() and int(state["level"]) == 0
    var ships: int = 0
    var current_rows: Array = [0,0,0,0,0]
    var current_cols: Array = [0,0,0,0,0]
    for index in range(cells.size()):
        var value: int = int(state["entries"][index])
        if value == 1:
            ships += 1
            current_rows[int(index / 5)] += 1
            current_cols[index % 5] += 1
        var item: Button = cells[index]
        var fixed: bool = _lookup_fixed(index)
        item.disabled = fixed
        item.text = ""
        marks[index].show_mark(value, fixed, CHART_INK)
        var colors: Array = _cell_colors(index, value)
        _style_cell(item, colors[0], index == hint_index)
        # The words live only in the accessibility name; the drawn marks show the state.
        var spoken: String = _cell_caption(value).replace("\n", " ")
        if value == 2:
            spoken = TranslationServer.translate("WATER")
        if value == 0:
            spoken = TranslationServer.translate("EMPTY")
        item.accessibility_name = TranslationServer.translate("Row %d, column %d, %s %s") % [
            int(index / n) + 1, index % n + 1,
            TranslationServer.translate("fixed" if fixed else "editable"), spoken]
        item.accessibility_description = TranslationServer.translate("Tap to cycle marks; fixed endpoints or numbered clues cannot change")
    for i in range(5):
        _set_clue(top_counts[i], int(level["cols"][i]), int(current_cols[i]))
        top_counts[i].accessibility_name = TranslationServer.translate("Column %d: %d of %d ship cells placed") % [
            i + 1, int(current_cols[i]), int(level["cols"][i])]
        _set_clue(row_counts[i], int(level["rows"][i]), int(current_rows[i]))
        row_counts[i].accessibility_name = TranslationServer.translate("Row %d: %d of %d ship cells placed") % [
            i + 1, int(current_rows[i]), int(level["rows"][i])]
    progress_label.text = TranslationServer.translate("%d of 6 ship squares marked") % ships
    tray.show_tray(state["entries"], _given_ships(), Rules.complete(level, state["entries"]))
    _place_fleet.call_deferred()
    harbors_label.text = TranslationServer.translate("Harbors found: %d of %d") % [Progress.solved_count(state), Factory.COUNT]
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
    elif _warned():
        status_color = ERROR
    status_label.add_theme_color_override("font_color", status_color)
    status_label.add_theme_color_override("font_focus_color", status_color)
    status_label.add_theme_color_override("font_hover_pressed_color", status_color)
    undo_button.disabled = history.is_empty()
    hint_button.disabled = solved
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    prev_button.disabled = _in_daily() or int(state["level"]) == 0
    # After a solve the way on is the one filled action, right under the chart.
    var onward: String = "Next puzzle"
    if _in_daily():
        onward = "Back to my boards"
    elif next_button.disabled:
        onward = "Today's board"
    onward_button.text = onward
    onward_button.accessibility_name = onward
    onward_button.visible = solved

## Shows the target alone; the placed count is drawn as pips, never as a fraction.
func _set_clue(item: Label, target: int, placed: int) -> void:
    item.text = str(target)
    item.set_meta("target", target)
    item.set_meta("placed", placed)
    item.queue_redraw()

func _save() -> void:
    if _in_daily() and not DailyBoard.save(Daily.today(), true, state):
        push_warning(TITLE + " could not save today's board locally.")
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning(TITLE + " could not save progress locally.")

func _share() -> void:
    var message: String = TITLE + TranslationServer.translate(": can you solve puzzle %d?") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    status_label.text = TranslationServer.translate("Challenge text prepared. Clipboard access may vary.")
