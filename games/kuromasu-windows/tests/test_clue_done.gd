extends SceneTree
## Finished clues: a numbered square reads as done only when its four sight lines are
## closed by black squares or edges and its visible count matches. The real scene shows
## the ", done" accessibility suffix and solving the first board marks every clue.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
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
        push_error("clue done watchdog")
        quit(1))
    call_deferred("_run")

func _run() -> void:
    _check_boards()
    await _check_scene()
    _clean()
    print("clue done checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)

func _check_boards() -> void:
    for level_index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(level_index)
        var answer: Array = Factory.reference_solution(level_index)
        var clue_count: int = board["clues"].size()
        var side: int = int(board["size"])

        var solved_done: Array = Rules.done_clues(board, answer)
        expect(solved_done.size() == clue_count,
            "board %d: every clue is done on the reference solution" % level_index)

        var blank: Array = Rules.blank(board)
        for pair in board["clues"]:
            var p: int = int(pair[0])
            expect(not Rules.clue_done(board, blank, p),
                "board %d clue %d is open on the blank board" % [level_index, p])
            for q in Rules.neighbors(p, side):
                if int(blank[q]) == 0:
                    expect(not Rules.clue_done(board, blank, p),
                        "board %d clue %d with unknown neighbour %d is not done" % [level_index, p, q])

        # Clearing any non-clue square can only close fewer clues, never more.
        var base: int = solved_done.size()
        var dropped: bool = false
        for p in range(answer.size()):
            if int(blank[p]) != 0 or int(answer[p]) == 0:
                continue
            var damaged: Array = answer.duplicate()
            damaged[p] = 0
            var after: int = Rules.done_clues(board, damaged).size()
            expect(after <= base,
                "board %d: clearing square %d does not add done clues" % [level_index, p])
            if after < base:
                dropped = true
        expect(dropped, "board %d: clearing some square un-finishes a clue" % level_index)

        # A clue whose count is wrong must not read as done, even on a closed board.
        var wrong: Dictionary = board.duplicate(true)
        wrong["clues"][0][1] = int(wrong["clues"][0][1]) + 1
        expect(not Rules.clue_done(wrong, answer, int(wrong["clues"][0][0])),
            "board %d: a clue with the wrong count is not done" % level_index)

func _check_scene() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene loads for the clue check")
    if scene == null:
        return
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    var clues: Array = app.level["clues"]
    for pair in clues:
        var name_text: String = app.cells[int(pair[0])].accessibility_name
        expect(not name_text.ends_with(", done"), "open clue is not announced as done before play")
    var answer: Array = Factory.reference_solution(0)
    var blank: Array = Rules.blank(app.level)
    for p in range(answer.size()):
        if int(blank[p]) == 0:
            app._set_entry(p, int(answer[p]))
    expect(Rules.complete(app.level, app.state["entries"]), "scene solves the first board")
    for pair in clues:
        var name_text: String = app.cells[int(pair[0])].accessibility_name
        expect(name_text.contains("done"),
            "solved clue %d is announced as done" % int(pair[0]))
    expect(app.done_clues.size() == clues.size(), "scene tracks every finished clue")
    app.queue_free()
    await process_frame

func _clean() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
