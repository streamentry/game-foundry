extends SceneTree

const Geometry = preload("res://scripts/split_geometry.gd")
const Factory = preload("res://scripts/shape_factory.gd")
const Model = preload("res://scripts/game_state.gd")
const Save = preload("res://scripts/local_store.gd")
const LevelData = preload("res://scripts/level_data.gd")

var checks := 0
var failures := 0

func expect(ok: bool, description: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + description)

## Same rule as tools/levelgen/good-eye.py: rotation, reflection and translation invariant.
func _signature(shape: PackedVector2Array) -> String:
    var distances: Array = []
    for i in range(shape.size()):
        for j in range(i + 1, shape.size()):
            distances.append(int(roundf(shape[i].distance_to(shape[j]) * 100.0)))
    distances.sort()
    return "%d|%d|%s" % [shape.size(), int(roundf(Geometry.area(shape) * 100.0)), str(distances)]

func cleanup() -> void:
    for suffix in ["", ".tmp"]:
        if FileAccess.file_exists(Save.SAVE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.SAVE_PATH + suffix))

func _initialize() -> void:
    cleanup()
    expect(Factory.COUNT >= 50, "at least 50 levels")
    expect(Factory.COUNT == 200, "exactly 200 levels")
    expect(Factory.control_cuts().size() == 18 * 53, "button-reachable cut grid is 18 angles by 53 offsets")

    var names := {}
    var signatures := {}
    var outlines := {}
    var previous_target := 99.0
    for i in range(Factory.COUNT):
        var label := "level %d" % (i + 1)
        var shape: PackedVector2Array = Factory.make_level(i)
        var level_name: String = Factory.level_name(i)
        var goal: float = Factory.level_target(i)

        expect(shape.size() >= 3 and shape.size() <= 16, "%s polygon size" % label)
        expect(Geometry.area(shape) > 0.1, "%s has real area" % label)
        # A convex outline equals its own hull. Godot's hull may repeat the first point, which area ignores.
        expect(absf(Geometry.area(Geometry2D.convex_hull(shape)) - Geometry.area(shape)) < 0.0001,
            "%s outline is convex" % label)
        expect(level_name.length() > 0 and level_name.length() <= 24, "%s name length" % label)
        expect(not names.has(level_name), "%s name is unique" % label)
        names[level_name] = true

        expect(goal >= 1.0 and goal <= 5.0, "%s target within 1 to 5 points" % label)
        # A breather (QA L6) is the one place the target may loosen; no other board may.
        if (i + 1) % 9 != 0:
            expect(goal <= previous_target, "%s target never loosens outside a breather" % label)
            previous_target = goal

        var signature := _signature(shape)
        expect(not signatures.has(signature), "%s shape is not a copy of an earlier level" % label)
        signatures[signature] = true
        var outline_key := str(LevelData.LEVELS[i]["points"])
        expect(not outlines.has(outline_key), "%s data is not identical to an earlier level" % label)
        outlines[outline_key] = true

        var reference: Dictionary = Factory.reference_solution(i)
        expect(reference["error"] < INF, "%s has a valid reachable cut" % label)
        expect(reference["error"] <= goal, "%s is passable: best reachable error %.3f within %.1f" % [
            label, reference["error"], goal])
        expect(Factory.control_cuts().has([reference["angle"], reference["offset"]]),
            "%s reference cut is reachable with the buttons" % label)

    # Unlock and save: levels open in order and survive a restart.
    var day := "2026-11-29"
    var state: Dictionary = Model.fresh(day, 1)
    Model.switch_mode(state, "levels", day)
    expect(state["mode"] == "levels" and state["level_index"] == 0, "first level is current")
    expect(Model.frontier_index(state) == 0, "only level one is unlocked at the start")
    expect(not Model.advance(state, 0), "cannot advance before a cut")
    expect(not Model.level_previous(state), "cannot go back from level one")

    var first_target: float = Factory.level_target(0)
    expect(Model.record_cut(state, 50.0 + first_target + 0.5, 0.0, 0.0), "failing cut recorded")
    expect(not Model.level_passed(state, 0), "a cut beyond the target does not pass")
    expect(not Model.advance(state, 0), "a failed level does not unlock the next")
    expect(not Model.can_advance(state), "next is locked after a failed cut")
    expect(Model.retry(state) and not Model.revealed(state), "retry clears a levels attempt")

    var first_reference: Dictionary = Factory.reference_solution(0)
    var first_shape: PackedVector2Array = Factory.make_level(0)
    var evaluated: Dictionary = Geometry.evaluate(first_shape, first_reference["angle"], first_reference["offset"])
    expect(evaluated.get("valid", false), "reference cut is a valid split")
    expect(Model.record_cut(state, evaluated["percent_a"], first_reference["angle"], first_reference["offset"]),
        "reference cut recorded")
    expect(Model.level_passed(state, 0), "reference cut passes level one")
    expect(Model.can_advance(state) and Model.advance(state, 0), "passing unlocks level two")
    expect(state["level_index"] == 1 and Model.frontier_index(state) == 1, "level two is current and the frontier")
    expect(not Model.level_passed(state, 1) and not Model.advance(state, 0), "level two needs its own pass")

    expect(Model.level_previous(state) and state["level_index"] == 0, "previous level stays open")
    expect(Model.passed_count(state) == 1, "one passed level counted")

    expect(Save.write(state), "levels progress saved")
    var restored: Dictionary = Save.read(Model.fresh(day, 1))
    expect(Model.level_passed(restored, 0), "passed level survives restart")
    expect(Model.frontier_index(restored) == 1, "unlock survives restart")
    expect(restored["level_index"] == 0, "current level survives restart")

    var skipped: Dictionary = state.duplicate(true)
    skipped["level_index"] = 30
    var repaired: Dictionary = Model.restore(skipped, day, 1)
    expect(repaired["level_index"] == 1, "a saved index past the frontier is clamped to the frontier")

    var short_best: Dictionary = state.duplicate(true)
    short_best["level_best"] = [1.0]
    var reset: Dictionary = Model.restore(short_best, day, 1)
    expect(reset["level_best"].size() == Model.COUNT and Model.passed_count(reset) == 0,
        "malformed level progress resets only the level path")
    expect(reset["practice_seed"] == 1 and reset["mode"] == "levels", "practice fields survive a level reset")

    cleanup()
    print("Good Eye levels: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
