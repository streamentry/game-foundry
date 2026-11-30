extends SceneTree
## Today's garden survives closing the app (QA checklist G7) on the real scene: a half-finished
## daily garden reopens with the same rectangles, the journey save is untouched, Back to my
## boards is remembered, and a saved garden for another date is ignored.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rectangle_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(60.0)
    watchdog.timeout.connect(func() -> void:
        push_error("daily resume watchdog")
        quit(1))
    call_deferred("_run")


func _settle(frames: int = 3) -> void:
    for i in range(frames):
        await process_frame


func _start() -> Node:
    var app: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    await _settle(4)
    return app


func _stop(app: Node) -> void:
    app.queue_free()
    await _settle(3)


func _journey_text() -> String:
    if not FileAccess.file_exists(Progress.FILE_PATH):
        return ""
    return FileAccess.get_file_as_string(Progress.FILE_PATH)


func _cleanup() -> void:
    DailyBoard.clear_all()
    Daily.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


## Two rectangles of the reference answer, placed through the game's own corner taps.
func _two_moves(app: Node, index: int) -> int:
    var moves: int = 0
    for rect in Factory.solution(index):
        if moves >= 2:
            break
        if int(rect[2]) * int(rect[3]) < 2:
            continue
        app._tap_cell(rect[0], rect[1])
        app._tap_cell(rect[0] + rect[2] - 1, rect[1] + rect[3] - 1)
        moves += 1
    return moves


func _run() -> void:
    _cleanup()
    var today: String = Daily.today()
    var index: int = Daily.index_for(today, Factory.COUNT)

    # Session one: open today's garden and place two rectangles through the corner taps.
    var scene: Node = await _start()
    Progress.save(scene.state)
    var journey_before: String = _journey_text()
    var journey_level: int = int(scene.state["level"])
    scene.daily_button.pressed.emit()
    await _settle(2)
    expect(scene._in_daily(), "today's garden opens in session one")
    expect(_two_moves(scene, index) == 2, "two real rectangles were placed on today's garden")
    var placed_before: Array = scene.state["rectangles"].duplicate(true)
    expect(not placed_before.is_empty(), "the moves changed today's rectangles")
    await _stop(scene)

    # Session two: the app reopens on today's garden with the same rectangles.
    scene = await _start()
    expect(scene._in_daily(), "closing mid-daily reopens today's garden")
    expect(int(scene.state["level"]) == index, "reopened garden is today's index")
    expect(scene.state["rectangles"] == placed_before, "reopened garden has the same rectangles")
    expect(_journey_text() == journey_before, "journey save is unchanged after the daily moves")
    expect(int(scene.journey_state.get("level", -1)) == journey_level, "the journey level is remembered")

    # Back to my boards is remembered: the next launch opens the journey.
    scene.daily_button.pressed.emit()
    await _settle(2)
    expect(not scene._in_daily(), "Back to my boards leaves today's garden")
    await _stop(scene)

    scene = await _start()
    expect(not scene._in_daily(), "after Back to my boards the app opens the journey")
    expect(int(scene.state["level"]) == journey_level, "journey level is the same after relaunch")
    scene.daily_button.pressed.emit()
    await _settle(2)
    expect(scene._in_daily(), "Today's board opens again after relaunch")
    expect(scene.state["rectangles"] == placed_before, "Today's board brings the same rectangles back")
    await _stop(scene)

    # A saved daily garden for another date is ignored.
    var other: Array = [[0, 0, 1, 2]]
    DailyBoard.save("2000-01-01", true, {"version": Progress.VERSION, "level": index,
        "unlocked": 1, "rectangles": other})
    scene = await _start()
    expect(not scene._in_daily(), "a daily garden saved for another date does not reopen")
    scene.daily_button.pressed.emit()
    await _settle(2)
    expect(scene.state["rectangles"] == [], "a daily garden for another date is not restored")
    await _stop(scene)

    _cleanup()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
