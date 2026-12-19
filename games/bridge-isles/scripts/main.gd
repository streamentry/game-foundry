extends Control
## Bridge Isles: touch two named islands to cycle their shared bridges.

const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const HarborBoard = preload("res://scripts/harbor_board.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/display.gd")
## Masthead title size: full size where it fits beside the chip, smaller on narrow phones.
const TITLE_PX: int = 27
const TITLE_MIN_PX: int = 18
const MASTHEAD_GAP: int = 8
const CHIP_PAD_X: int = 8
const CHIP_SHARE: float = 0.55
const FONT_PATH: String = "res://fonts/Literata-Variable.ttf"
const SETTINGS_PATH: String = "user://settings.json"
const BG = Color("#F3EFE2")
const SURFACE = Color("#FFFCF3")
const INK = Color("#173B42")
const INK_MUTED = Color("#4D6A6E")
const ACCENT = Color("#1E6E76")
const ACCENT_HOVER = Color("#17606A")
const ACCENT_PRESSED = Color("#114B53")
const SURFACE_ALT = Color("#DCEBE8")
const PALE_HOVER = Color("#CFE4E0")
const PALE_PRESSED = Color("#C5DFDD")
const DISABLED_BG = Color("#E4E8E3")
const DISABLED_INK = Color("#56686B")
const GOLD = Color("#F2C46D")
const SUCCESS = Color("#2F6B3E")
const ERROR = Color("#A3352A")
const FOCUS = Color("#B5770D")
const WHITE = Color("#FFFFFF")

var state: Dictionary = {}
var level: Dictionary = {}
var history: Array = []
var selected_node: int = -1
## The saved journey while today's board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
## Date key and index of today's board while it is open; -1 and "" otherwise.
var daily_key: String = ""
var daily_index: int = -1
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note: String = ""
var board
var heading: Label
var chapter_label: Label
var feedback: Label
var progress_label: Label
var journey_label: Label
var island_buttons: Array = []
var next_button: Button
var prev_button: Button
var daily_button: Button
var daily_label: Label
var undo_button: Button
var hint_button: Button
var reduced_check: CheckButton
var motion := Motion.new()
var f_title: Font
var scroll_box: ScrollContainer
var rules_box: VBoxContainer
var rules_button: Button
var title_label: Label
var masthead_chip: Control

func _ready() -> void:
    state = Progress.load_saved()
    var linked: int = _query_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    motion.owner = self
    motion.watch_buttons(self)
    motion.reduced_motion = _load_reduced_motion()
    _build_ui()
    _set_rules_open(Progress.solved_count(state) == 0)
    reduced_check.set_pressed_no_signal(motion.reduced_motion)
    _load_level()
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


func _label(message: String, px: int, color: Color = INK) -> Label:
    var item := Label.new()
    item.text = message
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.add_theme_font_size_override("font_size", px)
    item.add_theme_color_override("font_color", color)
    return item

func _box(color: Color, shadow: bool = false, border: Color = Color.TRANSPARENT, border_width: int = 0) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = color
    box.set_corner_radius_all(12)
    if border_width > 0:
        box.border_color = border
        box.set_border_width_all(border_width)
    if shadow:
        box.shadow_color = Color(0.0, 0.0, 0.0, 0.15)
        box.shadow_size = 3
        box.shadow_offset = Vector2(0, 2)
    return box

## Control hierarchy: the board is the primary input and nothing below it is heavy.
## Next harbor is the one primary (filled) action; Undo is the one tonal button; Previous,
## Hint and Restart are outlines; island letters are outline chips; disclosure, Today's board
## and Copy are quiet text links.
const STYLE_PRIMARY := "primary"
const STYLE_TONAL := "tonal"
const STYLE_SECONDARY := "secondary"
const STYLE_CHIP := "chip"
const STYLE_NAV := "nav"

func _button(message: String, callback: Callable, style: String = STYLE_SECONDARY) -> Button:
    var item := Button.new()
    item.text = message
    item.accessibility_name = message
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    var normal := _box(Color.TRANSPARENT)
    var hover := _box(PALE_HOVER)
    var pressed := _box(PALE_PRESSED)
    var disabled := _box(Color.TRANSPARENT)
    var text_color: Color = INK
    var active_text: Color = INK
    if style == STYLE_PRIMARY:
        normal = _box(ACCENT, true)
        hover = _box(ACCENT_HOVER, true)
        pressed = _box(ACCENT_PRESSED, true)
        disabled = _box(DISABLED_BG)
        text_color = WHITE
        active_text = WHITE
    elif style == STYLE_TONAL:
        normal = _box(SURFACE_ALT, false, INK, 1)
        hover = _box(PALE_HOVER, false, INK, 1)
        pressed = _box(PALE_PRESSED, false, INK, 1)
        disabled = _box(SURFACE_ALT, false, DISABLED_INK, 1)
    elif style == STYLE_SECONDARY:
        normal = _box(Color.TRANSPARENT, false, INK, 2)
        hover = _box(PALE_HOVER, false, INK, 2)
        pressed = _box(PALE_PRESSED, false, INK, 2)
        disabled = _box(Color.TRANSPARENT, false, DISABLED_INK, 1)
    elif style == STYLE_CHIP:
        # Outline pill: one row of equal letter chips that pick an island.
        item.custom_minimum_size = Vector2(54, 54)
        item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        normal = _box(Color.TRANSPARENT, false, INK, 1)
        hover = _box(PALE_HOVER, false, INK, 1)
        pressed = _box(PALE_PRESSED, false, INK, 1)
        disabled = _box(Color.TRANSPARENT, false, DISABLED_INK, 1)
        for box in [normal, hover, pressed, disabled]:
            box.set_corner_radius_all(27)
    elif style == STYLE_NAV:
        text_color = INK_MUTED
        # Shrink to the label so quiet links sit evenly in a row.
        item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        for box in [normal, hover, pressed, disabled]:
            box.content_margin_left = 12
            box.content_margin_right = 12
    item.add_theme_stylebox_override("normal", normal)
    item.add_theme_stylebox_override("hover", hover)
    item.add_theme_stylebox_override("pressed", pressed)
    item.add_theme_stylebox_override("disabled", disabled)
    # Muted text moves to full ink on hover, pressed and focus (muted fails 4.5:1 on the pale fills).
    item.add_theme_color_override("font_color", text_color)
    item.add_theme_color_override("font_hover_color", active_text)
    item.add_theme_color_override("font_pressed_color", active_text)
    item.add_theme_color_override("font_focus_color", active_text)
    item.add_theme_color_override("font_disabled_color", DISABLED_INK)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    item.add_theme_stylebox_override("focus", focus)
    item.pressed.connect(callback)
    return item

func _row() -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    return row

func _build_ui() -> void:
    f_title = Look.font(FONT_PATH, 700)
    var bg := ColorRect.new()
    bg.color = BG
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(bg)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    Look.texture_layer(self, Look.grain(INK, 0.04, 128, 11))
    var scroll := ScrollContainer.new()
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    scroll_box = scroll
    SafeArea.attach(scroll)
    (func() -> void: Feedback.attach_toggles(self)).call_deferred()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(margin)
    for setting in [["margin_left", 17], ["margin_right", 17], ["margin_top", 14], ["margin_bottom", 24]]:
        margin.add_theme_constant_override(setting[0], setting[1])
    var column := VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation", 10)
    column.add_child(_masthead())
    column.add_child(_hairline())
    heading = _label("", 16)
    column.add_child(heading)
    board = HarborBoard.new()
    board.custom_minimum_size = Vector2(0, 352)
    board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    board.mouse_filter = Control.MOUSE_FILTER_STOP
    board.accessibility_name = "Island board with bridge totals"
    board.island_pressed.connect(_select_island)
    column.add_child(board)
    # Play controls sit directly under the board so they stay above the fold.
    var actions := _row()
    undo_button = _button("Undo", _undo, STYLE_TONAL)
    actions.add_child(undo_button)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = "First press shows where to look. Press again to add one bridge."
    actions.add_child(hint_button)
    actions.add_child(_button("Restart", _restart))
    column.add_child(actions)
    var navigation := _row()
    prev_button = _button("Previous", _previous, STYLE_SECONDARY)
    next_button = _button("Next harbor", _next, STYLE_PRIMARY)
    navigation.add_child(prev_button)
    navigation.add_child(next_button)
    column.add_child(navigation)
    # Board caption: the matched count and the status sentence, set tight together.
    var caption := VBoxContainer.new()
    caption.add_theme_constant_override("separation", 2)
    progress_label = _label("", 16, INK_MUTED)
    caption.add_child(progress_label)
    feedback = _label("", 16)
    caption.add_child(feedback)
    column.add_child(caption)
    var island_grid := HFlowContainer.new()
    island_grid.add_theme_constant_override("h_separation", 8)
    island_grid.add_theme_constant_override("v_separation", 8)
    column.add_child(island_grid)
    for i in range(8):
        var item := _button(char(65 + i), _select_island.bind(i), STYLE_CHIP)
        item.accessibility_name = TranslationServer.translate("Choose island %s") % char(65 + i)
        island_buttons.append(item)
        island_grid.add_child(item)
    chapter_label = _label("", 16, INK_MUTED)
    column.add_child(chapter_label)
    column.add_child(_rules_section())
    daily_button = _button("Today's board", _toggle_daily, STYLE_NAV)
    daily_button.accessibility_description = "Plays the same board as everyone today. Does not change your progress."
    column.add_child(daily_button)
    daily_label = _label("", 16)
    column.add_child(daily_label)
    reduced_check = CheckButton.new()
    reduced_check.text = "Reduce motion"
    reduced_check.accessibility_name = "Reduce motion"
    reduced_check.custom_minimum_size = Vector2(0, 48)
    reduced_check.add_theme_font_size_override("font_size", 16)
    reduced_check.add_theme_color_override("font_color", INK)
    reduced_check.add_theme_color_override("font_hover_color", INK)
    reduced_check.toggled.connect(_set_reduced_motion)
    column.add_child(reduced_check)
    column.add_child(_button("Copy this challenge", _share, STYLE_NAV))
    column.add_child(_label("The map displays real bridge lines. A single line counts as one; paired lines count as two. No timer.", 16, INK_MUTED))


## Compact masthead: the serif title and a small progress chip on one line.
func _masthead() -> Control:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", MASTHEAD_GAP)
    title_label = _label("Bridge Isles", TITLE_PX)
    title_label.add_theme_font_override("font", f_title)
    title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    row.add_child(title_label)
    journey_label = _label("", 16)
    # One line while it fits; _fit_chip wraps it inside a capped chip when it does not.
    journey_label.autowrap_mode = TextServer.AUTOWRAP_OFF
    var chip := PanelContainer.new()
    chip.add_theme_stylebox_override("panel", Look.box(SURFACE_ALT, 12, Color(0, 0, 0, 0), 0,
        Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(CHIP_PAD_X, 4, CHIP_PAD_X, 4)))
    chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    chip.add_child(journey_label)
    row.add_child(chip)
    masthead_chip = chip
    row.resized.connect(_fit_title)
    chip.resized.connect(_fit_title)
    return row


## Picks the largest title size (TITLE_PX down to TITLE_MIN_PX) that keeps
## "Bridge Isles" on one line beside the chip; Larger text scales the result.
## If even the smallest size does not fit, the title wraps as before.
func _fit_title() -> void:
    if title_label == null or masthead_chip == null or not title_label.is_inside_tree():
        return
    var row := title_label.get_parent() as Control
    _fit_chip(row)
    var room: float = row.size.x - masthead_chip.get_combined_minimum_size().x - MASTHEAD_GAP - 2.0
    var grow: float = Display.LARGE_SCALE if Display.large_text else 1.0
    var text: String = tr(title_label.text)
    var base: int = TITLE_MIN_PX
    for px in range(TITLE_PX, TITLE_MIN_PX - 1, -1):
        if f_title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(px * grow))).x <= room:
            base = px
            break
    # Keep the Larger-text module's base size in step so toggling it scales this size.
    title_label.set_meta(&"_display_px", base)
    var shown: int = int(round(base * grow))
    if title_label.get_theme_font_size("font_size") != shown:
        title_label.add_theme_font_size_override("font_size", shown)


## The progress chip stays on one line while it takes at most CHIP_SHARE of the masthead. A longer
## label (Larger text, a long translation, a wide system font) wraps inside a chip of that width,
## so it can never push the page past the screen edge. A wrapping chip with no set width would
## collapse to a column of letters, which is why the width is set here.
func _fit_chip(row: Control) -> void:
    if row.size.x <= 0.0:
        return
    var font := journey_label.get_theme_font("font")
    var size := journey_label.get_theme_font_size("font_size")
    var natural: float = font.get_string_size(journey_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x \
        + CHIP_PAD_X * 2.0
    var cap: float = floorf(row.size.x * CHIP_SHARE)
    var wrap: bool = natural > cap
    var mode: int = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
    var min_x: float = cap if wrap else 0.0
    if journey_label.autowrap_mode != mode:
        journey_label.autowrap_mode = mode
    if not is_equal_approx(masthead_chip.custom_minimum_size.x, min_x):
        masthead_chip.custom_minimum_size.x = min_x


func _hairline() -> Control:
    var rule := ColorRect.new()
    rule.color = ACCENT
    rule.custom_minimum_size = Vector2(0, 2)
    rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return rule


## "How to play" disclosure: open until the first solve, then collapsed.
func _rules_section() -> Control:
    var section := VBoxContainer.new()
    section.add_theme_constant_override("separation", 6)
    rules_button = _button("How to play", _toggle_rules, STYLE_NAV)
    section.add_child(rules_button)
    rules_box = VBoxContainer.new()
    rules_box.add_theme_constant_override("separation", 6)
    rules_box.add_child(_label("Each island's number is its total bridges. Only nearest islands in a straight line can join; no crossing bridges. All islands must connect.", 16))
    rules_box.add_child(_label("Alternatively, select island letters here. Choose A, then B. Selecting the same pair cycles 0 → 1 → 2 bridges.", 16, INK_MUTED))
    section.add_child(rules_box)
    return section


func _toggle_rules() -> void:
    _set_rules_open(not rules_box.visible)


func _set_rules_open(open: bool) -> void:
    if rules_box != null:
        rules_box.visible = open


func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    board.show_hint(-1)
    selected_node = -1
    history.clear()
    HintLog.reset_pending()
    for i in range(island_buttons.size()):
        island_buttons[i].visible = i < level["nodes"].size()
    _refresh()
    motion.stagger_in(_island_cells())

func _island_cells() -> Array:
    var cells: Array = []
    for i in range(level["nodes"].size()):
        cells.append(island_buttons[i])
    return cells

func _select_island(index: int) -> void:
    if index < 0 or index >= level["nodes"].size():
        return
    board.show_hint(-1)
    if selected_node < 0:
        selected_node = index
        motion.press(island_buttons[index])
        _refresh()
        return
    if selected_node == index:
        selected_node = -1
        _refresh()
        return
    var a: int = selected_node
    selected_node = -1
    var edge: int = Rules.find_edge(level, a, index)
    if edge < 0:
        _refresh()
        feedback.text = "Those islands cannot connect directly; choose a visible neighbor."
        feedback.add_theme_color_override("font_color", ERROR)
        motion.shake(island_buttons[a])
        motion.shake(island_buttons[index])
        return
    _set_bridge(edge, (int(state["entries"][edge]) + 1) % 3)


func _set_bridge(edge: int, next_value: int) -> bool:
    var before: Array = _matched_flags()
    var was_solved: bool = Rules.complete(level, state["entries"])
    history.append(state["entries"].duplicate())
    if history.size() > 64:
        history.pop_front()
    if not Progress.update(state, edge, next_value):
        history.pop_back()
        return false
    if _in_daily():
        # A daily solve never unlocks journey boards or charts a harbor.
        state["unlocked"] = journey_state["unlocked"]
        state["solved"] = journey_state.get("solved", [])
    _save()
    if not was_solved and Rules.complete(level, state["entries"]):
        _on_solved()
    _refresh()
    _play_connection(edge, before, was_solved)
    return true

func _in_daily() -> bool:
    return daily_index >= 0

## Hint and streak key: the journey board number, or today's daily key.
func _hint_key() -> String:
    if _in_daily():
        return Daily.level_key(daily_key)
    return str(int(state["level"]))

## Today's board: remember the journey, play the shared board, and come back to the
## same journey board. The button reads "Back to my boards" while the daily is open.
func _toggle_daily() -> void:
    if _in_daily():
        DailyBoard.save(Daily.today(), false, state)
        state = journey_state.duplicate(true)
        journey_state = {}
        daily_key = ""
        daily_index = -1
        solve_note = ""
        _save()
        _load_level()
        return
    journey_state = state.duplicate(true)
    daily_key = Daily.today()
    daily_index = Daily.index_for(daily_key, Factory.COUNT)
    Progress.set_level(state, daily_index)
    _resume_daily_entries()
    DailyBoard.save(Daily.today(), true, state)
    solve_note = ""
    _load_level()

## Restores today's saved entries when they belong to today's board and pass validation.
## The journey's unlocked count stays as it is.
func _resume_daily_entries() -> void:
    var saved: Dictionary = DailyBoard.state_for(Daily.today())
    if saved.is_empty():
        return
    var checked: Dictionary = Progress.validated(saved)
    if int(saved.get("level", -1)) != daily_index or int(checked["level"]) != daily_index:
        return
    state["entries"] = checked["entries"]

## Called once a board becomes solved (safe to call again: both records are idempotent).
func _on_solved() -> void:
    _set_rules_open(false)
    if _in_daily():
        Daily.record_solve(daily_key)
        return
    var line: String = Milestones.record(str(int(state["level"])), Factory.COUNT)
    var board_number: int = int(state["level"]) + 1
    if Chapters.is_last_in_chapter(board_number, Factory.COUNT):
        var done: String = TranslationServer.translate("Chapter complete: %s.") % Chapters.name_of(board_number)
        line = done if line == "" else line + " " + done
    if line != "":
        solve_note = line


func _hint() -> void:
    var index: int = int(state["level"])
    var key: String = _hint_key()
    var hint: Dictionary = Hints.next_hint(level, state["entries"], Factory.reference_bridges(index))
    var action: String = HintLog.step(key, str(state["entries"]), hint)
    if action == "reveal":
        board.show_hint(-1)
        selected_node = -1
        _set_bridge(int(hint["cells"][0]), int(hint["value"]))
        if not Rules.complete(level, state["entries"]):
            feedback.text = str(hint["reveal_text"])
            feedback.add_theme_color_override("font_color", ACCENT)
        island_buttons[int(hint["area"][0])].grab_focus()
        return
    # A nudge (or a mistake) draws a dotted line along the pair it names; nothing is changed.
    var marked: Array = hint["cells"]
    board.show_hint(int(marked[0]) if not marked.is_empty() else -1)
    feedback.text = str(hint["text"])
    feedback.add_theme_color_override("font_color", ACCENT)
    Feedback.play("tap", self)
    var areas: Array = hint["area"]
    for island in areas:
        motion.pulse(island_buttons[int(island)], 0.08)
    if not areas.is_empty():
        island_buttons[int(areas[0])].grab_focus()

func _play_connection(edge: int, before: Array, was_solved: bool) -> void:
    var pair: Array = level["edges"][edge]
    for endpoint in pair:
        motion.pop(island_buttons[int(endpoint)], 0.6)
    var after: Array = _matched_flags()
    var newly: Array = []
    for id in range(after.size()):
        if after[id] and not before[id]:
            newly.append(island_buttons[id])
    if not newly.is_empty():
        motion.sweep(newly, GOLD)
    if not was_solved and Rules.complete(level, state["entries"]):
        motion.celebrate(self, board.get_global_rect().get_center(), [ACCENT, GOLD, SURFACE])
        motion.sweep(_island_cells(), GOLD)

func _undo() -> void:
    board.show_hint(-1)
    if history.is_empty():
        return
    state["entries"] = history.pop_back()
    selected_node = -1
    _save()
    if Rules.complete(level, state["entries"]):
        _on_solved()
    _refresh()


func _restart() -> void:
    board.show_hint(-1)
    var has_bridges: bool = false
    for value in state["entries"]:
        if int(value) != 0:
            has_bridges = true
            break
    if has_bridges:
        # Restart is undoable: the cleared board goes onto the Undo history.
        history.append(state["entries"].duplicate())
        if history.size() > 64:
            history.pop_front()
    state["entries"] = Rules.blank(level)
    selected_node = -1
    HintLog.reset_pending()
    _save()
    _refresh()
    motion.stagger_in(_island_cells())

func _next() -> void:
    if _in_daily() or not Progress.can_advance(state):
        return
    Progress.set_level(state, int(state["level"]) + 1)
    _save()
    _load_level()
    motion.slide_swap(board, 1)

func _previous() -> void:
    if _in_daily() or int(state["level"]) == 0:
        return
    Progress.set_level(state, int(state["level"]) - 1)
    _save()
    _load_level()
    motion.slide_swap(board, -1)

func _degrees() -> Array:
    var degrees: Array = []
    degrees.resize(level["nodes"].size())
    degrees.fill(0)
    for id in range(level["edges"].size()):
        var pair: Array = level["edges"][id]
        degrees[int(pair[0])] += int(state["entries"][id])
        degrees[int(pair[1])] += int(state["entries"][id])
    return degrees

func _matched_flags() -> Array:
    var degrees: Array = _degrees()
    var flags: Array = []
    for id in range(degrees.size()):
        flags.append(degrees[id] == int(level["clues"][id]))
    return flags

func _refresh() -> void:
    heading.text = TranslationServer.translate("HARBOR %d OF %d  •  %s") % [
        int(state["level"]) + 1, Factory.COUNT, level["name"]]
    var island_state: Array = Rules.island_states(level, state["entries"])
    board.show_level(level, state["entries"], selected_node, island_state)
    var complete_numbers: int = 0
    var degrees: Array = _degrees()
    for id in range(degrees.size()):
        if degrees[id] == level["clues"][id]:
            complete_numbers += 1
        var description: String = TranslationServer.translate("Required %d, currently %d bridges") % [
            int(level["clues"][id]), int(degrees[id])]
        if id == selected_node:
            description = TranslationServer.translate("Required %d, currently %d bridges, selected") % [
                int(level["clues"][id]), int(degrees[id])]
        if island_state[id] == "done":
            description += str(TranslationServer.translate(", finished"))
        elif island_state[id] == "over":
            description += str(TranslationServer.translate(", too many bridges"))
        island_buttons[id].accessibility_description = description
    progress_label.text = TranslationServer.translate("%d of %d island totals matched") % [complete_numbers, level["nodes"].size()]
    journey_label.text = str(TranslationServer.translate("Harbors charted: %d of %d")) % [Progress.solved_count(state), Factory.COUNT]
    _fit_title()
    var solved: bool = Rules.complete(level, state["entries"])
    feedback.text = (TranslationServer.translate("Island %s selected. Now choose its neighbor.") % char(65 + selected_node)) \
        if selected_node >= 0 else Rules.status(level, state["entries"])
    if solved:
        if HintLog.used(_hint_key()) > 0:
            feedback.text += " " + HintLog.solved_note(_hint_key())
        if solve_note != "":
            feedback.text += " " + solve_note
    else:
        solve_note = ""
    feedback.add_theme_color_override("font_color", SUCCESS if solved and selected_node < 0 else INK)
    var goals: Array[String] = []
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if line != "":
            goals.append(line)
    var in_daily: bool = _in_daily()
    var meta: Array[String] = []
    if not in_daily:
        meta.append(Chapters.line(int(state["level"]) + 1, Factory.COUNT))
    meta.append_array(goals)
    chapter_label.text = "  •  ".join(meta)
    daily_button.text = "Back to my boards" if in_daily else "Today's board"
    daily_button.accessibility_name = daily_button.text
    daily_label.text = Daily.status_text(Daily.today())
    undo_button.disabled = history.is_empty()
    hint_button.disabled = solved
    next_button.disabled = in_daily or not Progress.can_advance(state)
    prev_button.disabled = in_daily or int(state["level"]) == 0

func _save() -> void:
    # While today's board is open, the journey copy is what gets saved.
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning("Bridge Isles could not save locally.")
    if _in_daily():
        DailyBoard.save(Daily.today(), true, state)

func _set_reduced_motion(on: bool) -> void:
    motion.reduced_motion = on
    if not _save_reduced_motion(on):
        push_warning("Bridge Isles could not save the motion setting.")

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

func _save_reduced_motion(on: bool) -> bool:
    var temporary: String = SETTINGS_PATH + ".tmp"
    var file := FileAccess.open(temporary, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify({"reduced_motion": on}))
    file.flush()
    file.close()
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
        ProjectSettings.globalize_path(SETTINGS_PATH)) == OK

func _share() -> void:
    var message: String = TranslationServer.translate("Bridge Isles: solve harbor %d!") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    feedback.text = "Challenge text prepared where clipboard access is allowed."


## Screenshot states for tools/qa_shot.gd (no effect on play).
func qa_mode(mode: String) -> void:
    match mode:
        "mid":
            _qa_place(3)
        "solved":
            _qa_place(-1)
        "menu":
            # The lower part of the screen: Today's board, settings and share.
            _set_rules_open(false)
            (func() -> void: scroll_box.scroll_vertical = int(scroll_box.get_v_scroll_bar().max_value)).call_deferred()


## Places the first `count` reference bridges (all of them when count is negative).
func _qa_place(count: int) -> void:
    var answer: Array = Factory.reference_bridges(int(state["level"]))
    var placed: int = 0
    for edge in range(answer.size()):
        if int(answer[edge]) > 0 and (count < 0 or placed < count):
            _set_bridge(edge, int(answer[edge]))
            placed += 1
    selected_node = -1
    _refresh()
