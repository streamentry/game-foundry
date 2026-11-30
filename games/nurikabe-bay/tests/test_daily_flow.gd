extends SceneTree
## Today's board, badges and the journey on the real scene (QA checklist P2, P3, P4):
##   - the Today's board button is a 44 pt touch target with its description;
##   - playing today's board never changes the saved journey position or unlocks;
##   - hints on today's board use the daily key;
##   - solving today's board updates the streak, not the badges;
##   - solving a journey board earns the badge line and the next goal.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Daily = preload("res://scripts/daily.gd")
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
    call_deferred("_run")


func _cleanup() -> void:
    Daily.clear_all()
    DailyBoard.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _find_button(scene: Node, text: String) -> Button:
    for node in scene.find_children("*", "Button", true, false):
        if str(node.get("text")) == text and (node as Button).is_visible_in_tree():
            return node
    return null


## Taps every blank square until it shows the level's reference solution.
func _solve_current(app) -> void:
    var reference: Array = Factory.reference_solution(int(app.state["level"]))
    var blank: Array = Rules.blank(app.level)
    for id in range(reference.size()):
        if int(blank[id]) != 0:
            continue
        var taps := 0
        while int(app.state["entries"][id]) != int(reference[id]) and taps < 3:
            app._tap(id)
            taps += 1


func _run() -> void:
    _cleanup()
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "Godot project main scene loads")
    if source == null:
        _cleanup()
        quit(1)
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame

    # Today's board button: exists, touch-sized, described.
    var button: Button = _find_button(app, "Today's board")
    expect(button != null, "Today's board button exists")
    if button == null:
        app.queue_free()
        _cleanup()
        quit(1)
        return
    expect(button.custom_minimum_size.y >= 44.0, "Today's board is at least 44 pt tall")
    expect(button.accessibility_description == "Plays the same board as everyone today. Does not change your progress.",
        "Today's board has its accessibility description")
    expect(app.daily_label.text == "A new board is ready today.", "daily label shows the status before a solve")

    # Journey before: bay 1, one board unlocked.
    var journey_level: int = int(app.state["level"])
    var journey_unlocked: int = int(app.state["unlocked"])
    expect(journey_level == 0 and journey_unlocked == 1, "journey starts at bay 1 with one board open")

    # Pressing it loads today's board and leaves the journey save alone.
    button.pressed.emit()
    await process_frame
    var index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    expect(int(app.state["level"]) == index, "today's board is level index %d" % index)
    expect(app.level["name"] == Factory.make(index)["name"], "today's board shows the right name")
    expect(app.daily_active, "daily session is active")
    expect(app.heading.text.begins_with("TODAY'S BOARD"), "heading names today's board")
    expect(int(app.journey_state["level"]) == journey_level, "journey level is remembered during today's board")
    expect(_find_button(app, "Back to my boards") != null, "button reads Back to my boards")
    expect(app.next_button.disabled and app.prev_button.disabled, "bay navigation is off on today's board")
    expect(Progress.load_saved()["level"] == journey_level, "saved journey level is unchanged")
    expect(Progress.load_saved()["unlocked"] == journey_unlocked, "unlocked boards are unchanged")

    # Hints on today's board use the daily key.
    app._hint()
    app._hint()
    expect(HintLog.used(Daily.level_key(Daily.today())) == 1, "a hint on today's board uses the daily key")
    expect(HintLog.used(str(journey_level)) == 0, "the journey key is not charged for today's hint")

    # Solving today's board: streak, label, no badge.
    _solve_current(app)
    expect(Rules.complete(app.level, app.state["entries"]), "today's board is solved through the game's taps")
    expect(Daily.is_solved(Daily.today()), "Daily.is_solved is true after the solve")
    expect(app.daily_label.text.begins_with("Today's board is solved."), "label says today's board is solved")
    expect(app.feedback.text.ends_with("Solved with 1 hint."), "solve message reports today's hint")
    expect(Milestones.solved_count() == 0, "a daily solve does not earn a journey badge")
    expect(Progress.load_saved()["unlocked"] == journey_unlocked, "a daily solve does not unlock a bay")

    # Back to the journey level.
    _find_button(app, "Back to my boards").pressed.emit()
    await process_frame
    expect(not app.daily_active, "daily session ends")
    expect(int(app.state["level"]) == journey_level, "Back to my boards returns to the journey level")
    expect(_find_button(app, "Today's board") != null, "button reads Today's board again")
    expect(app.heading.text.begins_with("BAY 1 OF"), "heading shows the journey bay again")

    # Solving journey level 1 calls Milestones and shows the badge goal.
    _solve_current(app)
    expect(Rules.complete(app.level, app.state["entries"]), "journey level 1 is solved")
    expect(Milestones.solved_count() == 1, "solved_count becomes 1")
    expect(app.badge_label.text == "9 more boards to the First Ten badge.", "next goal reads 9 more boards")
    expect(app.chapter_label.visible and app.chapter_label.text.ends_with("9 more boards to the First Ten badge."), "the badge goal shows at the end of the meta line after a solve")
    expect(Progress.load_saved()["unlocked"] == 2, "solving a journey board unlocks the next one")
    expect(not app.next_button.disabled, "Next is enabled after a journey solve")

    app.queue_free()
    await process_frame
    _cleanup()
    print("Daily flow: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
