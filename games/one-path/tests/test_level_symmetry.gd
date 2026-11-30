extends SceneTree
## No duplicate boards (QA checklist L3). Two One Path boards are the same puzzle when
## one can be turned into the other by a rotation or reflection of the unit square
## that holds the dots. Dot letters are interchangeable labels, so a board is
## identified by its set of lines drawn between dot positions, and the canonical key
## is the smallest such key over the eight symmetries. Every board key must be distinct.
## Only geometric symmetry is used: two boards that are merely isomorphic as graphs
## with different dot positions are different boards here.
const Factory = preload("res://scripts/graph_factory.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


## The eight symmetries of the unit square (dihedral group D4).
func _transform(p: Vector2, t: int) -> Vector2:
    var x: float = p.x
    var y: float = p.y
    match t:
        1:
            return Vector2(y, 1.0 - x)
        2:
            return Vector2(1.0 - x, 1.0 - y)
        3:
            return Vector2(1.0 - y, x)
        4:
            return Vector2(1.0 - x, y)
        5:
            return Vector2(x, 1.0 - y)
        6:
            return Vector2(y, x)
        7:
            return Vector2(1.0 - y, 1.0 - x)
    return p


func _point_key(p: Vector2) -> String:
    # Rounding hides float noise from 1.0 - x; coordinates are authored to two places.
    return "%.4f,%.4f" % [snappedf(p.x, 0.0001) + 0.0, snappedf(p.y, 0.0001) + 0.0]


## Edge set of a board under one symmetry, as sorted text (labels never appear).
func _edge_set(level: Dictionary, t: int) -> String:
    var nodes: PackedVector2Array = level["nodes"]
    var edges: Array = []
    for edge in level["edges"]:
        var a: String = _point_key(_transform(nodes[int(edge[0])], t))
        var b: String = _point_key(_transform(nodes[int(edge[1])], t))
        if a > b:
            var swap: String = a
            a = b
            b = swap
        edges.append(a + " - " + b)
    edges.sort()
    return "|".join(edges)


func _canonical(level: Dictionary) -> String:
    var best: String = ""
    for t in range(8):
        var key: String = _edge_set(level, t)
        if best == "" or key < best:
            best = key
    return best


func _initialize() -> void:
    var keys: Dictionary = {}
    for index in range(Factory.COUNT):
        var level: Dictionary = Factory.make(index)
        var nodes: PackedVector2Array = level["nodes"]
        var distinct: Dictionary = {}
        for p in nodes:
            distinct[_point_key(p)] = true
        expect(distinct.size() == nodes.size(), "level %d has dots at distinct positions" % (index + 1))
        var key: String = _canonical(level)
        expect(not keys.has(key), "level %d duplicates level %d under rotation or reflection"
            % [index + 1, int(keys.get(key, -1)) + 1])
        keys[key] = index
    expect(keys.size() == Factory.COUNT, "%d distinct canonical boards" % keys.size())

    # Sanity: a rotated or reflected copy of a board has the same canonical key.
    var sample: Dictionary = Factory.make(0)
    var moved: Dictionary = sample.duplicate()
    var nodes: PackedVector2Array = sample["nodes"]
    var rotated := PackedVector2Array()
    for p in nodes:
        rotated.append(_transform(p, 1))
    moved["nodes"] = rotated
    expect(_canonical(moved) == _canonical(sample), "a rotated board has the same canonical key")
    var mirrored := PackedVector2Array()
    for p in nodes:
        mirrored.append(_transform(p, 6))
    moved["nodes"] = mirrored
    expect(_canonical(moved) == _canonical(sample), "a mirrored board has the same canonical key")

    print("One Path level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
    quit(0 if failures == 0 else 1)
