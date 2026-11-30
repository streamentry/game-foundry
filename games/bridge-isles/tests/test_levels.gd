extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
var count: int = 0
var errors: int = 0

## Pre-existing shifted duplicates in the 180-board release set (1-based later -> earlier).
## The generator (tools/levelgen/bridge-isles.py canonical()) checks the eight grid symmetries
## but not shifts, so these two pairs got in. Replacing them changes shipped boards, so it is a
## separate fix; every other shifted duplicate still fails this test.
const KNOWN_SHIFT_PAIRS: Dictionary = {32: 28, 36: 27}

func expect(ok: bool, note: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + note)

func _map_node(sym: int, r: int, c: int) -> Vector2i:
    match sym:
        0: return Vector2i(r, c)
        1: return Vector2i(c, 4 - r)
        2: return Vector2i(4 - r, 4 - c)
        3: return Vector2i(4 - c, r)
        4: return Vector2i(r, 4 - c)
        5: return Vector2i(4 - r, c)
        6: return Vector2i(c, r)
        7: return Vector2i(4 - c, 4 - r)
    return Vector2i(r, c)

# Canonical form under the 8 symmetries of the 5x5 grid plus translation.
# Island order and labels are ignored; the lexicographically smallest form wins.
func _canonical(board: Dictionary) -> String:
    var nodes: Array = board["nodes"]
    var clues: Array = board["clues"]
    if nodes.is_empty():
        return ""
    var best: String = ""
    for sym in range(8):
        var mapped: Array = []
        var min_r: int = 1000
        var min_c: int = 1000
        for i in range(nodes.size()):
            var p: Vector2i = _map_node(sym, int(nodes[i][0]), int(nodes[i][1]))
            mapped.append([p.x, p.y, int(clues[i])])
            min_r = mini(min_r, p.x)
            min_c = mini(min_c, p.y)
        var parts: Array = []
        for m in mapped:
            parts.append("%d,%d,%d" % [m[0] - min_r, m[1] - min_c, m[2]])
        parts.sort()
        var s: String = ";".join(parts)
        if best == "" or s < best:
            best = s
    return best

# Returns a copy of the board with every node moved by symmetry sym (clues kept in order).
func _transform(board: Dictionary, sym: int) -> Dictionary:
    var moved: Array = []
    for node in board["nodes"]:
        var p: Vector2i = _map_node(sym, int(node[0]), int(node[1]))
        moved.append([p.x, p.y])
    var result: Dictionary = board.duplicate()
    result["nodes"] = moved
    result["clues"] = (board["clues"] as Array).duplicate()
    return result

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
    var canon: Dictionary = {}
    var known_seen: Dictionary = {}
    for index in range(Factory.COUNT):
        var board: Dictionary = Factory.make(index)
        var key: String = _canonical(board)
        var earlier: int = int(canon.get(key, 0))
        if KNOWN_SHIFT_PAIRS.get(index + 1, -1) == earlier:
            known_seen[index + 1] = true
        else:
            expect(not canon.has(key), "level %d is not a rotation, reflection or shift of level %s" % [index + 1, str(canon.get(key, "?"))])
        if earlier == 0:
            canon[key] = index + 1
    for later in KNOWN_SHIFT_PAIRS:
        expect(known_seen.has(later), "known shifted pair %d/%d is still a duplicate (remove it from KNOWN_SHIFT_PAIRS once fixed)" % [later, KNOWN_SHIFT_PAIRS[later]])
    var base: Dictionary = Factory.make(0)
    var base_canon: String = _canonical(base)
    expect(_canonical(_transform(base, 1)) == base_canon, "level 0 canonical form survives a 90 degree rotation")
    expect(_canonical(_transform(base, 4)) == base_canon, "level 0 canonical form survives a left-right reflection")
    print("Bridge Isles levels: %d checks, %d failures" % [count, errors])
    quit(0 if errors == 0 else 1)
