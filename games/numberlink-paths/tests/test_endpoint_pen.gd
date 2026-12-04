extends SceneTree
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, note: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + note)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene loads as a project")
    if scene == null:
        quit(1)
        return
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame

    var blank: Array = Rules.blank(app.level)
    var endpoint_two: int = -1
    var first_blank: int = -1
    for i in range(blank.size()):
        if int(blank[i]) == 2 and endpoint_two < 0:
            endpoint_two = i
        if int(blank[i]) == 0 and first_blank < 0:
            first_blank = i
    expect(endpoint_two >= 0, "board 1 has an endpoint for pen 2")
    expect(first_blank >= 0, "board 1 has an editable square")
    if endpoint_two < 0 or first_blank < 0:
        quit(1)
        return

    app._select_pen(1)
    var entries_before: Array = app.state["entries"].duplicate()
    var history_before: int = app.history.size()
    app._tap(endpoint_two)
    expect(app.pen == 2, "tapping an endpoint selects its pen")
    expect(app.state["entries"] == entries_before, "endpoint tap leaves entries unchanged")
    expect(app.history.size() == history_before, "endpoint tap does not push history")
    expect(app.cells[endpoint_two].disabled == false, "endpoint button stays enabled")
    expect(app.status_label.text.contains("2"), "status names the selected pen")

    app._tap(first_blank)
    expect(int(app.state["entries"][first_blank]) == app.pen, "non-endpoint tap still paints with the selected pen")

    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Endpoint pen: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
