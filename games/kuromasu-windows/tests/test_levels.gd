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
    expect(Factory.COUNT >= 50, "at least 50 levels (have %d)" % Factory.COUNT)
    expect(Factory.COUNT == 110, "brief target is 110 levels (have %d)" % Factory.COUNT)
    expect(Factory.FIXTURES.size() == Factory.COUNT, "FIXTURES matches COUNT")
    var names: Dictionary = {}
    var layouts: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        expect(board["name"] is String and str(board["name"]) != "", "level %d has a name" % (index + 1))
        expect(not names.has(board["name"]), "level %d name is unique" % (index + 1))
        names[board["name"]] = true
        expect(int(board["size"]) >= Rules.MIN_SIDE and int(board["size"]) <= Rules.MAX_SIDE,
            "level %d side is 4..7" % (index + 1))
        expect(Rules.valid_level(board), "level %d clue structure is valid" % (index + 1))
        var answer: Array = Factory.reference_solution(index)
        expect(Rules.valid_entries(board, answer), "level %d reference has valid entries" % (index + 1))
        expect(Rules.complete(board, answer), "level %d reference is accepted as solved" % (index + 1))
        expect(not Rules.complete(board, Rules.blank(board)), "level %d does not start solved" % (index + 1))
        var fingerprint: String = str(board["size"]) + str(board["clues"])
        expect(not layouts.has(fingerprint), "level %d clue layout is not a duplicate" % (index + 1))
        layouts[fingerprint] = true
    print("Levels: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
