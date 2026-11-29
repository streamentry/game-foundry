extends SceneTree
## Today's board survives closing the app (QA checklist G7) on the real scene: a half-finished
## daily board reopens with the same entries, the journey save is untouched, Back to my boards
## is remembered, and a saved board for another date is ignored.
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


func _settle(frames: int = 3) -> void:
    for i in range(frames):
        await process_frame


func _find_button(node: Node, text: String) -> Button:
    for item in node.find_children("*", "Button", true, false):
        var button := item as Button
        if button.is_visible_in_tree() and button.text == text:
            return button
    return null


func _start() -> Node:
    var app: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    await _settle(4)
    return app


func _stop(app: Node) -> void:
    app.queue_free()
    await _settle(3)


func _journey_text() -> String:
    if not FileAccess.file_exists(Progress.FILE_PATH):
        return ""
    return FileAccess.get_file_as_string(Progress.FILE_PATH)


func _cleanup() -> void:
    DailyBoard.clear_all()
    Daily.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


## Two empty squares of today's board filled with the reference answer, through the game's own path.
func _two_moves(app: Node, index: int) -> void:
    var answer: Array = Factory.reference_solution(index)
    var moves: int = 0
    for p in range(answer.size()):
        if moves >= 2:
            break
        if int(Rules.blank(app.level)[p]) == 0:
            app._select(p)
            app._enter(int(answer[p]))
            moves += 1


func _run() -> void:
    _cleanup()
    var today: String = Daily.today()
    var index: int = Daily.index_for(today, Factory.COUNT)

    # Session one: open today's board and make two real moves.
    var scene: Node = await _start()
    Progress.save(scene.state)
    var journey_before: String = _journey_text()
    var journey_level: int = int(scene.state["level"])
    _find_button(scene, "Today's board").pressed.emit()
    await _settle(2)
    expect(scene.daily_session, "today's board opens in session one")
    _two_moves(scene, index)
    var entries_before: Array = scene._entries().duplicate()
    expect(entries_before != Rules.blank(scene.level), "the moves changed today's entries")
    await _stop(scene)

    # Session two: the app reopens on today's board with the same entries.
    scene = await _start()
    expect(scene.daily_session, "closing mid-daily reopens today's board")
    expect(scene._board_index() == index, "reopened board is today's index")
    expect(scene._entries() == entries_before, "reopened board has the same entries")
    expect(_journey_text() == journey_before, "journey save is unchanged after the daily moves")
    expect(int(scene.state["level"]) == journey_level, "journey level unchanged by the daily board")

    # Back to my boards is remembered: the next launch opens the journey.
    _find_button(scene, "Back to my boards").pressed.emit()
    await _settle(2)
    expect(not scene.daily_session, "Back to my boards leaves today's board")
    await _stop(scene)

    scene = await _start()
    expect(not scene.daily_session, "after Back to my boards the app opens the journey")
    expect(int(scene.state["level"]) == journey_level, "journey level is the same after relaunch")
    _find_button(scene, "Today's board").pressed.emit()
    await _settle(2)
    expect(scene.daily_session, "Today's board opens again after relaunch")
    expect(scene._entries() == entries_before, "Today's board brings the same entries back")
    await _stop(scene)

    # A saved daily board for another date is ignored.
    var other: Array = Rules.blank(Factory.make(index))
    for p in range(other.size()):
        if int(other[p]) == 0:
            other[p] = 1
            break
    DailyBoard.save("2000-01-01", true, {"version": Progress.VERSION, "level": index,
        "unlocked": 1, "entries": other})
    scene = await _start()
    expect(not scene.daily_session, "a daily board saved for another date does not reopen")
    _find_button(scene, "Today's board").pressed.emit()
    await _settle(2)
    expect(scene._entries() == Rules.blank(Factory.make(index)),
        "a daily board for another date is not restored")
    await _stop(scene)

    _cleanup()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
