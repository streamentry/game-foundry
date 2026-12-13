extends SceneTree
const Progress = preload("res://scripts/progress.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/kakuro_rules.gd")
const Display = preload("res://scripts/display.gd")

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

## Re-reads user://display.json as a fresh launch would.
func _reload_display() -> void:
    Display._loaded = false
    Display.load_settings()


func _display_data() -> Dictionary:
    var file := FileAccess.open(Display.PATH, FileAccess.READ)
    if file == null:
        return {}
    var parser := JSON.new()
    if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
        return {}
    return parser.data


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
    Display.clear_saved()
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene imports")
    if scene == null:
        quit(1)
        return

    # a) A settings file that holds only reduce motion still loads, with normal digit size.
    _write(SETTINGS_PATH, '{"reduced_motion": true}')
    var app = await _start(scene)
    expect(app.reduced_motion, "legacy settings keep reduce motion on")
    expect(_digit_px(app) == 24, "legacy settings use normal digit size")
    await _stop(app)

    # b) Turning reduce motion off is saved and survives a relaunch.
    app = await _start(scene)
    app._set_reduced_motion(false)
    expect(_settings_data().get("reduced_motion") == false, "turning reduce motion off is saved")
    expect(_settings_data().has("reduced_motion"), "settings file stores reduced_motion")
    await _stop(app)
    app = await _start(scene)
    expect(not app.reduced_motion, "reduce motion off reloads from settings")
    app._set_reduced_motion(true)
    await _stop(app)

    # c) The largest board (7x7, last level) still lays out with the board at its design size.
    app = await _start(scene)
    app.state["level"] = Factory.COUNT - 1
    app.state["entries"] = Rules.empty_entries(Factory.make(Factory.COUNT - 1))
    app._load_level()
    await process_frame
    expect(_digit_px(app) == 24, "7x7 board keeps 24 px digits")
    await _stop(app)

    # d) A corrupt settings file falls back to defaults without crashing.
    _write(SETTINGS_PATH, "not json")
    app = await _start(scene)
    expect(not app.reduced_motion, "corrupt settings fall back to defaults")
    expect(_digit_px(app) == 24, "corrupt settings keep normal digit size")
    await _stop(app)

    # e) High contrast is the shared Display switch, saved in user://display.json. A display
    #    file from before the switch existed (no key) loads as off and keeps its other keys.
    Display.clear_saved()
    _write(Display.PATH, '{"large_text": true}')
    _reload_display()
    expect(not Display.high_contrast, "a display file without high_contrast loads as off")
    expect(Display.large_text, "a display file without high_contrast keeps large_text")

    # f) Turning High contrast on persists, keeps large_text, and reloads on the next launch.
    Display.set_high_contrast(true)
    var saved := _display_data()
    expect(saved.get("high_contrast") == true, "high contrast is saved to the display file")
    expect(saved.get("large_text") == true, "saving high contrast keeps large_text")
    _reload_display()
    expect(Display.high_contrast, "high contrast reloads on the next launch")
    expect(Display.large_text, "large_text reloads alongside high contrast")
    app = await _start(scene)
    expect(app._hc(), "the game follows the saved high contrast setting")
    expect(app.reduced_motion == false, "high contrast does not change reduce motion")
    await _stop(app)

    # g) Turning it off is saved too; reduce motion in the game settings file is unaffected.
    Display.set_high_contrast(false)
    expect(_display_data().get("high_contrast") == false, "turning high contrast off is saved")
    _reload_display()
    expect(not Display.high_contrast, "high contrast off reloads as off")
    app = await _start(scene)
    expect(not app._hc(), "the game palette is the design palette when high contrast is off")
    await _stop(app)
    Display.clear_saved()

    _remove(SETTINGS_PATH)
    _remove(Progress.FILE_PATH)
    print("Kakuro settings: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
