extends SceneTree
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
    expect(Factory.COUNT >= 50, "at least 50 levels (found %d)" % Factory.COUNT)
    var names: Dictionary = {}
    var shapes: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        expect(Rules.valid_level(board), "level %d is a valid board" % (index + 1))
        expect(int(board["size"]) >= 3 and int(board["size"]) <= 7, "level %d size 3 to 7" % (index + 1))
        var reference: Array = Rules.blank(board)
        for id in Factory.reference_edges(index):
            reference[int(id)] = 1
        expect(Rules.complete(board, reference), "level %d reference solution is accepted" % (index + 1))
        expect(Rules.status(board, reference) == "One closed loop, every visible clue satisfied.",
            "level %d reference reports solved" % (index + 1))
        var name: String = str(board["name"])
        expect(not names.has(name), "level %d name is unique" % (index + 1))
        names[name] = true
        var key: String = str(board["clues"]) + "|" + str(Factory.reference_edges(index))
        expect(not shapes.has(key), "level %d data is not a duplicate" % (index + 1))
        shapes[key] = true
    print("loop-lantern levels: checks=%d failures=%d" % [count, errors])
    quit(0 if errors == 0 else 1)
