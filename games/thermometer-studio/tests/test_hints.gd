extends SceneTree
## Thermometer hints: every level can be finished by reveals alone, each reveal sets
## one thermometer to its answer, an overfilled thermometer is pointed out without
## changing the board, and the real scene's Hint button nudges first, reveals
## second, and the reveal can be undone.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(90.0)
    watchdog.timeout.connect(func() -> void:
        push_error("hint test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _changed(before: Array, after: Array) -> int:
    var count := 0
    for i in range(before.size()):
        if before[i] != after[i]:
            count += 1
    return count


func _run() -> void:
    _clean()
    # Pure: reveals alone finish every level, one thermometer per reveal.
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var solution := Factory.reference_solution(index)
        var entries := Rules.blank(level)
        var must_change := 0
        for value in solution:
            if int(value) > 0:
                must_change += 1
        var steps := 0
        var ok := true
        while steps <= must_change:
            var hint := Hints.next_hint(level, entries, solution)
            if hint["kind"] == "none":
                break
            if hint["kind"] != "reveal":
                ok = false
                break
            var tube := int(hint["tube"])
            var before := entries.duplicate()
            if int(hint["value"]) != int(solution[tube]) or int(entries[tube]) >= int(hint["value"]) \
                    or hint["cells"] != [int(level["tubes"][tube][int(hint["value"]) - 1])] \
                    or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
                ok = false
                break
            entries[tube] = int(hint["value"])
            if _changed(before, entries) != 1:
                ok = false
                break
            steps += 1
        expect(ok and Rules.complete(level, entries), "level %d: reveals alone solve it" % (index + 1))
        expect(steps <= must_change, "level %d: reveals (%d) not more than thermometers to change (%d)" % [index + 1, steps, must_change])

    # Pure: an overfilled thermometer is pointed out and the board is left alone.
    var level0 := Factory.make(0)
    var solution0 := Factory.reference_solution(0)
    var wrong := Rules.blank(level0)
    var off := 0
    while int(solution0[off]) == 2:
        off += 1
    wrong[off] = int(solution0[off]) + 1
    var before_wrong := wrong.duplicate()
    var hint := Hints.next_hint(level0, wrong, solution0)
    expect(hint["kind"] == "mistake" and hint["tube"] == off, "an overfilled thermometer is pointed out")
    expect(hint["cells"] == [int(level0["tubes"][off][int(wrong[off]) - 1])], "the mistake points at the wrong square")
    expect(wrong == before_wrong, "pointing out a mistake changes nothing")

    # Scene: mistake, nudge, reveal, undo, repeated hints, solve note.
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

        # An overfilled thermometer on the board is the first thing the Hint points at.
        scene._set_entry(off, int(solution0[off]) + 1)
        var with_mistake: Array = scene.state["entries"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["entries"] == with_mistake, "a mistake press leaves the board unchanged")
        expect(scene.feedback.text.begins_with("This thermometer"), "a mistake press names the overfilled thermometer")
        expect(HintLog.used("0") == 0, "a mistake press is not counted as a reveal")
        scene._restart()

        var start: Array = scene.state["entries"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["entries"] == start, "first press only shows where to look")
        expect(scene.feedback.text.begins_with("Look at"), "first press explains where to look")
        hint_button.pressed.emit()
        expect(_changed(start, scene.state["entries"]) == 1, "second press sets exactly one thermometer")
        expect(HintLog.used("0") == 1, "the reveal is counted")
        scene._undo()
        expect(scene.state["entries"] == start, "Undo takes the hint back")
        for i in range(40):
            if Rules.complete(level0, scene.state["entries"]):
                break
            hint_button.pressed.emit()
            hint_button.pressed.emit()
        expect(Rules.complete(level0, scene.state["entries"]), "pressing Hint can finish the board")
        expect(scene.feedback.text.contains("Solved with"), "the solve message notes hints used")
        expect(hint_button.disabled, "Hint is off once the board is solved")
    scene.queue_free()
    await process_frame
    _clean()
    print("Thermometer hints: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
