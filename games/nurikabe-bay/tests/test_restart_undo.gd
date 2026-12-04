extends SceneTree
## Nurikabe Bay restart: Restart clears the classified squares as one undoable step,
## does nothing to history on a blank board, and the cleared board is saved.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(120.0)
    watchdog.timeout.connect(func() -> void:
        push_error("restart test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _open_cells(scene: Node) -> Array:
    var clues: Dictionary = Rules.clues_by_cell(scene.level)
    var open: Array = []
    for id in range(scene.side * scene.side):
        if not clues.has(id):
            open.append(id)
    return open


func _run() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var blank: Array = Rules.blank(scene.level)
    var open: Array = _open_cells(scene)

    # A fresh board: Restart changes nothing and adds no history step.
    var history_before: int = scene.history.size()
    scene._restart()
    expect(scene.history.size() == history_before, "Restart on a blank board adds no history step")
    expect(not str(scene.feedback.text).contains("Undo brings"), "Restart on a blank board shows no cleared message")
    expect(scene.state["entries"] == blank, "Restart on a blank board keeps the board blank")

    # Two marked squares, then Restart: one step, and the message says Undo brings them back.
    scene._set_entry(open[0], 1)
    scene._set_entry(open[1], 2)
    var snapshot: Array = scene.state["entries"].duplicate()
    var marked_history: int = scene.history.size()
    scene._restart()
    expect(scene.state["entries"] == blank, "Restart clears every classified square")
    expect(scene.history.size() == marked_history + 1, "Restart adds exactly one history step")
    expect(str(scene.feedback.text).contains("Undo brings them back"), "Restart explains that Undo brings the squares back")
    expect(scene.undo_button.disabled == false, "Undo is available after Restart")

    # Undo brings the whole pre-restart board back.
    scene._undo()
    expect(scene.state["entries"] == snapshot, "Undo after Restart restores the marked board")

    # Undo the two marks, then Undo with nothing left must not crash.
    scene._undo()
    scene._undo()
    expect(scene.state["entries"] == blank, "Undo steps back to the blank board")
    scene._undo()
    expect(scene.state["entries"] == blank, "Undo on an empty history leaves the board alone")

    # Restart is saved.
    scene._set_entry(open[0], 1)
    scene._restart()
    var saved: Dictionary = Progress.load_saved()
    expect(saved.get("entries", []) == blank, "a restarted board is saved as blank")

    scene.queue_free()
    await process_frame
    _clean()
    print("restart checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
