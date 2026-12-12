extends SceneTree
## Today's board on the real scene (QA checklist P2, P3, P4): the button is at least
## 44 pt tall and plays the shared board for today; the journey's position and
## unlocked boards do not move; a daily solve is recorded without touching the
## journey or badges; Back to my boards returns to the journey; a journey solve
## feeds the badge and next-goal line.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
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
    var watchdog := create_timer(60.0)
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


## Solves the board through the game's tap function, one word at a time.
func _solve_through_taps(scene: Node, level_index: int) -> void:
    for path in Factory.reference_paths(level_index):
        scene._tap(int(path[0]))
        scene._tap(int(path[path.size() - 1]))


## Solves the board with the Hint button only: two presses per word (show, then reveal).
func _solve_through_hints(scene: Node) -> void:
    for i in range(scene.level["words"].size() * 2 + 2):
        if Rules.complete(scene.level, scene.state["entries"]):
            return
        scene.hint_button.pressed.emit()
        scene.hint_button.pressed.emit()


func _run() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var daily_button: Button = scene.daily_button
    expect(daily_button != null, "Today's board button exists")
    expect(daily_button.text == "Today's board", "the button starts as Today's board")
    expect(daily_button.custom_minimum_size.y >= 44.0, "Today's board is at least 44 pt tall")
    expect(daily_button.accessibility_description == "Plays the same board as everyone today. Does not change your progress.",
        "Today's board has its accessibility description")
    expect(scene.daily_label.get_theme_font_size("font_size") >= 16, "the daily status label is at least 16 px")
    expect(scene.chapter_label.get_theme_font_size("font_size") >= 16, "the badge label is at least 16 px")

    var journey_level: int = int(scene.state["level"])
    var unlocked_before: int = int(scene.state["unlocked"])
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    expect(journey_level == 0, "a fresh save starts at journey board 1")

    # Start today's board.
    daily_button.pressed.emit()
    expect(int(scene.state["level"]) == today_index, "Today's board loads Daily.index_for(today, COUNT)")
    expect(int(scene.state["unlocked"]) == unlocked_before, "starting today's board leaves unlocked boards unchanged")
    expect(int(scene.journey_state.get("level", -1)) == journey_level, "the journey level is remembered")
    expect(daily_button.text == "Back to my boards", "the same button reads Back to my boards")
    expect(scene.prev_button.disabled and scene.next_button.disabled,
        "journey navigation is paused while today's board is open")
    expect(scene.daily_label.text == "A new board is ready today.", "status before the solve")
    expect(HintLog.used(Daily.level_key(Daily.today())) == 0, "no hints counted yet on today's board")

    # Solve today's board with Hint only (two presses per word).
    _solve_through_hints(scene)
    expect(Rules.complete(scene.level, scene.state["entries"]), "today's board is genuinely solved by Hint presses")
    expect(Daily.is_solved(Daily.today()), "solving today's board records it for today")
    expect(scene.daily_label.text.begins_with("Today's board is solved."), "the label says Today's board is solved.")
    expect(scene.result.text.contains("Solved with"), "the solve message notes the hints used on today's board")
    expect(int(scene.state["unlocked"]) == unlocked_before, "solving today's board does not unlock journey boards")
    expect(int(Progress.load_saved()["level"]) == journey_level, "the saved file still points at the journey")
    expect(int(Progress.load_saved()["unlocked"]) == unlocked_before, "the saved unlocked count is unchanged")
    expect(Milestones.solved_count() == 0, "a daily solve does not count toward badges")
    expect(scene.chapter_label.text.contains("10 more boards to the First Ten badge."),
        "a daily solve leaves the badge line on the journey goal (got \"%s\")" % scene.chapter_label.text)

    # Return to the journey.
    daily_button.pressed.emit()
    expect(int(scene.state["level"]) == journey_level, "Back to my boards returns to the journey level")
    expect(scene.journey_state.is_empty(), "returning clears the saved journey copy")
    expect(daily_button.text == "Today's board", "the button reads Today's board again")
    expect(int(scene.state["unlocked"]) == unlocked_before, "unlocked boards are still unchanged after returning")
    expect(scene.daily_label.text.begins_with("Today's board is solved."), "the daily label keeps the solve")
    expect(not scene.prev_button.disabled or journey_level == 0, "Previous is back after returning")

    # Solve journey board 1: the first badge goal and the next-goal line.
    _solve_through_taps(scene, journey_level)
    expect(Milestones.solved_count() == 1, "solving journey board 1 counts once")
    expect(int(scene.state["unlocked"]) == unlocked_before + 1, "solving journey board 1 unlocks board 2")
    expect(scene.chapter_label.text.contains("9 more boards to the First Ten badge."),
        "the badge line shows the next goal (got \"%s\")" % scene.chapter_label.text)

    scene.queue_free()
    await process_frame
    _clean()
    print("Word Search Shores daily flow: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
