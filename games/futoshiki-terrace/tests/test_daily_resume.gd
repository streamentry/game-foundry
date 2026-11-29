extends SceneTree
## Today's board survives closing the app (QA checklist G7): a half-finished daily
## board reopens with the same entries after a restart, Back to my boards opens the
## journey, Today's board brings the entries back, the journey save is never changed
## by the daily board, and a saved board for another date is ignored.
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


func _new_scene() -> Node:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    return scene


func _settle() -> void:
    for i in range(4):
        await process_frame


func _free(scene: Node) -> void:
    scene.queue_free()
    await process_frame


func _run() -> void:
    _clean()
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    var answer: Array = Factory.reference_answer(today_index)

    # First session: save the journey, open today's board and make two real moves.
    var scene: Node = _new_scene()
    await _settle()
    scene._save()
    var journey_before: Dictionary = Progress.load_saved()
    var journey_level: int = int(scene.state["level"])
    scene.daily_button.pressed.emit()
    expect(scene._in_daily(), "today's board opens")
    var blanks_before: int = 16 - Rules.givens(scene.level).size()
    var moved: int = 0
    for i in range(16):
        if moved >= 2:
            break
        if Rules.givens(scene.level).has(i):
            continue
        scene._select(i)
        scene._enter(int(answer[i]))
        moved += 1
    expect(moved == 2, "two blank squares were available to play")
    var entries: Array = scene.state["entries"].duplicate()
    expect(int(entries.count(0)) == blanks_before - 2, "the daily board holds the two moves")
    expect(DailyBoard.was_open(Daily.today()), "the open daily board is saved")
    expect(Progress.load_saved() == journey_before, "daily moves leave the journey save unchanged")
    await _free(scene)

    # Restart: the app opens today's board with the same entries.
    scene = _new_scene()
    await _settle()
    expect(scene._in_daily(), "after a restart the open daily board comes back")
    expect(int(scene.state["level"]) == today_index, "the restarted board is today's index")
    expect(scene.state["entries"] == entries, "the restarted board has the same entries")
    expect(scene.daily_button.text == "Back to my boards", "the button reads Back to my boards after restart")
    expect(Progress.load_saved() == journey_before, "the journey save is unchanged after restart")

    # Back to my boards: the journey opens and the daily board is closed on disk.
    scene.daily_button.pressed.emit()
    expect(not scene._in_daily(), "Back to my boards leaves today's board")
    expect(int(scene.state["level"]) == journey_level, "Back opens the journey board")
    expect(not DailyBoard.was_open(Daily.today()), "closing today's board is saved as closed")
    await _free(scene)

    # Restart on the journey: the journey opens, not today's board.
    scene = _new_scene()
    await _settle()
    expect(not scene._in_daily(), "a restart after Back opens the journey")
    expect(int(scene.state["level"]) == journey_level, "the restart opens the same journey board")

    # Today's board again: the same entries come back.
    scene.daily_button.pressed.emit()
    expect(scene.state["entries"] == entries, "Today's board brings the same entries back")
    scene.daily_button.pressed.emit()
    await _free(scene)

    # A saved board for another date is ignored.
    var foreign: Dictionary = {"version": 1, "level": today_index, "unlocked": 1,
        "entries": Rules.blank(Factory.make(today_index))}
    foreign["entries"][Rules.blank(Factory.make(today_index)).find(0)] = 4
    DailyBoard.save("2000-01-01", true, foreign)
    scene = _new_scene()
    await _settle()
    expect(not scene._in_daily(), "another date's open board is not reopened")
    scene.daily_button.pressed.emit()
    expect(scene._in_daily(), "Today's board opens when only another date was saved")
    expect(scene.state["entries"] == Rules.blank(Factory.make(today_index)),
        "another date's entries are not used for today")
    await _free(scene)

    _clean()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
