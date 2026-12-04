extends SceneTree
## First-board coach: three steps that advance on real actions, skip and finish persist in
## settings.json next to reduced_motion, older settings files still load, and returning
## players (unlocked past board 1) never see the coach.
const Coach = preload("res://scripts/coach.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const SETTINGS_PATH: String = "user://settings.json"
var checks: int = 0
var failures: int = 0

func expect(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + note)

func _initialize() -> void:
    call_deferred("_run")

func _clean() -> void:
    DailyBoard.clear_all()
    for path in [Progress.FILE_PATH, SETTINGS_PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _read_settings() -> Dictionary:
    if not FileAccess.file_exists(SETTINGS_PATH):
        return {}
    var parser := JSON.new()
    if parser.parse(FileAccess.get_file_as_string(SETTINGS_PATH)) != OK:
        return {}
    return parser.data if typeof(parser.data) == TYPE_DICTIONARY else {}

func _new_app():
    var scene: PackedScene = load("res://scenes/main.tscn")
    var app = scene.instantiate()
    root.add_child(app)
    return app

func _free_app(app) -> void:
    app.queue_free()
    await process_frame
    await process_frame

func _run() -> void:
    _clean()

    # Pure coach: order, finish and skip.
    var fresh = Coach.new()
    expect(fresh.text().contains("Step 1 of 3"), "coach starts at step 1")
    expect(not fresh.advance("paint"), "paint before pen is ignored")
    expect(fresh.advance("pen") and fresh.step == 1, "pen advances to step 2")
    expect(not fresh.advance("pen"), "a second pen does not advance")
    expect(fresh.advance("paint") and fresh.step == 2, "paint advances to step 3")
    expect(fresh.advance("solve") and fresh.done, "solve finishes the coach")
    expect(fresh.text() == "", "finished coach has no text")
    var skipped = Coach.new()
    skipped.skip()
    expect(skipped.done, "skip finishes a fresh coach")

    # Fresh install: steps follow real actions, skip persists beside reduced_motion.
    var app = _new_app()
    await process_frame
    expect(app.coach_box.visible, "coach shows on a fresh install")
    expect(app.coach_label.text.contains("Step 1 of 3"), "fresh coach reads step 1")
    app._select_pen(2)
    expect(app.coach_label.text.contains("Step 2 of 3"), "choosing a pen reads step 2")
    var blank_index: int = -1
    var blank: Array = Rules.blank(app.level)
    for p in range(blank.size()):
        if int(blank[p]) == 0:
            blank_index = p
            break
    expect(blank_index >= 0, "a blank cell exists")
    app._tap(blank_index)
    expect(app.coach_label.text.contains("Step 3 of 3"), "painting a cell reads step 3")
    app.set_reduced_motion(true)
    app._skip_coach()
    expect(not app.coach_box.visible, "skip hides the coach")
    var saved: Dictionary = _read_settings()
    expect(saved.get("coach_done", false) == true, "skip saves coach_done true")
    expect(saved.get("reduced_motion", false) == true, "settings keep reduced_motion")
    await _free_app(app)

    # Older settings file without coach_done: keeps reduced_motion, shows the coach.
    _clean()
    var legacy := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
    legacy.store_string(JSON.stringify({"reduced_motion": true}))
    legacy.close()
    app = _new_app()
    await process_frame
    expect(app.reduced_motion == true, "legacy settings keep reduced_motion")
    expect(app.coach_done == false and app.coach_box.visible, "legacy settings show the coach")
    await _free_app(app)

    # Returning player: a board past the first is unlocked, so no coach.
    _clean()
    var progress: Dictionary = Progress.load_saved()
    progress["unlocked"] = 2
    expect(Progress.save(progress), "progress saves with two boards unlocked")
    app = _new_app()
    await process_frame
    expect(int(app.state["unlocked"]) > 1, "returning progress loads unlocked boards")
    expect(not app.coach_box.visible, "returning player sees no coach")
    await _free_app(app)

    _clean()
    print("test_coach checks=%d failures=%d" % [checks, failures])
    quit(0 if failures == 0 else 1)
