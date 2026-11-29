extends SceneTree
const DailyBoard = preload("res://scripts/daily_board.gd")
## Undo returns the exact state (QA checklist G4) on the real scene: random taps on
## random cells of random gardens, each followed by the game's Undo button, with the
## full state compared after every undo. Gardens start with some correct rectangles
## already placed, never enough to finish the board, so no tap here completes a garden
## (completing one also unlocks the next, which is a separate case). A tap that changes
## nothing is not undone: undoing it would take back an earlier move. Those taps are
## counted and checked for leaving the state alone.
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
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
    DailyBoard.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Everything a tap can change: the saved state, the pending corner and the undo depth.
func _snapshot(scene: Node) -> String:
    return JSON.stringify({"state": scene.state, "starting": scene.starting_cell, "history": scene.history.size()})


@warning_ignore("integer_division")
func _run() -> void:
    _clean()
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261129
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var moves: int = 0
    var no_ops: int = 0
    var mismatches: int = 0
    while moves < MOVES:
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.change_level(scene.state, board)
        scene._load_puzzle()
        var n: int = int(scene.puzzle["size"])
        var solution: Array = Factory.solution(board)
        var commit: int = rng.randi_range(0, solution.size() - 2)
        scene._restart()
        for k in range(commit):
            scene._place(solution[k])

        for step in range(MOVES_PER_BOARD):
            var index: int = rng.randi_range(0, n * n - 1)
            var before: String = _snapshot(scene)
            scene._tap_cell(index / n, index % n)
            if _snapshot(scene) == before:
                no_ops += 1
                continue
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore garden %d after a tap on cell %d" % [board + 1, index])
            moves += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break

    expect(moves == MOVES, "%d random moves were made and undone (%d taps changed nothing)" % [moves, no_ops])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)

    scene.queue_free()
    await process_frame
    _clean()
    print("Shikaku Garden undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
