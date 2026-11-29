extends SceneTree
## Slowstep scene checks: the main scene builds its controls and key presses change state.

const Rules = preload("res://scripts/slowstep_rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene loads")
    if packed == null:
        quit(1)
        return
    var app = packed.instantiate()
    root.add_child(app)
    await process_frame
    await process_frame

    expect(app.step_button != null and app.step_button.custom_minimum_size.y >= 96.0, "step button is large")
    expect(app.pace_button != null and app.pace_button.custom_minimum_size.y >= 48.0, "pace button meets 48 px")
    expect(app.switch_button != null and app.restart_button != null, "switch and restart buttons exist")
    expect(app.board != null and app.board.custom_minimum_size.y >= 300.0, "board has a large drawing area")
    expect(app.message_label != null and app.progress_bar != null, "message and progress exist")
    expect(Rules.strokes(app.state).is_empty(), "a new walk starts with no strokes")
    expect(app.pace_button.text == "Pace: Normal", "pace starts on Normal")

    app._clock_base += 10.0
    app.step_button.pressed.emit()
    expect(Rules.strokes(app.state).size() == 1, "pressing Step paints one stroke")
    expect(FileAccess.file_exists(Progress.FILE_PATH), "pressing Step saves the walk")

    app._clock_base += 10.0
    app.switch_button.pressed.emit()
    expect(Rules.smudge_count(app.state) == 1, "App switched button smudges the painting")

    app._clock_base += 10.0
    app.pace_button.pressed.emit()
    expect(app.state["pace"] == "slow" and app.pace_button.text == "Pace: Slow", "Pace button switches to Slow")
    expect(Rules.strokes(app.state).is_empty(), "changing pace starts a new walk")

    app._clock_base += 10.0
    app.restart_button.pressed.emit()
    expect(Rules.strokes(app.state).is_empty() and Rules.smudge_count(app.state) == 0, "Restart clears the walk")

    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Slowstep scene: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
