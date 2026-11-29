extends SceneTree
## Save/load checks: round trip, corrupt JSON and wrong types fall back to fresh().

const Rules = preload("res://scripts/note_rules.gd")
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


func _with(key: String, value: Variant) -> Dictionary:
    var data: Dictionary = Progress.fresh()
    data[key] = value
    return data


func _initialize() -> void:
    _cleanup()
    var data: Dictionary = Progress.fresh()
    expect(data["pace"] == Rules.PACE_NORMAL and int(data["sessions_started"]) == 0,
        "fresh data starts Normal with no sessions")

    var seed_used: int = Progress.take_seed(data)
    expect(seed_used == Progress.FIRST_SEED and int(data["next_seed"]) == Progress.FIRST_SEED + 1,
        "taking a seed advances the next seed")
    expect(int(data["sessions_started"]) == 1, "taking a seed counts a session")
    data["pace"] = Rules.PACE_SLOW
    Progress.record_clear(data)
    expect(Progress.save(data), "progress saves")
    var restored: Dictionary = Progress.load_saved()
    expect(restored == data, "round trip restores every field")
    expect(restored["pace"] == Rules.PACE_SLOW and int(restored["sessions_cleared"]) == 1,
        "pace and clears survive a reload")

    _write_raw("{not json")
    expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON falls back to fresh")
    _write_raw("[1, 2, 3]")
    expect(Progress.load_saved() == Progress.fresh(), "wrong top-level type falls back to fresh")
    expect(Progress.validated(null) == Progress.fresh(), "null falls back to fresh")

    expect(Progress.validated(_with("pace", "slow")) == Progress.fresh(), "string pace rejected")
    expect(Progress.validated(_with("pace", 2)) == Progress.fresh(), "out-of-range pace rejected")
    expect(Progress.validated(_with("pace", 1.5)) == Progress.fresh(), "fractional pace rejected")
    expect(Progress.validated(_with("next_seed", 0)) == Progress.fresh(), "zero seed rejected")
    expect(Progress.validated(_with("next_seed", "1001")) == Progress.fresh(), "string seed rejected")
    expect(Progress.validated(_with("version", 2)) == Progress.fresh(), "unknown version rejected")
    expect(Progress.validated(_with("sessions_started", -1)) == Progress.fresh(), "negative count rejected")
    expect(Progress.validated(_with("sessions_started", NAN)) == Progress.fresh(), "NaN count rejected")

    var impossible: Dictionary = Progress.fresh()
    impossible["sessions_cleared"] = 3
    expect(Progress.validated(impossible) == Progress.fresh(), "more clears than sessions rejected")

    var extra: Dictionary = Progress.fresh()
    extra["unexpected"] = "kept out"
    expect(not Progress.validated(extra).has("unexpected"), "unknown keys are dropped")

    _cleanup()
    print("Note & Dissolve progress: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
