extends SceneTree
## First-board coach on the real scene (scripts/coach.gd, scripts/main.gd).
## Shading advances step 1 to 2, a keep mark advances to step 3, solving the board hides
## the coach and saves coach_done in settings.json, and a new launch does not show it.
## Skip hides it for good. An older settings.json with only reduced_motion still loads.
const Coach = preload("res://scripts/coach.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Rules = preload("res://scripts/rules.gd")
const SETTINGS_PATH: String = "user://settings.json"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(120.0)
    watchdog.timeout.connect(func() -> void:
        push_error("coach watchdog")
        quit(1))
    call_deferred("_run")


func _remove(path: String) -> void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _clean() -> void:
    _remove(SETTINGS_PATH)
    _remove(Progress.FILE_PATH)
    HintLog.clear_all()
    DailyBoard.clear_all()


func _read_settings() -> Dictionary:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return {}
    var parser := JSON.new()
    if parser.parse(FileAccess.get_file_as_string(SETTINGS_PATH)) != OK:
        return {}
    return parser.data if typeof(parser.data) == TYPE_DICTIONARY else {}


func _open():
    var scene = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    return scene


func _close(scene) -> void:
    scene.queue_free()
    await process_frame
    await process_frame


func _shown_text(scene) -> String:
    return scene.coach_label.text


func _run() -> void:
    _clean()

    # Fresh save: step 1 is shown above the board.
    var app = await _open()
    expect(app.coach_panel.visible, "coach shows on a fresh first board")
    expect(app.coach_step == 0, "coach starts at step 1")
    expect(_shown_text(app).contains("Step 1 of 3"), "step 1 label is numbered")
    expect(_shown_text(app).contains(tr(Coach.text_for(0))), "step 1 label carries the shade instruction")
    expect(app.coach_skip.custom_minimum_size.x >= 44 and app.coach_skip.custom_minimum_size.y >= 44,
        "coach Skip button meets the 44 pt target")

    # Shading a repeated number advances to step 2.
    var first: int = int(Factory.reference_shades(0)[0])
    app._tap(first)
    expect(app.state["entries"][first] == 1, "coach test: first tap shades")
    expect(app.coach_step == 1, "shading advances the coach to step 2")
    expect(_shown_text(app).contains("Step 2 of 3"), "step 2 label is numbered")
    expect(_shown_text(app).contains(tr(Coach.text_for(1))), "step 2 label carries the keep instruction")

    # Marking the same square keep advances to step 3 (finish).
    app._tap(first)
    expect(app.state["entries"][first] == 2, "coach test: second tap marks keep")
    expect(app.coach_step == 2, "a keep mark advances the coach to step 3")
    expect(_shown_text(app).contains("Step 3 of 3"), "step 3 label is numbered")
    expect(_shown_text(app).contains(tr(Coach.text_for(2))), "step 3 label carries the finish instruction")
    expect(app.coach_panel.visible and not app.coach_done, "coach still open before the solve")

    # Solving the board hides the coach and saves coach_done.
    app._restart()
    for id in Factory.reference_shades(0):
        app._set_entry(int(id), 1)
    expect(Rules.complete(app.level, app.state["entries"]), "reference shades solve board 1")
    expect(app.coach_step == Coach.STEP_DONE, "solving finishes the coach")
    expect(app.coach_done, "solving sets coach_done")
    expect(not app.coach_panel.visible, "solved board hides the coach")
    var saved: Dictionary = _read_settings()
    expect(saved.get("coach_done", false) == true, "settings.json stores coach_done true")
    expect(saved.get("reduced_motion", true) == false, "settings.json keeps reduced_motion")
    await _close(app)

    # A new launch does not show the coach again.
    app = await _open()
    expect(app.coach_done, "coach_done loads from settings.json")
    expect(not app.coach_panel.visible, "a second launch does not show the coach")
    await _close(app)

    # Skip hides it permanently and saves it.
    _remove(SETTINGS_PATH)
    _remove(Progress.FILE_PATH)
    app = await _open()
    expect(app.coach_panel.visible, "coach shows again on a clean save")
    app.coach_skip.emit_signal("pressed")
    expect(app.coach_step == Coach.STEP_DONE, "Skip finishes the coach")
    expect(not app.coach_panel.visible, "Skip hides the coach")
    expect(_read_settings().get("coach_done", false) == true, "Skip saves coach_done")
    await _close(app)
    app = await _open()
    expect(not app.coach_panel.visible, "skipped coach stays hidden on the next launch")
    await _close(app)

    # An older settings file with only reduced_motion still loads, and the coach shows.
    _remove(SETTINGS_PATH)
    var legacy := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    legacy.store_string(JSON.stringify({"reduced_motion": true}))
    legacy.close()
    app = await _open()
    expect(app.motion.reduced_motion, "old settings file keeps reduced motion on")
    expect(app.reduce_motion_toggle.button_pressed, "reduce motion toggle reflects the old file")
    expect(not app.coach_done and app.coach_panel.visible, "old settings file without coach_done shows the coach")
    await _close(app)

    # A broken coach_done value counts as not done.
    _remove(SETTINGS_PATH)
    var broken := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    broken.store_string(JSON.stringify({"reduced_motion": false, "coach_done": "yes"}))
    broken.close()
    app = await _open()
    expect(not app.coach_done and app.coach_panel.visible, "non-boolean coach_done is treated as not done")
    await _close(app)

    _clean()
    print("COACH: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
