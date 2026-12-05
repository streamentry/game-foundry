extends SceneTree
## The selected-square sentence names each on-board neighbour as a bar (differ by one) or
## no bar (must not), in left, right, above, below order. Expected strings are hand-computed
## from small fixtures; a sweep over all authored boards checks the shared rules.
const Factory = preload("res://scripts/level_factory.gd")
const NeighboursText = preload("res://scripts/neighbours_text.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _check(level: Dictionary, cell: int, want: String, label: String) -> void:
    var got: String = NeighboursText.sentence(level, cell)
    expect(got == want, "%s: '%s' (got '%s')" % [label, want, got])


func _initialize() -> void:
    # Fixture A: bars 5-6 and 6-10.
    var level_a: Dictionary = {"size": 4, "dots": [[5, 6], [6, 10]], "givens": [[0, 1]]}
    # Corner cell 0: right and below, both without a bar.
    _check(level_a, 0, "Row 1, column 1. No bar to the right or below: not by one.", "corner without bars")
    # Centre cell 6: bars to the left and below, no bar to the right or above.
    _check(level_a, 6, "Row 2, column 3. Bar to the left and below: differ by one. No bar to the right or above: not by one.", "centre with two bars")
    # Edge cell 10: bar above, no bar to the left, right or below (three no-bar neighbours).
    _check(level_a, 10, "Row 3, column 3. Bar above: differ by one. No bar to the left, to the right or below: not by one.", "edge with one bar and three plain")

    # Fixture B: a single bar to the right of cell 6; cell 6 has three no-bar neighbours.
    var level_b: Dictionary = {"size": 4, "dots": [[6, 7]], "givens": []}
    _check(level_b, 6, "Row 2, column 3. Bar to the right: differ by one. No bar to the left, above or below: not by one.", "three no-bar neighbours")

    # Fixture C: all four bars around cell 5, so no "No bar" part.
    var level_c: Dictionary = {"size": 4, "dots": [[4, 5], [5, 6], [1, 5], [5, 9]], "givens": []}
    _check(level_c, 5, "Row 2, column 2. Bar to the left, to the right, above and below: differ by one.", "all four bars")

    # Fixture D: left-edge cell 4 with a bar to the right and no bar above or below.
    var level_d: Dictionary = {"size": 4, "dots": [[4, 5]], "givens": []}
    _check(level_d, 4, "Row 2, column 1. Bar to the right: differ by one. No bar above or below: not by one.", "left edge with bar")

    # Every authored board, every cell: the sentence is bar-only wording, starts with the
    # position, and has one direction phrase per on-board neighbour.
    var phrases: Array = ["to the left", "to the right", "above", "below"]
    for index in range(Factory.COUNT):
        var level: Dictionary = Factory.make(index)
        for cell in range(16):
            var text: String = NeighboursText.sentence(level, cell)
            var label: String = "board %d cell %d" % [index, cell]
            expect(not text.to_lower().contains("dot"), label + ": no 'dot' wording")
            expect(text.begins_with("Row "), label + ": starts with 'Row '")
            var row: int = cell / 4
            var col: int = cell % 4
            var on_board: int = int(col > 0) + int(col < 3) + int(row > 0) + int(row < 3)
            var phrase_count: int = 0
            for phrase in phrases:
                phrase_count += text.count(phrase)
            expect(phrase_count == on_board, "%s: %d direction phrases for %d neighbours (%s)" % [label, phrase_count, on_board, text])

    print("test_neighbours_text: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
