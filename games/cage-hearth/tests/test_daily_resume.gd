extends SceneTree
## Today's board survives closing the app (QA checklist G7) on the real scene: moves on
## today's board are kept across a fresh scene, the journey save is never touched, Back to
## my boards does not reopen the daily board, and a saved board for another date is ignored.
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
    return scene


func _close_scene(scene: Node) -> void:
    scene.queue_free()
    await process_frame
    await process_frame


func _run() -> void:
    _clean()
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    var answer: Array = Factory.reference_solution(today_index)
    var blank: Array = Rules.blank(Factory.make(today_index))
    var first_cells: Array = []
    for i in range(blank.size()):
        if int(blank[i]) == 0 and first_cells.size() < 2:
            first_cells.append(i)

    # First session: open today's board and make two real moves.
    var scene: Node = _open_scene()
    for i in range(4):
        await process_frame
    var journey_before: Dictionary = Progress.load_saved()
    expect(not DailyBoard.was_open(Daily.today()), "no daily board is open before the first visit")
    scene.daily_button.pressed.emit()
    expect(int(scene.state["level"]) == today_index, "today's board is open in the first session")
    for cell in first_cells:
        scene._set_entry(int(cell), int(answer[int(cell)]))
    var entries_before: Array = scene.state["entries"].duplicate(true)
    expect(entries_before != blank, "the two moves changed today's board")
    expect(DailyBoard.was_open(Daily.today()), "closing mid-daily leaves today's board marked open")
    expect(Progress.load_saved() == journey_before, "moves on today's board leave the journey save unchanged")
    await _close_scene(scene)

    # Second session: the app opens straight into today's board with the same entries.
    scene = _open_scene()
    for i in range(4):
        await process_frame
    expect(scene._in_daily(), "a relaunch opens today's board")
    expect(scene.daily_button.text == "Back to my boards", "the button reads Back to my boards after relaunch")
    expect(scene.state["entries"] == entries_before, "the same entries come back after relaunch")
    expect(int(scene.state["unlocked"]) == int(journey_before.get("unlocked", 1)),
        "unlocked boards come from the journey after relaunch")
    expect(Progress.load_saved() == journey_before, "the journey save is unchanged after relaunch")

    # Back to my boards: the journey opens on the next launch.
    scene.daily_button.pressed.emit()
    expect(int(scene.state["level"]) == int(journey_before.get("level", 0)), "Back to my boards returns to the journey")
    expect(not DailyBoard.was_open(Daily.today()), "leaving today's board clears the open flag")
    await _close_scene(scene)

    scene = _open_scene()
    for i in range(4):
        await process_frame
    expect(not scene._in_daily(), "after Back to my boards the next launch opens the journey")
    expect(int(scene.state["level"]) == int(journey_before.get("level", 0)), "the next launch shows the journey puzzle")

    # Today's board again: the same entries come back.
    scene.daily_button.pressed.emit()
    expect(scene.state["entries"] == entries_before, "re-entering today's board resumes the same entries")
    await _close_scene(scene)

    # A saved board for another date is ignored.
    var other_entries: Array = blank.duplicate()
    other_entries[int(first_cells[0])] = 1
    DailyBoard.save("2000-01-01", true, {"version": Progress.VERSION, "level": today_index,
        "unlocked": 1, "entries": other_entries})
    expect(not DailyBoard.was_open(Daily.today()), "a daily board saved for another date is not open today")
    scene = _open_scene()
    for i in range(4):
        await process_frame
    expect(not scene._in_daily(), "another date's daily board does not open on launch")
    scene.daily_button.pressed.emit()
    expect(scene.state["entries"] == blank, "another date's daily entries are not used for today")
    await _close_scene(scene)

    _clean()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
