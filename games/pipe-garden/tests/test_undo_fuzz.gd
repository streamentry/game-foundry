extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random taps,
## each one undone through the Undo button, with the full game state compared after
## every undo. Each board starts from its puzzle's blank state with a few random taps
## kept. Random taps may finish the board; Undo must then re-lock the next board and put
## back the turn count. A dedicated case finishes board 1 and undoes it.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Records = preload("res://scripts/records.gd")
const Coach = preload("res://scripts/coach.gd")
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
    Records.clear_all()
    Coach.new().reset()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Everything a tap can change: the saved state and the undo depth.
func _snapshot(scene: Node) -> String:
    return JSON.stringify({"state": scene.state, "history": scene.history.size(), "turns": scene.turns})


## True when turning tile `index` once would complete the board.
func _would_complete(scene: Node, index: int) -> bool:
    var entries: Array = scene.state["entries"].duplicate()
    var steps: int = Rules.orientation_count(str(scene.level["types"][index]))
    entries[index] = (int(entries[index]) % steps) + 1
    return Rules.complete(scene.level, entries)


## Finishing board 1 unlocks board 2; undoing that turn re-locks it and disables Next.
func _solve_and_undo(scene: Node) -> void:
    scene.state = Progress.fresh()
    scene._load_level()
    var solution: Array = Factory.reference_solution(0)
    var entries: Array = solution.duplicate()
    var steps: int = Rules.orientation_count(str(scene.level["types"][0]))
    entries[0] = ((int(solution[0]) - 2 + steps) % steps) + 1
    scene.state["entries"] = entries
    scene._refresh()
    expect(not Rules.complete(scene.level, entries), "board 1 is one turn from solved")
    var before: String = _snapshot(scene)
    scene._tap(0)
    expect(Rules.complete(scene.level, scene.state["entries"]), "the tap solves board 1")
    expect(int(scene.state["unlocked"]) == 2 and not scene.next_button.disabled, "solving unlocks board 2")
    scene.undo_button.pressed.emit()
    expect(_snapshot(scene) == before, "undo after the solving turn restores the exact state")
    expect(int(scene.state["unlocked"]) == 1, "undo re-locks board 2")
    expect(scene.next_button.disabled, "Next is disabled again after undoing the solve")


func _run() -> void:
    _clean()
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261129
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var cells: int = int(scene.level["size"]) * int(scene.level["size"])
    var moves := 0
    var changed := 0
    var mismatches := 0
    while moves < MOVES:
        # A fresh board, with a few random taps kept (never finishing the board).
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        for k in range(rng.randi_range(0, cells - 3)):
            var keep: int = rng.randi_range(0, cells - 1)
            if not _would_complete(scene, keep):
                scene._tap(keep)

        for step in range(MOVES_PER_BOARD):
            var index: int = rng.randi_range(0, cells - 1)
            var before: String = _snapshot(scene)
            scene._tap(index)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after a tap on cell %d" % [board + 1, index])
            moves += 1
            if moves % 10 == 0:
                await process_frame
            if moves >= MOVES:
                break

    _solve_and_undo(scene)
    expect(moves == MOVES, "%d random taps were made and undone" % moves)
    expect(changed == MOVES, "every random tap changed the board (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)

    scene.queue_free()
    await process_frame
    _clean()
    print("Pipe Garden undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
