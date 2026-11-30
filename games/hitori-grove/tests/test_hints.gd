extends SceneTree
## Hitori Grove hints: every level can be finished by hints alone, each reveal is one
## correct shade, mistakes are pointed out without changing the board, and the real
## scene's Hint button nudges first, reveals second, and the reveal can be undone.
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
    # Pure: hints alone finish every level, one correct shade per reveal.
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var solution := Factory.reference_shades(index)
        var entries := Rules.blank(level)
        var steps := 0
        var ok := true
        while steps <= solution.size():
            var hint := Hints.next_hint(level, entries, solution)
            if hint["kind"] == "none":
                break
            if hint["kind"] != "reveal" or hint["cells"].size() != 1 \
                    or not solution.has(int(hint["cells"][0])) or not hint["area"].has(hint["cells"][0]) \
                    or int(hint["value"]) != Hints.SHADE \
                    or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
                ok = false
                break
            var before: Array = entries.duplicate()
            entries[int(hint["cells"][0])] = int(hint["value"])
            var changed := 0
            for i in range(entries.size()):
                if entries[i] != before[i]:
                    changed += 1
            if changed != 1:
                ok = false
                break
            steps += 1
        expect(ok and Rules.complete(level, entries), "level %d: hints alone solve it" % (index + 1))
        expect(steps == solution.size(), "level %d: one reveal per shade (%d)" % [index + 1, steps])

    # Pure: mistakes are pointed out and the board is left alone.
    var level0 := Factory.make(0)
    var solution0 := Factory.reference_shades(0)
    var wrong := Rules.blank(level0)
    var off := 0
    while solution0.has(off):
        off += 1
    wrong[off] = Hints.SHADE
    var before_wrong: Array = wrong.duplicate()
    var hint := Hints.next_hint(level0, wrong, solution0)
    expect(hint["kind"] == "mistake" and hint["cells"] == [off], "a shade on a white square is pointed out")
    expect(wrong == before_wrong, "pointing out a mistake changes nothing")
    var kept := Rules.blank(level0)
    kept[int(solution0[0])] = Hints.KEEP
    expect(Hints.next_hint(level0, kept, solution0)["kind"] == "mistake", "a keep mark on a shaded square is pointed out")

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
        expect(scene.status_label.text.begins_with("Look at "), "first press explains where to look")
        hint_button.pressed.emit()
        var changed := 0
        for i in range(start.size()):
            if scene.state["entries"][i] != start[i]:
                changed += 1
        expect(changed == 1 and scene.state["entries"].count(Hints.SHADE) == 1, "second press shades exactly one square")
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
