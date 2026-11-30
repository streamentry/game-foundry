extends SceneTree
## Undo returns the exact state (QA checklist G4) on the real scene:
##   - undoing the move that solves a bay also re-locks the next bay, so Next
##     never skips an unsolved board;
##   - 1,000 rounds: snapshot, make one random legal tap, undo, and the snapshot
##     must match. About one move in five is kept, so the search reaches many
##     different board states.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const ROUNDS: int = 1000
const KEEP_CHANCE: float = 0.2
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
    Daily.clear_all()
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


## Everything a move can change in the game state: bay, board and unlocked bays.
## The undo stack is left out on purpose: it is capped at 50 steps, so the oldest
## step is dropped when a 51st move is made and cannot come back on undo.
func _snapshot(app) -> String:
    return JSON.stringify({
        "level": app.state["level"],
        "unlocked": app.state["unlocked"],
        "entries": app.state["entries"],
    })


func _open_cells(app) -> Array:
    var blank: Array = Rules.blank(app.level)
    var result: Array = []
    for id in range(blank.size()):
        if int(blank[id]) == 0:
            result.append(id)
    return result


## Taps one open square until it shows `value` (each tap is one undoable move).
func _tap_to(app, id: int, value: int) -> void:
    var taps: int = 0
    while int(app.state["entries"][id]) != value and taps < 3:
        app._tap(id)
        taps += 1


func _run() -> void:
    _cleanup()
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "Godot project main scene loads")
    if source == null:
        _cleanup()
        quit(1)
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame

    # Solving, then undoing the solving move, leaves bay 1 unsolved and Next locked.
    var reference: Array = Factory.reference_solution(0)
    var open_ids: Array = _open_cells(app)
    var last: int = int(open_ids.back())
    for id in open_ids:
        if int(id) != last:
            _tap_to(app, int(id), int(reference[int(id)]))
    _tap_to(app, last, int(reference[last]))
    expect(Rules.complete(app.level, app.state["entries"]), "bay 1 can be solved by taps")
    expect(int(app.state["unlocked"]) == 2, "solving bay 1 unlocks bay 2")
    app._undo()
    expect(not Rules.complete(app.level, app.state["entries"]), "undo takes back the solving move")
    expect(int(app.state["unlocked"]) == 1, "undo re-locks bay 2")
    expect(app.next_button.disabled, "Next stays disabled after undoing the solve")

    # 1,000 rounds of random single moves.
    app._restart()
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261129
    var undone: int = 0
    var kept: int = 0
    var mismatches: int = 0
    var first_mismatch: String = ""
    for round in range(ROUNDS):
        if Rules.complete(app.level, app.state["entries"]):
            app._restart()
        var open: Array = _open_cells(app)
        if open.is_empty():
            app._restart()
            continue
        var before: String = _snapshot(app)
        app._tap(int(open[rng.randi_range(0, open.size() - 1)]))
        if rng.randf() < KEEP_CHANCE:
            kept += 1
            continue
        app._undo()
        undone += 1
        var after: String = _snapshot(app)
        if after != before:
            mismatches += 1
            if first_mismatch == "":
                first_mismatch = "round %d: after undo %s, before %s" % [round, after, before]
    expect(undone >= 700, "enough moves were undone and checked (%d)" % undone)
    expect(mismatches == 0, "undo restored the exact state in all %d checks (%d mismatches; first: %s)"
        % [undone, mismatches, first_mismatch])
    print("Undo fuzz: rounds=%d undone=%d kept=%d mismatches=%d" % [ROUNDS, undone, kept, mismatches])

    app.queue_free()
    await process_frame
    _cleanup()
    print("Undo: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
