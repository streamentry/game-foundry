extends SceneTree
## Loads the real main scene, checks its controls, and drives them through their signals.

const Rules = preload("res://scripts/dust_rules.gd")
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
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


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

    expect(app.board != null and app.board.custom_minimum_size.x >= 300.0, "garden board has a large touch surface")
    expect(app.kind_buttons.size() == 3, "three tile buttons exist")
    expect(app.sweep_button != null and app.pace_button != null and app.palette_button != null and app.restart_button != null,
        "sweep, pace, palette and restart buttons exist")
    var tall_enough: bool = true
    for button in app.kind_buttons + [app.sweep_button, app.pace_button, app.palette_button, app.restart_button]:
        tall_enough = tall_enough and button.custom_minimum_size.y >= 48.0
    expect(tall_enough, "every button is at least 48 px tall")
    expect(app.status_label.get_theme_font_size("font_size") >= 22, "status text is at least 22 px")
    expect(app.state["cells"].size() == Rules.CELL_COUNT, "scene holds a 36-square garden")
    expect(app.kind_selected == Rules.STONE, "stone is the default tile")

    app.kind_buttons[1].pressed.emit()
    expect(app.kind_selected == Rules.REED, "pressing the Reed button selects reed")
    expect(app.kind_buttons[1].text.begins_with("[x] "), "selected tile is marked in text")

    var empty: int = -1
    for index in range(Rules.CELL_COUNT):
        if int(app.state["cells"][index]["kind"]) == Rules.EMPTY:
            empty = index
            break
    var turn_before: int = int(app.state["turn"])
    app._place_at(empty)
    expect(int(app.state["turn"]) == turn_before + 1, "tapping an empty square places and ages the garden")
    expect(int(app.state["cells"][empty]["kind"]) == Rules.REED, "the placed tile is the selected kind")
    expect(FileAccess.file_exists(Progress.FILE_PATH), "placement is saved")

    app.sweep_button.pressed.emit()
    expect(app.sweep_armed and app.sweep_button.text.begins_with("Tap again"), "first sweep press asks for confirmation")
    expect(int(app.state["sweeps"]) == 0, "first sweep press does not clear the garden")
    app.sweep_button.pressed.emit()
    expect(int(app.state["sweeps"]) == 1 and not app.sweep_armed, "second sweep press clears the garden")
    expect(Rules.tile_count(app.state) == 2, "the fresh garden holds only its starter tiles")

    var pace_before: int = app.pace_index
    app.pace_button.pressed.emit()
    expect(app.pace_index != pace_before, "pace button switches Slow and Normal")

    app._place_at(_first_open(app.state))
    app.restart_button.pressed.emit()
    expect(int(app.state["turn"]) == 0, "restart returns the garden to its start")
    expect(int(app.progress["sweeps"]) == 1, "restart does not undo a sweep already counted")

    app.queue_free()
    await process_frame
    _cleanup()
    print("Dust & Gold scene: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _first_open(state: Dictionary) -> int:
    for index in range(Rules.CELL_COUNT):
        if int(state["cells"][index]["kind"]) == Rules.EMPTY and not bool(state["cells"][index]["dust"]):
            return index
    return -1
