extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random legal
## moves, each one made through the game's card tap path and undone through the Undo
## button, with the full saved state compared after every undo. Boards are random and
## start from a random number of committed rows, never more than one short of a full
## square, so no single move here can complete a board. A completing move also
## unlocks the next board, and Undo does not re-lock it; that case is outside this
## test and is listed as a known gap in DESIGN.md.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard=preload("res://scripts/daily_board.gd")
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
        # A new board, with a random number of rows committed through the real moves.
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        var size: int = int(scene.level["size"])
        var commit: int = rng.randi_range(0, size - 2)
        for k in range(commit):
            var choices: Array = Rules.options(scene.level, scene.state["entries"])
            scene._choose(int(choices[rng.randi_range(0, choices.size() - 1)]))

        for step in range(MOVES_PER_BOARD):
            var options: Array = Rules.options(scene.level, scene.state["entries"])
            if options.is_empty():
                break
            var card: int = int(options[rng.randi_range(0, options.size() - 1)])
            var before: String = _snapshot(scene)
            scene._choose(card)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after card %d" % [board + 1, card])
            moves += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break

    expect(moves == MOVES, "%d random legal moves were made and undone" % moves)
    expect(changed == MOVES, "every random move changed the board (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)

    scene.queue_free()
    await process_frame
    _clean()
    print("Word Square undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
