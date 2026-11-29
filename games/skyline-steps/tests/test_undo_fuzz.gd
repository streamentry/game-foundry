extends SceneTree
const DailyBoard = preload("res://scripts/daily_board.gd")
## Undo returns the exact state (QA checklist G4). On the real scene: up to 1,000 effective random
## moves (a tap on a random empty square, then a random digit 0-4 with 0 = Erase). Each move that
## changes the board is undone and the snapshot must match what it was before the move.
## Solving is the one thing Undo does not take back: the next board stays unlocked and the
## badge stays earned (checked separately to only ever go up). Boards are switched between
## journey levels and today's board during the run.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const MOVES: int = 1000
const MAX_ATTEMPTS: int = 20000
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _cleanup() -> void:
    DailyBoard.clear_all()
    Daily.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))

## Everything a move can change, except `unlocked` and the badge count (see the header).
func _snapshot(app) -> String:
    var progress: Dictionary = app.state.duplicate()
    progress.erase("unlocked")
    return "%s|%s|%s|%s|%s|%d|%s" % [
        JSON.stringify(progress), JSON.stringify(app._entries()), JSON.stringify(app.daily_entries),
        str(app.daily_session), str(app._board_index()), app.history.size(), app.solve_extra]

func _run() -> void:
    _cleanup()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    scene.motion.reduced_motion = true
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261129
    var moves: int = 0
    var attempts: int = 0
    var undone: int = 0
    var mismatches: int = 0
    var unlocked_floor: int = int(scene.state["unlocked"])
    var solved_floor: int = Milestones.solved_count()
    while moves < MOVES and attempts < MAX_ATTEMPTS:
        attempts += 1
        if attempts % 100 == 0:
            if rng.randf() < 0.5:
                scene._toggle_daily()
            else:
                Progress.set_level(scene.state, rng.randi_range(0, Factory.COUNT - 1))
                scene._load_level()
        var open_squares: Array = []
        for p in range(16):
            if int(Rules.blank(scene.level)[p]) == 0:
                open_squares.append(p)
        var target: int = open_squares[rng.randi_range(0, open_squares.size() - 1)]
        var value: int = rng.randi_range(0, 4)
        var before: String = _snapshot(scene)
        var entries_before: String = JSON.stringify(scene._entries())
        scene._select(target)
        scene._enter(value)
        if JSON.stringify(scene._entries()) == entries_before:
            continue
        moves += 1
        scene._undo()
        undone += 1
        if _snapshot(scene) != before:
            mismatches += 1
            if mismatches <= 3:
                push_error("undo mismatch after move %d (square %d, value %d)" % [moves, target, value])
        var unlocked_now: int = int(scene.state["unlocked"])
        expect(unlocked_now >= unlocked_floor, "unlocked boards never go down (move %d)" % moves)
        unlocked_floor = maxi(unlocked_floor, unlocked_now)
        expect(Milestones.solved_count() >= solved_floor, "earned badges never go down (move %d)" % moves)
        solved_floor = maxi(solved_floor, Milestones.solved_count())

    expect(moves == MOVES, "%d effective moves were made (%d attempts)" % [MOVES, attempts])
    expect(undone == moves, "every effective move was undone")
    expect(mismatches == 0, "undo returned the exact state after every move (%d mismatches)" % mismatches)

    _cleanup()
    scene.queue_free()
    await process_frame
    print("undo fuzz moves=%d attempts=%d mismatches=%d checks=%d failures=%d" % [moves, attempts, mismatches, checks, failures])
    quit(1 if failures > 0 or mismatches > 0 else 0)
