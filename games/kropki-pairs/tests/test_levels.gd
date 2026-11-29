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
    expect(Factory.COUNT >= 50, "at least 50 levels (found %d)" % Factory.COUNT)
    var names: Dictionary = {}
    var layouts: Dictionary = {}
    for level_index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(level_index)
        expect(int(board["size"]) == 4, "level %d is 4x4" % level_index)
        expect(Rules.valid_level(board), "level %d has valid clue structure" % level_index)
        var answer: Array = Factory.reference_solution(level_index)
        expect(Rules.valid_entries(board, answer), "level %d reference entries valid" % level_index)
        expect(Rules.complete(board, answer), "level %d reference solution accepted" % level_index)
        expect(Rules.count_solutions(board, 2) == 1, "level %d has exactly one solution" % level_index)
        var name: String = str(board["name"])
        expect(name.strip_edges() != "" and not names.has(name), "level %d name is unique: %s" % [level_index, name])
        names[name] = true
        var layout: String = str(board["dots"]) + "|" + str(board["givens"])
        expect(not layouts.has(layout), "level %d clues differ from earlier levels" % level_index)
        layouts[layout] = true
    expect(Factory.make(-1)["name"] == Factory.make(0)["name"], "index below range clamps to first level")
    expect(Factory.make(Factory.COUNT + 5)["name"] == Factory.make(Factory.COUNT - 1)["name"],
        "index above range clamps to last level")
    print("Levels: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
