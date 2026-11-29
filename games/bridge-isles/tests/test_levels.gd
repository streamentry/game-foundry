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
    expect(Factory.COUNT >= 50, "at least fifty levels")
    var names: Dictionary = {}
    var fingerprints: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        expect(board.has("nodes") and board.has("clues") and board.has("edges"), "level %d makes a board" % index)
        expect(str(board["name"]) != "", "level %d has a name" % index)
        expect(not names.has(board["name"]), "level %d name is unique" % index)
        names[board["name"]] = true
        expect(Rules.valid_level(board), "level %d is a valid layout" % index)
        expect(Rules.complete(board, Factory.reference_bridges(index)), "level %d reference solution wins" % index)
        var key: String = str(board["nodes"]) + str(board["clues"]) + str(board["edges"])
        expect(not fingerprints.has(key), "level %d is not identical to another level" % index)
        fingerprints[key] = true
    print("Bridge Isles levels: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
