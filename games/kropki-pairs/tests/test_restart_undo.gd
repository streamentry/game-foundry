extends SceneTree
## Restart is one undoable step and says so (QA checklist G4, D4). On the real scene:
## numbers are placed, Restart clears them, Undo brings back exactly the numbers that were
## there, and a Restart on an already-blank board neither touches history nor claims to clear.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const CLEARED_TEXT: String = "Numbers cleared. Undo brings them back."
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _cleanup() -> void:
    Daily.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))

func _editable_squares(board: Dictionary) -> Array:
    var blank: Array = Rules.blank(board)
    var squares: Array = []
    for index in range(blank.size()):
        if int(blank[index]) == 0:
            squares.append(index)
    return squares

func _run() -> void:
    _cleanup()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame

    var blank: Array = Rules.blank(scene.level)
    expect(scene._entries() == blank, "a fresh board starts with only its given numbers")
    var squares: Array = _editable_squares(scene.level)
    expect(squares.size() >= 2, "the first board has at least two editable squares")

    scene._set_entry(squares[0], 1)
    scene._set_entry(squares[1], 2)
    var typed: Array = scene._entries().duplicate()
    expect(typed != blank, "two numbers were placed before Restart")

    scene._restart()
    expect(scene._entries() == blank, "Restart clears every editable number")
    expect(not scene.undo_button.disabled, "Undo is available right after Restart")
    expect(scene.status_label.text == CLEARED_TEXT, "Restart tells the player that Undo brings the numbers back")

    scene._undo()
    expect(scene._entries() == typed, "Undo after Restart returns exactly the numbers that were cleared")
    expect(scene.history.size() == 2, "Undo spends only the Restart step, leaving the two placements in history")

    scene._restart()
    scene._restart()
    expect(scene._entries() == blank, "a second Restart keeps the board blank")
    var history_after_double: int = scene.history.size()
    scene._restart()
    expect(scene.history.size() == history_after_double, "Restart on a blank board adds no undo step")

    _cleanup()
    scene.queue_free()
    await process_frame
    print("restart undo checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
