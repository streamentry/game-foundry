extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene: 1,000 random moves,
## each one a tap on a non-endpoint square with a random pen, undone through the Undo
## button, with the full game state compared after every undo. Starting positions vary
## (some pens committed by the solution). Before every move at least two squares stay
## empty, so no move here can complete a board; a completing move also unlocks the next
## board, and Undo does not re-lock it (see "Known gap (G4)" in DESIGN.md).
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


## Everything a move can change: the saved state, the undo depth and the selected pen.
func _snapshot(scene: Node) -> String:
    return JSON.stringify({"state": scene.state, "history": scene.history.size(), "pen": scene.pen})


func _empty_count(scene: Node) -> int:
    var count: int = 0
    for value in scene.state["entries"]:
        if int(value) == 0:
            count += 1
    return count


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
        # New board, then a random number of solution pens committed through the real tap path.
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        var blank: Array = Rules.blank(scene.level)
        var solution: Array = Factory.reference_solution(board)
        var commit: int = rng.randi_range(0, int(scene.level["size"]) * int(scene.level["size"]) - 3)
        var committed: int = 0
        for p in range(solution.size()):
            if committed >= commit or _empty_count(scene) <= 2:
                break
            if int(blank[p]) == 0 and rng.randf() < 0.5:
                scene._select_pen(int(solution[p]))
                scene._tap(p)
                committed += 1

        for step in range(MOVES_PER_BOARD):
            if _empty_count(scene) <= 2:
                break
            var free: Array = []
            for p in range(blank.size()):
                if int(blank[p]) == 0:
                    free.append(p)
            var index: int = int(free[rng.randi_range(0, free.size() - 1)])
            var pen: int = rng.randi_range(1, Rules.pair_count(scene.level))
            scene._select_pen(pen)
            var before: String = _snapshot(scene)
            scene._tap(index)
            if _snapshot(scene) != before:
                changed += 1
            scene.undo_button.pressed.emit()
            if _snapshot(scene) != before:
                mismatches += 1
                if mismatches <= 5:
                    push_error("FAIL: undo did not restore board %d after a move on cell %d" % [board + 1, index])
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
    print("Numberlink undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
