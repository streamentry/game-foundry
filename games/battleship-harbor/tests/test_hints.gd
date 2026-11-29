extends SceneTree
## Battleship Harbor hints: every level can be finished by reveals alone, each reveal
## places one correct ship square, mistakes are pointed out without changing the board,
## and the real scene's Hint button nudges first, reveals second, and Undo takes it back.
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


## First open square (entries 0) that is not a ship in the solution.
func _open_water(level: Dictionary, entries: Array, solution: Array) -> int:
    for i in range(25):
        if int(entries[i]) == 0 and not solution.has(i):
            return i
    return -1


func _run() -> void:
    _clean()
    # Pure: reveals alone finish every level, one correct ship square per reveal.
    for index in range(Factory.COUNT):
        var level := Factory.make(index)
        var solution := Rules.ship_cells(Factory.reference_solution(index))
        var entries := Rules.blank(level)
        var unplaced: int = solution.size() - Rules.ship_cells(entries).size()
        var steps := 0
        var ok := true
        while steps <= solution.size():
            var hint := Hints.next_hint(level, entries, solution)
            if hint["kind"] == "none":
                break
            var cell: int = int(hint["cells"][0]) if hint["cells"].size() == 1 else -1
            if hint["kind"] != "reveal" or cell < 0 or not solution.has(cell) \
                    or int(entries[cell]) != 0 or not hint["area"].has(cell) \
                    or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
                ok = false
                break
            entries[cell] = int(hint["value"])
            steps += 1
        expect(ok and Rules.complete(level, entries), "level %d: reveals alone solve it" % (index + 1))
        expect(steps == unplaced and steps <= 6, "level %d: one reveal per missing ship (%d)" % [index + 1, steps])

    # Pure: a ship on water, or water on a ship, is pointed out and the board is untouched.
    var level0 := Factory.make(0)
    var solution0 := Rules.ship_cells(Factory.reference_solution(0))
    var wrong := Rules.blank(level0)
    var off := _open_water(level0, wrong, solution0)
    wrong[off] = Hints.SHIP
    var before := wrong.duplicate()
    var hint := Hints.next_hint(level0, wrong, solution0)
    expect(hint["kind"] == "mistake" and hint["cells"] == [off], "a ship on water is pointed out")
    expect(wrong == before, "pointing out a mistake changes nothing")
    var dotted := Rules.blank(level0)
    dotted[int(solution0[0])] = Hints.WATER
    expect(Hints.next_hint(level0, dotted, solution0)["kind"] == "mistake", "water on a ship square is pointed out")

    # Scene: nudge, reveal, undo, mistake, solve note.
    _clean()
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

        var water := _open_water(scene.level, start, solution0)
        scene._tap(water)
        var wrong_board: Array = scene.state["entries"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["entries"] == wrong_board, "a mistake press leaves the board as the player left it")
        expect(scene.status_label.text.begins_with("This square is water"), "a mistake is named in the status line")
        scene._undo()
        expect(scene.state["entries"] == start, "Undo removes the wrong mark")

        hint_button.pressed.emit()
        expect(scene.state["entries"] == start, "first press only shows where to look")
        expect(scene.status_label.text.begins_with("Look at"), "first press explains where to look")
        hint_button.pressed.emit()
        var changed := 0
        for i in range(start.size()):
            if scene.state["entries"][i] != start[i]:
                changed += 1
        expect(changed == 1, "second press fills in exactly one ship square")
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
    print("Battleship hints: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
