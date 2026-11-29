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
    for i in range(Factory.COUNT):
        var board: Dictionary = Factory.make(i)
        expect(String(board["name"]).strip_edges() != "", "level %d has a name" % i)
        expect(not names.has(board["name"]), "level %d name is unique" % i)
        names[board["name"]] = true
        expect(Rules.valid_level(board), "level %d is a valid board" % i)
        var answer: Array = Factory.reference_solution(i)
        expect(Rules.valid_entries(board, answer), "level %d reference entries are valid" % i)
        expect(Rules.complete(board, answer), "level %d reference solution is accepted" % i)
        var key: String = str([board["rows"], board["cols"], board["clues"]])
        expect(not layouts.has(key), "level %d has no duplicate clue layout" % i)
        layouts[key] = true
    print("Levels: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
