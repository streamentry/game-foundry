extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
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
    expect(scene != null, "main scene loads for route seal test")
    if scene == null:
        quit(1)
        return
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame

    expect(app.newly_closed([false, false, false], [false, false, true]) == [3], "newly_closed reports pen 3 when only its route closes")
    expect(app.newly_closed([true, false], [true, true]) == [2], "newly_closed ignores routes that were already closed")
    expect(app.newly_closed([true], [false]) == [], "newly_closed ignores routes that reopen")

    var chosen: int = -1
    for i in range(Factory.COUNT):
        if Rules.pair_count(Factory.make(i)) >= 3:
            chosen = i
            break
    expect(chosen >= 0, "a board with at least 3 pairs exists")
    if chosen < 0:
        app.queue_free()
        quit(1)
        return
    Progress.set_level(app.state, chosen)
    app._load_level()
    await process_frame

    expect(app._route_states(app.state["entries"]).size() == Rules.pair_count(app.level), "one route state per pair")

    var solution: Array = Factory.reference_solution(chosen)
    var blank: Array = Rules.blank(app.level)
    for cell in range(solution.size()):
        if int(solution[cell]) == 3 and int(blank[cell]) == 0:
            app.pen = 3
            app._paint(cell)
    var states: Array = app._route_states(app.state["entries"])
    expect(bool(states[2]), "pen 3 route seals once its cells are painted")
    expect(not Rules.complete(app.level, app.state["entries"]), "board is not complete after one route")
    expect(app._seal_glow(3) != app._seal_glow(1), "pen 3 seal glow differs from pen 1")

    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Route seal: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
