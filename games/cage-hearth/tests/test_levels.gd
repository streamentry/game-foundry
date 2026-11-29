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
    expect(Factory.COUNT >= 50, "level count meets the 50-level minimum")
    var names: Dictionary = {}
    var clue_layouts: Dictionary = {}
    for i in range(Factory.COUNT):
        var board: Dictionary = Factory.make(i)
        expect(board.has("name") and board.has("cages"), "level %d make() returns name and cages" % (i + 1))
        expect(Rules.valid_level(board), "level %d has valid topology" % (i + 1))
        var reference: Array = Factory.reference_solution(i)
        expect(Rules.complete(board, reference), "level %d reference solution is accepted as solved" % (i + 1))
        var name: String = str(board["name"])
        expect(not names.has(name), "level %d name is unique" % (i + 1))
        names[name] = true
        var layout: String = str(board["cages"])
        expect(not clue_layouts.has(layout), "level %d clue data is not identical to another level" % (i + 1))
        clue_layouts[layout] = true
    print("Levels: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
