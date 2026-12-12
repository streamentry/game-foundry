extends Control
## Independently branded and controlled GDScript Star Atlas research prototype.
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Motion = preload("res://scripts/motion.gd")
const StarMark = preload("res://scripts/star_mark.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Coach = preload("res://scripts/coach.gd")
const Constellation = preload("res://scripts/constellation.gd")
const AtlasPanel = preload("res://scripts/atlas_panel.gd")
const SETTINGS_PATH: String = "user://settings.json"

# Night-sky tokens (see DESIGN.md section 2).
const BG_TOP := Color("#1E2A5E")
const BG_BOTTOM := Color("#0A0F2C")
const SURFACE_ALT := Color("#26366B")
# Tonal fill for Undo: the one soft-filled action, next to the outlined Restart and Hint.
const TONAL := Color("#2E4280")
const SURFACE_HOVER := Color("#30437F")
const PRESSED := Color("#16214A")
const INK := Color("#F4F1E6")
const INK_MUTED := Color("#B9C2E0")
const ACCENT := Color("#F5D27A")
const ACCENT_INK := Color("#0A0F2C")
const SUCCESS := Color("#9FE3B5")
const ERROR := Color("#FF9B8A")
const FOCUS := Color("#9CC3FF")
const CELL_LINE := Color("#2D3D7A")
const TINTS: Array = [Color("#1C2A5C"), Color("#213166"), Color("#18244F"), Color("#26366B"), Color("#1F2D5E")]
const CELL_SIZE: int = 64
const OUTLINE_WIDTH: float = 4.0
## Widest board that fits a 414 px phone with 18 px margins: 8 cells of 44 px.
const BOARD_MAX: int = 380
## Side margins of the page (see _build_ui); a board must fit between them.
const PAGE_MARGIN: int = 18
## Smallest touch-target cell. Gaps shrink before cells go below this.
const CELL_FLOOR: int = 44
## Last-resort cell size for the largest (8 x 8) board on a 375 px phone. Region borders
## need a visible gap, so the gap never goes below MIN_GAP.
const CELL_FALLBACK: int = 40
const MIN_GAP: int = 2

var state: Dictionary = {}
## The saved journey while a daily board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
var daily_index: int = -1
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note: String = ""
var level: Dictionary = {}
var gap: int = 6
var cell_px: int = CELL_SIZE
var history: Array = []
var cells: Array = []
var marks: Array = []
var motion := Motion.new()
var board: Control
var grid: GridContainer
var outline: Control
var constellation: Constellation
## Key of the solved board whose constellation is shown ("" when none is shown).
var constellation_key: String = ""
## True from the move that solved the board until its constellation is drawn.
var solve_just_now: bool = false
var heading: Label
var chapter_label: Label
var coach_label: Label
## First-board coach step (see coach.gd); Coach.DONE once finished.
var coach_step: int = 0
var daily_button: Button
var daily_label: Label
var status_label: Label
var progress_label: Label
var prev_button: Button
var atlas_button: Button
var atlas: AtlasPanel
var next_button: Button
var undo_button: Button
var hint_button: Button
var reduce_toggle: CheckButton

func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    coach_step = Coach.load_step()
    if int(state["unlocked"]) > 1:
        coach_step = Coach.DONE   # a returning player who already solved board 1 never sees the coach
    var linked: int = _query_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    motion.reduced_motion = _load_reduced_motion()
    _build_ui()
    _load_level()
    get_viewport().size_changed.connect(_fit_board)
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()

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


func _save_reduced_motion(on: bool) -> void:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Star Atlas could not save its motion setting.")
        return
    file.store_string(JSON.stringify({"reduced_motion": on}))
    file.close()


func _sky() -> TextureRect:
    var gradient := Gradient.new()
    gradient.colors = PackedColorArray([BG_TOP, BG_BOTTOM])
    var texture := GradientTexture2D.new()
    texture.gradient = gradient
    texture.width = 4
    texture.height = 256
    texture.fill_from = Vector2(0.5, 0.0)
    texture.fill_to = Vector2(0.5, 1.0)
    var sky := TextureRect.new()
    sky.texture = texture
    sky.stretch_mode = TextureRect.STRETCH_SCALE
    sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
    sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    return sky


func _box(fill: Color, radius: int, border: Color = Color(0, 0, 0, 0), width: int = 0, raised: bool = false) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.set_corner_radius_all(radius)
    if width > 0:
        box.border_color = border
        box.set_border_width_all(width)
    if raised:
        box.shadow_color = Color(0, 0, 0, 0.35)
        box.shadow_size = 4
        box.shadow_offset = Vector2(0, 2)
    return box


func _text(message: String, size_px: int, color: Color = INK) -> Label:
    var item := Label.new()
    item.text = message
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", size_px)
    item.add_theme_color_override("font_color", color)
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    return item


func _headline(message: String) -> Label:
    var item := _text(message, 27)
    var serif := SystemFont.new()
    serif.font_names = PackedStringArray(["Georgia", "Times New Roman", "serif"])  # z4: not ui
    serif.font_weight = 700
    item.add_theme_font_override("font", serif)
    return item


## Secondary action by default: no fill at rest, a 2 px ink-muted outline, ink text.
## primary = true gives the one filled button of a state (Next, once the round is solved).
func _button(message: String, callback: Callable, primary: bool = false) -> Button:
    var item := Button.new()
    item.text = message
    item.accessibility_name = tr(message)
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    if primary:
        _style_primary(item)
    else:
        _style_outline(item)
    item.pressed.connect(callback)
    return item

## Undo: the one tonal action (soft fill, ink text, the same 1 px ink-muted edge as the outlines).
func _tonal_button(message: String, callback: Callable) -> Button:
    var item := _button(message, callback)
    item.add_theme_stylebox_override("normal", _box(TONAL, 12, INK_MUTED, 1))
    item.add_theme_stylebox_override("hover", _box(TONAL.lightened(0.06), 12, INK_MUTED, 1))
    item.add_theme_stylebox_override("pressed", _box(TONAL.darkened(0.08), 12, INK_MUTED, 1))
    item.add_theme_stylebox_override("disabled", _box(TONAL, 12, Color(INK_MUTED, 0.5), 1))
    item.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), 12, FOCUS, 3))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        item.add_theme_color_override(mode, INK)
    item.add_theme_color_override("font_disabled_color", Color(INK, 0.45))
    return item

## Quiet text-style navigation: no fill, no border, muted ink; disabled is muted and faint.
func _nav_button(message: String, callback: Callable) -> Button:
    var item := _button(message, callback)
    _style_nav(item)
    return item

func _style_primary(item: Button) -> void:
    var clear := Color(0, 0, 0, 0)
    item.add_theme_stylebox_override("normal", _box(ACCENT, 12, clear, 0, true))
    item.add_theme_stylebox_override("hover", _box(ACCENT.lightened(0.08), 12, clear, 0, true))
    item.add_theme_stylebox_override("pressed", _box(ACCENT.darkened(0.12), 12))
    item.add_theme_stylebox_override("disabled", _box(Color(ACCENT, 0.4), 12))
    item.add_theme_stylebox_override("focus", _box(clear, 12, FOCUS, 3))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        item.add_theme_color_override(mode, ACCENT_INK)
    item.add_theme_color_override("font_disabled_color", Color(ACCENT_INK, 0.45))

func _style_outline(item: Button) -> void:
    var clear := Color(0, 0, 0, 0)
    item.add_theme_stylebox_override("normal", _box(clear, 12, INK_MUTED, 2))
    item.add_theme_stylebox_override("hover", _box(SURFACE_ALT, 12, INK_MUTED, 2))
    item.add_theme_stylebox_override("pressed", _box(PRESSED, 12, INK_MUTED, 2))
    item.add_theme_stylebox_override("disabled", _box(clear, 12, Color(INK_MUTED, 0.5), 1))
    item.add_theme_stylebox_override("focus", _box(clear, 12, FOCUS, 3))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        item.add_theme_color_override(mode, INK)
    item.add_theme_color_override("font_disabled_color", Color(INK, 0.45))

func _style_nav(item: Button) -> void:
    var clear := Color(0, 0, 0, 0)
    for state_name in ["normal", "hover", "pressed", "disabled"]:
        item.add_theme_stylebox_override(state_name, _box(clear, 12))
    item.add_theme_stylebox_override("focus", _box(clear, 12, FOCUS, 3))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        item.add_theme_color_override(mode, INK_MUTED)
    item.add_theme_color_override("font_disabled_color", Color(INK_MUTED, 0.6))


func _row() -> HBoxContainer:
    var item := HBoxContainer.new()
    item.add_theme_constant_override("separation", 8)
    return item


func _build_ui() -> void:
    add_child(_sky())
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
    column.add_child(_text("STAR ATLAS / QUIET CONSTELLATIONS", 16, ACCENT))
    column.add_child(_headline("Stars. A little order."))
    column.add_child(_text("Place one star in each row, column, and lettered region. Stars may not touch, even diagonally. Tap: star, dot, empty.", 16))
    heading = _text("", 16, INK_MUTED)
    column.add_child(heading)
    # One muted meta line: the chapter (journey only), then the badges and next goal.
    chapter_label = _text("", 16, INK_MUTED)
    column.add_child(chapter_label)
    coach_label = _text("", 16, ACCENT)
    column.add_child(coach_label)
    var centered := CenterContainer.new()
    column.add_child(centered)
    board = Control.new()
    centered.add_child(board)
    grid = GridContainer.new()
    grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    board.add_child(grid)
    outline = Control.new()
    outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
    outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    outline.draw.connect(_draw_regions.bind(outline))
    board.add_child(outline)
    constellation = Constellation.new()
    constellation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    board.add_child(constellation)
    grid.resized.connect(outline.queue_redraw)
    progress_label = _text("", 16)
    column.add_child(progress_label)
    status_label = _text("", 16)
    column.add_child(status_label)
    var buttons := _row()
    undo_button = _tonal_button("Undo", _undo)
    buttons.add_child(undo_button)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to fill in one star.")
    buttons.add_child(hint_button)
    buttons.add_child(_button("Restart", _restart))
    column.add_child(buttons)
    # Wraps onto a second line instead of widening the column when the text grows (QA Z4).
    var nav := HFlowContainer.new()
    nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    nav.add_theme_constant_override("h_separation", 8)
    nav.add_theme_constant_override("v_separation", 8)
    prev_button = _nav_button("Previous", _previous)
    next_button = _nav_button("Next puzzle", _next)
    daily_button = _nav_button("Today's board", _toggle_daily)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    nav.add_child(prev_button)
    nav.add_child(next_button)
    nav.add_child(daily_button)
    column.add_child(nav)
    daily_label = _text("", 16, INK_MUTED)
    column.add_child(daily_label)
    # Extras sit in their own quiet text row under the navigation, never a bordered button.
    var extras := HFlowContainer.new()
    extras.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    atlas_button = _nav_button("Atlas", _open_atlas)
    atlas_button.accessibility_description = tr("Every round by chapter. Opens any round you have reached.")
    extras.add_child(atlas_button)
    extras.add_child(_nav_button("Copy challenge", _share))
    column.add_child(extras)
    reduce_toggle = CheckButton.new()
    reduce_toggle.text = "Reduce motion"
    reduce_toggle.accessibility_name = tr("Reduce motion")
    reduce_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_toggle.add_theme_font_size_override("font_size", 16)
    reduce_toggle.add_theme_color_override("font_color", INK)
    reduce_toggle.add_theme_color_override("font_focus_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_color", INK)
    reduce_toggle.button_pressed = motion.reduced_motion
    reduce_toggle.toggled.connect(_on_reduce_toggled)
    column.add_child(reduce_toggle)
    column.add_child(_text("No countdown, ads, or score penalty.", 16, INK_MUTED))
    atlas = AtlasPanel.new()
    add_child(atlas)
    atlas.board_chosen.connect(_on_atlas_board_chosen)
    atlas.closed.connect(_on_atlas_closed)


func _style_cell(cell: Button, tint: Color) -> void:
    cell.add_theme_stylebox_override("normal", _box(tint, 10, CELL_LINE, 1))
    cell.add_theme_stylebox_override("hover", _box(tint.lightened(0.06), 10, CELL_LINE, 1))
    cell.add_theme_stylebox_override("pressed", _box(tint.darkened(0.1), 10, CELL_LINE, 1))
    cell.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), 10, FOCUS, 3))


func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    history.clear()
    solve_note = ""
    solve_just_now = false
    constellation_key = ""
    constellation.clear()
    var n: int = int(level["size"])
    grid.columns = n
    grid.add_theme_constant_override("h_separation", gap)
    grid.add_theme_constant_override("v_separation", gap)
    for old in grid.get_children():
        grid.remove_child(old)
        old.queue_free()
    cells.clear()
    marks.clear()
    _fit_board()   # sets gap and cell_px before the cells are built
    # Region letters are printed once per region (on its first square, top-left), not in
    # every square; the gold borders and the tints carry the regions (QA A2, A4).
    var first_of: Dictionary = {}
    var ranks: Dictionary = Rules.region_letter_ranks(level)
    for index in range(n * n):
        var region: int = int(level["regions"][index])
        if not first_of.has(region):
            first_of[region] = index
    for index in range(n * n):
        var cell := Button.new()
        cell.custom_minimum_size = Vector2(cell_px, cell_px)
        cell.focus_mode = Control.FOCUS_ALL
        cell.text = ""
        cell.pressed.connect(_tap.bind(index))
        var region: int = int(level["regions"][index])
        _style_cell(cell, TINTS[int(ranks[region]) % TINTS.size()])
        if int(first_of[region]) == index:
            cell.add_child(_region_letter(Rules.region_letter(level, region)))
        var mark := StarMark.new()
        mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
        cell.add_child(mark)
        grid.add_child(cell)
        cells.append(cell)
        marks.append(mark)
    _refresh()
    motion.stagger_in(cells)


## Re-fits the n x n board to the page width (a 375 px phone has 343 px between the margins;
## 414 px and wider keep the original 64 px cells and 6/4 px gaps). Gaps shrink before the
## cells go below CELL_FLOOR (never under MIN_GAP); when even that cannot reach CELL_FLOOR,
## cells shrink to CELL_FALLBACK with the MIN_GAP gap.
func _fit_board() -> void:
    if board == null or level.is_empty():
        return
    var n: int = int(level["size"])
    var page: float = get_viewport().get_visible_rect().size.x
    var room: float = minf(float(BOARD_MAX), page - 2.0 * PAGE_MARGIN)
    gap = 6 if n <= 6 else 4
    var chosen: int = MIN_GAP
    for candidate in [gap, MIN_GAP]:
        if (room - (n - 1) * candidate) / float(n) >= CELL_FLOOR:
            chosen = candidate
            break
    gap = chosen
    var floor_px: int = CELL_FLOOR if (room - (n - 1) * gap) / float(n) >= CELL_FLOOR else CELL_FALLBACK
    cell_px = clampi(int((room - (n - 1) * gap) / float(n)), floor_px, CELL_SIZE)
    grid.add_theme_constant_override("h_separation", gap)
    grid.add_theme_constant_override("v_separation", gap)
    var side_px: int = n * cell_px + (n - 1) * gap
    board.custom_minimum_size = Vector2(side_px, side_px)
    for cell in cells:
        (cell as Button).custom_minimum_size = Vector2(cell_px, cell_px)
    outline.queue_redraw()


## The letter that names a region, printed once in its first square (top-left corner).
func _region_letter(letter: String) -> Label:
    var item := Label.new()
    item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    item.offset_left = 6.0
    item.offset_top = 6.0
    item.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    item.vertical_alignment = VERTICAL_ALIGNMENT_TOP
    item.mouse_filter = Control.MOUSE_FILTER_IGNORE
    item.text = letter
    item.add_theme_font_size_override("font_size", 18)
    item.add_theme_color_override("font_color", INK)
    item.add_theme_color_override("font_focus_color", INK)
    item.add_theme_color_override("font_hover_pressed_color", INK)
    return item


func _tap(index: int) -> void:
    var old: int = int(state["entries"][index])
    var next: int = (old + 1) % 3
    _set_entry(index, next)
    # Only a real tap advances the coach; Hint reveals also go through _set_entry.
    if Coach.visible_on(coach_step, _in_daily(), int(state["level"])) and int(state["entries"][index]) == next:
        var solved: bool = Rules.complete(level, state["entries"])
        var before: int = coach_step
        coach_step = Coach.advance(coach_step, old, next, solved)
        if coach_step != before:
            Coach.save_step(coach_step)
        _refresh_coach()


func _set_entry(index: int, next: int) -> void:
    var was_solved: bool = Rules.complete(level, state["entries"])
    history.append(state["entries"].duplicate())
    if history.size() > 64:
        history.pop_front()
    if not Progress.update(state, index, next):
        history.pop_back()
        return
    if _in_daily():
        state["unlocked"] = journey_state["unlocked"]   # a daily board never unlocks journey boards
    if not was_solved and Rules.complete(level, state["entries"]):
        _on_solved()
        solve_just_now = true
        if not _in_daily() and int(state["level"]) == 0 and coach_step < Coach.DONE:
            coach_step = Coach.DONE   # board 1 solved by any route (taps or hints) ends the coach
            Coach.save_step(coach_step)
    var cell: Button = cells[index]
    motion.press(cell)
    motion.pop(cell)
    _save()
    _refresh()
    if Rules.complete(level, state["entries"]):
        motion.sweep(cells)
        motion.celebrate(self, board.get_global_rect().get_center(), [ACCENT, SUCCESS, INK])
    elif next == 1:
        if _clashes(index):
            motion.shake(cell)
        else:
            var region: int = int(level["regions"][index])
            if _stars_in_region(region) == 1:
                motion.sweep(_cells_in_region(region))


## Records a solve once: a daily board counts toward the streak, a journey board
## toward the badges. Neither changes the other or the journey's unlocked boards.
func _on_solved() -> void:
    solve_note = ""
    if _in_daily():
        Daily.record_solve(Daily.today())
    else:
        var board: int = int(state["level"]) + 1
        solve_note = Milestones.record(str(int(state["level"])), Factory.COUNT)
        if Chapters.is_last_in_chapter(board, Factory.COUNT):
            var chapter_note: String = str(TranslationServer.translate("Chapter complete: %s.")) % Chapters.name_of(board)
            solve_note = (solve_note + " " + chapter_note).strip_edges()


func _clashes(index: int) -> bool:
    var n: int = int(level["size"])
    for other in Rules.stars(state["entries"]):
        if other == index:
            continue
        if int(other / n) == int(index / n) or int(other) % n == index % n \
                or int(level["regions"][other]) == int(level["regions"][index]) \
                or Rules.touching(index, int(other), n):
            return true
    return false


func _stars_in_region(region: int) -> int:
    var count: int = 0
    for i in range(level["regions"].size()):
        if int(level["regions"][i]) == region and int(state["entries"][i]) == 1:
            count += 1
    return count


func _cells_in_region(region: int) -> Array:
    var out: Array = []
    for i in range(cells.size()):
        if int(level["regions"][i]) == region:
            out.append(cells[i])
    return out


func _draw_regions(canvas: Control) -> void:
    if cells.is_empty():
        return
    var half: float = OUTLINE_WIDTH / 2.0
    var n: int = int(level["size"])
    for i in range(cells.size()):
        var rect: Rect2 = (cells[i] as Control).get_rect()
        var row: int = int(i / n)
        var col: int = i % n
        var region: int = int(level["regions"][i])
        # Walls run through the gaps between cells and reach half a gap (plus half the line
        # width) past each cell corner, so neighbouring walls meet and close at every corner.
        var up: float = (gap / 2.0 if row > 0 else 0.0) + half
        var down: float = (gap / 2.0 if row < n - 1 else 0.0) + half
        var left: float = (gap / 2.0 if col > 0 else 0.0) + half
        var right: float = (gap / 2.0 if col < n - 1 else 0.0) + half
        var top: float = rect.position.y - up
        var bottom: float = rect.end.y + down
        var line_left: float = rect.position.x - left
        var line_right: float = rect.end.x + right
        # Right wall: board edge, or a boundary with a different region.
        if col == n - 1 or int(level["regions"][i + 1]) != region:
            var x: float = rect.end.x + (gap / 2.0 if col < n - 1 else 0.0)
            canvas.draw_line(Vector2(x, top), Vector2(x, bottom), ACCENT, OUTLINE_WIDTH)
        # Bottom wall: board edge, or a boundary with a different region.
        if row == n - 1 or int(level["regions"][i + n]) != region:
            var y: float = rect.end.y + (gap / 2.0 if row < n - 1 else 0.0)
            canvas.draw_line(Vector2(line_left, y), Vector2(line_right, y), ACCENT, OUTLINE_WIDTH)
        # Left and top walls of the board itself.
        if col == 0:
            canvas.draw_line(Vector2(rect.position.x, top), Vector2(rect.position.x, bottom), ACCENT, OUTLINE_WIDTH)
        if row == 0:
            canvas.draw_line(Vector2(line_left, rect.position.y), Vector2(line_right, rect.position.y), ACCENT, OUTLINE_WIDTH)


func _hint() -> void:
    var index: int = int(state["level"])
    var hint: Dictionary = Hints.next_hint(level, state["entries"], Factory.reference_stars(index))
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
    if not hint["cells"].is_empty():
        (cells[int(hint["cells"][0])] as Button).grab_focus()


func _undo() -> void:
    if history.is_empty():
        return
    state["entries"] = history.pop_back()
    _save()
    _refresh()


func _restart() -> void:
    history.clear()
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
    motion.slide_swap(board, 1)


func _previous() -> void:
    if _in_daily() or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(board, -1)


func _open_atlas() -> void:
    if not _in_daily():
        atlas.open(int(state["unlocked"]), int(state["level"]))


## Locked boards are ignored and the panel stays open.
func _on_atlas_board_chosen(index: int) -> void:
    if _in_daily() or index < 0 or index >= int(state["unlocked"]):
        return
    atlas.visible = false
    var old: int = int(state["level"])
    if index != old:
        Progress.set_level(state, index)
        _save()
        _load_level()
        motion.slide_swap(board, 1 if index > old else -1)
    atlas_button.grab_focus()


func _on_atlas_closed() -> void:
    atlas_button.grab_focus()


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
    var resumed: Array = _saved_daily_entries(daily_index)
    if not resumed.is_empty():
        state["entries"] = resumed
    _load_level()
    DailyBoard.save(Daily.today(), true, state)


## Entries of today's board saved before the app closed, or [] to start fresh.
## The saved copy is checked with the game's own validation; a board for another
## index is ignored.
func _saved_daily_entries(index: int) -> Array:
    var raw: Dictionary = DailyBoard.state_for(Daily.today())
    if raw.is_empty() or int(raw.get("level", -1)) != index:
        return []
    var clean: Dictionary = Progress.validated(raw)
    if int(clean["level"]) != index:
        return []
    return clean["entries"]


func _leave_daily() -> void:
    DailyBoard.save(Daily.today(), false, state)
    state = journey_state
    journey_state = {}
    daily_index = -1
    _load_level()


func _on_reduce_toggled(on: bool) -> void:
    motion.reduced_motion = on
    _save_reduced_motion(on)
    _refresh()


func _refresh() -> void:
    if _in_daily():
        heading.text = tr("TODAY'S BOARD   •   %s") % str(level["name"])
    else:
        heading.text = tr("ROUND %d OF %d   •   %s") % [
            int(state["level"]) + 1, Factory.COUNT, str(level["name"])]
    _refresh_meta()
    _refresh_daily()
    _refresh_coach()
    var n: int = int(level["size"])
    var clash_cells: Array = Rules.first_clash(level, state["entries"]).get("cells", [])
    for index in range(cells.size()):
        var cell: Button = cells[index]
        var region: int = int(level["regions"][index])
        var value: int = int(state["entries"][index])
        cell.accessibility_name = tr("Row %d, column %d, region %s, %s") % [
            int(index / n) + 1, index % n + 1, Rules.region_letter(level, region),
            tr("star") if value == 1 else (tr("dot") if value == 2 else tr("empty"))]
        if clash_cells.has(index):
            cell.accessibility_name += ", " + tr("clashing")
        (marks[index] as StarMark).show_state(value, motion.reduced_motion)
        (marks[index] as StarMark).set_clash(clash_cells.has(index))
    outline.queue_redraw()
    var selected: int = Rules.stars(state["entries"]).size()
    progress_label.text = tr("%d of %d stars placed") % [selected, n]
    status_label.text = Rules.status(level, state["entries"])
    var solved: bool = Rules.complete(level, state["entries"])
    if solved and HintLog.used(_level_key()) > 0:
        status_label.text += " " + HintLog.solved_note(_level_key())
    if solved and solve_note != "":
        status_label.text += " " + solve_note
    var clash: bool = not Rules._valid_set(level, Rules.stars(state["entries"]))
    status_label.add_theme_color_override("font_color", SUCCESS if solved else (ERROR if clash else INK))
    status_label.add_theme_color_override("font_focus_color", SUCCESS if solved else (ERROR if clash else INK))
    status_label.add_theme_color_override("font_hover_pressed_color", SUCCESS if solved else (ERROR if clash else INK))
    undo_button.disabled = history.is_empty()
    hint_button.disabled = solved
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    prev_button.disabled = _in_daily() or int(state["level"]) == 0
    # Next stays quiet until the round is solved; then it is the one next action, so it takes the accent.
    if solved and not next_button.disabled:
        _style_primary(next_button)
    else:
        _style_nav(next_button)
    atlas_button.disabled = _in_daily()
    _refresh_constellation()


## Solved board: the constellation is drawn once per solve (animated only on the solving
## move). Any other state clears it. A board whose cells are not laid out yet waits a frame.
func _refresh_constellation() -> void:
    if not Rules.complete(level, state["entries"]):
        constellation.clear()
        constellation_key = ""
        solve_just_now = false
        return
    var key: String = _level_key() + str(state["entries"])
    if key == constellation_key:
        return
    var n: int = int(level["size"])
    var stars: Array = Constellation.chain(Rules.stars(state["entries"]), n)
    var centres := PackedVector2Array()
    for index in stars:
        var cell: Control = cells[int(index)]
        if cell.size.x <= 0.0 or cell.size.y <= 0.0:
            call_deferred("_refresh_constellation")
            return
        centres.append(cell.get_rect().get_center())
    constellation_key = key
    constellation.show_chain(centres, motion.reduced_motion or not solve_just_now)
    solve_just_now = false


## One meta line under the heading: the chapter (journey only), then the badges and next goal.
func _refresh_meta() -> void:
    var parts: PackedStringArray = []
    if not _in_daily():
        parts.append(Chapters.line(int(state["level"]) + 1, Factory.COUNT))
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if line != "":
            parts.append(line)
    chapter_label.text = "  •  ".join(parts)
    chapter_label.visible = not parts.is_empty()


## Coach line over the board: fades in (alpha only) when its text changes, instant under reduced motion.
func _refresh_coach() -> void:
    var shown: bool = Coach.visible_on(coach_step, _in_daily(), int(state["level"]))
    var text: String = Coach.step_text(coach_step) if shown else ""
    coach_label.visible = shown
    if text == coach_label.text:
        return
    coach_label.text = text
    coach_label.modulate.a = 1.0
    if shown and not motion.reduced_motion:
        coach_label.modulate.a = 0.0
        coach_label.create_tween().tween_property(coach_label, "modulate:a", 1.0, 0.2)


func _refresh_daily() -> void:
    var caption := "Back to my boards" if _in_daily() else "Today's board"
    daily_button.text = caption
    daily_button.accessibility_name = caption
    daily_label.text = Daily.status_text(Daily.today())


func _save() -> void:
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning("Star Atlas could not save locally.")
    if _in_daily():
        DailyBoard.save(Daily.today(), true, state)

## Board content on screen that is not UI text: the current round's name.
func localization_exempt() -> Array:
    var board_name: String = str(level.get("name", ""))
    return [] if board_name == "" else [board_name]


func _share() -> void:
    var message: String = tr("Star Atlas: can you solve round %d?") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    status_label.text = tr("Challenge text copied where clipboard access is allowed.")


## Screenshot states for tools/qa_shot.gd (store and QA captures); never called in play.
func qa_mode(mode: String) -> void:
    var stars: Array = Factory.reference_stars(int(state["level"]))
    match mode:
        "mid":
            _set_entry(int(stars[0]), 1)
            _set_entry(int(stars[1]), 1)
        "clash":
            _set_entry(int(stars[0]), 1)
            var n: int = int(level["size"])
            var first: int = int(stars[0])
            var other: int = int(first / n) * n + (first % n + 2) % n
            _set_entry(other, 1)
        "solved":
            for cell in stars:
                _set_entry(int(cell), 1)
        "hint":
            _set_entry(int(stars[0]), 1)
            _hint()
        "atlas":
            state["unlocked"] = maxi(int(state["unlocked"]), 14)
            _open_atlas()
