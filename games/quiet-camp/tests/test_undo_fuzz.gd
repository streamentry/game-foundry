extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random taps on
## non-tree squares, each one undone through the Undo button, and the full game state
## compared after every undo. Starting positions vary (some correct tents committed, never
## enough to finish the clearing), so no tap here can complete a board: a completing tap
## would unlock the next board, and Undo does not re-lock it (outside this test).
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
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
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Everything a tap can change: the saved state, the undo history and what the player reads.
func _snapshot(scene: Node) -> String:
    return JSON.stringify({
        "state": scene.state,
        "history": scene.history,
        "status": scene.status_label.text,
        "progress": scene.progress_label.text,
    })


## A random square that is not a fixed tree.
func _pick_cell(rng: RandomNumberGenerator, board: Dictionary) -> int:
    var cells: int = int(board["size"]) * int(board["size"])
    while true:
        var index: int = rng.randi_range(0, cells - 1)
        if not board["trees"].has(index):
            return index
    return -1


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
        # New board and a random starting position, reached through the real taps.
        var board_index: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.change_level(scene.state, board_index)
        scene._load_level()
        var solution: Array = Factory.reference_tents(board_index)
        var commit: int = rng.randi_range(0, solution.size() - 2)
        scene._restart()
        for k in range(commit):
            scene._tap(int(solution[k]))

        for step in range(MOVES_PER_BOARD):
            var index: int = _pick_cell(rng, scene.level)
            var before: String = _snapshot(scene)
            scene._tap(index)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after a tap on square %d" % [board_index + 1, index])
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
    print("Quiet Camp undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
