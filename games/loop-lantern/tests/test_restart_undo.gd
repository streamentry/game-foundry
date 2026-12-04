extends SceneTree
## Restart is one undoable step (QA G4) on the real scene: a Restart on a drawn board
## clears it, Undo brings the drawing back exactly, a Restart on a blank board adds no
## step, and undoing back to a solved drawing does not record a second solve.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Milestones = preload("res://scripts/milestones.gd")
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
        push_error("restart undo watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    Milestones.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _run() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    # (a) Restart clears a drawing; Undo restores it exactly.
    scene._load_level()
    var drawn: int = 0
    for side in range(4):
        if drawn >= 2:
            break
        scene._select_cell(0)
        var edge: int = int(Rules.cell_edges(scene.level, 0)[side])
        if edge < 0:
            continue
        scene._toggle(side)
        drawn += 1
    expect(drawn == 2, "board 1 has two drawable sides on cell 0 (%d found)" % drawn)
    var recorded: Array = scene.state["entries"].duplicate()
    expect(recorded != Rules.blank(scene.level), "two sides are drawn before Restart")
    var history_before_restart: int = scene.history.size()
    scene._restart()
    expect(scene.state["entries"] == Rules.blank(scene.level), "Restart clears every entry")
    expect(scene.history.size() == history_before_restart + 1, "Restart adds one undo step")
    scene._undo()
    expect(scene.state["entries"] == recorded, "Undo after Restart restores the drawing exactly")

    # (b) Restart on an already blank board does not grow the history.
    scene._restart()
    scene._restart()
    var blank_depth: int = scene.history.size()
    scene._restart()
    expect(scene.history.size() == blank_depth, "Restart on a blank board adds no undo step")
    expect(scene.state["entries"] == Rules.blank(scene.level), "blank board stays blank after Restart")

    # (c) Undo back to a solved drawing does not record a second solve.
    scene._load_level()
    scene._restart()
    _clean_history_only(scene)
    for edge in Factory.reference_edges(0):
        scene._set_entry(int(edge), 1)
    expect(Rules.complete(scene.level, scene.state["entries"]), "board 1 is solved through _set_entry")
    var solved_count: int = Milestones.solved_count()
    expect(solved_count >= 1, "solving board 1 records a milestone solve")
    var unlocked_solved: int = int(scene.state["unlocked"])
    scene._restart()
    expect(not Rules.complete(scene.level, scene.state["entries"]), "Restart unsolves the board")
    scene._undo()
    expect(Rules.complete(scene.level, scene.state["entries"]), "Undo restores the solved board")
    expect(int(scene.state["unlocked"]) == unlocked_solved, "Undo does not change unlocked boards")
    expect(Milestones.solved_count() == solved_count, "Undo to a solved board does not record a second solve")

    # (d) After Restart on a non-empty board, Undo is enabled.
    scene._restart()
    expect(not scene.undo_button.disabled, "Undo is enabled after Restart on a non-empty board")

    scene.queue_free()
    await process_frame
    _clean()
    print("restart_undo checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)


## Empties the undo stack so the solve in (c) starts from a known depth.
func _clean_history_only(scene: Node) -> void:
    scene.history.clear()
