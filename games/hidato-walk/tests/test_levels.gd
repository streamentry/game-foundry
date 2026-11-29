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
    var fingerprints: Dictionary = {}
    for i in range(Factory.COUNT):
        var board: Dictionary = Factory.make(i)
        expect(Rules.valid_level(board), "level %d is a valid board" % (i + 1))
        var reference: Array = Factory.reference_solution(i)
        expect(Rules.valid_entries(board, reference), "level %d reference has the right shape" % (i + 1))
        expect(Rules.complete(board, reference), "level %d reference is accepted as solved" % (i + 1))
        expect(not Rules.complete(board, Rules.blank(board)), "level %d is not solved at launch" % (i + 1))
        var name: String = str(board["name"])
        expect(name.length() > 0 and not names.has(name), "level %d name is unique: %s" % [i + 1, name])
        names[name] = true
        var signature: String = str(board["size"]) + str(board["givens"])
        expect(not fingerprints.has(signature), "level %d has unique clue data" % (i + 1))
        fingerprints[signature] = true
    print("Levels: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
