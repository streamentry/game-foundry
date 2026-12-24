extends SceneTree
## The big gardens screen in the real scene: dragging, two taps, keys, replacing, lifting,
## undo, hints to the end, saves that resume, damaged saves, help, and fit on every size.
const Progress = preload("res://scripts/big_progress.gd")
const Journey = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Solver = preload("res://scripts/big_solver.gd")
const Display = preload("res://scripts/display.gd")
const MIN_PT: float = 44.0
## Room for a notch and a home bar on a tall phone, in canvas units (an estimate).
const NOTCH: float = 85.0
var checks: int = 0
var failures: int = 0
var app: Node
var big: Node


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    create_timer(110.0).timeout.connect(func() -> void:
        push_error("big screen watchdog")
        quit(1))
    call_deferred("_run")


func _clear() -> void:
    Progress.clear_all()
    DailyBoard.clear_all()
    HintLog.clear_all()
    Display.clear_saved()
    if FileAccess.file_exists(Journey.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Journey.FILE_PATH))


func _start() -> void:
    app = load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    big = app.big_gardens
    for i in range(4):
        await process_frame


func _stop() -> void:
    app.queue_free()
    await process_frame
    await process_frame


func _ready_garden() -> void:
    while big.puzzle.is_empty():
        await process_frame
    await process_frame
    await process_frame


func _mouse(at: Vector2i, pressed: bool) -> void:
    root.push_input(_button_event(at, pressed), true)


func _button_event(at: Vector2i, pressed: bool) -> InputEventMouseButton:
    var event := InputEventMouseButton.new()
    event.button_index = MOUSE_BUTTON_LEFT
    event.pressed = pressed
    event.position = _place(at)
    event.global_position = event.position
    return event


## Real events go through the window, so anything covering the board would swallow them.
func _place(at: Vector2i) -> Vector2:
    return big.board.get_global_transform() * big.board.cell_centre(at)


func _move(at: Vector2i) -> void:
    var event := InputEventMouseMotion.new()
    event.position = _place(at)
    event.global_position = event.position
    event.button_mask = MOUSE_BUTTON_MASK_LEFT
    root.push_input(event, true)


func _drag(rect: Array) -> void:
    var last := Vector2i(rect[1] + rect[3] - 1, rect[0] + rect[2] - 1)
    _mouse(Vector2i(rect[1], rect[0]), true)
    _move(last)
    _mouse(last, false)


func _tap(at: Vector2i) -> void:
    _mouse(at, true)
    _mouse(at, false)


func _run() -> void:
    root.size = Vector2i(414, 896)
    _clear()
    await _start()
    expect(not big.visible, "the journey opens first")
    var journey: String = str(app.state)
    app.big_button.pressed.emit()
    await _ready_garden()
    expect(big.visible and big.puzzle["rows"] == 8, "Big gardens opens on 8 x 8")
    await _playing()
    await _hinted()
    expect(str(app.state) == journey, "the journey is untouched")
    await _resumed()
    await _damaged()
    await _helped()
    await _fits()
    await _stop()
    _clear()
    print("Big screen: checks=%d failures=%d" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _playing() -> void:
    var good: Array = big.puzzle["solution"][0]
    _drag(good)
    expect(big.rects == [good], "a drag lays a rectangle")
    _tap(Vector2i(good[1], good[0]))
    expect(big.rects.is_empty(), "a tap lifts it")
    big.undo()
    expect(big.rects == [good], "Undo brings it back")
    big.undo()
    big.undo()
    expect(big.rects.is_empty() and big.undo_button.disabled, "Undo returns to the empty garden")
    _tap(Vector2i(good[1], good[0]))
    _tap(Vector2i(good[1] + good[3] - 1, good[0] + good[2] - 1))
    expect(big.rects == [good], "two taps lay a rectangle")
    # Taken away by the system, or brought back to its first square, a touch does nothing.
    _mouse(Vector2i(good[1], good[0]), true)
    var gone: InputEventMouseButton = _button_event(Vector2i(good[1], good[0]), false)
    gone.canceled = true
    root.push_input(gone, true)
    expect(big.rects == [good] and not big.board._pressing, "a cancelled tap does not lift a rectangle")
    _mouse(Vector2i(0, 7), true)
    _move(Vector2i(3, 7))
    _move(Vector2i(0, 7))
    _mouse(Vector2i(0, 7), false)
    expect(big.rects == [good] and big.board.corner == Vector2i(-1, -1), "a drag brought back to its start is cancelled")
    _drag([0, 0, 8, 8])
    expect(big.rects == [good] and big.status.text.contains("numbers"), "a wrong rectangle changes nothing and says why")
    # Another legal rectangle for the same number takes the first one's place in one step.
    for i in range(big.puzzle["clues"].size()):
        var own: Array = big.puzzle["solution"][i]
        var others: Array = Solver.candidates(big.puzzle, big.puzzle["clues"][i]).filter(func(o: Array) -> bool: return o[0] != own)
        if others.is_empty():
            continue
        big.restart()
        _drag(own)
        _drag(others[0][0])
        expect(big.rects == [others[0][0]], "a new rectangle replaces the one it overlaps")
        big.hint()
        expect(big.status.text.contains("does not belong"), "Hint points at a wrong rectangle first")
        big.undo()
        expect(big.rects == [own], "one Undo restores the replaced rectangle")
        break
    big.restart()
    var key := InputEventKey.new()
    key.keycode = KEY_ENTER
    key.pressed = true
    big.board._gui_input(key)
    expect(big.board.corner != Vector2i(-1, -1), "Enter starts a corner")
    big.board._gui_input(key)
    expect(big.board.corner == Vector2i(-1, -1), "Enter again clears it")


func _hinted() -> void:
    big.hint()
    expect(big.rects.is_empty() and big.help.why != "", "the first press only shows where to look")
    var presses: int = 1
    while not big.is_solved() and presses < 200:
        big.hint()
        presses += 1
    expect(big.is_solved() and big.data["grown"] == 1, "hints alone finish the garden")
    expect(big.next_button.text == "Next garden" and big.hint_button.disabled, "a finished garden offers the next one")
    big.undo()
    big.hint()
    big.hint()
    expect(big.is_solved() and big.data["grown"] == 1, "solving the same garden again counts once")
    var before: String = str(big.puzzle["clues"])
    big.undo()
    await create_timer(1.3).timeout
    expect(big.board.bloom == 0.0, "Undo during the bloom stops it")
    big.hint()
    big.hint()
    big.next_garden()
    await _ready_garden()
    await create_timer(1.3).timeout
    expect(big.board.bloom == 0.0, "the bloom does not run on into the next garden")
    expect(str(big.puzzle["clues"]) != before and big.rects.is_empty(), "Next garden is a new board")


func _resumed() -> void:
    _drag(big.puzzle["solution"][1])
    var eight: String = str(big.puzzle["clues"])
    big.size_buttons[2].pressed.emit()
    big.level_buttons[2].pressed.emit()
    await _ready_garden()
    expect(big.puzzle["rows"] == 12 and big.puzzle["cols"] == 9, "the largest garden opens")
    _drag(big.puzzle["solution"][0])
    _drag(big.puzzle["solution"][3])
    big.next_garden()
    expect(big._plot()["number"] == 1 and big.status.text.contains("again"), "one press does not leave a garden with work in it")
    big.hint()
    big.next_garden()
    expect(big._plot()["number"] == 1, "any other action takes the warning back")
    var kept: Array = big.rects.duplicate(true)
    await _stop()
    await _start()
    await _ready_garden()
    expect(big.visible and big.rects == kept, "closing the app resumes the same garden")
    big.size_buttons[0].pressed.emit()
    big.level_buttons[0].pressed.emit()
    await _ready_garden()
    expect(str(big.puzzle["clues"]) == eight and big.rects.size() == 1, "each size and level keeps its own garden")
    # Leaving while a garden is still being made must not lose or mix anything.
    for i in range(6):
        big.size_buttons[i % 3].pressed.emit()
        big.level_buttons[(i + 1) % 3].pressed.emit()
        await process_frame
    big.close()
    big.open()
    await _ready_garden()
    expect(big.puzzle["rows"] == [8, 10, 12][big.data["size"]], "quick switching ends on the chosen size")


func _damaged() -> void:
    for raw in [null, [], 7, {"version": 9}, {"version": 1, "plots": 3}, {"version": 1, "size": 99, "level": -1, "plots": {"0-0": {"number": 0}}}]:
        var data: Dictionary = Progress.validated(raw)
        expect(data["size"] == 0 and data["level"] == 0 and Progress.plot(data)["number"] == 1, "a damaged save starts fresh")
    var part: Dictionary = Progress.validated({"version": 1, "recipe": 1, "size": 1.0, "grown": 4.0, "plots": {
        "1-0": {"number": 5.0, "rects": [[0, 0, "x", 1]]}, "0-1": {"number": 3.0, "rects": [[0.0, 0.0, 1.0, 2.0]]}}})
    expect(part["grown"] == 4 and part["plots"]["1-0"] == {"number": 5, "rects": [], "done": false}, "a damaged garden loses only its rectangles")
    expect(part["plots"]["0-1"]["rects"] == [[0, 0, 1, 2]], "numbers read back from JSON become whole")
    expect(Progress.rects_for(big.puzzle, [[0, 0, 8, 8]]).is_empty(), "rectangles that break the rules are not restored")


func _helped() -> void:
    # With Tab alone, focus stays inside the open screen, then inside the help sheet.
    for screen in [big, big.help]:
        if screen == big.help:
            big.help_button.pressed.emit()
        for i in range(40):
            var tab := InputEventAction.new()
            tab.action = &"ui_focus_next"
            tab.pressed = true
            root.push_input(tab)
            await process_frame
            var focused: Control = root.gui_get_focus_owner()
            if focused == null or not screen.is_ancestor_of(focused):
                expect(false, "focus stays inside %s, not on %s %s" % [screen, focused, "" if focused == null else str(focused.get("text")) + str(focused.get_path())])
                break
        expect(true, "focus walked")
    big.help.close()
    Display.set_high_contrast(true)
    Display.apply(app)
    big.hint()
    var faint: Array = Display.contrast_failures(big, 7.0, 7.0)
    expect(faint.is_empty(), "High contrast lasts after a hint: %s" % str(faint.slice(0, 3)))
    Display.set_high_contrast(false)
    Display.apply(app)
    big.hint()
    var other: int = (int(big.data["level"]) + 1) % 3
    big.help.why = "old"
    big.level_buttons[other].pressed.emit()
    await _ready_garden()
    expect(big.help.why == "", "a hint's reason is forgotten with its garden")
    big.hint()
    big.help_button.pressed.emit()
    expect(big.help.visible and big.help._why_text.visible and big.help._why_text.text != "", "? explains the last hint")
    var words: String = ""
    for label in big.help.find_children("*", "Label", true, false):
        words += label.text
    for part in ["badge", "circled", "yellow", "flowers", "lift"]:
        expect(words.contains(part), "the help sheet explains: " + part)
    big.help.close()
    expect(not big.help.visible and root.gui_get_focus_owner() == big.help_button, "closing help returns focus")


func _fits() -> void:
    var visible_words: int = 0
    for label in big.find_children("*", "Label", true, false):
        if label.is_visible_in_tree() and label != big.status:
            visible_words += label.text.split(" ", false).size()
    expect(visible_words <= 14, "little text while playing (%d words)" % visible_words)
    big.pick_button.pressed.emit()
    expect(big.size_buttons[0].is_visible_in_tree() and big.level_buttons[2].is_visible_in_tree(), "the size button shows the choices")
    big.pick_button.pressed.emit()
    expect(not big.size_buttons[0].is_visible_in_tree(), "and hides them")
    for size_index in range(3):
        big.size_buttons[size_index].pressed.emit()
        await _ready_garden()
        for size in [Vector2i(320, 640), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932), Vector2i(1024, 1366), Vector2i(844, 390)]:
            for large in [false, true]:
                root.size = size
                Display.set_large_text(large)
                Display.apply(app)
                for i in range(3):
                    await process_frame
                var label: String = "%s %s large=%s" % [size, big.board.puzzle["cols"], large]
                var width: float = root.get_visible_rect().size.x
                expect(big.board.cell >= MIN_PT, "%s squares are %.1f" % [label, big.board.cell])
                for help_open in [false, true]:
                    big.help.visible = help_open
                    big.choices.visible = help_open
                    await process_frame
                    for node in big.find_children("*", "Control", true, false):
                        if node.is_visible_in_tree() and node.size.x > 0.0 and not node is ScrollBar:
                            var box: Rect2 = node.get_global_rect()
                            expect(box.end.x <= width + 1.0 and box.position.x >= -1.0, "%s %s fits" % [label, node])
                            if node is BaseButton:
                                expect(box.size.x + 0.5 >= MIN_PT and box.size.y + 0.5 >= MIN_PT, "%s %s is large enough" % [label, node.text])
                big.help.visible = false
                big.choices.visible = false
                await process_frame
                await process_frame
                if size.y > size.x and size.y != 640 and not large:
                    var bottom: float = big.next_button.get_global_rect().end.y
                    expect(bottom <= root.get_visible_rect().size.y - (NOTCH if size.y > size.x * 2 else -1.0), "%s: all controls on one screen (%.0f)" % [label, bottom])
    Display.clear_saved()
