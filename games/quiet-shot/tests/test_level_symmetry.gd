extends SceneTree
## No duplicate levels (QA checklist L3). A level is its mirrors, targets and launch
## point. The board is a unit square and the launch point is fixed at Rules.START, so
## the only symmetry the board supports is the left-right mirror (x -> 1 - x). Rotations
## and the other reflections move the launch point off its fixed place and are not
## the same puzzle. Mirror segments and targets are unordered, so they are sorted;
## segment ends are normalised. Each key is the smaller of the identity and mirrored
## forms, so a level and its left-right image share one key.
## Also reported (not failed): levels whose mirrors and targets match under the mirror
## while only the launch point differs. Such pairs are different puzzles in this game.
const Factory = preload("res://scripts/board_factory.gd")
const Rules = preload("res://scripts/ray_rules.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _point(p: Vector2, mirrored: bool) -> Vector2:
    return Vector2(1.0 - p.x if mirrored else p.x, p.y)


func _fmt(p: Vector2) -> String:
    return "%.4f,%.4f" % [p.x, p.y]


## Canonical key for one orientation. `with_launch` adds the launch point.
func _orientation_key(level: Dictionary, mirrored: bool, with_launch: bool) -> String:
    var segments: Array[String] = []
    for mirror in level["mirrors"]:
        var a: Vector2 = _point(mirror["a"], mirrored)
        var b: Vector2 = _point(mirror["b"], mirrored)
        if _fmt(b) < _fmt(a):
            var swap: Vector2 = a
            a = b
            b = swap
        segments.append(_fmt(a) + ">" + _fmt(b))
    segments.sort()
    var targets: Array[String] = []
    for target in level["targets"]:
        targets.append(_fmt(_point(target, mirrored)))
    targets.sort()
    var parts: Array[String] = ["M:" + ";".join(segments), "T:" + ";".join(targets),
        "R:%.4f" % float(level["radius"])]
    if with_launch:
        parts.append("L:" + _fmt(_point(Rules.START, mirrored)))
    return "|".join(parts)


## One key per level: the smaller of the identity and the left-right mirror.
func _canonical(level: Dictionary, with_launch: bool) -> String:
    var plain: String = _orientation_key(level, false, with_launch)
    var mirrored: String = _orientation_key(level, true, with_launch)
    return plain if plain < mirrored else mirrored


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var keys: Dictionary = {}
    var geometry_keys: Dictionary = {}
    var duplicates: Array[String] = []
    var near: Array[String] = []
    for index in range(Factory.COUNT):
        var level: Dictionary = Factory.make(index)
        var key: String = _canonical(level, true)
        if keys.has(key):
            duplicates.append("%d = %d" % [int(keys[key]) + 1, index + 1])
        else:
            keys[key] = index
        var geometry: String = _canonical(level, false)
        if geometry_keys.has(geometry):
            near.append("%d ~ %d" % [int(geometry_keys[geometry]) + 1, index + 1])
        else:
            geometry_keys[geometry] = index

    expect(keys.size() == Factory.COUNT, "all %d level keys are distinct (%d distinct); duplicates: %s"
        % [Factory.COUNT, keys.size(), ", ".join(duplicates)])
    expect(keys.size() == 200, "the catalogue has 200 distinct levels")
    print("level keys: %d distinct of %d" % [keys.size(), Factory.COUNT])
    if near.is_empty():
        print("geometry-only mirror pairs (same mirrors and targets, launch ignored): none")
    else:
        print("geometry-only mirror pairs (launch ignored, different puzzles here): %s" % ", ".join(near))
    print("Quiet Shot level symmetry: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
