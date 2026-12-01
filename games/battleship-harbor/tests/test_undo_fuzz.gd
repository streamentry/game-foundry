extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random
## taps on editable squares, each one undone through the Undo button, with the full
## game state compared after every undo. Starting positions vary (some ships committed
## through the game's move path), but never more than four ship squares are placed,
## so no single tap can complete a fleet. Completion and its unlock are covered by
## test_daily_flow.gd.
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/rules.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const MOVES := 1000
const MOVES_PER_BOARD := 40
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
        push_error("undo fuzz watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Everything a tap can change: the saved state and the undo depth.
func _snapshot(scene: Node) -> String:
    return JSON.stringify({"state": scene.state, "history": scene.history.size()})


func _run() -> void:
    _clean()
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261129
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var moves := 0
    var boards := 0
    var changed := 0
    var mismatches := 0
    while moves < MOVES:
        # A board and a starting position reached through the real move path.
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        scene._restart()
        var solution: Array = Rules.ship_cells(Factory.reference_solution(board))
        var commit: int = rng.randi_range(0, 3)
        for k in range(commit):
            var cell: int = int(solution[k])
            if int(Rules.blank(scene.level)[cell]) == 0:
                scene._set_entry(cell, 1)
        if Rules.ship_cells(scene.state["entries"]).size() > 4:
            continue
        boards += 1

        for step in range(MOVES_PER_BOARD):
            var index: int = rng.randi_range(0, 24)
            if int(Rules.blank(scene.level)[index]) != 0:
                continue   # given squares cannot be tapped, so they are not a move
            var before: String = _snapshot(scene)
            scene._tap(index)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after a tap on square %d" % [board + 1, index])
            moves += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break

    expect(moves == MOVES, "%d random taps were made and undone on %d boards" % [moves, boards])
    expect(changed == MOVES, "every random tap changed the board (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)

    scene.queue_free()
    await process_frame
    _clean()
    print("Battleship Harbor undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
