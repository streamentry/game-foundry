extends SceneTree
const DailyBoard = preload("res://scripts/daily_board.gd")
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
    call_deferred("_run")

func _zeros() -> Array:
    var out: Array = []
    out.resize(16)
    out.fill(0)
    return out

func _run() -> void:
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var level: Dictionary = Factory.make(0)

    # Every board: the reference solution and the blank board have no clash cells.
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        expect(Rules.conflict_cells(board, Factory.reference_solution(index)).is_empty(),
            "board %d reference solution has no clash cells" % index)
        expect(Rules.conflict_cells(board, Rules.blank(board)).is_empty(),
            "board %d blank board has no clash cells" % index)

    # Duplicate digit in one room: both cells are returned.
    var room: Array = level["rooms"][0]
    var a: int = int(room[0])
    var b: int = int(room[1])
    var entries: Array = _zeros()
    entries[a] = 1
    entries[b] = 1
    var expected: Array = [min(a, b), max(a, b)]
    expect(Rules.conflict_cells(level, entries) == expected,
        "duplicate digit in a room marks both cells")

    # Too-close equal pair in a row (distance 2 <= k = 2): both cells are returned.
    entries = _zeros()
    entries[0] = 2
    entries[2] = 2
    expect(Rules.conflict_cells(level, entries) == [0, 2],
        "too-close equal pair in a row marks both cells")

    # Legal far pair (distance 3 > k = 1) in different rooms: not returned.
    var far_found: bool = false
    for p in range(16):
        for q in range(p + 1, 16):
            if int(p / 4) != int(q / 4) or int(Rules.room_map(level)[p]) == int(Rules.room_map(level)[q]):
                continue
            if absi(p % 4 - q % 4) <= 1:
                continue
            entries = _zeros()
            entries[p] = 1
            entries[q] = 1
            if not far_found:
                far_found = true
                expect(Rules.conflict_cells(level, entries).is_empty(),
                    "legal far pair is not returned")
    expect(far_found, "a legal far pair exists on board 0")

    # Three equal digits in a row: sorted and unique output.
    entries = _zeros()
    entries[2] = 1
    entries[0] = 1
    entries[1] = 1
    var sorted_cells: Array = Rules.conflict_cells(level, entries)
    expect(sorted_cells == [0, 1, 2], "result is sorted and unique")

    # Equivalence with conflicts() over 500 deterministic pseudo-random entry arrays.
    var rng := RandomNumberGenerator.new()
    rng.seed = 1805
    var clean_count: int = 0
    var clash_count: int = 0
    var givens: Dictionary = Rules.givens(level)
    for trial in range(500):
        entries = Rules.blank(level)
        for p in range(16):
            if givens.has(p):
                continue
            entries[p] = 0 if rng.randf() < 0.75 else rng.randi_range(1, 4)
        var clash: bool = Rules.conflicts(level, entries)
        var cells: Array = Rules.conflict_cells(level, entries)
        expect(clash == (not cells.is_empty()),
            "conflicts() agrees with conflict_cells() on random trial %d" % trial)
        if clash:
            clash_count += 1
        else:
            clean_count += 1
    expect(clean_count > 0 and clash_count > 0, "random trials cover clean and clashing boards")

    # Scene check: clash marks appear on the real board and clear on undo.
    var scene: PackedScene = load("res://scenes/main.tscn")
    expect(scene != null, "main scene loads for clash marks")
    if scene == null:
        quit(1)
        return
    var app = scene.instantiate()
    root.add_child(app)
    await process_frame
    app.motion.reduced_motion = true
    var blank: Array = Rules.blank(app.level)
    var pair: Array = []
    for region in app.level["rooms"]:
        var open: Array = []
        for cell in region:
            if int(blank[int(cell)]) == 0:
                open.append(int(cell))
        if open.size() >= 2:
            pair = open.slice(0, 2)
            break
    expect(pair.size() == 2, "a room has two editable squares")
    if pair.size() == 2:
        app._tap(pair[0])
        app._enter(1)
        app._tap(pair[1])
        app._enter(1)
        await process_frame
        for cell in pair:
            var item = app.cells[cell]
            expect(item.text.begins_with("!"), "clashing cell %d shows the ! mark" % cell)
            expect(item.accessibility_name.contains("clash"), "clashing cell %d is announced as clash" % cell)
        app._undo()
        await process_frame
        for cell in pair:
            var item = app.cells[cell]
            expect(not item.text.begins_with("!"), "undo clears the ! mark on cell %d" % cell)
            expect(not item.accessibility_name.contains("clash"), "undo clears the clash name on cell %d" % cell)
    app.queue_free()
    await process_frame
    DailyBoard.clear_all()
    if FileAccess.file_exists(Progress.FILE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))

    print("Conflict cells: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
