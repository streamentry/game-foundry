extends SceneTree
## Specific conflict messages: conflict_detail agrees with conflict() and status() names the line.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const ClueMarks = preload("res://scripts/clue_marks.gd")
var checks: int = 0
var failures: int = 0
const SWAPS: Array = [[0, 1], [0, 4], [5, 6], [2, 14], [9, 12], [3, 7]]


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    for i in range(Factory.COUNT):
        var level: Dictionary = Factory.make(i)
        var solution: Array = Factory.reference_solution(i)
        expect(Rules.conflict_detail(level, solution).is_empty(), "board %d solved has no conflict detail" % i)
        expect(Rules.conflict(level, solution) == "", "board %d solved has no conflict" % i)
        for edge in ClueMarks.EDGES:
            for index in range(4):
                var clue: int = ClueMarks.edge_clue(level, edge, index)
                var matched: bool = bool(ClueMarks.matched(level, solution)["%s%d" % [edge, index]])
                expect(matched == (clue > 0), "board %d solved clue %s%d matched" % [i, edge, index])
        for pair in SWAPS:
            var entries: Array = solution.duplicate()
            var first: int = int(pair[0])
            var second: int = int(pair[1])
            var swap_value: int = int(entries[first])
            entries[first] = entries[second]
            entries[second] = swap_value
            var kind: String = Rules.conflict(level, entries)
            var detail: Dictionary = Rules.conflict_detail(level, entries)
            expect(str(detail.get("kind", "")) == kind,
                "board %d swap %s: detail kind %s agrees with conflict %s" % [i, str(pair), str(detail), kind])
            if kind == "":
                expect(detail.is_empty(), "board %d swap %s: no conflict means no detail" % [i, str(pair)])
            expect(not Rules.status(level, entries).is_empty(), "board %d swap %s has a status" % [i, str(pair)])

    var level0: Dictionary = Factory.make(0)
    var dup: Array = []
    dup.resize(16)
    dup.fill(0)
    dup[4] = 3
    dup[5] = 3
    expect(Rules.conflict_detail(level0, dup) == {"kind": "duplicate", "axis": "row", "line": 2, "height": 3},
        "row duplicate detail names row 2 and height 3")
    var row_text: String = Rules.status(level0, dup)
    expect(row_text.contains("Row 2") and row_text.contains("two"), "row duplicate sentence: %s" % row_text)
    expect(row_text.contains("3s") and row_text.contains("Each height appears once in a row."),
        "row duplicate sentence states the rule: %s" % row_text)

    var column_dup: Array = []
    column_dup.resize(16)
    column_dup.fill(0)
    column_dup[1] = 2
    column_dup[5] = 2
    var column_text: String = Rules.status(level0, column_dup)
    expect(column_text.contains("Column 2") and column_text.contains("two") and column_text.contains("column"),
        "column duplicate sentence: %s" % column_text)

    var clue_side: int = -1
    var clue_line: int = -1
    var clue_value: int = 0
    for i in range(Factory.COUNT):
        var level: Dictionary = Factory.make(i)
        for row in range(4):
            if int(level["side"][2][row]) > 0:
                clue_side = i
                clue_line = row
                clue_value = int(level["side"][2][row])
                break
        if clue_side >= 0:
            break
    expect(clue_side >= 0, "some board has a left clue to test a wrong clue")
    if clue_side >= 0:
        var level: Dictionary = Factory.make(clue_side)
        var wrong: Array = [1, 2, 3, 4] if clue_value != 4 else [4, 3, 2, 1]
        var shown: int = Rules.visible_heights(wrong)
        var entries: Array = []
        entries.resize(16)
        entries.fill(0)
        for col in range(4):
            entries[clue_line * 4 + col] = wrong[col]
        expect(Rules.conflict_detail(level, entries) == {"kind": "clue", "axis": "row", "line": clue_line + 1,
            "edge": "left", "shown": shown, "clue": clue_value}, "wrong clue detail names the edge and counts")
        var text: String = Rules.status(level, entries)
        expect(text.contains("shows") and text.contains(str(clue_value)), "wrong clue sentence: %s" % text)
        expect(text.contains("Row %d" % (clue_line + 1)) and text.contains("from the left"),
            "wrong clue sentence names row and edge: %s" % text)

    print("rule messages: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
