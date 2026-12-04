extends SceneTree
## Verify dead-end explanations: hand-made boards and a greedy walk over every real level.

const Factory = preload("res://scripts/graph_factory.gd")
const Rules = preload("res://scripts/trail_rules.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _level(count: int, edges: Array) -> Dictionary:
    var nodes: Array = []
    for i in range(count):
        nodes.append(Vector2(float(i) * 100.0, 0.0))
    return {"nodes": nodes, "edges": edges, "name": "test", "tip": "test"}


func _lowest(options: Array) -> int:
    var best: int = -1
    for option in options:
        if best < 0 or int(option) < best:
            best = int(option)
    return best


func _initialize() -> void:
    # Triangle 0-1-2 with a spur 2-3: walking 0,1,2,0 strands the trail at dot A
    # with the spur still unused.
    var one_unused: Dictionary = _level(4, [[0, 1], [1, 2], [2, 0], [2, 3]])
    var path: Array = [0, 1, 2, 0]
    expect(not Rules.complete(one_unused, path), "one-unused board is not complete")
    expect(Rules.available(one_unused, path).is_empty(), "one-unused board is a dead end")
    expect(Rules.dead_end_text(one_unused, path) == "Dead end at dot A. 1 line is still unused, and it does not leave A. Undo a step.",
        "singular dead end names the letter and the one unused line")

    # Triangle 0-1-2 with a spur 2-3 and a second spur 2-4 and a chord 3-4:
    # walking 0,1,2,0 strands the trail at dot A with three lines unused.
    var three_unused: Dictionary = _level(5, [[0, 1], [1, 2], [2, 0], [2, 3], [2, 4], [3, 4]])
    expect(Rules.available(three_unused, path).is_empty(), "three-unused board is a dead end")
    expect(Rules.dead_end_text(three_unused, path) == "Dead end at dot A. 3 lines are still unused, and none leave A. Undo a step.",
        "plural dead end gives the count of unused lines")

    # The same dead end is reported by attempt() when the final move strands the trail.
    var walk: Array = [0, 1, 2]
    var move: Dictionary = Rules.attempt(three_unused, walk, 0)
    expect(move["ok"], "move into dead end is still a legal move")
    expect(str(move["message"]) == Rules.dead_end_text(three_unused, [0, 1, 2, 0]),
        "attempt reports the dead-end sentence")

    # Not a dead end: a live trail still has a next dot.
    expect(Rules.dead_end_text(one_unused, [0, 1]) == "", "live partial trail has no dead-end text")
    expect(Rules.dead_end_text(one_unused, [0, 1, 2]) == "", "trail with a free next line has no dead-end text")

    # Complete trail: triangle walked fully round.
    var triangle: Dictionary = _level(3, [[0, 1], [1, 2], [2, 0]])
    expect(Rules.dead_end_text(triangle, [0, 1, 2, 0]) == "", "complete trail has no dead-end text")

    # Empty path.
    expect(Rules.dead_end_text(triangle, []) == "", "empty path has no dead-end text")

    # Every real board: a deterministic greedy walk either completes or dead-ends,
    # and the explanation must match.
    var stuck_boards: int = 0
    for index in range(Factory.COUNT):
        var level: Dictionary = Factory.make(index)
        var trail: Array = []
        trail.append(_lowest(Rules.available(level, trail)))
        while true:
            var options: Array = Rules.available(level, trail)
            if options.is_empty():
                break
            trail.append(_lowest(options))
        var text: String = Rules.dead_end_text(level, trail)
        var last: int = int(trail[trail.size() - 1])
        var letter: String = char(65 + last)
        if Rules.complete(level, trail):
            expect(text == "", "board %d complete walk has no dead-end text" % index)
        else:
            stuck_boards += 1
            expect(not text.is_empty(), "board %d stuck walk explains the dead end" % index)
            expect(text.contains("dot %s." % letter), "board %d dead end names dot %s" % [index, letter])
    expect(stuck_boards > 0, "greedy walk strands at least one real board")

    print("One Path dead-end text: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
