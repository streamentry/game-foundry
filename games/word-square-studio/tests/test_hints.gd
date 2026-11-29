extends SceneTree
## Word Square hints: every level can be finished by reveals alone, each reveal is one
## row the square can still finish with (the reference row when it fits), a row that
## cannot lead to a square is pointed out without changing the board, and the real
## scene's Hint button nudges first, reveals second, and the reveal can be undone.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
const Progress = preload("res://scripts/progress.gd")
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
    DailyBoard.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## True when some sequence of offered cards finishes the square from `entries`.
func _completable(level: Dictionary, entries: Array) -> bool:
    if Rules.complete(level, entries):
        return true
    var pos: int = entries.find(0)
    if pos < 0:
        return false
    for option in Rules.options(level, entries):
        var after: Array = entries.duplicate()
        after[pos] = option
        if _completable(level, after):
            return true
    return false


func _expect_dead_row(level: Dictionary, entries: Array, row: int, reference: Array) -> void:
    var before: Array = entries.duplicate()
    var hint := Hints.next_hint(level, entries, reference)
    expect(hint["kind"] == "mistake" and hint["cells"] == [row] and not str(hint["text"]).is_empty(),
        "level %d: row %d that cannot finish the square is pointed out" % [int(level["size"]), row + 1])
    expect(entries == before, "pointing out a dead row changes nothing")


func _run() -> void:
    _clean()
    # Pure: reveals alone finish every level, one row per reveal.
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var reference := Factory.reference_solution(index)
        var entries := Rules.blank(level)
        var size := int(level["size"])
        var steps := 0
        var ok := true
        while steps < size:
            var hint := Hints.next_hint(level, entries, reference)
            if hint["kind"] != "reveal":
                ok = false
                break
            var card := int(hint["value"])
            var after: Array = entries.duplicate()
            after[steps] = card
            var prefix_matches := true
            for r in range(steps):
                prefix_matches = prefix_matches and int(entries[r]) == int(reference[r])
            if not Rules.options(level, entries).has(card) or not _completable(level, after) \
                    or hint["cells"] != [steps] or str(hint["text"]).is_empty() \
                    or str(hint["reveal_text"]).is_empty() \
                    or (prefix_matches and card != int(reference[steps])):
                ok = false
                break
            entries = after
            steps += 1
        expect(ok and Rules.complete(level, entries), "level %d: reveals alone finish it" % (index + 1))
        expect(steps <= size, "level %d: reveals (%d) within the step budget" % [index + 1, steps])

    # Pure: a row that cannot finish the square is pointed out, and the board is left alone.
    var dead_rows := 0
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var reference := Factory.reference_solution(index)
        var blank := Rules.blank(level)
        for first in Rules.options(level, blank):
            var one: Array = blank.duplicate()
            one[0] = first
            if not _completable(level, one):
                dead_rows += 1
                _expect_dead_row(level, one, 0, reference)
                continue
            for second in Rules.options(level, one):
                var two: Array = one.duplicate()
                two[1] = second
                if not _completable(level, two):
                    dead_rows += 1
                    _expect_dead_row(level, two, 1, reference)
    expect(dead_rows > 0, "some levels have dead rows to check (%d)" % dead_rows)
    var level0 := Factory.make(0)
    expect(Hints.next_hint(level0, [2, 0, 0], Factory.reference_solution(0))["kind"] == "mistake",
        "ARE in row 1 of the first square cannot finish it")

    # Scene: dead row, nudge, reveal, undo, solve note.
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

        var wrong := -1
        for option in Rules.options(scene.level, scene.state["entries"]):
            var probe: Array = Rules.blank(scene.level)
            probe[0] = option
            if not _completable(scene.level, probe):
                wrong = option
                break
        if wrong > 0:
            scene._choose(wrong)
            var kept: Array = scene.state["entries"].duplicate()
            hint_button.pressed.emit()
            expect(scene.state["entries"] == kept, "a dead row is pointed out without changing the board")
            expect(scene.status_label.text.begins_with("Row 1 does not fit"), "the dead-row message names row 1")
            scene._undo()

        var start: Array = scene.state["entries"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["entries"] == start, "first press only shows where to look")
        expect(scene.status_label.text.begins_with("Row 1 is next"), "first press names the row to look at")
        hint_button.pressed.emit()
        var changed := 0
        for i in range(start.size()):
            if scene.state["entries"][i] != start[i]:
                changed += 1
        expect(changed == 1, "second press fills in exactly one row")
        expect(HintLog.used("0") == 1, "the reveal is counted")
        scene._undo()
        expect(scene.state["entries"] == start, "Undo takes the hint back")
        for i in range(20):
            if Rules.complete(scene.level, scene.state["entries"]):
                break
            hint_button.pressed.emit()
            hint_button.pressed.emit()
        expect(Rules.complete(scene.level, scene.state["entries"]), "pressing Hint can finish the board")
        expect(scene.status_label.text.contains("Solved with"), "the solve message notes hints used")
        expect(hint_button.disabled, "Hint is off once the board is solved")
    scene.queue_free()
    await process_frame
    _clean()
    print("hint checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
