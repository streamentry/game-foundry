extends SceneTree
## Big gardens, rules only: every generated board tiles exactly, is solved by deduction alone
## at its own level (so it has one solution), is the same for the same number, and does not
## repeat. A second, independent exhaustive search confirms the single solution on a sample.
const Solver = preload("res://scripts/big_solver.gd")
const Factory = preload("res://scripts/big_factory.gd")
const Hints = preload("res://scripts/big_hints.gd")
const PER_BUCKET: int = 12
const SEARCHED: int = 3
const NODE_LIMIT: int = 60000
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    _hand_made()
    _generated()
    print("Big gardens: checks=%d failures=%d" % [checks, failures])
    quit(0 if failures == 0 else 1)


## Small boards worked out by hand.
func _hand_made() -> void:
    var forced := {"rows": 2, "cols": 3, "clues": [[0, 0, 2], [0, 2, 4]]}
    var solved: Dictionary = Solver.solve(forced)
    expect(solved["solved"] and solved["rects"] == [[0, 0, 2, 1], [0, 1, 2, 2]], "a forced 2x3 board is solved")
    # Two equal dominoes in a 2x2 box can both stand or both lie: two answers, so no deduction.
    var two_ways := {"rows": 2, "cols": 2, "clues": [[0, 0, 2], [1, 1, 2]]}
    expect(not Solver.solve(two_ways)["solved"], "a board with two answers is never called solved")
    expect(_count(two_ways) == 2, "the independent search finds both answers")
    var impossible := {"rows": 2, "cols": 2, "clues": [[0, 0, 3], [1, 1, 1]]}
    expect(not Solver.solve(impossible)["solved"], "a board without an answer is not solved")
    expect(Solver.check_rect(forced, [0, 0, 2, 3]) != "", "two numbers in one rectangle are refused")
    expect(Solver.check_rect(forced, [0, 0, 1, 1]) != "", "a wrong area is refused")
    expect(Solver.check_rect(forced, [0, 0, 3, 1]) != "", "a rectangle outside the board is refused")
    expect(Solver.check_rect(forced, [0, 0, 2, 1]) == "", "a right rectangle is accepted")


func _generated() -> void:
    var seen: Dictionary = {}
    var slowest: int = 0
    for size in range(Factory.SIZES.size()):
        for level in range(Factory.LEVELS):
            var total: int = 0
            for number in range(1, PER_BUCKET + 1):
                var label: String = "%d/%d/%d" % [size, level, number]
                var before: int = Time.get_ticks_msec()
                var puzzle: Dictionary = Factory.make(size, level, number)
                var took: int = Time.get_ticks_msec() - before
                total += took
                slowest = maxi(slowest, took)
                expect(puzzle["rows"] == Factory.SIZES[size][0] and puzzle["cols"] == Factory.SIZES[size][1], label + " size")
                expect(Solver.tiles(puzzle, puzzle["solution"]), label + " solution covers every square once")
                var solved: Dictionary = Solver.solve(puzzle)
                expect(solved["solved"] and solved["rects"] == puzzle["solution"], label + " deduction reaches the solution")
                expect(int(solved["hardest"]) == level + 1, label + " hardest rule %d matches its level" % solved["hardest"])
                var key: String = JSON.stringify(puzzle["clues"])
                expect(not seen.has(key), label + " is a new board")
                seen[key] = true
                _hinted(puzzle, label)
                if number <= SEARCHED:
                    expect(_count(puzzle) == 1, label + " has one answer by exhaustive search")
                if number == 1:
                    expect(JSON.stringify(Factory.make(size, level, number)) == JSON.stringify(puzzle), label + " is the same twice")
            print("bucket %d/%d average %d ms" % [size, level, total / PER_BUCKET])
    print("hints %d, needing several steps %d" % [_hints, _long_hints])
    print("slowest %d ms" % slowest)


## Plays a garden by hints. Each must circle the number whose rectangle it lays, and what it
## says must hold: checked here from the candidate lists, not from the hint's own work.
var _hints: int = 0
var _long_hints: int = 0
func _hinted(puzzle: Dictionary, label: String) -> void:
    var placed: Array = []
    var cols: int = puzzle["cols"]
    while placed.size() < puzzle["clues"].size():
        var hint: Dictionary = Hints.next_hint(puzzle, placed)
        var rect: Array = hint["rect"]
        _hints += 1
        if not (hint["kind"] == "reveal" and puzzle["solution"].has(rect) and not placed.has(rect)
                and Solver.covers(rect, int(hint["clue"]) / cols, int(hint["clue"]) % cols)):
            expect(false, label + " hint lays the rectangle of the number it circles")
            return
        var could: Array = Solver.position(puzzle, placed)["options"]
        if hint["text"].begins_with("Only the"):
            for cell in hint["cells"]:
                var reaching: int = could.filter(func(list: Array) -> bool:
                    return list.any(func(option: Array) -> bool: return Solver.covers(option[0], cell / cols, cell % cols))).size()
                expect(reaching == 1 and Solver.covers(rect, cell / cols, cell % cols), label + " one number reaches the marked square")
        elif hint["text"].begins_with("However"):
            expect(could.any(func(list: Array) -> bool:
                return list.size() > 1 and hint["cells"].all(func(cell: int) -> bool:
                    return list.all(func(option: Array) -> bool: return Solver.covers(option[0], cell / cols, cell % cols)))),
                label + " a number always covers the marked squares")
        elif hint["text"].begins_with("No single"):
            _long_hints += 1
        placed.append(rect)
    expect(true, label + " played by hints")


## Independent count of answers: always fills the first empty square, using no solver code.
var _nodes: int = 0
func _count(puzzle: Dictionary) -> int:
    var used: Array = []
    used.resize(int(puzzle["rows"]) * int(puzzle["cols"]))
    used.fill(false)
    _nodes = 0
    var found: int = _fill(puzzle, used)
    if _nodes > NODE_LIMIT:
        return -1
    return found


func _fill(puzzle: Dictionary, used: Array) -> int:
    _nodes += 1
    if _nodes > NODE_LIMIT:
        return 0
    var rows: int = puzzle["rows"]
    var cols: int = puzzle["cols"]
    var first: int = used.find(false)
    if first < 0:
        return 1
    var top: int = first / cols
    var left: int = first % cols
    var found: int = 0
    for height in range(1, rows - top + 1):
        for width in range(1, cols - left + 1):
            var inside: Array = puzzle["clues"].filter(func(clue: Array) -> bool:
                return clue[0] >= top and clue[0] < top + height and clue[1] >= left and clue[1] < left + width)
            if inside.size() != 1 or int(inside[0][2]) != height * width:
                continue
            var cells: Array = []
            for r in range(top, top + height):
                for c in range(left, left + width):
                    cells.append(r * cols + c)
            if cells.any(func(cell: int) -> bool: return used[cell]):
                continue
            for cell in cells:
                used[cell] = true
            found += _fill(puzzle, used)
            for cell in cells:
                used[cell] = false
            if found > 1 and rows > 2:
                return found
    return found
