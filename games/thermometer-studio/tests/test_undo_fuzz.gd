extends SceneTree
## Undo returns the exact state (QA checklist G4). On the real scene, 1,000 times:
## snapshot the full game state (entries, unlocked boards and the undo history depth),
## make one random tap through the game's own tap path, undo, and compare. Boards are
## set close to solved so some taps finish a level and change unlocks; undo must put
## those back too.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Daily = preload("res://scripts/daily.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(240.0)
    watchdog.timeout.connect(func() -> void:
        push_error("undo fuzz watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Puts the app on a random board with its answer filled in, minus one or two tubes,
## so a single random tap can complete the level.
func _near_solved(app, rng: RandomNumberGenerator) -> void:
    var index: int = rng.randi_range(0, Factory.COUNT - 1)
    Progress.set_level(app.state, index)
    app.state["unlocked"] = maxi(index + 1, rng.randi_range(1, Factory.COUNT))
    var answer: Array = Factory.reference_solution(index)
    var entries: Array = answer.duplicate()
    for _k in range(rng.randi_range(1, 2)):
        var tube: int = rng.randi_range(0, entries.size() - 1)
        entries[tube] = 0
    app.state["entries"] = entries
    app._load_level()


func _run() -> void:
    _clean()
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "Godot project main scene loads")
    if source == null:
        quit(1)
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261129
    var moves: int = 0
    var solves: int = 0
    var unlock_changes: int = 0
    for i in range(1000):
        if i % 20 == 0:
            _near_solved(app, rng)
        var before_state: String = JSON.stringify(app.state)
        var before_depth: int = app.history.size()
        var before_unlocked: int = int(app.state["unlocked"])
        var cell: int = rng.randi_range(0, 15)
        app._tap(cell)
        moves += 1
        var after_tap: String = JSON.stringify(app.state)
        expect(after_tap != before_state, "move %d (cell %d) changes the state" % [i, cell])
        if Rules.complete(app.level, app.state["entries"]):
            solves += 1
        if int(app.state["unlocked"]) != before_unlocked:
            unlock_changes += 1
        app._undo()
        var after_undo: String = JSON.stringify(app.state)
        expect(after_undo == before_state, "move %d (cell %d): undo restores the exact state" % [i, cell])
        expect(app.history.size() == before_depth, "move %d: undo depth restored" % i)
    expect(unlock_changes > 0, "fuzz reached moves that change unlocks (%d)" % unlock_changes)
    print("undo fuzz: %d moves, %d solving moves, %d unlock changes, %d checks, %d failures"
        % [moves, solves, unlock_changes, checks, failures])
    app.queue_free()
    await process_frame
    _clean()
    quit(0 if failures == 0 else 1)
