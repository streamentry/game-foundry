extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    var seen: Dictionary = {}
    for level_index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(level_index)
        expect(Rules.valid_level(board),"board %d has valid clue structure" % level_index)
        var count: int = Rules.count_solutions(board,2)
        expect(count == 1,"board %d has one unique valid solution, found %d" % [level_index,count])
        var answer: Array = Factory.reference_solution(level_index)
        expect(Rules.valid_entries(board,answer),"board %d fixture entries are valid" % level_index)
        expect(Rules.complete(board,answer),"board %d satisfies exact puzzle rules" % level_index)
        expect(not Rules.complete(board,Rules.blank(board)),"board %d does not start solved" % level_index)
        var fingerprint: String = str(board)
        expect(not seen.has(fingerprint),"board %d clue layout differs from other boards" % level_index)
        seen[fingerprint] = true
    var first_level: Dictionary = Factory.make(0)
    expect(not Rules.valid_entries(first_level,[0,1]),"short saved game state rejected")
    var invalid: Array = Rules.blank(first_level)
    invalid[invalid.size() - 1] = 999
    expect(not Rules.valid_entries(first_level,invalid),"impossible cell value rejected")

    var board: Dictionary = Factory.make(0)
    var reference: Array = Factory.reference_solution(0)
    expect(Rules.ship_cells(reference).size() == 6, "fleet occupies exactly six cells")
    expect(Rules.king_touch(0,6) and not Rules.king_touch(0,10),
        "diagonal touching is detected and distant ships are allowed")
    var damaged: Array = reference.duplicate()
    damaged[Rules.ship_cells(reference)[0]] = 0
    expect(not Rules.complete(board,damaged),"missing ship cell cannot win")
    var unmarked_water: Array = reference.duplicate()
    for i in range(25):
        if int(unmarked_water[i])==2 and int(Rules.blank(board)[i])==0:
            unmarked_water[i]=0
    expect(Rules.complete(board,unmarked_water),"water notes are optional at victory")

    for level_index in range(Factory.COUNT):
        var solved_board: Dictionary = Factory.make(level_index)
        expect(Rules.violation(solved_board, Factory.reference_solution(level_index)) == "", "reference solution %d has no violation" % level_index)
    var board0: Dictionary = Factory.make(0)
    expect(Rules.violation(board0, Rules.blank(board0)) == "", "blank board has no violation")
    var diagonal: Array = Rules.blank(board0)
    diagonal[1] = 1
    diagonal[7] = 1
    expect(Rules.violation(board0, diagonal).contains("touch"), "diagonal ship touch is reported")
    var bent: Array = Rules.blank(board0)
    bent[12] = 1
    bent[13] = 1
    bent[18] = 1
    expect(Rules.violation(board0, bent).contains("straight"), "bent ship is reported")
    var long_ship: Array = Rules.blank(board0)
    for i in [20, 21, 22, 23]:
        long_ship[i] = 1
    expect(Rules.violation(board0, long_ship).contains("too long"), "four-square ship is reported as too long")

    var hint_solves: int = 0
    for level_index in range(Factory.COUNT):
        var hinted_board: Dictionary = Factory.make(level_index)
        var hinted_solution: Array = Factory.reference_solution(level_index)
        var entries: Array = Rules.blank(hinted_board)
        for step in range(25):
            var before: Array = entries.duplicate()
            var h: Dictionary = Rules.hint(hinted_board, entries)
            expect(entries == before, "hint %d does not mutate entries" % level_index)
            if h.is_empty():
                break
            var idx: int = int(h["index"])
            expect(int(Rules.blank(hinted_board)[idx]) == 0, "hint %d targets an empty square" % level_index)
            expect(int(entries[idx]) == 0, "hint %d targets an unset square" % level_index)
            expect((int(h["value"]) == 1) == (int(hinted_solution[idx]) == 1), "hint %d agrees with unique solution at square %d" % [level_index, idx])
            entries[idx] = int(h["value"])
        if Rules.complete(hinted_board, entries):
            hint_solves += 1
    print("Hint-only solves: %d of %d" % [hint_solves, Factory.COUNT])
    print("Rules: %d checks, %d failures" % [checks,failures])
    quit(0 if failures == 0 else 1)
