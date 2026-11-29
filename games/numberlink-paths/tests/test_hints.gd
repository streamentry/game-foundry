extends SceneTree
## Numberlink hints: every level can be finished by hints alone, each reveal paints one
## correct square with its pen, a wrong pen is pointed out without changing the board,
## and the real scene's Hint button nudges first, reveals second, and the reveal can be undone.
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
    var watchdog := create_timer(30.0)
    watchdog.timeout.connect(func() -> void:
        push_error("hint test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _run() -> void:
    _clean()
    # Pure: hints alone finish every level, one correct square per reveal.
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var solution := Factory.reference_solution(index)
        var entries := Rules.blank(level)
        var needed: int = solution.size() - 2 * Rules.pair_count(level)
        var steps := 0
        var ok := true
        while steps <= needed:
            var hint := Hints.next_hint(level, entries, solution)
            if hint["kind"] == "none":
                break
            var cell: int = int(hint["cells"][0]) if hint["cells"].size() == 1 else -1
            if hint["kind"] != "reveal" or cell < 0 \
                    or int(solution[cell]) != int(hint["value"]) or int(entries[cell]) != 0 \
                    or not hint["area"].has(cell) \
                    or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
                ok = false
                break
            entries[cell] = int(hint["value"])
            steps += 1
        expect(ok and Rules.complete(level, entries), "level %d: hints alone solve it" % (index + 1))
        expect(steps == needed, "level %d: one reveal per square the player paints (%d)" % [index + 1, steps])
        expect(Hints.next_hint(level, entries, solution)["kind"] == "none",
            "level %d: a solved board has no hint" % (index + 1))

    # Pure: a square painted with the wrong pen is pointed out and the board is left alone.
    var level0 := Factory.make(0)
    var solution0 := Factory.reference_solution(0)
    var wrong := Rules.blank(level0)
    var off := 0
    while int(wrong[off]) != 0:
        off += 1
    var wrong_pen: int = 2 if int(solution0[off]) == 1 else 1
    wrong[off] = wrong_pen
    var before := wrong.duplicate()
    var hint := Hints.next_hint(level0, wrong, solution0)
    expect(hint["kind"] == "mistake" and hint["cells"] == [off], "a square with the wrong pen is pointed out")
    expect(wrong == before, "pointing out a mistake changes nothing")

    # Scene: nudge, reveal, undo, solve note.
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var button := scene.find_children("*", "Button", true, false).filter(
        func(b: Button) -> bool: return b.text == "Hint")
    expect(button.size() == 1, "one Hint button")
    if button.size() == 1:
        var hint_button: Button = button[0]
        expect(hint_button.custom_minimum_size.y >= 44.0, "Hint button is at least 44 pt tall")
        var start: Array = scene.state["entries"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["entries"] == start, "first press only shows where to look")
        expect(scene.status_label.text.begins_with("Look at pen"), "first press explains where to look")
        hint_button.pressed.emit()
        var changed := 0
        for i in range(start.size()):
            if scene.state["entries"][i] != start[i]:
                changed += 1
        expect(changed == 1, "second press paints exactly one square")
        expect(HintLog.used("0") == 1, "the reveal is counted")
        scene._undo()
        expect(scene.state["entries"] == start, "Undo takes the hint back")
        for i in range(60):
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
