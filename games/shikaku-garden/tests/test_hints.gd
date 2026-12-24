extends SceneTree
const DailyBoard = preload("res://scripts/daily_board.gd")
## Shikaku Garden hints: every garden can be finished by hints alone, each reveal
## places one correct rectangle, a wrong rectangle is pointed out without changing
## the board, and the real scene's Hint button nudges first, reveals second, and
## the reveal can be undone.

const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rectangle_rules.gd")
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
    DailyBoard.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## First board rectangle that is legal on its own but not in the solution.
func _wrong_rectangle(puzzle: Dictionary, solution: Array) -> Array:
    var n: int = puzzle["size"]
    for row in range(n):
        for col in range(n):
            for height in range(1, n + 1):
                for width in range(1, n + 1):
                    var rect: Array = [row, col, height, width]
                    if Rules.valid_rectangle(puzzle, [], rect).is_empty() and not solution.has(rect):
                        return rect
    return []


func _run() -> void:
    _clean()
    # Pure: hints alone finish every garden, one correct rectangle per reveal.
    for index in range(Factory.COUNT):
        var puzzle := Factory.make(index)
        var solution := Factory.solution(index)
        var placed: Array = []
        var steps := 0
        var ok := true
        while steps <= solution.size():
            var hint := Hints.next_hint(puzzle, placed, solution)
            if hint["kind"] == "none":
                break
            if hint["kind"] != "reveal" or not solution.has(hint["rect"]) \
                    or hint["cells"].size() != 1 or not hint["area"].has(hint["cells"][0]) \
                    or str(hint["text"]).is_empty() or str(hint["reveal_text"]).is_empty():
                ok = false
                break
            var outcome := Rules.place(puzzle, placed, hint["rect"])
            if not outcome["ok"]:
                ok = false
                break
            steps += 1
            if placed.size() != steps:
                ok = false
                break
        expect(ok and Rules.complete(puzzle, placed), "garden %d: hints alone solve it" % (index + 1))
        expect(steps == puzzle["clues"].size(), "garden %d: one reveal per number (%d)" % [index + 1, steps])

    # Pure: a wrong rectangle is pointed out and the board is left alone.
    var puzzle0 := Factory.make(0)
    var solution0 := Factory.solution(0)
    var wrong_rect := _wrong_rectangle(puzzle0, solution0)
    expect(not wrong_rect.is_empty(), "a wrong rectangle exists for garden 1")
    var wrong: Array = [wrong_rect]
    var before := wrong.duplicate(true)
    var hint := Hints.next_hint(puzzle0, wrong, solution0)
    expect(hint["kind"] == "mistake", "a wrong rectangle is pointed out")
    expect(hint["cells"] == [wrong_rect[0] * puzzle0["size"] + wrong_rect[1]], "the mistake points at the wrong rectangle")
    expect(wrong == before, "pointing out a mistake changes nothing")
    expect(not str(hint["text"]).is_empty(), "mistake has text")

    # Scene: nudge, reveal, undo, solve note.
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var buttons := scene.find_children("*", "Button", true, false).filter(
        func(b: Button) -> bool: return b.text == "Hint" and b.is_visible_in_tree())
    expect(buttons.size() == 1, "one Hint button")
    if buttons.size() == 1:
        var hint_button: Button = buttons[0]
        expect(hint_button.custom_minimum_size.y >= 44.0, "Hint button is at least 44 pt tall")
        var start: Array = scene.state["rectangles"].duplicate(true)
        hint_button.pressed.emit()
        expect(scene.state["rectangles"] == start, "first press only shows where to look")
        expect(scene.status.text.begins_with("Look at the"), "first press explains where to look")
        hint_button.pressed.emit()
        expect(scene.state["rectangles"].size() == start.size() + 1, "second press places exactly one rectangle")
        expect(Factory.solution(0).has(scene.state["rectangles"][-1]), "the revealed rectangle is from the solution")
        expect(HintLog.used("0") == 1, "the reveal is counted")
        scene._undo()
        expect(scene.state["rectangles"] == start, "Undo takes the hint back")
        for i in range(40):
            if Rules.complete(scene.puzzle, scene.state["rectangles"]):
                break
            hint_button.pressed.emit()
            hint_button.pressed.emit()
        expect(Rules.complete(scene.puzzle, scene.state["rectangles"]), "pressing Hint can finish the board")
        expect(scene.status.text.contains("Solved with"), "the solve message notes hints used")
        expect(hint_button.disabled, "Hint is off once the board is solved")
    scene.queue_free()
    await process_frame
    _clean()
    print("hint checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
