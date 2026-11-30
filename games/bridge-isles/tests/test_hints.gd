extends SceneTree
## Bridge Isles hints: every level can be finished by reveals alone, each reveal adds
## exactly one bridge that the answer allows, mistakes are pointed out without changing
## the board, and the real scene's Hint button nudges first, reveals second, and the
## reveal can be undone.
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
    var watchdog := create_timer(60.0)
    watchdog.timeout.connect(func() -> void:
        push_error("hint test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _total(values: Array) -> int:
    var sum := 0
    for value in values:
        sum += int(value)
    return sum


func _run() -> void:
    _clean()
    # Pure: reveals alone finish every level, one bridge per reveal, never more than the answer.
    var plain_levels: Array = []
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var solution := Factory.reference_bridges(index)
        var entries := Rules.blank(level)
        var steps := _total(solution)
        var reveals := 0
        var ok := true
        var forced := true
        while reveals <= steps:
            var hint := Hints.next_hint(level, entries, solution)
            if hint["kind"] == "none":
                break
            var cell := int(hint["cells"][0]) if hint["cells"].size() == 1 else -1
            if hint["kind"] != "reveal" or cell < 0 or hint["area"].size() != 2 \
                    or int(hint["value"]) != int(entries[cell]) + 1 \
                    or int(hint["value"]) > int(solution[cell]) \
                    or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
                ok = false
                break
            if not bool(hint["forced"]):
                forced = false
            entries[cell] = int(hint["value"])
            reveals += 1
        expect(ok and Rules.complete(level, entries), "level %d: reveals alone solve it" % (index + 1))
        expect(reveals == steps, "level %d: one reveal per bridge (%d of %d)" % [index + 1, reveals, steps])
        if not forced:
            plain_levels.append(index)
    # These levels need a connectivity argument (a pair grown to full would cut islands
    # off), which the local counting rules do not cover; their nudge is a plain step.
    # Round N=180 (Gull Reach first, see tools/levelgen/bridge-isles.py): levels 14, 23, 37,
    # 42, 46, 51, 56, 59, 75, 104, 114, 118, 148, 156, 158 and 168. Any other change to this
    # list means the deduction rules or the board order changed.
    expect(plain_levels == [13, 22, 36, 41, 45, 50, 55, 58, 74, 103, 113, 117, 147, 155, 157, 167],
        "the plain (not forced) nudges are at levels 14, 23, 37, 42, 46, 51, 56, 59, 75, 104, 114, 118, 148, 156, 158, 168: %s" % str(plain_levels))

    # Pure: a wrong bridge is pointed out and the board is left alone.
    var over := Factory.make(0)
    var solution0 := Factory.reference_bridges(0)
    var wrong := Rules.blank(over)
    var extra := solution0.find(1)
    wrong[extra] = 2
    var before := wrong.duplicate()
    var hint := Hints.next_hint(over, wrong, solution0)
    expect(hint["kind"] == "mistake" and hint["cells"] == [extra], "a pair with too many bridges is pointed out")
    expect(wrong == before, "pointing out a mistake changes nothing")
    var level_zero := -1
    for index in range(Factory.COUNT):
        if solution_has_gap(Factory.reference_bridges(index)):
            level_zero = index
            break
    expect(level_zero >= 0, "some level has an unused pair to test a stray bridge")
    if level_zero >= 0:
        var stray_level := Factory.make(level_zero)
        var stray_solution := Factory.reference_bridges(level_zero)
        var stray := Rules.blank(stray_level)
        var gap := stray_solution.find(0)
        stray[gap] = 1
        expect(Hints.next_hint(stray_level, stray, stray_solution)["cells"] == [gap],
            "a bridge on a pair the answer leaves empty is pointed out")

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
        expect(scene.feedback.text.begins_with("Look at island"), "first press explains where to look")
        hint_button.pressed.emit()
        var changed := 0
        for i in range(start.size()):
            if scene.state["entries"][i] != start[i]:
                changed += 1
        expect(changed == 1, "second press adds exactly one bridge")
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
    print("Bridge Isles hints: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)


func solution_has_gap(solution: Array) -> bool:
    return solution.has(0)
