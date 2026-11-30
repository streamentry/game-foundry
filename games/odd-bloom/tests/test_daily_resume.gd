extends SceneTree
## Today's board survives closing the app (QA checklist G7) on the real scene:
## entries made on today's board come back after a new scene starts, the journey save
## never changes, Back to my boards reopens the journey, and a saved board for another
## date is ignored.

const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Factory = preload("res://scripts/pattern_factory.gd")
const Progress = preload("res://scripts/progress.gd")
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

    # First session: open today's board and make two real moves through the tap handler.
    var first: Node = await _start()
    Progress.save(first.state)
    var journey_json: String = JSON.stringify(Progress.load_saved())
    _button_named(first, "Today's board").pressed.emit()
    expect(first.in_daily, "today's board opens in the first session")
    var wrong_a: int = (int(first.board["answer"]) + 1) % int(first.board["count"])
    var wrong_b: int = (int(first.board["answer"]) + 2) % int(first.board["count"])
    first.cards[wrong_a].pressed.emit()
    first.cards[wrong_b].pressed.emit()
    var entries: Array = first.daily_state["tried"].duplicate()
    expect(entries.size() == 2, "two real moves are recorded on today's board (%d)" % entries.size())
    await _stop(first)

    # Second session: the app reopens today's board with the same entries.
    var second: Node = await _start()
    expect(second.in_daily, "a new session reopens today's board after it was open")
    expect(second.board["answer"] == Factory.make(today_index)["answer"], "reopened board is today's board")
    expect(second.daily_state["tried"] == entries, "reopened today's board keeps the same entries")
    expect(second.cards[wrong_a].disabled, "a tapped wrong flower stays tapped after reopening")
    expect(JSON.stringify(Progress.load_saved()) == journey_json, "the journey save is unchanged by today's board")

    # Back to my boards: the journey opens, and the daily entries are kept.
    _button_named(second, "Back to my boards").pressed.emit()
    expect(not second.in_daily, "Back to my boards leaves today's board")
    await _stop(second)

    var third: Node = await _start()
    expect(not third.in_daily, "a session that closed on the journey opens the journey")
    expect(third.board["answer"] == Factory.make(int(third.state["round"]))["answer"],
        "the journey board is on screen")
    _button_named(third, "Today's board").pressed.emit()
    expect(third.in_daily, "Today's board opens again after Back to my boards")
    expect(third.daily_state["tried"] == entries, "Today's board returns the same entries")
    await _stop(third)

    # A saved board for another date is ignored.
    DailyBoard.save("2000-01-01", true, Progress.fresh())
    var fourth: Node = await _start()
    expect(not fourth.in_daily, "a board saved for another date does not reopen")
    _button_named(fourth, "Today's board").pressed.emit()
    expect(fourth.daily_state["tried"].is_empty(), "another date's entries are not used for today")
    await _stop(fourth)

    await process_frame
    _finish()
