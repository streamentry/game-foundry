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

    print("Rules: %d checks, %d failures" % [checks,failures])
    quit(0 if failures == 0 else 1)
