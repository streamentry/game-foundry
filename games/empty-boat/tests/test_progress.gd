extends SceneTree
## Progress file checks: round trip, corrupt JSON and wrong-typed fields fall back to fresh().

const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _cleanup() -> void:
    for suffix in ["", ".tmp"]:
        var path: String = Progress.FILE_PATH + suffix
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write_raw(text: String) -> void:
    var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
    file.store_string(text)
    file.close()


func _initialize() -> void:
    _cleanup()
    expect(Progress.load_saved() == Progress.fresh(), "missing file loads fresh()")
    var fresh: Dictionary = Progress.fresh()
    expect(fresh["pace"] == "normal" and fresh["runs"] == 0 and fresh["wins"] == 0, "fresh defaults are sane")

    var data: Dictionary = Progress.fresh()
    data["pace"] = "slow"
    data["runs"] = 7
    data["wins"] = 2
    data["best_dist"] = 412.5
    expect(Progress.save(data), "save succeeds")
    var restored: Dictionary = Progress.load_saved()
    expect(restored["pace"] == "slow", "pace survives the round trip")
    expect(restored["runs"] == 7 and restored["wins"] == 2, "counts survive the round trip")
    expect(is_equal_approx(float(restored["best_dist"]), 412.5), "best distance survives the round trip")
    expect(restored == Progress.validated(data), "round trip matches validated input")

    _write_raw("{not json at all")
    expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON falls back to fresh()")

    _write_raw("[1, 2, 3]")
    expect(Progress.load_saved() == Progress.fresh(), "JSON array falls back to fresh()")

    var wrong: Dictionary = {"version": 1, "pace": 5, "runs": 1, "wins": 0, "best_dist": 0.0}
    _write_raw(JSON.stringify(wrong))
    expect(Progress.load_saved() == Progress.fresh(), "numeric pace falls back to fresh()")

    wrong = {"version": 1, "pace": "slow", "runs": "many", "wins": 0, "best_dist": 0.0}
    _write_raw(JSON.stringify(wrong))
    expect(Progress.load_saved() == Progress.fresh(), "string run count falls back to fresh()")

    wrong = {"version": 1, "pace": "slow", "runs": 1.5, "wins": 0, "best_dist": 0.0}
    expect(Progress.validated(wrong) == Progress.fresh(), "fractional run count is rejected")

    wrong = {"version": 1, "pace": "sprint", "runs": 1, "wins": 0, "best_dist": 0.0}
    expect(Progress.validated(wrong) == Progress.fresh(), "unknown pace is rejected")

    wrong = {"version": 2, "pace": "slow", "runs": 1, "wins": 0, "best_dist": 0.0}
    expect(Progress.validated(wrong) == Progress.fresh(), "unknown version is rejected")

    wrong = {"version": 1, "pace": "slow", "runs": 1, "wins": 0, "best_dist": 99999.0}
    expect(Progress.validated(wrong) == Progress.fresh(), "impossible best distance is rejected")

    wrong = {"version": 1, "pace": "slow", "runs": -3, "wins": 0, "best_dist": 0.0}
    expect(Progress.validated(wrong) == Progress.fresh(), "negative run count is rejected")

    expect(Progress.validated(null) == Progress.fresh(), "null input falls back to fresh()")
    expect(Progress.validated("text") == Progress.fresh(), "string input falls back to fresh()")

    var int_distance: Dictionary = {"version": 1, "pace": "normal", "runs": 2, "wins": 1, "best_dist": 300}
    expect(typeof(Progress.validated(int_distance)["best_dist"]) == TYPE_FLOAT, "integer distance is normalised to float")

    _cleanup()
    print("Empty Boat progression: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
