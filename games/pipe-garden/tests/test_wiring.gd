extends SceneTree
## Run 20261205-0603 wiring on the real scene: the first-board coach strip, leak caps on
## tiles, the turn count and best per board, and the route-ordered solve sweep.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Records = preload("res://scripts/records.gd")
const Coach = preload("res://scripts/coach.gd")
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
        push_error("wiring watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    HintLog.clear_all()
    Records.clear_all()
    Coach.new().reset()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Sets the board one press short of the reference solution on tile 0.
func _near_solution(scene: Node, index: int) -> void:
    var solution: Array = Factory.reference_solution(index)
    var entries: Array = solution.duplicate()
    var steps: int = Rules.orientation_count(str(scene.level["types"][0]))
    entries[0] = ((int(solution[0]) - 2 + steps) % steps) + 1
    scene.state["entries"] = entries
    scene._refresh()


func _run() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    # Coach: visible on a fresh install, advances on real actions, then hides for good.
    expect(scene.coach_panel.visible, "coach strip shows on first launch")
    expect(scene.coach_label.text.contains("Tap a pipe"), "coach step 1 text")
    scene._tap(1)
    expect(scene.coach.step >= 1, "a turn advances the coach")
    scene._tap(2)
    scene._tap(3)
    scene._tap(4)
    expect(scene.coach.step == 2, "the coach reaches the hint step after turns")
    scene._hint()
    scene._refresh()
    expect(scene.coach.done and not scene.coach_panel.visible, "a hint finishes the coach and hides the strip")

    # Leak caps: the blank board has open ends on some tiles, a solved board on none.
    scene._restart()
    var with_caps := 0
    for cell in scene.cells:
        if not (cell.leaks as Array).is_empty():
            with_caps += 1
    expect(with_caps > 0, "blank board shows leak caps (%d tiles)" % with_caps)
    var named := false
    for cell in scene.cells:
        if str(cell.accessibility_name).contains("open end"):
            named = true
    expect(named, "a leaking tile says 'open end' in its accessible name")

    # Turn count and best: solve board 1 in one counted turn.
    _near_solution(scene, 0)
    scene.turns = 4
    scene._tap(0)
    expect(scene.turns == 5, "turn counted")
    expect(scene.status_label.text.contains("Solved in 5 turns"), "solve line names the turn count: " + scene.status_label.text)
    expect(Records.best("0") == 5, "best saved for board 1 (key is the 0-based index, as HintLog)")
    var leftover := 0
    for cell in scene.cells:
        leftover += (cell.leaks as Array).size()
    expect(leftover == 0, "solved board has no leak caps")
    scene._load_level()
    expect(scene.turns == 0, "loading a board resets the count")
    expect(scene.progress_label.text.contains("Your best here: 5 turns."), "best line shows on the board")

    # Route order covers every tile, so the sweep follows the water.
    var order: Array = Rules.route_order(scene.level, Factory.reference_solution(0))
    expect(order.size() == scene.cells.size(), "route order covers every tile")

    scene.queue_free()
    await process_frame
    _clean()
    print("Pipe Garden wiring: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
