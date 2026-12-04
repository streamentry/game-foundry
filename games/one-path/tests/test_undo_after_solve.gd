extends SceneTree
## Undo after a solve, on the real scene: the route comes back exactly, the unlock
## (and the badge) is kept and never decreases, the status says so, and solving the
## same board again does not count it twice. A seeded 300-move fuzz mixes completing
## moves with undos, comparing the route after every undo.
const Factory = preload("res://scripts/graph_factory.gd")
const Rules = preload("res://scripts/trail_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Coach = preload("res://scripts/coach.gd")
const FUZZ_MOVES := 300
const FUZZ_SEED := 20261205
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
        push_error("undo after solve watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Coach.PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Opens a journey board with an empty route, the way the game does.
func _open(scene: Node, index: int) -> void:
    Progress.set_level(scene.state, index)
    scene._load_level()


func _play(scene: Node, nodes: Array) -> void:
    for node in nodes:
        scene._select_node(int(node))


func _status(scene: Node) -> String:
    return str(scene.status_label.text)


func _check_solve_then_undo(scene: Node, index: int) -> void:
    _open(scene, index)
    var trail: Array = Factory.reference_trail(index)
    var final_move: int = int(trail[trail.size() - 1])
    _play(scene, trail.slice(0, trail.size() - 1))
    var before_path: Array = scene.state["path"].duplicate()
    var before_unlocked: int = int(scene.state["unlocked"])
    var before_solved: int = Milestones.solved_count()
    expect(not Rules.complete(scene.graph, before_path),
        "board %d is incomplete before its final move" % (index + 1))

    scene._select_node(final_move)
    expect(Rules.complete(scene.graph, scene.state["path"]),
        "board %d completes on its final move" % (index + 1))
    var solved_unlocked: int = int(scene.state["unlocked"])
    var solved_count: int = Milestones.solved_count()
    expect(solved_unlocked >= before_unlocked and solved_unlocked >= index + 2,
        "board %d solve keeps or raises the unlock" % (index + 1))
    expect(solved_count == before_solved + 1,
        "board %d solve records one new solved board" % (index + 1))

    scene.undo_button.pressed.emit()
    expect(scene.state["path"] == before_path,
        "undo after board %d solve restores the pre-final-move route" % (index + 1))
    expect(int(scene.state["level"]) == index,
        "undo after board %d solve keeps the level" % (index + 1))
    expect(int(scene.state["unlocked"]) >= before_unlocked and int(scene.state["unlocked"]) == solved_unlocked,
        "undo after board %d solve keeps the unlock" % (index + 1))
    expect(_status(scene).contains("stays unlocked"),
        "board %d undo status says the puzzle stays unlocked (got '%s')" % [index + 1, _status(scene)])
    expect(_status(scene).contains("Puzzle %d stays unlocked." % (index + 2)),
        "board %d undo status names the next puzzle" % (index + 1))
    expect(Milestones.solved_count() == solved_count,
        "undo after board %d solve keeps the solved count" % (index + 1))

    scene._select_node(final_move)
    expect(Milestones.solved_count() == solved_count,
        "re-solving board %d does not count twice" % (index + 1))
    expect(int(scene.state["unlocked"]) == solved_unlocked,
        "re-solving board %d leaves the unlock unchanged" % (index + 1))
    expect(_status(scene).begins_with("Complete!"),
        "re-solving board %d shows Complete!" % (index + 1))


func _check_unsolved_undo(scene: Node) -> void:
    _open(scene, 0)
    var trail: Array = Factory.reference_trail(0)
    _play(scene, [trail[0], trail[1]])
    scene.undo_button.pressed.emit()
    expect(scene.state["path"] == [int(trail[0])], "undo on an unsolved board removes one line")
    expect(_status(scene) == "Last connection undone.",
        "undo on an unsolved board shows the plain message (got '%s')" % _status(scene))
    expect(not _status(scene).contains("stays unlocked"),
        "undo on an unsolved board does not mention an unlock")


func _check_last_board(scene: Node) -> void:
    var last: int = Factory.COUNT - 1
    _open(scene, last)
    var trail: Array = Factory.reference_trail(last)
    _play(scene, trail.slice(0, trail.size() - 1))
    scene._select_node(int(trail[trail.size() - 1]))
    expect(Rules.complete(scene.graph, scene.state["path"]), "last board completes")
    scene.undo_button.pressed.emit()
    expect(_status(scene) == "Last connection undone. Your solve still counts.",
        "undo on the last board says the solve still counts (got '%s')" % _status(scene))


func _finishing_options(scene: Node, options: Array) -> Array:
    var finishing: Array = []
    for node in options:
        var trial: Array = scene.state["path"].duplicate()
        trial.append(int(node))
        if Rules.complete(scene.graph, trial):
            finishing.append(int(node))
    return finishing


func _fuzz(scene: Node) -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = FUZZ_SEED
    var history: Array = []
    var moves := 0
    var undos := 0
    var undos_after_solve := 0
    var solves := 0
    var route_mismatches := 0
    var unlock_drops := 0
    var floor_unlocked: int = int(scene.state["unlocked"])
    var iterations := 0
    _open(scene, rng.randi_range(0, Factory.COUNT - 1))
    while moves < FUZZ_MOVES and iterations < 20000:
        iterations += 1
        var path: Array = scene.state["path"]
        var complete: bool = Rules.complete(scene.graph, path)
        var options: Array = [] if complete else Rules.available(scene.graph, path)
        if not history.is_empty() and (options.is_empty() or rng.randf() < 0.3):
            var expected: Array = history.pop_back()
            scene.undo_button.pressed.emit()
            undos += 1
            if complete:
                undos_after_solve += 1
                if not _status(scene).begins_with("Last connection undone."):
                    route_mismatches += 1
            if scene.state["path"] != expected:
                route_mismatches += 1
        elif history.is_empty() and (options.is_empty() or rng.randf() < 0.1):
            _open(scene, rng.randi_range(0, Factory.COUNT - 1))
        else:
            var finishing: Array = _finishing_options(scene, options)
            var pool: Array = finishing if not finishing.is_empty() and rng.randf() < 0.5 else options
            history.append(path.duplicate())
            scene._select_node(int(pool[rng.randi_range(0, pool.size() - 1)]))
            moves += 1
            if Rules.complete(scene.graph, scene.state["path"]):
                solves += 1
        var unlocked: int = int(scene.state["unlocked"])
        if unlocked < floor_unlocked:
            unlock_drops += 1
        floor_unlocked = maxi(floor_unlocked, unlocked)

    expect(moves == FUZZ_MOVES, "fuzz made %d moves (expected %d)" % [moves, FUZZ_MOVES])
    expect(solves > 0, "fuzz completed at least one board")
    expect(undos_after_solve > 0, "fuzz undid at least one completed board")
    expect(route_mismatches == 0, "fuzz undo restored the route every time (%d mismatches)" % route_mismatches)
    expect(unlock_drops == 0, "fuzz never lowered the unlocked boards (%d drops)" % unlock_drops)
    print("Undo-after-solve fuzz: %d moves, %d undos (%d after a solve), %d solves, final unlocked %d" % [
        moves, undos, undos_after_solve, solves, floor_unlocked])


func _run() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    for index in [0, 1, 4]:
        _check_solve_then_undo(scene, index)
        await process_frame
    _check_unsolved_undo(scene)
    _check_last_board(scene)
    await process_frame
    _fuzz(scene)

    scene.queue_free()
    await process_frame
    _clean()
    print("One Path undo after solve: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
