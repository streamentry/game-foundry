extends SceneTree
## Today's board survives closing the app (QA checklist G7), on the real scene:
## marks made on today's board are kept after a restart, the journey save is never
## changed by the daily board, Back to my boards and Today's board both resume the
## same marks, and a daily save for another date is ignored.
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


## Opens a fresh instance of the real scene and waits for it to build.
func _open_scene() -> Node:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    return scene


func _close_scene(scene: Node) -> void:
    scene.queue_free()
    await process_frame
    await process_frame


func _same_entries(a: Array, b: Array) -> bool:
    if a.size() != b.size():
        return false
    for i in range(a.size()):
        if int(a[i]) != int(b[i]):
            return false
    return true


func _run() -> void:
    _clean()
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)

    # Open today's board and make two real marks through the game's own tap function.
    var scene: Node = await _open_scene()
    var journey_before: String = JSON.stringify(Progress.load_saved())
    scene.daily_button.pressed.emit()
    expect(scene.daily_button.text == "Back to my boards", "today's board is open before the moves")
    var blank: Array = Rules.blank(scene.level)
    scene._tap(0)
    scene._tap(5)
    var entries_before: Array = scene.state["entries"].duplicate()
    expect(not _same_entries(entries_before, blank), "the taps changed today's board")
    expect(DailyBoard.was_open(Daily.today()), "the daily save records today's board as open")
    expect(JSON.stringify(Progress.load_saved()) == journey_before, "marks on today's board leave the journey save unchanged")
    await _close_scene(scene)

    # Closing the app mid-daily: the next start opens today's board with the same marks.
    scene = await _open_scene()
    expect(scene.daily_button.text == "Back to my boards", "a restart opens today's board")
    expect(int(scene.state["level"]) == today_index, "a restart plays the same board index")
    expect(_same_entries(scene.state["entries"], entries_before), "a restart keeps today's marks")
    expect(JSON.stringify(Progress.load_saved()) == journey_before, "the journey save is unchanged after the restart")

    # Back to my boards: the journey opens, and the daily save is closed.
    scene.daily_button.pressed.emit()
    expect(scene.daily_button.text == "Today's board", "Back to my boards shows the journey")
    expect(int(scene.state["level"]) == 0, "Back to my boards opens journey round 1")
    expect(not DailyBoard.was_open(Daily.today()), "leaving today's board records it as closed")
    await _close_scene(scene)

    # A restart after leaving opens the journey, not today's board.
    scene = await _open_scene()
    expect(scene.daily_button.text == "Today's board", "a restart after leaving opens the journey")
    expect(int(scene.state["level"]) == 0, "a restart after leaving plays journey round 1")

    # Today's board again: the same marks come back.
    scene.daily_button.pressed.emit()
    expect(int(scene.state["level"]) == today_index, "Today's board again plays the same board index")
    expect(_same_entries(scene.state["entries"], entries_before), "Today's board again resumes the same marks")
    await _close_scene(scene)

    # A daily save for another date is ignored: the journey opens and today starts fresh.
    var other_entries: Array = Rules.blank(Factory.make(today_index))
    other_entries[0] = 1
    var other_state := {"version": 1, "level": today_index, "unlocked": 1, "entries": other_entries}
    expect(DailyBoard.save("2000-01-01", true, other_state), "a save for another date is written")
    scene = await _open_scene()
    expect(scene.daily_button.text == "Today's board", "another date's open board is not reopened")
    expect(int(scene.state["level"]) == 0, "another date's open board does not move the journey")
    scene.daily_button.pressed.emit()
    expect(_same_entries(scene.state["entries"], Rules.blank(scene.level)),
        "another date's marks are not used for today's board")
    await _close_scene(scene)

    _clean()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
