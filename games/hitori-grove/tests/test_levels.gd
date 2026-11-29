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
    var boards: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        expect(Rules.valid_level(board), "level %d valid board" % (index + 1))
        var n: int = int(board["size"])
        expect(n >= 4 and n <= 7, "level %d side 4..7" % (index + 1))
        var reference: Array = Rules.blank(board)
        for id in Factory.reference_shades(index):
            reference[int(id)] = 1
        expect(Rules.complete(board, reference), "level %d reference accepted as solved" % (index + 1))
        var name: String = str(board["name"])
        expect(not names.has(name), "level %d unique name" % (index + 1))
        names[name] = true
        var key: String = str(n) + str(board["numbers"])
        expect(not boards.has(key), "level %d not identical to an earlier board" % (index + 1))
        boards[key] = true
    expect(Factory.make(Factory.COUNT + 5)["name"] == Factory.make(Factory.COUNT - 1)["name"],
        "out-of-range index clamps to the last level")
    print("hitori-grove levels: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
