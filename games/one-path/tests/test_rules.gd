extends SceneTree
## Verify all eight authored Euler-trail graphs and illegal edge moves.

const Factory = preload("res://scripts/graph_factory.gd")
const Rules = preload("res://scripts/trail_rules.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)

func _crossing(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
    var left: Vector2 = b - a
    var right: Vector2 = d - c
    var det: float = left.cross(right)
    if absf(det) < 0.00001:
        return false
    var u: float = (c - a).cross(right) / det
    var v: float = (c - a).cross(left) / det
    return u > 0.01 and u < 0.99 and v > 0.01 and v < 0.99


## First pair of lines that cross in the drawing without sharing a dot, as [a, b, c, d].
func _first_crossing(level: Dictionary) -> Array:
    var nodes: PackedVector2Array = level["nodes"]
    var edges: Array = level["edges"]
    for i in range(edges.size()):
        for j in range(i + 1, edges.size()):
            var a: int = int(edges[i][0])
            var b: int = int(edges[i][1])
            var c: int = int(edges[j][0])
            var d: int = int(edges[j][1])
            if a == c or a == d or b == c or b == d:
                continue
            if _crossing(nodes[a], nodes[b], nodes[c], nodes[d]):
                return [a, b, c, d]
    return []


func _adjacent(level: Dictionary, a: int, b: int) -> bool:
    for edge in level["edges"]:
        if (int(edge[0]) == a and int(edge[1]) == b) or (int(edge[0]) == b and int(edge[1]) == a):
            return true
    return false


func _initialize() -> void:
    var keys: Dictionary = {}
    var revisits: int = 0
    for index in range(Factory.COUNT):
        var level: Dictionary = Factory.make(index)
        expect(Rules.graph_valid(level), "authored graph %d connected and Eulerian" % index)
        var trail: Array = Factory.reference_trail(index)
        var path: Array = []
        for node in trail:
            var move: Dictionary = Rules.attempt(level, path, int(node))
            expect(move["ok"], "graph %d correct edge %d accepted" % [index, int(node)])
        expect(Rules.complete(level, path), "graph %d reference trail completes every edge" % index)
        expect(Rules.valid_walk(level, path), "graph %d valid trail accepted by save validator" % index)
        expect(not Rules.attempt(level, path, path[path.size() - 2])["ok"],
            "graph %d completed paths cannot add more edges" % index)
        expect(Rules.odd_vertices(level).size() in [0, 2], "graph %d has 0 or 2 odd nodes" % index)
        var key: String = str(level["nodes"]) + str(level["edges"])
        expect(not keys.has(key), "graph %d layout is distinct" % index)
        keys[key] = true
        if trail.size() > level["nodes"].size():
            revisits += 1
    expect(revisits >= 4, "several puzzles genuinely require node revisits")

    # Board 1 is the closed square 0-1-2-3-0.
    var square: Dictionary = Factory.make(0)
    var walk: Array = []
    expect(Rules.attempt(square, walk, 0)["ok"], "valid square start")
    expect(Rules.attempt(square, walk, 1)["ok"], "adjacent square edge")
    expect(not Rules.attempt(square, walk, 0)["ok"], "already used edge rejected")
    expect(not Rules.attempt(square, walk, 3)["ok"], "jump to disconnected node rejected")
    expect(walk == [0, 1], "invalid moves do not mutate path")
    expect(Rules.undo(walk) and walk == [0], "undo removes last step")
    expect(Rules.undo(walk) and walk.is_empty(), "undo removes starting node")
    expect(not Rules.undo(walk), "cannot undo below zero")

    # Board 2 is an open trail: only its two odd dots can start it.
    var open_index: int = 1
    var open: Dictionary = Factory.make(open_index)
    var open_trail: Array = Factory.reference_trail(open_index)
    var odd: Array = Rules.odd_vertices(open)
    var wrong_start: int = -1
    for i in range(open["nodes"].size()):
        if not odd.has(i):
            wrong_start = i
            break
    expect(wrong_start >= 0, "open board has a dot that cannot start the trail")
    walk = []
    expect(not Rules.attempt(open, walk, wrong_start)["ok"], "open trail forbids wrong starting dot")
    expect(walk.is_empty(), "invalid start has no side effect")
    var t0: int = int(open_trail[0])
    var t1: int = int(open_trail[1])
    expect(Rules.valid_walk(open, [t0, t1]), "valid partial walk can be resumed")
    expect(not Rules.valid_walk(open, [t0, t1, t0]), "reused edge rejected in saved walk")
    expect(not Rules.valid_walk(open, [t0, 1.5]), "fractional node ID rejected")
    expect(not Rules.valid_walk(open, [999]), "out-of-bounds node ID rejected")

    # A board whose drawing has two lines crossing where no dot sits. The crossing
    # point is NOT a node and therefore cannot be a legal turn.
    var crossing_index: int = -1
    for index in range(Factory.COUNT):
        if not _first_crossing(Factory.make(index)).is_empty():
            crossing_index = index
            break
    expect(crossing_index >= 0, "some board has a real non-junction edge crossing")
    if crossing_index >= 0:
        var crossings: Dictionary = Factory.make(crossing_index)
        var start: int = int(Factory.reference_trail(crossing_index)[0])
        walk = []
        expect(Rules.attempt(crossings, walk, start)["ok"], "crossing board start is allowed")
        var far: int = -1
        for i in range(crossings["nodes"].size()):
            if i != start and not _adjacent(crossings, start, i):
                far = i
                break
        expect(far >= 0 and not Rules.attempt(crossings, walk, far)["ok"], "cannot teleport at crossing")

    var broken: Dictionary = Factory.make(0)
    broken["edges"].append(broken["edges"][0].duplicate())
    expect(not Rules.graph_valid(broken), "duplicate graph edge rejected")
    print("One Path graph rules: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
