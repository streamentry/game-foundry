extends SceneTree
## Today's board survives closing the app (G7): an open daily board with real moves comes back
## after a restart with the same aim and attempts; the journey save is untouched; Back to my boards
## opens the journey; Today's board again returns the same entries; a saved board for another date is ignored.
const Factory = preload("res://scripts/board_factory.gd")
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


## Starts the real scene and lets it build and load.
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


func _aim(scene: Node) -> Array:
    return [float(scene.state["angle"]), int(scene.state["attempts"])]


func _run() -> void:
    _clean()
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)

    # First session: open today's board, turn the aim once and take one shot (real moves).
    var first: Node = await _open_scene()
    first.daily_button.pressed.emit()
    expect(first._in_daily(), "today's board opens in the first session")
    first._turn(5.0)
    first.motion.reduced_motion = true  # the shot lands at once
    first._fire()
    var entries: Array = _aim(first)
    expect(int(entries[1]) == 1, "one shot was taken on today's board")
    expect(DailyBoard.was_open(Daily.today()), "today's board is saved as open while it is on screen")
    var journey_before: Dictionary = Progress.load_saved()
    await _close_scene(first)

    # Restart: the app comes back on today's board with the same entries.
    var second: Node = await _open_scene()
    expect(second._in_daily(), "a restart reopens today's board")
    expect(int(second.state["level"]) == today_index, "the reopened board is today's index")
    expect(_aim(second) == entries, "the reopened board has the same aim and attempts")
    expect(Progress.load_saved() == journey_before, "the journey save is unchanged by today's board")
    expect(int(second.journey_state.get("level", -1)) == int(journey_before["level"]),
        "the journey copy still points at the journey board")

    # Back to my boards: the journey opens, and the daily board is no longer open.
    second.daily_button.pressed.emit()
    expect(not second._in_daily(), "Back to my boards leaves today's board")
    expect(not DailyBoard.was_open(Daily.today()), "leaving saves today's board as closed")
    await _close_scene(second)

    var third: Node = await _open_scene()
    expect(not third._in_daily(), "after leaving, a restart opens the journey")
    expect(int(third.state["level"]) == int(journey_before["level"]), "the restart opens the same journey board")

    # Today's board again: the same entries come back.
    third.daily_button.pressed.emit()
    expect(third._in_daily(), "Today's board opens again")
    expect(_aim(third) == entries, "Today's board again returns the same entries")
    await _close_scene(third)

    # A saved daily state for another date is ignored.
    DailyBoard.save("2000-01-01", true, {"version": 1, "level": 3, "unlocked": 1, "angle": -70.0, "attempts": 9})
    var fourth: Node = await _open_scene()
    expect(not fourth._in_daily(), "a board saved for another date does not reopen")
    fourth.daily_button.pressed.emit()
    expect(fourth._in_daily() and int(fourth.state["level"]) == today_index,
        "Today's board ignores another date's saved board")
    expect(_aim(fourth) == [-45.0, 0], "another date's aim and attempts are not used for today")
    await _close_scene(fourth)

    _clean()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
