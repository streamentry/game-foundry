extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")

var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)

## Removes the main save, its temporary file and its backup so every run starts clean.
func _wipe() -> void:
    for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.BACKUP_PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _write(path: String, text: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(text)
    file.close()

## A state on board 0 with the first free cell filled by its reference answer.
func _played_state() -> Dictionary:
    var state: Dictionary = Progress.fresh()
    var blank: Array = Rules.blank(Factory.make(0))
    var cell: int = blank.find(0)
    var answer: Array = Factory.reference_solution(0)
    Progress.update(state, cell, int(answer[cell]))
    return state

## A second state that differs from _played_state() by one more correct entry.
func _further_state() -> Dictionary:
    var state: Dictionary = _played_state()
    var blank: Array = Rules.blank(Factory.make(0))
    var answer: Array = Factory.reference_solution(0)
    for i in range(blank.size()):
        if int(state["entries"][i]) == 0 and int(blank[i]) == 0:
            Progress.update(state, i, int(answer[i]))
            break
    return state

func _pure_checks() -> void:
    # Saving twice keeps the first valid state as the backup.
    var first: Dictionary = _played_state()
    var second: Dictionary = _further_state()
    expect(Progress.save(first), "first save writes the main file")
    expect(not FileAccess.file_exists(Progress.BACKUP_PATH), "no backup before a previous save exists")
    expect(Progress.save(second), "second save writes the main file")
    expect(FileAccess.file_exists(Progress.BACKUP_PATH), "second save keeps a backup")
    var parser := JSON.new()
    var backup_text: String = FileAccess.get_file_as_string(Progress.BACKUP_PATH)
    expect(parser.parse(backup_text) == OK, "backup file is parsable JSON")
    expect(Progress.is_valid_save(parser.data), "backup is a valid save")
    expect(Progress.validated(parser.data)["entries"] == first["entries"],
        "backup holds the first state, not the second")
    _wipe()

    # Corrupt main file: the backup is used and the recovery flag is set.
    expect(Progress.save(first) and Progress.save(second), "two saves prepare a backup")
    _write(Progress.FILE_PATH, "{not json")
    var recovered: Dictionary = Progress.load_saved()
    expect(recovered["entries"] == first["entries"], "corrupt main falls back to the backup state")
    expect(Progress.recovered_from_backup, "backup use sets recovered_from_backup")
    _wipe()

    # Main file missing, backup valid: the backup is used.
    expect(Progress.save(first) and Progress.save(second), "two saves prepare a backup again")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
    var from_backup: Dictionary = Progress.load_saved()
    expect(from_backup["entries"] == first["entries"], "missing main uses the valid backup")
    expect(Progress.recovered_from_backup, "missing main with backup sets recovered_from_backup")
    _wipe()

    # Both corrupt: fresh state and no recovery flag.
    _write(Progress.FILE_PATH, "{not json")
    _write(Progress.BACKUP_PATH, "[1, 2")
    var both_bad: Dictionary = Progress.load_saved()
    expect(both_bad["level"] == 0 and both_bad["entries"] == Progress.fresh()["entries"],
        "both corrupt saves give a fresh state")
    expect(not Progress.recovered_from_backup, "both corrupt saves do not claim recovery")
    _wipe()

    # Valid main: used directly, no recovery flag.
    expect(Progress.save(first), "valid main save is written")
    var direct: Dictionary = Progress.load_saved()
    expect(direct["entries"] == first["entries"], "valid main is loaded")
    expect(not Progress.recovered_from_backup, "valid main does not set recovered_from_backup")
    _wipe()

    # is_valid_save rejects malformed states without falling back.
    var good: Dictionary = Progress.fresh()
    expect(Progress.is_valid_save(good), "fresh state is a valid save")
    var wrong_version: Dictionary = good.duplicate(true)
    wrong_version["version"] = 900
    expect(not Progress.is_valid_save(wrong_version), "wrong version is rejected")
    var high_level: Dictionary = good.duplicate(true)
    high_level["level"] = Factory.COUNT
    expect(not Progress.is_valid_save(high_level), "level past the last board is rejected")
    var low_level: Dictionary = good.duplicate(true)
    low_level["level"] = -1
    expect(not Progress.is_valid_save(low_level), "negative level is rejected")
    var short: Dictionary = good.duplicate(true)
    short["entries"].pop_back()
    expect(not Progress.is_valid_save(short), "entries of the wrong length are rejected")
    var overwritten: Dictionary = good.duplicate(true)
    var blank: Array = Rules.blank(Factory.make(0))
    var given: int = blank.find_custom(func(value): return int(value) != 0)
    expect(given >= 0, "board 0 has a given clue to overwrite")
    overwritten["entries"][given] = 0
    expect(not Progress.is_valid_save(overwritten), "an overwritten given clue is rejected")
    expect(not Progress.is_valid_save("not a dictionary"), "non-dictionary input is rejected")

func _scene_checks() -> void:
    var source: PackedScene = load("res://scenes/main.tscn")
    expect(source != null, "main scene loads for the save feedback check")
    if source == null:
        return
    var app = source.instantiate()
    root.add_child(app)
    await process_frame
    app.save_failed = true
    app._refresh()
    expect(app.feedback.text.contains("could not be saved"),
        "a failed save is reported in the feedback text")
    app.save_failed = false
    app._refresh()
    expect(not app.feedback.text.contains("could not be saved"),
        "the save warning clears after a later successful save")
    app.queue_free()
    await process_frame

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    _wipe()
    _pure_checks()
    await _scene_checks()
    _wipe()
    print("Save recovery: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
