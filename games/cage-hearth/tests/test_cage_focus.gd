extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const INK = Color("#4A1E14")
const INK_MUTED = Color("#7A5246")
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
    await _check_scene()
    print("CageFocus: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)

func _border_color(cell: Button) -> Color:
    var box: StyleBoxFlat = cell.get_theme_stylebox("normal")
    return box.border_color

## Fill and per-side border widths of a square: a cage mate must keep both.
func _look(cell: Button) -> Array:
    var box: StyleBoxFlat = cell.get_theme_stylebox("normal")
    return [box.bg_color, box.border_width_top, box.border_width_right,
        box.border_width_bottom, box.border_width_left]

## First square in the list that the player can select (one without a fixed clue).
func _open_square(level: Dictionary, ids: Array) -> int:
    var blank: Array = Rules.blank(level)
    for id in ids:
        if int(blank[int(id)]) == 0:
            return int(id)
    return -1

func _outside(inside: Array) -> Array:
    var out: Array = []
    for id in range(16):
        if not inside.has(id):
            out.append(id)
    return out

func _finish(app) -> void:
    app.queue_free()
    await process_frame
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

func _check_scene() -> void:
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "main scene loads for the cage focus check")
    if source == null:
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame
    await process_frame

    var level: Dictionary = app.level
    var cages: Array = level["cages"]
    var cage: Dictionary = cages[0]
    var inside: Array = cage["cells"]
    expect(inside.size() >= 2, "board 0 first cage has 2 or more squares")
    var inside_square: int = _open_square(level, inside)
    var outside_square: int = _open_square(level, _outside(inside))
    expect(inside_square >= 0, "first cage has a square the player can select")
    expect(outside_square >= 0, "a square outside the first cage can be selected")
    if inside_square < 0 or outside_square < 0:
        await _finish(app)
        return

    # Baseline: a square from another cage is selected, so no square of the first cage is a mate.
    app._select(outside_square)
    var before: Dictionary = {}
    for id in inside:
        before[int(id)] = _look(app.cells[int(id)])
        expect(_border_color(app.cells[int(id)]) == INK_MUTED,
            "square %d of the first cage uses ink_muted when another cage is selected" % int(id))

    # Select a square inside the first cage: its cage mates switch to full ink.
    app._select(inside_square)
    for id in range(16):
        var cell: Button = app.cells[id]
        var spoken: String = cell.accessibility_description
        if id == inside_square:
            expect(_border_color(cell) == INK, "selected square %d border uses ink" % id)
            expect(not spoken.contains("in the selected cage"),
                "selected square %d is not announced as a cage mate" % id)
        elif inside.has(id):
            expect(_border_color(cell) == Color("#4A1E14"),
                "cage mate %d border uses full ink" % id)
            expect(spoken.contains("in the selected cage"),
                "cage mate %d is announced as in the selected cage" % id)
            expect(_look(cell) == before[id],
                "cage mate %d keeps its edge widths and fill" % id)
        else:
            expect(_border_color(cell) == Color("#7A5246"),
                "square %d outside the selected cage keeps ink_muted" % id)
            expect(not spoken.contains("in the selected cage"),
                "square %d outside the cage is not announced as a cage mate" % id)

    # Fill the cage with the reference digits: every square now says it is met.
    var reference: Array = Factory.reference_solution(0)
    var blank: Array = Rules.blank(level)
    for id in inside:
        if int(blank[int(id)]) == 0:
            app._select(int(id))
            app._enter(int(reference[int(id)]))
    expect(Rules.cage_done(cage, app.state["entries"]), "reference digits meet the first cage clue")
    for id in inside:
        expect(app.cells[int(id)].accessibility_description.contains(", met"),
            "square %d of the met cage is announced as met" % int(id))

    # Select a square in another cage: the first cage goes back to ink_muted.
    app._select(outside_square)
    for id in inside:
        var cell: Button = app.cells[int(id)]
        expect(_border_color(cell) == INK_MUTED,
            "square %d of the first cage returns to ink_muted after selection moves away" % int(id))
        expect(not cell.accessibility_description.contains("in the selected cage"),
            "square %d is no longer announced as a cage mate" % int(id))
        expect(cell.accessibility_description.contains(", met"),
            "square %d stays announced as met" % int(id))

    await _finish(app)
