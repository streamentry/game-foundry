extends SceneTree
## Level set guard: enough levels, every level loads and its reference answer
## satisfies the real rules, names are unique and no two levels share data.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
var count: int = 0
var errors: int = 0

func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)

func _initialize() -> void:
    expect(Factory.COUNT >= 50, "at least 50 levels, got %d" % Factory.COUNT)
    var names: Dictionary = {}
    var data_keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        expect(board.has("name") and str(board["name"]).length() > 0, "level %d has a name" % (index + 1))
        expect(not names.has(board["name"]), "level %d name unique: %s" % [index + 1, board["name"]])
        names[board["name"]] = true
        var answer: Array = Factory.reference_answer(index)
        expect(answer.size() == 16, "level %d reference has 16 cells" % (index + 1))
        expect(Rules.valid_level(board), "level %d clue topology valid" % (index + 1))
        expect(Rules.complete(board, answer), "level %d reference accepted as solved" % (index + 1))
        var key: String = str(board["givens"]) + str(board["inequalities"])
        expect(not data_keys.has(key), "level %d data not identical to an earlier level" % (index + 1))
        data_keys[key] = true
    print("futoshiki-terrace levels: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
