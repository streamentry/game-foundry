extends Control
## Playable Good Eye experiment. Independent Godot project, no login or network.

const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Model = preload("res://scripts/game_state.gd")
const Factory = preload("res://scripts/shape_factory.gd")
const Save = preload("res://scripts/local_store.gd")
const ShapeBoard = preload("res://scripts/shape_board.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const JourneyCell = preload("res://scripts/journey_cell.gd")
const SETTINGS_PATH: String = "user://settings.json"

const PAPER = Color("#F8F6EF")
const INK = Color("#223D35")
const MUTED = Color("#52675E")
const ACCENT = Color("#24786D")
const ACCENT_HOVER = Color("#1B5E54")
const CREAM = Color("#EAE3D3")
const CREAM_HOVER = Color("#E0D6C4")
const DISABLED = Color("#DFE0D9")
const SUCCESS = Color("#2E6B45")
const ERROR = Color("#9E3E40")
const WHITE = Color("#FFFFFF")

var state: Dictionary = {}
var board
var motion := Motion.new()
var _rng := RandomNumberGenerator.new()
var reduce_motion_toggle: CheckButton
var _intro_controls: Array = []

var round_label: Label
var chapter_label: Label
var journey_label: Label
var journey_strip: HBoxContainer
var daily_status_label: Label
var result_label: Label
var detail_label: Label
var status_label: Label
var cut_button: Button
var next_button: Button
var previous_button: Button
var retry_button: Button
var share_button: Button
var levels_button: Button
var daily_button: Button
var practice_button: Button
var hint_button: Button
var move_buttons: Array = []
var turn_buttons: Array = []


func _ready() -> void:
    motion.watch_buttons(self)
    _rng.randomize()
    var fallback: Dictionary = Model.fresh(_today_utc(), _random_seed())
    state = Save.read(fallback)
    var shared_seed: int = _seed_from_browser_url()
    if shared_seed > 0:
        state["mode"] = "practice"
        state["practice_seed"] = shared_seed
        state["practice_percent"] = -1.0
        Save.write(state)
    else:
        # Levels is the first screen on every launch; Practice and Daily are one tap away.
        state["mode"] = "levels"
    motion.reduced_motion = _read_reduce_motion()
    _build_view()
    reduce_motion_toggle.set_pressed_no_signal(motion.reduced_motion)
    _load_round()
    # Today's Daily Five was open when the app closed: open it again, as the button does.
    if shared_seed <= 0 and DailyBoard.was_open(_today_utc()):
        _switch_mode("daily")


## Player setting, kept separate from round progress: user://settings.json {"reduced_motion": bool}.
func _read_reduce_motion() -> bool:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return false
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        return false
    var json := JSON.new()
    if json.parse(file.get_as_text()) != OK or typeof(json.data) != TYPE_DICTIONARY:
        return false
    return bool(json.data.get("reduced_motion", false))


func _write_reduce_motion(value: bool) -> void:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Good Eye motion setting could not be saved.")
        return
    file.store_string(JSON.stringify({"reduced_motion": value}))
    file.close()


func _on_reduce_motion_toggled(value: bool) -> void:
    motion.reduced_motion = value
    _write_reduce_motion(value)


## Board content on screen that is not UI text. Good Eye shows no level or shape name.
func localization_exempt() -> Array:
    return []


func _set_status(text_value: String, is_error: bool = false) -> void:
    status_label.text = text_value
    status_label.add_theme_color_override("font_color", ERROR if is_error else MUTED)
    status_label.add_theme_color_override("font_focus_color", ERROR if is_error else MUTED)
    status_label.add_theme_color_override("font_hover_pressed_color", ERROR if is_error else MUTED)


func _today_utc() -> String:
    var date: Dictionary = Time.get_date_dict_from_system(true)
    return "%04d-%02d-%02d" % [date["year"], date["month"], date["day"]]


func _random_seed() -> int:
    return _rng.randi_range(1, Model.MAX_SEED)


func _seed_from_browser_url() -> int:
    if not OS.has_feature("web"):
        return 0
    var query: Variant = JavaScriptBridge.eval("window.location.search", true)
    if typeof(query) != TYPE_STRING:
        return 0
    for component in str(query).trim_prefix("?").split("&"):
        var parts: PackedStringArray = component.split("=")
        if parts.size() != 2 or parts[0] != "seed" or not parts[1].is_valid_int():
            continue
        var candidate: int = int(parts[1])
        if candidate > 0 and candidate <= Model.MAX_SEED:
            return candidate
    return 0


func _label(value: String, font_size: int, color: Color = INK, centered: bool = false) -> Label:
    var label := Label.new()
    label.text = value
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_focus_color", color)
    label.add_theme_color_override("font_hover_pressed_color", color)
    if centered:
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    return label


func _button(text_value: String, callback: Callable, primary: bool = false) -> Button:
    var item := Button.new()
    item.text = text_value
    item.accessibility_name = tr(text_value)
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.focus_mode = Control.FOCUS_ALL
    item.add_theme_font_size_override("font_size", 16)
    item.add_theme_color_override("font_color", WHITE if primary else INK)
    item.add_theme_color_override("font_focus_color", WHITE if primary else INK)
    item.add_theme_color_override("font_hover_pressed_color", WHITE if primary else INK)
    item.add_theme_color_override("font_hover_color", WHITE if primary else INK)
    item.add_theme_color_override("font_pressed_color", WHITE if primary else INK)
    item.add_theme_color_override("font_disabled_color", MUTED)
    _style_button(item, primary)
    item.pressed.connect(motion.press.bind(item))
    item.pressed.connect(callback)
    return item


func _style_button(item: Button, primary: bool) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = ACCENT if primary else CREAM
    normal.set_corner_radius_all(14)
    normal.content_margin_left = 8.0
    normal.content_margin_right = 8.0
    normal.shadow_color = Color(INK, 0.18)
    normal.shadow_size = 3
    normal.shadow_offset = Vector2(0, 2)
    item.add_theme_stylebox_override("normal", normal)

    var hover: StyleBoxFlat = normal.duplicate()
    hover.bg_color = ACCENT_HOVER if primary else CREAM_HOVER
    item.add_theme_stylebox_override("hover", hover)

    # Pressed sits lower on the surface: no shadow, a deeper fill.
    var pressed: StyleBoxFlat = normal.duplicate()
    pressed.bg_color = ACCENT_HOVER if primary else CREAM_HOVER
    pressed.shadow_size = 0
    pressed.shadow_offset = Vector2.ZERO
    item.add_theme_stylebox_override("pressed", pressed)

    var disabled := StyleBoxFlat.new()
    disabled.bg_color = DISABLED
    disabled.set_corner_radius_all(14)
    item.add_theme_stylebox_override("disabled", disabled)

    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = INK
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(14)
    item.add_theme_stylebox_override("focus", focus)


## Mode tab: quiet text with no fill. The active mode has a 2 px ink outline; the others have none.
## The outline shows the active mode in grayscale too. Focus keeps the ring from _style_button.
func _style_tab(item: Button, active: bool) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color.TRANSPARENT
    normal.set_corner_radius_all(14)
    if active:
        normal.set_border_width_all(2)
        normal.border_color = INK
    item.add_theme_stylebox_override("normal", normal)
    var hover: StyleBoxFlat = normal.duplicate()
    hover.bg_color = CREAM_HOVER
    item.add_theme_stylebox_override("hover", hover)
    item.add_theme_stylebox_override("pressed", hover)
    for item_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
        item.add_theme_color_override(item_name, INK)


## Utility button: an outline of one size, 2 px ink border, transparent fill, ink text.
## Disabled drops the outline and keeps the label in muted ink (contrast 5.6:1 on the paper).
func _style_outline(item: Button) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color.TRANSPARENT
    normal.set_corner_radius_all(14)
    normal.set_border_width_all(2)
    normal.border_color = INK
    item.add_theme_stylebox_override("normal", normal)
    var hover: StyleBoxFlat = normal.duplicate()
    hover.bg_color = CREAM_HOVER
    item.add_theme_stylebox_override("hover", hover)
    item.add_theme_stylebox_override("pressed", hover)
    var disabled := StyleBoxFlat.new()
    disabled.bg_color = Color.TRANSPARENT
    disabled.set_corner_radius_all(14)
    item.add_theme_stylebox_override("disabled", disabled)


## Navigation button: quiet text with no fill and no outline. Disabled keeps the muted label.
func _style_quiet(item: Button) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color.TRANSPARENT
    normal.set_corner_radius_all(14)
    item.add_theme_stylebox_override("normal", normal)
    var hover: StyleBoxFlat = normal.duplicate()
    hover.bg_color = CREAM_HOVER
    item.add_theme_stylebox_override("hover", hover)
    item.add_theme_stylebox_override("pressed", hover)
    item.add_theme_stylebox_override("disabled", normal.duplicate())


func _row() -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    return row

## Button row that wraps onto a second line when the text is longer (QA Z4).
func _wrap_row() -> HFlowContainer:
    var row := HFlowContainer.new()
    row.add_theme_constant_override("h_separation", 8)
    row.add_theme_constant_override("v_separation", 8)
    return row


func _build_view() -> void:
    var background := ColorRect.new()
    background.color = PAPER
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var scroll := ScrollContainer.new()
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    (func() -> void: Feedback.attach_toggles(self)).call_deferred()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER

    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    margin.add_theme_constant_override("margin_left", 18)
    margin.add_theme_constant_override("margin_right", 18)
    margin.add_theme_constant_override("margin_top", 18)
    margin.add_theme_constant_override("margin_bottom", 26)
    scroll.add_child(margin)

    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)

    column.add_child(_label("GOOD EYE  /  A MATTER OF HALVES", 16, ACCENT))
    column.add_child(_label("How close to half?", 30))
    column.add_child(_label("Tap the shape to set the cut. Use Move and Turn to fine-tune it.", 16, MUTED))

    # One meta line above the board: level, chapter and the next badge goal (see _refresh).
    # chapter_label and journey_label keep their text for the checks, but are hidden: their
    # content is merged into round_label.
    round_label = _label("", 16, MUTED)
    column.add_child(round_label)
    chapter_label = _label("", 16, MUTED)
    chapter_label.visible = false
    column.add_child(chapter_label)
    journey_label = _label("", 16, MUTED)
    journey_label.visible = false
    column.add_child(journey_label)

    # Journey strip: one numbered cell per level. Cells are created once; _refresh_journey() restyles them.
    journey_strip = HBoxContainer.new()
    journey_strip.add_theme_constant_override("h_separation", 4)
    journey_strip.add_theme_constant_override("v_separation", 4)
    journey_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_child(journey_strip)
    for i in range(Factory.COUNT):
        journey_strip.add_child(JourneyCell.new())

    board = ShapeBoard.new()
    board.custom_minimum_size = Vector2(0, 320)
    board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    board.mouse_filter = Control.MOUSE_FILTER_STOP
    board.clip_contents = true
    board.accessibility_name = tr("Shape with adjustable dividing line")
    board.accessibility_description = tr("Tap on the board to place the cutting line. Move buttons shift it; Turn buttons rotate it. Practice provides a direction cue before you cut.")
    column.add_child(board)

    result_label = _label("", 24, INK, true)
    column.add_child(result_label)
    detail_label = _label("", 16, MUTED, true)
    column.add_child(detail_label)

    var fine_controls := _wrap_row()
    column.add_child(fine_controls)
    var move_back := _button("Move −", _move.bind(-0.03))
    move_back.accessibility_description = tr("Move the cut toward side B.")
    var turn_back := _button("Turn −", _rotate.bind(-10.0))
    turn_back.accessibility_description = tr("Rotate the cutting line ten degrees counterclockwise.")
    var turn_forward := _button("Turn +", _rotate.bind(10.0))
    turn_forward.accessibility_description = tr("Rotate the cutting line ten degrees clockwise.")
    var move_forward := _button("Move +", _move.bind(0.03))
    move_forward.accessibility_description = tr("Move the cut toward side A.")
    fine_controls.add_child(move_back)
    fine_controls.add_child(turn_back)
    fine_controls.add_child(turn_forward)
    fine_controls.add_child(move_forward)
    move_buttons = [move_back, move_forward]
    turn_buttons = [turn_back, turn_forward]

    # The one filled control before a cut: Cut shape.
    var primary_actions := _row()
    column.add_child(primary_actions)
    cut_button = _button("Cut shape", _cut_shape, true)
    cut_button.custom_minimum_size.y = 60
    primary_actions.add_child(cut_button)

    # Utility row: outline buttons of one size, Retry (the restart) always last.
    var secondary_actions := _wrap_row()
    column.add_child(secondary_actions)
    hint_button = _button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows which buttons to look at. Press again to make one Move or Turn for you. Hints are free and unlimited.")
    share_button = _button("Share challenge", _share_challenge)
    retry_button = _button("Retry shape", _retry_shape)
    for item in [hint_button, share_button, retry_button]:
        _style_outline(item)
        secondary_actions.add_child(item)

    status_label = _label("", 16, MUTED, true)
    column.add_child(status_label)
    board.aim_changed.connect(_update_aim_feedback)

    # Navigation: quiet text only, one row. Previous level is shown in Levels only.
    var nav_actions := _wrap_row()
    column.add_child(nav_actions)
    previous_button = _button("Previous level", _previous_level)
    next_button = _button("Next shape", _next_shape)
    for item in [previous_button, next_button]:
        _style_quiet(item)
        nav_actions.add_child(item)

    # Navigation: the daily line and the mode switch, quiet text below the actions.
    daily_status_label = _label("", 16, MUTED, true)
    column.add_child(daily_status_label)
    var modes := _wrap_row()
    modes.add_theme_constant_override("h_separation", 4)
    modes.add_theme_constant_override("v_separation", 4)
    column.add_child(modes)
    levels_button = _button("Levels", _switch_mode.bind("levels"))
    practice_button = _button("Practice", _switch_mode.bind("practice"))
    daily_button = _button("Daily five", _switch_mode.bind("daily"))
    for item in [levels_button, practice_button, daily_button]:
        item.custom_minimum_size.y = 48
        modes.add_child(item)

    reduce_motion_toggle = CheckButton.new()
    reduce_motion_toggle.text = "Reduce motion"
    reduce_motion_toggle.accessibility_name = tr("Reduce motion")
    reduce_motion_toggle.accessibility_description = tr("Turns off the small movements and the split animation. Results and controls are unchanged.")
    reduce_motion_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_motion_toggle.focus_mode = Control.FOCUS_ALL
    reduce_motion_toggle.add_theme_font_size_override("font_size", 16)
    reduce_motion_toggle.add_theme_color_override("font_color", INK)
    reduce_motion_toggle.add_theme_color_override("font_focus_color", INK)
    reduce_motion_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_motion_toggle.add_theme_color_override("font_hover_color", INK)
    reduce_motion_toggle.add_theme_color_override("font_pressed_color", INK)
    reduce_motion_toggle.toggled.connect(_on_reduce_motion_toggled)
    column.add_child(reduce_motion_toggle)
    _intro_controls = [levels_button, practice_button, daily_button, move_back, turn_back, turn_forward,
        move_forward, cut_button, next_button, previous_button, retry_button, share_button, hint_button]

    column.add_child(_label("Levels unlock in order, each with a target. Practice retries one shape. Daily Five saves the first cut. Keyboard: arrows + Enter.", 16, MUTED))


func _load_round() -> void:
    HintLog.reset_pending()
    if Model.is_levels(state):
        board.set_round(Factory.make_level(state["level_index"]))
    else:
        board.set_round(Factory.make(Model.current_seed(state)))
    if Model.revealed(state):
        var previous_cut: Array = Model.current_cut(state)
        board.angle_degrees = float(previous_cut[0])
        board.offset = float(previous_cut[1])
    elif state["mode"] == "daily":
        _restore_pending_line()
    board.revealed = Model.revealed(state)
    board.queue_redraw()
    _refresh()
    # Level load or restart: controls rise in reading order. The board is excluded so this
    # intro never fights the slide_swap used for Next shape.
    motion.stagger_in(_intro_controls)


func _refresh() -> void:
    var levels: bool = Model.is_levels(state)
    var daily: bool = state["mode"] == "daily"
    var practice: bool = state["mode"] == "practice"
    var finished: bool = Model.revealed(state)
    # Journey levels only: Practice and Daily Five have no chapter.
    var meta_parts: Array[String] = []
    if levels:
        chapter_label.text = Chapters.line(state["level_index"] + 1, Factory.COUNT)
        meta_parts.append(tr("LEVEL %d OF %d") % [state["level_index"] + 1, Factory.COUNT] + " · " + chapter_label.text)
    elif daily:
        meta_parts.append(tr("DAILY  •  ROUND %d OF %d  •  UTC %s") % [
            state["daily_index"] + 1, Model.DAILY_ROUNDS, state["daily_day"]])
    else:
        meta_parts.append("PRACTICE  •  TRY AS MANY SHAPES AS YOU LIKE")
    chapter_label.visible = false

    daily_status_label.text = Daily.status_text(state["daily_day"])
    var journey_parts: Array[String] = []
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if not str(line).is_empty():
            journey_parts.append(str(line))
    journey_label.text = "  •  ".join(journey_parts)
    if not journey_parts.is_empty():
        meta_parts.append(journey_label.text)
    # One meta line: level, chapter and badge goal, merged into round_label.
    round_label.text = "  •  ".join(meta_parts)
    _refresh_journey()

    _style_tab(levels_button, levels)
    _style_tab(practice_button, practice)
    _style_tab(daily_button, daily)

    cut_button.disabled = finished
    hint_button.disabled = finished
    if levels:
        next_button.disabled = not Model.can_advance(state)
        previous_button.disabled = not Model.can_go_back(state)
        retry_button.disabled = not finished
    else:
        next_button.disabled = not finished or (daily and Model.daily_complete(state))
        retry_button.disabled = daily or not finished
        previous_button.disabled = true
    previous_button.visible = levels
    share_button.visible = not levels
    if levels and Model.can_advance(state):
        next_button.text = tr("Next: %s") % Model.level_name(state["level_index"] + 1)
    else:
        next_button.text = tr("Next level") if levels else tr("Next shape")
    next_button.accessibility_name = next_button.text

    if not finished:
        if levels:
            detail_label.text = tr("Target: within %.1f points of an even split. The exact split appears after the cut.") % Model.current_target(state)
        else:
            detail_label.text = "The exact split appears after the cut."
        _update_aim_feedback()
        return

    var pct: float = Model.current_percent(state)
    var error: float = absf(50.0 - pct)
    result_label.text = tr("A  %.1f%%    /    B  %.1f%%") % [pct, 100.0 - pct]
    detail_label.text = tr("%.1f points off an even split") % error
    if levels:
        _refresh_level_result(error)
    elif daily and Model.daily_complete(state):
        var parts: Array = []
        var percents: Array = state["daily_percents"]
        for i in range(percents.size()):
            var part: float = float(percents[i])
            parts.append(tr("Round %d: %.1f / %.1f") % [i + 1, part, 100.0 - part])
        _set_status(tr("Daily five complete. %s. Come back tomorrow.") % " · ".join(parts))
    elif daily:
        _set_status("First attempt saved. Ready for the next shape?")
    else:
        _set_status("Try the same shape again, or move on.")
    var note: String = HintLog.solved_note(_hint_key())
    if not note.is_empty():
        status_label.text += " " + note


func _refresh_level_result(error: float) -> void:
    var index: int = state["level_index"]
    var target: float = Model.current_target(state)
    if error <= target:
        detail_label.text = tr("Inside the target of %.1f points") % target
        if index < Factory.COUNT - 1:
            _set_status(tr("Inside the target. Level %d, %s, is now open.") % [index + 2, Model.level_name(index + 1)])
        else:
            _set_status(tr("Inside the target. That was the last level. All %d are open.") % Factory.COUNT)
    else:
        detail_label.text = tr("%.1f points outside the target of %.1f") % [error - target, target]
        if Model.level_passed(state, index):
            _set_status("This split is outside the target. The level stays open, so you can retry or move on.")
        else:
            _set_status(tr("Outside the target of %.1f points. Retry the shape to move on.") % target, true)
    var best: float = Model.level_best_error(state, index)
    if best >= 0.0:
        detail_label.text += "  •  " + tr("Best so far: %.1f points") % best
    if Model.level_passed(state, index) and Chapters.is_last_in_chapter(index + 1, Factory.COUNT):
        status_label.text += " " + tr("Chapter complete: %s.") % Chapters.name_of(index + 1)


## Restyles the journey strip cells. Glyphs fall back to ASCII when the default font lacks them.
func _refresh_journey() -> void:
    if journey_strip == null:
        return
    journey_strip.visible = Model.is_levels(state)
    if not journey_strip.visible:
        return
    var marks: Array = Model.journey_marks(state)
    var cells: Array = journey_strip.get_children()
    # Only the current chapter's boards, so the strip stays one row and the board stays on the
    # first screen (QA checklist H1: the first tap is a move on a real board).
    var first: int = int(int(state["level_index"]) / Chapters.SIZE) * Chapters.SIZE
    for i in range(cells.size()):
        var cell = cells[i]
        cell.visible = i >= first and i < first + Chapters.SIZE
        var number: int = i + 1
        var mark: String = str(marks[i])
        var spoken: String = ""
        match mark:
            "passed":
                spoken = tr("Level %d, done") % number
            "current":
                spoken = tr("Level %d, current") % number
            "open":
                spoken = tr("Level %d, open") % number
            _:
                spoken = tr("Level %d, locked") % number
        cell.set_level(number, mark, spoken)


func _update_aim_feedback() -> void:
    if status_label == null or state.is_empty() or Model.revealed(state):
        return
    # The headline claims a ready cut only when the line really crosses the shape (the game's own geometry).
    var calculation: Dictionary = board.measure()
    var crossing: bool = bool(calculation.get("valid", false))
    result_label.text = tr("Your cut is ready") if crossing else tr("Move the line across the shape.")
    if state["mode"] == "daily" or Model.is_levels(state):
        # Blind first cut: no rule restated under the board (the rule sits in the subtitle and Target line).
        _set_status("")
        return
    if not crossing:
        _set_status("Keep the line crossing the shape.", true)
        return

    var percent_a: float = float(calculation["percent_a"])
    var error: float = absf(50.0 - percent_a)
    if error <= 2.0:
        _set_status("Almost even. Cut when you're ready.")
    elif percent_a > 50.0:
        _set_status("A side is larger. Try Move + to bring it closer to half.")
    else:
        _set_status("B side is larger. Try Move − to bring it closer to half.")


func _cut_shape() -> void:
    if Model.revealed(state):
        return
    var calculation: Dictionary = board.measure()
    if not calculation.get("valid", false):
        _set_status("Move the line so it crosses the shape and try again.", true)
        motion.shake(board)
        return
    var was_passed: bool = Model.is_levels(state) and Model.level_passed(state, state["level_index"])
    if Model.record_cut(state, float(calculation["percent_a"]), board.angle_degrees, board.offset):
        board.revealed = true
        board.reveal_split(0.0 if motion.reduced_motion else Motion.SWEEP_MS / 1000.0)
        board.queue_redraw()
        var error: float = absf(50.0 - float(calculation["percent_a"]))
        var first_pass: bool = Model.is_levels(state) and not was_passed and Model.level_passed(state, state["level_index"])
        # Celebrate a first pass of a level, or a near-perfect cut (eye score 98+), never every result.
        if first_pass or error <= 1.0:
            motion.celebrate(self, board.get_global_rect().get_center(), [ACCENT, SUCCESS, PAPER])
        _persist()
        var milestone: String = _record_solve_rewards()
        _refresh()
        if not milestone.is_empty():
            status_label.text += " " + milestone


## A journey level passed counts as a solved board. A daily set counts as solved once all
## five first attempts are scored. Both are recorded once; the returned line (if any) is a
## new badge message for the solve.
func _record_solve_rewards() -> String:
    if Model.is_levels(state) and Model.level_passed(state, state["level_index"]):
        return Milestones.record(str(state["level_index"]), Factory.COUNT)
    if state["mode"] == "daily" and Model.daily_complete(state):
        Daily.record_solve(state["daily_day"])
    return ""


func _move(amount: float) -> void:
    var before: float = board.offset
    board.move_line(amount)
    if board.offset != before:
        motion.pop(board, 0.4)
        _save_pending_line_if_daily()


func _rotate(degrees: float) -> void:
    var before: float = board.angle_degrees
    board.rotate_line(degrees)
    if board.angle_degrees != before:
        motion.pop(board, 0.4)
        _save_pending_line_if_daily()


## Daily Five keeps its scored cuts in the save. The line placed for the current round but not
## yet cut lives in the shared daily-board file, with its round index and shape seed.
func _save_pending_line_if_daily() -> void:
    if state["mode"] == "daily" and not Model.revealed(state):
        _save_pending_line(true)


func _save_pending_line(open: bool) -> void:
    DailyBoard.save(state["daily_day"], open, {
        "daily_index": state["daily_index"],
        "seed": Model.current_seed(state),
        "angle": board.angle_degrees,
        "offset": board.offset,
    })


func _restore_pending_line() -> void:
    var raw: Dictionary = DailyBoard.state_for(state["daily_day"])
    var line: Array = Model.pending_line(raw, state["daily_index"], Model.current_seed(state))
    if line.is_empty():
        return
    board.angle_degrees = float(line[0])
    board.offset = float(line[1])


func _switch_mode(mode: String) -> void:
    if state["mode"] == "daily" and mode != "daily":
        _save_pending_line(false)
    Model.switch_mode(state, mode, _today_utc())
    _persist()
    _load_round()
    if state["mode"] == "daily":
        _save_pending_line(true)


func _next_shape() -> void:
    if Model.advance(state, _random_seed()):
        _persist()
        _load_round()
        motion.slide_swap(board, 1)


func _previous_level() -> void:
    if Model.level_previous(state):
        _persist()
        _load_round()
        motion.slide_swap(board, -1)


func _retry_shape() -> void:
    if Model.retry(state):
        _persist()
        _load_round()


func _persist() -> void:
    if not Save.write(state):
        push_warning("Good Eye progress could not be saved. The current round stays playable.")


func _share_challenge() -> void:
    var seed: int = Model.current_seed(state)
    var message: String = tr("Good Eye — can you split this shape more evenly? Challenge %d") % seed
    if OS.has_feature("web"):
        var origin: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(origin) == TYPE_STRING and str(origin).begins_with("http"):
            message += "\n" + str(origin) + "?seed=" + str(seed)
    DisplayServer.clipboard_set(message)
    status_label.text = "Challenge text prepared for sharing. Clipboard access depends on your browser."


## One key per shape: each Levels level, each Daily round (per UTC day) and each Practice seed.
func _hint_key() -> String:
    if Model.is_levels(state):
        return "level-%d" % (state["level_index"] + 1)
    if state["mode"] == "daily":
        return "daily-%s-%d" % [state["daily_day"], state["daily_index"] + 1]
    return "practice-%d" % Model.current_seed(state)


## First press points at the buttons for the next step (nudge). Second press on the same
## line makes that one Move or Turn through the normal handlers (reveal). See scripts/hints.gd.
func _hint() -> void:
    if board == null or Model.revealed(state):
        return
    var hint: Dictionary = Hints.next_hint(board.shape, board.angle_degrees, board.offset)
    var fingerprint: String = "%s|%s" % [str(board.angle_degrees), str(board.offset)]
    var action: String = HintLog.step(_hint_key(), fingerprint, hint)
    if action == "reveal":
        var pressed: Button = _press_step(hint["step"])
        pressed.grab_focus()
        motion.pulse(pressed, 0.08)
        Feedback.play("tap", self)
        _set_status(str(hint["reveal_text"]))
        return
    if action == "nudge":
        for control in _group_buttons(str(hint["group"])):
            motion.pulse(control, 0.08)
        Feedback.play("tap", self)
    _set_status(str(hint["text"]))


## Performs one press through the same handler the matching button calls.
## Returns the button that stands for that press, so it can take focus.
func _press_step(step: Dictionary) -> Button:
    var amount: float = float(step["amount"])
    var index: int = 1 if amount > 0.0 else 0
    if step["kind"] == "turn":
        _rotate(amount)
        return turn_buttons[index]
    _move(amount)
    return move_buttons[index]


func _group_buttons(group: String) -> Array:
    return move_buttons if group == "move" else turn_buttons


func _unhandled_key_input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    match event.keycode:
        KEY_LEFT:
            _rotate(-10.0)
        KEY_RIGHT:
            _rotate(10.0)
        KEY_UP:
            _move(-0.03)
        KEY_DOWN:
            _move(0.03)
        KEY_ENTER, KEY_KP_ENTER:
            _cut_shape()
        _:
            return
    get_viewport().set_input_as_handled()
