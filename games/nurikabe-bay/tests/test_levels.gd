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
    expect(Factory.COUNT == 100, "target is 100 levels, got %d" % Factory.COUNT)
    var names: Dictionary = {}
    var layouts: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        expect(Rules.valid_level(board), "level %d is a valid board" % (index + 1))
        expect(int(board["size"]) >= Rules.MIN_SIDE and int(board["size"]) <= Rules.MAX_SIDE,
            "level %d side is supported" % (index + 1))
        var reference: Array = Factory.reference_solution(index)
        expect(Rules.valid_entries(board, reference), "level %d reference has valid shape" % (index + 1))
        expect(Rules.complete(board, reference), "level %d reference is accepted as solved" % (index + 1))
        expect(not Rules.complete(board, Rules.blank(board)), "level %d is not solved at launch" % (index + 1))
        var name: String = str(board["name"])
        expect(not name.is_empty() and not names.has(name), "level %d name is unique: %s" % [index + 1, name])
        names[name] = true
        var layout: String = str([board["size"], board["clues"]])
        expect(not layouts.has(layout), "level %d clue layout is not a duplicate" % (index + 1))
        layouts[layout] = true
    print("Levels: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
