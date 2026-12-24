extends SceneTree
## Today's board on the real scene (QA checklist P2, P3, P4): the button is at least
## 44 pt tall and plays the shared board for today; the journey's position, saved
## file and unlocked boards do not move while it is open; a daily solve is recorded
## without touching the journey or badges; Back to my boards returns to the journey;
## hints in the daily session count under the daily key; a journey solve feeds the
## badge and next-goal line.
const Factory = preload("res://scripts/board_factory.gd")
const Rules = preload("res://scripts/ray_rules.gd")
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

    # Start today's board.
    daily_button.pressed.emit()
    expect(int(scene.state["level"]) == today_index, "Today's board loads Daily.index_for(today, COUNT)")
    expect(scene.current["name"] == Factory.make(today_index)["name"], "the daily board content loads")
    expect(int(scene.journey_state.get("unlocked", -1)) == unlocked_before, "starting today's board leaves unlocked boards unchanged")
    expect(int(scene.journey_state.get("level", -1)) == journey_level, "the journey level is remembered")
    expect(daily_button.text == "Back to my boards", "the same button reads Back to my boards")
    expect(scene.back_button.disabled and scene.next_button.disabled,
        "journey navigation is paused while today's board is open")
    expect(scene.daily_label.text.begins_with("A new board is ready today."), "status before the solve")

    # Aim changes in the daily session must not overwrite the saved journey.
    scene._set_angle(-50.0)
    var saved_while_daily: Dictionary = Progress.load_saved()
    expect(int(saved_while_daily["level"]) == journey_level, "the saved file still points at the journey while daily is open")
    expect(float(saved_while_daily["angle"]) == float(scene.journey_state["angle"]),
        "the saved journey aim is untouched by daily aim changes")
    expect(int(saved_while_daily["unlocked"]) == unlocked_before, "the saved unlocked count is unchanged while daily is open")

    # A hint in the daily session is counted under the daily key, not the journey key.
    var daily_key: String = Daily.level_key(Daily.today())
    var hint_button: Button = scene.hint_button
    if not Rules.simulate(scene.current, float(scene.state["angle"]))["won"]:
        hint_button.pressed.emit()
        hint_button.pressed.emit()
        expect(HintLog.used(daily_key) == 1, "a daily hint reveal is counted under the daily key")
        expect(HintLog.used("0") == 0 or today_index == 0, "a daily hint does not count on the journey board")

    # Solve today's board through the normal aim path and fire.
    scene._set_angle(Factory.authored_angle(today_index))
    scene.motion.reduced_motion = true  # the shot lands at once
    scene._fire()
    expect(bool(scene.result["won"]), "the daily reference aim clears today's board")
    expect(Daily.is_solved(Daily.today()), "solving today's board records it for today")
    expect(scene.daily_label.text.begins_with("Today's board is solved."), "the label says Today's board is solved.")
    expect(scene.status.text.begins_with("All "), "the normal solve message plays")
    expect(int(scene.journey_state.get("unlocked", -1)) == unlocked_before, "solving today's board does not unlock journey boards")
    expect(int(Progress.load_saved()["level"]) == journey_level, "the saved file still points at the journey")
    expect(int(Progress.load_saved()["unlocked"]) == unlocked_before, "the saved unlocked count is unchanged")
    expect(Milestones.solved_count() == 0, "a daily solve does not count toward badges")
    expect(scene.meta_label.text.contains("10 more boards to the First Ten badge."),
        "the badge line does not change on a daily solve (got \"%s\")" % scene.meta_label.text)

    # Return to the journey.
    daily_button.pressed.emit()
    expect(int(scene.state["level"]) == journey_level, "Back to my boards returns to the journey level")
    expect(scene.journey_state.is_empty(), "returning clears the saved journey copy")
    expect(float(scene.state["angle"]) == float(Progress.load_saved()["angle"]),
        "returning restores the journey aim")
    expect(daily_button.text == "Today's board", "the button reads Today's board again")
    expect(int(scene.state["unlocked"]) == unlocked_before, "unlocked boards are still unchanged after returning")
    expect(scene.daily_label.text.begins_with("Today's board is solved."), "the daily label keeps the solve")

    # Solve journey board 1: the first badge goal and the next-goal line.
    scene._set_angle(Factory.authored_angle(journey_level))
    scene.motion.reduced_motion = true  # the shot lands at once
    scene._fire()
    expect(Milestones.solved_count() == 1, "solving journey board 1 counts once")
    expect(int(scene.state["unlocked"]) == unlocked_before + 1, "solving journey board 1 unlocks board 2")
    expect(scene.meta_label.text.contains("9 more boards to the First Ten badge."),
        "the badge line shows the next goal (got \"%s\")" % scene.meta_label.text)

    scene.queue_free()
    await process_frame
    _clean()
    print("Quiet Shot daily flow: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
