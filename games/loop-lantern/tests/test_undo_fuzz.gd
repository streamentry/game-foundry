extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random
## taps (a square, then a side button), each one undone through the Undo button, with
## the full saved state compared after every undo. Starting positions are random
## prefixes of the reference solution that leave at least two sides undrawn, so no
## single tap can complete a board. A completing tap also unlocks the next board,
## and Undo does not re-lock it; that case is outside this test. The selected square
## is set before each measured tap: selection is not part of the move, so Undo does
## not restore it.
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


## Everything a move can change: the saved state, the journey copy and the undo depth.
func _snapshot(scene: Node) -> String:
    return JSON.stringify({"state": scene.state, "journey": scene.journey_state,
        "history": scene.history.size()})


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
        var solution: Array = Factory.reference_edges(board)
        var cells: int = int(Factory.make(board)["size"])
        cells *= cells
        Progress.set_level(scene.state, board)
        scene._load_level()
        scene._restart()
        var commit: int = rng.randi_range(0, solution.size() - 2)
        for k in range(commit):
            scene._set_entry(int(solution[k]), 1)

        for step in range(MOVES_PER_BOARD):
            scene._select_cell(rng.randi_range(0, cells - 1))
            var side: int = rng.randi_range(0, 3)
            var before: String = _snapshot(scene)
            scene._toggle(side)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after side %d" % [board + 1, side])
            moves += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break

    expect(moves == MOVES, "%d random taps were made and undone" % moves)
    expect(changed == MOVES, "every random tap changed the board (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)

    scene.queue_free()
    await process_frame
    _clean()
    print("loop-lantern undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
