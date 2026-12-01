extends SceneTree
## Today's board survives closing the app (QA checklist G7) on the real scene: moves made
## on today's board come back after a restart, the journey save is never touched, Back to
## my boards leaves the journey open, and a saved board for another date is ignored.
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


func _frames(count: int) -> void:
    for i in range(count):
        await process_frame


func _open_scene() -> Node:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await _frames(4)
    return scene


func _close_scene(scene: Node) -> void:
    scene.queue_free()
    await _frames(2)


func _run() -> void:
    _clean()
    var scene: Node = await _open_scene()
    var journey_level: int = int(scene.state["level"])
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)

    # Open today's board and make two real moves through the game's own move path.
    scene.daily_button.pressed.emit()
    expect(scene.daily_session and scene.daily_index == today_index, "today's board is open")
    var journey_before: Dictionary = Progress.load_saved()
    var solution: Array = Factory.reference_solution(today_index)
    var blank: Array = Rules.blank(scene.level)
    var placed: int = 0
    for index in range(blank.size()):
        if placed == 2:
            break
        if int(blank[index]) == 0:
            scene._set_entry(index, int(solution[index]))
            placed += 1
    expect(placed == 2, "two open squares were filled on today's board")
    var entries_before: Array = scene.daily_entries.duplicate()
    expect(entries_before.count(0) < entries_before.size(), "moves are on today's board")
    expect(DailyBoard.was_open(Daily.today()), "the open board is saved")
    expect(Progress.load_saved() == journey_before, "moves on today's board leave the journey save unchanged")
    await _close_scene(scene)

    # Restart: today's board opens by itself with the same entries.
    scene = await _open_scene()
    expect(scene.daily_session, "after restart today's board is open")
    expect(scene.daily_button.text == "Back to my boards", "after restart the button reads Back to my boards")
    expect(scene.daily_entries == entries_before, "after restart the same entries come back")
    expect(int(scene.state["unlocked"]) == int(journey_before["unlocked"]), "unlocked comes from the journey")
    expect(Progress.load_saved() == journey_before, "the journey save is unchanged after restart")

    # Back to my boards: the journey opens and today's board is saved closed.
    scene.daily_button.pressed.emit()
    expect(not scene.daily_session and int(scene.state["level"]) == journey_level,
        "Back to my boards opens the journey")
    expect(not DailyBoard.was_open(Daily.today()), "leaving today's board saves it as closed")
    await _close_scene(scene)

    # Restart after leaving: the journey opens, and today's board resumes the same entries.
    scene = await _open_scene()
    expect(not scene.daily_session and int(scene.state["level"]) == journey_level,
        "after leaving, restart opens the journey")
    scene.daily_button.pressed.emit()
    expect(scene.daily_entries == entries_before, "Today's board again resumes the same entries")
    scene.daily_button.pressed.emit()
    await _close_scene(scene)

    # A saved board for another date is ignored.
    DailyBoard.save("2000-01-01", true, {"version": 1, "level": today_index, "unlocked": 1, "entries": entries_before})
    scene = await _open_scene()
    expect(not scene.daily_session, "another date's open board is not reopened")
    scene.daily_button.pressed.emit()
    expect(scene.daily_entries == Rules.blank(Factory.make(today_index)), "another date's entries are not used")
    scene.daily_button.pressed.emit()
    await _close_scene(scene)

    _clean()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
