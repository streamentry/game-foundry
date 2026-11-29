extends SceneTree
const Progress = preload("res://scripts/progress.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/kakuro_rules.gd")

const SETTINGS_PATH: String = "user://settings.json"

var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _remove(path: String) -> void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _write(path: String, text: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(text)
    file.close()

func _settings_data() -> Dictionary:
    var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
    if file == null:
        return {}
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return {}
    return parser.data

func _first_index(app, open: bool) -> int:
    for index in range(app.cells.size()):
        if Rules.open_cell(app.level, index) == open:
            return index
    return -1

func _digit_px(app) -> int:
    return app.cells[_first_index(app, true)].get_theme_font_size("font_size")

func _start(scene: PackedScene):
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    return app

func _stop(app) -> void:
    app.queue_free()
    await process_frame

func _run() -> void:
    _remove(SETTINGS_PATH)
    _remove(Progress.FILE_PATH)
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene imports")
    if scene == null:
        quit(1)
        return

    # a) A settings file written before Larger text existed still loads.
    _write(SETTINGS_PATH, '{"reduced_motion": true}')
    var app = await _start(scene)
    expect(app.reduced_motion, "legacy settings keep reduce motion on")
    expect(not app.larger_text, "legacy settings default larger text to off")
    expect(_digit_px(app) == 24, "legacy settings use normal digit size")
    await _stop(app)

    # b) Turning it on resizes digits and clues, and saves both keys.
    app = await _start(scene)
    app._set_larger_text(true)
    expect(_digit_px(app) == 30, "larger text sets open cell digits to 30 px")
    expect(app.cells[_first_index(app, false)].get_theme_font_size("font_size") == 18,
        "larger text sets clue tiles to 18 px")
    # The largest board (7x7, last level) must still fit a 414 px screen minus 2 x 16 px gutters.
    app.state["level"] = Factory.COUNT - 1
    app.state["entries"] = Rules.empty_entries(Factory.make(Factory.COUNT - 1))
    app._load_level()
    await process_frame
    expect(app.board_frame.get_combined_minimum_size().x <= 382.0,
        "7x7 board with larger text fits 382 px (got %s)" % app.board_frame.get_combined_minimum_size().x)
    var saved: Dictionary = _settings_data()
    expect(saved.get("larger_text") == true, "settings file stores larger_text true")
    expect(saved.has("reduced_motion"), "settings file still stores reduced_motion")
    await _stop(app)

    # c) The setting survives a relaunch.
    app = await _start(scene)
    expect(app.larger_text, "larger text reloads from settings")
    expect(_digit_px(app) == 30, "reloaded larger text keeps 30 px digits")
    await _stop(app)

    # d) Turning it off returns to normal sizes and saves the change.
    app = await _start(scene)
    app._set_larger_text(false)
    expect(_digit_px(app) == 24, "turning larger text off restores 24 px digits")
    expect(_settings_data().get("larger_text") == false, "turning larger text off is saved")
    await _stop(app)

    # e) A corrupt settings file falls back to defaults without crashing.
    _write(SETTINGS_PATH, "not json")
    app = await _start(scene)
    expect(not app.reduced_motion and not app.larger_text, "corrupt settings fall back to defaults")
    expect(_digit_px(app) == 24, "corrupt settings keep normal digit size")
    await _stop(app)

    _remove(SETTINGS_PATH)
    _remove(Progress.FILE_PATH)
    print("Kakuro settings: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
