extends Control
## Independent playtest: one planned shot, visible physics, no ads or timer.

const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Factory = preload("res://scripts/board_factory.gd")
const Rules = preload("res://scripts/ray_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const ShotBoard = preload("res://scripts/shot_board.gd")
const Motion = preload("res://scripts/motion.gd")
const Settings = preload("res://scripts/settings.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Chapters = preload("res://scripts/chapters.gd")
const ShotLog = preload("res://scripts/shot_log.gd")
const BoardText = preload("res://scripts/board_text.gd")

# DESIGN.md section 2 tokens.
const PAPER = Color("#F7F2E8")        # bg
const SURFACE = Color("#FFFDF8")      # surface
const SURFACE_ALT = Color("#E9DFC8")  # surface_alt
const SURFACE_ALT_HOVER = Color("#D8CBAE")  # surface_alt_hover
const INK = Color("#1C2A47")          # ink
const MUTED = Color("#4F5878")        # ink_muted
const ACCENT = Color("#F2B45B")       # accent
const ACCENT_INK = Color("#14213D")   # accent_ink
const ACCENT_PRESSED = Color("#D99A3F")
const ACCENT_TEXT = Color("#8A5A14")   # amber for text on paper (5.3:1)
const SUCCESS = Color("#2E7A5A")      # success
const CORAL = Color("#E8674F")        # coral (celebration tile)
const FOCUS = Color("#1C2A47")        # focus
const MINT = Color("#8FD9B6")         # cleared target (celebration pieces)

var state: Dictionary = {}
var current: Dictionary = {}
var result: Dictionary = {}
var settings: Dictionary = {}
var motion := Motion.new()
var aim_buttons: Array = []
var board
var heading: Label
var status: Label
var detail: Label
var aim_label: Label
var fire_button: Button
var again_button: Button
var next_button: Button
var back_button: Button
var hint_button: Button
var daily_button: Button
var daily_label: Label
var meta_label: Label
var intro_label: Label
## Copy of the journey state while Today's board is open; empty otherwise.
var journey_state: Dictionary = {}
var milestone_line: String = ""
## Last shots on this board, newest last (not saved); see shot_log.gd.
var shot_log: Array = []
var shot_log_label: Label


func _ready() -> void:
    motion.watch_buttons(self)
    state = Progress.load_saved()
    settings = Settings.load_saved()
    motion.reduced_motion = bool(settings["reduced_motion"])
    var linked_level: int = _query_level()
    if linked_level >= 0:
        Progress.set_level(state, linked_level)
    _build_ui()
    _load_level()
    motion.stagger_in([board] + aim_buttons)
    # A player who closed the app mid-daily comes back to today's board (G7).
    if DailyBoard.was_open(Daily.today()):
        _enter_daily()


func _query_level() -> int:
    if not OS.has_feature("web"):
        return -1
    var query: Variant = JavaScriptBridge.eval("window.location.search", true)
    if typeof(query) != TYPE_STRING:
        return -1
    for component in str(query).trim_prefix("?").split("&"):
        var parts: PackedStringArray = component.split("=")
        if parts.size() == 2 and parts[0] == "level" and parts[1].is_valid_int():
            var number: int = int(parts[1])
            if number >= 1 and number <= Factory.COUNT:
                return number - 1
    return -1


func _text(value: String, font_size: int, color: Color, centered: bool = false) -> Label:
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


func _style(button: Button, primary: bool = false) -> void:
    # DESIGN.md section 5: 12 px corners; primary = accent fill, others = surface_alt.
    var normal := StyleBoxFlat.new()
    normal.bg_color = ACCENT if primary else SURFACE_ALT
    normal.set_corner_radius_all(12)
    normal.content_margin_left = 6
    normal.content_margin_right = 6
    button.add_theme_stylebox_override("normal", normal)
    var raised: StyleBoxFlat = normal.duplicate()
    raised.bg_color = ACCENT_PRESSED if primary else SURFACE_ALT_HOVER
    button.add_theme_stylebox_override("hover", raised)
    button.add_theme_stylebox_override("pressed", raised)
    var disabled: StyleBoxFlat = normal.duplicate()
    disabled.bg_color = SURFACE_ALT
    disabled.bg_color.a = 0.55
    button.add_theme_stylebox_override("disabled", disabled)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    button.add_theme_stylebox_override("focus", focus)
    button.add_theme_color_override("font_color", ACCENT_INK if primary else INK)
    button.add_theme_color_override("font_hover_color", ACCENT_INK if primary else INK)
    button.add_theme_color_override("font_pressed_color", ACCENT_INK if primary else INK)
    button.add_theme_color_override("font_focus_color", ACCENT_INK if primary else INK)
    button.add_theme_color_override("font_hover_pressed_color", ACCENT_INK if primary else INK)
    button.add_theme_color_override("font_disabled_color", MUTED)


func _button(value: String, callback: Callable, primary: bool = false) -> Button:
    var button := Button.new()
    button.text = value
    button.accessibility_name = tr(value)
    button.custom_minimum_size = Vector2(0, 54)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.focus_mode = Control.FOCUS_ALL
    button.add_theme_font_size_override("font_size", 16)
    _style(button, primary)
    button.pressed.connect(callback)
    # Every tap gets the small press dip; the state change is never delayed by it.
    button.pressed.connect(func() -> void: motion.press(button))
    return button


func _row() -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 9)
    return row


## Display face for the headline: a system sans in bold (DESIGN.md section 3, Title).
func _title(value: String) -> Label:
    var label := _text(value, 29, INK)
    var font := SystemFont.new()
    font.font_names = PackedStringArray(["Avenir Next", "Roboto", "sans-serif"]) # z4: not ui
    font.font_weight = 700
    label.add_theme_font_override("font", font)
    return label


## Flat, transparent control with a hover fill and a focus ring. Text colour stays ink.
func _quiet_style(button: Button, hover_fill: Color, radius: int, margin_left: int, margin_right: int) -> void:
    var clear := StyleBoxFlat.new()
    clear.bg_color = Color.TRANSPARENT
    clear.set_corner_radius_all(radius)
    clear.content_margin_left = margin_left
    clear.content_margin_right = margin_right
    var raised: StyleBoxFlat = clear.duplicate()
    raised.bg_color = hover_fill
    var focus: StyleBoxFlat = clear.duplicate()
    focus.border_color = FOCUS
    focus.set_border_width_all(3)
    button.add_theme_stylebox_override("normal", clear)
    button.add_theme_stylebox_override("hover", raised)
    button.add_theme_stylebox_override("pressed", raised)
    button.add_theme_stylebox_override("disabled", clear)
    button.add_theme_stylebox_override("focus", focus)
    for colour in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
        button.add_theme_color_override(colour, INK)
    button.add_theme_color_override("font_disabled_color", MUTED)


## Hint: a quiet text-style button, so it does not compete with the shot or the aim controls.
func _quiet_button(value: String, callback: Callable) -> Button:
    var button := _button(value, callback)
    button.custom_minimum_size.y = 48
    _quiet_style(button, SURFACE_ALT, 12, 6, 6)
    return button


func _divider() -> ColorRect:
    var line := ColorRect.new()
    var tone := MUTED
    tone.a = 0.35
    line.color = tone
    line.custom_minimum_size = Vector2(1, 0)
    line.size_flags_vertical = Control.SIZE_EXPAND_FILL
    line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return line


## A paired segmented control: Rotate (5 degrees) or Nudge (1 degree), left and right.
func _aim_group(turn: bool) -> VBoxContainer:
    var group := VBoxContainer.new()
    group.add_theme_constant_override("separation", 4)
    group.add_child(_text(tr("Rotate") if turn else tr("Nudge"), 16, MUTED))
    var track := PanelContainer.new()
    var fill := StyleBoxFlat.new()
    fill.bg_color = SURFACE_ALT
    fill.set_corner_radius_all(12)
    fill.set_content_margin_all(3)
    track.add_theme_stylebox_override("panel", fill)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 0)
    track.add_child(row)
    var step: float = 5.0 if turn else 1.0
    var names: Array = ["Rotate left", "Rotate right"] if turn else ["Nudge left", "Nudge right"]
    var deltas: Array = [-step, step]
    for i in range(2):
        if i == 1:
            row.add_child(_divider())
        row.add_child(_segment(names[i], deltas[i], turn))
    group.add_child(track)
    return group


func _segment(value: String, delta: float, turn: bool) -> Button:
    var button := Button.new()
    # The visible word is short; the screen-reader name keeps the full "Rotate left" form.
    button.text = tr("Left") if delta < 0.0 else tr("Right")
    button.accessibility_name = tr(value)
    var step_text: String = tr("Adjust the shot by %s degree") if absf(delta) == 1.0 \
        else tr("Adjust the shot by %s degrees")
    button.accessibility_description = step_text % str(delta)
    button.custom_minimum_size = Vector2(0, 54)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.focus_mode = Control.FOCUS_ALL
    button.add_theme_font_size_override("font_size", 16)
    # Left margin clears the drawn arrow; the right margin stays small so the text fits.
    _quiet_style(button, SURFACE, 9, 34, 6)
    button.set_meta("aim_step", delta)
    button.pressed.connect(_turn.bind(delta))
    button.pressed.connect(func() -> void: motion.press(button))
    # The arrow or chevron is drawn, not a font glyph, so it renders the same everywhere.
    var glyph := Control.new()
    glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
    glyph.anchor_top = 0.5
    glyph.anchor_bottom = 0.5
    glyph.offset_left = 10.0
    glyph.offset_right = 32.0
    glyph.offset_top = -11.0
    glyph.offset_bottom = 11.0
    button.add_child(glyph)
    glyph.draw.connect(_draw_glyph.bind(glyph, turn, delta))
    # Keep the drawn arrow just left of the centred word, not pinned to the button edge.
    button.resized.connect(_place_glyph.bind(button, glyph))
    aim_buttons.append(button)
    return button


func _place_glyph(button: Button, glyph: Control) -> void:
    var font: Font = button.get_theme_font("font")
    var size_px: int = button.get_theme_font_size("font_size")
    var text_width: float = font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
    # Content area: 34 px left margin (room for the arrow), 6 px right margin.
    var centre: float = (34.0 + button.size.x - 6.0) * 0.5
    var right: float = maxf(32.0, centre - text_width * 0.5 - 10.0)
    glyph.offset_left = right - 22.0
    glyph.offset_right = right


## Rotate:a 160-degree arc with its arrowhead on the side the aim moves to.
## Nudge: a small chevron pointing the same way.
func _draw_glyph(glyph: Control, turn: bool, delta: float) -> void:
    if turn:
        var centre := Vector2(11.0, 11.0)
        var radius := 8.0
        var start := deg_to_rad(200.0)
        var finish := deg_to_rad(340.0)
        glyph.draw_arc(centre, radius, start, finish, 32, INK, 2.5, true)
        var at := finish if delta > 0.0 else start
        var point := centre + radius * Vector2(cos(at), sin(at))
        var heading := Vector2(-sin(at), cos(at))
        if delta < 0.0:
            heading = -heading
        var tip := point + heading * 3.0
        var side := Vector2(-heading.y, heading.x) * 4.0
        var back := tip - heading * 6.0
        glyph.draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), INK)
    else:
        var points := PackedVector2Array([Vector2(14, 6), Vector2(8, 11), Vector2(14, 16)])
        if delta > 0.0:
            for i in range(points.size()):
                points[i].x = 22.0 - points[i].x
        glyph.draw_polyline(points, INK, 3.0, true)


func _motion_toggle() -> CheckButton:
    var toggle := CheckButton.new()
    toggle.text = "Reduce motion"
    toggle.accessibility_name = tr("Reduce motion")
    toggle.accessibility_description = tr("Turn off board animations and the celebration burst. Game state is unchanged.")
    toggle.custom_minimum_size = Vector2(0, 54)
    toggle.focus_mode = Control.FOCUS_ALL
    toggle.add_theme_font_size_override("font_size", 16)
    toggle.add_theme_color_override("font_color", INK)
    toggle.add_theme_color_override("font_hover_pressed_color", INK)
    toggle.add_theme_color_override("font_hover_color", INK)
    toggle.add_theme_color_override("font_pressed_color", INK)
    toggle.add_theme_color_override("font_focus_color", INK)
    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = FOCUS
    focus.set_border_width_all(3)
    focus.set_corner_radius_all(12)
    toggle.add_theme_stylebox_override("focus", focus)
    toggle.button_pressed = motion.reduced_motion
    toggle.toggled.connect(_set_reduced_motion)
    return toggle


func _set_reduced_motion(on: bool) -> void:
    motion.reduced_motion = on
    settings["reduced_motion"] = on
    if not Settings.save(settings):
        push_warning("Quiet Shot could not save the motion setting; it applies for this session only.")


func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = PAPER
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(bg)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var scroll := ScrollContainer.new()
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    (func() -> void: Feedback.attach_toggles(self)).call_deferred()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    add_child(scroll)

    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    margin.add_theme_constant_override("margin_left", 18)
    margin.add_theme_constant_override("margin_right", 18)
    margin.add_theme_constant_override("margin_top", 22)
    margin.add_theme_constant_override("margin_bottom", 24)
    scroll.add_child(margin)

    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)

    # Header: eyebrow, headline and lede form the app's opening block.
    var header := VBoxContainer.new()
    header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_theme_constant_override("separation", 6)
    column.add_child(header)
    header.add_child(_text("QUIET SHOT  /  MAKE ONE GOOD DECISION", 16, ACCENT_TEXT))
    header.add_child(_title("One shot. Clear them all."))
    intro_label = _text("", 16, MUTED)
    header.add_child(intro_label)

    # Board info: the board heading and one muted meta line (chapter, badges, next goal).
    var board_info := VBoxContainer.new()
    board_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    board_info.add_theme_constant_override("separation", 4)
    column.add_child(board_info)
    heading = _text("", 16, INK)
    board_info.add_child(heading)
    meta_label = _text("", 16, MUTED)
    board_info.add_child(meta_label)

    board = ShotBoard.new()
    board.custom_minimum_size = Vector2(0, 352)
    board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    board.mouse_filter = Control.MOUSE_FILTER_STOP
    board.clip_contents = true
    board.accessibility_name = tr("Ricochet puzzle with launch point, targets, and mirrors")
    board.accessibility_description = tr("Tap or drag to aim. Use the angle buttons for fine aim, then press Fire.")
    board.angle_changed.connect(_aim_changed)
    column.add_child(board)

    aim_label = _text("", 16, INK, true)
    column.add_child(aim_label)
    # The shot is the first action under the readout, so it is on the first screen.
    fire_button = _button("Fire once", _fire, true)
    fire_button.custom_minimum_size.y = 60
    column.add_child(fire_button)
    # Rotate (5 degrees) and Nudge (1 degree) are paired segmented controls. Each
    # segment is at least 54 px tall, so the group fits a phone even with Larger text.
    column.add_child(_aim_group(true))
    column.add_child(_aim_group(false))

    hint_button = _quiet_button("Hint", _hint)
    hint_button.accessibility_description = tr("First press shows which way to turn the aim. Press again to move the aim one step.")
    column.add_child(hint_button)

    status = _text("", 18, INK, true)
    column.add_child(status)
    detail = _text("", 16, MUTED, true)
    column.add_child(detail)
    shot_log_label = _text("", 16, MUTED, true)
    column.add_child(shot_log_label)

    again_button = _button("Adjust & retry", _retry)
    column.add_child(again_button)

    var travel := _row()
    back_button = _button("Previous", _previous)
    next_button = _button("Next board", _next)
    travel.add_child(back_button)
    travel.add_child(next_button)
    column.add_child(travel)
    daily_button = _button("Today's board", _toggle_daily)
    daily_button.accessibility_description = "Plays the same board as everyone today. Does not change your progress."
    column.add_child(daily_button)
    daily_label = _text("", 16, MUTED)
    column.add_child(daily_label)
    column.add_child(_button("Copy challenge", _copy_challenge))
    column.add_child(_motion_toggle())
    column.add_child(_text("Aim by tapping the board or using the four large adjustment buttons. You can retry as often as you want. Keyboard: ← / → and Enter.", 16, MUTED))


func _load_level() -> void:
    current = Factory.make(state["level"])
    result = {}
    milestone_line = ""
    shot_log = []
    HintLog.reset_pending()
    board.set_board(current, state["angle"])
    _refresh()


func _aim_changed(degrees: float) -> void:
    Progress.set_angle(state, degrees)
    aim_label.text = _aim_readout()
    board.accessibility_description = _board_description()


## Plain-words readout of the launch direction, for example "Aim: 34° up and to the right".
func _aim_readout() -> String:
    var angle: float = float(state["angle"])
    var vertical: String = tr("up") if angle < 0.0 else tr("down")
    var horizontal: String = tr("right") if cos(deg_to_rad(angle)) >= 0.0 else tr("left")
    return tr("Aim: %d° %s and to the %s") % [roundi(absf(angle)), vertical, horizontal]


## Screen-reader summary of the board, the aim and the last shot, then the aim hint.
func _board_description() -> String:
    return BoardText.describe(current, float(state["angle"]), result) + " " \
        + tr("Tap or drag to aim. Use the angle buttons for fine aim, then press Fire.")


func _turn(delta: float) -> void:
    if not result.is_empty():
        return
    _set_angle(float(state["angle"]) + delta)


## Every aim change, from a button, the keyboard or a hint, goes through here.
func _set_angle(degrees: float) -> void:
    Progress.set_angle(state, degrees)
    board.set_aim(float(state["angle"]))
    _save()
    _refresh()


func _aim_button(delta: float) -> Button:
    for button in aim_buttons:
        if is_equal_approx(float(button.get_meta("aim_step")), delta):
            return button
    return null


func _in_daily() -> bool:
    return not journey_state.is_empty()


## Hint and solve-note key: the journey board number, or today's daily key.
func _level_key() -> String:
    if _in_daily():
        return Daily.level_key(Daily.today())
    return str(int(state["level"]))


func _toggle_daily() -> void:
    if _in_daily():
        _leave_daily()
    else:
        _enter_daily()


## Plays today's shared board. The journey state is kept aside and never saved over.
func _enter_daily() -> void:
    journey_state = state.duplicate(true)
    state = Progress.fresh()
    Progress.set_level(state, Daily.index_for(Daily.today(), Factory.COUNT))
    _restore_daily_copy()
    DailyBoard.save(Daily.today(), true, state)
    _load_level()


## Today's aim and attempts saved when the app last closed (G7). Only for the same board, and
## only after the game's own validation; a saved board for another date is never used.
func _restore_daily_copy() -> void:
    var raw: Dictionary = DailyBoard.state_for(Daily.today())
    if raw.is_empty():
        return
    var checked: Dictionary = Progress.validated(raw)
    if int(checked["level"]) != int(state["level"]):
        return
    state["angle"] = checked["angle"]
    state["attempts"] = checked["attempts"]


func _leave_daily() -> void:
    DailyBoard.save(Daily.today(), false, state)
    state = journey_state.duplicate(true)
    journey_state = {}
    _load_level()


func _hint() -> void:
    if bool(result.get("won", false)):
        return
    if not result.is_empty():
        _retry()
    var index: int = int(state["level"])
    var hint: Dictionary = Hints.next_hint(current, float(state["angle"]), Factory.authored_angle(index))
    var action: String = HintLog.step(_level_key(), str(state["angle"]), hint)
    if action == "reveal":
        _set_angle(float(hint["value"]))
        status.text = str(hint["reveal_text"])
        motion.pulse(board, 0.04)
        return
    status.text = str(hint["text"])
    Feedback.play("tap", self)
    if action == "nudge":
        var button := _aim_button(float(hint["step"]))
        motion.pulse(button, 0.08)
        button.grab_focus()


func _fire() -> void:
    if not result.is_empty():
        return
    result = Rules.simulate(current, float(state["angle"]))
    shot_log = ShotLog.add(shot_log, float(state["angle"]), int(result["cleared"]), int(result["total"]))
    Progress.register_shot(state, bool(result["won"]))
    milestone_line = ""
    if bool(result["won"]):
        if _in_daily():
            Daily.record_solve(Daily.today())
        else:
            milestone_line = Milestones.record(str(int(state["level"])), Factory.COUNT)
    board.show_result(result)
    # Result is already final; motion only settles the board visually.
    motion.pop(board, 0.35)
    if bool(result["won"]):
        motion.celebrate(self, board.get_global_rect().get_center(), [ACCENT, SUCCESS, CORAL])
    _save()
    _refresh()


func _retry() -> void:
    if result.is_empty():
        return
    result = {}
    board.reset_result()
    _refresh()


func _next() -> void:
    if _in_daily() or not Progress.can_advance(state, bool(result.get("won", false))):
        return
    Progress.set_level(state, state["level"] + 1)
    _save()
    _load_level()
    motion.slide_swap(board, 1)


func _previous() -> void:
    if _in_daily() or state["level"] <= 0:
        return
    Progress.set_level(state, state["level"] - 1)
    _save()
    _load_level()
    motion.slide_swap(board, -1)


## Singular or plural solve line for a count, for example one mirror bounce or several.
func _count_phrase(count: int, singular: String, plural: String) -> String:
    return tr(singular) if count == 1 else tr(plural) % count


## Lede under the headline. The mirror sentence is shown only when this board has a mirror.
func _intro_text() -> String:
    var mirrors: Array = current.get("mirrors", [])
    var parts: Array[String] = [tr("Aim the ball through the round targets.")]
    if not mirrors.is_empty():
        parts.append(tr("Cream bars reflect it."))
    parts.append(tr("No timer."))
    return " ".join(parts)


func _refresh() -> void:
    var daily: bool = _in_daily()
    intro_label.text = _intro_text()
    board.accessibility_description = _board_description()
    shot_log_label.text = ShotLog.line(shot_log)
    shot_log_label.visible = not shot_log_label.text.is_empty()
    heading.text = tr("BOARD %d OF %d  •  %s") % [state["level"] + 1, Factory.COUNT, current["name"]]
    if daily:
        heading.text = tr("TODAY'S BOARD  •  %s") % current["name"]
    # One muted meta line: the chapter (journey only), then the badges and the next goal.
    var meta: Array[String] = []
    if not daily:
        meta.append(Chapters.line(int(state["level"]) + 1, Factory.COUNT))
    for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
        if not str(line).is_empty():
            meta.append(str(line))
    meta_label.text = "  •  ".join(meta)
    daily_button.text = "Back to my boards" if daily else "Today's board"
    daily_button.accessibility_name = tr(daily_button.text)
    daily_button.accessibility_description = tr("Returns to your place in the journey. Does not change your progress.") \
        if daily else tr("Plays the same board as everyone today. Does not change your progress.")
    daily_label.text = Daily.status_text(Daily.today())
    aim_label.text = _aim_readout()
    fire_button.disabled = not result.is_empty()
    again_button.disabled = result.is_empty()
    next_button.disabled = daily or not Progress.can_advance(state, bool(result.get("won", false)))
    back_button.disabled = daily or state["level"] <= 0
    hint_button.disabled = bool(result.get("won", false))

    if result.is_empty():
        status.text = "Plan your shot"
        detail.text = "The guide shows your launch direction, not the solution."
        return
    var cleared: int = int(result["cleared"])
    var total: int = int(result["total"])
    if result["won"]:
        status.text = tr("The target is cleared.") if total == 1 else tr("All %d targets cleared.") % total
        var note: String = HintLog.solved_note(_level_key())
        if not note.is_empty():
            status.text += " " + note
        if not milestone_line.is_empty():
            status.text += " " + milestone_line
        if not daily and Chapters.is_last_in_chapter(int(state["level"]) + 1, Factory.COUNT):
            status.text += " " + tr("Chapter complete: %s.") % Chapters.name_of(int(state["level"]) + 1)
        var bounces: int = int(result["reflections"])
        detail.text = tr("The ball passed through every target.") if bounces == 0 \
            else _count_phrase(bounces, "The ball bounced off 1 mirror and passed through every target.",
                "The ball bounced off %d mirrors and passed through every target.")
    else:
        status.text = tr("%d of 1 target cleared") % cleared if total == 1 else tr("%d of %d targets cleared") % [cleared, total]
        detail.text = "The amber line shows where the ball went. Adjust the angle and try again."


func _save() -> void:
    var saved: Dictionary = journey_state if _in_daily() else state
    if not Progress.save(saved):
        push_warning("Quiet Shot could not save its progress; play remains possible.")
    if _in_daily():
        DailyBoard.save(Daily.today(), true, state)


func _copy_challenge() -> void:
    var message: String = tr("Quiet Shot — can you clear every target on board %d?") % (state["level"] + 1)
    if OS.has_feature("web"):
        var base: Variant = JavaScriptBridge.eval("window.location.origin + window.location.pathname", true)
        if typeof(base) == TYPE_STRING and str(base).begins_with("http"):
            message += "\n" + str(base) + "?level=" + str(state["level"] + 1)
    DisplayServer.clipboard_set(message)
    detail.text = "Challenge text copied where clipboard access is allowed."


func _unhandled_key_input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    match event.keycode:
        KEY_LEFT:
            _turn(-1.0)
        KEY_RIGHT:
            _turn(1.0)
        KEY_ENTER, KEY_KP_ENTER:
            _fire()
        _:
            return
    get_viewport().set_input_as_handled()
