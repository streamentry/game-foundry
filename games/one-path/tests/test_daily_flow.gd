extends SceneTree
## Today's board on the real scene (QA checklist P2, P3, P4): the button is at least
## 44 pt tall and plays the shared board for today; the journey's position and
## unlocked boards do not move; the daily board is solved through Hint (two presses,
## repeated) and recorded without touching the journey or badges; Back to my boards
## returns to the journey; a journey solve feeds the badge and next-goal line.
const Factory = preload("res://scripts/graph_factory.gd")
const Rules = preload("res://scripts/trail_rules.gd")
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
    Milestones.clear_all()
    HintLog.clear_all()
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


## Solves the current board with the game's own Hint button: the first press names
## the next step, the second press on the same board draws that one line.
func _solve_with_hints(scene: Node) -> int:
    var presses := 0
    while not Rules.complete(scene.graph, scene.state["path"]) and presses < 200:
        scene.hint_button.pressed.emit()
        presses += 1
    return presses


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

    var journey_level: int = int(scene.state["level"])
    var unlocked_before: int = int(scene.state["unlocked"])
    var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    expect(journey_level == 0, "a fresh save starts at journey board 1")
    expect(unlocked_before == 1, "a fresh save has one unlocked board")

    # Start today's board.
    daily_button.pressed.emit()
    expect(int(scene.state["level"]) == today_index, "Today's board loads Daily.index_for(today, COUNT)")
    expect(int(scene.state["unlocked"]) == unlocked_before, "starting today's board leaves unlocked boards unchanged")
    expect(int(scene.journey_state.get("level", -1)) == journey_level, "the journey level is remembered")
    expect(daily_button.text == "Back to my boards", "the same button reads Back to my boards")
    expect(scene.back_button.disabled and scene.next_button.disabled,
        "journey navigation is paused while today's board is open")
    expect(scene.daily_label.text == "A new board is ready today.", "status before the solve")
    expect(scene.name_label.text.begins_with("TODAY'S BOARD"), "the heading says Today's board")

    # Solve today's board with Hint: two presses per line, repeated until solved.
    var presses: int = _solve_with_hints(scene)
    expect(Rules.complete(scene.graph, scene.state["path"]), "Hint twice, repeatedly, solves today's board (%d presses)" % presses)
    expect(Daily.is_solved(Daily.today()), "solving today's board records it for today")
    expect(scene.daily_label.text == "Today's board is solved.",
        "the label says Today's board is solved. (got \"%s\")" % scene.daily_label.text)
    expect(scene.status_label.text.begins_with("Complete."), "the normal solve message plays")
    expect(scene.status_label.text.contains("Solved with"), "hint use is shown on the solve message")
    expect(int(scene.state["unlocked"]) == unlocked_before, "solving today's board does not unlock journey boards")
    expect(int(Progress.load_saved()["level"]) == journey_level, "the saved file still points at the journey")
    expect(int(Progress.load_saved()["unlocked"]) == unlocked_before, "the saved unlocked count is unchanged")
    expect(Milestones.solved_count() == 0, "a daily solve does not count toward badges")

    # Return to the journey.
    daily_button.pressed.emit()
    expect(int(scene.state["level"]) == journey_level, "Back to my boards returns to the journey level")
    expect(scene.journey_state.is_empty(), "returning clears the saved journey copy")
    expect(daily_button.text == "Today's board", "the button reads Today's board again")
    expect(int(scene.state["unlocked"]) == unlocked_before, "unlocked boards are still unchanged after returning")
    expect(scene.daily_label.text == "Today's board is solved.", "the daily label keeps the solve")
    expect(not scene.back_button.disabled or journey_level == 0, "Previous follows the journey position again")

    # Solve journey board 1: the first badge goal and the next-goal line.
    for node in Factory.reference_trail(journey_level):
        scene._select_node(int(node))
    expect(Rules.complete(scene.graph, scene.state["path"]), "journey board 1 is solved")
    expect(Milestones.solved_count() == 1, "solving journey board 1 counts once")
    expect(int(scene.state["unlocked"]) == unlocked_before + 1, "solving journey board 1 unlocks board 2")
    expect(scene.chapter_label.text.ends_with("9 more boards to the First Ten badge."),
        "the meta line shows the next goal (got \"%s\")" % scene.chapter_label.text)

    scene.queue_free()
    await process_frame
    _clean()
    print("One Path daily flow: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
