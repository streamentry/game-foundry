extends SceneTree
## Nurikabe Bay conflict marks: conflict_cells names exactly the squares behind the
## status_code conflict, and the board marks them with "!" and an accessible note.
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
        push_error("conflict test watchdog")
        quit(1))
    call_deferred("_run")


func _clean() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _is_conflict_code(code: String) -> bool:
    return code in ["block", "touching", "too_big"]


## Pure check: conflict cells match the expected list, and are non-empty exactly
## when status_code reports a rule-breaking conflict.
func _check_pure(label: String, level: Dictionary, entries: Array, expected: Array) -> void:
    var code: String = Rules.status_code(level, entries)
    var cells: Array = Rules.conflict_cells(level, entries)
    expect(cells == expected, "%s: conflict cells are %s, expected %s" % [label, str(cells), str(expected)])
    expect((not cells.is_empty()) == _is_conflict_code(code),
        "%s: conflict cells non-empty iff status is a conflict (status %s)" % [label, code])


func _pure_checks() -> void:
    var four: Dictionary = {"size": 4, "clues": [[0, 2], [2, 2]], "name": "t"}
    # A 2x2 all-sea block in the middle of the board.
    var block: Array = Rules.blank(four)
    for i in [5, 6, 9, 10]:
        block[i] = 1
    _check_pure("2x2 sea block", four, block, [5, 6, 9, 10])

    # Two clued islands joined by an edge: the whole land group is named.
    var touching: Array = Rules.blank(four)
    touching[1] = 2
    _check_pure("touching islands", four, touching, [0, 1, 2])

    # An island with clue 2 grown to 3 cells.
    var too_big: Dictionary = {"size": 4, "clues": [[0, 1], [15, 2]], "name": "t"}
    var big: Array = Rules.blank(too_big)
    big[13] = 2
    big[14] = 2
    _check_pure("island too big", too_big, big, [13, 14, 15])

    # Blank and solved boards have no conflict.
    _check_pure("blank board", four, Rules.blank(four), [])
    var fixture: Dictionary = Factory.make(0)
    _check_pure("solved board", fixture, Factory.reference_solution(0), [])


## Scene check: marks appear on the block, nothing else is marked, and one Undo removes them.
func _scene_checks(scene: Node) -> void:
    var clues: Dictionary = Rules.clues_by_cell(scene.level)
    var side: int = int(scene.side)
    var block: Array = []
    for row in range(side - 1):
        for col in range(side - 1):
            var ids: Array = [row * side + col, row * side + col + 1,
                (row + 1) * side + col, (row + 1) * side + col + 1]
            var free: bool = true
            for id in ids:
                if clues.has(id):
                    free = false
            if free and block.is_empty():
                block = ids
    expect(block.size() == 4, "bay has a 2x2 block of non-clue squares")
    if block.size() != 4:
        return
    for id in block:
        scene._set_entry(id, 1)

    for id in block:
        var item: Button = scene.cells[id]
        expect(str(item.text).ends_with("!"), "block square %d shows a '!' mark" % id)
        expect(str(item.accessibility_name).contains("breaks a rule"),
            "block square %d is announced as breaking a rule" % id)
    for id in range(side * side):
        if block.has(id):
            continue
        expect(not str(scene.cells[id].text).contains("!"), "square %d without a conflict has no mark" % id)

    scene._undo()
    var any_mark: bool = false
    for id in range(side * side):
        if str(scene.cells[id].text).contains("!"):
            any_mark = true
    expect(not any_mark, "one Undo removes every conflict mark")


func _run() -> void:
    _clean()
    _pure_checks()
    var scene: Node = load("res://scenes/main.tscn").instantiate()
    root.add_child(scene)
    for i in range(4):
        await process_frame
    _scene_checks(scene)

    scene.queue_free()
    await process_frame
    _clean()
    print("conflict checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
