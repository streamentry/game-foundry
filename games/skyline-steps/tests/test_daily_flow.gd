extends SceneTree
const DailyBoard = preload("res://scripts/daily_board.gd")
## Today's board on the real scene (QA checklist P3, P2, P4): the button, the daily board,
## the streak label, the hints key, that the journey is untouched, and the journey badges.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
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

func _settle(frames: int = 3) -> void:
    for i in range(frames):
        await process_frame

func _find_button(scene: Node, text: String) -> Button:
    for node in scene.find_children("*", "Button", true, false):
        var item := node as Button
        if item.is_visible_in_tree() and item.text == text:
            return item
    return null

## Fills every empty square with the reference answer through the game's tap and keypad path.
func _solve_open_board(app) -> void:
    var answer: Array = Factory.reference_solution(app._board_index())
    for p in range(answer.size()):
        if int(Rules.blank(app.level)[p]) == 0:
            app._select(p)
            app._enter(int(answer[p]))

func _cleanup() -> void:
    DailyBoard.clear_all()
    Daily.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))

func _run() -> void:
    _cleanup()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    await _settle(4)

    var today_button: Button = _find_button(scene, "Today's board")
    expect(today_button != null, "Today's board button exists")
    if today_button == null:
        _cleanup()
        quit(1)
        return
    expect(today_button.custom_minimum_size.y >= 44.0, "Today's board is at least 44 pt tall")
    expect(today_button.accessibility_description == "Plays the same board as everyone today. Does not change your progress.",
        "Today's board has its accessibility description")
    expect(scene.daily_label.text == Daily.status_text(Daily.today()), "daily label shows Daily.status_text before playing")

    var journey_level: int = int(scene.state["level"])
    var unlocked_before: int = int(scene.state["unlocked"])
    var index: int = Daily.index_for(Daily.today(), Factory.COUNT)
    today_button.pressed.emit()
    await _settle(2)
    expect(scene.daily_session, "pressing Today's board opens the daily session")
    expect(scene._board_index() == index, "daily board index is Daily.index_for(today, COUNT)")
    expect(scene.level["name"] == Factory.make(index)["name"], "the daily board is the one on screen")
    expect(int(scene.state["level"]) == journey_level, "journey level unchanged while on today's board")
    expect(int(scene.state["unlocked"]) == unlocked_before, "unlocked boards unchanged while on today's board")
    expect(scene.next_button.disabled and scene.prev_button.disabled, "level navigation is off during today's board")

    var back_button: Button = _find_button(scene, "Back to my boards")
    expect(back_button != null, "the same button reads Back to my boards in the daily session")

    # Hints in the daily session are counted under the daily key only.
    var hint_button: Button = _find_button(scene, "Hint")
    hint_button.pressed.emit()
    hint_button.pressed.emit()
    expect(HintLog.used(Daily.level_key(Daily.today())) == 1, "a daily hint is counted under Daily.level_key(today)")
    expect(HintLog.used(str(journey_level)) == 0, "the journey hint count is untouched by a daily hint")

    _solve_open_board(scene)
    await _settle(2)
    expect(Daily.is_solved(Daily.today()), "solving today's board records it with Daily.record_solve")
    expect(scene.daily_label.text.contains("Today's board is solved."), "daily label says Today's board is solved.")
    expect(scene.feedback.text.contains("Complete!"), "the daily solve shows the normal solve message")
    expect(Milestones.solved_count() == 0, "a daily solve does not count as a journey board")
    expect(int(scene.state["unlocked"]) == unlocked_before, "a daily solve unlocks nothing")

    back_button.pressed.emit()
    await _settle(2)
    expect(not scene.daily_session, "Back to my boards leaves today's board")
    expect(int(scene.state["level"]) == journey_level, "Back to my boards returns to the journey level")
    expect(scene.level["name"] == Factory.make(journey_level)["name"], "the journey board is on screen again")
    expect(_find_button(scene, "Today's board") != null, "the button reads Today's board again")
    expect(scene.daily_label.text.contains("Today's board is solved."), "the daily label still reports today's solve after returning")

    _solve_open_board(scene)
    await _settle(2)
    expect(Milestones.solved_count() == 1, "solving journey level 1 counts one board (solved_count 1)")
    expect(scene.journey_label.text.contains("9 more boards to the First Ten badge."),
        "badge label shows the next goal: %s" % scene.journey_label.text)
    expect(int(scene.state["unlocked"]) == 2, "solving journey level 1 unlocks level 2")
    expect(scene.feedback.text.contains("Complete!"), "the journey solve message is shown")

    _cleanup()
    scene.queue_free()
    await _settle(2)
    print("daily flow checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
