extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Hints = preload("res://scripts/hints.gd")
var count: int = 0
var errors: int = 0

func expect(ok: bool, message: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var packed: PackedScene = load("res://scenes/main.tscn")
    expect(packed != null, "main scene can load")
    if packed == null:
        quit(1)
        return
    var app = packed.instantiate()
    root.add_child(app)
    await process_frame
    expect(app.state["level"] == 0 and app.level["size"] > 0, "first puzzle opens")
    expect(app.next_button.disabled, "unsolved puzzle cannot advance")
    expect(app.level["nodes"].size() >= 5 and app.board.custom_minimum_size.y >= 300,
        "original bridge chart and island buttons are visible")
    expect(app.island_buttons[0].custom_minimum_size.y >= 48, "nonprecision button alternative")
    var edge: Array = app.level["edges"][0]
    app._select_island(int(edge[0]))
    app._select_island(int(edge[1]))
    expect(app.state["entries"][0] == 1, "pair of islands creates a bridge")
    app._undo()
    expect(app.state["entries"][0] == 0, "undo removes bridge")
    expect(app.hint_button.custom_minimum_size.y >= 48, "hint button is large enough")
    var hint_before: Array = app.state["entries"].duplicate()
    var expected_hint: Dictionary = Hints.next_hint(app.level, app.state["entries"], Factory.reference_bridges(0))
    app._hint()
    expect(app.state["entries"] == hint_before, "first hint press leaves bridges unchanged")
    expect(not str(expected_hint["text"]).is_empty() and app.feedback.text == str(expected_hint["text"]),
        "first hint press shows the counting hint's own text")
    var marked: Array = expected_hint["cells"]
    expect(app.board.hint_edge == (int(marked[0]) if not marked.is_empty() else -1),
        "hint draws its dotted line on the pair it names")
    app._select_island(0)
    expect(app.board.hint_edge == -1, "choosing an island clears the hint")
    app._select_island(0)
    app._restart()
    expect(app.board.states.count("open") == app.level["nodes"].size(), "restart marks every island open")
    expect(app.board.LETTER_PX >= 16, "island letters are at least 16 px")
    var answer: Array = Factory.reference_bridges(0)
    for edge_id in range(app.level["edges"].size()):
        var pair: Array = app.level["edges"][edge_id]
        for strength in range(int(answer[edge_id])):
            app._select_island(int(pair[0]))
            app._select_island(int(pair[1]))
    expect(Rules.complete(app.level, app.state["entries"]), "island buttons solve the bridge puzzle")
    expect(app.board.states.count("done") == app.level["nodes"].size(), "solved islands are all marked done")
    expect(str(app.island_buttons[0].accessibility_description).contains("finished"),
        "solved island button announces finished")
    expect(not app.next_button.disabled, "connected solution unlocks next")
    expect(app.journey_label.text == "Harbors charted: 1 of %d" % Factory.COUNT, "journey line counts the solved harbor")

    app._next()
    await process_frame
    expect(app.state["level"] == 1, "next puzzle loads after a verified win")
    app._previous()
    await process_frame
    expect(app.state["level"] == 0, "previous navigation works")

    # Restart can be undone
    for edge_id in range(2):
        var pair: Array = app.level["edges"][edge_id]
        for _attempt in range(3):
            if int(app.state["entries"][edge_id]) == 1:
                break
            app._select_island(int(pair[0]))
            app._select_island(int(pair[1]))
    var before: Array = app.state["entries"].duplicate()
    expect(before.count(0) < before.size(), "bridges exist before restart")
    app._restart()
    expect(app.state["entries"].count(0) == app.state["entries"].size(), "restart clears every bridge")
    app._undo()
    expect(app.state["entries"] == before, "Undo brings back bridges cleared by Restart")

    app._restart()
    var blank_history: int = app.history.size()
    app._restart()
    expect(app.history.size() == blank_history, "restart on a blank board adds no history")

    # Stress: random single moves must each undo exactly
    app.history.clear()
    var rng := RandomNumberGenerator.new()
    rng.seed = 1603
    var node_count: int = app.level["nodes"].size()
    var mismatches: int = 0
    for _iteration in range(1000):
        var snapshot: Array = app.state["entries"].duplicate()
        var hist: int = app.history.size()
        var a: int = rng.randi_range(0, node_count - 1)
        var b: int = rng.randi_range(0, node_count - 1)
        app.selected_node = -1
        app._select_island(a)
        app._select_island(b)
        if app.history.size() > hist:
            app._undo()
        if app.state["entries"] != snapshot:
            mismatches += 1
    expect(mismatches == 0, "1000 random moves each undo exactly")

    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    print("SCENE: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
