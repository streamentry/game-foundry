extends SceneTree
## Takuzu hints: every level can be finished by hints alone, each reveal is one correct
## square, a wrong token is pointed out without changing the board, and the real scene's
## Hint button nudges first, reveals second, and the reveal can be undone.
const Factory = preload("res://scripts/puzzle_factory.gd")
const Rules = preload("res://scripts/binary_rules.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Store = preload("res://scripts/progress_store.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(60.0)
    watchdog.timeout.connect(func() -> void:
        push_error("hint test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    if FileAccess.file_exists(Store.SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Store.SAVE_PATH))


@warning_ignore("integer_division")
static func _put(board: Array, cell: int, value: int) -> void:
    var n: int = board.size()
    board[cell / n][cell % n] = value


@warning_ignore("integer_division")
static func _value(board: Array, cell: int) -> int:
    var n: int = board.size()
    return int(board[cell / n][cell % n])


static func _blanks(board: Array) -> int:
    var count := 0
    for row in board:
        count += row.count(-1)
    return count


static func _diff(a: Array, b: Array) -> Array:
    var out: Array = []
    var n: int = a.size()
    for cell in range(n * n):
        if _value(a, cell) != _value(b, cell):
            out.append(cell)
    return out


func _run() -> void:
    _clean()
    # Pure: hints alone finish every level, one correct square per reveal.
    for index in range(Factory.COUNT):
        var level := Factory.make_level(index)
        expect(not level.is_empty(), "level %d loads" % (index + 1))
        if level.is_empty():
            continue
        var solution: Array = level["solution"]
        var board: Array = level["givens"].duplicate(true)
        var blanks := _blanks(board)
        var reveals := 0
        var ok := true
        while reveals <= blanks:
            var hint: Dictionary = Hints.next_hint(board, solution)
            if hint["kind"] == "none":
                break
            if hint["kind"] != "reveal" or hint["cells"].size() != 1 \
                    or not hint["area"].has(hint["cells"][0]) \
                    or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
                ok = false
                break
            var cell := int(hint["cells"][0])
            var before: Array = board.duplicate(true)
            _put(board, cell, int(hint["value"]))
            if _value(solution, cell) != int(hint["value"]) or _diff(before, board) != [cell]:
                ok = false
                break
            reveals += 1
        expect(ok and Rules.is_solved(board) and board == solution, "level %d: hints alone solve it" % (index + 1))
        expect(reveals <= blanks, "level %d: no more reveals (%d) than squares to fill (%d)" % [index + 1, reveals, blanks])

    # Pure: a wrong token is pointed out and the board is left alone.
    var level0: Dictionary = Factory.make_level(0)
    var solution0: Array = level0["solution"]
    var wrong: Array = level0["givens"].duplicate(true)
    var off := -1
    for cell in range(solution0.size() * solution0.size()):
        if _value(wrong, cell) == -1:
            off = cell
            break
    _put(wrong, off, 1 - _value(solution0, off))
    var before_wrong: Array = wrong.duplicate(true)
    var mistake: Dictionary = Hints.next_hint(wrong, solution0)
    expect(mistake["kind"] == "mistake" and mistake["cells"] == [off], "a wrong token is pointed out")
    expect(wrong == before_wrong, "pointing out a mistake changes nothing")

    # Every hint names the rule that found it; a finished board names "none".
    expect(str(mistake.get("rule", "")) == "mistake", "a mistake names its rule")
    for index in range(Factory.COUNT):
        var rule_level: Dictionary = Factory.make_level(index)
        if rule_level.is_empty():
            continue
        var rule_hint: Dictionary = Hints.next_hint(rule_level["givens"], rule_level["solution"])
        expect(typeof(rule_hint.get("rule")) == TYPE_STRING and not str(rule_hint["rule"]).is_empty(),
            "level %d: the hint names its rule" % (index + 1))
    var finished: Array = Factory.make_level(0)["solution"].duplicate(true)
    expect(str(Hints.next_hint(finished, finished).get("rule", "")) == "none", "a finished board names rule none")

    # Line rule: pattern and half find nothing, but row 3 has one legal finish that fixes column 1 to 1.
    var line_board: Array = [
        [-1, -1, -1, -1, 0, -1],
        [0, 1, 0, 1, -1, -1],
        [-1, 0, -1, -1, 1, 0],
        [-1, -1, -1, -1, -1, -1],
        [-1, -1, -1, -1, 0, 1],
        [-1, -1, 1, 0, -1, -1],
    ]
    expect(Hints._pattern_step(line_board).is_empty() and Hints._half_step(line_board).is_empty(),
        "line case: the pattern and half rules find nothing")
    var line_hint: Dictionary = Hints._line_step(line_board)
    expect(str(line_hint.get("rule", "")) == "line", "the line rule names itself")
    expect(line_hint.get("cells") == [12] and int(line_hint.get("value", -1)) == 1,
        "line rule: Row 3, column 1 is 1")
    expect(str(line_hint.get("text", "")).length() > 0 and str(line_hint.get("reveal_text", "")).length() > 0,
        "line rule has nudge and reveal text")

    # Twin rule: Row 4 with columns 1 and 2 open can only finish as Row 1 unless it is 0 at column 1.
    var twin_board: Array = [
        [1, 0, 1, 0, 1, 0],
        [-1, -1, -1, 1, 0, 1],
        [-1, 1, 0, 1, -1, -1],
        [-1, -1, 1, 0, 1, 0],
        [-1, -1, -1, 0, -1, -1],
        [-1, -1, -1, 1, 0, -1],
    ]
    expect(Hints._line_step(twin_board).is_empty(), "twin case: the line rule finds nothing")
    var twin_hint: Dictionary = Hints._twin_step(twin_board)
    expect(str(twin_hint.get("rule", "")) == "twin", "the twin rule names itself")
    expect(twin_hint.get("cells") == [18] and int(twin_hint.get("value", -1)) == 0,
        "twin rule: Row 4, column 1 is 0")
    var twin_area: Array = twin_hint.get("area", [])
    expect(twin_area.has(18) and twin_area.has(0) and twin_area.has(5),
        "twin rule highlights Row 4 and the complete Row 1")

    # Scene: nudge, reveal, undo, solve note.
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var buttons := scene.find_children("*", "Button", true, false).filter(
        func(b: Button) -> bool: return b.text == "Hint")
    expect(buttons.size() == 1, "one Hint button")
    if buttons.size() == 1:
        var hint_button: Button = buttons[0]
        expect(hint_button.custom_minimum_size.y >= 44.0, "Hint button is at least 44 pt tall")
        var start: Array = scene.board.duplicate(true)
        hint_button.pressed.emit()
        expect(scene.board == start, "first press only points at the next step")
        expect(scene.status_label.text.begins_with("Row ") or scene.status_label.text.begins_with("Column "),
            "first press says where to look")
        hint_button.pressed.emit()
        expect(_diff(start, scene.board).size() == 1, "second press fills in exactly one square")
        expect(HintLog.used(scene._hint_key()) == 1, "the reveal is counted")
        scene._undo()
        expect(scene.board == start, "Undo takes the hint back")
        for i in range(40):
            if Rules.is_solved(scene.board):
                break
            hint_button.pressed.emit()
            hint_button.pressed.emit()
        expect(Rules.is_solved(scene.board), "pressing Hint can finish the board")
        expect(scene.status_label.text.contains("Solved with"), "the solve message notes hints used")
        expect(hint_button.disabled, "Hint is off once the board is solved")
    scene.queue_free()
    await process_frame
    _clean()
    print("hint checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
