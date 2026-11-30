extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random
## digit moves, each one undone through the Undo button, with the full saved state
## and undo depth compared after every undo. Boards are random, starting positions
## vary (some correct squares committed, never enough to finish the board), so no
## move here can complete a board. A completing move also unlocks the next board, and
## Undo does not re-lock it; that case is outside this test (see DESIGN.md, Known gap G4).
## Selection is not part of the snapshot: a tap selects a square, and Undo never
## restored selection.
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
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Everything a move can change: the saved state and the undo depth.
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
    var changed := 0
    var mismatches := 0
    while moves < MOVES:
        # New board and a random starting position, reached through the real moves.
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        var solution: Array = Factory.reference_solution(board)
        var commit: int = rng.randi_range(0, 14)   # at most 14 of 16 squares: no move can finish it
        scene._restart()
        for k in range(commit):
            scene._set_entry(k, int(solution[k]))

        for step in range(MOVES_PER_BOARD):
            var index: int = rng.randi_range(0, 15)
            var current: int = int(scene.state["entries"][index])
            var digit: int = rng.randi_range(0, 4)
            if digit == current:
                digit = (current + 1) % 5   # always a real change: 0 (erase) or 1-4
            var before: String = _snapshot(scene)
            scene._select(index)
            scene._enter(digit)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after move %d on square %d" % [board + 1, digit, index])
            moves += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break

    expect(moves == MOVES, "%d random moves were made and undone" % moves)
    expect(changed == MOVES, "every random move changed the board (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)

    scene.queue_free()
    await process_frame
    _clean()
    print("Cage Hearth undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
