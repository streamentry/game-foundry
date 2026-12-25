extends Control
## Shikaku Garden: one tap for each opposite corner of the intended rectangle.

const SafeArea = preload("res://scripts/safe_area.gd")
const TouchScroll = preload("res://scripts/touch_scroll.gd")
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
const BigGardens = preload("res://scripts/big_gardens.gd")
const BigHelp = preload("res://scripts/big_help.gd")
const GardenTouch = preload("res://scripts/garden_touch.gd")
const Solver = preload("res://scripts/big_solver.gd")
const I18n = preload("res://scripts/i18n.gd")
const LanguageList = preload("res://scripts/language_list.gd")
const SafeFile = preload("res://scripts/safe_file.gd")
const Display = preload("res://scripts/display.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const QaShots = preload("res://scripts/qa_shots.gd")

const SETTINGS_PATH: String = "user://settings.json"
const HISTORY_LIMIT: int = 64
const FONT_PATH: String = "res://theme/system_sans.tres"
## Raise with every store release (it follows the build number; the last one prepared was 10): the store's review request is made
## at most once for each.
const RELEASE: int = 11
## A finished garden has to rest this long, untouched, before the review request.
const REVIEW_REST_SECONDS: float = 4.0
const OUTER_STROKE: int = 3
const FRAME_STROKE: int = 4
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
## Garden ground and hedges. Every finished rectangle is one merged hedge block with a
## clipped-hedge outline; unclaimed squares are lawn.
const HEDGE = Color("#2F5E45")
const HEDGE_EDGE = Color("#1E3F2E")
## Unclaimed lawn is darker than the page, with a faint mown-stripe texture (see _lawn_style()).
const LAWN = Color("#C7D7B0")
const LAWN_MOWN = Color("#D4E1C2")
## Clue squares are raised stone tiles: a pale top with a darker bottom rim.
const STONE = Color("#F4F1E6")
const STONE_RIM = Color("#8F8A74")
const BED_RADIUS: int = 14
## Bed fills for the garden map thumbnails (solved tiles). The board itself uses HEDGE.
const COLORS: Array = [
    Color("#D1E6CA"), Color("#F0D4AC"), Color("#D2E3ED"), Color("#ECD4D8"),
    Color("#DCCBEA"), Color("#F0E6B5"), Color("#C6E7DF"), Color("#E2DBCF")
]

var state: Dictionary = {}
var puzzle: Dictionary = {}
var starting_cell: int = -1
var cell_buttons: Array = []
var grid: GridContainer
## Takes the finger over the squares and draws the beds, the hint marks and the flowers.
var touch: GardenTouch
var board_box: CenterContainer
var heading: Label
var help_button: Button
## The "?" sheet: rules, a key to the marks, and the reason behind the last hint.
var help: BigHelp
## Side of one board square, fitted to the screen width when a board loads or the screen changes size.
var cell_side: int = 0
var status: Label
var progress_label: Label
var next_button: Button
var prev_button: Button
var undo_button: Button
var hint_button: Button
var restart_button: Button
var reduce_toggle: CheckButton
var goal_label: Label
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
## The endless larger boards, a screen of their own above the journey.
var big_gardens: BigGardens
var big_button: Button
var journey_view: ScrollContainer
var motion := Motion.new()
## Mown-stripe texture for unclaimed lawn squares, built once from code (no image file).
var _lawn_texture: Texture2D
## The saved journey while today's board is open (empty otherwise). The journey is never
## written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
## Snapshots before each change on the open board, so Undo returns the exact state.
var history: Array = []
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note: String = ""
## The player's language, or "" to follow the device.
var language: String = ""
var language_button: Button
var language_list: LanguageList
## When the store may be asked to show its own review prompt. Tests replace it.
var review := ReviewBridge.new()
var _review_rest := Timer.new()


func _ready() -> void:
    motion.watch_buttons(self)
    review.load_state()
    _review_rest.one_shot = true
    _review_rest.wait_time = REVIEW_REST_SECONDS
    _review_rest.timeout.connect(_ask_for_review)
    add_child(_review_rest)
    get_viewport().size_changed.connect(_fit_cells)
    # Android's Back closes the page on top first (see _notification).
    get_tree().quit_on_go_back = false
    state = Progress.load_saved()
    motion.reduced_motion = _load_reduced_motion()
    var chosen: Variant = _settings().get("language", "")
    language = chosen if chosen is String and I18n.is_known(chosen) else ""
    # A locale set by hand (a test, or --language) stays unless the player has chosen one.
    if language != "" or TranslationServer.get_locale() == TranslationServer.standardize_locale(OS.get_locale()):
        I18n.apply(language)
    _use_readable_language()
    var linked: int = _linked_level()
    if linked >= 0:
        Progress.change_level(state, linked)
    _start()


## Builds the screen in the current language and puts the player back where they were.
func _start() -> void:
    _build_view()
    _load_puzzle()
    # A player who closed the app mid-daily comes back to today's board (G7).
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()
    if big_gardens.was_open():
        _open_big()


## Letters the device's font lacks come from fallbacks; a script that cannot be drawn at all
## shows English instead of empty boxes.
func _use_readable_language(with_names: bool = false) -> void:
    if not I18n.attach_fallbacks([load(FONT_PATH)], with_names):
        TranslationServer.set_locale("en")
        I18n.attach_fallbacks([load(FONT_PATH)], with_names)


## Rebuilds every text at once. The open board, its Undo steps and a waiting corner stay.
func set_language(code: String) -> void:
    language = code if I18n.is_known(code) else ""
    _save_settings()
    I18n.apply(language)
    _use_readable_language()
    var steps: Array = history.duplicate()
    var corner: int = starting_cell
    var board: String = _level_key()
    var big_steps: Dictionary = big_gardens.open_steps()
    var reason: String = help.why if is_instance_valid(help) else ""
    if _in_daily():
        _save_daily(true)
        state = journey_state
        journey_state = {}
    for child in get_children():
        if child != _review_rest:
            remove_child(child)
            child.queue_free()
    _start()
    big_gardens.kept_steps = big_steps
    # Past midnight today's board is another one, and its steps would not fit.
    if _level_key() == board:
        history = steps
        starting_cell = corner
        _refresh()
        help.why = reason
    language_button.grab_focus()
    await get_tree().process_frame
    if is_instance_valid(language_button) and language_button.is_inside_tree():
        journey_view.ensure_control_visible(language_button)


func _open_languages() -> void:
    _use_readable_language(true)
    language_list.open(language)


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
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    if center:
        item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    return item


## Button weights (DESIGN.md section 5): nothing is filled while playing. Undo is the one
## tonal tool, Hint and Restart are outline, and after a solve Next garden is the one filled
## action. Previous, Next, Today and Copy are quiet text.
const KIND_PRIMARY := "primary"
const KIND_TONAL := "tonal"
const KIND_OUTLINE := "outline"
const KIND_QUIET := "quiet"


func _button(message: String, callback: Callable, kind: String = KIND_OUTLINE) -> Button:
    var button := Button.new()
    button.text = message
    button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    button.accessibility_name = tr(message)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.custom_minimum_size = Vector2(0, 54)
    button.add_theme_font_size_override("font_size", 16)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = GREEN
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    button.add_theme_stylebox_override("focus", focus)
    button.pressed.connect(callback)
    button.theme_changed.connect(_fit_words_soon.bind(button))
    button.tree_entered.connect(_fit_words_soon.bind(button))
    _restyle(button, kind)
    return button


## Many style changes arrive together; the width is measured once, after them.
func _fit_words_soon(button: Button) -> void:
    if button.has_meta(&"fit_due"):
        return
    button.set_meta(&"fit_due", true)
    (func() -> void:
        if is_instance_valid(button) and button.is_inside_tree():
            button.remove_meta(&"fit_due")
            _fit_words(button)).call_deferred()


## A button is never narrower than its longest word, so no word breaks in the middle. Its row
## wraps instead.
func _fit_words(button: Button) -> void:
    if not button.has_meta(&"least_width"):
        button.set_meta(&"least_width", button.custom_minimum_size.x)
    var box: StyleBox = button.get_theme_stylebox("normal")
    var need: float = _longest_word(button.atr(button.text), button.get_theme_font("font"),
        button.get_theme_font_size("font_size")) + box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
    button.custom_minimum_size.x = maxf(button.get_meta(&"least_width"), ceilf(need))


## Width of the longest word. Japanese, Chinese and Thai may break inside a line of letters.
func _longest_word(text: String, font: Font, font_size: int) -> float:
    if TranslationServer.get_locale().left(2) in ["ja", "zh", "th"]:
        return 0.0
    var widest: float = 0.0
    for word in text.replace("\n", " ").split(" ", false):
        widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
    return widest


## Applies one button weight. Safe to call again, because the tools and Next change weight after a solve.
func _restyle(button: Button, kind: String) -> void:
    var text_color: Color = INK
    if kind == KIND_PRIMARY:
        text_color = WHITE
        button.add_theme_stylebox_override("normal", _box(GREEN, GREEN, 0, 2))
        button.add_theme_stylebox_override("hover", _box(ACCENT_HOVER, ACCENT_HOVER, 0, 2))
        button.add_theme_stylebox_override("pressed", _box(ACCENT_HOVER, ACCENT_HOVER, 0, 0))
        button.add_theme_stylebox_override("disabled", _box(Color(PALE.r, PALE.g, PALE.b, 0.55), PALE, 0, 0))
    elif kind == KIND_TONAL:
        # The one soft-filled tool; its 1 px ink edge keeps it readable in grayscale.
        button.add_theme_stylebox_override("normal", _box(PALE, INK, 1, 0))
        button.add_theme_stylebox_override("hover", _box(SURFACE_ALT_HOVER, INK, 1, 0))
        button.add_theme_stylebox_override("pressed", _box(SURFACE_ALT_PRESSED, INK, 1, 0))
        button.add_theme_stylebox_override("disabled", _box(Color(PALE.r, PALE.g, PALE.b, 0.55), MUTED, 1, 0))
    elif kind == KIND_OUTLINE:
        button.add_theme_stylebox_override("normal", _box(PAPER, INK, 2, 0))
        button.add_theme_stylebox_override("hover", _box(PALE, INK, 2, 0))
        button.add_theme_stylebox_override("pressed", _box(SURFACE_ALT_PRESSED, INK, 2, 0))
        button.add_theme_stylebox_override("disabled", _box(Color(PAPER.r, PAPER.g, PAPER.b, 0.55), MUTED, 2, 0))
    else:
        text_color = MUTED
        button.add_theme_stylebox_override("normal", _box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0))
        button.add_theme_stylebox_override("hover", _box(PALE, Color.TRANSPARENT, 0, 0))
        button.add_theme_stylebox_override("pressed", _box(SURFACE_ALT_PRESSED, Color.TRANSPARENT, 0, 0))
        button.add_theme_stylebox_override("disabled", _box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0))
    for color_name in ["font_color", "font_focus_color", "font_hover_pressed_color", "font_hover_color", "font_pressed_color"]:
        button.add_theme_color_override(color_name, text_color)
    button.add_theme_color_override("font_disabled_color", MUTED)


func _box(bg: Color, border: Color, border_px: int, shadow: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = bg
    box.border_color = border
    box.set_border_width_all(border_px)
    box.set_corner_radius_all(12)
    box.content_margin_left = 7
    box.content_margin_right = 7
    box.shadow_size = shadow
    box.shadow_color = Color(0, 0, 0, 0.12)
    box.shadow_offset = Vector2(0, 1 if shadow > 0 else 0)
    return box


## Buttons side by side; they wrap to a second line when their words need the room.
func _row() -> HFlowContainer:
    var value := HFlowContainer.new()
    value.add_theme_constant_override("h_separation", 8)
    value.add_theme_constant_override("v_separation", 8)
    return value


func _build_view() -> void:
    var bg := ColorRect.new()
    bg.color = PAPER
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(bg)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var scroll := ScrollContainer.new()
    journey_view = scroll
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # scrolls by touch; no permanent bar
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    TouchScroll.attach(scroll)
    (func() -> void:
        Feedback.attach_toggles(self)
        _name_switches()
        # The numbers on the beds are drawn, so the text switches have to ask for a new picture.
        for item in find_children("*", "CheckButton", true, false):
            item.toggled.connect(func(_on: bool) -> void: touch.queue_redraw(), CONNECT_DEFERRED)).call_deferred()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for setting in [["margin_left", 18], ["margin_right", 18],
            ["margin_top", 12], ["margin_bottom", 12]]:
        margin.add_theme_constant_override(setting[0], setting[1])
    scroll.add_child(margin)

    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)

    # The heading is the only line above the board; "?" opens the rules at any time.
    var top := HBoxContainer.new()
    top.add_theme_constant_override("separation", 8)
    heading = _label("", 18, INK)
    heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    top.add_child(heading)
    help_button = _button("?", _open_help, KIND_OUTLINE)
    help_button.accessibility_name = tr("Help")
    help_button.size_flags_horizontal = Control.SIZE_SHRINK_END
    help_button.custom_minimum_size.x = 54
    help_button.add_theme_font_size_override("font_size", 24)
    top.add_child(help_button)
    column.add_child(top)

    board_box = CenterContainer.new()
    # Rows and columns run the same way in every language, as the hints name them.
    board_box.layout_direction = Control.LAYOUT_DIRECTION_LTR
    board_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(board_box)

    # Garden border: a heavy hedge-dark frame around the whole board.
    var frame := PanelContainer.new()
    var frame_box := StyleBoxFlat.new()
    frame_box.bg_color = HEDGE_EDGE
    frame_box.border_color = HEDGE_EDGE
    frame_box.set_border_width_all(FRAME_STROKE)
    frame_box.set_corner_radius_all(BED_RADIUS)
    frame.add_theme_stylebox_override("panel", frame_box)
    frame.add_theme_constant_override("margin_left", FRAME_STROKE)
    frame.add_theme_constant_override("margin_right", FRAME_STROKE)
    frame.add_theme_constant_override("margin_top", FRAME_STROKE)
    frame.add_theme_constant_override("margin_bottom", FRAME_STROKE)
    board_box.add_child(frame)

    grid = GridContainer.new()
    # No gap: a finished rectangle is drawn as one hedge block, so its squares touch.
    grid.add_theme_constant_override("h_separation", 0)
    grid.add_theme_constant_override("v_separation", 0)
    frame.add_child(grid)
    touch = GardenTouch.new()
    touch.tapped.connect(func(at: Vector2i) -> void: _tap_cell(at.y, at.x))
    touch.laid.connect(_drag_laid)
    frame.add_child(touch)

    progress_label = _label("", 16, INK, true)
    column.add_child(progress_label)
    status = _label("", 16, MUTED, true)
    # Three lines are kept free, so a message never moves the tools below.
    status.custom_minimum_size.y = 69
    column.add_child(status)

    var actions := _row()
    undo_button = _button("Undo", _undo, KIND_TONAL)
    hint_button = _button("Hint", _hint, KIND_OUTLINE)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to place one rectangle.")
    restart_button = _button("Restart", _restart, KIND_OUTLINE)
    actions.add_child(undo_button)
    actions.add_child(hint_button)
    actions.add_child(restart_button)
    column.add_child(actions)
    big_button = _button("Big gardens", _open_big, KIND_OUTLINE)
    big_button.accessibility_description = tr("Endless larger gardens. Does not change your progress.")
    column.add_child(big_button)

    # Quiet text navigation: wraps onto a second line rather than squeezing the labels.
    var navigate := HFlowContainer.new()
    navigate.add_theme_constant_override("h_separation", 8)
    navigate.add_theme_constant_override("v_separation", 4)
    prev_button = _button("Previous", _previous, KIND_QUIET)
    next_button = _button("Next garden", _next, KIND_QUIET)
    daily_button = _button("Today's board", _toggle_daily, KIND_QUIET)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    map_button = _button("Garden map", _open_map, KIND_QUIET)
    map_button.accessibility_description = tr("Choose any unlocked garden in this chapter.")
    navigate.add_child(prev_button)
    navigate.add_child(next_button)
    navigate.add_child(map_button)
    navigate.add_child(daily_button)
    column.add_child(navigate)
    daily_label = _label("", 16, MUTED)
    column.add_child(daily_label)
    column.add_child(_button("Copy this challenge", _share, KIND_QUIET))

    language_button = _button("Language", _open_languages, KIND_OUTLINE)
    column.add_child(language_button)

    reduce_toggle = CheckButton.new()
    reduce_toggle.text = "Reduce motion"
    reduce_toggle.accessibility_name = tr("Reduce motion")
    reduce_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_toggle.add_theme_font_size_override("font_size", 16)
    reduce_toggle.add_theme_color_override("font_color", INK)
    reduce_toggle.add_theme_color_override("font_focus_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_toggle.set_pressed_no_signal(motion.reduced_motion)
    reduce_toggle.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_toggle)

    _build_map()
    language_list = LanguageList.attach(self)
    big_gardens = BigGardens.attach(self)
    big_gardens.closed.connect(_close_big)
    help = BigHelp.new()
    add_child(help)
    help.build(self, false)
    help.closed.connect(_close_help)


## The shared switches name themselves in English for screen readers.
func _name_switches() -> void:
    for item in find_children("*", "CheckButton", true, false):
        item.accessibility_name = tr(item.accessibility_name)
        item.accessibility_description = tr(item.accessibility_description)


func _open_big() -> void:
    big_gardens.open()


func _close_big() -> void:
    big_button.grab_focus()
    if big_gardens.is_solved():
        _ask_for_review()


## The journey is hidden under the sheet, so neither keys nor a screen reader can reach it.
func _open_help() -> void:
    Feedback.play("tap", self)
    journey_view.visible = false
    help.open()


func _close_help() -> void:
    journey_view.visible = true
    help_button.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
    if help.visible and event.is_action_pressed(&"ui_cancel"):
        help.close()
        get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST and not go_back():
        get_tree().quit()


## Closes the page on top. False when only the journey is showing.
func go_back() -> bool:
    if help.visible:
        help.close()
    elif language_list.visible:
        language_list.close()
    elif big_gardens.visible:
        if big_gardens.help.visible:
            big_gardens.help.close()
        else:
            big_gardens.close()
    elif map_overlay.visible:
        _close_map()
    else:
        return false
    return true


## The last hint's reason for the "?" sheet: the hint's own sentence, without the line about the next tap.
func _why(hint_text: String) -> String:
    return hint_text.trim_suffix(" " + tr("Tap Hint again to see it."))


## Every finished garden counts, on any board. Only the counts and days stay on the device.
func round_finished() -> void:
    review.record_completion(review.completions() + 1)
    _review_rest.start()


## A tap or key means the player is busy; the request then waits for the next quiet moment.
func _input(event: InputEvent) -> void:
    if event.is_pressed():
        _review_rest.stop()


## The store's own review prompt, at most once per release and only at a pause after a finished
## garden, never over a board in play (rules in foundry/review_gate.gd).
func _ask_for_review() -> void:
    _review_rest.stop()
    if map_overlay.visible or language_list.visible or help.visible:
        return
    if big_gardens.visible:
        if big_gardens.help.visible or not big_gardens.is_solved():
            return
    elif not Rules.complete(puzzle, state["rectangles"]):
        # Back from a finished big garden: a pause only while the journey garden is untouched.
        if not big_gardens.is_solved() or not state["rectangles"].is_empty() or starting_cell >= 0:
            return
    review.maybe_request_review(RELEASE, true)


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
    TouchScroll.attach(scroll)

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
    map_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    map_grid.add_theme_constant_override("h_separation", 8)
    map_grid.add_theme_constant_override("v_separation", 8)
    column.add_child(map_grid)

    # The badges and the next goal; the chapter is named above the tiles.
    goal_label = _label("", 16, MUTED)
    column.add_child(goal_label)
    column.add_child(_button("Close", _close_map))


func _open_map() -> void:
    if _in_daily():
        return
    map_chapter = Chapters.index_of(int(state["level"]) + 1)
    _refresh_map()
    if Rules.complete(puzzle, state["rectangles"]):
        _ask_for_review()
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
    map_grid.columns = _map_columns()
    var level: int = int(state["level"])
    var unlocked: int = int(state["unlocked"])
    var complete: bool = Rules.complete(puzzle, state["rectangles"])
    var finished: Dictionary = GardenMap.load_finished(Milestones.PATH, Factory.COUNT)
    for tile in GardenMap.chapter_tiles(map_chapter, Factory.COUNT, unlocked, level, complete, finished):
        var index: int = int(tile["index"])
        var current: bool = tile["state"] == "current"
        var button := _button("%d\n%s" % [int(tile["number"]), str(tile["word"])],
            _choose_garden.bind(index), KIND_PRIMARY if current else KIND_OUTLINE)
        button.custom_minimum_size = GardenThumb.TILE_SIZE
        button.accessibility_name = tr("Garden %d, %s") % [int(tile["number"]), str(tile["word"])]
        button.disabled = not GardenMap.can_enter(index, unlocked)
        button.set_meta("current", current)
        if tile["state"] == "solved":
            GardenThumb.attach(button, index, int(tile["number"]), str(tile["word"]), COLORS)
        map_grid.add_child(button)


## Four gardens in a row, or fewer where the words on the tiles are long.
func _map_columns() -> int:
    var font_size: int = ceili(16 * (Display.LARGE_SCALE if Display.large_text else 1.0))
    var tile: float = GardenThumb.TILE_SIZE.x
    for word in ["Solved", "Here", "Open", "Locked"]:
        tile = maxf(tile, _longest_word(tr(word), get_theme_font("font", "Button"), font_size) + 18.0)
    return clampi(int((get_viewport_rect().size.x - 36.0 + 8.0) / (tile + 8.0)), 2, 4)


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
    help.why = ""
    for child in grid.get_children():
        grid.remove_child(child)
        child.queue_free()
    cell_buttons.clear()
    var n: int = puzzle["size"]
    grid.columns = n
    cell_side = _fitted_side(n)
    for r in range(n):
        for c in range(n):
            var cell := Button.new()
            cell.custom_minimum_size = Vector2(cell_side, cell_side)
            cell.focus_mode = Control.FOCUS_ALL
            cell.add_theme_font_size_override("font_size", 21 if n <= 5 else 19)
            cell.pressed.connect(_tap_cell.bind(r, c))
            touch.watch_focus(cell, Vector2i(c, r))
            grid.add_child(cell)
            cell_buttons.append(cell)
    touch.show_level(puzzle, state["rectangles"].duplicate(), cell_side)
    touch.rest(1.0 if Rules.complete(puzzle, state["rectangles"]) else 0.0)
    _refresh()
    motion.stagger_in(cell_buttons)


## The design's square size for a board n squares wide, reduced so the whole board, its frame and the
## page margins fit the screen width inside the safe area.
func _fitted_side(n: int) -> int:
    var base: int = 70 if n == 4 else (61 if n == 5 else (52 if n == 6 else 48))
    var edges: Dictionary = SafeArea.insets(get_viewport())
    var wide: float = get_viewport_rect().size.x - 36.0 - 2.0 * FRAME_STROKE - float(edges["left"]) - float(edges["right"])
    return mini(base, int(floor(wide / float(n))))


## Refits the squares when the screen changes size, without rebuilding the board.
func _fit_cells() -> void:
    if puzzle.is_empty() or cell_buttons.is_empty():
        return
    cell_side = _fitted_side(int(puzzle["size"]))
    for cell in cell_buttons:
        (cell as Button).custom_minimum_size = Vector2(cell_side, cell_side)
    touch.show_level(puzzle, state["rectangles"].duplicate(), cell_side)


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
    if starting_cell < 0 and _region_index(r, c) >= 0:
        _lift(_region_index(r, c))
        return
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
    _lay(rect, cell)


func _drag_laid(rect: Array) -> void:
    if not Rules.complete(puzzle, state["rectangles"]):
        _lay(rect, board_box)


## Lays a rectangle the player drew. It takes the place of any it overlaps, as one Undo step,
## and ends a waiting corner. A rejected one leaves everything as it was.
func _lay(rect: Array, shaken: Control) -> void:
    if state["rectangles"].has(rect):
        _refresh()
        return
    var outcome: Dictionary = _place(rect, true)
    if outcome["ok"]:
        help.why = ""
        _show_placed(rect, str(outcome["message"]))
        return
    var message: String = str(outcome["message"])
    # A candidate that covers no number yet is still being built: a neutral hint, no shake,
    # and a sentence about this rectangle. Two numbers, a wrong area or a misfit is a real
    # break: error red.
    var still_building: bool = message == tr("That rectangle has no number in it. Each one needs exactly one.") \
        and Rules.clue_total(puzzle, rect) == 0
    if still_building:
        message = tr("That area has no number yet. Stretch it to cover one.")
    _refresh(message)
    var tone: Color = INK if still_building else ERROR
    status.add_theme_color_override("font_color", tone)
    status.add_theme_color_override("font_focus_color", tone)
    status.add_theme_color_override("font_hover_pressed_color", tone)
    if not still_building:
        motion.shake(shaken)


## A tap on a bed takes it up again. Undo puts it back.
func _lift(region: int) -> void:
    _remember()
    var kept: Array = state["rectangles"].duplicate()
    kept.remove_at(region)
    state["rectangles"] = kept
    help.why = ""
    _save()
    Feedback.play("tap", self)
    _refresh(tr("Rectangle lifted."))


## The one placement path: a drag, a corner tap pair and a Hint reveal all go through here.
## A rejected rectangle changes nothing. An accepted one is remembered for Undo first. With
## `replace` it takes the place of those it overlaps.
func _place(rect: Array, replace: bool = false) -> Dictionary:
    var kept: Array = state["rectangles"]
    if replace:
        kept = kept.filter(func(other: Array) -> bool: return not Solver.overlaps(other, rect))
    var error: String = Rules.valid_rectangle(puzzle, kept, rect)
    if not error.is_empty():
        return {"ok": false, "message": error}
    var was_solved: bool = Rules.complete(puzzle, state["rectangles"])
    _remember()
    state["rectangles"] = kept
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
    round_finished()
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
        touch.flower(not motion.reduced_motion)
        motion.sweep(cell_buttons, GLOW)
        motion.celebrate(self, board_box.get_global_rect().get_center(), [GREEN, SUCCESS, PAPER])
    else:
        touch.settle(rect, not motion.reduced_motion)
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
        help.why = _why(str(hint["text"]))
        (cell_buttons[int(hint["cells"][0])] as Button).grab_focus()
        return
    status.add_theme_color_override("font_color", INK)
    status.add_theme_color_override("font_focus_color", INK)
    status.add_theme_color_override("font_hover_pressed_color", INK)
    status.text = str(hint["text"])
    if action == "none":
        return
    help.why = _why(str(hint["text"]))
    Feedback.play("tap", self)
    var points_at_number: bool = hint["kind"] == "reveal"
    touch.mark([] if points_at_number else hint["area"], int(hint["cells"][0]) if points_at_number else -1)
    for i in hint["area"]:
        motion.pulse(cell_buttons[int(i)], 0.08)
    (cell_buttons[int(hint["cells"][0])] as Button).grab_focus()


## Returns the board, pending corner and unlocked count to the snapshot taken before the last move.
func _undo() -> void:
    if history.is_empty():
        _refresh(tr("Nothing to undo."))
        return
    var before: Dictionary = history.pop_back()
    help.why = ""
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
    help.why = ""
    HintLog.reset_pending()
    if state["rectangles"].is_empty() and starting_cell < 0:
        return
    _remember()
    starting_cell = -1
    state["rectangles"] = []
    solve_note = ""
    _save()
    _refresh(tr("Starting again. Undo brings your beds back."))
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


## One muted line on the garden map: the badges earned and the next goal.
func _refresh_meta() -> void:
    var parts: PackedStringArray = []
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if line != "":
            parts.append(line)
    goal_label.text = "  •  ".join(parts)
    goal_label.visible = goal_label.text != ""


func _refresh_daily() -> void:
    var caption := "Back to my boards" if _in_daily() else "Today's board"
    daily_button.text = caption
    daily_button.accessibility_name = tr(caption)
    _fit_words_soon(daily_button)
    daily_label.text = Daily.status_text(Daily.today())


## A placed rectangle is one hedge block: inner edges have no stroke, so the squares
## merge; the outer edge is a thick hedge-dark outline, rounded only at the rectangle's
## own corners. The whole shape reads as one clipped hedge.
func _bed_style(style: StyleBoxFlat, rect: Array, r: int, c: int) -> void:
    var top: bool = r == rect[0]
    var bottom: bool = r == rect[0] + rect[2] - 1
    var left: bool = c == rect[1]
    var right: bool = c == rect[1] + rect[3] - 1
    style.bg_color = HEDGE
    style.border_color = HEDGE_EDGE
    style.border_width_top = OUTER_STROKE if top else 0
    style.border_width_bottom = OUTER_STROKE if bottom else 0
    style.border_width_left = OUTER_STROKE if left else 0
    style.border_width_right = OUTER_STROKE if right else 0
    style.corner_radius_top_left = BED_RADIUS if top and left else 0
    style.corner_radius_top_right = BED_RADIUS if top and right else 0
    style.corner_radius_bottom_left = BED_RADIUS if bottom and left else 0
    style.corner_radius_bottom_right = BED_RADIUS if bottom and right else 0


## Unclaimed lawn: darker than the page, with vertical mown stripes. The 1 px grid stroke is part of
## the texture, so the squares stay visible. The texture is built from code, not from an image file.
func _lawn_style() -> StyleBoxTexture:
    if _lawn_texture == null:
        _lawn_texture = _make_lawn_texture()
    var box := StyleBoxTexture.new()
    box.texture = _lawn_texture
    return box


func _make_lawn_texture() -> ImageTexture:
    var side: int = 32
    var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
    for y in range(side):
        for x in range(side):
            var edge: bool = x == 0 or y == 0
            var stripe: bool = int(x / 4) % 2 == 0
            var colour: Color = GRID_STROKE if edge else (LAWN_MOWN if stripe else LAWN)
            image.set_pixel(x, y, colour)
    return ImageTexture.create_from_image(image)


## A clue square as a raised stone tile: pale top, heavier dark bottom rim, rounded corners.
func _stone_style() -> StyleBoxFlat:
    var stone := StyleBoxFlat.new()
    stone.bg_color = STONE
    stone.border_color = STONE_RIM
    stone.set_border_width_all(1)
    stone.border_width_bottom = 4
    stone.set_corner_radius_all(7)
    return stone


func _refresh(message: String = "") -> void:
    var n: int = puzzle["size"]
    var about: PackedStringArray = []
    # The gardens' own names are English; other languages leave them out.
    if TranslationServer.get_locale().begins_with("en"):
        about.append(puzzle["name"])
    about.append("%d×%d" % [n, n])
    heading.text = "%s\n%s" % [tr("TODAY'S GARDEN") if _in_daily()
        else tr("GARDEN %d OF %d") % [int(state["level"]) + 1, Factory.COUNT], "  •  ".join(about)]
    _refresh_meta()
    _refresh_daily()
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
            cell.accessibility_description = tr("Select this cell as a rectangle corner.") if region < 0 \
                else tr("Tap a rectangle to lift it. Lay a new one over it to replace it.")
            var style: StyleBox
            var covered: bool = region >= 0 and not selected
            if selected:
                var pending := StyleBoxFlat.new()
                pending.set_corner_radius_all(7)
                pending.bg_color = GREEN
                pending.border_color = GREEN
                pending.set_border_width_all(3)
                style = pending
            elif covered:
                var bed := StyleBoxFlat.new()
                bed.set_corner_radius_all(7)
                _bed_style(bed, state["rectangles"][region], r, c)
                style = bed
            elif clue > 0:
                style = _stone_style()
            else:
                style = _lawn_style()
            for state_name in ["normal", "hover", "pressed"]:
                cell.add_theme_stylebox_override(state_name, style)
            var focus := StyleBoxFlat.new()
            focus.bg_color = Color.TRANSPARENT
            # The focus ring is gold on hedge (INK would vanish on it) and ink on lawn.
            focus.border_color = GLOW if covered else INK
            focus.set_border_width_all(3)
            focus.set_corner_radius_all(7)
            cell.add_theme_stylebox_override("focus", focus)
            var text_color: Color = WHITE if (selected or covered) else INK
            cell.add_theme_color_override("font_color", text_color)
            cell.add_theme_color_override("font_focus_color", text_color)
            cell.add_theme_color_override("font_hover_pressed_color", text_color)
            cell.add_theme_color_override("font_hover_color", text_color)
            cell.add_theme_color_override("font_pressed_color", text_color)
    undo_button.disabled = history.is_empty()
    restart_button.disabled = state["rectangles"].is_empty() and starting_cell < 0
    var solved: bool = Rules.complete(puzzle, state["rectangles"])
    touch.update_beds(state["rectangles"].duplicate())
    touch.locked = solved
    if not solved and touch.bloom > 0.0:
        touch.rest(0.0)
    hint_button.disabled = solved
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    prev_button.disabled = _in_daily() or int(state["level"]) == 0
    map_button.disabled = _in_daily()
    # One filled action at most: Next garden, and only once solved.
    _restyle(next_button, KIND_PRIMARY if solved and not next_button.disabled else KIND_QUIET)
    status.add_theme_color_override("font_color", MUTED)
    status.add_theme_color_override("font_focus_color", MUTED)
    status.add_theme_color_override("font_hover_pressed_color", MUTED)
    if solved:
        status.text = tr("Beautifully done. Every square is covered.")
        for line in [HintLog.solved_note(_level_key()), solve_note]:
            if not str(line).is_empty():
                status.text += " " + str(line)
        status.add_theme_color_override("font_color", SUCCESS)
        status.add_theme_color_override("font_focus_color", SUCCESS)
        status.add_theme_color_override("font_hover_pressed_color", SUCCESS)
    elif not message.is_empty():
        status.text = message
    elif int(state["level"]) == 0 and not _in_daily() and state["rectangles"].is_empty() and starting_cell < 0:
        # The first garden, before any move: one line on how to start, in ink.
        status.text = tr("Drag from corner to corner. The badge counts the squares.")
        for item in ["font_color", "font_focus_color", "font_hover_pressed_color"]:
            status.add_theme_color_override(item, INK)
    else:
        # Nothing to report: the progress count above is the only line.
        status.text = ""


func _save() -> void:
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning("Shikaku Garden could not save locally. The board stays playable.")
    if _in_daily():
        _save_daily(true)


func _settings() -> Dictionary:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return {}
    var json := JSON.new()
    if json.parse(FileAccess.get_file_as_string(SETTINGS_PATH)) != OK or typeof(json.data) != TYPE_DICTIONARY:
        return {}
    return json.data


func _load_reduced_motion() -> bool:
    var saved: Variant = _settings().get("reduced_motion", false)
    return saved is bool and saved


func _save_settings() -> void:
    if not SafeFile.write_text(SETTINGS_PATH, JSON.stringify({"reduced_motion": motion.reduced_motion, "language": language})):
        push_warning("Shikaku Garden could not save its settings. They apply for this session.")


func _set_reduced_motion(on: bool) -> void:
    motion.reduced_motion = on
    reduce_toggle.set_pressed_no_signal(on)
    _save_settings()


func _share() -> void:
    var message: String = tr("Shikaku Garden: can you split garden %d into boxes that match their numbers?") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    status.text = tr("Challenge text is ready. Your phone may ask before it copies.")


## Shows one state for a store picture or a screen check (tools/qa_shot.gd).
func qa_mode(mode: String) -> void:
    QaShots.show(self, mode)
