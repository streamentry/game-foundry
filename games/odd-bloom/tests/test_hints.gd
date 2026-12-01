extends SceneTree
## Odd Bloom hints: every round is solved by its reveal (one tap), a wrong choice is
## pointed out without changing the board, and the real scene's Hint button points at a
## wrong choice first, narrows the search second, and reveals the odd flower third.
const Factory = preload("res://scripts/pattern_factory.gd")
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


func _run() -> void:
    _clean()
    # Pure: every round, one reveal names the odd flower and finishes the round.
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var answer: int = int(board["answer"])
        var tried: Array = []
        var before: Array = tried.duplicate()
        var hint: Dictionary = Hints.next_hint(board, tried, false)
        expect(hint["kind"] == "reveal", "round %d: first hint is a reveal" % (index + 1))
        expect(hint["cells"] == [answer], "round %d: the reveal is the odd flower" % (index + 1))
        expect(tried == before, "round %d: the nudge changes nothing" % (index + 1))
        expect(hint["area"].has(answer) and hint["area"].size() < int(board["count"]),
            "round %d: the nudge narrows to part of the grid" % (index + 1))
        expect(str(hint["text"]).begins_with("Compare the ") and not str(hint["reveal_text"]).is_empty(),
            "round %d: hints have text" % (index + 1))
        tried.append(answer)
        expect(Hints.next_hint(board, tried, true)["kind"] == "none",
            "round %d: one reveal finishes the round" % (index + 1))

    # Pure: a wrong choice is pointed out and the board is left alone.
    var level0: Dictionary = Factory.make(0)
    var answer0: int = int(level0["answer"])
    var wrong: int = (answer0 + 1) % int(level0["count"])
    var marks: Array = [wrong]
    var marks_before: Array = marks.duplicate()
    var mistake: Dictionary = Hints.next_hint(level0, marks, false)
    expect(mistake["kind"] == "mistake" and mistake["cells"] == [wrong], "a wrong choice is pointed out")
    expect(marks == marks_before, "pointing out a wrong choice changes nothing")
    expect(Hints.next_hint(level0, marks, false, true)["kind"] == "reveal",
        "after the pointer, the next press narrows the search")

    # Scene: pointer, nudge, reveal, solve note, and a replay that is hinted again.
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
        var answer: int = int(scene.board["answer"])
        var wrong_scene: int = (answer + 1) % int(scene.board["count"])
        scene._choose(wrong_scene)
        var tried_before: Array = scene.state["tried"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["tried"] == tried_before and not scene.state["solved"],
            "pointing at a wrong choice changes nothing")
        expect(scene.status.text.begins_with("This flower matches"), "the wrong flower is named")
        hint_button.pressed.emit()
        expect(scene.state["tried"] == tried_before, "the nudge changes nothing")
        expect(scene.status.text.begins_with("Compare the "), "the nudge names the feature and half")
        hint_button.pressed.emit()
        expect(scene.state["solved"] and scene.state["tried"].has(answer), "the reveal chooses the odd flower")
        expect(scene.state["tried"].size() == tried_before.size() + 1, "the reveal adds exactly one choice")
        expect(scene.status.text.contains("Flower %d" % (answer + 1)), "the reveal says which flower")
        expect(scene.status.text.contains("Solved with 1 hint"), "the solve message notes the hint")
        expect(HintLog.used("0") == 1, "the reveal is counted")
        expect(hint_button.disabled, "Hint is off once the round is solved")
        var solved_tried: Array = scene.state["tried"].duplicate()
        hint_button.pressed.emit()
        expect(scene.state["tried"] == solved_tried, "a solved round ignores Hint")

        scene._restart()
        expect(not hint_button.disabled, "Hint is back after a replay")
        hint_button.pressed.emit()
        expect(scene.state["tried"].is_empty(), "the first press on a fresh board changes nothing")
        expect(scene.status.text.begins_with("Compare the "), "the first press on a fresh board narrows the search")
        hint_button.pressed.emit()
        expect(scene.state["tried"] == [answer], "the second press chooses the odd flower")
        expect(HintLog.used("0") == 2, "the second reveal is counted")
    scene.queue_free()
    await process_frame
    _clean()
    print("Odd Bloom hints: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
