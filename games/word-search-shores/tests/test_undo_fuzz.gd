extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random
## legal moves. Each move taps the two ends of a random unfound word (either order),
## then Undo is pressed, and the full saved state plus the undo depth is compared
## with the snapshot taken before the move. Boards start with at most one word
## found, and each move is undone straight away, so no move can complete a board
## (a completing move would unlock the next board, which Undo does not re-lock).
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
    DailyBoard.clear_all()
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
        # A random board, with zero or one word found through the real taps.
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        var paths: Array = Factory.reference_paths(board)
        var commit: int = rng.randi_range(0, 1)
        for k in range(commit):
            scene._tap(int(paths[k][0]))
            scene._tap(int(paths[k][paths[k].size() - 1]))

        for step in range(MOVES_PER_BOARD):
            var unfound: Array = []
            for w in range(scene.level["words"].size()):
                if int(scene.state["entries"][w]) == 0:
                    unfound.append(w)
            var word: int = unfound[rng.randi_range(0, unfound.size() - 1)]
            var first: int = int(paths[word][0])
            var last: int = int(paths[word][paths[word].size() - 1])
            if rng.randi_range(0, 1) == 1:
                var swap: int = first
                first = last
                last = swap

            var before: String = _snapshot(scene)
            scene._tap(first)
            scene._tap(last)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after the move %d to %d" % [board + 1, first, last])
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
    print("Word Search Shores undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
