extends SceneTree
## A solved board lights its tents (static drawing, no motion needed). Undo clears the
## light, and the light appears the same with reduced motion on.

const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/tent_rules.gd")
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
    call_deferred("_run")


func _clean() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Every tent cell is lit and no other cell is.
func _lit_matches_tents(app, tents: Array) -> bool:
    for index in range(app.cells.size()):
        var should: bool = tents.has(index)
        if app.cells[index].lit != should:
            return false
    return true


func _run() -> void:
    _clean()
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene imports")
    if scene == null:
        quit(1)
        return
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame

    var answer: Array = Factory.reference_tents(0)
    expect(_lit_matches_tents(app, []), "fresh board has no lit cells")

    for id in answer:
        app._set_mark(int(id), 1)
    expect(Rules.complete(app.level, app.state["marks"]), "reference tents solve board 0")
    expect(_lit_matches_tents(app, answer), "solved board lights exactly the tent cells")

    app._undo()
    expect(not Rules.complete(app.level, app.state["marks"]), "undo leaves the board unsolved")
    expect(_lit_matches_tents(app, []), "undo clears every light")

    app.set_reduced_motion(true)
    app._restart()
    expect(_lit_matches_tents(app, []), "restart clears lights with reduced motion")
    for id in answer:
        app._set_mark(int(id), 1)
    expect(Rules.complete(app.level, app.state["marks"]), "solve works with reduced motion")
    expect(_lit_matches_tents(app, answer), "solved board lights tents with reduced motion")
    app.set_reduced_motion(false)

    app.queue_free()
    await process_frame
    _clean()
    print("test_lit_camp: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
