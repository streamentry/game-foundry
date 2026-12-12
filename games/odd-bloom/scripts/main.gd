extends Control
## Tap one structurally different flower. No timer, account or age claims.

const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory = preload("res://scripts/pattern_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Card = preload("res://scripts/bloom_card.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const Describe = preload("res://scripts/describe.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Practice = preload("res://scripts/practice.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Coach = preload("res://scripts/coach.gd")
const Herbarium = preload("res://scripts/herbarium.gd")
const HerbariumStrip = preload("res://scripts/herbarium_strip.gd")
const ComparePanel = preload("res://scripts/compare_panel.gd")
const SETTINGS_PATH: String = "user://settings.json"

# Tokens from games/odd-bloom/DESIGN.md section 2.
const PAPER = Color("#FBF3E6")
const SURFACE = Color("#FFFDF8")
## Garden bed: the soft panel behind the flower grid.
const BED = Color("#F3E7D4")
const BED_PAD: int = 10
const INK = Color("#3A1B2B")
const MUTED = Color("#6A4D5C")
const ACCENT = Color("#8A2F57")
const ACCENT_HOVER = Color("#6E2446")
const WHITE = Color("#FFFFFF")
const PALE = Color("#F4E6D3")
const PALE_HOVER = Color("#EBD6BE")
const SUCCESS = Color("#2E6B4E")
const PETAL_PALE = Color("#F7E3B3")
const DISABLED = Color("#E9DCCB")

var state: Dictionary = {}
var board: Dictionary = {}
var cards: Array = []
var card_grid: GridContainer
var heading: Label
var chapter_label: Label
var status: Label
var progress_label: Label
var compare_panel: ComparePanel
var next_button: Button
var prev_button: Button
var retry_button: Button
var hint_button: Button
var journey_label: Label
var herbarium_label: Label
var herbarium_strip: HerbariumStrip
var daily_button: Button
var daily_status: Label
var practice_button: Button
## True while today's board is on screen. `state` (the journey) is never changed by it.
var in_daily: bool = false
var daily_state: Dictionary = {}
## True while Practice rounds are on screen. Practice has its own state and never touches `state`.
var in_practice: bool = false
var practice_state: Dictionary = {}
## Board fingerprint at the time a wrong choice was pointed out; "" when none.
var _mistake_pointed: String = ""
## First-board coach: the current tip step, its row and its label.
var coach_step: int = Coach.STEP_LOOK
var coach_row: HBoxContainer
var coach_label: Label
var reduce_toggle: CheckButton
var motion := Motion.new()
var reduced_motion: bool = false


func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    reduced_motion = _load_settings()
    motion.reduced_motion = reduced_motion
    coach_step = Coach.load_step()
    var linked: int = _linked_round()
    if linked >= 0:
        Progress.set_round(state, linked)
    _build_view()
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()
    else:
        _load_round()


func _load_settings() -> bool:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return false
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        return false
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return false
    return typeof(parser.data.get("reduced_motion")) == TYPE_BOOL and bool(parser.data["reduced_motion"])


func _save_settings() -> void:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Odd Bloom could not save settings locally; play can continue.")
        return
    file.store_string(JSON.stringify({"reduced_motion": reduced_motion}))
    file.close()


func _set_reduced_motion(on: bool) -> void:
    reduced_motion = on
    motion.reduced_motion = on
    if reduce_toggle != null and reduce_toggle.button_pressed != on:
        reduce_toggle.set_pressed_no_signal(on)
    _save_settings()


func _on_reduce_toggled(on: bool) -> void:
    _set_reduced_motion(on)


func _linked_round() -> int:
    if not OS.has_feature("web"):
        return -1
    var query: Variant = JavaScriptBridge.eval("window.location.search", true)
    if typeof(query) != TYPE_STRING:
        return -1
    for component in str(query).trim_prefix("?").split("&"):
        var pair: PackedStringArray = component.split("=")
        if pair.size() == 2 and pair[0] == "round" and pair[1].is_valid_int():
            var index: int = int(pair[1]) - 1
            if index >= 0 and index < Factory.COUNT:
                return index
    return -1


func _label(text_value: String, font_size: int, color: Color = INK, centered: bool = false) -> Label:
    var label := Label.new()
    label.text = text_value
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_focus_color", color)
    label.add_theme_color_override("font_hover_pressed_color", color)
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    if centered:
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    return label


func _button(text_value: String, callback: Callable, primary: bool = false) -> Button:
    var item := Button.new()
    item.text = text_value
    item.accessibility_name = tr(text_value)
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    item.add_theme_color_override("font_color", WHITE if primary else INK)
    item.add_theme_color_override("font_focus_color", WHITE if primary else INK)
    item.add_theme_color_override("font_hover_pressed_color", WHITE if primary else INK)
    item.add_theme_color_override("font_hover_color", WHITE if primary else INK)
    item.add_theme_color_override("font_pressed_color", WHITE if primary else INK)
    item.add_theme_color_override("font_disabled_color", MUTED)
    var regular := StyleBoxFlat.new()
    regular.bg_color = ACCENT if primary else PALE
    regular.set_corner_radius_all(14)
    regular.content_margin_left = 7
    regular.content_margin_right = 7
    if primary:
        regular.shadow_color = Color(ACCENT, 0.2)
        regular.shadow_size = 4
        regular.shadow_offset = Vector2(0, 2)
    item.add_theme_stylebox_override("normal", regular)
    var hover: StyleBoxFlat = regular.duplicate()
    hover.bg_color = ACCENT_HOVER if primary else PALE_HOVER
    item.add_theme_stylebox_override("hover", hover)
    var pressed: StyleBoxFlat = hover.duplicate()
    pressed.shadow_size = 0
    item.add_theme_stylebox_override("pressed", pressed)
    var disabled := regular.duplicate()
    disabled.bg_color = DISABLED
    disabled.shadow_size = 0
    item.add_theme_stylebox_override("disabled", disabled)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = ACCENT
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(14)
    item.add_theme_stylebox_override("focus", focus)
    item.pressed.connect(callback)
    return item


func _row() -> HBoxContainer:
    var value := HBoxContainer.new()
    value.add_theme_constant_override("separation", 9)
    return value


## Secondary actions: paper fill, 2 px ink outline, ink text.
func _outline(item: Button) -> void:
    _set_look(item, SURFACE, PALE, PALE_HOVER, 1, INK, INK)
    var disabled := StyleBoxFlat.new()
    disabled.bg_color = PAPER
    disabled.set_border_width_all(1)
    disabled.border_color = MUTED
    disabled.set_corner_radius_all(14)
    item.add_theme_stylebox_override("disabled", disabled)
    item.add_theme_color_override("font_disabled_color", MUTED)

## Navigation and copy: no fill, no border, muted ink text (6.8:1 on the paper colour); ink on hover and press.
func _quiet(item: Button) -> void:
    _set_look(item, Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, MUTED, INK)
    item.add_theme_color_override("font_disabled_color", MUTED)

## A quiet link inside a centred link row: it shrinks to its label, with room to tap.
func _quiet_link(item: Button) -> void:
    _quiet(item)
    item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var box: StyleBoxFlat = item.get_theme_stylebox(mode)
        box.content_margin_left = 12
        box.content_margin_right = 12

## The one filled action (Next blooms once the flower is found).
func _primary(item: Button) -> void:
    _set_look(item, ACCENT, ACCENT_HOVER, ACCENT_HOVER, 0, WHITE, WHITE)
    var raised := StyleBoxFlat.new()
    raised.bg_color = ACCENT
    raised.set_corner_radius_all(14)
    raised.content_margin_left = 7
    raised.content_margin_right = 7
    raised.shadow_color = Color(ACCENT, 0.2)
    raised.shadow_size = 4
    raised.shadow_offset = Vector2(0, 2)
    item.add_theme_stylebox_override("normal", raised)

## Shared writer for the three looks above: fill per state, border width and colour, font colours.
func _set_look(item: Button, fill: Color, hover: Color, pressed: Color, border_width: int, ink: Color, hover_ink: Color) -> void:
    var edge: Color = INK if border_width > 0 else Color(0, 0, 0, 0)
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var box := StyleBoxFlat.new()
        box.bg_color = {"normal": fill, "hover": hover, "pressed": pressed, "disabled": fill}[mode]
        box.border_color = edge
        box.set_border_width_all(border_width)
        box.set_corner_radius_all(14)
        box.content_margin_left = 7
        box.content_margin_right = 7
        item.add_theme_stylebox_override(mode, box)
    for mode in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
        item.add_theme_color_override(mode, ink)
    item.add_theme_color_override("font_hover_color", hover_ink)

func _build_view() -> void:
    var background := ColorRect.new()
    background.color = PAPER
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var scroll := ScrollContainer.new()
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # scrolls by touch; no permanent bar
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    (func() -> void: Feedback.attach_toggles(self)).call_deferred()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    add_child(scroll)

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

    column.add_child(_label("ODD BLOOM  /  A GAME OF NOTICING", 16, ACCENT))
    column.add_child(_label("One flower is different.", 29))
    column.add_child(_label("Look closely. Tap the flower that doesn't quite match the others. No timer.", 16, MUTED))
    heading = _label("", 16)
    column.add_child(heading)
    chapter_label = _label("", 16, MUTED)
    column.add_child(chapter_label)
    journey_label = _label("", 16, MUTED)
    column.add_child(journey_label)
    herbarium_label = _label("", 16, MUTED)
    column.add_child(herbarium_label)
    herbarium_strip = HerbariumStrip.new()
    herbarium_strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    column.add_child(herbarium_strip)

    coach_row = _row()
    coach_label = _label("", 16, INK)
    coach_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    coach_row.add_child(coach_label)
    var got_it: Button = _button("Got it", _dismiss_coach)
    got_it.custom_minimum_size = Vector2(96, 44)
    got_it.size_flags_horizontal = Control.SIZE_SHRINK_END
    coach_row.add_child(got_it)
    coach_row.visible = false
    column.add_child(coach_row)

    # The flowers sit in a garden bed: one soft panel behind the grid.
    var bed := PanelContainer.new()
    var bed_box := StyleBoxFlat.new()
    bed_box.bg_color = BED
    bed_box.set_corner_radius_all(16)
    for side in ["left", "right", "top", "bottom"]:
        bed_box.set("content_margin_" + side, BED_PAD)
    bed.add_theme_stylebox_override("panel", bed_box)
    column.add_child(bed)
    var center := CenterContainer.new()
    center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bed.add_child(center)

    card_grid = GridContainer.new()
    card_grid.add_theme_constant_override("h_separation", 7)
    card_grid.add_theme_constant_override("v_separation", 7)
    center.add_child(card_grid)

    compare_panel = ComparePanel.new()
    compare_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    column.add_child(compare_panel)

    progress_label = _label("", 16, INK, true)
    column.add_child(progress_label)
    status = _label("", 16, MUTED, true)
    column.add_child(status)

    # This board's secondary actions: one outline row. The bloom grid is the primary group.
    var play_row := HFlowContainer.new()   # wraps onto a second line at Larger text
    play_row.add_theme_constant_override("h_separation", 9)
    play_row.add_theme_constant_override("v_separation", 9)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows where to look, or the wrong choice. Press again to choose the odd flower.")
    _outline(hint_button)
    play_row.add_child(hint_button)
    retry_button = _button("Try this pattern again", _restart)
    _outline(retry_button)
    play_row.add_child(retry_button)
    # Two equal halves of the content width (9 pt gap), so the pair reads as one row until Larger text wraps it.
    var half: float = minf(floorf((get_viewport_rect().size.x - 36.0 - 9.0) / 2.0), 240.0)
    for item in play_row.get_children():
        item.size_flags_horizontal = Control.SIZE_FILL
        item.custom_minimum_size = Vector2(half, 54)
    column.add_child(play_row)

    # Two quiet link rows. Row one moves between boards: Previous, Next blooms, Today's board.
    # Next is the primary action once the flower is found; until then it is a quiet text link.
    var navigation := HFlowContainer.new()
    navigation.alignment = FlowContainer.ALIGNMENT_CENTER
    navigation.add_theme_constant_override("h_separation", 4)
    navigation.add_theme_constant_override("v_separation", 4)
    column.add_child(navigation)
    prev_button = _button("Previous", _previous)
    next_button = _button("Next blooms", _next)
    _quiet_link(prev_button)
    _quiet_link(next_button)
    navigation.add_child(prev_button)
    navigation.add_child(next_button)
    daily_button = _button("Today's board", _toggle_daily)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    _quiet_link(daily_button)
    navigation.add_child(daily_button)
    # Row two holds the side modes and the copy action.
    var modes := HFlowContainer.new()
    modes.alignment = FlowContainer.ALIGNMENT_CENTER
    modes.add_theme_constant_override("h_separation", 4)
    modes.add_theme_constant_override("v_separation", 4)
    column.add_child(modes)
    practice_button = _button("Practice", _toggle_practice)
    practice_button.accessibility_description = tr("Endless rounds from the same rules. Does not change your progress.")
    _quiet_link(practice_button)
    modes.add_child(practice_button)
    var share_button := _button("Copy this challenge", _share)
    _quiet_link(share_button)
    modes.add_child(share_button)
    daily_status = _label("", 16, MUTED)
    column.add_child(daily_status)
    reduce_toggle = CheckButton.new()
    reduce_toggle.text = "Reduce motion"
    reduce_toggle.accessibility_name = tr("Reduce motion")
    reduce_toggle.custom_minimum_size = Vector2(0, 54)
    reduce_toggle.add_theme_font_size_override("font_size", 16)
    reduce_toggle.add_theme_color_override("font_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_toggle.add_theme_color_override("font_hover_color", INK)
    reduce_toggle.add_theme_color_override("font_pressed_color", INK)
    reduce_toggle.add_theme_color_override("font_focus_color", INK)
    reduce_toggle.set_pressed_no_signal(reduced_motion)
    reduce_toggle.toggled.connect(_on_reduce_toggled)
    column.add_child(reduce_toggle)


func _card_style(button: Button) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = SURFACE
    normal.border_color = Color("#DDC8C6")
    normal.set_border_width_all(1)
    normal.set_corner_radius_all(13)
    for state_name in ["normal", "hover", "pressed", "disabled"]:
        button.add_theme_stylebox_override(state_name, normal)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = ACCENT
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(13)
    button.add_theme_stylebox_override("focus", focus)


## direction 0 = fresh pattern or replay (board intro); +1 / -1 = next / previous slide.
## The session on screen: the journey (`state`) or today's board (`daily_state`).
func _play() -> Dictionary:
    if in_practice:
        return practice_state
    return daily_state if in_daily else state


## Key for hints and solve notes: one per journey board, one per local date for today's board,
## one per seed for a practice round.
func _play_key() -> String:
    if in_practice:
        return Practice.hint_key(board)
    return Daily.level_key(Daily.today()) if in_daily else str(state["round"])


func _make_board() -> Dictionary:
    if in_practice:
        return Practice.round_for(int(practice_state["round"]))
    return Factory.make(int(_play()["round"]))


## Card side for a board's column count: the grid fills the content width (the phone width less
## the 18 pt margins) with 7 pt gaps, capped at 120 pt so a 3-column board stays a calm size.
func _card_side(columns: int) -> int:
    var width: float = minf(get_viewport_rect().size.x, 480.0) - 36.0 - 2.0 * float(BED_PAD)
    return clampi(int((width - 7.0 * float(columns - 1)) / float(columns)), 60, 120)

func _load_round(direction: int = 0) -> void:
    board = _make_board()
    HintLog.reset_pending()
    _mistake_pointed = ""
    for child in card_grid.get_children():
        card_grid.remove_child(child)
        child.queue_free()
    cards.clear()
    card_grid.columns = board["columns"]
    var side: int = _card_side(int(board["columns"]))
    for i in range(board["count"]):
        var tile = Card.new()
        tile.custom_minimum_size = Vector2(side, side)
        tile.focus_mode = Control.FOCUS_ALL
        tile.accessibility_name = tr("Flower card %d of %d") % [i + 1, board["count"]]
        tile.accessibility_description = Describe.card_words(board["cards"][i])
        _card_style(tile)
        tile.pressed.connect(_choose.bind(i))
        card_grid.add_child(tile)
        cards.append(tile)
    _refresh()
    if _play()["solved"]:
        compare_panel.show_for(board)
    else:
        compare_panel.clear()
    if direction == 0:
        motion.stagger_in(cards)
    else:
        motion.slide_swap(card_grid, direction)


func _choose(index: int) -> void:
    if index < 0 or index >= cards.size():
        return
    motion.press(cards[index])
    var play: Dictionary = _play()
    var choice: Dictionary = Progress.pick(play, board, index) if in_practice else Progress.choose(play, index)
    if not choice["accepted"]:
        return
    _save()
    if choice["correct"]:
        var found: int = play["tried"].size()
        var message: String = (tr("You found it in %d tap!") if found == 1 else tr("You found it in %d taps!")) % found + _solve_note()
        message += _difference_note()
        var milestone: String = _record_solve()
        if not milestone.is_empty():
            message += " " + milestone
        var chapter_end: String = _chapter_complete()
        if not chapter_end.is_empty():
            message += " " + chapter_end
        _refresh(message)
        compare_panel.show_for(board)
        compare_panel.appear(motion.reduced_motion)
        motion.pop(cards[index])
        motion.sweep(cards, PETAL_PALE)
        motion.celebrate(self, card_grid.get_global_rect().get_center(), [ACCENT, SUCCESS, SURFACE])
    else:
        _refresh(tr("Flower %d matches the others. Look again.") % (index + 1))
        motion.shake(cards[index])


## A journey board counts toward the badges once. Today's board counts toward the streak.
func _record_solve() -> String:
    if in_practice:
        return ""
    if in_daily:
        Daily.record_solve(Daily.today())
        return ""
    return Milestones.record(str(state["round"]), Factory.COUNT)


## Journey only: finishing the last board of a chapter names the chapter.
func _chapter_complete() -> String:
    if in_practice or in_daily:
        return ""
    var number: int = int(state["round"]) + 1
    if not Chapters.is_last_in_chapter(number, Factory.COUNT):
        return ""
    var text_value: String = tr("Chapter complete: %s.") % Chapters.name_of(number)
    var pages: Array = Herbarium.pages(Herbarium.load_solved(), Factory.COUNT)
    var chapter_index: int = Chapters.index_of(number)
    if chapter_index < pages.size() and pages[chapter_index]:
        text_value += " " + tr("A page is pressed in your herbarium.")
    return text_value


## Today's board is a side trip: entering it leaves the journey position and unlocks alone.
## Its entries are kept across app restarts (DailyBoard), so leaving saves them as closed.
func _toggle_daily() -> void:
    if in_daily:
        DailyBoard.save(Daily.today(), false, daily_state)
        in_daily = false
    else:
        in_practice = false
        in_daily = true
        daily_state = _daily_start()
        DailyBoard.save(Daily.today(), true, daily_state)
    _load_round()


## Today's board resumes the entries saved for today when they pass the game's own
## validation and are for today's board; otherwise it starts fresh. The journey unlocks are kept.
func _daily_start() -> Dictionary:
    var index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    var fresh: Dictionary = Progress.fresh()
    Progress.set_round(fresh, index)
    fresh["unlocked"] = state["unlocked"]
    var saved: Dictionary = DailyBoard.state_for(Daily.today())
    if saved.is_empty():
        return fresh
    var checked: Dictionary = Progress.validated(saved)
    if int(checked["round"]) != index:
        return fresh
    checked["unlocked"] = state["unlocked"]
    return checked


## Practice is a side trip too; its round is remembered for the rest of the session.
func _toggle_practice() -> void:
    if in_practice:
        in_practice = false
    else:
        if in_daily:
            DailyBoard.save(Daily.today(), false, daily_state)
        in_daily = false
        in_practice = true
        if practice_state.is_empty():
            practice_state = {"round": 0, "tried": [], "solved": false}
    _load_round()


func _reset_attempts(play: Dictionary) -> void:
    play["tried"] = []
    play["solved"] = false


func _restart() -> void:
    if in_practice:
        _reset_attempts(practice_state)
        _load_round()
        return
    var play: Dictionary = _play()
    Progress.set_round(play, int(play["round"]))
    _save()
    _load_round()


func _next() -> void:
    if in_practice:
        if practice_state["solved"]:
            practice_state["round"] = int(practice_state["round"]) + 1
            _reset_attempts(practice_state)
            _load_round(1)
        return
    if in_daily or not Progress.can_next(state):
        return
    if coach_step < Coach.DONE and int(state["round"]) == 0 and state["solved"]:
        coach_step = Coach.advance(coach_step, 1, true, true)
        Coach.save_step(coach_step)
    Progress.set_round(state, int(state["round"]) + 1)
    _save()
    _load_round(1)


func _previous() -> void:
    if in_daily or in_practice or int(state["round"]) == 0:
        return
    Progress.set_round(state, int(state["round"]) - 1)
    _save()
    _load_round(-1)


func _refresh(message: String = "") -> void:
    var play: Dictionary = _play()
    if in_practice:
        heading.text = tr("PRACTICE   •   ROUND %d") % (int(play["round"]) + 1)
    else:
        if in_daily:
            heading.text = tr("TODAY'S BOARD   •   PATTERN %d OF %d   •   %s") % [
                int(play["round"]) + 1, Factory.COUNT, board["name"]]
        else:
            heading.text = tr("PATTERN %d OF %d   •   %s") % [int(play["round"]) + 1, Factory.COUNT, board["name"]]
    chapter_label.visible = not in_daily and not in_practice
    chapter_label.text = Chapters.line(int(play["round"]) + 1, Factory.COUNT) if chapter_label.visible else ""
    var attempts: int = play["tried"].size()
    var attempts_format: String = tr("%d blooms  •  %d attempt") if attempts == 1 else tr("%d blooms  •  %d attempts")
    progress_label.text = attempts_format % [board["count"], attempts]
    for i in range(cards.size()):
        var card = cards[i]
        var incorrect: bool = play["tried"].has(i) and i != board["answer"]
        var correct: bool = play["solved"] and i == board["answer"]
        card.show_bloom(board["cards"][i], i, incorrect, correct)
        card.disabled = play["solved"] or incorrect
        if incorrect:
            card.accessibility_name = tr("Flower card %d of %d, matches the others") % [i + 1, board["count"]]
        elif correct:
            card.accessibility_name = tr("Flower card %d of %d, the odd one, found") % [i + 1, board["count"]]
        else:
            card.accessibility_name = tr("Flower card %d of %d") % [i + 1, board["count"]]
    prev_button.disabled = in_daily or in_practice or int(state["round"]) == 0
    if in_practice:
        next_button.disabled = not play["solved"]
    else:
        next_button.disabled = in_daily or not Progress.can_next(state)
    if next_button.disabled:
        _quiet(next_button)
    else:
        _primary(next_button)
    retry_button.disabled = play["tried"].is_empty()
    hint_button.disabled = play["solved"]
    daily_button.text = "Back to my boards" if in_daily else "Today's board"
    daily_button.accessibility_name = tr(daily_button.text)
    practice_button.text = "Back to my boards" if in_practice else "Practice"
    practice_button.accessibility_name = tr(practice_button.text)
    daily_status.text = Daily.status_text(Daily.today())
    var goals: String = ""
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if not line.is_empty():
            goals = line if goals.is_empty() else goals + "  •  " + line
    journey_label.text = goals
    if not message.is_empty():
        status.text = message
    elif play["solved"]:
        status.text = tr("Found. Choose Next blooms, or replay this pattern.") + _solve_note() + _difference_note()
    else:
        status.text = ""  # the progress line above carries the count; the rule is said once, above the board
    _update_coach()
    _refresh_herbarium()


## The herbarium is part of the journey: it is hidden on today's board and practice.
func _refresh_herbarium() -> void:
    var pages: Array = Herbarium.pages(Herbarium.load_solved(), Factory.COUNT)
    var summary: String = Herbarium.text(pages)
    herbarium_label.text = summary
    herbarium_strip.set_pages(pages)
    herbarium_strip.accessibility_name = summary
    var on_journey: bool = not in_daily and not in_practice
    herbarium_label.visible = on_journey
    herbarium_strip.visible = on_journey


## The coach advances only on the journey; a side trip never moves it and never shows it.
func _update_coach() -> void:
    var side_trip: bool = in_daily or in_practice
    if not side_trip:
        var advanced: int = Coach.advance(coach_step, state["tried"].size(), state["solved"], false)
        if advanced != coach_step:
            coach_step = advanced
            Coach.save_step(coach_step)
    coach_row.visible = Coach.should_show(coach_step, int(state["unlocked"]), int(state["round"]), side_trip)
    coach_label.text = Coach.text_for(coach_step)


func _dismiss_coach() -> void:
    coach_step = Coach.DONE
    Coach.save_step(coach_step)
    _update_coach()


## Board content that is not UI text: the current board's name, which is drawn in the heading.
func localization_exempt() -> Array:
    if board.is_empty() or str(board.get("name", "")) == "":
        return []
    return [str(board["name"])]


func _solve_note() -> String:
    var note := HintLog.solved_note(_play_key())
    return "" if note.is_empty() else " " + note


## Once a flower is found, the sentence that names the feature that differs.
func _difference_note() -> String:
    var text: String = str(Describe.difference(board)["text"])
    return "" if text.is_empty() else " " + text


## First press: point at a wrong choice, or narrow to the half that holds the odd flower.
## Second press: choose the odd flower through the normal tap handler (_choose).
func _hint() -> void:
    var play: Dictionary = _play()
    if play["solved"]:
        return
    var fingerprint: String = "%s|%s" % [str(play["tried"]), str(play["solved"])]
    var hint: Dictionary = Hints.next_hint(board, play["tried"], play["solved"],
        _mistake_pointed == fingerprint)
    var action: String = HintLog.step(_play_key(), fingerprint, hint)
    if action == "reveal":
        _choose(int(hint["cells"][0]))
        status.text = "%s %s" % [hint["reveal_text"], status.text]
        return
    if action == "mistake":
        _mistake_pointed = fingerprint
        motion.pulse(cards[int(hint["cells"][0])], 0.08)
    elif action == "nudge":
        for i in hint["area"]:
            motion.pulse(cards[int(i)], 0.08)
    Feedback.play("tap", self)
    status.text = str(hint["text"])


func _save() -> void:
    if not Progress.save(state):
        push_warning("Odd Bloom could not save progress locally; play can continue.")
    if in_daily:
        DailyBoard.save(Daily.today(), true, daily_state)


func _share() -> void:
    var round_number: int = int(_play()["round"]) + 1
    var message: String = tr("Odd Bloom: can you find the different flower in pattern %d?") % round_number
    if OS.has_feature("web") and not in_practice:
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?round=" + str(round_number)
    DisplayServer.clipboard_set(message)
    status.text = tr("Challenge text prepared. Clipboard permission depends on the browser.")
