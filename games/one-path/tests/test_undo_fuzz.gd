extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random
## legal moves, each made through the game's dot path and then undone with the Undo
## button, with the full saved state compared after every undo. Starting positions
## vary (a few random legal lines first). A move that would complete a board is never
## chosen: completing also unlocks the next board, and Undo does not re-lock it. That
## case is the known gap described in DESIGN.md ("Known gap (G4)").
const Factory = preload("res://scripts/graph_factory.gd")
const Rules = preload("res://scripts/trail_rules.gd")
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


## Everything a move can change: the saved state (level, unlocked count and route).
func _snapshot(scene: Node) -> String:
    return JSON.stringify({"state": scene.state, "journey": scene.journey_state})


## A random legal dot that does not complete the board, or -1 if there is none.
func _pick(scene: Node, rng: RandomNumberGenerator) -> int:
    var options: Array = []
    for node in Rules.available(scene.graph, scene.state["path"]):
        var trial: Array = scene.state["path"].duplicate()
        trial.append(int(node))
        if not Rules.complete(scene.graph, trial):
            options.append(int(node))
    if options.is_empty():
        return -1
    return int(options[rng.randi_range(0, options.size() - 1)])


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
        # A new board and a random starting position, reached through the real moves.
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        scene._restart()
        for k in range(rng.randi_range(0, 3)):
            var lead: int = _pick(scene, rng)
            if lead < 0:
                break
            scene._select_node(lead)

        for step in range(MOVES_PER_BOARD):
            var index: int = _pick(scene, rng)
            if index < 0:
                scene._restart()
                restarts += 1
                continue
            var before: String = _snapshot(scene)
            scene._select_node(index)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after a move to dot %d" % [board + 1, index])
            moves += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break

    expect(moves == MOVES, "%d random legal moves were made and undone" % moves)
    expect(changed == MOVES, "every random legal move changed the board (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)

    scene.queue_free()
    await process_frame
    _clean()
    print("One Path undo fuzz: %d checks, %d failures, %d moves, %d restarts" % [checks, failures, moves, restarts])
    quit(1 if failures > 0 else 0)
