extends SceneTree
## Futoshiki Terrace hints: every level can be finished by hints alone, each reveal
## is one correct number, mistakes are pointed out without changing the board, and
## the real scene's Hint button nudges first, reveals second, and the reveal can be undone.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(30.0)
    watchdog.timeout.connect(func() -> void:
        push_error("hint test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _run() -> void:
    _clean()
    # Pure: hints alone finish every level, one correct number per reveal.
    for index in range(Factory.COUNT):
        var level: Dictionary = Factory.make(index)
        var solution: Array = Factory.reference_answer(index)
        var entries: Array = Rules.blank(level)
        var empty_start: int = 0
        for value in entries:
            if int(value) == 0:
                empty_start += 1
        var steps: int = 0
        var ok: bool = true
        while steps <= empty_start:
            var hint: Dictionary = Hints.next_hint(level, entries, solution)
            if hint["kind"] == "none":
                break
            if hint["kind"] != "reveal" or hint["cells"].size() != 1:
                ok = false
                break
            var cell: int = int(hint["cells"][0])
            if entries[cell] != 0 or int(hint["value"]) != int(solution[cell]) \
                    or not hint["area"].has(cell) \
                    or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
                ok = false
                break
            entries[cell] = int(hint["value"])
            steps += 1
        expect(ok and Rules.complete(level, entries), "level %d: hints alone solve it" % (index + 1))
        expect(steps == empty_start, "level %d: one reveal per empty square (%d of %d)" % [index + 1, steps, empty_start])

    # Pure: the first hint on every board is a plain reveal of the right number, worded
    # without an either/or guess; and hints alone finish each board within 16 presses.
    for index in range(Factory.COUNT):
        var level_i: Dictionary = Factory.make(index)
        var solution_i: Array = Factory.reference_answer(index)
        var first: Dictionary = Hints.next_hint(level_i, Rules.blank(level_i), solution_i)
        expect(first["kind"] == "reveal", "level %d: the first hint reveals a number" % (index + 1))
        if first["kind"] == "reveal":
            var first_cell: int = int(first["cells"][0])
            expect(int(first["value"]) == int(solution_i[first_cell]), "level %d: the first hint's number is right" % (index + 1))
            expect(not str(first["text"]).is_empty() and not str(first["text"]).contains(" or "), "level %d: the first hint has no either/or wording" % (index + 1))
        var play: Array = Rules.blank(level_i)
        var presses: int = 0
        var never_mistake: bool = true
        while presses < 16 and not Rules.complete(level_i, play):
            var press: Dictionary = Hints.next_hint(level_i, play, solution_i)
            if press["kind"] != "reveal":
                never_mistake = press["kind"] != "mistake"
                break
            play[int(press["cells"][0])] = int(press["value"])
            presses += 1
        expect(never_mistake and Rules.complete(level_i, play) and play == solution_i,
            "level %d: hints alone finish it within 16 presses (%d)" % [index + 1, presses])

    # Pure: a mistake comes before a deduction, even when a deduction is available.
    var level1: Dictionary = Factory.make(0)
    var solution1: Array = Factory.reference_answer(0)
    var mixed: Array = Rules.blank(level1)
    var first_reveal: Dictionary = Hints.next_hint(level1, mixed, solution1)
    mixed[int(first_reveal["cells"][0])] = int(first_reveal["value"])
    for i in range(16):
        if int(mixed[i]) == 0 and i != int(first_reveal["cells"][0]):
            mixed[i] = int(solution1[i]) % 4 + 1
            break
    expect(Hints.next_hint(level1, mixed, solution1)["kind"] == "mistake", "a mistake comes before a deduction")

    # Pure: a solved board has nothing left to hint.
    var level0: Dictionary = Factory.make(0)
    var solution0: Array = Factory.reference_answer(0)
    expect(Hints.next_hint(level0, solution0.duplicate(), solution0)["kind"] == "none", "solved board gives no hint")

    # Pure: a wrong number is pointed out and the board is left alone.
    var wrong: Array = Rules.blank(level0)
    var spot: int = -1
    for i in range(16):
        if not Rules.givens(level0).has(i):
            spot = i
            break
    wrong[spot] = int(solution0[spot]) % 4 + 1
    var before: Array = wrong.duplicate()
    var mistake: Dictionary = Hints.next_hint(level0, wrong, solution0)
    expect(mistake["kind"] == "mistake" and mistake["cells"] == [spot], "a wrong number is pointed out")
    expect(not str(mistake["text"]).is_empty(), "a mistake has text")
    expect(wrong == before, "pointing out a mistake changes nothing")

    # Scene: nudge, reveal, undo, solve note.
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var buttons: Array = scene.find_children("*", "Button", true, false).filter(
        func(b: Button) -> bool: return b.text == "Hint")
    expect(buttons.size() == 1, "one Hint button")
    if buttons.size() == 1:
        var hint_button: Button = buttons[0]
        expect(hint_button.custom_minimum_size.y >= 44.0, "Hint button is at least 44 pt tall")
        var start: Array = scene.state["entries"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["entries"] == start, "first press only shows where to look")
        expect(scene.feedback.text.begins_with("Look at row"), "first press explains where to look")
        hint_button.pressed.emit()
        var changed: int = 0
        for i in range(start.size()):
            if scene.state["entries"][i] != start[i]:
                changed += 1
        expect(changed == 1, "second press fills in exactly one number")
        expect(HintLog.used("0") == 1, "the reveal is counted")
        scene._undo()
        expect(scene.state["entries"] == start, "Undo takes the hint back")
        for i in range(40):
            if Rules.complete(scene.level, scene.state["entries"]):
                break
            hint_button.pressed.emit()
            hint_button.pressed.emit()
        expect(Rules.complete(scene.level, scene.state["entries"]), "pressing Hint can finish the board")
        expect(scene.feedback.text.contains("Solved with"), "the solve message notes hints used")
        expect(hint_button.disabled, "Hint is off once the board is solved")
    scene.queue_free()
    await process_frame
    _clean()
    print("hint checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
