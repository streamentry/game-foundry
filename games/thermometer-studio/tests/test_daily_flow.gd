extends SceneTree
## Today's board on the real scene (QA checklist P2, P3): the button is at least 44 pt
## tall and plays the shared board for today; the journey position and unlocked boards
## do not move; a daily solve is recorded without touching the journey or badges; Back
## to my boards returns to the journey; a journey solve feeds the badge and next-goal
## line.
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


## Solves the board on screen through the game's move function (the tap path).
func _solve(app) -> void:
    var answer: Array = Factory.reference_solution(int(app.state["level"]))
    for i in range(answer.size()):
        if int(answer[i]) > 0:
            var tube: Array = app.level["tubes"][i]
            app._tap(int(tube[int(answer[i]) - 1]))


func _run() -> void:
    _clean()
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "Godot project main scene loads")
    if source == null:
        quit(1)
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame

    var daily_index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    expect(app.daily_button != null, "Today's board button exists")
    expect(app.daily_button.text == "Today's board", "button reads Today's board before play")
    expect(app.daily_button.custom_minimum_size.y >= 44.0, "Today's board button is at least 44 pt tall")
    expect(app.daily_button.accessibility_description == "Plays the same board as everyone today. Does not change your progress.",
        "Today's board has its accessibility description")
    expect(app.daily_label.text == Daily.status_text(Daily.today()), "daily status label shows Daily.status_text")
    expect(app.daily_label.get_theme_font_size("font_size") >= 16, "daily status label is at least 16 px")

    var journey_level: int = int(app.state["level"])
    var unlocked_before: int = int(app.state["unlocked"])
    app.daily_button.pressed.emit()
    await process_frame
    expect(int(app.state["level"]) == daily_index, "Today's board loads Daily.index_for(today, COUNT)")
    expect(app.level["name"] == Factory.make(daily_index)["name"], "Today's board shows that level's name")
    expect(app.daily_button.text == "Back to my boards", "button reads Back to my boards in the daily session")
    expect(app._level_key() == Daily.level_key(Daily.today()), "daily session hints use the daily key")
    expect(int(app.state["unlocked"]) == unlocked_before, "entering Today's board does not change unlocked boards")
    var saved: Dictionary = Progress.load_saved()
    expect(int(saved["level"]) == journey_level, "saved journey position is unchanged during Today's board")
    expect(int(saved["unlocked"]) == unlocked_before, "saved unlocked boards are unchanged during Today's board")

    _solve(app)
    expect(Rules.complete(app.level, app.state["entries"]), "Today's board solves through the move path")
    expect(Daily.is_solved(Daily.today()), "solving Today's board records it with Daily.record_solve")
    expect(app.daily_label.text.begins_with("Today's board is solved."), "label says Today's board is solved.")
    expect(Milestones.solved_count() == 0, "a daily solve does not count as a journey board")
    expect(int(app.state["unlocked"]) == unlocked_before, "a daily solve does not unlock journey boards")

    app.daily_button.pressed.emit()
    await process_frame
    expect(int(app.state["level"]) == journey_level, "Back to my boards returns to the journey level")
    expect(app.daily_button.text == "Today's board", "button reads Today's board again after returning")
    expect(int(app.state["unlocked"]) == unlocked_before, "returning keeps the unlocked boards")
    expect(app.state["entries"] == Rules.blank(app.level), "returning restores the journey board's own progress")

    _solve(app)
    expect(Milestones.solved_count() == 1, "solving journey board 1 records one solved board")
    expect(app.chapter_label.text.contains("9 more boards to the First Ten badge."),
        "badge line shows the next goal after one journey solve")
    expect(int(app.state["unlocked"]) == 2, "solving journey board 1 unlocks board 2")
    expect(app.feedback.text.begins_with("All thermometers"), "journey solve shows the solved message")

    _clean()
    app.queue_free()
    await process_frame
    print("daily flow: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
