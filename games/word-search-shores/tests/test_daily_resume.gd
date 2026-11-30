extends SceneTree
## Today's board survives closing the app (QA checklist G7), on the real scene:
## moves made on today's board are there after a restart, the journey save is
## unchanged, Back to my boards is remembered, and another date's board is ignored.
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


func _start() -> Node:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    return scene


func _close(scene: Node) -> void:
    scene.queue_free()
    await process_frame


func _run() -> void:
    _clean()
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    var scene: Node = await _start()
    expect(int(scene.state["level"]) == 0, "a fresh app opens journey board 1")
    var journey_before: Dictionary = Progress.load_saved()

    # Open today's board and make two real moves through the game's tap function.
    scene.daily_button.pressed.emit()
    expect(DailyBoard.was_open(Daily.today()), "opening today's board is saved as open")
    var paths: Array = Factory.reference_paths(today_index)
    for path in paths.slice(0, 2):
        scene._tap(int(path[0]))
        scene._tap(int(path[path.size() - 1]))
    var entries_before: Array = scene.state["entries"].duplicate(true)
    expect(int(entries_before[0]) == 1 and int(entries_before[1]) == 1,
        "two words are found on today's board")

    # Close the app mid-daily and open a new scene: it comes back to today's board.
    await _close(scene)
    scene = await _start()
    expect(scene.daily_button.text == "Back to my boards", "a restart reopens today's board")
    expect(int(scene.state["level"]) == today_index, "the restart plays today's board index")
    expect(scene.state["entries"] == entries_before, "the restart keeps the same entries")
    expect(Progress.load_saved() == journey_before, "the journey save is unchanged by today's board")

    # Back to my boards: the journey opens on the next start.
    scene.daily_button.pressed.emit()
    expect(int(scene.state["level"]) == 0, "Back to my boards returns to the journey")
    expect(not DailyBoard.was_open(Daily.today()), "leaving today's board is saved as closed")
    await _close(scene)
    scene = await _start()
    expect(scene.daily_button.text == "Today's board", "a restart after Back opens the journey")
    expect(int(scene.state["level"]) == 0, "a restart after Back plays journey board 1")

    # Today's board again: the same entries come back.
    scene.daily_button.pressed.emit()
    expect(scene.state["entries"] == entries_before, "Today's board resumes the same entries")
    expect(Progress.load_saved() == journey_before, "the journey save still unchanged")

    # A saved board for another date is ignored.
    var other: Dictionary = scene.state.duplicate(true)
    await _close(scene)
    DailyBoard.save("2000-01-01", true, other)
    scene = await _start()
    expect(scene.daily_button.text == "Today's board", "another date's open board is not reopened")
    scene.daily_button.pressed.emit()
    expect(scene.state["entries"] == Rules.blank(scene.level),
        "another date's saved entries are not used for today")

    await _close(scene)
    _clean()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
