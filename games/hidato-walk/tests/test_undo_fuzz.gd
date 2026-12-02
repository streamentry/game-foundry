extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random moves
## (select an empty square, then enter a number or erase it), each one undone through the
## Undo button, with the full game state compared after every undo. Each move changes the
## board, so it is a real edit. Starting positions vary: some correct numbers are committed
## first, never so many that one more move could finish the path, so no move here can
## complete a board (completion also unlocks the next board, which Undo does not re-lock).
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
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
    if FileAccess.file_exists(Progress.BACKUP_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.BACKUP_PATH))


## Everything a move can change: the saved state and the undo depth.
## The selected square is not undone by design, so it is left out.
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
        # New board, then a random starting position reached through the real move path.
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        var answer: Array = Factory.reference_solution(board)
        var blanks: Array = Rules.blank(scene.level)
        var empty: Array = []
        for i in range(blanks.size()):
            if int(blanks[i]) == 0:
                empty.append(i)
        empty.shuffle()
        var commit: int = rng.randi_range(0, empty.size() - 2)
        for k in range(commit):
            scene._set_entry(int(empty[k]), int(answer[int(empty[k])]))

        for step in range(MOVES_PER_BOARD):
            var open_cells: Array = []
            for i in range(blanks.size()):
                if int(blanks[i]) == 0:
                    open_cells.append(i)
            var cell: int = int(open_cells[rng.randi_range(0, open_cells.size() - 1)])
            var current: int = int(scene.state["entries"][cell])
            var digit: int = rng.randi_range(0, scene.level["size"] * scene.level["size"])
            if digit == current:
                digit = (digit + 1) % (int(scene.level["size"]) * int(scene.level["size"]) + 1)
            var before: String = _snapshot(scene)
            scene._select(cell)
            scene._enter(digit)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after move %d on square %d"
                        % [board + 1, step + 1, cell])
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
    print("Hidato Walk undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
