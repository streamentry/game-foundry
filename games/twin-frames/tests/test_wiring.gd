extends SceneTree
## The four modules are wired into the main screen: the two-press Suggest, the
## moment line and leader, the expose bloom under reduce motion and motion, the
## light log strip and records, and the Sound and Vibration switches.
const Rules = preload("res://scripts/rules.gd")
const Events = preload("res://scripts/events.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Records = preload("res://scripts/records.gd")
const Progress = preload("res://scripts/progress.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog: SceneTreeTimer = create_timer(60.0)
    watchdog.timeout.connect(func() -> void:
        push_error("Wiring test watchdog: the run did not finish")
        quit(1))
    call_deferred("_run")


func _clean_files() -> void:
    for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Records.FILE_PATH,
            Records.FILE_PATH + ".tmp", Feedback.SETTINGS_PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _settle() -> void:
    await process_frame
    await process_frame


func _rest() -> void:
    var wait: SceneTreeTimer = create_timer(0.6)
    await wait.timeout


func _zeros() -> Array:
    var out: Array = []
    for i in range(Rules.CELLS):
        out.append(0)
    return out


## A ringed pair at cell 5 (both frames hold tier 1) with a tier 2 tile beside it.
func _pair_state() -> Dictionary:
    var st: Dictionary = Rules.new_game(21)
    var a: Array = _zeros()
    var b: Array = _zeros()
    a[5] = 1
    b[5] = 1
    a[6] = 2
    st["a"] = a
    st["b"] = b
    st["over"] = false
    st["history"] = []
    st["changed"] = false
    return st


func _same_board(x: Dictionary, y: Dictionary) -> bool:
    return x["a"] == y["a"] and x["b"] == y["b"]


func _all_at_rest(board: Node) -> bool:
    for frame in range(2):
        for button in board.get("frame_cells")[frame]:
            var control: Control = button
            if not control.scale.is_equal_approx(Vector2.ONE) or control.self_modulate != Color.WHITE:
                return false
    return true


func _run() -> void:
    _clean_files()
    var packed: PackedScene = load("res://scenes/main.tscn")
    var scene: Control = packed.instantiate()
    root.add_child(scene)
    scene.set("persist", false)
    await _settle()
    scene.qa_reset(20261129)
    await _settle()
    var board: Node = scene.get("board")
    var status: Label = scene.get("status_label")

    # Suggest, two presses: the first names a move and leaves the board alone.
    var suggest: Button = scene.get("suggest_button")
    var before: Dictionary = (scene.get("state") as Dictionary).duplicate(true)
    suggest.pressed.emit()
    expect(_same_board(before, scene.get("state")), "the first Suggest press does not change the board")
    expect(status.text.contains("Press Suggest again"), "the first Suggest press asks for a second press")
    expect(not (scene.get("pending_hint") as Dictionary).is_empty(), "the suggestion waits as pending")

    # The second press plays the same suggestion.
    suggest.pressed.emit()
    expect(not _same_board(before, scene.get("state")), "the second Suggest press plays the suggested move")
    expect((scene.get("pending_hint") as Dictionary).is_empty(), "a played suggestion is cleared")

    # Moment line and leader.
    var titles: Array = scene.get("board").frame_titles
    for f in range(2):
        expect((titles[f] as Label).text == Events.frame_title(scene.get("state"), f), "frame %d title shows its total and strength" % f)

    # An expose's status line comes from Events.describe.
    scene.set("state", _pair_state())
    scene.call("_refresh")
    await _settle()
    var best_before: int = int(scene.get("best"))
    var expose_before: Dictionary = _pair_state()
    (board.get("frame_cells")[1][5] as Button).pressed.emit()
    var exposed: Dictionary = scene.get("state")
    var expected: String = Events.describe(expose_before, exposed, "expose", best_before)
    expect(expected != "", "an expose produces a moment line")
    expect(status.text.begins_with(expected), "after an expose the status line comes from Events.describe")

    # Ever-reached suffix: silent on a first session, present once the light log has history.
    scene.set("state", _pair_state())
    scene.set("records", Records.empty())
    scene.set("records_seen_before", false)
    scene.call("_refresh")
    (board.get("frame_cells")[1][5] as Button).pressed.emit()
    expect(not status.text.contains(" ever."), "a first session shows no 'ever' line")
    scene.set("state", _pair_state())
    scene.set("records", Records.empty())
    scene.set("records_seen_before", true)
    scene.call("_refresh")
    (board.get("frame_cells")[1][5] as Button).pressed.emit()
    expect(status.text.contains("First Glint ever."), "a returning player sees the first-ever tier line")
    scene.set("records_seen_before", false)

    # Sound and Vibration switches: 48 px tall, and they drive Feedback.
    var sound: CheckButton = scene.find_child("FeedbackSoundToggle", true, false)
    var vibration: CheckButton = scene.find_child("FeedbackVibrationToggle", true, false)
    expect(sound != null and vibration != null, "the Sound and Vibration switches exist")
    if sound != null and vibration != null:
        expect(sound.custom_minimum_size.y >= 48.0 and vibration.custom_minimum_size.y >= 48.0,
            "the Sound and Vibration switches are at least 48 px tall")
        sound.button_pressed = false
        expect(not Feedback.sound_on, "the Sound switch turns sound off")
        sound.button_pressed = true
        expect(Feedback.sound_on, "the Sound switch turns sound back on")
        vibration.button_pressed = false
        expect(not Feedback.haptics_on, "the Vibration switch turns haptics off")
        vibration.button_pressed = true
        expect(Feedback.haptics_on, "the Vibration switch turns haptics back on")

    # Light log strip exists and its labels follow the records.
    var strip: Control = scene.find_child("LightStrip", true, false)
    expect(strip != null and strip.custom_minimum_size.x >= 288.0, "the light log strip exists at eight squares")
    var counts: Label = scene.get("light_counts_label")
    expect(counts.text == Records.counts_line(scene.get("records")), "the light log counts follow the records")
    expect((scene.get("over_light_label") as Label).text == Records.summary_line(scene.get("records")),
        "the game-over card shows the light log summary")

    # Action row: four buttons, every one at least 48 px tall.
    var action_grid: GridContainer = scene.get("action_grid")
    expect(action_grid.get_child_count() == 4, "the action row has four buttons at 100%")
    for child in action_grid.get_children():
        expect((child as Control).custom_minimum_size.y >= 48.0, "action buttons are at least 48 px tall")

    # Reduce motion: an expose leaves every cell at rest at once.
    await _rest()
    scene.set("reduce_motion", true)
    scene.set("state", _pair_state())
    scene.call("_refresh")
    (board.get("frame_cells")[1][5] as Button).pressed.emit()
    expect(_all_at_rest(board), "with reduce motion on, every cell is at rest right after an expose")
    expect(scene.get("state")["a"][5] == 2, "reduce-motion expose still climbs the tier")
    await _rest()
    expect(_all_at_rest(board), "with reduce motion on, every cell stays at rest")

    # Motion on: the climbed cell blooms, then every cell returns to rest.
    scene.set("reduce_motion", false)
    scene.set("state", _pair_state())
    scene.call("_refresh")
    (board.get("frame_cells")[1][5] as Button).pressed.emit()
    var climbed: Button = board.get("frame_cells")[0][5]
    expect(climbed.scale.x > 1.0, "with motion on, the climbed cell blooms")
    expect(climbed.self_modulate != Color.WHITE, "with motion on, the climbed cell flashes")
    await _rest()
    expect(_all_at_rest(board), "with motion on, every cell returns to rest after the bloom")

    # QA reset never writes a file, even after moves and an expose.
    expect(not FileAccess.file_exists(Records.FILE_PATH), "QA runs never write the light log")
    expect(not FileAccess.file_exists(Progress.FILE_PATH), "QA runs never write the save file")

    scene.queue_free()
    _clean_files()
    print("Wiring: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
