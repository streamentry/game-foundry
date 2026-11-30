extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "Godot project main scene loads")
    if source == null:
        quit(1)
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.state["level"] == 0, "first puzzle opens without account")
    expect(app.next_button.disabled, "next puzzle is gated on first play")
    expect(app.cells.size() == 16 and app.cells[0].custom_minimum_size.x >= 48,
        "arithmetic cages render as tappable number squares")
    expect(app.cells[0].accessibility_description.contains("Cage target"),
        "selected cage arithmetic is accessible by name")
    var answer: Array = Factory.reference_solution(0)
    app._select(0)
    app._enter(int(answer[0]))
    expect(app.state["entries"][0] == answer[0], "cage keypad enters number")
    app._undo()
    expect(app.state["entries"][0] == 0, "undo can erase arithmetic entry")
    var depth: int = app.history.size()
    app._restart()
    expect(app.history.size() == depth, "restart on an empty board adds no undo step")
    app._select(0)
    app._enter(int(answer[0]))
    app._select(1)
    app._enter(int(answer[1]))
    app._select(5)
    var chosen: int = app.selected
    app._restart()
    expect(app.state["entries"].count(0) == 16, "restart clears every square")
    expect(not app.undo_button.disabled, "undo is enabled after restart")
    app._undo()
    expect(app.state["entries"][0] == answer[0] and app.state["entries"][1] == answer[1],
        "undo after restart brings back the squares")
    expect(app.state["entries"].count(0) == 14, "undo after restart restores only the filled squares")
    expect(app.selected == chosen, "undo after restart restores the selected square")
    app._restart()
    for i in range(16):
        app._select(i)
        app._enter(int(answer[i]))

    expect(Rules.complete(app.level, app.state["entries"]), "real player interaction solves the board")
    expect(not app.next_button.disabled, "next unlocked by real rules-complete input")
    expect(FileAccess.file_exists(Progress.FILE_PATH), "progress is saved")
    app._next()
    await process_frame
    expect(app.state["level"] == 1, "next independently authored level appears")
    app._previous()
    await process_frame
    expect(app.state["level"] == 0, "previous navigation returns correctly")
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Scene: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
