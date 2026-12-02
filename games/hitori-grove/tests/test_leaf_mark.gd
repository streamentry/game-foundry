extends SceneTree
## Solved-board leaf mark. The outline must stay inside the square with a 4 px margin
## at every supported size, cover a sensible share of the square, sit slightly below
## centre, and the live control must ignore the mouse.
const LeafMark = preload("res://scripts/leaf_mark.gd")
const SIZES := [44.0, 48.0, 56.0, 68.0, 77.0]
const MARGIN: float = 4.0

var count: int = 0
var errors: int = 0

func expect(ok: bool, message: String) -> void:
    count += 1
    if not ok:
        errors += 1
        push_error("FAIL: " + message)

func _initialize() -> void:
    call_deferred("_run")

func _shoelace_area(pts: PackedVector2Array) -> float:
    var twice := 0.0
    for i in range(pts.size()):
        var p := pts[i]
        var q := pts[(i + 1) % pts.size()]
        twice += p.x * q.y - q.x * p.y
    return absf(twice) * 0.5

func _centroid_y(pts: PackedVector2Array) -> float:
    var twice_area := 0.0
    var sum_y := 0.0
    for i in range(pts.size()):
        var p := pts[i]
        var q := pts[(i + 1) % pts.size()]
        var cross := p.x * q.y - q.x * p.y
        twice_area += cross
        sum_y += (p.y + q.y) * cross
    if is_zero_approx(twice_area):
        return 0.0
    return sum_y / (3.0 * twice_area)

func _run() -> void:
    for s in SIZES:
        var rect := Vector2(s, s)
        var pts: PackedVector2Array = LeafMark.leaf_points(rect)
        expect(pts.size() >= 20, "leaf at %d px has at least 20 outline points" % int(s))
        var inside := true
        for p in pts:
            if p.x < MARGIN or p.y < MARGIN or p.x > s - MARGIN or p.y > s - MARGIN:
                inside = false
        expect(inside, "leaf at %d px stays inside a 4 px margin" % int(s))
        var ratio: float = _shoelace_area(pts) / (s * s)
        expect(ratio >= 0.05 and ratio <= 0.25,
            "leaf at %d px covers 5-25%% of the square (got %.3f)" % [int(s), ratio])
        expect(_centroid_y(pts) > s * 0.62,
            "leaf at %d px sits in the lower part, under the digit" % int(s))

    var leaf: Control = LeafMark.new()
    root.add_child(leaf)
    for s in SIZES:
        leaf.size = Vector2(s, s)
        await process_frame
    expect(leaf.mouse_filter == Control.MOUSE_FILTER_IGNORE, "leaf mark ignores the mouse")
    expect(LeafMark.FILL.is_equal_approx(Color("#A6E05A")), "leaf fill is the accent colour")
    leaf.queue_free()
    await process_frame
    print("LEAF: %d checks, %d failures" % [count, errors])
    quit(1 if errors > 0 else 0)
