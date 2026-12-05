extends SceneTree
## Shikaku Garden rejection messages are specific and calm: a rectangle with no number,
## with two numbers, or with the wrong area each names the numbers involved. Fixtures are
## found by scanning board 0 (not hard-coded), the legal solution returns "", and the
## out-of-board and overlap messages are unchanged.

const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rectangle_rules.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _initialize() -> void:
    var watchdog := create_timer(60.0)
    watchdog.timeout.connect(func() -> void:
        push_error("rule message watchdog")
        quit(1))
    call_deferred("_run")


## Number of clues whose cell lies inside rect, computed directly from the board data.
func _clue_hits(puzzle: Dictionary, rect: Array) -> Array:
    var hits: Array = []
    for clue in puzzle["clues"]:
        var r: int = clue[0]
        var c: int = clue[1]
        if r >= rect[0] and r < rect[0] + rect[2] and c >= rect[1] and c < rect[1] + rect[3]:
            hits.append(clue)
    return hits


func _run() -> void:
    var puzzle: Dictionary = Factory.make(0)
    var n: int = puzzle["size"]
    var solution: Array = Factory.solution(0)

    var zero_rect: Array = []
    var two_rect: Array = []
    var two_count: int = 0
    var wrong_rect: Array = []
    var wrong_area: int = 0
    var wrong_number: int = 0
    for row in range(n):
        for col in range(n):
            for height in range(1, n + 1):
                for width in range(1, n + 1):
                    if row + height > n or col + width > n:
                        continue
                    var rect: Array = [row, col, height, width]
                    var hits: Array = _clue_hits(puzzle, rect)
                    if hits.is_empty() and zero_rect.is_empty():
                        zero_rect = rect
                    elif hits.size() >= 2 and two_rect.is_empty():
                        two_rect = rect
                        two_count = hits.size()
                    elif hits.size() == 1 and wrong_rect.is_empty() \
                            and height * width != int(hits[0][2]):
                        wrong_rect = rect
                        wrong_area = height * width
                        wrong_number = int(hits[0][2])

    # Fixtures must exist, otherwise the message checks below would prove nothing.
    expect(not zero_rect.is_empty(), "scan found a rectangle with zero numbers on board 0")
    expect(not two_rect.is_empty(), "scan found a rectangle with two numbers on board 0")
    expect(not wrong_rect.is_empty(), "scan found a one-number rectangle with the wrong area on board 0")

    if not zero_rect.is_empty():
        var message: String = Rules.valid_rectangle(puzzle, [], zero_rect)
        var expected: String = Rules._t("That rectangle has no number in it. Each one needs exactly one.")
        expect(message == expected, "zero-number rectangle gives the specific message, got: " + message)

    if not two_rect.is_empty():
        var message: String = Rules.valid_rectangle(puzzle, [], two_rect)
        var expected: String = Rules._t("That rectangle holds %d numbers. Each one needs exactly one.") % two_count
        expect(message == expected, "two-number rectangle gives the specific message, got: " + message)
        expect(message.contains(str(two_count)), "two-number message names the count %d" % two_count)

    if not wrong_rect.is_empty():
        var message: String = Rules.valid_rectangle(puzzle, [], wrong_rect)
        var expected: String = Rules._t("That rectangle covers %d squares, but its number is %d.") \
            % [wrong_area, wrong_number]
        expect(message == expected, "wrong-area rectangle gives the specific message, got: " + message)
        expect(message.contains(str(wrong_area)) and message.contains(str(wrong_number)),
            "wrong-area message names %d squares and number %d" % [wrong_area, wrong_number])

    # Every solution rectangle is legal in order.
    expect(not solution.is_empty(), "board 0 has a solution")
    for i in range(solution.size()):
        var placed: Array = solution.slice(0, i)
        expect(Rules.valid_rectangle(puzzle, placed, solution[i]) == "",
            "solution rectangle %d is legal" % i)

    # Out-of-board and overlap messages are unchanged and non-empty.
    var outside: String = Rules.valid_rectangle(puzzle, [], [0, 0, n + 1, 1])
    expect(outside == Rules._t("That rectangle does not fit the board."),
        "out-of-board message unchanged, got: " + outside)
    var overlap: String = Rules.valid_rectangle(puzzle, [solution[0]], solution[0])
    expect(overlap == Rules._t("That area overlaps a rectangle. Undo or choose another."),
        "overlap message unchanged, got: " + overlap)

    print("rule messages checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
