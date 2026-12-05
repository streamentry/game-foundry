extends SceneTree
## Named conflicts: the status line says exactly which row, column or bar is broken.
## Each of the four kinds is checked against hand-built entries on level 0, every authored
## solution is conflict-free, and a seeded fuzz agrees with Rules.conflicting().
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Conflict = preload("res://scripts/conflict.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _empty() -> Array:
    var out: Array = []
    out.resize(16)
    out.fill(0)
    return out


func _with(cells: Dictionary) -> Array:
    var out: Array = _empty()
    for k in cells:
        out[int(k)] = int(cells[k])
    return out


func _expect_conflict(level: Dictionary, entries: Array, kind: String, cells: Array, text: String, label: String) -> void:
    var found: Dictionary = Conflict.first(level, entries)
    expect(not found.is_empty(), label + ": a conflict is found")
    if found.is_empty():
        return
    expect(String(found["kind"]) == kind, "%s: kind %s (got %s)" % [label, kind, found["kind"]])
    expect(Array(found["cells"]) == cells, "%s: cells %s (got %s)" % [label, str(cells), str(found["cells"])])
    expect(String(found["text"]) == text, "%s: text '%s' (got '%s')" % [label, text, found["text"]])
    expect(not Rules.complete(level, entries), label + ": board is not complete")
    expect(Rules.conflicting(level, entries), label + ": Rules agrees it conflicts")


func _initialize() -> void:
    var level: Dictionary = Factory.make(0)

    # Empty and partial-but-legal boards never conflict.
    expect(Conflict.first(level, _empty()).is_empty(), "empty board has no conflict")
    expect(Conflict.first(level, _with({0: 1})).is_empty(), "single entry has no conflict")

    # row_repeat: two 3s in row 2 (cells 4 and 6).
    _expect_conflict(level, _with({4: 3, 6: 3}), "row_repeat", [4, 6],
        "Row 2 has two 3s.", "row repeat")

    # column_repeat: two 2s in column 2 (cells 1 and 13).
    _expect_conflict(level, _with({1: 2, 13: 2}), "column_repeat", [1, 13],
        "Column 2 has two 2s.", "column repeat")

    # needs_one: marked horizontal edge 4-5 (row 2, columns 1 and 2) with values 1 and 4.
    _expect_conflict(level, _with({4: 1, 5: 4}), "needs_one", [4, 5],
        "Row 2, columns 1 and 2 have a bar, so they must differ by one. 1 and 4 do not.",
        "needs_one horizontal")

    # needs_one vertical: marked edge 1-5 (column 2, rows 1 and 2) with values 1 and 4.
    _expect_conflict(level, _with({1: 1, 5: 4}), "needs_one", [1, 5],
        "Column 2, rows 1 and 2 have a bar, so they must differ by one. 1 and 4 do not.",
        "needs_one vertical")

    # no_bar horizontal: unmarked edge 5-6 (row 2, columns 2 and 3) with values 2 and 3.
    _expect_conflict(level, _with({5: 2, 6: 3}), "no_bar", [5, 6],
        "Row 2, columns 2 and 3 have no bar, so they must not differ by one. 2 and 3 do.",
        "no_bar horizontal")

    # no_bar vertical: unmarked edge 2-6 (column 3, rows 1 and 2) with values 1 and 2.
    _expect_conflict(level, _with({2: 1, 6: 2}), "no_bar", [2, 6],
        "Column 3, rows 1 and 2 have no bar, so they must not differ by one. 1 and 2 do.",
        "no_bar vertical")

    # Every authored solution is complete and conflict-free.
    for index in range(Factory.COUNT):
        var puzzle: Dictionary = Factory.make(index)
        var answer: Array = Factory.reference_solution(index)
        expect(Conflict.first(puzzle, answer).is_empty(), "board %d reference solution has no conflict" % index)

    # Deterministic fuzz against Rules.conflicting().
    var rng := RandomNumberGenerator.new()
    rng.seed = 2026
    var conflicting_seen: int = 0
    var clean_partial_seen: int = 0
    for trial in range(500):
        var puzzle: Dictionary = Factory.make(rng.randi_range(0, Factory.COUNT - 1))
        var entries: Array = Rules.blank(puzzle)
        var givens: Dictionary = Rules.givens(puzzle)
        for p in range(16):
            if not givens.has(p):
                entries[p] = rng.randi_range(0, 4)
        var has_conflict: bool = not Conflict.first(puzzle, entries).is_empty()
        expect(has_conflict == Rules.conflicting(puzzle, entries), "fuzz trial %d agrees with Rules.conflicting" % trial)
        if has_conflict:
            conflicting_seen += 1

    # Near-solved boards: the authored answer with a few cells rewritten at random.
    for trial in range(500):
        var index: int = rng.randi_range(0, Factory.COUNT - 1)
        var puzzle: Dictionary = Factory.make(index)
        var entries: Array = Factory.reference_solution(index)
        var givens: Dictionary = Rules.givens(puzzle)
        for _k in range(rng.randi_range(1, 3)):
            var p: int = rng.randi_range(0, 15)
            if not givens.has(p):
                entries[p] = rng.randi_range(0, 4)
        var has_conflict: bool = not Conflict.first(puzzle, entries).is_empty()
        expect(has_conflict == Rules.conflicting(puzzle, entries), "near-solved trial %d agrees with Rules.conflicting" % trial)
        if not has_conflict and not Rules.complete(puzzle, entries):
            clean_partial_seen += 1

    expect(conflicting_seen > 0, "fuzz produced conflicting boards")
    expect(clean_partial_seen > 0, "near-solved fuzz produced conflict-free partial boards")

    print("test_conflict: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
