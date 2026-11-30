extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/kakuro_rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _any_clue_flagged(app) -> bool:
    for index in range(app.cells.size()):
        if not Rules.open_cell(app.level, index) and app.cells[index].text.contains("!"):
            return true
    return false

func _run() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene imports")
    if scene == null:
        quit(1)
        return
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.level["size"] == 5 and app.cells.size() == 25, "first grid loads")
    expect(app.selected == 6, "first white cell selected")
    expect(app.cells[7].custom_minimum_size.x >= 48, "large numbered cells")
    expect(app.inspector_across.text.contains("Across"), "across inspector rendered")
    expect(app.inspector_down.text.contains("Down"), "down inspector rendered")
    expect(app.next_button.disabled, "next board gated initially")
    # Hint moves the selection and explains a step; it never writes the board or undo history.
    var entries_before_hint: Array = app.state["entries"].duplicate()
    app._hint()
    expect(app.state["entries"] == entries_before_hint, "hint leaves the board unchanged")
    expect(app.history.is_empty(), "hint adds no undo step")
    expect(Rules.open_cell(app.level, app.selected), "hint selects an open square")
    expect(not app.feedback.text.is_empty(), "hint explains the next step")
    # A repeated digit in one run flags that run's clue and the feedback line, then undo clears it.
    var repeat_run: Dictionary = app.level["runs"][0]
    var run_cells: Array = repeat_run["cells"]
    app._select(int(run_cells[0]))
    app._enter(1)
    app._select(int(run_cells[1]))
    app._enter(1)
    expect(app.cells[int(repeat_run["clue"])].text.contains("!"), "repeated digit flags its clue sum")
    expect(app.feedback.text.contains("a digit repeats."), "repeated digit explains the conflict in feedback")
    expect(app.cells[int(run_cells[1])].accessibility_name.contains("in a conflicting run"),
        "conflicting cell is announced")
    app._undo()
    app._undo()
    expect(not _any_clue_flagged(app), "undo clears the clue flag")
    expect(not app.feedback.text.contains("a digit repeats."), "undo clears the conflict feedback")
    app._select(6)
    app._enter(2)
    expect(app.state["entries"][6] == 2, "keypad enters digit")
    expect(FileAccess.file_exists(Progress.FILE_PATH), "entry saves")
    app._undo()
    expect(app.state["entries"][6] == 0, "undo restores empty digit")
    app._enter(3)
    app._restart()
    expect(app.state["entries"][6] == 0, "restart clears board")
    for item in Factory.reference_answer(0):
        var id: int = int(item[0]) * 5 + int(item[1])
        app._select(id)
        app._enter(int(item[2]))
    expect(Rules.complete(app.level, app.state["entries"]), "actual UI solves complete puzzle")
    expect(not app.next_button.disabled, "win unlocks next board")
    expect(app.chapter_label.text.contains("First Light"), "chapter line shows the chapter after solving board 1")
    app._next()
    expect(app.state["level"] == 1 and app.state["entries"][6] == 0,
        "next board loads with blank numbers")
    app._previous()
    expect(app.state["level"] == 0, "previous navigation works")
    # Solve boards 1-10 through the UI; the 10th solve shows the chapter milestone, which survives a tap.
    app.motion.reduced_motion = true
    for board in range(10):
        if board > 0:
            app._next()
        var size: int = int(app.level["size"])
        for item in Factory.reference_answer(board):
            app._select(int(item[0]) * size + int(item[1]))
            app._enter(int(item[2]))
    expect(app.feedback.text.contains("Chapter complete: First Light."),
        "solving board 10 shows the chapter milestone (got: %s)" % app.feedback.text)
    app._select(app.selected)
    expect(app.feedback.text.contains("Chapter complete"), "milestone stays after another tap")
    app._next()
    expect(app.chapter_label.text.contains("Morning Shore"), "board 11 opens chapter 2")
    expect(not app.feedback.text.contains("Chapter complete"), "milestone clears on the next board")
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("Kakuro scene: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
