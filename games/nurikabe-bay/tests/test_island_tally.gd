extends SceneTree
## Nurikabe Bay island tally: the progress line counts finished islands, a finished
## fixed island says so in its accessibility name, and Restart and Undo keep the count honest.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Factory = preload("res://scripts/level_factory.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(120.0)
    watchdog.timeout.connect(func() -> void:
        push_error("island tally test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _tally_text(finished: int, total: int) -> String:
    return "%d of %d islands finished" % [finished, total]


func _run() -> void:
    _clean()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame

    var clues: Dictionary = Rules.clues_by_cell(scene.level)
    var total: int = clues.size()
    var start_finished: int = Rules.sized_islands(scene.level, scene.state["entries"]).size()
    var start_text: String = _tally_text(start_finished, total)

    # A fresh board: the tally shows the start count, which only a clue of 1 can raise.
    expect(str(scene.progress_label.text).contains(start_text),
        "fresh board shows the tally '%s', got '%s'" % [start_text, scene.progress_label.text])
    expect(str(scene.progress_label.text).contains("squares classified"),
        "the squares-classified count stays in the progress line")

    # Fill the reference solution cell by cell; every clue cell must end up finished.
    var reference: Array = Factory.reference_solution(0)
    for id in range(scene.side * scene.side):
        if clues.has(id):
            continue
        if int(scene.state["entries"][id]) != int(reference[id]):
            scene._set_entry(id, int(reference[id]))
    var solved_text: String = _tally_text(total, total)
    expect(Rules.complete(scene.level, scene.state["entries"]), "the reference solution completes bay 1")
    expect(str(scene.progress_label.text).contains(solved_text),
        "solved board shows '%s', got '%s'" % [solved_text, scene.progress_label.text])
    for id in clues:
        var name: String = str(scene.cells[id].accessibility_name)
        expect(name.contains("finished"),
            "clue cell %d names itself finished, got '%s'" % [id, name])

    # Restart clears the board, so the tally drops back to the start count.
    scene._restart()
    expect(str(scene.progress_label.text).contains(start_text),
        "Restart drops the tally back to '%s', got '%s'" % [start_text, scene.progress_label.text])

    # Undo brings the solved board back, so the tally returns to N of N.
    scene._undo()
    expect(str(scene.progress_label.text).contains(solved_text),
        "Undo after Restart restores '%s', got '%s'" % [solved_text, scene.progress_label.text])

    scene.queue_free()
    await process_frame
    _clean()
    print("island tally checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
