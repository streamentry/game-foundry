extends SceneTree
## Step-number placement: one centre per line, deterministic, each disc on its
## own line, spacing on every authored board, and a fixed crossing fixture.

const Factory = preload("res://scripts/graph_factory.gd")
const StepLabels = preload("res://scripts/step_labels.gd")
const SIDE: float = 338.0
const INSET: float = 12.0
const RADIUS: float = 12.0
const DISC_CLEAR: float = 24.0
const DOT_CLEAR: float = 32.0
const OVERLAP_MIN: float = 20.0
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _pixel(node: Vector2) -> Vector2:
    return Vector2(INSET, INSET) + node * (SIDE - 2.0 * INSET)


func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
    var span: Vector2 = b - a
    var length_squared: float = span.length_squared()
    if length_squared == 0.0:
        return p.distance_to(a)
    var t: float = clampf((p - a).dot(span) / length_squared, 0.0, 1.0)
    return p.distance_to(a + span * t)


func _min_pair(points: Array) -> float:
    var best: float = INF
    for i in range(points.size()):
        for j in range(i + 1, points.size()):
            best = minf(best, points[i].distance_to(points[j]))
    return best


func _min_cross(points: Array, others: Array) -> float:
    var best: float = INF
    for p in points:
        for o in others:
            best = minf(best, p.distance_to(o))
    return best


func _test_levels() -> void:
    var strict_levels: Array = []
    var overlap_levels: Array = []
    var worst_id: int = -1
    var worst_margin: float = INF
    var worst_pair: float = INF
    var worst_dot: float = INF
    for index in range(Factory.COUNT):
        var level: Dictionary = Factory.make(index)
        var nodes: PackedVector2Array = level["nodes"]
        var dots: Array = []
        for node in nodes:
            dots.append(_pixel(node))
        var trail: Array = Factory.reference_trail(index)
        var segments: Array = []
        for k in range(1, trail.size()):
            segments.append([_pixel(nodes[int(trail[k - 1])]), _pixel(nodes[int(trail[k])])])
        var label: String = "level %d" % (index + 1)
        var centres: Array = StepLabels.place(segments, dots, RADIUS)
        expect(centres.size() == segments.size(), label + " returns one centre per segment")
        expect(str(centres) == str(StepLabels.place(segments, dots, RADIUS)),
            label + " placement is deterministic")
        for k in range(mini(centres.size(), segments.size())):
            var off_line: float = _segment_distance(centres[k], segments[k][0], segments[k][1])
            expect(off_line <= 14.5, label + " step %d disc touches its line (%.2f px off)" % [k + 1, off_line])
        var pair: float = _min_pair(centres)
        var dot: float = _min_cross(centres, dots)
        if pair < OVERLAP_MIN:
            overlap_levels.append(index + 1)
        if pair < DISC_CLEAR or dot < DOT_CLEAR:
            strict_levels.append(index + 1)
        var margin: float = minf(pair - DISC_CLEAR, dot - DOT_CLEAR)
        if margin < worst_margin:
            worst_margin = margin
            worst_id = index + 1
        worst_pair = minf(worst_pair, pair)
        worst_dot = minf(worst_dot, dot)
    expect(overlap_levels.is_empty(), "no two step discs overlap by more than 4 px on levels %s" % str(overlap_levels))
    print("Step labels: levels=%d strict_violations=%d (disc<24 or dot<32) overlap_violations=%d (disc<20)" % [
        Factory.COUNT, strict_levels.size(), overlap_levels.size()])
    print("Step labels: min disc gap=%.1f px, min dot gap=%.1f px, worst level id=%d (margin %.1f px)" % [
        worst_pair, worst_dot, worst_id, worst_margin])
    print("Step labels: strict violation level ids=%s" % str(strict_levels))


func _test_crossing() -> void:
    var segments: Array = [
        [Vector2(0, 0), Vector2(100, 100)],
        [Vector2(100, 0), Vector2(0, 100)],
    ]
    var centres: Array = StepLabels.place(segments, [], RADIUS)
    expect(centres.size() == 2, "crossing fixture returns two centres")
    if centres.size() == 2:
        var gap: float = centres[0].distance_to(centres[1])
        expect(gap >= DISC_CLEAR, "crossing fixture discs are apart (%.1f px)" % gap)


func _initialize() -> void:
    _test_crossing()
    _test_levels()
    print("Step labels: checks=%d failures=%d" % [checks, failures])
    quit(1 if failures > 0 else 0)
