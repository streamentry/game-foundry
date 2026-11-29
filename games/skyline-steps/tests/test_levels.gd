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
    var data: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        expect(board.has("name") and str(board["name"]) != "", "level %d has a name" % index)
        expect(int(board.get("size", 0)) == 4 and board["side"].size() == 4,
            "level %d keeps the 4x4 board" % index)
        expect(Rules.valid_level(board), "level %d is valid" % index)
        var reference: Array = Factory.reference_solution(index)
        expect(Rules.complete(board, reference), "level %d reference is accepted as solved" % index)
        expect(not Rules.complete(board, Rules.blank(board)), "level %d is not solved at launch" % index)
        var name_key: String = str(board["name"])
        expect(not names.has(name_key), "level %d name is unique" % index)
        names[name_key] = true
        var data_key: String = str([board["side"], board["givens"], reference])
        expect(not data.has(data_key), "level %d data is unique" % index)
        data[data_key] = true
    print("Levels: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
