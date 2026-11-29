extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random
## legal word-card moves, each one undone through the Undo button, with the full
## game state compared after every undo. Each board starts from a random prefix of its
## reference ladder (at most moves - 2 cards placed), so no single move can finish
## a board. A finishing move also unlocks the next board, and Undo does not re-lock
## it; that case is outside this test.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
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
    Daily.clear_all()
    Milestones.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Everything a move can change: the saved state, the undo history and the journey copy.
func _snapshot(scene: Node) -> String:
    return JSON.stringify({"state": scene.state, "history": scene.history,
        "journey": scene.journey_state})


func _run() -> void:
    _clean()
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261129
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var moves := 0
    var boards_used := 0
    var mismatches := 0
    var attempts := 0
    while moves < MOVES and attempts < 20000:
        attempts += 1
        # A random board and a random starting position, reached through the real moves.
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        var reference: Array = Factory.reference_solution(board)
        var commit: int = rng.randi_range(0, reference.size() - 2)
        scene._restart()
        for k in range(commit):
            scene._choose(int(reference[k]))
        var made_here := 0
        for step in range(MOVES_PER_BOARD):
            var options: Array = Rules.options(scene.level, scene.state["entries"])
            if options.is_empty():
                break   # a dead end after this prefix: move on to another board
            var card: int = int(options[rng.randi_range(0, options.size() - 1)])
            var before: String = _snapshot(scene)
            scene._choose(card)
            if _snapshot(scene) == before:
                mismatches += 1   # a legal move must change the board
                push_error("FAIL: legal card %d on board %d changed nothing" % [card, board + 1])
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after card %d" % [board + 1, card])
            moves += 1
            made_here += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break
        if made_here > 0:
            boards_used += 1

    expect(moves == MOVES, "%d random legal moves were made and undone (%d boards used)" % [moves, boards_used])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)
    expect(Progress.load_saved()["entries"] is Array, "the saved file still loads after the fuzz run")

    scene.queue_free()
    await process_frame
    _clean()
    print("Word Ladder undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
