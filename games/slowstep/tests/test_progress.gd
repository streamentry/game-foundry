extends SceneTree
## Slowstep save checks: round trip, missing file, corrupt JSON and wrong types.

const Rules = preload("res://scripts/slowstep_rules.gd")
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
        if FileAccess.file_exists(Progress.FILE_PATH + suffix):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _write_raw(text: String) -> void:
    var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
    file.store_string(text)
    file.close()


func _is_fresh(data: Dictionary) -> bool:
    return var_to_str(data) == var_to_str(Progress.fresh())


func _initialize() -> void:
    _cleanup()
    expect(_is_fresh(Progress.load_saved()), "missing save file gives a fresh start")
    expect(_is_fresh(Progress.validated(null)), "non-dictionary input gives a fresh start")

    var state: Dictionary = Rules.new_walk(12345, "slow", 40)
    state = Rules.add_step(state, 0.0)["state"]
    state = Rules.add_step(state, 2.5)["state"]
    state = Rules.app_switched(state, 3.0)
    state = Rules.add_step(state, 5.5)["state"]
    expect(Progress.save(Progress.data_from_state(state)), "save writes the file")
    var loaded: Dictionary = Progress.load_saved()
    expect((loaded["events"] as Array).size() == 4, "saved event log has four entries")
    var restored: Dictionary = Progress.to_state(loaded)
    expect(var_to_str(restored) == var_to_str(state), "round trip rebuilds the identical walk")
    expect(Rules.clean_count(restored) == Rules.clean_count(state), "round trip keeps clean stroke count")

    _write_raw("{not json")
    expect(_is_fresh(Progress.load_saved()), "corrupt JSON falls back to fresh")
    _write_raw("[1, 2, 3]")
    expect(_is_fresh(Progress.load_saved()), "top-level array falls back to fresh")
    _write_raw(JSON.stringify({"version": "1", "pace": 5, "seed": "x", "target": 40, "events": "no"}))
    expect(_is_fresh(Progress.load_saved()), "wrong types fall back to fresh")
    _write_raw(JSON.stringify({"version": 1, "pace": "fast", "seed": 1, "target": 40, "events": []}))
    expect(_is_fresh(Progress.load_saved()), "unknown pace falls back to fresh")
    _write_raw(JSON.stringify({"version": 1, "pace": "normal", "seed": -5, "target": 40, "events": []}))
    expect(_is_fresh(Progress.load_saved()), "negative seed falls back to fresh")
    _write_raw(JSON.stringify({"version": 1, "pace": "normal", "seed": 1.5, "target": 40, "events": []}))
    expect(_is_fresh(Progress.load_saved()), "fractional seed falls back to fresh")
    _write_raw(JSON.stringify({"version": 1, "pace": "normal", "seed": 1, "target": 0, "events": []}))
    expect(_is_fresh(Progress.load_saved()), "target out of range falls back to fresh")
    _write_raw(JSON.stringify({"version": 1, "pace": "normal", "seed": 1, "target": 40}))
    expect(_is_fresh(Progress.load_saved()), "missing events falls back to fresh")
    _write_raw(JSON.stringify({"version": 1, "pace": "normal", "seed": 1, "target": 40,
        "events": [{"k": "s", "t": 2.0}, {"k": "s", "t": 1.0}]}))
    expect(_is_fresh(Progress.load_saved()), "impossible event order falls back to fresh")
    _write_raw(JSON.stringify({"version": 1, "pace": "normal", "seed": 1, "target": 40,
        "events": [{"k": "z", "t": 1.0}]}))
    expect(_is_fresh(Progress.load_saved()), "unknown event kind falls back to fresh")
    _write_raw(JSON.stringify({"version": 1, "pace": "normal", "seed": 3, "target": 40, "events": []}))
    expect(Progress.load_saved()["seed"] == 3, "minimal valid file is accepted")

    _cleanup()
    expect(not FileAccess.file_exists(Progress.FILE_PATH), "test cleans up its save file")
    print("Slowstep progress: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
