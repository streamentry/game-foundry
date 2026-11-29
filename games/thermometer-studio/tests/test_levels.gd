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
    expect(Factory.COUNT >= 50, "at least 50 levels, got %d" % Factory.COUNT)
    var names: Dictionary = {}
    var layouts: Dictionary = {}
    for i in range(Factory.COUNT):
        var board: Dictionary = Factory.make(i)
        expect(board.has("name") and board.has("tubes") and board.has("rows") and board.has("cols"),
            "level %d builds a complete board" % (i + 1))
        expect(Rules.valid_level(board), "level %d has valid topology" % (i + 1))
        var reference: Array = Factory.reference_solution(i)
        expect(Rules.valid_entries(board, reference), "level %d reference is a valid state" % (i + 1))
        expect(Rules.complete(board, reference), "level %d reference is accepted as solved" % (i + 1))
        expect(not Rules.complete(board, Rules.blank(board)), "level %d is not solved at launch" % (i + 1))
        expect(Rules.count_solutions(board, 2) == 1, "level %d has exactly one solution" % (i + 1))
        var name: String = str(board["name"])
        expect(not names.has(name), "level %d name is unique: %s" % [i + 1, name])
        names[name] = true
        var layout: String = str([board["tubes"], board["rows"], board["cols"]])
        expect(not layouts.has(layout), "level %d is not identical to an earlier level" % (i + 1))
        layouts[layout] = true
    print("checks=%d failures=%d" % [checks, failures])
    quit(0 if failures == 0 else 1)
