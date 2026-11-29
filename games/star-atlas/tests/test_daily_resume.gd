extends SceneTree
## Today's board survives closing the app (QA checklist G7) on the real scene:
## an open daily board comes back with the same entries after a restart, the journey
## save never changes, Back to my boards is remembered, and a saved board for another
## date is ignored. Marks are made through the game's own tap function.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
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


func _clean() -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _open_scene() -> Node:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    return scene


func _journey_text() -> String:
    return JSON.stringify(Progress.load_saved())


func _run() -> void:
    _clean()
    var scene: Node = await _open_scene()
    var journey_level: int = int(scene.state["level"])
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    var journey_before: String = _journey_text()

    scene.daily_button.pressed.emit()
    expect(int(scene.state["level"]) == today_index, "today's board is open")
    scene._tap(0)
    scene._tap(4)
    var entries_before: Array = scene.state["entries"].duplicate()
    expect(entries_before != Rules.blank(scene.level), "today's board has marks after two taps")
    expect(_journey_text() == journey_before, "marking today's board leaves the journey save unchanged")
    scene.queue_free()
    await process_frame

    # Restart with today's board open: same entries come back.
    scene = await _open_scene()
    expect(DailyBoard.was_open(Daily.today()), "the daily board is recorded as open")
    expect(int(scene.state["level"]) == today_index, "restart opens today's board")
    expect(scene.daily_button.text == "Back to my boards", "restart shows Back to my boards")
    expect(scene.state["entries"] == entries_before, "restart keeps the same entries")
    expect(int(scene.journey_state.get("level", -1)) == journey_level, "restart remembers the journey level")
    expect(_journey_text() == journey_before, "the journey save is unchanged after restart")

    # Back to my boards: closed state is remembered.
    scene.daily_button.pressed.emit()
    expect(int(scene.state["level"]) == journey_level, "Back to my boards returns to the journey")
    expect(not DailyBoard.was_open(Daily.today()), "leaving today's board records it as closed")
    scene.queue_free()
    await process_frame

    scene = await _open_scene()
    expect(int(scene.state["level"]) == journey_level, "restart after Back opens the journey")
    expect(scene.daily_button.text == "Today's board", "restart after Back shows Today's board")

    # Today's board again: the same entries come back.
    scene.daily_button.pressed.emit()
    expect(scene.state["entries"] == entries_before, "Today's board resumes the same entries")
    scene.queue_free()
    await process_frame

    # A saved board for another date is ignored.
    _clean()
    var other_entries: Array = Rules.blank(Factory.make(today_index))
    other_entries[1] = 1
    DailyBoard.save("2000-01-01", true, {"version": 1, "level": today_index,
        "unlocked": Factory.COUNT, "entries": other_entries})
    expect(not DailyBoard.was_open(Daily.today()), "another date's open board is not open today")
    scene = await _open_scene()
    expect(int(scene.state["level"]) == journey_level, "another date's board does not open on start")
    scene.daily_button.pressed.emit()
    expect(scene.state["entries"] == Rules.blank(scene.level), "another date's entries are ignored")
    expect(scene.state["entries"] != other_entries, "another date's entries do not reach today's board")
    scene.queue_free()
    await process_frame

    _clean()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
