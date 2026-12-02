extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random
## moves, each one a digit (or Erase) entered in a blank square through the keypad,
## then undone with the Undo button. The full game state (entries and the unlocked
## count) and the undo depth are compared after every undo.
## Boards start with a random number of correct numbers committed, so some moves
## complete a board. Every third board is played down to one open square, and half of
## its moves go to that square, so a correct digit there completes the board. Each
## board starts with unlocked = 1, so every completing move raises it; the snapshot
## check then shows that Undo lowers it again.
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
    var completing := 0
    var unlocking := 0
    var boards := 0
    while moves < MOVES:
        # A new board, with a random number of correct numbers committed through the moves.
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        var solving: bool = boards % 3 == 0
        boards += 1
        Progress.set_level(scene.state, board)
        scene.state["unlocked"] = 1
        scene._load_level()
        var answer: Array = Factory.reference_answer(board)
        var givens: Dictionary = Rules.givens(scene.level)
        var open_cells: Array = []
        for i in range(16):
            if not givens.has(i):
                open_cells.append(i)
        var commit: int = open_cells.size() - 1 if solving else rng.randi_range(0, open_cells.size() - 1)
        for k in range(commit):
            scene._select(open_cells[k])
            scene._enter(int(answer[open_cells[k]]))
        var last: int = open_cells[open_cells.size() - 1]

        for step in range(MOVES_PER_BOARD):
            var index: int = open_cells[rng.randi_range(0, open_cells.size() - 1)]
            if solving and rng.randi_range(0, 1) == 0:
                index = last
            # Any digit other than the one already there, so every move changes the board.
            var choices: Array = []
            for d in range(0, 5):
                if d != int(scene.state["entries"][index]):
                    choices.append(d)
            var digit: int = choices[rng.randi_range(0, choices.size() - 1)]
            var before: String = _snapshot(scene)
            var unlocked_before: int = int(scene.state["unlocked"])
            scene._select(index)
            scene._enter(digit)
            if _snapshot(scene) != before:
                changed += 1
            if Rules.complete(scene.level, scene.state["entries"]):
                completing += 1
                if int(scene.state["unlocked"]) > unlocked_before:
                    unlocking += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after %d on square %d"
                        % [board + 1, digit, index])
            moves += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break

    print("futoshiki-terrace undo fuzz: %d moves completed a board, %d raised unlocked" % [completing, unlocking])
    expect(moves == MOVES, "%d random moves were made and undone" % moves)
    expect(changed == MOVES, "every random move changed the board (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)
    expect(completing > 0, "some random moves completed a board (%d)" % completing)
    expect(unlocking == completing, "every completing move raised the unlocked count (%d of %d)" % [unlocking, completing])

    scene.queue_free()
    await process_frame
    _clean()
    print("futoshiki-terrace undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
