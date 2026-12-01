extends SceneTree
## Today's board, the journey badges and the goal line on the real scene (QA checklist P2,
## P3, P4). Today's board is a side trip: it never changes the journey position or unlocks.

const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Factory = preload("res://scripts/pattern_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(90.0)
    watchdog.timeout.connect(func() -> void:
        push_error("daily flow watchdog")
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


func _finish(scene: Node) -> void:
    _clean()
    scene.queue_free()
    await process_frame
    _clean()
    print("Odd Bloom daily flow: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)


func _run() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    var today_button: Button = _button_named(scene, "Today's board")
    expect(today_button != null, "a Today's board button exists")
    if today_button == null:
        await _finish(scene)
        return
    expect(today_button.custom_minimum_size.y >= 44.0, "Today's board button is at least 44 pt tall")
    expect(today_button.accessibility_description == "Plays the same board as everyone today. Does not change your progress.",
        "Today's board has its accessibility description")
    expect(scene.daily_status.text == Daily.status_text(Daily.today()), "daily label shows Daily.status_text")
    expect(scene.daily_status.text == "A new board is ready today.", "daily label before any solve (%s)" % scene.daily_status.text)
    expect(scene.journey_label.text == "10 more boards to the First Ten badge.", "goal line shows the first goal (%s)" % scene.journey_label.text)

    # Save the journey first so the saved file can be compared with it later.
    var journey_round: int = int(scene.state["round"])
    expect(journey_round == 0, "the journey starts on its first board")
    Progress.save(scene.state)
    var journey_json: String = JSON.stringify(scene.state)

    # Enter today's board: the daily index is loaded, the journey is untouched.
    today_button.pressed.emit()
    expect(scene.in_daily, "pressing Today's board opens today's board")
    expect(scene.board["name"] == Factory.make(today_index)["name"] and scene.board["answer"] == Factory.make(today_index)["answer"],
        "Today's board loads the board for Daily.index_for(today, COUNT)")
    expect(_button_named(scene, "Back to my boards") == today_button, "the same button reads Back to my boards")
    expect(scene.next_button.disabled and scene.prev_button.disabled, "journey navigation is off during today's board")
    expect(JSON.stringify(scene.state) == journey_json, "entering today's board leaves the journey state unchanged")
    var saved: Dictionary = Progress.load_saved()
    expect(int(saved["round"]) == journey_round and int(saved["unlocked"]) == 1,
        "the saved journey position is unchanged by today's board")

    # Solve today's board with two Hint presses (nudge, then reveal through the tap handler).
    scene.hint_button.pressed.emit()
    expect(not Daily.is_solved(Daily.today()), "the first Hint press is only a nudge")
    scene.hint_button.pressed.emit()
    expect(Daily.is_solved(Daily.today()), "solving today's board records it for the day")
    expect(HintLog.used(Daily.level_key(Daily.today())) == 1, "the daily hint is counted under the daily key")
    expect(HintLog.used(str(journey_round)) == 0, "the journey board's hint count is untouched")
    expect(scene.daily_status.text == "Today's board is solved.", "daily label says solved (%s)" % scene.daily_status.text)
    expect(scene.status.text.contains("Solved with 1 hint."), "solve message notes the daily hint")
    expect(Milestones.solved_count() == 0, "today's board is not counted as a journey board")
    expect(JSON.stringify(scene.state) == journey_json, "solving today's board leaves the journey state unchanged")

    # Back to my boards: the journey level returns with the same unlocks.
    today_button.pressed.emit()
    expect(not scene.in_daily, "Back to my boards leaves today's board")
    expect(_button_named(scene, "Today's board") == today_button, "the button reads Today's board again")
    expect(int(scene.state["round"]) == journey_round, "Back to my boards returns to the journey level")
    expect(scene.board["answer"] == Factory.make(journey_round)["answer"], "the journey board is on screen again")
    expect(JSON.stringify(scene.state) == journey_json, "unlocks and journey position unchanged after today's board")
    expect(scene.daily_status.text == "Today's board is solved.", "daily label still says solved after returning")

    # Journey board one: a solve counts once and the goal line moves on.
    var journey_answer: int = int(scene.board["answer"])
    scene.cards[journey_answer].pressed.emit()
    expect(Milestones.solved_count() == 1, "solving journey board one counts one board (%d)" % Milestones.solved_count())
    expect(scene.journey_label.text == "9 more boards to the First Ten badge.",
        "goal line reads 9 more after one solve (%s)" % scene.journey_label.text)
    expect(scene.status.text.begins_with("You found it"), "journey solve shows the solve message")
    expect(int(scene.state["unlocked"]) == 2, "journey board one unlocks board two")
    expect(Daily.is_solved(Daily.today()), "the daily record survives a journey solve")

    await _finish(scene)
