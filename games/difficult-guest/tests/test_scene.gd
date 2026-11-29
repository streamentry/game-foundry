extends SceneTree
## Instantiates the main scene, presses real controls and checks that state changes.

const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/guest_rules.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _cleanup() -> void:
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    _cleanup()
    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene loads")
    if packed == null:
        _cleanup()
        quit(1)
        return
    var app = packed.instantiate()
    root.add_child(app)
    await process_frame
    await process_frame

    expect(app.option_buttons.size() == 4, "four reply buttons exist")
    expect(app.tea_button != null and app.pace_button != null and app.restart_button != null and app.next_button != null,
        "tea, pace, restart and next controls exist")
    expect(app.board != null, "stall board exists")
    expect(app.option_buttons[0].custom_minimum_size.y >= 48.0, "reply buttons are at least 48 px tall")
    expect(app.tea_button.custom_minimum_size.y >= 48.0 and app.restart_button.custom_minimum_size.y >= 48.0,
        "action buttons are at least 48 px tall")
    expect(Rules.current_guest(app.state) == "tomas", "the friend opens the night")
    expect(int(app.state["beats"]) == 0, "first visit starts with no beats")

    app.option_buttons[0].emit_signal("pressed")
    await process_frame
    expect(int(app.state["beats"]) == 1, "pressing a reply advances the visit")

    app.tea_button.emit_signal("pressed")
    expect(int(app.state["calm"]) == 1, "pressing tea stores a calm beat")

    app.pace_button.emit_signal("pressed")
    expect(String(app.data["pace"]) == "slow", "pace toggles to slow")

    app.restart_button.emit_signal("pressed")
    expect(int(app.state["beats"]) == 0 and int(app.state["calm"]) == 0, "restart resets the visit")
    expect(Rules.current_guest(app.state) == "tomas", "restart keeps the same night")

    app.queue_free()
    await process_frame
    _cleanup()
    print("Difficult Guest scene: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
