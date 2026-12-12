extends Control
## Skyline Steps: standalone Godot 4.7.2 player scene; no account or timer.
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
const CityMap = preload("res://scripts/city_map.gd")
const SkylineThumb = preload("res://scripts/skyline_thumb.gd")
const ClueMarks = preload("res://scripts/clue_marks.gd")
const SETTINGS_PATH: String = "user://settings.json"
# Colour tokens, mirrored in games/skyline-steps/DESIGN.md. Drawn from the icon:
# night navy ink, amber and orange accents, cream paper.
const PAPER = Color("#FAF4E8")
const SURFACE = Color("#FFFDF7")
const SURFACE_ALT = Color("#EFE5CF")
const PEER = Color("#F5EDDB")
const SELECTED = Color("#FBD6A0")
## Height tints, light to dark: a height reads by fill as well as by its digit (grayscale too).
const HEIGHT_1 = Color("#FFF6E2")
const HEIGHT_2 = Color("#F6D9A8")
const HEIGHT_3 = Color("#EE8E45")
const HEIGHT_4 = Color("#1E2847")
## The dusk frame around the board: clue numbers sit on it, and a skyline band tops it.
const DUSK = Color("#2B3560")
const DUSK_FAR = Color("#3A4670")
const INK = Color("#1E2847")
const INK_MUTED = Color("#555C73")
const ACCENT = Color("#EE8E45")
const ERROR = Color("#A8322A")
const SUCCESS = Color("#2E6F4E")
const FOCUS = Color("#1E2847")
const BORDER = Color("#555C73")

var state: Dictionary = {}
var level: Dictionary = {}
var selected: int = -1
var history: Array = []
var cells: Array = []
## Edge clue labels keyed "top0".."right3" (see ClueMarks).
var clue_labels: Dictionary = {}
var grid: GridContainer
var frame: PanelContainer
var skyline_band: Control
var board_box: Control
var heading: Label
var chapter_label: Label
var help_label: Label
var daily_button: Button
var daily_label: Label
var city_button: Button
var city_overlay: ColorRect
var city_chapter_title: Label
var city_grid: GridContainer
var city_prev: Button
var city_next: Button
## Zero-based chapter shown on the city map; browsing it never changes the journey.
var city_chapter: int = 0
## Today's board session. While open, the journey (state.level, state.entries,
## state.unlocked) is untouched; today's board keeps its own entries in memory.
var daily_session: bool = false
var daily_date: String = ""
var daily_index: int = -1
var daily_entries: Array = []
var daily_entries_date: String = ""
## Extra line for the solve message (a newly earned badge), shown while solved.
var solve_extra: String = ""
var progress_label: Label
var feedback: Label
var undo_button: Button
var hint_button: Button
var prev_button: Button
var next_button: Button
var reduced_motion_toggle: CheckButton
var motion := Motion.new()

func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    var link: int = _linked_level()
    if link >= 0:
        Progress.set_level(state, link)
    motion.reduced_motion = _load_reduced_motion()
    _build_ui()
    _load_level()
    # A player who closed the app mid-daily comes back to today's board (G7).
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()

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

## Reduce-motion preference lives in user://settings.json, separate from progress.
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

func _save_reduced_motion() -> void:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Skyline Steps could not save settings locally.")
        return
    file.store_string(JSON.stringify({"reduced_motion": motion.reduced_motion}))
    file.close()

func set_reduced_motion(enabled: bool) -> void:
    motion.reduced_motion = enabled
    _save_reduced_motion()
    if reduced_motion_toggle != null and reduced_motion_toggle.button_pressed != enabled:
        reduced_motion_toggle.set_pressed_no_signal(enabled)

## Board content on screen that is not UI text: the current board's name (QA Z4).
func localization_exempt() -> Array:
    var board_name: String = str(level.get("name", ""))
    return [] if board_name == "" else [board_name]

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

func _box(background: Color, border: Color, border_width: int, shadow: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = background
    box.border_color = border
    box.set_border_width_all(border_width)
    box.set_corner_radius_all(12)
    if shadow > 0:
        box.shadow_size = shadow
        box.shadow_color = Color(INK.r, INK.g, INK.b, 0.18)
        box.shadow_offset = Vector2(0, 2)
    return box

## Every state has its own style: normal, hover, pressed, focus, disabled.
## Raised controls cast a soft shadow; pressed controls sink (no shadow, darker fill).
func _style_button(item: Button, background: Color, foreground: Color, raised: bool = true,
        border: Color = BORDER, border_width: int = 1) -> void:
    var shadow: int = 3 if raised else 0
    item.add_theme_stylebox_override("normal", _box(background, border, border_width, shadow))
    item.add_theme_stylebox_override("hover", _box(background.lightened(0.05), border, border_width, shadow))
    item.add_theme_stylebox_override("pressed", _box(background.darkened(0.08), border, 2, 0))
    item.add_theme_stylebox_override("disabled", _box(background, border, border_width, 0))
    item.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, FOCUS, 3, 0))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, foreground)

func _button(text_value: String, callback: Callable, primary: bool = false) -> Button:
    var button := Button.new()
    button.text = text_value
    button.accessibility_name = tr(text_value)
    button.custom_minimum_size = Vector2(0, 54)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 17)
    _style_button(button, ACCENT if primary else SURFACE, INK)
    button.pressed.connect(callback)
    return button

## Secondary action: no fill at rest, a 2 px ink-muted outline, ink text, no shadow.
func _outline_button(text_value: String, callback: Callable) -> Button:
    var button := _button(text_value, callback)
    _style_outline(button)
    return button

## Undo is the one tonal utility button: a soft surface_alt fill with a 1 px ink border.
func _tonal_button(text_value: String, callback: Callable) -> Button:
    var button := _button(text_value, callback)
    _style_tonal(button)
    return button

func _style_tonal(item: Button) -> void:
    item.add_theme_stylebox_override("normal", _box(SURFACE_ALT, BORDER, 1, 0))
    item.add_theme_stylebox_override("hover", _box(SURFACE_ALT.lightened(0.06), BORDER, 1, 0))
    item.add_theme_stylebox_override("pressed", _box(SURFACE_ALT.darkened(0.08), BORDER, 2, 0))
    item.add_theme_stylebox_override("disabled", _box(SURFACE_ALT.lerp(PAPER, 0.45), BORDER, 1, 0))
    item.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, FOCUS, 3, 0))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, INK)

func _style_outline(item: Button) -> void:
    item.add_theme_stylebox_override("normal", _box(Color.TRANSPARENT, BORDER, 2, 0))
    item.add_theme_stylebox_override("hover", _box(SURFACE, BORDER, 2, 0))
    item.add_theme_stylebox_override("pressed", _box(SURFACE_ALT, BORDER, 2, 0))
    item.add_theme_stylebox_override("disabled", _box(Color.TRANSPARENT, BORDER, 1, 0))
    item.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, FOCUS, 3, 0))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, INK)

## Navigation: text only, no fill or border, ink-muted text (the quiet row under the actions).
func _nav_button(text_value: String, callback: Callable) -> Button:
    var button := _button(text_value, callback)
    _style_nav(button)
    return button

func _style_nav(item: Button) -> void:
    var clear := Color.TRANSPARENT
    item.add_theme_stylebox_override("normal", _box(clear, clear, 0, 0))
    item.add_theme_stylebox_override("hover", _box(clear, clear, 0, 0))
    item.add_theme_stylebox_override("pressed", _box(clear, clear, 0, 0))
    item.add_theme_stylebox_override("disabled", _box(clear, clear, 0, 0))
    item.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, FOCUS, 3, 0))
    for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
        item.add_theme_color_override(mode, INK_MUTED)

## Buttons wrap onto a second line instead of overflowing when text grows (QA Z4).
func _row() -> HFlowContainer:
    var row := HFlowContainer.new()
    row.add_theme_constant_override("h_separation", 8)
    row.add_theme_constant_override("v_separation", 8)
    row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return row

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
    column.add_child(_label("SKYLINE STEPS / VISIBLE HEIGHTS", 16, INK_MUTED))
    column.add_child(_label("See the city from every side.", 27))
    column.add_child(_label("Each row and column has buildings 1–4. Taller buildings hide smaller ones behind them. Numbers around the edge say how many you can see.", 16))
    heading = _label("", 16)
    column.add_child(heading)
    chapter_label = _label("", 16, INK_MUTED)
    column.add_child(chapter_label)
    board_box = CenterContainer.new()
    board_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(board_box)
    grid = GridContainer.new()
    grid.columns = 6
    grid.add_theme_constant_override("h_separation", 3)
    grid.add_theme_constant_override("v_separation", 3)
    # The board sits in a dusk frame: a skyline band on top, the clue numbers around the grid.
    frame = PanelContainer.new()
    var frame_style := StyleBoxFlat.new()
    frame_style.bg_color = DUSK
    frame_style.set_corner_radius_all(12)
    frame_style.content_margin_left = 8.0
    frame_style.content_margin_right = 8.0
    frame_style.content_margin_top = 8.0
    frame_style.content_margin_bottom = 8.0
    frame.add_theme_stylebox_override("panel", frame_style)
    board_box.add_child(frame)
    var frame_column := VBoxContainer.new()
    frame_column.add_theme_constant_override("separation", 6)
    frame.add_child(frame_column)
    skyline_band = Control.new()
    skyline_band.custom_minimum_size = Vector2(0, 28)
    skyline_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
    skyline_band.draw.connect(_draw_skyline)
    frame_column.add_child(skyline_band)
    frame_column.add_child(grid)
    progress_label = _label("", 16)
    column.add_child(progress_label)
    feedback = _label("", 16)
    feedback.custom_minimum_size = Vector2(0, 24)  # keeps the layout still when the line is empty
    column.add_child(feedback)
    var pad := GridContainer.new()
    pad.columns = 4
    pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    pad.add_theme_constant_override("h_separation", 7)
    pad.add_theme_constant_override("v_separation", 7)
    column.add_child(pad)
    for digit in range(1, 5):
        pad.add_child(_button(str(digit), _enter.bind(digit), true))
    var actions := _row()
    undo_button = _tonal_button("Undo", _undo)
    actions.add_child(undo_button)
    actions.add_child(_outline_button("Erase", _enter.bind(0)))
    hint_button = _outline_button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to fill in one height.")
    actions.add_child(hint_button)
    actions.add_child(_outline_button("Restart", _restart))
    column.add_child(actions)
    var navigation := _row()
    prev_button = _nav_button("Previous", _previous)
    next_button = _nav_button("Next puzzle", _next)
    daily_button = _nav_button("Today's board", _toggle_daily)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    navigation.add_child(prev_button)
    navigation.add_child(next_button)
    navigation.add_child(daily_button)
    column.add_child(navigation)
    daily_label = _label("", 16, INK_MUTED)
    column.add_child(daily_label)
    city_button = _nav_button("City map", _open_city_map)
    city_button.accessibility_description = tr("Choose any unlocked board in this chapter.")
    column.add_child(city_button)
    column.add_child(_nav_button("Copy this challenge", _share))
    reduced_motion_toggle = CheckButton.new()
    reduced_motion_toggle.text = "Reduce motion"
    reduced_motion_toggle.accessibility_name = tr("Reduce motion")
    reduced_motion_toggle.custom_minimum_size = Vector2(0, 48)
    reduced_motion_toggle.add_theme_font_size_override("font_size", 16)
    reduced_motion_toggle.add_theme_color_override("font_color", INK)
    reduced_motion_toggle.add_theme_color_override("font_focus_color", INK)
    reduced_motion_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    reduced_motion_toggle.button_pressed = motion.reduced_motion
    reduced_motion_toggle.toggled.connect(set_reduced_motion)
    column.add_child(reduced_motion_toggle)
    help_label = _label("Top/bottom and left/right numbers are visibility counts. A dash means the clue is omitted. No timer or forced assistance.", 16, INK_MUTED)
    column.add_child(help_label)
    _build_city_map()

## The city map sits above the board, so its own controls get the taps while it is open.
func _build_city_map() -> void:
    city_overlay = ColorRect.new()
    city_overlay.color = PAPER
    city_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    city_overlay.visible = false
    add_child(city_overlay)
    city_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    city_overlay.add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)

    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for token in [["margin_left", 17], ["margin_right", 17], ["margin_top", 21], ["margin_bottom", 22]]:
        margin.add_theme_constant_override(token[0], token[1])
    scroll.add_child(margin)

    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)

    column.add_child(_label("City map", 27))
    city_chapter_title = _label("", 16, INK_MUTED)
    column.add_child(city_chapter_title)
    column.add_child(_label("Finish a board to open the next one. Browsing does not change your place.", 16, INK_MUTED))

    var chapters := _row()
    city_prev = _button("Previous chapter", _city_previous_chapter)
    city_next = _button("Next chapter", _city_next_chapter)
    chapters.add_child(city_prev)
    chapters.add_child(city_next)
    column.add_child(chapters)

    city_grid = GridContainer.new()
    city_grid.columns = 5
    city_grid.add_theme_constant_override("h_separation", 4)
    city_grid.add_theme_constant_override("v_separation", 8)
    column.add_child(city_grid)

    column.add_child(_button("Close", _close_city_map, true))


func _open_city_map() -> void:
    if daily_session:
        return
    city_chapter = Chapters.index_of(int(state["level"]) + 1)
    _refresh_city_map()
    city_overlay.visible = true
    for tile in city_grid.get_children():
        if tile.get_meta("current", false):
            (tile as Button).grab_focus()
            return
    if not city_prev.disabled:
        city_prev.grab_focus()
    else:
        city_next.grab_focus()


## Closing changes nothing. Focus returns to the control that opened it, unless a board was chosen.
func _close_city_map(focus_target: Control = null) -> void:
    city_overlay.visible = false
    var target: Control = focus_target if focus_target != null else city_button
    target.grab_focus()


func _city_previous_chapter() -> void:
    city_chapter = CityMap.clamp_chapter(city_chapter - 1, Factory.COUNT)
    _refresh_city_map()


func _city_next_chapter() -> void:
    city_chapter = CityMap.clamp_chapter(city_chapter + 1, Factory.COUNT)
    _refresh_city_map()


func _refresh_city_map() -> void:
    city_chapter = CityMap.clamp_chapter(city_chapter, Factory.COUNT)
    city_chapter_title.text = Chapters.line(city_chapter * Chapters.SIZE + 1, Factory.COUNT)
    city_prev.disabled = city_chapter == 0
    city_next.disabled = city_chapter >= CityMap.chapter_count(Factory.COUNT) - 1
    for child in city_grid.get_children():
        city_grid.remove_child(child)
        child.queue_free()
    # Milestones loads its saved set on first use; the map reads that set without writing it.
    Milestones.solved_count()
    var solved: Dictionary = Milestones._solved
    var unlocked: int = int(state["unlocked"])
    for index in CityMap.tiles_for_chapter(city_chapter, Factory.COUNT):
        var tile_state: String = CityMap.tile_state(unlocked, solved, index)
        city_grid.add_child(_city_tile(index, tile_state))


## One board tile. Only solved boards show a skyline; locked and open boards show words only.
func _city_tile(index: int, tile_state: String) -> Button:
    var word: String = CityMap.state_word(tile_state)
    var solved: bool = tile_state == "solved"
    var button := Button.new()
    button.custom_minimum_size = CityMap.TILE_MIN
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 16)
    var background: Color = SURFACE
    if tile_state == "open":
        background = SELECTED
    elif tile_state == "locked":
        background = SURFACE_ALT
    _style_button(button, background, INK)
    button.disabled = tile_state == "locked"
    button.accessibility_name = tr("Board %d, %s, %s") % [index + 1, str(Factory.make(index)["name"]), word]
    button.set_meta("current", index == int(state["level"]))
    if solved:
        SkylineThumb.attach(button, Factory.reference_solution(index))
    var label := _label(CityMap.tile_label(index, word), 16, INK, true)
    label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    if solved:
        label.offset_top = -SkylineThumb.STRIP_HEIGHT
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    button.add_child(label)
    button.pressed.connect(_choose_city_board.bind(index))
    return button


## Jumps the journey to an unlocked board. Tapping the board already on screen only closes the map,
## so a board in progress is not cleared.
func _choose_city_board(index: int) -> void:
    if daily_session or not CityMap.can_open(index, int(state["unlocked"])):
        return
    var old: int = int(state["level"])
    if index != old:
        Progress.set_level(state, index)
        _save()
        _load_level()
        motion.slide_swap(board_box, 1 if index > old else -1)
    _close_city_map(cells[0])


## The skyline band: dusk sky, a row of building silhouettes in ink, and lit windows in amber.
## Drawn only (no text), so it adds no copy and no colour-only meaning.
func _draw_skyline() -> void:
    var band := skyline_band
    var w: float = band.size.x
    var h: float = band.size.y
    band.draw_rect(Rect2(Vector2.ZERO, band.size), DUSK_FAR, true)
    var towers: Array = [0.45, 0.80, 0.60, 1.00, 0.70, 0.90, 0.50, 0.75, 0.95, 0.65, 0.85, 0.55]
    var slot: float = w / float(towers.size())
    for i in range(towers.size()):
        var top: float = h * (1.0 - float(towers[i]))
        var x: float = i * slot
        band.draw_rect(Rect2(x, top, slot - 2.0, h - top), INK, true)
        if i % 2 == 0 and h - top > 10.0:
            band.draw_rect(Rect2(x + slot * 0.3, top + 6.0, 4.0, 4.0), HEIGHT_2, true)

func _height_tint(height: int) -> Color:
    match height:
        1:
            return HEIGHT_1
        2:
            return HEIGHT_2
        3:
            return HEIGHT_3
        _:
            return HEIGHT_4

func _clue(label: String) -> Label:
    var item := _label(label, 18, PAPER, true)
    item.custom_minimum_size = Vector2(50, 50)
    return item

## An edge clue label; its text and name are set by _refresh_clues().
func _edge_clue(edge: String, index: int) -> Label:
    var item := _clue("")
    clue_labels["%s%d" % [edge, index]] = item
    return item

## Matched clues show brackets and turn green; the words are in the spoken name.
func _refresh_clues(entries: Array) -> void:
    var marks: Dictionary = ClueMarks.matched(level, entries)
    for edge in ClueMarks.EDGES:
        for index in range(4):
            var key: String = "%s%d" % [edge, index]
            if not clue_labels.has(key):
                continue
            var item: Label = clue_labels[key]
            var clue: int = ClueMarks.edge_clue(level, edge, index)
            var is_matched: bool = bool(marks[key])
            item.text = ClueMarks.clue_text(clue, is_matched)
            item.accessibility_name = ClueMarks.clue_name(edge, index, clue, is_matched)
            item.add_theme_color_override("font_color", HEIGHT_2 if is_matched else PAPER)

func _add_cell(index: int) -> void:
    var cell := Button.new()
    cell.custom_minimum_size = Vector2(50, 50)
    cell.focus_mode = Control.FOCUS_ALL
    cell.add_theme_font_size_override("font_size", 23)
    cell.pressed.connect(_select.bind(index))
    cell.draw.connect(_draw_blank.bind(cell))
    grid.add_child(cell)
    cells.append(cell)
    if selected < 0 and int(Rules.blank(level)[index]) == 0:
        selected = index

## The board on screen: today's board in the daily session, else the journey level.
func _board_index() -> int:
    return daily_index if daily_session else int(state["level"])

func _entries() -> Array:
    return daily_entries if daily_session else state["entries"]

func _set_entries(entries: Array) -> void:
    if daily_session:
        daily_entries = entries
    else:
        state["entries"] = entries

## Key for hint counts: today's key in the daily session, else the journey level.
func _hint_key() -> String:
    return Daily.level_key(daily_date) if daily_session else str(int(state["level"]))

func _load_level() -> void:
    level = Factory.make(_board_index())
    selected = -1
    history.clear()
    HintLog.reset_pending()
    for child in grid.get_children():
        grid.remove_child(child)
        child.queue_free()
    cells.clear()
    clue_labels.clear()
    grid.add_child(_clue(""))
    for col in range(4):
        grid.add_child(_edge_clue("top", col))
    grid.add_child(_clue(""))
    for row in range(4):
        grid.add_child(_edge_clue("left", row))
        for col in range(4):
            _add_cell(row * 4 + col)
        grid.add_child(_edge_clue("right", row))
    grid.add_child(_clue(""))
    for col in range(4):
        grid.add_child(_edge_clue("bottom", col))
    grid.add_child(_clue(""))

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

## The one move path for typed heights and Hint reveals (undoable, saved, celebrated).
func _set_entry(index: int, digit: int) -> void:
    if index < 0 or int(_entries()[index]) == digit:
        return
    var was_conflict: bool = _is_conflict()
    var was_solved: bool = Rules.complete(level, _entries())
    var lines_before: Dictionary = _resolved_lines()
    history.append(_entries().duplicate())
    if history.size() > 50:
        history.pop_front()
    if not _place(index, digit):
        history.pop_back()
        return
    var solved_now: bool = Rules.complete(level, _entries()) and not was_solved
    if solved_now:
        solve_extra = _record_solve()
    _save()
    _refresh()
    if solved_now:
        motion.celebrate(self, board_box.get_global_rect().get_center(), [ACCENT, SUCCESS, SURFACE])
        motion.sweep(cells)
        return
    if _is_conflict() and not was_conflict:
        motion.shake(cells[index])
    var fresh_lines: Array = _new_lines(lines_before, _resolved_lines())
    if fresh_lines.is_empty():
        motion.pop(cells[index])
    for ids in fresh_lines:
        var line_cells: Array = []
        for id in ids:
            line_cells.append(cells[id])
        motion.sweep(line_cells)

func _line_ids(n: int, vertical: bool) -> Array:
    var ids: Array = []
    for i in range(4):
        ids.append(i * 4 + n if vertical else n * 4 + i)
    return ids

## Writes one height on the board on screen. Journey moves save unlocks through
## Progress; daily moves only change today's entries (the journey is untouched).
func _place(index: int, digit: int) -> bool:
    if daily_session:
        if index < 0 or index >= 16 or digit < 0 or digit > 4 or int(Rules.blank(level)[index]) != 0:
            return false
        var next_entries: Array = daily_entries.duplicate()
        next_entries[index] = digit
        daily_entries = next_entries
        return true
    return Progress.update(state, index, digit)

## Records a solve for the board on screen and returns the badge line ("" for today's board).
func _record_solve() -> String:
    if daily_session:
        Daily.record_solve(daily_date)
        return ""
    var line: String = Milestones.record(str(int(state["level"])), Factory.COUNT)
    var board: int = int(state["level"]) + 1
    if Chapters.is_last_in_chapter(board, Factory.COUNT):
        var done: String = tr("Chapter complete: %s.") % Chapters.name_of(board)
        line = done if line == "" else line + " " + done
    return line

## Rows and columns that are full, distinct and match any clue on their two ends.
## Keyed "r<n>" / "c<n>" so a newly resolved line can be told apart from an old one.
func _resolved_lines() -> Dictionary:
    var found: Dictionary = {}
    for n in range(4):
        for vertical in [false, true]:
            var ids: Array = _line_ids(n, vertical)
            var values: Array = []
            var distinct: Dictionary = {}
            for id in ids:
                var v: int = int(_entries()[id])
                values.append(v)
                distinct[v] = true
            if distinct.has(0) or distinct.size() != 4:
                continue
            var backward: Array = values.duplicate()
            backward.reverse()
            var near: int = int(level["side"][0 if vertical else 2][n])
            var far: int = int(level["side"][1 if vertical else 3][n])
            if near > 0 and Rules.visible_heights(values) != near:
                continue
            if far > 0 and Rules.visible_heights(backward) != far:
                continue
            found["%s%d" % ["c" if vertical else "r", n]] = ids
    return found

func _new_lines(before: Dictionary, after: Dictionary) -> Array:
    var fresh: Array = []
    for key in after:
        if not before.has(key):
            fresh.append(after[key])
    return fresh

## A conflict is a repeated height in a line or a finished line that misses its clue.
## Read from the rules as a language-free code, so translated text never decides it (QA Z4).
func _is_conflict() -> bool:
    return Rules.conflict(level, _entries()) != ""

## Hint: the first press names the clue or line that narrows the next square (or a
## wrong height); the second press on the same board fills in that one square
## through _set_entry, so Undo works.
func _hint() -> void:
    var hint: Dictionary = Hints.next_hint(level, _entries(), Factory.reference_solution(_board_index()))
    var action: String = HintLog.step(_hint_key(), str(_entries()), hint)
    if action == "reveal":
        var cell_index: int = int(hint["cells"][0])
        selected = cell_index
        _set_entry(cell_index, int(hint["value"]))
        if not Rules.complete(level, _entries()):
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
        Feedback.play("tap", self)
    elif action == "nudge":
        for i in hint["area"]:
            motion.pulse(cells[int(i)], 0.08)
        Feedback.play("tap", self)
    feedback.text = str(hint["text"])
    feedback.add_theme_color_override("font_color", INK)
    feedback.add_theme_color_override("font_focus_color", INK)
    feedback.add_theme_color_override("font_hover_pressed_color", INK)

func _undo() -> void:
    if history.is_empty():
        return
    _set_entries(history.pop_back())
    HintLog.reset_pending()
    _save()
    _refresh()

func _restart() -> void:
    history.clear()
    _set_entries(Rules.blank(level))
    HintLog.reset_pending()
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
## date and board index, and only after the game's own validation; otherwise the board starts blank.
func _restored_daily_entries(date: String, index: int) -> Array:
    var saved: Dictionary = DailyBoard.state_for(date)
    if not saved.is_empty() and int(saved.get("level", -1)) == index:
        var valid: Dictionary = Progress.validated(saved)
        if int(valid["level"]) == index:
            return valid["entries"]
    return Rules.blank(Factory.make(index))

## The daily copy in the journey's save shape; the journey's own unlocked count is kept.
func _save_daily(open: bool) -> void:
    if daily_date == "":
        return
    var copy: Dictionary = {"version": Progress.VERSION, "level": daily_index,
        "unlocked": int(state["unlocked"]), "entries": daily_entries.duplicate()}
    if not DailyBoard.save(daily_date, open, copy):
        push_warning("Skyline Steps could not save today's board locally.")

func _next() -> void:
    if daily_session or not Progress.can_advance(state):
        return
    Progress.set_level(state, int(state["level"]) + 1)
    _save()
    _load_level()
    motion.slide_swap(board_box, 1)

func _previous() -> void:
    if daily_session or int(state["level"]) <= 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(board_box, -1)

func _cage_at(id: int) -> Dictionary:
    for cage in level.get("cages", []):
        if cage["cells"].has(id):
            return cage
    return {}

func _refresh() -> void:
    if daily_session:
        heading.text = tr("TODAY'S BOARD  •  %s") % str(level["name"])
    else:
        heading.text = tr("PUZZLE %d OF %d  •  %s") % [
            int(state["level"]) + 1, Factory.COUNT, str(level["name"])]
    # One muted meta line: chapter (journey only) and the badge goal, joined by a bullet.
    var meta: Array[String] = []
    if not daily_session:
        meta.append(Chapters.line(int(state["level"]) + 1, Factory.COUNT))
    var journey: String = _journey_text()
    if journey != "":
        meta.append(journey)
    chapter_label.text = "  •  ".join(meta)
    chapter_label.visible = not meta.is_empty()
    # The "how to read the clues" footnote is for the first journey board only.
    help_label.visible = not daily_session and int(state["level"]) == 0
    var entries: Array = _entries()
    var filled: int = 0
    var blanks: Array = Rules.blank(level)
    for id in range(16):
        var cell: Button = cells[id]
        var digit: int = int(entries[id])
        var fixed: bool = int(blanks[id]) != 0
        if digit > 0:
            filled += 1
        var peer: bool = selected >= 0 and (int(id / 4) == int(selected / 4) or id % 4 == selected % 4)
        # A filled cell takes its height's tint (light to dark, the digit's ink flips on the darkest).
        var background: Color = SURFACE
        var digit_ink: Color = INK
        if digit > 0:
            background = _height_tint(digit)
            digit_ink = PAPER if digit == 4 else INK
        elif fixed:
            background = SURFACE_ALT
        elif peer:
            background = PEER
        cell.disabled = fixed
        cell.add_theme_color_override("font_color", digit_ink)
        cell.add_theme_color_override("font_focus_color", digit_ink)
        cell.add_theme_color_override("font_hover_pressed_color", digit_ink)
        cell.add_theme_color_override("font_disabled_color", digit_ink)
        cell.text = str(digit) if digit > 0 else ""
        cell.set_meta(&"blank", digit == 0)
        cell.queue_redraw()
        cell.accessibility_name = tr("Row %d, column %d, %s%s%s%s") % [
            int(id / 4) + 1, id % 4 + 1,
            str(digit) if digit > 0 else tr("empty"),
            tr(", given") if fixed else "",
            tr(", selected") if id == selected else "",
            tr(", same row or column as selected") if peer and id != selected else ""]
        # Shape as well as colour: a given square has a heavier ink outline,
        # the selected square a thicker one, so no state rests on fill alone.
        # The row and column of the selected square get a 2 px outline; the square itself 3 px.
        var outline: Color = INK if (id == selected or fixed) else BORDER
        var outline_width: int = 3 if id == selected else (2 if (fixed or peer) else 1)
        _style_button(cell, background, digit_ink, false, outline, outline_width)
    _refresh_clues(entries)
    progress_label.text = tr("%d of 16 squares filled") % filled
    var message: String = Rules.status(level, entries)
    var solved: bool = Rules.complete(level, entries)
    if not solved:
        solve_extra = ""
    if solved and HintLog.used(_hint_key()) > 0:
        message += " " + HintLog.solved_note(_hint_key())
    if solved and solve_extra != "":
        message += " " + solve_extra
    feedback.text = message
    var color: Color = INK
    if solved:
        color = SUCCESS
    elif _is_conflict():
        color = ERROR
    feedback.add_theme_color_override("font_color", color)
    feedback.add_theme_color_override("font_focus_color", color)
    feedback.add_theme_color_override("font_hover_pressed_color", color)
    hint_button.disabled = solved
    undo_button.disabled = history.is_empty()
    daily_button.text = "Back to my boards" if daily_session else "Today's board"
    daily_button.accessibility_name = daily_button.text
    city_button.disabled = daily_session
    daily_label.text = Daily.status_text(Daily.today())
    prev_button.disabled = daily_session or int(state["level"]) == 0
    next_button.disabled = daily_session or not Progress.can_advance(state)
    # Next stays quiet until the board is solved; then it is the one next action, so it takes the accent.
    if solved and not next_button.disabled:
        _style_button(next_button, ACCENT, INK)
    else:
        _style_nav(next_button)

## "Badges: ...  •  N more boards to the ... badge." for the level heading, or "".
func _journey_text() -> String:
    var parts: Array[String] = []
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if line != "":
            parts.append(line)
    return "  •  ".join(parts)

func _save() -> void:
    if not Progress.save(state):
        push_warning("Skyline Steps could not save locally.")
    if daily_session:
        _save_daily(true)

func _share() -> void:
    var message: String = tr("Skyline Steps: can you solve puzzle %d?") % (int(state["level"]) + 1)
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
