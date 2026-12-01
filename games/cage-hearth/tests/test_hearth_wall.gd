extends SceneTree
## Hearth wall: pure tile list, then the real scene at phone width (390 x 844).
const HearthWall = preload("res://scripts/hearth_wall.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Progress = preload("res://scripts/progress.gd")
const DAILY_PATH := "user://daily_board.json"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(30.0)
    watchdog.timeout.connect(func() -> void:
        push_error("hearth wall watchdog")
        quit(1))
    call_deferred("_run")


func _reset_saves() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    if FileAccess.file_exists(DAILY_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(DAILY_PATH))
    Milestones.clear_all()


func _check_tiles() -> void:
    var solved := {"0": true, "5": true}
    var list: Array = HearthWall.tiles(solved, 5, 130)
    expect(list.size() == 130, "tiles() returns one entry per board (%d)" % list.size())
    var solved_indices: Array = []
    var current_indices: Array = []
    for tile in list:
        if tile["solved"]:
            solved_indices.append(tile["index"])
        if tile["current"]:
            current_indices.append(tile["index"])
    expect(solved_indices == [0, 5], "tiles() marks exactly boards 0 and 5 solved (%s)" % str(solved_indices))
    expect(current_indices == [5], "tiles() marks only board 5 current (%s)" % str(current_indices))


func _run() -> void:
    _check_tiles()
    _reset_saves()
    root.size = Vector2i(390, 844)
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "main scene loads")
    if source == null:
        quit(1)
        return
    var app = source.instantiate()
    root.add_child(app)
    for i in range(6):
        await process_frame

    expect(app.wall_label.text.contains("0 of 130"), "wall label starts at 0 of 130 (%s)" % app.wall_label.text)
    Milestones.record("0", 130)
    app._refresh()
    expect(app.wall_label.text.contains("1 of 130"), "wall label counts one laid tile (%s)" % app.wall_label.text)
    expect(app.wall.data.size() == 130, "wall holds 130 tiles")
    expect(app.wall.data[0]["solved"] == true, "wall tile 0 is solved after recording board 0")
    expect(app.wall.size.x <= 390.0, "wall fits 390 pt width (%d)" % int(app.wall.size.x))
    expect(app.wall.custom_minimum_size.y > 0.0 and app.wall.custom_minimum_size.y < 200.0,
        "wall height is between 0 and 200 pt (%d)" % int(app.wall.custom_minimum_size.y))
    expect(app.wall.mouse_filter == Control.MOUSE_FILTER_IGNORE, "wall never eats taps")
    print("hearth wall height at 390 px: %d pt" % int(app.wall.custom_minimum_size.y))

    app.queue_free()
    await process_frame
    _reset_saves()
    print("Hearth wall: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
