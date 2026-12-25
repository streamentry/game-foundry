extends SceneTree
## The journey board under a finger: a drag lays a rectangle, one laid over others takes their
## place, a tap lifts one, every change is one Undo step, and only a finished garden flowers.

const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Rules = preload("res://scripts/rectangle_rules.gd")
const GardenMap = preload("res://scripts/garden_map.gd")
const FUZZ_MOVES: int = 600
var checks: int = 0
var failures: int = 0
var app: Node


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    create_timer(90.0).timeout.connect(func() -> void:
        push_error("journey drag watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _frames(count: int) -> void:
    for i in range(count):
        await process_frame


func _point(row: int, col: int) -> Vector2:
    return app.cell_buttons[row * int(app.puzzle["size"]) + col].get_global_rect().get_center()


func _mouse(at: Vector2, pressed: bool) -> void:
    var event := InputEventMouseButton.new()
    event.button_index = MOUSE_BUTTON_LEFT
    event.pressed = pressed
    event.position = at
    event.global_position = at
    root.push_input(event, true)


func _drag(rect: Array) -> void:
    var from: Vector2 = _point(rect[0], rect[1])
    var to: Vector2 = _point(rect[0] + rect[2] - 1, rect[1] + rect[3] - 1)
    _mouse(from, true)
    var move := InputEventMouseMotion.new()
    move.position = to
    move.global_position = to
    move.relative = to - from
    move.button_mask = MOUSE_BUTTON_MASK_LEFT
    root.push_input(move, true)
    _mouse(to, false)


func _tap(row: int, col: int) -> void:
    _mouse(_point(row, col), true)
    _mouse(_point(row, col), false)


func _open(level: int) -> void:
    Progress.change_level(app.state, level)
    app._load_puzzle()
    await _frames(2)


func _run() -> void:
    _clean()
    root.size = Vector2i(414, 896)
    app = load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    await _frames(4)
    app._set_reduced_motion(true)
    await _check_first_garden()
    await _check_replacing()
    await _check_hint_marks()
    await _check_review_fixes()
    await _check_last_garden()
    await _check_language_change()
    _check_colours()
    await _fuzz()
    app.queue_free()
    await _frames(2)
    _clean()
    print("journey drag: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)


func _check_first_garden() -> void:
    var beds: Array = Factory.solution(0)
    _drag(beds[0])
    expect(app.state["rectangles"] == [beds[0]], "a drag lays the rectangle")
    expect(app.touch.rects == [beds[0]], "the board shows it as a bed")
    expect(app.touch.bloom == 0.0, "nothing flowers yet")
    _tap(beds[0][0], beds[0][1])
    expect(app.state["rectangles"].is_empty() and app.starting_cell < 0, "a tap lifts it")
    app._undo()
    expect(app.state["rectangles"] == [beds[0]], "Undo brings the lifted one back")
    app._undo()
    expect(app.state["rectangles"].is_empty() and app.history.is_empty(), "Undo takes the drag back")

    _tap(0, 0)
    expect(app.starting_cell == 0, "a tap on lawn chooses the first corner")
    _drag(beds[0])
    expect(app.starting_cell < 0 and app.state["rectangles"] == [beds[0]], "a drag ends a waiting corner")
    app._restart()

    var steps: int = app.history.size()
    _drag([0, 0, 4, 4])
    expect(app.state["rectangles"].is_empty() and app.history.size() == steps, "a wrong rectangle changes nothing")
    expect(app.status.text != "", "and the game says why")

    for bed in beds:
        _drag(bed)
    expect(Rules.complete(app.puzzle, app.state["rectangles"]), "drags finish the garden")
    expect(app.touch.bloom == 1.0 and app.touch.locked, "the finished garden is in flower")
    _drag(beds[0])
    _tap(beds[0][0], beds[0][1])
    expect(app.state["rectangles"].size() == beds.size(), "a finished garden stays finished")
    app._undo()
    expect(app.touch.bloom == 0.0 and not app.touch.locked, "Undo takes the flowers away")
    _drag(beds.back())
    expect(app.touch.bloom == 1.0, "and it flowers again")
    app._next()
    await _frames(2)
    expect(int(app.state["level"]) == 1 and app.touch.bloom == 0.0 and not app.touch.locked, "the next garden is lawn")


## Finds a garden where another legal rectangle overlaps one of the solution.
func _check_replacing() -> void:
    await _open(30)
    var beds: Array = Factory.solution(30)
    var n: int = app.puzzle["size"]
    var other: Array = []
    for height in range(1, n + 1):
        for width in range(1, n + 1):
            for row in range(n - height + 1):
                for col in range(n - width + 1):
                    var rect: Array = [row, col, height, width]
                    if not beds.has(rect) and height * width > 1 and Rules.valid_rectangle(app.puzzle, [], rect) == "" \
                            and Rules.valid_rectangle(app.puzzle, beds, rect) != "":
                        other = rect
    expect(not other.is_empty(), "garden 31 has a second legal rectangle to try")
    _drag(other)
    var hit: Array = beds.filter(func(bed: Array) -> bool: return Rules.valid_rectangle(app.puzzle, [other], bed) != "")
    var bed: Array = hit[0]
    _drag(bed)
    expect(app.state["rectangles"] == [bed], "a rectangle laid over another takes its place")
    app._undo()
    expect(app.state["rectangles"] == [other], "one Undo brings the old one back")


func _check_hint_marks() -> void:
    await _open(5)
    app._hint()
    expect(app.touch.marked_clue >= 0, "the first press circles the number")
    expect(app.help.why != "", "and the reason is kept for the help sheet")
    app._hint()
    expect(app.state["rectangles"].size() == 1 and app.touch.marked_clue < 0, "the second lays it and clears the mark")


## Faults an independent review found on 2026-12-26.
func _check_review_fixes() -> void:
    await _open(5)
    var beds: Array = Factory.solution(5)
    var wide: Array = beds.filter(func(bed: Array) -> bool: return bed[2] * bed[3] > 1)[0]
    var first: int = int(wide[0]) * int(app.puzzle["size"]) + int(wide[1])
    expect(app.cell_buttons[first].accessibility_description.contains("corner"), "lawn is offered as a corner")
    _drag(wide)
    expect(app.cell_buttons[first].accessibility_description.contains("lift"), "a bed is offered to be lifted")

    # A tap that slips a few pixels over the edge of a square is still a tap.
    var step := Vector2(1, 0) if wide[3] > 1 else Vector2(0, 1)
    var edge: Vector2 = _point(wide[0], wide[1]) + step * (app.cell_side * 0.5 - 2.0)
    _mouse(edge, true)
    var slip := InputEventMouseMotion.new()
    slip.position = edge + step * 6.0
    slip.global_position = slip.position
    slip.button_mask = MOUSE_BUTTON_MASK_LEFT
    root.push_input(slip, true)
    _mouse(slip.position, false)
    expect(app.state["rectangles"].is_empty() and app.starting_cell < 0, "a slipping tap lifts the bed")

    _drag(wide)
    app._restart()
    expect(app.state["rectangles"].is_empty(), "Restart empties the garden")
    app._undo()
    expect(app.state["rectangles"] == [wide], "and Undo brings it back")

    # A second finger opens the help sheet in the middle of a drag.
    _mouse(_point(0, 0), true)
    var move := InputEventMouseMotion.new()
    move.position = _point(2, 2)
    move.global_position = move.position
    move.button_mask = MOUSE_BUTTON_MASK_LEFT
    root.push_input(move, true)
    app._open_help()
    expect(not app.touch._pressing, "opening the help drops the drag")
    app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
    expect(not app.help.visible and app.journey_view.visible, "Android's Back closes the help")
    _mouse(_point(2, 2), false)
    expect(app.state["rectangles"] == [wide], "and nothing was laid")

    app._open_map()
    expect(app.go_back() and not app.map_overlay.visible, "Back closes the map")
    app._open_languages()
    expect(app.go_back() and not app.language_list.visible, "Back closes the languages")
    app._open_big()
    app.big_gardens._open_help()
    expect(app.go_back() and app.big_gardens.visible, "Back closes the help of Big gardens first")
    expect(app.go_back() and not app.big_gardens.visible, "then Big gardens")
    expect(not app.go_back(), "on the journey Back may leave the game")
    expect(not app.get_tree().quit_on_go_back, "and the game decides, not the engine")

    for bed in beds:
        _drag(bed)
    app.status.text = ""
    _tap(0, 0)
    expect(app.status.text != "", "a tap on a finished garden gets an answer")


func _check_last_garden() -> void:
    var last: int = Factory.COUNT - 1
    app.state["unlocked"] = Factory.COUNT
    await _open(last)
    for bed in Factory.solution(last):
        _drag(bed)
    expect(Rules.complete(app.puzzle, app.state["rectangles"]), "garden 100 is finished by dragging")
    await _open(0)
    app._open_map()
    app.map_chapter = GardenMap.chapter_count(Factory.COUNT) - 1
    app._refresh_map()
    expect(app.map_grid.get_child(9).accessibility_name == "Garden 100, Solved", "garden 100 still reads Solved")
    app._close_map()


func _check_language_change() -> void:
    await _open(3)
    var bed: Array = Factory.solution(3)[0]
    _drag(bed)
    app.set_language("de")
    await _frames(4)
    expect(app.touch.rects == [bed], "the beds stay through a language change")
    app._undo()
    expect(app.state["rectangles"].is_empty(), "and so does Undo")
    _drag(bed)
    expect(app.state["rectangles"] == [bed], "the rebuilt board still takes a drag")
    app.set_language("")
    await _frames(4)


## Beds that touch differ in colour wherever eight colours allow it, on every finished garden.
func _check_colours() -> void:
    var clashes: int = 0
    for level in range(Factory.COUNT):
        var beds: Array = Factory.solution(level)
        var paints: Array = app.touch.bed_paints(beds)
        for i in range(beds.size()):
            for j in range(i):
                var a: Array = beds[i]
                var near: Array = [a[0] - 1, a[1] - 1, a[2] + 2, a[3] + 2]
                if paints[i] == paints[j] and app.Solver.overlaps(near, beds[j]):
                    clashes += 1
    expect(clashes == 0, "no two touching beds share a colour (%d do)" % clashes)
    var beds: Array = Factory.solution(60)
    expect(app.touch.bed_paints(beds).slice(0, 4) == app.touch.bed_paints(beds.slice(0, 4)), "beds keep their colour as others come")


func _state() -> String:
    return JSON.stringify([app.state, app.starting_cell, app.history.size()])


func _fuzz() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261226
    var wrong: int = 0
    var changed: int = 0
    for i in range(FUZZ_MOVES):
        if i % 40 == 0:
            await _open(rng.randi_range(0, Factory.COUNT - 1))
        var n: int = app.puzzle["size"]
        var before: String = _state()
        if rng.randf() < 0.35:
            _tap(rng.randi_range(0, n - 1), rng.randi_range(0, n - 1))
        elif rng.randf() < 0.6:
            var beds: Array = Factory.solution(int(app.state["level"]))
            _drag(beds[rng.randi_range(0, beds.size() - 1)])
        else:
            var row: int = rng.randi_range(0, n - 1)
            var col: int = rng.randi_range(0, n - 1)
            _drag([row, col, rng.randi_range(1, n - row), rng.randi_range(1, n - col)])
        if app.starting_cell < 0 and app.touch.rects != app.state["rectangles"]:
            wrong += 1
            print("not shown: ", app.touch.rects, " / ", app.state["rectangles"])
        if not Rules.valid_placements(app.puzzle, app.state["rectangles"]):
            wrong += 1
        if _state() == before or app.history.size() >= app.HISTORY_LIMIT:
            continue
        changed += 1
        var after: String = JSON.stringify([app.state["rectangles"], app.starting_cell])
        app._undo()
        if _state() != before:
            wrong += 1
            print("undo differs: ", before, " -> ", after, " -> ", _state())
        if JSON.stringify([app.state["rectangles"], app.starting_cell]) == after:
            wrong += 1
        # Play on from the next position now and then, so boards fill up.
        if rng.randf() < 0.7:
            var kept: Array = JSON.parse_string(after)[0]
            for rect in kept:
                var whole: Array = rect.map(func(value: float) -> int: return int(value))
                if not app.state["rectangles"].has(whole):
                    app._lay(whole, app.board_box)
    expect(changed > FUZZ_MOVES / 4, "the fuzz made real moves (%d)" % changed)
    expect(wrong == 0, "every move is legal, shown and undone in one step (%d wrong)" % wrong)
