extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random
## moves, each one undone through the Undo button, with the full saved state, the
## selected square and undo depth compared after every undo. About 1 move in 15 is a
## Restart (when the board has entries) instead of a digit. Boards are random, starting
## positions vary (some correct squares committed, never enough to finish the board),
## so no move here can complete a board. A completing move also unlocks the next board,
## and Undo does not re-lock it; that case is outside this test (see DESIGN.md, Known gap G4).
## Undo restores the selected square as well as the squares.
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
    return JSON.stringify({"state": scene.state, "selected": scene.selected, "history": scene.history.size()})


func _has_entries(scene: Node) -> bool:
    for value in scene.state["entries"]:
        if int(value) != 0:
            return true
    return false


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
    var restarts := 0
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
            var restart: bool = rng.randi_range(0, 14) == 0 and _has_entries(scene)
            scene._select(index)
            var before: String = _snapshot(scene)
            if restart:
                restarts += 1
                scene._restart()
            else:
                scene._enter(digit)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after %s on square %d" % [
                        board + 1, "restart" if restart else "digit %d" % digit, index])
            moves += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break

    expect(moves == MOVES, "%d random moves were made and undone" % moves)
    expect(changed == MOVES, "every random move changed the board (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)
    expect(restarts > 0, "Restart moves were exercised and undone (%d restarts)" % restarts)
    print("Cage Hearth undo fuzz restarts: %d" % restarts)

    scene.queue_free()
    await process_frame
    _clean()
    print("Cage Hearth undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
