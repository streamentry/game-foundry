extends Control
## Note & Dissolve screens: Play, Menu, Sessions and Settings. Builds its UI in code
## (ui_builder.gd, palette.gd) and drives the pure rules. Thoughts only drift while the
## Play screen is showing and the app is in focus. On the Play screen everything needed
## to play (courtyard and the name grid) fits without scrolling; the page scrolls only
## when text is enlarged.

const Rules = preload("res://scripts/note_rules.gd")
const Catalog = preload("res://scripts/note_catalog.gd")
const Sessions = preload("res://scripts/sessions.gd")
const Progress = preload("res://scripts/progress.gd")
const Palette = preload("res://scripts/palette.gd")
const Copy = preload("res://scripts/copy.gd")
const Builder = preload("res://scripts/ui_builder.gd")
const Board = preload("res://scripts/courtyard_board.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const SAVE_EVERY: float = 2.0
const MARGIN: float = 8.0
const SEP: float = 6.0
const GRID_SEP: float = 6.0
const CELL_PAD: float = 28.0
const MIN_TARGET: float = 48.0
const BOARD_MIN: float = 240.0
const BOARD_MAX_PORTRAIT: float = 460.0
const BOARD_MAX_LANDSCAPE: float = 520.0
const MENU_WIDTH: float = 96.0
const FIRST_RUN_PAD: float = 12.0
const SESSION_BUTTON_SIZE: Vector2 = Vector2(88, 64)
const PUSH_TEXT: String = "Push away"
const HOLD_TEXT: String = "Hold on"
const NEXT_TEXT: String = "Next session"
const RESTART_TEXT: String = "Start again"

var progress: Dictionary = {}
var state: Dictionary = {}
var session_index: int = 0
var board: Board = null
var body: BoxContainer = null
var side: VBoxContainer = null
var grid: HFlowContainer = null
var grid_cells: Array = []
var message_label: Label = null
var toast: PanelContainer = null
## Seconds the message toast has been showing; it hides itself after TOAST_SECONDS
## so it never keeps covering the top of the courtyard.
var toast_age: float = 0.0
const TOAST_SECONDS: float = 3.0
var hint_label: Label = null
var session_label: Label = null
var howto_layer: Control = null
var howto_panel: PanelContainer = null
var menu_button: Button = null
var _frame: MarginContainer = null
var _content: Control = null
var action_button: Button = null
var label_buttons: Dictionary = {}
var select_progress: Label = null
var select_buttons: Array = []
var chapter_labels: Array = []
var pace_buttons: Dictionary = {}
var text_buttons: Dictionary = {}
var motion_button: Button = null
var contrast_button: Button = null
var settings_note: Label = null
var pages: Dictionary = {}
var page_name: String = ""
var text_scale: float = 1.0
var _action: String = "push"
var _scored: bool = false
var _save_timer: float = 0.0
var _suspended: bool = false


func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    progress = Progress.load_saved()
    theme = Palette.make_theme(bool(progress["settings"]["high_contrast"]))
    _build()
    get_viewport().size_changed.connect(_relayout)
    _frame.resized.connect(_relayout)
    _content.resized.connect(_relayout)
    apply_text_scale(Progress.TEXT_STEPS[int(progress["settings"]["text_step"])])
    howto_layer.visible = not bool(progress["settings"]["intro_seen"])
    _sync_overlays()
    var run: Dictionary = progress["run"]
    if run.is_empty():
        _start_session(clampi(int(progress["cleared"]), 0, Sessions.COUNT - 1))
    else:
        _resume(run)
    _show_page("play")


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST:
        _persist_run()
    elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        _suspended = true
        _persist_run()
    elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
        _suspended = false


func _process(delta: float) -> void:
    _age_toast(delta)
    if page_name != "play" or state.is_empty() or _suspended or howto_layer.visible:
        return
    advance(delta)
    _save_timer += delta
    if _save_timer >= SAVE_EVERY:
        _save_timer = 0.0
        _persist_run()


## Moves the session forward by delta seconds and redraws the screen.
func advance(delta: float) -> void:
    if Rules.step(state, delta):
        _check_end()
    refresh()


## Sets the rendered text size. Only changes the theme; settings are saved by the Settings page.
func apply_text_scale(scale: float) -> void:
    text_scale = scale
    Palette.set_scale(theme, scale)
    _relayout()


# --- Session flow ------------------------------------------------------------

func _start_session(index: int) -> void:
    session_index = index
    var pace: int = int(progress["settings"]["pace"])
    state = Rules.new_session(Sessions.session(index), pace)
    _scored = false
    board.select_none()
    board.reset_clear()
    _set_message(Copy.MSG_STARTED % [index + 1, Sessions.name_of(index)])
    _persist_run()
    refresh()


func _resume(run: Dictionary) -> void:
    session_index = int(run["index"])
    state = Rules.resume(Sessions.session(session_index), int(run["pace"]), run)
    _scored = false
    _set_message(Copy.MSG_RESUMED)
    board.reset_clear()
    _check_end()
    refresh()


func _check_end() -> void:
    if _scored or not Rules.is_over(state):
        return
    _scored = true
    progress["run"] = {}
    if Rules.is_clear(state):
        var before: int = Sessions.chapters_complete(int(progress["cleared"]))
        Progress.mark_cleared(progress, session_index)
        board.reduce_motion = bool(progress["settings"]["reduce_motion"])
        board.play_clear()
        var after: int = Sessions.chapters_complete(int(progress["cleared"]))
        if after > before:
            _set_message(Copy.MSG_CLEARED + " " + Copy.MSG_CHAPTER_DONE % Sessions.chapter_name(before))
        else:
            _set_message(Copy.MSG_CLEARED)
    else:
        Progress.add_fail(progress, session_index)
        var filled: bool = int(state["clutter"]) >= Rules.CLUTTER_LIMIT
        _set_message(Copy.MSG_FAILED if filled else Copy.MSG_LEFT_CENTRE)
    Progress.save(progress)


func _persist_run() -> void:
    if state.is_empty() or Rules.is_over(state):
        progress["run"] = {}
    else:
        progress["run"] = Progress.run_from_state(session_index, state)
    Progress.save(progress)


func _after_action() -> void:
    _check_end()
    refresh()
    _persist_run()


func _hint_text() -> String:
    var fails: int = Progress.fails_for(progress, session_index)
    if fails >= Rules.PLAIN_HINT_AFTER_FAILS:
        return Copy.HINT_PLAIN
    if fails >= Rules.HINT_AFTER_FAILS:
        return Copy.HINT_QUESTION
    return ""


func _on_label_pressed(label: String) -> void:
    var at: Vector2 = _ring_point_of_label(label)
    var result: Dictionary = Rules.note(state, label)
    if result["ok"]:
        board.add_burst(at)
        _set_message(Copy.MSG_NAMED % Catalog.text_of(label))
    else:
        _set_message(Copy.MSG_NOT_IN_RING % Catalog.text_of(label))
    _after_action()


## Screen position of the oldest thought with this label in the ring (for the burst).
func _ring_point_of_label(label: String) -> Vector2:
    for thought in Rules.ring_thoughts(state):
        if String(thought["label"]) == label:
            return board.screen_point(int(thought["id"]))
    return Vector2(-1.0, -1.0)


func _on_strike(id: int) -> void:
    _burst_then(id, Rules.strike(state, id), Copy.MSG_STRUCK)


func _on_grab(id: int) -> void:
    _burst_then(id, Rules.grab(state, id), Copy.MSG_GRABBED)


## Decorative split burst at the thought's position; the rules result is unchanged by it.
func _burst_then(id: int, result: Dictionary, success: String) -> void:
    if result["ok"]:
        board.add_burst(board.screen_point(id))
    _report(result, success)


## Single-tap strike: the selected red thought is struck exactly as a swipe would.
## A selected gold thought is grabbed instead, so this can never strike a gold thought.
func _on_push_pressed() -> void:
    var id: int = board.selected_id
    if id < 0:
        return
    if _selected_group() == Catalog.GROUP_CRAVING:
        _on_hold_pressed()
        return
    board.select_none()
    _burst_then(id, Rules.strike(state, id), Copy.MSG_STRUCK)


## Single-tap grab: the selected gold thought is grabbed exactly as a 0.6 s hold would.
func _on_hold_pressed() -> void:
    var id: int = board.selected_id
    if id < 0:
        return
    board.select_none()
    _burst_then(id, Rules.grab(state, id), Copy.MSG_GRABBED)


## Group of the thought the board has selected, or "" when none is selected.
func _selected_group() -> String:
    var id: int = board.selected_id
    for thought in state.get("thoughts", []):
        if int(thought["id"]) == id:
            return Catalog.group_of(String(thought["label"]))
    return ""


func _report(result: Dictionary, success: String) -> void:
    _set_message(success if result["ok"] else String(result["reason"]))
    _after_action()


func _on_board_hint(text: String) -> void:
    _set_message(text)


func _on_action_pressed() -> void:
    if _action == "next":
        _on_next_pressed()
    elif _action == "restart":
        _on_restart_pressed()
    elif _action == "grab":
        _on_hold_pressed()
    else:
        _on_push_pressed()


func _on_restart_pressed() -> void:
    _start_session(session_index)
    _show_page("play")


func _on_next_pressed() -> void:
    _start_session(session_index + 1)
    _show_page("play")


func _on_session_pressed(index: int) -> void:
    if not Sessions.is_unlocked(index, int(progress["cleared"])):
        return
    _start_session(index)
    _show_page("play")


func _set_message(text: String) -> void:
    if message_label == null:
        return
    message_label.text = text
    toast_age = 0.0
    var still: bool = bool(progress["settings"]["reduce_motion"])
    toast.modulate.a = 1.0 if still or text == "" else 0.0
    if not still and text != "":
        var tween: Tween = create_tween()
        tween.tween_property(toast, "modulate:a", 1.0, 0.2)
    _sync_overlays()


## Hides the toast once it has been readable for TOAST_SECONDS (UI time only).
func _age_toast(delta: float) -> void:
    if toast == null or not toast.visible:
        return
    toast_age += delta
    if toast_age >= TOAST_SECONDS:
        toast.visible = false


## The message toast and the play controls step aside while the first-run panel is open.
func _sync_overlays() -> void:
    var first_run: bool = howto_layer.visible
    toast.visible = message_label.text != "" and not first_run and toast_age < TOAST_SECONDS
    action_button.visible = not first_run
    grid.visible = not first_run
    menu_button.visible = not first_run


# --- Settings ----------------------------------------------------------------

func _on_pace_pressed(pace: int) -> void:
    progress["settings"]["pace"] = pace
    Progress.save(progress)
    _refresh_settings()
    settings_note.text = "Pace set to %s. It applies from the next session you start." % _pace_name(pace)


func _on_text_pressed(step: int) -> void:
    progress["settings"]["text_step"] = step
    Progress.save(progress)
    apply_text_scale(Progress.TEXT_STEPS[step])
    _refresh_settings()


func _on_motion_pressed() -> void:
    progress["settings"]["reduce_motion"] = not bool(progress["settings"]["reduce_motion"])
    Progress.save(progress)
    _refresh_settings()
    refresh()


## Swaps the whole theme for the high-contrast or standard set, then keeps the text size.
func _on_contrast_pressed() -> void:
    var hc: bool = not bool(progress["settings"]["high_contrast"])
    progress["settings"]["high_contrast"] = hc
    Progress.save(progress)
    theme = Palette.make_theme(hc)
    apply_text_scale(text_scale)
    _refresh_settings()
    refresh()


func _refresh_settings() -> void:
    var settings: Dictionary = progress["settings"]
    for pace in pace_buttons:
        var on: bool = int(pace) == int(settings["pace"])
        var b: Button = pace_buttons[pace]
        b.button_pressed = on
        b.text = _marked(_pace_name(int(pace)), on)
    for step in text_buttons:
        var on_text: bool = int(step) == int(settings["text_step"])
        var tb: Button = text_buttons[step]
        tb.button_pressed = on_text
        tb.text = _marked("%d%%" % roundi(Progress.TEXT_STEPS[int(step)] * 100.0), on_text)
    var reduced: bool = bool(settings["reduce_motion"])
    motion_button.button_pressed = reduced
    motion_button.text = _marked("Reduce motion", reduced)
    var stronger: bool = bool(settings["high_contrast"])
    contrast_button.button_pressed = stronger
    contrast_button.text = _marked("Stronger contrast", stronger)


func _refresh_select() -> void:
    var cleared: int = int(progress["cleared"])
    select_progress.text = "Cleared %d of %d. Each session opens when you clear the one before it." % [cleared, Sessions.COUNT]
    for i in range(Sessions.COUNT):
        var b: Button = select_buttons[i]
        var open: bool = Sessions.is_unlocked(i, cleared)
        var status: String = "locked"
        if i < cleared:
            status = "cleared"
        elif open:
            status = "open"
        b.disabled = not open
        b.text = str(i + 1) if status == "open" else "%d\n%s" % [i + 1, status]
        b.accessibility_name = "Session %d, %s, %s" % [i + 1, Sessions.name_of(i), status]
    for c in range(chapter_labels.size()):
        (chapter_labels[c] as Label).text = "%s · %d of %d cleared" % [
            Sessions.chapter_name(c), Sessions.cleared_in_chapter(c, cleared), Sessions.CHAPTER_SIZE]


func _marked(text: String, on: bool) -> String:
    return "[x] " + text if on else "[ ] " + text


func _pace_name(pace: int) -> String:
    return "Slow" if pace == Rules.PACE_SLOW else "Normal"


# --- Display -----------------------------------------------------------------

## Pushes the current state to the board and the status lines. Safe to call anytime.
func refresh() -> void:
    if board == null or state.is_empty():
        return
    board.reduce_motion = bool(progress["settings"]["reduce_motion"])
    board.high_contrast = bool(progress["settings"]["high_contrast"])
    board.set_state(state)
    board.set_stones(Sessions.chapters_complete(int(progress["cleared"])))
    session_label.text = "Session %d of %d" % [session_index + 1, Sessions.COUNT]
    var hint: String = _hint_text()
    hint_label.text = hint
    hint_label.visible = hint != ""
    _update_action()


func _update_action() -> void:
    _sync_overlays()
    if _scored and Rules.is_clear(state) and session_index + 1 < Sessions.COUNT:
        _action = "next"
        action_button.text = NEXT_TEXT
        action_button.disabled = false
    elif _scored:
        _action = "restart"
        action_button.text = RESTART_TEXT
        action_button.disabled = false
    elif _selected_group() == Catalog.GROUP_CRAVING:
        _action = "grab"
        action_button.text = HOLD_TEXT
        action_button.disabled = false
    else:
        _action = "push"
        action_button.text = PUSH_TEXT
        action_button.disabled = board.selected_id < 0


func _show_page(page_id: String) -> void:
    page_name = page_id
    for id in pages:
        (pages[id] as Control).visible = (String(id) == page_id)
    if page_id == "play":
        refresh()
    elif page_id == "sessions":
        _refresh_select()
    elif page_id == "settings":
        _refresh_settings()


## Menu > How to play: the full guide on its own page.
func _show_howto() -> void:
    _show_page("howto")


## Test and capture hook: dismisses the first-run panel, starts session 1 and lets the
## rules run about 3 seconds so the courtyard shows real thoughts.
func capture_play_state() -> void:
    _dismiss_howto()
    _show_page("play")
    _start_session(0)
    for i in range(30):
        advance(0.1)
    refresh()


func _dismiss_howto() -> void:
    howto_layer.visible = false
    progress["settings"]["intro_seen"] = true
    Progress.save(progress)
    _sync_overlays()
    refresh()


# --- Layout ------------------------------------------------------------------

## Sizes the courtyard and name grid from the viewport. Landscape: courtyard left,
## controls right. Portrait: header, courtyard, controls stacked. Name cells are
## two per row when they fit, otherwise one per row.
func _relayout() -> void:
    if grid == null or _frame == null or _frame.size.x <= 0.0:
        return
    # Sized from the framed content rectangle (safe area and margins already removed).
    var vp: Vector2 = _frame.size - Vector2(2.0 * MARGIN, 2.0 * MARGIN)
    var font: Font = theme.get_font("font", "Button")
    if font == null:
        font = Palette.body_font()
    var px: int = theme.get_font_size("font_size", "Button")
    var line_h: float = font.get_height(px)
    var cell_h: float = maxf(MIN_TARGET, ceilf(line_h * 2.0) + 8.0)
    var head_h: float = maxf(MIN_TARGET, ceilf(line_h) + 14.0)
    var landscape: bool = vp.x > vp.y
    body.vertical = not landscape
    var side_w: float = vp.x - 2.0 * MARGIN
    if landscape:
        var side_px: float = clampf(minf(vp.y - 2.0 * MARGIN - head_h - SEP, vp.x * 0.5), BOARD_MIN, BOARD_MAX_LANDSCAPE)
        board.custom_minimum_size = Vector2(side_px, side_px)
        side_w = vp.x - 2.0 * MARGIN - side_px - SEP
    # Each name cell is as wide as its own text; the action cell is as wide as its widest text.
    var action_w: float = 0.0
    for text in [PUSH_TEXT, HOLD_TEXT, NEXT_TEXT, RESTART_TEXT]:
        action_w = maxf(action_w, _line_width(font, px, String(text)))
    action_button.custom_minimum_size = Vector2(ceilf(action_w) + CELL_PAD, cell_h)
    var rows: int = 1
    var used: float = 0.0
    for label in Catalog.ALL:
        var cell: Button = label_buttons[label]
        var w: float = ceilf(maxf(_line_width(font, px, Catalog.text_of(label)), _line_width(font, px, Catalog.shape_of(label)))) + CELL_PAD
        cell.custom_minimum_size = Vector2(w, cell_h)
        if used > 0.0 and used + GRID_SEP + w > side_w:
            rows += 1
            used = w
        else:
            used = w if used == 0.0 else used + GRID_SEP + w
    _size_first_run(_content.size, font, px)
    if not landscape:
        var grid_h: float = rows * cell_h + (rows - 1) * GRID_SEP
        var fixed: float = head_h + SEP + line_h + SEP + grid_h + 2.0 * MARGIN + SEP
        var side_h: float = clampf(vp.y - fixed, BOARD_MIN, BOARD_MAX_PORTRAIT)
        board.custom_minimum_size = Vector2(0, side_h)


## Centres the first-run panel: width up to 560 px and at most 90% of the screen in each
## direction. Its text sits in a scroll box that only scrolls when the text is larger than the room
## (150% text); at 100% the whole text is visible.
func _size_first_run(vp: Vector2, font: Font, px: int) -> void:
    if howto_panel == null:
        return
    var max_w: float = minf(vp.x * 0.9, 560.0)
    var max_h: float = vp.y * 0.9
    var text_w: float = max_w - 2.0 * FIRST_RUN_PAD - 16.0
    var text_h: float = font.get_multiline_string_size(Copy.FIRST_RUN_TIP, HORIZONTAL_ALIGNMENT_LEFT, text_w, px).y
    var button_h: float = maxf(MIN_TARGET, ceilf(font.get_height(px)) + 14.0)
    # Safety factor: the label wraps at its real width, which can take a line more than the estimate.
    var wanted: float = text_h * 1.25 + button_h + 2.0 * FIRST_RUN_PAD + 24.0
    var h: float = minf(wanted, max_h)
    howto_panel.offset_left = -max_w * 0.5
    howto_panel.offset_right = max_w * 0.5
    howto_panel.offset_top = -h * 0.5
    howto_panel.offset_bottom = h * 0.5


func _line_width(font: Font, px: int, text: String) -> float:
    var widest: float = 0.0
    for line in text.split("\n"):
        widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
    return widest


# --- UI construction ---------------------------------------------------------

func _build() -> void:
    var backdrop := ColorRect.new()
    backdrop.color = Palette.SAND
    backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(backdrop)
    var content := Control.new()
    content.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(content)
    SafeArea.attach(content)
    var margin := MarginContainer.new()
    margin.set_anchors_preset(Control.PRESET_FULL_RECT)
    for side_name in ["left", "top", "right", "bottom"]:
        margin.add_theme_constant_override("margin_" + side_name, int(MARGIN))
    content.add_child(margin)
    _frame = margin
    _content = content
    _build_play(_add_page(margin, "play", int(SEP)))
    _build_menu(_add_page(margin, "menu"))
    _build_howto(_add_page(margin, "howto"))
    _build_sessions(_add_page(margin, "sessions"))
    _build_settings(_add_page(margin, "settings"))
    _build_first_run(content)


## First-run panel: a centred overlay (at most 90% of the screen in each direction) over a dimmer.
func _build_first_run(parent: Control) -> void:
    howto_layer = Control.new()
    howto_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
    howto_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(howto_layer)
    var dimmer := ColorRect.new()
    dimmer.color = Color(Palette.INK, 0.35)
    dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
    howto_layer.add_child(dimmer)
    howto_panel = Builder.panel()
    howto_panel.set_anchors_preset(Control.PRESET_CENTER)
    var inner: VBoxContainer = Builder.column(8)
    inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
    var scroll: ScrollContainer = Builder.page()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.add_child(Builder.text(Copy.FIRST_RUN_TIP))
    inner.add_child(scroll)
    var got_it: Button = Builder.button("Got it", "", "Got it, close the first-run panel")
    got_it.add_to_group("primary")
    got_it.pressed.connect(_dismiss_howto)
    inner.add_child(got_it)
    howto_panel.add_child(inner)
    howto_layer.add_child(howto_panel)


func _build_howto(column: VBoxContainer) -> void:
    column.add_child(Builder.text("How to play", "TitleLabel"))
    column.add_child(Builder.text(Copy.HOW_TO_PLAY))
    var back: Button = Builder.button("Back to play", "", "Back to play")
    back.pressed.connect(_show_page.bind("play"))
    column.add_child(back)


func _add_page(parent: Control, page_id: String, separation: int = 10) -> VBoxContainer:
    var scroll: ScrollContainer = Builder.page()
    var column: VBoxContainer = Builder.column(separation)
    scroll.add_child(column)
    parent.add_child(scroll)
    pages[page_id] = scroll
    scroll.visible = false
    return column


func _build_play(column: VBoxContainer) -> void:
    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", int(SEP))
    session_label = Builder.text("")
    session_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    header.add_child(session_label)
    var menu: Button = Builder.button("Menu", "", "Menu")
    menu.custom_minimum_size = Vector2(MENU_WIDTH, MIN_TARGET)
    menu.size_flags_horizontal = Control.SIZE_SHRINK_END
    menu.pressed.connect(_show_page.bind("menu"))
    menu_button = menu
    header.add_child(menu)
    column.add_child(header)
    body = BoxContainer.new()
    body.add_theme_constant_override("separation", int(SEP))
    column.add_child(body)
    board = Board.new()
    board.add_to_group("board")
    board.accessibility_name = "Courtyard"
    board.size_flags_horizontal = Control.SIZE_FILL
    board.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    board.strike_requested.connect(_on_strike)
    board.grab_requested.connect(_on_grab)
    board.hint_requested.connect(_on_board_hint)
    board.selection_changed.connect(_on_selection_changed)
    body.add_child(board)
    _build_board_overlays()
    side = Builder.column(int(SEP))
    side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    side.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_child(side)
    hint_label = Builder.text("")
    hint_label.visible = false
    side.add_child(hint_label)
    grid = Builder.flow(int(GRID_SEP))
    for label in Catalog.ALL:
        var text: String = "%s\n%s" % [Catalog.text_of(label), Catalog.shape_of(label)]
        var name_button: Button = Builder.button(text, _variation_for(label),
            "Name as %s (%s)" % [Catalog.text_of(label), Catalog.shape_of(label)])
        name_button.pressed.connect(_on_label_pressed.bind(label))
        name_button.add_to_group("primary")
        label_buttons[label] = name_button
        grid.add_child(name_button)
        grid_cells.append(name_button)
    side.add_child(grid)
    action_button = Builder.button(PUSH_TEXT, "", PUSH_TEXT)
    action_button.add_to_group("primary")
    action_button.pressed.connect(_on_action_pressed)
    action_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
    action_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
    action_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
    board.add_child(action_button)


## First-run how-to panel and the message toast sit inside the courtyard, so the
## controls below keep their places.
func _build_board_overlays() -> void:
    toast = Builder.panel()
    toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
    toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 8)
    message_label = Builder.text("")
    message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    toast.add_child(message_label)
    toast.visible = false
    board.add_child(toast)


func _build_menu(column: VBoxContainer) -> void:
    column.add_child(Builder.text("Note & Dissolve", "TitleLabel"))
    column.add_child(Builder.text("Sixty sessions open one after another as you clear them. Progress and settings are saved on this device only."))
    var sessions_button: Button = Builder.button("Sessions", "", "Sessions")
    sessions_button.pressed.connect(_show_page.bind("sessions"))
    column.add_child(sessions_button)
    var settings_button: Button = Builder.button("Settings", "", "Settings")
    settings_button.pressed.connect(_show_page.bind("settings"))
    column.add_child(settings_button)
    var help: Button = Builder.button("How to play", "", "How to play")
    help.pressed.connect(_show_howto)
    column.add_child(help)
    var back: Button = Builder.button("Back to play", "", "Back to play")
    back.pressed.connect(_show_page.bind("play"))
    column.add_child(back)


func _build_sessions(column: VBoxContainer) -> void:
    column.add_child(Builder.text("Sessions", "TitleLabel"))
    select_progress = Builder.text("")
    column.add_child(select_progress)
    for c in range(Sessions.CHAPTERS.size()):
        var heading: Label = Builder.text("")
        chapter_labels.append(heading)
        column.add_child(heading)
        var grid_sessions := Builder.flow(8)
        for i in range(c * Sessions.CHAPTER_SIZE, (c + 1) * Sessions.CHAPTER_SIZE):
            var b: Button = Builder.button(str(i + 1))
            b.custom_minimum_size = SESSION_BUTTON_SIZE
            b.pressed.connect(_on_session_pressed.bind(i))
            select_buttons.append(b)
            grid_sessions.add_child(b)
        column.add_child(grid_sessions)
    var back := Builder.button("Back to play", "", "Back to play")
    back.pressed.connect(_show_page.bind("play"))
    column.add_child(back)


func _build_settings(column: VBoxContainer) -> void:
    column.add_child(Builder.text("Settings", "TitleLabel"))
    column.add_child(Builder.text("Pace"))
    var pace_row := Builder.flow()
    for pace in [Rules.PACE_SLOW, Rules.PACE_NORMAL]:
        var b: Button = Builder.button(_pace_name(pace), "", "Pace %s" % _pace_name(pace))
        b.toggle_mode = true
        b.pressed.connect(_on_pace_pressed.bind(pace))
        pace_buttons[pace] = b
        pace_row.add_child(b)
    column.add_child(pace_row)
    column.add_child(Builder.text("Slow gives every thought more time to drift and sets longer gaps between arrivals."))
    column.add_child(Builder.text("Text size"))
    var size_row := Builder.flow()
    for step in range(Progress.TEXT_STEPS.size()):
        var tb: Button = Builder.button("%d%%" % roundi(Progress.TEXT_STEPS[step] * 100.0), "",
            "Text size %d percent" % roundi(Progress.TEXT_STEPS[step] * 100.0))
        tb.toggle_mode = true
        tb.pressed.connect(_on_text_pressed.bind(step))
        text_buttons[step] = tb
        size_row.add_child(tb)
    column.add_child(size_row)
    motion_button = Builder.button("Reduce motion", "", "Reduce motion")
    motion_button.toggle_mode = true
    motion_button.pressed.connect(_on_motion_pressed)
    column.add_child(motion_button)
    column.add_child(Builder.text("Reduce motion stops the drift wobble, the bursts and the clear ripples. Play is the same."))
    contrast_button = Builder.button("Stronger contrast", "", "Stronger contrast")
    contrast_button.toggle_mode = true
    contrast_button.pressed.connect(_on_contrast_pressed)
    column.add_child(contrast_button)
    column.add_child(Builder.text("Darker outlines and button colours. Every label reaches at least 7:1 contrast."))
    # A CheckButton, not a copy of the toggles above: they show state only through their "[x]" text.
    var share := Telemetry.switch_in(column)
    if share != null:
        share.custom_minimum_size.y = Builder.MIN_TARGET
    settings_note = Builder.text("")
    column.add_child(settings_note)
    column.add_child(Builder.text("Progress and settings are saved on this device only. The game sends anonymous usage statistics (you can switch this off above)."))
    var back := Builder.button("Back to play", "", "Back to play")
    back.pressed.connect(_show_page.bind("play"))
    column.add_child(back)


func _on_selection_changed(_id: int) -> void:
    refresh()


func _variation_for(label: String) -> String:
    var group: String = Catalog.group_of(label)
    if group == Catalog.GROUP_CRAVING:
        return "GoldButton"
    if group == Catalog.GROUP_AVERSION:
        return "RedButton"
    return "SlateButton"
