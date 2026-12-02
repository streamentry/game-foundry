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

func _cleanup() -> void:
    for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.FILE_PATH + ".bak",
            "user://daily_board.json", "user://settings.json", "user://hints.json",
            "user://daily.json", "user://milestones.json"]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

## Cell holding number n in a full entries array, or -1.
func _pos(entries: Array, n: int) -> int:
    for i in range(entries.size()):
        if int(entries[i]) == n:
            return i
    return -1

## Independent touch test (Chebyshev distance of 1, not the same cell).
func _touch(a: int, b: int, size: int) -> bool:
    if a == b:
        return false
    var dr: int = absi(int(a / size) - int(b / size))
    var dc: int = absi(a % size - b % size)
    return dr <= 1 and dc <= 1

## Expected links on a board, computed independently with a plain loop.
func _expected_links(entries: Array, size: int) -> Array:
    var total: int = size * size
    var out: Array = []
    for n in range(1, total):
        var a: int = _pos(entries, n)
        var b: int = _pos(entries, n + 1)
        if a >= 0 and b >= 0 and _touch(a, b, size):
            out.append([a, b])
    return out

func _initialize() -> void:
    _cleanup()
    call_deferred("_run")

func _run() -> void:
    var board: Dictionary = Factory.make(0)
    var size: int = Rules.side(board)
    var total: int = Rules.cell_count(board)
    var answer: Array = Factory.reference_solution(0)

    # Full solution: N-1 links, each one the ascending pair of touching cells.
    var full: Array = Rules.links(board, answer)
    expect(full.size() == total - 1, "solved board gives N-1 trail stones")
    var in_order: bool = true
    for k in range(full.size()):
        var pair: Array = full[k]
        if pair != [_pos(answer, k + 1), _pos(answer, k + 2)]:
            in_order = false
        if not Rules.adjacent(int(pair[0]), int(pair[1]), size):
            in_order = false
    expect(in_order, "solved links are ordered by number and each pair touches")

    # Blank board: only consecutive clues that touch.
    var blank: Array = Rules.blank(board)
    expect(Rules.links(board, blank) == _expected_links(blank, size),
        "blank board links only touching consecutive clues")

    # Duplicate: a second copy of a given number links to nothing.
    var given_number: int = int(board["givens"][0][0])
    var given_cell: int = int(board["givens"][0][1])
    var copy_cell: int = blank.find(0)
    var dup: Array = blank.duplicate()
    dup[copy_cell] = given_number
    for pair in Rules.links(board, dup):
        var touches_number: bool = (given_cell in pair) or (copy_cell in pair)
        expect(not touches_number, "a repeated number has no trail stone on either copy")

    # Two consecutive numbers far apart: no link.
    var far: Array = []
    far.resize(total)
    far.fill(0)
    far[0] = 1
    far[total - 1] = 2
    expect(Rules.links(board, far).is_empty(), "non-touching consecutive numbers give no link")

    # Touching neighbours, orthogonal and diagonal, give exactly one link.
    var near: Array = []
    near.resize(total)
    near.fill(0)
    near[0] = 1
    near[size + 1] = 2
    expect(Rules.links(board, near) == [[0, size + 1]], "diagonal touch gives one link")
    expect(Rules.links(board, []).is_empty(), "empty entries give no links")

    # Scene: the overlay ignores input and its count matches the pure rules.
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "Godot project main scene loads")
    if source == null:
        _finish()
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame
    await process_frame
    expect(app.trail_layer.mouse_filter == Control.MOUSE_FILTER_IGNORE,
        "trail overlay never takes taps")
    expect(app.trail_stone_count() == Rules.links(app.level, app.state["entries"]).size(),
        "scene stone count matches the pure links")
    expect(app.trail_stone_count() == Rules.links(app.level, Rules.blank(app.level)).size(),
        "a blank board shows only the links between its clues")
    for i in range(total):
        if int(Rules.blank(app.level)[i]) == 0:
            app._select(i)
            app._enter(int(answer[i]))
    await process_frame
    expect(Rules.complete(app.level, app.state["entries"]), "scene board solves")
    expect(app.trail_stone_count() == 15, "solved board shows 15 trail stones")
    expect(app.trail_layer.custom_minimum_size == app.grid.get_combined_minimum_size(),
        "trail overlay matches the grid size")
    app.queue_free()
    await process_frame
    _cleanup()
    _finish()

func _finish() -> void:
    _cleanup()
    print("Trail links: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
