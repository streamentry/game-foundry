extends SceneTree
## Level-set checks: count, reference solutions, unique names and data, and
## exactly one winning aim window per board (sweep from -85 to -10 degrees).

const Rules = preload("res://scripts/ray_rules.gd")
const Factory = preload("res://scripts/board_factory.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)

func _winning_runs(level: Dictionary) -> int:
    var runs: int = 0
    var inside: bool = false
    for k in range(1501):
        var angle: float = -85.0 + float(k) * 0.05
        var won: bool = Rules.simulate(level, angle)["won"]
        if won and not inside:
            runs += 1
        inside = won
    return runs

func _initialize() -> void:
    expect(Factory.COUNT >= 50, "at least 50 levels (found %d)" % Factory.COUNT)
    expect(Factory.COUNT == 200, "target count is 200 (found %d)" % Factory.COUNT)
    var names: Dictionary = {}
    var seen: Dictionary = {}
    for index in range(Factory.COUNT):
        var level: Dictionary = Factory.make(index)
        expect(level.has("name") and str(level["name"]).length() > 0, "level %d has a name" % index)
        expect(level["targets"].size() >= 3 and level["targets"].size() <= 4,
            "level %d has 3 or 4 targets" % index)
        var solved: Dictionary = Rules.simulate(level, Factory.authored_angle(index))
        expect(solved["won"] and solved["reason"] == "cleared",
            "level %d reference solution clears all targets" % index)
        expect(_winning_runs(level) == 1, "level %d has exactly one winning aim window" % index)

        var lower_name: String = str(level["name"]).to_lower()
        expect(not names.has(lower_name), "level %d name is unique" % index)
        names[lower_name] = true

        var data_key: String = str(level["mirrors"]) + str(level["targets"])
        expect(not seen.has(data_key), "level %d data is not a duplicate" % index)
        seen[data_key] = true
    print("Quiet Shot levels: %d levels, %d checks, %d failures" % [Factory.COUNT, checks, failures])
    quit(0 if failures == 0 else 1)
