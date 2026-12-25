extends ColorRect
## Big gardens: endless larger boards, made on the device, in three sizes and three levels.
## This screen owns the game state; big_board.gd draws and listens, big_factory.gd makes
## gardens and big_progress.gd saves them. It opens over the journey and never changes it.

signal closed

const SafeArea = preload("res://scripts/safe_area.gd")
const TouchScroll = preload("res://scripts/touch_scroll.gd")
const Feedback = preload("res://scripts/feedback.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Display = preload("res://scripts/display.gd")
const Factory = preload("res://scripts/big_factory.gd")
const Solver = preload("res://scripts/big_solver.gd")
const Hints = preload("res://scripts/big_hints.gd")
const Progress = preload("res://scripts/big_progress.gd")
const Board = preload("res://scripts/big_board.gd")
const Help = preload("res://scripts/big_help.gd")
const I18n = preload("res://scripts/i18n.gd")
const PAPER = Color("#F7F7EF")
const INK = Color("#293C36")
const MUTED = Color("#54665E")
const GREEN = Color("#277A65")
const SUCCESS = Color("#2D6A4F")
const ERROR = Color("#9E3E40")
const LEVEL_NAMES: Array = ["Gentle", "Steady", "Deep"]
const HISTORY_LIMIT: int = 200
## Milliseconds of garden making per frame, so the screen stays smooth.
const MAKING_MS: int = 8
## The board uses nearly the whole width; everything else keeps a wider margin.
const SIDE: float = 4.0
const INSET: int = 10
const LARGEST_CELL: float = 56.0
const SMALLEST_CELL: float = 44.0
## Height of everything on the screen except the board, so all of it fits together.
const AROUND_BOARD: float = 280.0
const TOOL_HEIGHT: float = 48.0

var data: Dictionary = {}
var puzzle: Dictionary = {}
var rects: Array = []
var history: Array = []
var board: Board
var help: Help
var _view: ScrollContainer
var heading: Label
var status: Label
var undo_button: Button
var hint_button: Button
var restart_button: Button
var next_button: Button
var help_button: Button
## Names the open size and level; pressing it shows or hides the choices.
var pick_button: Button
var choices: VBoxContainer
var size_buttons: Array = []
var level_buttons: Array = []
## The game's main screen: it lends its button and label styles and its motion settings.
var _host: Control
## The garden being made for the screen, and the next one, made ahead while the player thinks.
var _maker: Dictionary = {}
var _ahead: Dictionary = {}
## Undo steps carried over when the screen is rebuilt in another language.
var kept_steps: Dictionary = {}
## True after the first press of "Another garden" on a garden with work in it.
var _leaving: bool = false


static func attach(host: Control) -> Node:
    var screen = load("res://scripts/big_gardens.gd").new()
    screen._host = host
    host.add_child(screen)
    return screen


func _ready() -> void:
    color = PAPER
    mouse_filter = Control.MOUSE_FILTER_STOP
    visible = false
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    data = Progress.load_saved()
    _build()
    get_viewport().size_changed.connect(_fit_board)
    set_process(false)


func _build() -> void:
    var scroll := ScrollContainer.new()
    _view = scroll
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    add_child(scroll)
    scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    SafeArea.attach(scroll)
    TouchScroll.attach(scroll)
    var margin := MarginContainer.new()
    margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for side in ["margin_left", "margin_right"]:
        margin.add_theme_constant_override(side, int(SIDE))
    for side in ["margin_top", "margin_bottom"]:
        margin.add_theme_constant_override(side, 8)
    scroll.add_child(margin)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 8)
    margin.add_child(column)

    var top := HBoxContainer.new()
    top.add_theme_constant_override("separation", 8)
    var back: Button = _host._button("Back", close, "quiet")
    back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    back.custom_minimum_size.x = 72
    help_button = _host._button("?", _open_help, "outline")
    help_button.accessibility_name = tr("Help")
    help_button.size_flags_horizontal = Control.SIZE_SHRINK_END
    help_button.custom_minimum_size.x = 54
    help_button.add_theme_font_size_override("font_size", 24)
    pick_button = _host._button("", _toggle_choices)
    for item in [back, pick_button, help_button]:
        top.add_child(item)
    column.add_child(_inset(top))
    choices = VBoxContainer.new()
    choices.add_theme_constant_override("separation", 8)
    choices.visible = false
    column.add_child(_inset(choices))

    var sizes: HFlowContainer = _host._row()
    for i in range(Factory.SIZES.size()):
        size_buttons.append(_host._button(I18n.size_text(Factory.SIZES[i][1], Factory.SIZES[i][0]), _choose.bind("size", i)))
        sizes.add_child(size_buttons[i])
    choices.add_child(sizes)
    var levels: HFlowContainer = _host._row()
    for i in range(Factory.LEVELS):
        level_buttons.append(_host._button(LEVEL_NAMES[i], _choose.bind("level", i)))
        levels.add_child(level_buttons[i])
    choices.add_child(levels)

    heading = _host._label("", 16, INK, true)
    column.add_child(_inset(heading))
    board = Board.new()
    board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    board.laid.connect(_lay)
    board.lifted.connect(_lift)
    column.add_child(board)
    status = _host._label("", 16, MUTED, true)
    # Two lines are kept free, so a message never moves the board or the buttons.
    status.custom_minimum_size.y = 46
    column.add_child(_inset(status))

    var tools: HFlowContainer = _host._row()
    undo_button = _host._button("Undo", undo, "tonal")
    hint_button = _host._button("Hint", hint)
    hint_button.accessibility_description = tr("First press shows where to look. Press again to place one rectangle.")
    restart_button = _host._button("Restart", restart)
    for item in [undo_button, hint_button, restart_button]:
        item.custom_minimum_size.y = TOOL_HEIGHT
        tools.add_child(item)
    column.add_child(_inset(tools))
    next_button = _host._button("Another garden", next_garden, "quiet")
    next_button.custom_minimum_size.y = TOOL_HEIGHT
    column.add_child(_inset(next_button))
    help = Help.new()
    add_child(help)
    help.build(_host)
    help.closed.connect(func() -> void:
        _view.visible = true
        help_button.grab_focus())


func _inset(content: Control) -> MarginContainer:
    var holder := MarginContainer.new()
    holder.add_theme_constant_override("margin_left", INSET)
    holder.add_theme_constant_override("margin_right", INSET)
    holder.add_child(content)
    # An empty holder would still take a gap in the column.
    content.visibility_changed.connect(func() -> void: holder.visible = content.visible)
    holder.visible = content.visible
    return holder


## The journey is hidden meanwhile, so neither keys nor a screen reader can reach it.
func open() -> void:
    visible = true
    _host.journey_view.visible = false
    data["open"] = true
    _save()
    if puzzle.is_empty():
        _load_garden()
    else:
        _refresh()
    set_process(true)
    next_button.grab_focus()


func close() -> void:
    visible = false
    _host.journey_view.visible = true
    data["open"] = false
    _save()
    set_process(false)
    closed.emit()


func was_open() -> bool:
    return data["open"]


func _process(_delta: float) -> void:
    var until: int = Time.get_ticks_msec() + MAKING_MS
    while Time.get_ticks_msec() < until:
        var maker: Dictionary = _maker if not _maker.is_empty() else _ahead
        if maker.is_empty() or not maker["puzzle"].is_empty():
            break
        Factory.advance(maker)
    if not _maker.is_empty() and not _maker["puzzle"].is_empty():
        _show_garden()


func _plot() -> Dictionary:
    return Progress.plot(data)


func _fits(maker: Dictionary, number: int) -> bool:
    return not maker.is_empty() and maker["size"] == data["size"] and maker["level"] == data["level"] and maker["number"] == number


## Shows the open garden of the chosen size and level, making it first when needed.
func _load_garden() -> void:
    var number: int = _plot()["number"]
    puzzle = {}
    rects = []
    history = []
    HintLog.reset_pending()
    help.why = ""
    _maker = _ahead if _fits(_ahead, number) else Factory.begin(data["size"], data["level"], number)
    _ahead = {}
    if _maker["puzzle"].is_empty():
        board.locked = true
        var shape: Array = Factory.SIZES[data["size"]]
        board.rest(0.0)
        board.show_garden({"rows": shape[0], "cols": shape[1], "clues": []}, [], _cell_side(shape))
        _refresh(tr("Planting a new garden."))
    else:
        _show_garden()


func _show_garden() -> void:
    puzzle = _maker["puzzle"]
    _maker = {}
    var plot: Dictionary = _plot()
    rects = Progress.rects_for(puzzle, plot["rects"])
    if kept_steps.get("key", "") == _key():
        history = kept_steps["steps"]
    kept_steps = {}
    var solved: bool = is_solved()
    board.locked = solved
    board.rest(1.0 if solved else 0.0)
    board.show_garden(puzzle, rects, _cell_side([puzzle["rows"], puzzle["cols"]]))
    if int(plot["number"]) < Progress.LAST_NUMBER:
        _ahead = Factory.begin(data["size"], data["level"], int(plot["number"]) + 1)
    _refresh()


func _cell_side(shape: Array) -> float:
    var wide: float = get_viewport_rect().size.x - SIDE * 2.0 - Board.FRAME * 2.0 - float(SafeArea.insets(get_viewport())["left"]) - float(SafeArea.insets(get_viewport())["right"])
    var edges: Dictionary = SafeArea.insets(get_viewport())
    var tall: float = get_viewport_rect().size.y - AROUND_BOARD - edges["top"] - edges["bottom"]
    var side: float = minf(wide / float(shape[1]), maxf(tall / float(shape[0]), SMALLEST_CELL))
    return minf(LARGEST_CELL, floorf(side * 2.0) / 2.0)


func _fit_board() -> void:
    if board.puzzle.is_empty():
        return
    var side: float = _cell_side([board.puzzle["rows"], board.puzzle["cols"]])
    if not is_equal_approx(side, board.cell):
        board.show_garden(board.puzzle, board.rects, side)


func _toggle_choices() -> void:
    choices.visible = not choices.visible


func _choose(what: String, index: int) -> void:
    if data[what] == index:
        return
    data[what] = index
    _save()
    Feedback.play("page", self)
    _load_garden()


func is_solved() -> bool:
    return not puzzle.is_empty() and Solver.tiles(puzzle, rects)


## The Undo steps of the open garden, for the next screen of the same garden.
func open_steps() -> Dictionary:
    return kept_steps if puzzle.is_empty() else {"key": _key(), "steps": history}


func _key() -> String:
    return "big-%d-%d-%d" % [data["size"], data["level"], _plot()["number"]]


func _remember() -> void:
    history.append(rects.duplicate(true))
    if history.size() > HISTORY_LIMIT:
        history.pop_front()


## Lays a rectangle. It takes the place of any it overlaps, as one step for Undo.
func _lay(rect: Array) -> void:
    if puzzle.is_empty() or is_solved():
        return
    var problem: String = Solver.check_rect(puzzle, rect)
    if problem != "":
        var empty: bool = Solver.clues_in(puzzle, rect).is_empty()
        board.update_beds(rects)
        _refresh(problem, INK if empty else ERROR)
        if not empty:
            _host.motion.shake(board)
        return
    if rects.has(rect):
        board.update_beds(rects)
        return
    _remember()
    rects = rects.filter(func(other: Array) -> bool: return not Solver.overlaps(other, rect))
    rects.append(rect)
    _changed()


func _lift(rect: Array) -> void:
    if puzzle.is_empty() or is_solved():
        return
    _remember()
    rects = rects.filter(func(other: Array) -> bool: return other != rect)
    Feedback.play("tap", self)
    _changed(tr("Rectangle lifted."))


func _changed(message: String = "") -> void:
    var plot: Dictionary = _plot()
    plot["rects"] = rects.duplicate(true)
    help.why = ""
    board.update_beds(rects)
    if is_solved():
        board.locked = true
        if not plot["done"]:
            plot["done"] = true
            data["grown"] += 1
            _host.round_finished()
        board.flower(not _host.motion.reduced_motion)
        Feedback.play("solve", self)
    elif message == "":
        Feedback.play("place", self)
    _save()
    _refresh(message)
    if is_solved():
        next_button.grab_focus()


func undo() -> void:
    if history.is_empty() or puzzle.is_empty():
        return
    rects = history.pop_back()
    board.locked = false
    board.rest(0.0)
    _changed(tr("Previous step restored."))


func restart() -> void:
    if puzzle.is_empty() or rects.is_empty():
        return
    _remember()
    rects = []
    board.locked = false
    board.rest(0.0)
    HintLog.reset_pending()
    _changed(tr("Starting again. Undo brings your beds back."))


func hint() -> void:
    if puzzle.is_empty() or is_solved():
        return
    var found: Dictionary = Hints.next_hint(puzzle, rects)
    var action: String = HintLog.step(_key(), str(rects), found)
    if action == "reveal":
        _lay(found["rect"])
        # The reason still belongs to the rectangle just laid.
        help.why = str(found["text"])
        if not is_solved():
            _refresh(str(found["reveal_text"]), INK)
        return
    _refresh(str(found["text"]), INK)
    if action == "nudge":
        help.why = str(found["text"])
    board.mark(found["cells"], found["clue"])
    Feedback.play("tap", self)


func next_garden() -> void:
    var plot: Dictionary = _plot()
    if int(plot["number"]) >= Progress.LAST_NUMBER:
        return
    # Leaving a garden with work in it takes a second press, so a stray tap loses nothing.
    if not rects.is_empty() and not is_solved() and not _leaving:
        _refresh(tr("Press again to leave this garden unfinished."), INK)
        _leaving = true
        return
    plot["number"] = int(plot["number"]) + 1
    plot["rects"] = []
    plot["done"] = false
    _save()
    _load_garden()
    _host.motion.slide_swap(board, 1)


## The garden is hidden under the sheet, so neither keys nor a screen reader can reach it.
func _open_help() -> void:
    _view.visible = false
    help.open()


func _save() -> void:
    if not Progress.save(data):
        push_warning("Big gardens could not be saved. The garden stays playable.")


func _refresh(message: String = "", tone: Color = MUTED) -> void:
    _leaving = false
    var solved: bool = is_solved()
    var number: int = _plot()["number"]
    heading.text = tr("Garden %d  •  %d of %d rectangles") % [number, rects.size(), puzzle.get("clues", []).size()] \
        if not puzzle.is_empty() else tr("Garden %d") % number
    if solved:
        message = tr("In full bloom. Big gardens grown: %d.") % data["grown"]
        var note: String = HintLog.solved_note(_key())
        if note != "":
            message += " " + note
        tone = SUCCESS
    status.text = message
    for item in ["font_color", "font_focus_color", "font_hover_pressed_color"]:
        status.add_theme_color_override(item, tone)
    for i in range(size_buttons.size()):
        _show_choice(size_buttons[i], i == data["size"])
    for i in range(level_buttons.size()):
        _show_choice(level_buttons[i], i == data["level"])
    var shape: Array = Factory.SIZES[data["size"]]
    pick_button.text = "%s  •  %s" % [I18n.size_text(shape[1], shape[0]), tr(LEVEL_NAMES[data["level"]])]
    pick_button.accessibility_name = pick_button.text
    _host._fit_words_soon(pick_button)
    pick_button.accessibility_description = tr("Choose a size and a level.")
    undo_button.disabled = history.is_empty()
    hint_button.disabled = solved or puzzle.is_empty()
    restart_button.disabled = rects.is_empty()
    next_button.disabled = puzzle.is_empty()
    next_button.text = "Next garden" if solved else "Another garden"
    next_button.accessibility_name = tr(next_button.text)
    _host._fit_words_soon(next_button)
    _host._restyle(next_button, "primary" if solved else "quiet")
    if Display.high_contrast:
        for control in [status, next_button] + size_buttons + level_buttons:
            _strengthen(control)


## These controls have just been given their normal colours again, so High contrast starts over.
func _strengthen(control: Control) -> void:
    for note in [&"_display_colors", &"_display_boxes"]:
        if control.has_meta(note):
            control.remove_meta(note)
    Display._apply_contrast(control)


## The chosen size or level is filled and underlined by a heavier edge, not told by colour alone.
func _show_choice(button: Button, chosen: bool) -> void:
    _host._restyle(button, "primary" if chosen else "quiet")
    button.accessibility_description = tr("Selected") if chosen else ""


func _unhandled_key_input(event: InputEvent) -> void:
    if visible and event.is_action_pressed(&"ui_cancel"):
        if help.visible:
            help.close()
        else:
            close()
        get_viewport().set_input_as_handled()
