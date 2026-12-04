extends SceneTree
## Undo returns the exact state (QA checklist G4). On the real scene, 1,000 random
## squares are tapped and undone; the saved journey, today's marks, the board on
## screen and the undo history must match the snapshot taken before each tap.
## Every 10th round keeps a few taps so the boards are not always blank, and the
## two boards are switched now and then.
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const ROUNDS := 1000
const SEED := 20261129
const HISTORY_CAP := 60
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
    Daily.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    if FileAccess.file_exists("user://settings.json"):  # tap mode starts as Cycle
        DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.json"))


func _snapshot(app: Node) -> String:
    return JSON.stringify({
        "level": app.state["level"],
        "unlocked": app.state["unlocked"],
        "journey": app.state["entries"],
        "daily_index": app.daily_index,
        "daily": app.daily_entries,
        "board": app._entries(),
        "history": app.history,
    })


func _run() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    var rng := RandomNumberGenerator.new()
    rng.seed = SEED
    var cells: int = scene.cells.size()
    var moved := 0
    var mismatches := 0
    for round in range(ROUNDS):
        if round % 97 == 96:
            scene._daily_pressed()
        if scene.history.size() >= HISTORY_CAP - 4:
            scene._restart()
        if round % 10 == 9:
            for k in range(3):
                scene._tap(rng.randi_range(0, cells - 1))
            continue
        var before := _snapshot(scene)
        var size_before: int = scene.history.size()
        scene._tap(rng.randi_range(0, cells - 1))
        if scene.history.size() == size_before + 1:
            moved += 1
            scene._undo()
        if _snapshot(scene) != before:
            mismatches += 1
            if mismatches <= 3:
                push_error("FAIL: undo did not restore round %d" % round)
    expect(mismatches == 0, "undo restores the exact state after every tap (%d mismatches)" % mismatches)
    expect(moved >= ROUNDS * 0.8, "most random taps were recorded and undone (%d)" % moved)
    expect(scene.history.size() < HISTORY_CAP, "the undo history stays capped")
    scene.queue_free()
    await process_frame
    _clean()
    print("undo fuzz checks=%d failures=%d rounds=%d undone=%d" % [checks, failures, ROUNDS, moved])
    quit(1 if failures > 0 else 0)
