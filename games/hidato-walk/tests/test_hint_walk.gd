extends SceneTree
## Hint walk on every board: from a blank board, reveals alone finish each of the
## boards, every reveal fills an empty square with its solution number, the nudge
## area contains the revealed square, a wrong number is flagged first at each board
## size, and a finished board reports no further hint. Pure: no scene, no file IO.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    _run()
    print("test_hint_walk: %d checks, %d failures, boards=%d" % [checks, failures, Factory.COUNT])
    quit(1 if failures > 0 else 0)


func _run() -> void:
    var first_of_size: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: int = index + 1
        var level: Dictionary = Factory.make(index)
        var solution: Array = Factory.reference_solution(index)
        var size: int = Rules.side(level)
        if not first_of_size.has(size):
            first_of_size[size] = index
        var entries: Array = Rules.blank(level)
        var budget: int = 0
        for value in entries:
            if int(value) == 0:
                budget += 1
        var reveals: int = 0
        for step in range(budget + 1):
            if Rules.complete(level, entries):
                break
            var hint: Dictionary = Hints.next_hint(level, entries, solution)
            expect(hint["kind"] == "reveal", "board %d: hint %d is a reveal (got %s)" % [board, step + 1, hint["kind"]])
            if hint["kind"] != "reveal" or hint["cells"].is_empty():
                break
            var cell: int = int(hint["cells"][0])
            var value: int = int(hint["value"])
            expect(int(entries[cell]) == 0, "board %d: revealed square %d is empty" % [board, cell])
            expect(value == int(solution[cell]), "board %d: revealed %d matches the solution at square %d" % [board, value, cell])
            expect(hint["area"].has(cell), "board %d: nudge area contains revealed square %d" % [board, cell])
            entries[cell] = value
            reveals += 1
        expect(Rules.complete(level, entries), "board %d: reveals alone complete it" % board)
        expect(reveals == budget, "board %d: one reveal per empty square (%d of %d)" % [board, reveals, budget])
        expect(Hints.next_hint(level, entries, solution)["kind"] == "none",
            "board %d: a finished board gives no further hint" % board)

    # A wrong number is flagged before any reveal, once per board size.
    for size in [4, 5, 6]:
        if not first_of_size.has(size):
            expect(false, "a board of size %d exists" % size)
            continue
        var index: int = int(first_of_size[size])
        var board: int = index + 1
        var level: Dictionary = Factory.make(index)
        var solution: Array = Factory.reference_solution(index)
        var total: int = Rules.cell_count(level)
        var given_numbers: Dictionary = {}
        for clue in level["givens"]:
            given_numbers[int(clue[0])] = true
        var entries: Array = Rules.blank(level)
        var cell: int = entries.find(0)
        var wrong: int = -1
        for candidate in range(1, total + 1):
            if candidate != int(solution[cell]) and not given_numbers.has(candidate):
                wrong = candidate
                break
        expect(wrong > 0, "board %d (size %d): a wrong number is available" % [board, size])
        if wrong <= 0:
            continue
        entries[cell] = wrong
        var hint: Dictionary = Hints.next_hint(level, entries, solution)
        expect(hint["kind"] == "mistake" and hint["cells"] == [cell],
            "board %d (size %d): a wrong number at square %d is flagged first" % [board, size, cell])
