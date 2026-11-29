extends SceneTree
## Save round trip, corrupt input and wrong-typed fields fall back to fresh().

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


func _write(text: String) -> void:
    var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
    file.store_string(text)
    file.close()


func _initialize() -> void:
    _cleanup()
    var fresh: Dictionary = Progress.fresh()
    expect(int(fresh["nights"]) == 0 and Dictionary(fresh["revealed"]).is_empty() and fresh["pace"] == "normal", "fresh save has no reveals, no nights, normal pace")

    var data: Dictionary = {"version": 1, "revealed": {"tomas": true, "bea": true, "ghost": true}, "nights": 3, "pace": "slow"}
    expect(Progress.save(data), "save succeeds")
    var loaded: Dictionary = Progress.load_saved()
    expect(int(loaded["nights"]) == 3 and loaded["pace"] == "slow", "round trip keeps nights and pace")
    var revealed: Dictionary = loaded["revealed"]
    expect(bool(revealed.get("tomas", false)) and bool(revealed.get("bea", false)), "round trip keeps reveals")
    expect(not revealed.has("ghost"), "unknown guest id is dropped")
    expect(not FileAccess.file_exists(Progress.FILE_PATH + ".tmp"), "temporary file is renamed away")

    _write("{not json")
    expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON falls back to fresh")
    _write("[1, 2, 3]")
    expect(Progress.load_saved() == Progress.fresh(), "wrong top-level type falls back")
    _write(JSON.stringify({"version": 1, "revealed": [], "nights": 0, "pace": "normal"}))
    expect(Progress.load_saved() == Progress.fresh(), "revealed stored as an array falls back")
    _write(JSON.stringify({"version": 1, "revealed": {}, "nights": "3", "pace": "normal"}))
    expect(Progress.load_saved() == Progress.fresh(), "nights stored as text falls back")
    _write(JSON.stringify({"version": 1, "revealed": {}, "nights": -1, "pace": "normal"}))
    expect(Progress.load_saved() == Progress.fresh(), "negative nights falls back")
    _write(JSON.stringify({"version": 1, "revealed": {}, "nights": 2, "pace": "fast"}))
    expect(Progress.load_saved() == Progress.fresh(), "unknown pace falls back")
    _write(JSON.stringify({"version": 2, "revealed": {}, "nights": 2, "pace": "normal"}))
    expect(Progress.load_saved() == Progress.fresh(), "unknown version falls back")
    _write(JSON.stringify({"revealed": {}}))
    expect(Progress.load_saved() == Progress.fresh(), "missing fields fall back")
    _write(JSON.stringify({"version": 1, "revealed": {"tomas": "yes"}, "nights": 2, "pace": "normal"}))
    var odd: Dictionary = Progress.load_saved()
    expect(not Dictionary(odd["revealed"]).has("tomas") and int(odd["nights"]) == 2, "a non-true reveal is dropped without losing nights")

    _cleanup()
    print("Difficult Guest progression: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
