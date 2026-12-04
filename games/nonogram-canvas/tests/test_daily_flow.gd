extends SceneTree
## Today's board on the real scene (QA checklist P3, P2, P4): the daily button is
## tappable, plays the date's board without touching the journey, records the solve
## in the streak, and journey solves feed the badge line. Also checks that each
## square's spoken name says its state in words, not only by its glyph.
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
    var watchdog := create_timer(30.0)
    watchdog.timeout.connect(func() -> void:
        push_error("daily flow watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    if FileAccess.file_exists("user://settings.json"):  # tap mode starts as Cycle
        DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.json"))


func _solve(app: Node, index: int) -> void:
    var answer: Array = Factory.reference_solution(index)
    for i in range(answer.size()):
        for k in range(int(answer[i])):
            app._tap(i)


func _run() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    # Spoken square names say the state in words.
    var first_name := func() -> String: return str(scene.cells[0].accessibility_name)
    expect(first_name.call().ends_with("unknown"), "an unmarked square is named unknown")
    scene._tap(0)
    expect(first_name.call().ends_with("filled"), "a filled square is named filled")
    scene._tap(0)
    expect(first_name.call().ends_with("crossed empty"), "a crossed square is named crossed empty")
    scene._restart()

    var button: Button = scene.daily_button
    expect(button.text == "Today's board", "the daily button reads Today's board")
    expect(button.custom_minimum_size.y >= 44.0, "the daily button is at least 44 pt tall")
    expect(button.accessibility_description == "Plays the same board as everyone today. Does not change your progress.",
        "the daily button explains that progress is unchanged")
    expect(scene.daily_label.text == Daily.status_text(Daily.today()), "the daily label shows the status")

    var journey_level: int = int(scene.state["level"])
    var unlocked_before: int = int(scene.state["unlocked"])
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)

    # Enter today's board.
    button.pressed.emit()
    await process_frame
    expect(button.text == "Back to my boards", "inside today's board the button reads Back to my boards")
    expect(scene._board_index() == today_index, "today's board is the one Daily.index_for picks")
    expect(scene.level["name"] == Factory.make(today_index)["name"], "the screen shows today's board")
    expect(int(scene.state["level"]) == journey_level and int(scene.state["unlocked"]) == unlocked_before,
        "entering today's board leaves the journey level and unlocks unchanged")

    # Hints in the daily session count under the daily key only.
    scene.hint_button.pressed.emit()
    scene.hint_button.pressed.emit()
    expect(HintLog.used(Daily.level_key(Daily.today())) == 1, "a daily hint is counted under the daily key")
    expect(HintLog.used(str(journey_level)) == 0, "a daily hint is not counted on the journey level")
    scene._restart()

    # Solve today's board.
    _solve(scene, today_index)
    expect(Rules.complete(scene.level, scene._entries()), "today's board solves through the game's taps")
    expect(Daily.is_solved(Daily.today()), "solving records today as solved")
    expect(scene.daily_label.text.contains("Today's board is solved."), "the daily label says it is solved")
    expect(int(scene.state["unlocked"]) == unlocked_before, "a daily solve does not unlock journey boards")
    expect(Milestones.solved_count() == 0, "a daily solve does not count as a journey board")
    expect(scene.state["entries"] == Rules.blank(Factory.make(journey_level)),
        "the journey board's marks are untouched by today's board")

    # Back to the journey.
    button.pressed.emit()
    await process_frame
    expect(button.text == "Today's board", "the button returns to Today's board")
    expect(scene._board_index() == journey_level, "Back to my boards returns to the journey level")
    expect(scene.level["name"] == Factory.make(journey_level)["name"], "the journey board is on screen again")
    expect(scene.next_button.disabled == (unlocked_before <= journey_level + 1),
        "Next keeps its journey state after a daily visit")

    # Solve journey level 1: the badge line counts it.
    _solve(scene, journey_level)
    expect(Milestones.solved_count() == 1, "solving a journey board records one milestone")
    expect(scene.badge_label.text.contains("9 more boards to the First Ten badge."),
        "the badge line shows the next goal (got: %s)" % scene.badge_label.text)
    expect(not scene.next_button.disabled, "solving the journey board unlocks the next one")
    expect(scene.status_label.text.contains("Picture revealed!"), "the solve message is shown")

    scene.queue_free()
    await process_frame
    _clean()
    print("daily flow checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
