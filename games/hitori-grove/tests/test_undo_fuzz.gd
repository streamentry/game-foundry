extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene.
## Phase 1: 1,000 random taps, each one undone through the Undo button, with the full
## game state compared after every undo. Boards are random, starting positions vary
## (some correct shades committed, never enough to finish the board), so no tap in
## this phase completes a board.
## Phase 2: completing moves. On each of 60 boards all but one answer square is shaded,
## the snapshot is taken, and the completing shade is made. Next must unlock and the
## unlocked count must rise. Undo must then restore the snapshot exactly (state and
## undo depth), disable Next again, and re-solving must not record the solve twice.
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Rules = preload("res://scripts/rules.gd")
const Milestones = preload("res://scripts/milestones.gd")
const MOVES := 1000
const MOVES_PER_BOARD := 40
const COMPLETE_BOARDS := 60
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(170.0)
    watchdog.timeout.connect(func() -> void:
        push_error("undo fuzz watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    # A daily board left open by an earlier test would be resumed on start (G7).
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Everything a tap can change: the saved state and the undo depth.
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

    var cells: int = int(scene.level["size"]) * int(scene.level["size"])
    var moves := 0
    var changed := 0
    var mismatches := 0
    while moves < MOVES:
        # New board and a random starting position, reached through the real moves.
        var board: int = rng.randi_range(0, Factory.COUNT - 1)
        Progress.set_level(scene.state, board)
        scene._load_level()
        var solution: Array = Factory.reference_shades(board)
        var commit: int = rng.randi_range(0, solution.size() - 2)
        scene._restart()
        for k in range(commit):
            scene._set_entry(int(solution[k]), 1)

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

    expect(moves == MOVES, "%d random taps were made and undone" % moves)
    expect(changed == MOVES, "every random tap changed the board (%d of %d)" % [changed, MOVES])
    expect(mismatches == 0, "undo restored the exact state every time (%d mismatches)" % mismatches)

    # Phase 2: completing moves. The unlocked count is part of the snapshot, so an
    # undone solve must lock the next board again, as it was before the solve.
    var completed := 0
    var completion_mismatches := 0
    for n in range(COMPLETE_BOARDS):
        var board: int = n * (Factory.COUNT - 1) / COMPLETE_BOARDS   # spread over boards 0..82
        Progress.set_level(scene.state, board)
        scene.state["unlocked"] = board + 1   # this board is the frontier; the solve unlocks the next
        scene._load_level()
        var solution: Array = Factory.reference_shades(board)
        for k in range(solution.size() - 1):
            scene._set_entry(int(solution[k]), 1)
        var before: String = _snapshot(scene)

        scene._set_entry(int(solution[solution.size() - 1]), 1)
        var solved_now: bool = Rules.complete(scene.level, scene.state["entries"])
        expect(solved_now, "board %d is solved by its last shade" % (board + 1))
        expect(not scene.next_button.disabled, "board %d: Next is enabled after the solve" % (board + 1))
        expect(int(scene.state["unlocked"]) > board + 1, "board %d: the solve unlocks the next board" % (board + 1))
        var solved_count: int = Milestones.solved_count()

        scene._undo()
        if _snapshot(scene) != before:
            completion_mismatches += 1
            if completion_mismatches <= 5:
                push_error("FAIL: undo did not restore board %d after its solve" % (board + 1))
        expect(scene.next_button.disabled, "board %d: Next is disabled again after undoing the solve" % (board + 1))
        expect(not Rules.complete(scene.level, scene.state["entries"]), "board %d: undone board is unsolved" % (board + 1))

        # Re-solving after the undo must not record the board a second time.
        scene._set_entry(int(solution[solution.size() - 1]), 1)
        expect(not scene.next_button.disabled, "board %d: Next is enabled again after re-solving" % (board + 1))
        expect(Milestones.solved_count() == solved_count, "board %d: re-solving does not record it twice" % (board + 1))
        scene._undo()
        completed += 1
        if completed % 10 == 0:
            await process_frame

    expect(completed == COMPLETE_BOARDS, "%d completing moves were undone" % completed)
    expect(completion_mismatches == 0, "undo restored the exact state after every solve (%d mismatches)" % completion_mismatches)

    scene.queue_free()
    await process_frame
    _clean()
    print("Hitori Grove undo fuzz: %d checks, %d failures, %d moves" % [checks, failures, moves])
    quit(1 if failures > 0 else 0)
