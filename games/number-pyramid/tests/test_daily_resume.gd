extends SceneTree
## Today's board survives closing the app (QA checklist G7), on the real scene: a
## half-finished daily board reopens with the same entries after the scene is freed,
## the journey save is unchanged, Back to my boards is remembered, a daily save for
## another date is ignored, and a save for another board index starts fresh.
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
    for i in range(4):
        await process_frame
    return scene


func _close(scene: Node) -> void:
    scene.queue_free()
    await process_frame


## Enters up to two correct digits on empty, unprinted bottom stones, through the game's own move path.
func _two_moves(scene: Node, level_index: int) -> int:
    var answer: Array = Factory.reference_solution(level_index)
    var moves: int = 0
    var clues: Dictionary = Rules.clues(scene.level)
    for i in range(answer.size()):
        if moves >= 2:
            break
        if int(scene.state["entries"][i]) == 0 and not clues.has(i):
            scene._select(i)
            scene._enter(int(answer[i]))
            moves += 1
    return moves


func _run() -> void:
    _clean()
    var scene: Node = await _open_scene()
    var journey_level: int = int(scene.state["level"])
    var journey_before: Dictionary = Progress.load_saved()
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)

    # Open today's board and make real moves.
    scene.daily_button.pressed.emit()
    expect(int(scene.state["level"]) == today_index, "Today's board loads today's index")
    var moves: int = _two_moves(scene, today_index)
    expect(moves >= 1, "at least one real move was made on today's board")
    var entries_mid: Array = scene.state["entries"].duplicate()
    expect(entries_mid != Rules.blank(scene.level), "the moves changed today's board")
    expect(DailyBoard.was_open(Daily.today()), "today's board is saved as open")
    expect(Progress.load_saved() == journey_before, "the journey save is unchanged by today's moves")
    await _close(scene)

    # Restart: the app comes back to today's board with the same entries.
    scene = await _open_scene()
    expect(scene.daily_button.text == "Back to my boards", "a restart reopens today's board")
    expect(scene.heading.text.begins_with("TODAY'S BOARD"), "the heading names today's board after restart")
    expect(int(scene.state["level"]) == today_index, "the same board index after restart")
    expect(scene.state["entries"] == entries_mid, "the same entries come back after restart")
    expect(int(scene.journey_state.get("level", -1)) == journey_level, "the journey level is remembered after restart")
    expect(Progress.load_saved() == journey_before, "the journey save is still unchanged after restart")

    # Back to my boards is remembered across a restart.
    scene.daily_button.pressed.emit()
    expect(int(scene.state["level"]) == journey_level, "Back to my boards returns to the journey")
    expect(not DailyBoard.was_open(Daily.today()), "leaving today's board saves it as closed")
    await _close(scene)

    scene = await _open_scene()
    expect(scene.daily_button.text == "Today's board", "after Back, a restart opens the journey")
    expect(int(scene.state["level"]) == journey_level, "a restart after Back opens the journey board")
    scene.daily_button.pressed.emit()
    expect(scene.state["entries"] == entries_mid, "Today's board brings back the same entries")
    await _close(scene)

    # A saved daily board for another date is ignored.
    DailyBoard.clear_all()
    var other: Dictionary = Progress.fresh()
    Progress.set_level(other, 5)
    expect(DailyBoard.save("2000-01-01", true, other), "saves a daily board for another date")
    scene = await _open_scene()
    expect(scene.daily_button.text == "Today's board", "another date's open board is ignored")
    expect(DailyBoard.state_for(Daily.today()).is_empty(), "no board is kept for today from another date")
    await _close(scene)

    # A saved daily board for today but another board index starts fresh.
    DailyBoard.clear_all()
    var wrong: Dictionary = Progress.fresh()
    Progress.set_level(wrong, (today_index + 1) % Factory.COUNT)
    expect(DailyBoard.save(Daily.today(), true, wrong), "saves a daily board with another index")
    scene = await _open_scene()
    expect(scene.daily_button.text == "Back to my boards", "today's open board is reopened")
    expect(int(scene.state["level"]) == today_index, "the board index comes from today, not the saved file")
    expect(scene.state["entries"] == Rules.blank(scene.level), "a board with another index starts fresh")
    await _close(scene)

    _clean()
    print("daily resume checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
