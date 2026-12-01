extends SceneTree
## Practice: endless seeded rounds from the same rules (pure checks), then the real scene:
## the Practice button is a 44 pt target, practice never changes the journey, and its hints
## use the "practice-<seed>" key.

const Factory = preload("res://scripts/pattern_factory.gd")
const Practice = preload("res://scripts/practice.gd")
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
    var watchdog := create_timer(90.0)
    watchdog.timeout.connect(func() -> void:
        push_error("practice watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    Daily.clear_all()
    Milestones.clear_all()
    HintLog.clear_all()
    for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp"]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _button_named(scene: Node, text_value: String) -> Button:
    for node in scene.find_children("*", "Button", true, false):
        var button := node as Button
        if button != null and button.text == text_value:
            return button
    return null


func _pure() -> void:
    # 500 seeds: every round is valid, has exactly one structurally different flower and a legal size.
    var sizes: Dictionary = {}
    var features: Dictionary = {}
    for seed_value in range(500):
        var board: Dictionary = Practice._generate(seed_value, seed_value)
        expect(Factory.valid(board), "seed %d gives exactly one different flower" % seed_value)
        expect(Practice.SIZES.has(int(board["count"])), "seed %d has a legal size" % seed_value)
        expect(int(board["columns"]) == Factory.columns_for(int(board["count"])), "seed %d columns match size" % seed_value)
        sizes[board["count"]] = true
        features[board["feature"]] = true
    expect(features.size() == Factory.FIELDS.size(), "practice uses all five features (%d)" % features.size())
    expect(sizes.size() == Practice.SIZES.size(), "practice uses all six sizes (%d)" % sizes.size())

    # Endless rounds: the same index always gives the same board, and no round repeats the one before.
    var previous_key: String = ""
    for index in range(500):
        var board: Dictionary = Practice.round_for(index)
        expect(Factory.valid(board), "practice round %d is valid" % (index + 1))
        expect(str(board["key"]) != previous_key, "practice round %d is not the round before it" % (index + 1))
        previous_key = str(board["key"])
        expect(int(board["seed"]) == int(Practice.round_for(index)["seed"]), "practice round %d is stable" % (index + 1))
    expect(Practice.hint_key(Practice.round_for(3)).begins_with("practice-"), "practice hints use their own key")
    expect(Practice.hint_key(Practice.round_for(3)) != Practice.hint_key(Practice.round_for(4)),
        "each practice round has its own hint key")

    # Practice choices never change the journey.
    var journey: Dictionary = Progress.fresh()
    var journey_json: String = JSON.stringify(journey)
    var practice: Dictionary = {"round": 0, "tried": [], "solved": false}
    var board: Dictionary = Practice.round_for(0)
    var answer: int = int(board["answer"])
    Progress.pick(practice, board, (answer + 1) % int(board["count"]))
    Progress.pick(practice, board, answer)
    expect(practice["solved"], "practice round solves on the odd flower")
    expect(JSON.stringify(journey) == journey_json, "a practice solve leaves journey progress untouched")


func _scene() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var practice_button: Button = _button_named(scene, "Practice")
    expect(practice_button != null, "a Practice button exists")
    if practice_button == null:
        return
    expect(practice_button.custom_minimum_size.y >= 44.0, "Practice button is at least 44 pt tall")
    var journey_json: String = JSON.stringify(scene.state)
    var journey_round: int = int(scene.state["round"])

    practice_button.pressed.emit()
    expect(scene.in_practice and not scene.in_daily, "Practice opens a practice round")
    expect(scene.heading.text.begins_with("PRACTICE"), "practice heading names the mode (%s)" % scene.heading.text)
    expect(scene.board["answer"] == Practice.round_for(0)["answer"], "the first practice round is on screen")
    expect(scene.prev_button.disabled, "previous is off in practice")
    expect(scene.next_button.disabled, "next waits for a solve in practice")
    expect(_button_named(scene, "Back to my boards") == practice_button, "the Practice button reads Back to my boards")
    expect(JSON.stringify(scene.state) == journey_json, "entering practice leaves the journey state unchanged")

    # Hints in practice use the practice key.
    scene.hint_button.pressed.emit()
    expect(not scene.practice_state["solved"], "the first Hint press in practice is only a nudge")
    scene.hint_button.pressed.emit()
    expect(scene.practice_state["solved"], "the second Hint press reveals the odd flower in practice")
    var key: String = Practice.hint_key(scene.board)
    expect(HintLog.used(key) == 1, "the practice reveal is counted under %s" % key)
    expect(HintLog.used(str(journey_round)) == 0, "the journey hint count is untouched")
    expect(scene.status.text.contains("Solved with 1 hint."), "practice solve note names the hint")
    expect(Milestones.solved_count() == 0, "practice solves are not journey milestones")
    expect(JSON.stringify(scene.state) == journey_json, "solving practice leaves the journey state unchanged")

    # Next moves to a different practice round, and the journey is still where it was.
    var first_key: String = str(scene.board["key"]) if scene.board.has("key") else ""
    scene._next()
    expect(int(scene.practice_state["round"]) == 1, "Next moves to practice round 2")
    expect(not scene.practice_state["solved"] and scene.practice_state["tried"].is_empty(),
        "the new practice round starts clean")
    expect(str(scene.board["key"]) != first_key, "the new practice round is a different board")

    # Back to my boards returns to the journey with the same position and unlocks.
    practice_button.pressed.emit()
    expect(not scene.in_practice, "Back to my boards leaves practice")
    expect(_button_named(scene, "Practice") == practice_button, "the button reads Practice again")
    expect(int(scene.state["round"]) == journey_round, "the journey position is unchanged")
    expect(scene.board["answer"] == Factory.make(journey_round)["answer"], "the journey board is on screen again")
    expect(JSON.stringify(scene.state) == journey_json, "unlocks and journey state unchanged after practice")
    expect(scene.heading.text.begins_with("PATTERN "), "the journey heading is back (%s)" % scene.heading.text)

    scene.queue_free()
    await process_frame
    _clean()


func _run() -> void:
    _pure()
    await _scene()
    print("Odd Bloom practice: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
