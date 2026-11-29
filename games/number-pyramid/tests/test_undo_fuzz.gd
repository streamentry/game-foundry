extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random
## legal moves, each made through the keypad path (select a bottom stone, enter a
## digit 0-9) and then undone through the Undo button, with the full game state
## compared after every undo. Starting positions vary: some correct stones are
## committed, but never so many that the board is one move from solved, so no tapped
## move can complete a board (completion also unlocks the next board, which Undo
## does not re-lock; see "Known gap (G4)" in DESIGN.md). Digit 0 is Erase.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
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
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Everything a move can change: the saved state and the undo depth.
## (The selected stone is focus, not game state, so it is not compared.)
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
    var skipped := 0
    var changed := 0
    var mismatches := 0
    while moves < MOVES:
        # New board and a random starting position, reached through the real moves.
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        var answer: Array = Factory.reference_solution(board)
        var clues: Dictionary = Rules.clues(scene.level)
        var editable: Array = []
        for i in range(4):
            if not clues.has(i):
                editable.append(i)
        var commit: int = rng.randi_range(0, maxi(0, editable.size() - 2))
        scene._restart()
        for k in range(commit):
            scene._select(int(editable[k]))
            scene._enter(int(answer[int(editable[k])]))

        for step in range(MOVES_PER_BOARD):
            var index: int = int(editable[rng.randi_range(0, editable.size() - 1)])
            var current: int = int(scene.state["entries"][index])
            var value: int = (current + rng.randi_range(1, 9)) % 10   # always a real change
            var trial: Array = scene.state["entries"].duplicate()
            trial[index] = value
            if Rules.complete(scene.level, trial):
                skipped += 1   # outside this test: a completing move
                continue
            var before: String = _snapshot(scene)
            scene._select(index)
            scene._enter(value)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after stone %d was set to %d" % [board + 1, index + 1, value])
            moves += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break

    expect(moves == MOVES, "%d random moves were made and undone (skipped completing moves: %d)" % [moves, skipped])
    expect(changed == MOVES, "every random move changed the board (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)

    scene.queue_free()
    await process_frame
    _clean()
    print("Number Pyramid undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
