extends SceneTree
## Night skyline: lit windows follow solved boards (unlocked minus one, plus milestone
## keys), the milestones file is read safely (missing or invalid gives no keys, and the
## file is restored afterwards), and the journey shows the skyline while Today's board
## hides it.
const Skyline = preload("res://scripts/skyline.gd")
const Progress = preload("res://scripts/progress.gd")
const MILESTONES := "user://milestones.json"
var checks: int = 0
var failures: int = 0

func expect(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + note)

func _initialize() -> void:
    var watchdog := create_timer(120.0)
    watchdog.timeout.connect(func() -> void:
        push_error("skyline watchdog")
        quit(1))
    call_deferred("_run")

func _run() -> void:
    _check_lit()
    _check_keys()
    await _check_scene()
    _clean()
    print("skyline checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)

func _check_lit() -> void:
    var none: Array = Skyline.lit_windows(1, [], 110)
    expect(none.size() == 110, "lit_windows returns one flag per board")
    expect(not none.has(true), "unlocked 1 with no keys lights no window")

    var five: Array = Skyline.lit_windows(5, [], 110)
    var exact := true
    for i in range(110):
        if bool(five[i]) != (i < 4):
            exact = false
    expect(exact, "unlocked 5 lights exactly boards 0..3")

    var all_lit: Array = Skyline.lit_windows(110, ["109"], 110)
    expect(not all_lit.has(false), "every board lit when all are unlocked and the last is solved")

    var stray: Array = Skyline.lit_windows(3, ["500", "-1", "abc"], 110)
    var stray_count := 0
    for flag in stray:
        if flag:
            stray_count += 1
    expect(stray_count == 2, "keys outside the range are ignored")

    var by_int: Array = Skyline.lit_windows(1, [7], 110)
    expect(bool(by_int[7]) and not bool(by_int[6]), "a non-string key matches its board")

func _check_keys() -> void:
    var had_backup := FileAccess.file_exists(MILESTONES)
    var backup: PackedByteArray = FileAccess.get_file_as_bytes(MILESTONES) if had_backup else PackedByteArray()
    _remove(MILESTONES)
    expect(Skyline.read_solved_keys().is_empty(), "a missing milestones file gives no solved keys")

    _write(MILESTONES, "{not json")
    expect(Skyline.read_solved_keys().is_empty(), "invalid milestones JSON gives no solved keys")

    _write(MILESTONES, "[1, 2]")
    expect(Skyline.read_solved_keys().is_empty(), "a non-object milestones file gives no solved keys")

    _write(MILESTONES, "{\"solved\":[\"0\",\"3\"]}")
    var keys: Array = Skyline.read_solved_keys()
    expect(keys.size() == 2 and str(keys[1]) == "3", "valid milestones keys are read")

    if had_backup:
        _write_bytes(MILESTONES, backup)
    else:
        _remove(MILESTONES)

func _check_scene() -> void:
    _remove(Progress.FILE_PATH)
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene loads for the skyline check")
    if scene == null:
        return
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    await process_frame
    var skyline = app.skyline
    expect(skyline != null, "the journey has a skyline")
    if skyline == null:
        app.queue_free()
        await process_frame
        return
    expect(skyline.size.y <= 96.0, "skyline is at most 96 px tall")
    expect(skyline.mouse_filter == Control.MOUSE_FILTER_IGNORE, "skyline ignores the mouse")
    expect(skyline.focus_mode == Control.FOCUS_NONE, "skyline takes no focus")
    expect(skyline.visible, "skyline is visible on the journey")
    expect(str(skyline.accessibility_name).contains("windows lit"), "skyline announces its lit count")
    app._toggle_daily()
    await process_frame
    expect(not skyline.visible, "skyline is hidden on Today's board")
    app._toggle_daily()
    await process_frame
    expect(skyline.visible, "skyline is visible again after returning to the journey")
    app.queue_free()
    await process_frame

func _write(path: String, text: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(text)
    file.close()

func _write_bytes(path: String, bytes: PackedByteArray) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_buffer(bytes)
    file.close()

func _remove(path: String) -> void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _clean() -> void:
    _remove(Progress.FILE_PATH)
