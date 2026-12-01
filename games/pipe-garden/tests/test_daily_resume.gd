extends SceneTree
## Today's board survives closing the app (QA checklist G7) on the real scene: tiles turned on
## today's board come back after a new scene starts, the journey save never changes,
## Back to my boards opens the journey, and a saved board for another date is ignored.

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
    Milestones.clear_all()
    HintLog.clear_all()
    DailyBoard.clear_all()
    for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp"]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _button_named(scene: Node, text_value: String) -> Button:
    for node in scene.find_children("*", "Button", true, false):
        var button := node as Button
        if button != null and button.text == text_value:
            return button
    return null


## Starts a fresh instance of the real main scene and lets it build.
func _start() -> Node:
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    return scene


func _stop(scene: Node) -> void:
    scene.queue_free()
    await process_frame


func _finish() -> void:
    _clean()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)


func _run() -> void:
    _clean()
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)

    # First session: open today's board and turn two tiles through the game's own tap path.
    var first: Node = await _start()
    Progress.save(first.state)
    var journey_json: String = JSON.stringify(Progress.load_saved())
    _button_named(first, "Today's board").pressed.emit()
    expect(first._in_daily(), "today's board opens in the first session")
    first._tap(0)
    first._tap(1)
    var entries: Array = first.state["entries"].duplicate()
    expect(first.history.size() == 2, "two real turns are recorded on today's board (%d)" % first.history.size())
    await _stop(first)

    # Second session: the app reopens today's board with the same tiles.
    var second: Node = await _start()
    expect(second._in_daily(), "a new session reopens today's board after it was open")
    expect(second.level["name"] == Factory.make(today_index)["name"], "reopened board is today's board")
    expect(second.state["entries"] == entries, "reopened today's board keeps the same tiles")
    expect(JSON.stringify(Progress.load_saved()) == journey_json, "the journey save is unchanged by today's board")

    # Back to my boards: the journey opens.
    _button_named(second, "Back to my boards").pressed.emit()
    expect(not second._in_daily(), "Back to my boards leaves today's board")
    await _stop(second)

    var third: Node = await _start()
    expect(not third._in_daily(), "a session that closed on the journey opens the journey")
    _button_named(third, "Today's board").pressed.emit()
    expect(third._in_daily(), "Today's board opens again after Back to my boards")
    expect(third.state["entries"] == entries, "Today's board returns the same tiles")
    await _stop(third)

    # A saved board for another date is ignored.
    DailyBoard.save("2000-01-01", true, Progress.fresh())
    var fourth: Node = await _start()
    expect(not fourth._in_daily(), "a board saved for another date does not reopen")
    _button_named(fourth, "Today's board").pressed.emit()
    expect(fourth.state["entries"] == Rules.blank(Factory.make(today_index)), "another date's tiles are not used for today")
    await _stop(fourth)

    await process_frame
    _finish()
