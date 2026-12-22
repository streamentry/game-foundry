extends Control
## Loop Lantern: exact single-loop Slitherlink, with four large side buttons.
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const LoopBoard = preload("res://scripts/loop_board.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Coach = preload("res://scripts/coach.gd")
const SETTINGS_PATH: String = "user://settings.json"

## Tokens (see DESIGN.md). Plum ground, gold accent, matching icon.png.
const BG = Color("#2A0039")
const SURFACE = Color("#3B1450")
const SURFACE_ALT = Color("#4D2366")
const INK = Color("#F7EFDC")
const INK_MUTED = Color("#C9B3DE")
const INK_DISABLED = Color("#9A84B0")
const ACCENT = Color("#FDD241")
const ACCENT_HOVER = Color("#FFE68A")
const ACCENT_PRESSED = Color("#E0B530")
const ACCENT_INK = Color("#2A0039")
const ERROR = Color("#FF9A8A")
const SUCCESS = Color("#9BE7B5")

var state: Dictionary = {}
var level: Dictionary = {}
var history: Array = []
var selected: int = 0
var board
var heading: Label
var chapter_label: Label
var feedback: Label
var progress_label: Label
var undo_button: Button
var hint_button: Button
var next_button: Button
var prev_button: Button
var reduce_motion_toggle: CheckButton
var side_buttons: Array = []
## The saved journey while a daily board is open (empty otherwise). The journey is
## never written while a daily board is open, so the daily board cannot move it.
var journey_state: Dictionary = {}
## Milestone line for the latest journey solve, shown with the solve message.
var solve_note: String = ""
## First-loop coach above the board (hidden once done, on other boards, and daily).
var coach_step: int = 3
var coach_kicker: Label
var coach_label: Label
var help_label: Label
var daily_button: Button
var daily_label: Label
var motion := Motion.new()

func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    var linked: int = _query_level()
    if linked >= 0:
        Progress.set_level(state, linked)
    _set_reduced_motion(_load_reduced_motion(), false)
    # Players who already solved a board (an upgrade) never see the beginner coach.
    coach_step = Coach.DONE if Coach.load_done() or int(state["unlocked"]) > 1 else 0
    _build_ui()
    _load_level()
    if DailyBoard.was_open(Daily.today()):
        _toggle_daily()   # the player closed the app mid-daily: come back to it
    # Intro: board and the four side buttons rise in reading order.
    var intro: Array = [board]
    intro.append_array(side_buttons)
    motion.stagger_in(intro)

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
    item.add_theme_color_override("font_focus_color", color)
    item.add_theme_color_override("font_hover_pressed_color", color)
    return item

## Control hierarchy: the board is the primary input and nothing below it is filled. Undo is the
## one tonal button; Restart and Hint are outlined; the side segments are one quiet segmented
## control; navigation is quiet text.
const TONAL_HOVER = Color("#5C2F7A")
const STYLE_TONAL: String = "tonal"
const STYLE_SECONDARY: String = "secondary"
const STYLE_SEGMENT: String = "segment"
const STYLE_NAV: String = "nav"

func _box(fill: Color, edge: Color, edge_px: int, shadow: bool = false) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.border_color = edge
    box.set_border_width_all(edge_px)
    box.set_corner_radius_all(14)
    if shadow:
        box.shadow_size = 4
        box.shadow_color = Color(0, 0, 0, 0.35)
        box.shadow_offset = Vector2(0, 2)
    return box

func _button(message: String, callback: Callable, style: String = STYLE_SECONDARY) -> Button:
    var item := Button.new()
    item.text = message
    item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item.accessibility_name = message
    item.custom_minimum_size = Vector2(0, 54)
    item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    item.add_theme_font_size_override("font_size", 16)
    var normal := _box(Color.TRANSPARENT, INK, 2)
    var hover := _box(SURFACE, INK, 2)
    var pressed := _box(SURFACE_ALT, INK, 2)
    var disabled := _box(Color.TRANSPARENT, INK_MUTED, 2)
    var text_color: Color = INK
    var hover_text: Color = INK
    var disabled_text: Color = INK_MUTED
    if style == STYLE_TONAL:
        normal = _box(SURFACE_ALT, INK, 1)
        hover = _box(TONAL_HOVER, INK, 1)
        pressed = _box(SURFACE_ALT, INK, 1)
        disabled = _box(SURFACE_ALT, INK_MUTED, 1)
    elif style == STYLE_SEGMENT:
        # Outline segment: no fill at rest. The side states are set by _style_side.
        normal = _box(Color.TRANSPARENT, INK_MUTED, 1)
        hover = _box(SURFACE, INK_MUTED, 1)
        pressed = _box(SURFACE_ALT, INK_MUTED, 1)
        disabled = _box(Color.TRANSPARENT, INK_MUTED, 1)
    elif style == STYLE_NAV:
        normal = _box(Color.TRANSPARENT, Color.TRANSPARENT, 0)
        hover = _box(SURFACE, Color.TRANSPARENT, 0)
        pressed = _box(SURFACE_ALT, Color.TRANSPARENT, 0)
        disabled = _box(Color.TRANSPARENT, Color.TRANSPARENT, 0)
        text_color = INK_MUTED
        disabled_text = INK_DISABLED
        # Shrink to the label so the quiet links share one centred row; keep single-line so they never collapse narrow.
        item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        item.autowrap_mode = TextServer.AUTOWRAP_OFF
        for box in [normal, hover, pressed, disabled]:
            box.content_margin_left = 12
            box.content_margin_right = 12
    item.add_theme_stylebox_override("normal", normal)
    item.add_theme_stylebox_override("hover", hover)
    item.add_theme_stylebox_override("pressed", pressed)
    item.add_theme_stylebox_override("disabled", disabled)
    # Muted text is used at rest only; hover, pressed and focus use full ink for contrast on the fills.
    item.add_theme_color_override("font_color", text_color)
    item.add_theme_color_override("font_hover_color", hover_text)
    item.add_theme_color_override("font_pressed_color", hover_text)
    item.add_theme_color_override("font_focus_color", hover_text)
    item.add_theme_color_override("font_disabled_color", disabled_text)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = ACCENT
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(14)
    item.add_theme_stylebox_override("focus", focus)
    item.pressed.connect(callback)
    return item

## One outline segmented control: the four side segments share one thin outline with no fill at
## rest; only the outer corners are rounded, so the row reads as a single quiet control.
func _side_button(message: String, callback: Callable, first: bool, last: bool) -> Button:
    var item := _button(message, callback, STYLE_SEGMENT)
    item.set_meta("first", first)
    item.set_meta("last", last)
    _style_side(item, false)
    return item

## A side drawn on the selected square has a 3 px ink edge and bold text, so its state shows
## by weight and shape, not by fill or colour alone.
func _style_side(item: Button, drawn: bool) -> void:
    var first: bool = item.get_meta("first")
    var last: bool = item.get_meta("last")
    var edge: Color = INK if drawn else INK_MUTED
    var edge_px: int = 3 if drawn else 1
    for mode in ["normal", "hover", "pressed", "disabled"]:
        var fill: Color = Color.TRANSPARENT
        if mode == "hover":
            fill = SURFACE
        elif mode == "pressed":
            fill = SURFACE_ALT
        var box := _box(fill, edge, edge_px)
        box.set_corner_radius_all(0)
        box.corner_radius_top_left = 14 if first else 0
        box.corner_radius_bottom_left = 14 if first else 0
        box.corner_radius_top_right = 14 if last else 0
        box.corner_radius_bottom_right = 14 if last else 0
        item.add_theme_stylebox_override(mode, box)
    if drawn:
        var bold := FontVariation.new()
        bold.base_font = item.get_theme_font("font")
        bold.variation_embolden = 0.6
        item.add_theme_font_override("font", bold)
    else:
        item.remove_theme_font_override("font")

## The four side segments show the state of the selected square's sides.
func _refresh_sides() -> void:
    var borders: Array = Rules.cell_edges(level, selected)
    for side in range(side_buttons.size()):
        var index: int = int(borders[side]) if side < borders.size() else -1
        var drawn: bool = index >= 0 and int(state["entries"][index]) == 1
        var item: Button = side_buttons[side]
        _style_side(item, drawn)
        item.accessibility_description = tr("Drawn on this square") if drawn else tr("Not drawn on this square")

func _row() -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    return row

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
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(margin)
    for setting in [["margin_left", 17], ["margin_right", 17], ["margin_top", 23], ["margin_bottom", 24]]:
        margin.add_theme_constant_override(setting[0], setting[1])
    var column := VBoxContainer.new()
    margin.add_child(column)
    column.add_theme_constant_override("separation", 12)
    column.add_child(_label(tr("LOOP LANTERN  /  FIND THE WAY AROUND"), 16, ACCENT))
    column.add_child(_label(tr("One line. One complete loop."), 27))
    column.add_child(_label(tr("Tap a square, then a side to draw or erase it. A number says how many of that square's four sides belong to the loop. Draw one closed line that never branches."), 16))
    heading = _label("", 16)
    column.add_child(heading)
    # One muted meta line: the chapter, then the badges and next goal.
    chapter_label = _label("", 16, INK_MUTED)
    column.add_child(chapter_label)
    coach_kicker = _label("", 16, ACCENT)
    column.add_child(coach_kicker)
    coach_label = _label("", 16, INK)
    column.add_child(coach_label)
    board = LoopBoard.new()
    if "reduced_motion" in board:
        board.reduced_motion = motion.reduced_motion
    board.custom_minimum_size = Vector2(0, 345)
    board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    board.mouse_filter = Control.MOUSE_FILTER_STOP
    board.accessibility_name = tr("Loop drawing with marked edges")
    board.cell_chosen.connect(_select_cell)
    column.add_child(board)
    progress_label = _label("", 16)
    column.add_child(progress_label)
    feedback = _label("", 16)
    column.add_child(feedback)
    var controls := HBoxContainer.new()
    controls.add_theme_constant_override("separation", 0)
    var sides := ["Top", "Right", "Bottom", "Left"]
    for index in range(sides.size()):
        var side := _side_button(tr(sides[index]), _toggle.bind(index), index == 0, index == sides.size() - 1)
        side_buttons.append(side)
        controls.add_child(side)
    column.add_child(controls)
    var actions := _row()
    # Order: Undo (the one tonal button), Hint, then Restart last.
    undo_button = _button(tr("Undo"), _undo, STYLE_TONAL)
    actions.add_child(undo_button)
    hint_button = _button(tr("Hint"), _hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to draw one side.")
    actions.add_child(hint_button)
    actions.add_child(_button(tr("Restart"), _restart))
    column.add_child(actions)
    # One quiet navigation row: Previous, Next loop, Today's board.
    var nav := HFlowContainer.new()
    nav.alignment = FlowContainer.ALIGNMENT_CENTER
    nav.add_theme_constant_override("h_separation", 4)
    nav.add_theme_constant_override("v_separation", 4)
    column.add_child(nav)
    prev_button = _button(tr("Previous"), _previous, STYLE_NAV)
    next_button = _button(tr("Next loop"), _next, STYLE_NAV)
    nav.add_child(prev_button)
    nav.add_child(next_button)
    daily_button = _button(tr("Today's board"), _toggle_daily, STYLE_NAV)
    daily_button.accessibility_description = tr("Plays the same board as everyone today. Does not change your progress.")
    nav.add_child(daily_button)
    daily_label = _label("", 16, INK_MUTED)
    column.add_child(daily_label)
    var copy_btn := _button(tr("Copy this challenge"), _share, STYLE_NAV)
    copy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    copy_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(copy_btn)
    reduce_motion_toggle = CheckButton.new()
    reduce_motion_toggle.text = tr("Reduce motion")
    reduce_motion_toggle.accessibility_name = tr("Reduce motion")
    reduce_motion_toggle.custom_minimum_size = Vector2(0, 48)
    reduce_motion_toggle.add_theme_font_size_override("font_size", 16)
    reduce_motion_toggle.add_theme_color_override("font_color", INK)
    reduce_motion_toggle.add_theme_color_override("font_hover_pressed_color", INK)
    reduce_motion_toggle.add_theme_color_override("font_hover_color", ACCENT_HOVER)
    reduce_motion_toggle.add_theme_color_override("font_pressed_color", INK)
    reduce_motion_toggle.add_theme_color_override("font_focus_color", INK)
    reduce_motion_toggle.button_pressed = motion.reduced_motion
    reduce_motion_toggle.toggled.connect(_set_reduced_motion)
    column.add_child(reduce_motion_toggle)
    help_label = _label(tr("A 0 means no sides. A blank square has no clue. A loop must be one connected circuit; two smaller loops cannot win."), 16, INK_MUTED)
    column.add_child(help_label)

func _load_level() -> void:
    level = Factory.make(int(state["level"]))
    selected = 0
    history.clear()
    solve_note = ""
    var cells: int = Rules.cell_count(level)
    board.accessibility_name = tr("Loop drawing with %d squares and marked edges. Choose a square, then a side.") % cells
    HintLog.reset_pending()
    _refresh()

func _select_cell(index: int) -> void:
    selected = clampi(index, 0, Rules.cell_count(level) - 1)
    _refresh()
    _coach_event("select")
    motion.press(board.cursor)

func _toggle(side: int) -> void:
    var borders: Array = Rules.cell_edges(level, selected)
    if side < 0 or side >= borders.size():
        return
    var index: int = int(borders[side])
    if index < 0:
        return
    _set_entry(index, 1 - int(state["entries"][index]))

## Sets one side to `next` through the same history, save and motion path a tap
## uses, so a Hint reveal can be undone like any other move.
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
    _save()
    _refresh()
    _coach_event("draw")
    if not was_solved and Rules.complete(level, state["entries"]):
        _coach_event("solved")
    var now_solved: bool = Rules.complete(level, state["entries"])
    if now_solved and not was_solved:
        motion.celebrate(self, board.get_global_rect().get_center(), [ACCENT, SUCCESS, SURFACE])
    elif _is_conflict():
        motion.shake(board)
    else:
        motion.pop(board.cursor)

## First press points at a wrong side or the clue to look at; second press draws one
## side of the solution through _set_entry.
func _hint() -> void:
    var index: int = int(state["level"])
    var hint: Dictionary = Hints.next_hint(level, state["entries"], Factory.reference_edges(index))
    var action: String = HintLog.step(_level_key(), str(state["entries"]), hint)
    if action == "reveal":
        _select_cell(int(hint["focus"]))
        _set_entry(int(hint["cells"][0]), int(hint["value"]))
        if not Rules.complete(level, state["entries"]):
            feedback.text = str(hint["reveal_text"])
        return
    if int(hint["focus"]) >= 0:
        _select_cell(int(hint["focus"]))
        motion.pulse(board.cursor, 0.08)
    feedback.text = str(hint["text"])
    if action != "none":
        Feedback.play("tap", self)

## Rule conflicts that Rules.status reports; the text cue stays, this adds motion.
func _is_conflict() -> bool:
    return Rules.conflict(level, state["entries"])

## Advances the first-loop coach on a real move; saves the done flag once finished.
func _coach_event(event: String) -> void:
    if coach_step >= Coach.DONE or _in_daily() or int(state["level"]) != 0:
        return
    var next_step: int = Coach.advance(coach_step, event)
    if next_step != coach_step:
        coach_step = next_step
        if coach_step >= Coach.DONE:
            Coach.save_done()
        _refresh_coach()

## Shows the current coach step only on the first journey board, outside daily play.
func _refresh_coach() -> void:
    if coach_label == null:
        return
    var show_coach: bool = coach_step < Coach.DONE and not _in_daily() and int(state["level"]) == 0
    coach_kicker.visible = show_coach
    coach_label.visible = show_coach
    coach_kicker.text = Coach.kicker(coach_step) if show_coach else ""
    coach_label.text = Coach.text(coach_step) if show_coach else ""

func _set_reduced_motion(on: bool, save: bool = true) -> void:
    motion.reduced_motion = on
    if board != null and "reduced_motion" in board:
        board.reduced_motion = on
    if reduce_motion_toggle != null and reduce_motion_toggle.button_pressed != on:
        reduce_motion_toggle.set_pressed_no_signal(on)
    if save:
        _save_settings()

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
    return typeof(value) == TYPE_BOOL and bool(value)

func _save_settings() -> void:
    var temporary: String = SETTINGS_PATH + ".tmp"
    var file := FileAccess.open(temporary, FileAccess.WRITE)
    if file == null:
        push_warning("Loop Lantern could not save settings.")
        return
    file.store_string(JSON.stringify({"reduced_motion": motion.reduced_motion}))
    file.flush()
    file.close()
    if DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
            ProjectSettings.globalize_path(SETTINGS_PATH)) != OK:
        push_warning("Loop Lantern could not save settings.")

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
    _restore_daily(index)
    DailyBoard.save(Daily.today(), true, state)
    _load_level()

## Resumes today's saved entries when they are valid and for this board. The journey's
## unlocked count stays as it is; anything else starts the board fresh.
func _restore_daily(index: int) -> void:
    var saved: Dictionary = DailyBoard.state_for(Daily.today())
    if saved.is_empty() or int(saved.get("level", -1)) != index:
        return
    var checked: Dictionary = Progress.validated(saved)
    if int(checked["level"]) == index:
        state["entries"] = checked["entries"]

func _leave_daily() -> void:
    DailyBoard.save(Daily.today(), false, state)
    state = journey_state
    journey_state = {}
    _load_level()

func _undo() -> void:
    if history.is_empty():
        return
    state["entries"] = history.pop_back()
    _save()
    _refresh()

## Restart clears the drawing, but it is one undoable step: the cleared drawing goes
## onto history. A board that is already blank adds no step.
func _restart() -> void:
    HintLog.reset_pending()
    var blank: Array = Rules.blank(level)
    if state["entries"] != blank:
        history.append(state["entries"].duplicate())
        if history.size() > 64:
            history.pop_front()
        state["entries"] = blank
    _save()
    _refresh()
    motion.stagger_in([board])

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

func _refresh() -> void:
    if _in_daily():
        heading.text = tr("TODAY'S BOARD  •  %s") % str(level["name"])
    else:
        heading.text = tr("LOOP %d OF %d  •  %s") % [
            int(state["level"]) + 1, Factory.COUNT, level["name"]]
    _refresh_chapter()
    # The help line explains the clue rules once, on the first journey board only.
    help_label.visible = not _in_daily() and int(state["level"]) == 0
    _refresh_daily()
    board.show_level(level, state["entries"], selected)
    _refresh_sides()
    var total: int = 0
    for entry in state["entries"]:
        total += int(entry)
    var n: int = Rules.size_of(level)
    progress_label.text = (tr("%d line segment") if total == 1 else tr("%d line segments")) % total
    # Coordinates are for screen readers only; the screen shows no row or column numbers.
    board.accessibility_description = tr("Selected: row %d, column %d") % [int(selected / n) + 1, selected % n + 1]
    var solved: bool = Rules.complete(level, state["entries"])
    feedback.text = Rules.status(level, state["entries"])
    var key: String = _level_key()
    if solved and HintLog.used(key) > 0:
        feedback.text += " " + HintLog.solved_note(key)
    if solved and solve_note != "":
        feedback.text += " " + solve_note
    hint_button.disabled = solved
    undo_button.disabled = history.is_empty()
    next_button.disabled = _in_daily() or not Progress.can_advance(state)
    prev_button.disabled = _in_daily() or int(state["level"]) == 0
    _refresh_coach()

## The meta line: the chapter (journey boards only), then badges earned and the next goal.
func _refresh_chapter() -> void:
    var parts: Array[String] = []
    if not _in_daily():
        parts.append(Chapters.line(int(state["level"]), Factory.COUNT))
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if line != "":
            parts.append(line)
    chapter_label.visible = true
    chapter_label.text = "  •  ".join(parts)

func _refresh_daily() -> void:
    var caption := tr("Back to my boards") if _in_daily() else tr("Today's board")
    daily_button.text = caption
    daily_button.accessibility_name = caption
    daily_label.text = Daily.status_text(Daily.today())

## Board content on screen that is not UI text: the board name, exempt from the translation check.
func localization_exempt() -> Array:
    return [str(level["name"])]

func _save() -> void:
    if _in_daily():
        DailyBoard.save(Daily.today(), true, state)
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning("Loop Lantern could not save progress.")

func _share() -> void:
    var message: String = tr("Loop Lantern: complete loop %d.") % (int(state["level"]) + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(int(state["level"]) + 1)
    DisplayServer.clipboard_set(message)
    feedback.text = tr("Challenge text prepared where clipboard access is allowed.")
