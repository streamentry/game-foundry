extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Data = preload("res://scripts/level_data.gd")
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
    expect(Factory.COUNT == Data.LEVELS.size(), "COUNT matches level data size")
    var names: Dictionary = {}
    var boards: Dictionary = {}
    for i in range(Factory.COUNT):
        var board: Dictionary = Factory.make(i)
        expect(Rules.valid_level(board), "level %d has valid structure" % (i + 1))
        var answer: Array = Factory.reference_solution(i)
        expect(Rules.complete(board, answer), "level %d reference solution is accepted by the rules" % (i + 1))
        expect(not Rules.complete(board, Rules.blank(board)), "level %d does not start solved" % (i + 1))
        var name: String = str(board["name"])
        expect(not names.has(name), "level %d name '%s' is unique" % [i + 1, name])
        names[name] = true
        var fingerprint: String = str([board["rooms"], board["givens"]])
        expect(not boards.has(fingerprint), "level %d data differs from earlier levels" % (i + 1))
        boards[fingerprint] = true
    print("Levels: checks=%d failures=%d" % [checks, failures])
    quit(0 if failures == 0 else 1)
