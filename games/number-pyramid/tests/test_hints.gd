extends SceneTree
## Number Pyramid hints: every level can be finished by hints alone, each reveal is one
## correct bottom number, mistakes are pointed out without changing the board, and the
## real scene's Hint button nudges first, reveals second, and the reveal can be undone.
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


func _run() -> void:
    _clean()
    # Pure: hints alone finish every level, one correct bottom number per reveal.
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var solution := Factory.reference_solution(index)
        var entries := Rules.blank(level)
        var empty := 0
        for value in entries:
            if int(value) == 0:
                empty += 1
        var reveals := 0
        var ok := true
        while reveals <= solution.size():
            var hint := Hints.next_hint(level, entries, solution)
            if hint["kind"] == "none":
                break
            var stone := int(hint["cells"][0]) if not hint["cells"].is_empty() else -1
            if hint["kind"] != "reveal" or hint["cells"].size() != 1 \
                    or stone < 0 or int(entries[stone]) != 0 \
                    or int(hint["value"]) != int(solution[stone]) \
                    or not hint["area"].has(stone) \
                    or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
                ok = false
                break
            entries[stone] = int(hint["value"])
            reveals += 1
        expect(ok and Rules.complete(level, entries), "level %d: hints alone solve it" % (index + 1))
        expect(reveals <= empty and reveals == empty, "level %d: one reveal per empty stone (%d of %d)" % [index + 1, reveals, empty])

    # Pure: a wrong bottom number is pointed out and the board is left alone.
    var level0 := Factory.make(0)
    var solution0 := Factory.reference_solution(0)
    var wrong := Rules.blank(level0)
    var off := 0
    while int(wrong[off]) != 0:
        off += 1
    wrong[off] = (int(solution0[off]) % 9) + 1
    var before := wrong.duplicate()
    var hint := Hints.next_hint(level0, wrong, solution0)
    expect(hint["kind"] == "mistake" and hint["cells"] == [off], "a wrong bottom number is pointed out")
    expect(wrong == before, "pointing out a mistake changes nothing")
    expect(not str(hint["text"]).is_empty(), "the mistake has a message")
    var solved := solution0.duplicate()
    expect(Hints.next_hint(level0, solved, solution0)["kind"] == "none", "a solved board needs no hint")

    # Scene: nudge, reveal, undo, solve note.
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var button := scene.find_children("*", "Button", true, false).filter(
        func(b: Button) -> bool: return b.text == "Hint" and b.is_visible_in_tree())
    expect(button.size() == 1, "one Hint button on the play screen")
    if button.size() == 1:
        var hint_button: Button = button[0]
        expect(hint_button.custom_minimum_size.y >= 44.0, "Hint button is at least 44 pt tall")
        var start: Array = scene.state["entries"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["entries"] == start, "first press only shows where to look")
        expect(scene.feedback.text.begins_with("Look at"), "first press explains where to look")
        expect(scene.why.begins_with("Look at"), "the reason waits behind the ? button")
        hint_button.pressed.emit()
        var changed := 0
        for i in range(start.size()):
            if scene.state["entries"][i] != start[i]:
                changed += 1
        expect(changed == 1, "second press fills in exactly one bottom number")
        expect(HintLog.used("0") == 1, "the reveal is counted")
        scene._undo()
        expect(scene.state["entries"] == start, "Undo takes the hint back")
        for i in range(20):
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
