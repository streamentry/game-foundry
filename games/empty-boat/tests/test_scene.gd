extends SceneTree
## Scene checks: the main scene builds its controls, drops respect stillness,
## buttons change state, the palette theme is applied, and the frame loop moves
## the run when no input is held.

const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/river_rules.gd")
const FRAME: float = 1.0 / 60.0
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _initialize() -> void:
    call_deferred("_run")


## Ticks the scene without input until the boat is calm, or gives up after a bound.
func _wait_until_calm(app) -> bool:
    for i in range(900):
        if Rules.can_let_go(app.state):
            return true
        app._tick(FRAME)
    return Rules.can_let_go(app.state)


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

    expect(app.river != null, "river view is built")
    expect(app.shed_buttons.size() == Rules.ITEMS.size(), "one shed button per cargo item")
    expect(app.left_button != null and app.right_button != null, "steer buttons exist")
    expect(app.pace_button != null and app.restart_button != null, "pace and restart controls exist")
    expect(app.theme != null and app.theme.get_stylebox("normal", "Button") is StyleBoxFlat, "palette theme gives buttons a flat normal state")
    expect(app.theme.get_stylebox("disabled", "Button") is StyleBoxFlat and app.theme.get_stylebox("focus", "Button") is StyleBoxFlat, "disabled and focus states are styled")
    var small: int = 0
    var short_text: int = 0
    for button in app.buttons:
        if button.custom_minimum_size.y < 48.0:
            small += 1
        if button.get_theme_font_size("font_size") < 22:
            short_text += 1
    expect(small == 0, "every button is at least 48 px tall")
    expect(short_text == 0, "every button label is at least 22 px")
    for item in Rules.ITEMS:
        expect(app.shed_buttons[item].autowrap_mode == TextServer.AUTOWRAP_WORD_SMART, "drop label for %s wraps inside its button" % item)
    expect(app.status_label.text.begins_with("Mouth"), "status line shows progress")
    expect(app.state["status"] == "running" and app.state["cargo"].size() == 5, "run starts with full cargo")

    # Stillness: at the start every drop is refused and says why.
    expect(app.shed_buttons["title"].disabled, "drop is disabled at t=0 while the boat is still steering")
    expect(app.letting_go_label.text.begins_with("Steering."), "t=0 line explains the drift wait")
    app.shed_buttons["title"].pressed.emit()
    expect((app.state["cargo"] as Array).has("title"), "pressing a drop before calm changes nothing")

    var elapsed_before: float = float(app.state["elapsed"])
    await process_frame
    await process_frame
    expect(float(app.state["elapsed"]) > elapsed_before, "frame loop advances the run")

    expect(_wait_until_calm(app), "boat becomes calm when nothing is held")
    expect(app.letting_go_label.text == "Calm — you can let go.", "calm line says you can let go")
    expect(not app.shed_buttons["title"].disabled, "drop is enabled when calm")

    app.shed_buttons["title"].pressed.emit()
    expect(not (app.state["cargo"] as Array).has("title"), "pressing Drop Title sheds it when calm")
    expect(app.shed_buttons["title"].disabled, "dropped button is disabled")
    expect(app.shed_buttons["title"].text == "Dropped Title", "dropped button says so in text")
    expect(app.letting_go_label.text.begins_with("Wait"), "cooldown line says wait after a drop")
    expect(app.shed_buttons["trophy"].disabled, "the next drop is disabled during the cooldown")
    expect(app.cooldown_bar.value < 100.0, "cooldown bar shows the wait")
    app.shed_buttons["trophy"].pressed.emit()
    expect((app.state["cargo"] as Array).has("trophy"), "a drop during the cooldown changes nothing")

    var x_before: float = float(app.state["x"])
    app.left_button.button_down.emit()
    app._tick(0.2)
    app.left_button.button_up.emit()
    expect(float(app.state["x"]) < x_before, "holding Left moves the boat left")
    expect(float(app.state["quiet"]) == 0.0 and not Rules.can_let_go(app.state), "steering again resets the drift window and blocks letting go")

    app.right_button.button_down.emit()
    app._tick(0.2)
    app.right_button.button_up.emit()
    expect(float(app.state["x"]) > x_before - 1.0, "holding Right steers back")

    app.pace_button.pressed.emit()
    expect(app.profile["pace"] == "slow" and app.state["pace"] == "slow", "pace button switches to Slow and restarts")
    expect(app.pace_button.text == "Pace: Slow", "pace button shows the chosen pace")
    expect(float(app.state["dist"]) == 0.0, "pace change starts a fresh run")

    app.pause_button.pressed.emit()
    var frozen: float = float(app.state["elapsed"])
    await process_frame
    await process_frame
    expect(float(app.state["elapsed"]) == frozen, "pause stops the run")
    app.pause_button.pressed.emit()

    var runs_before: int = int(app.profile["runs"])
    app.restart_button.pressed.emit()
    expect(int(app.profile["runs"]) == runs_before + 1, "restart begins a new run")
    expect(app.state["cargo"].size() == 5, "restart refills the cargo")
    expect(app.shed_buttons["title"].disabled, "restart waits for stillness before any drop")

    var saved: Dictionary = Progress.load_saved()
    expect(saved["pace"] == "slow", "pace choice is saved to disk")

    app.queue_free()
    await process_frame
    _cleanup()
    print("Empty Boat scene: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _cleanup() -> void:
    for suffix in ["", ".tmp"]:
        var path: String = Progress.FILE_PATH + suffix
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
