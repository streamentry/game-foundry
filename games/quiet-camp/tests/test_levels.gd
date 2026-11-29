extends SceneTree
## Expansion guard: enough levels, every level loads and its reference
## solution is accepted by the game's rules, names are unique, and no two
## levels have identical data.

const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/tent_rules.gd")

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
    var fingerprints: Dictionary = {}
    for i in range(Factory.COUNT):
        var board: Dictionary = Factory.make(i)
        expect(board.has("name") and board.has("size") and board.has("trees"), "level %d loads" % i)
        var marks: Array = Rules.blank_marks(board)
        for id in Factory.reference_tents(i):
            marks[int(id)] = 1
        expect(Rules.complete(board, marks), "level %d reference solution is solved by rules" % i)
        var name: String = str(board["name"])
        expect(name != "" and not names.has(name), "level %d name is unique (%s)" % [i, name])
        names[name] = true
        var key: String = str(board["size"]) + str(board["trees"]) + str(board["rows"]) + str(board["cols"])
        expect(not fingerprints.has(key), "level %d is not identical to an earlier level" % i)
        fingerprints[key] = true
    print("Quiet Camp levels: checks=%d failures=%d" % [checks, failures])
    quit(0 if failures == 0 else 1)
