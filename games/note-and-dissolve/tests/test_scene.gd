extends SceneTree
## Scene smoke test: the screen builds its controls and a press changes state.

const Catalog = preload("res://scripts/note_catalog.gd")
const Rules = preload("res://scripts/note_rules.gd")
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


func _cleanup() -> void:
    for suffix in ["", ".tmp"]:
        var path: String = Progress.FILE_PATH + suffix
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
    _cleanup()
    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene loads")
    if packed == null:
        quit(1)
        return
    var app = packed.instantiate()
    root.add_child(app)
    await process_frame
    await process_frame

    expect(app.label_buttons.size() == 5, "five label buttons are built")
    for label in Catalog.ALL:
        var button: Button = app.label_buttons[label]
        expect(button.custom_minimum_size.y >= 56.0, "label button %s is at least 56 px tall" % label)
    expect(app.pace_buttons.size() == 2, "Slow and Normal pace controls exist")
    expect(app.restart_button != null and app.restart_button.custom_minimum_size.y >= 48.0,
        "restart control exists at touch size")
    expect(app.board != null and app.board.custom_minimum_size.y >= 240.0, "courtyard has room to read")
    expect(Rules.on_screen_count(app.state) == 0 and int(app.state["pace"]) == Rules.PACE_NORMAL,
        "first session starts empty at Normal")

    app.pace_buttons[Rules.PACE_SLOW].pressed.emit()
    expect(int(app.state["pace"]) == Rules.PACE_SLOW, "pressing Slow changes the session pace")
    expect(int(app.progress["pace"]) == Rules.PACE_SLOW, "pace preference is saved")
    expect(FileAccess.file_exists(Progress.FILE_PATH), "progress file written")

    var ring_label: String = ""
    for i in range(3000):
        app.advance(0.1)
        var ring: Array = Rules.ring_thoughts(app.state)
        if not ring.is_empty():
            ring_label = String(ring[0]["label"])
            break
    expect(ring_label != "", "a thought reaches the ring during play")
    if ring_label != "":
        var before: int = Rules.on_screen_count(app.state)
        app.label_buttons[ring_label].pressed.emit()
        expect(Rules.on_screen_count(app.state) == before - 1, "pressing the matching label dissolves a thought")
        expect(int(app.state["dissolved"]) == 1, "dissolved counter increments")

    var seed_before: int = int(app.state["seed"])
    app.restart_button.pressed.emit()
    expect(int(app.state["seed"]) != seed_before and float(app.state["elapsed"]) == 0.0,
        "New session starts a fresh seeded session")

    app.queue_free()
    await process_frame
    _cleanup()
    print("Note & Dissolve scene: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
