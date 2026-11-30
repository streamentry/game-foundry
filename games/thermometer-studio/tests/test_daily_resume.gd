extends SceneTree
## Today's board survives closing the app (QA checklist G7), on the real scene: moves
## made on Today's board are kept when the app is closed and reopened, the journey
## save never changes, Back to my boards leaves the daily board closed, and a saved
## board from another date is ignored.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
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
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## A fresh instance of the real main scene, as if the app had just been opened.
func _open():
    var app = load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    await process_frame
    return app


func _close(app) -> void:
    app.queue_free()
    await process_frame


func _run() -> void:
    _clean()
    var daily_index: int = Daily.index_for(Daily.today(), Factory.COUNT)

    # First session: enter Today's board and make two real moves through the tap path.
    var app = await _open()
    var journey_level: int = int(app.state["level"])
    var journey_unlocked: int = int(app.state["unlocked"])
    var journey_entries: Array = app.state["entries"].duplicate()
    app.daily_button.pressed.emit()
    await process_frame
    expect(not app.journey.is_empty(), "Today's board is open after pressing the button")
    expect(DailyBoard.was_open(Daily.today()), "entering Today's board saves it as open before any move")

    var answer: Array = Factory.reference_solution(daily_index)
    var moves: int = 0
    for i in range(answer.size()):
        if int(answer[i]) > 0 and moves < 2:
            var tube: Array = app.level["tubes"][i]
            app._tap(int(tube[0]))
            moves += 1
    expect(moves == 2, "two real moves were made on Today's board")
    var daily_entries: Array = app.state["entries"].duplicate()
    expect(daily_entries != Rules.blank(app.level), "the moves changed Today's board")
    await _close(app)

    # Reopen: the app comes back to Today's board with the same entries.
    app = await _open()
    expect(not app.journey.is_empty(), "reopening the app returns to Today's board")
    expect(int(app.state["level"]) == daily_index, "reopened on today's board index")
    expect(app.state["entries"] == daily_entries, "reopened with the same entries")
    expect(app.daily_button.text == "Back to my boards", "button reads Back to my boards after reopening")
    var saved: Dictionary = Progress.load_saved()
    expect(int(saved["level"]) == journey_level, "journey level is unchanged by Today's board")
    expect(int(saved["unlocked"]) == journey_unlocked, "journey unlocked count is unchanged by Today's board")
    expect(saved["entries"] == journey_entries, "journey entries are unchanged by Today's board")

    # Back to my boards: the journey opens and today's board stays closed.
    app.daily_button.pressed.emit()
    await process_frame
    expect(app.journey.is_empty(), "Back to my boards leaves Today's board")
    expect(int(app.state["level"]) == journey_level, "Back to my boards returns to the journey level")
    expect(not DailyBoard.was_open(Daily.today()), "leaving Today's board saves it as closed")
    await _close(app)

    app = await _open()
    expect(app.journey.is_empty(), "a closed Today's board does not reopen on start")
    expect(int(app.state["level"]) == journey_level, "the app opens the journey after leaving")

    # Today's board again: the same entries come back.
    app.daily_button.pressed.emit()
    await process_frame
    expect(app.state["entries"] == daily_entries, "Today's board resumes the same entries")

    # A saved board from another date is ignored.
    app.daily_button.pressed.emit()
    await process_frame
    DailyBoard.save("2000-01-01", true, {"version": Progress.VERSION, "level": daily_index,
        "unlocked": journey_unlocked, "entries": daily_entries})
    await _close(app)

    app = await _open()
    expect(app.journey.is_empty(), "another date's open board does not reopen on start")
    app.daily_button.pressed.emit()
    await process_frame
    expect(app.state["entries"] == Rules.blank(Factory.make(daily_index)),
        "another date's saved entries are ignored on Today's board")

    _clean()
    await _close(app)
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(0 if failures == 0 else 1)
