extends SceneTree
## Slowstep save checks: round trip and resume, gallery limit and idempotence,
## redraw from the saved record, delete, heavy-walk count, old and future versions,
## corrupt JSON and wrong types.

const Rules = preload("res://scripts/slowstep_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Painting = preload("res://scripts/painting.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + what)


func _cleanup() -> void:
    for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.LEGACY_PATH]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write_raw(text: String) -> void:
    var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
    file.store_string(text)
    file.close()


func _is_fresh(data: Dictionary) -> bool:
    return var_to_str(data) == var_to_str(Progress.fresh())


## A walk of `n` steps with steady gaps, or rushed gaps when `rushed` is true.
func _walk(n: int, pace: String, length: String, steps: int, rushed: bool) -> Dictionary:
    var state: Dictionary = Rules.new_walk(Rules.seed_for_walk(n), pace, Rules.target_for(length))
    var t: float = 0.0
    state = Rules.add_step(state, t)["state"]
    for i in range(steps - 1):
        t += 0.6 if rushed else 2.0
        var result: Dictionary = Rules.add_step(state, t)
        if result["ok"]:
            state = result["state"]
    return state


func _initialize() -> void:
    _cleanup()
    _check_missing_and_invalid_files()
    _check_round_trip_and_resume()
    _check_gallery_limit_and_redraw()
    _check_delete_and_heavy_count()
    _check_corrupt_and_wrong_types()
    _check_legacy_and_future_versions()
    _check_load_result()
    _check_high_contrast_setting()
    _cleanup()
    expect(not FileAccess.file_exists(Progress.FILE_PATH), "test cleans up its save file")
    print("Slowstep progress: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)


func _check_missing_and_invalid_files() -> void:
    expect(_is_fresh(Progress.load_saved()), "missing save file gives a fresh start")
    expect(_is_fresh(Progress.validated(null)), "non-dictionary input gives a fresh start")
    expect(_is_fresh(Progress.validated({"version": 9})), "unknown version gives a fresh start")
    expect(int(Progress.fresh()["walk_number"]) == 1, "a fresh start is walk 1")


func _check_round_trip_and_resume() -> void:
    var data: Dictionary = Progress.fresh()
    data["settings"] = {"pace": "slow", "text_scale": 1.25, "reduce_motion": true, "intro_seen": true}
    data["length"] = "long"
    var state: Dictionary = Rules.new_walk(Rules.seed_for_walk(1), "slow", 80)
    state = Rules.add_step(state, 0.0)["state"]
    state = Rules.add_step(state, 2.5)["state"]
    state = Rules.app_switched(state, 3.0)
    state = Rules.add_step(state, 5.5)["state"]
    data["current"] = Gallery.record_of(state, 1)
    expect(Progress.save(data), "save writes the file")
    var loaded: Dictionary = Progress.load_saved()
    expect(str(loaded["settings"]["pace"]) == "slow" and float(loaded["settings"]["text_scale"]) == 1.25,
        "settings survive a round trip")
    expect(bool(loaded["settings"]["reduce_motion"]) and bool(loaded["settings"]["intro_seen"]),
        "boolean settings survive a round trip")
    expect(str(loaded["length"]) == "long", "walk length survives a round trip")
    expect(var_to_str(Progress.current_state(loaded)) == var_to_str(state),
        "resume after restart rebuilds the identical walk")
    expect(Rules.clean_count(Progress.current_state(loaded)) == Rules.clean_count(state),
        "resumed walk keeps its clean stroke count")


func _check_gallery_limit_and_redraw() -> void:
    var data: Dictionary = Progress.fresh()
    var originals: Dictionary = {}
    for n in range(1, 66):
        data["walk_number"] = n
        var finished: Dictionary = _walk(n, "normal", "medium", 40, false)
        originals[n] = finished
        data = Gallery.finish(data, finished)
    var walks: Array = data["walks"]
    expect(walks.size() == Gallery.LIMIT, "the gallery keeps the last %d walks" % Gallery.LIMIT)
    expect(int(walks[0]["n"]) == 6 and int(walks[walks.size() - 1]["n"]) == 65, "the oldest walks are dropped first")
    data["walk_number"] = 65
    var again: Dictionary = Gallery.finish(data, originals[65])
    expect(var_to_str(again) == var_to_str(data), "finishing the same walk twice saves it once")
    var all_redraw: bool = true
    for record in walks:
        var n: int = int(record["n"])
        var replayed: Dictionary = Gallery.replay(record)
        all_redraw = all_redraw and var_to_str(replayed["strokes"]) == var_to_str(originals[n]["strokes"])
        all_redraw = all_redraw and var_to_str(replayed["smudges"]) == var_to_str(originals[n]["smudges"])
        all_redraw = all_redraw and var_to_str(Painting.landscape(int(record["seed"]), int(record["target"]))) == var_to_str(Painting.landscape(int(originals[n]["seed"]), int(originals[n]["target"])))
    expect(all_redraw, "every gallery painting redraws identically from its saved record")
    expect(Progress.save(data), "the gallery saves")
    var reloaded: Dictionary = Progress.load_saved()
    var reloaded_ok: bool = (reloaded["walks"] as Array).size() == Gallery.LIMIT
    for record in reloaded["walks"]:
        var n2: int = int(record["n"])
        reloaded_ok = reloaded_ok and var_to_str(Gallery.replay(record)["strokes"]) == var_to_str(originals[n2]["strokes"])
    expect(reloaded_ok, "a reloaded gallery redraws the same paintings")
    var summary: Dictionary = Gallery.summary(walks[walks.size() - 1])
    expect(int(summary["steps"]) == 40 and int(summary["clean"]) == 40, "a steady walk summarises as 40 clean steps")


func _check_delete_and_heavy_count() -> void:
    var data: Dictionary = Progress.fresh()
    data["walk_number"] = 1
    data = Gallery.finish(data, _walk(1, "normal", "short", 20, false))
    data["walk_number"] = 2
    data = Gallery.finish(data, _walk(2, "normal", "short", 20, true))
    expect(int(data["heavy_walks"]) == 1, "one rushed walk counts as one heavy walk")
    expect((data["walks"] as Array).size() == 2, "both walks are in the gallery")
    var trimmed: Dictionary = Gallery.remove(data, 2)
    expect((trimmed["walks"] as Array).size() == 1 and Gallery.find(trimmed, 2).is_empty(),
        "delete removes only the chosen painting")
    expect(int(trimmed["heavy_walks"]) == 1, "deleting a painting keeps the heavy-walk count")
    expect(not Gallery.find(data, 1).is_empty(), "deleting leaves the other painting in place")
    data["walk_number"] = 3
    var unfinished: Dictionary = Rules.add_step(Rules.new_walk(Rules.seed_for_walk(3), "normal", 20), 0.0)["state"]
    expect((Gallery.finish(data, unfinished)["walks"] as Array).size() == 2, "a walk that is not done is never saved")


func _check_corrupt_and_wrong_types() -> void:
    _write_raw("{not json")
    expect(_is_fresh(Progress.load_saved()), "corrupt JSON falls back to fresh")
    _write_raw("[1, 2, 3]")
    expect(_is_fresh(Progress.load_saved()), "top-level array falls back to fresh")
    _write_raw(JSON.stringify({"version": 2, "settings": {"pace": 5, "text_scale": "big", "reduce_motion": "yes", "intro_seen": 1}, "length": 9}))
    var bad_settings: Dictionary = Progress.load_saved()
    expect(str(bad_settings["settings"]["pace"]) == "normal" and float(bad_settings["settings"]["text_scale"]) == 1.0,
        "wrong-typed settings fall back to defaults")
    expect(not bool(bad_settings["settings"]["reduce_motion"]) and not bool(bad_settings["settings"]["intro_seen"]),
        "wrong-typed booleans fall back to false")
    expect(str(bad_settings["length"]) == Rules.DEFAULT_LENGTH, "wrong-typed length falls back to medium")
    _write_raw(JSON.stringify({"version": 2, "settings": {"text_scale": 3.0}, "current": {"n": "1", "seed": 1, "pace": "normal", "target": 40, "events": []}}))
    var bad_current: Dictionary = Progress.load_saved()
    expect((bad_current["current"]["events"] as Array).is_empty(), "a current walk with wrong types is replaced by a blank walk")
    expect(float(bad_current["settings"]["text_scale"]) == 1.0, "a text size outside 100/125/150 falls back to 100%")
    var impossible: Array = [{"k": "s", "t": 2.0}, {"k": "s", "t": 1.0}]
    _write_raw(JSON.stringify({"version": 2, "walk_number": 1, "current": {"n": 1, "seed": 1, "pace": "normal", "target": 40, "events": impossible}}))
    expect((Progress.load_saved()["current"]["events"] as Array).is_empty(), "impossible event order is never replayed")
    var broken_walk: Dictionary = {"n": 4, "seed": 1, "pace": "normal", "target": 40, "events": impossible}
    _write_raw(JSON.stringify({"version": 2, "walks": [broken_walk, {"n": 5, "seed": 2, "pace": "normal", "target": 20, "events": [{"k": "s", "t": 0.0}]}]}))
    var kept: Array = Progress.load_saved()["walks"]
    expect(kept.size() == 1 and int(kept[0]["n"]) == 5, "impossible walks are dropped and valid walks kept")
    _write_raw(JSON.stringify({"version": 2, "walk_number": 0, "walks": [], "current": null}))
    expect(int(Progress.load_saved()["walk_number"]) >= 1, "a walk number below 1 is corrected")


func _check_legacy_and_future_versions() -> void:
    var v1: Dictionary = {"version": 1, "pace": "slow", "seed": 12345, "target": 80,
        "events": [{"k": "s", "t": 0.0}, {"k": "s", "t": 2.0}, {"k": "a", "t": 3.0}]}
    _write_raw(JSON.stringify(v1))
    var migrated: Dictionary = Progress.load_saved()
    expect(int(migrated["version"]) == Progress.VERSION, "a version 1 save is migrated to the current version")
    expect(str(migrated["settings"]["pace"]) == "slow" and str(migrated["length"]) == "long",
        "a version 1 save keeps its pace and infers the long walk")
    var rebuilt: Dictionary = Progress.current_state(migrated)
    expect(int(rebuilt["steps"]) == 2 and Rules.smudge_count(rebuilt) == 1, "a version 1 walk resumes with its events")
    _write_raw(JSON.stringify({"version": 1, "pace": "normal", "seed": 1, "target": 40,
        "events": [{"k": "s", "t": 2.0}, {"k": "s", "t": 1.0}]}))
    expect(_is_fresh(Progress.load_saved()), "a version 1 save with impossible events falls back to fresh")
    _write_raw(JSON.stringify({"version": 3, "settings": {}}))
    expect(_is_fresh(Progress.load_saved()), "a future version falls back to fresh")
    var legacy := FileAccess.open(Progress.LEGACY_PATH, FileAccess.WRITE)
    legacy.store_string(JSON.stringify(v1))
    legacy.close()
    _cleanup()
    legacy = FileAccess.open(Progress.LEGACY_PATH, FileAccess.WRITE)
    legacy.store_string(JSON.stringify(v1))
    legacy.close()
    expect(int(Progress.load_saved()["walk_number"]) == 1, "a legacy file is read when no current save exists")


## High contrast is a boolean setting: it round-trips, and old or mistyped values load as off.
func _check_high_contrast_setting() -> void:
    var data: Dictionary = Progress.fresh()
    data["settings"]["high_contrast"] = true
    expect(Progress.save(data), "a high-contrast save writes the file")
    expect(bool(Progress.load_saved()["settings"]["high_contrast"]), "high contrast round-trips as true")
    _write_raw(JSON.stringify({"version": 2, "settings": {"pace": "slow", "intro_seen": true}}))
    var old: Dictionary = Progress.load_saved()
    expect(not bool(old["settings"]["high_contrast"]) and str(old["settings"]["pace"]) == "slow",
        "an old version 2 save without high contrast loads it as off")
    _write_raw(JSON.stringify({"version": 2, "settings": {"high_contrast": "yes"}}))
    expect(not bool(Progress.load_saved()["settings"]["high_contrast"]), "a string high contrast value loads as off")
    _write_raw(JSON.stringify({"version": 2, "settings": {"high_contrast": 1}}))
    expect(not bool(Progress.load_saved()["settings"]["high_contrast"]), "a numeric high contrast value loads as off")


## The recovery notice is shown only when an existing save was replaced by a fresh start.
func _check_load_result() -> void:
    _cleanup()
    var missing: Dictionary = Progress.load_result()
    expect(not bool(missing["recovered"]) and _is_fresh(missing["data"]), "a missing save is a first run, not a recovery")
    var good: Dictionary = Progress.fresh()
    good["walk_number"] = 4
    expect(Progress.save(good), "the recovery check writes a good save")
    var loaded: Dictionary = Progress.load_result()
    expect(not bool(loaded["recovered"]) and int(loaded["data"]["walk_number"]) == 4, "a good save is not reported as recovered")
    _write_raw("{not json")
    var garbage: Dictionary = Progress.load_result()
    expect(bool(garbage["recovered"]) and _is_fresh(garbage["data"]), "unparsable JSON is reported as recovered with a fresh start")
    _write_raw("[1, 2]")
    expect(bool(Progress.load_result()["recovered"]), "a top-level array is reported as recovered")
    _write_raw(JSON.stringify({"version": 99}))
    expect(bool(Progress.load_result()["recovered"]), "an unknown version is reported as recovered")
    _write_raw(JSON.stringify({"version": 2, "walks": [{"n": "bad"}]}))
    expect(not bool(Progress.load_result()["recovered"]), "a version 2 save with one bad walk is kept, not recovered")
    _write_raw(JSON.stringify({"version": 1, "pace": "normal", "seed": 12345, "target": 40,
        "events": [{"k": "s", "t": 0.0}, {"k": "s", "t": 2.0}]}))
    expect(not bool(Progress.load_result()["recovered"]), "a valid version 1 save is migrated, not recovered")
    _write_raw(JSON.stringify({"version": 1, "pace": "normal", "seed": 1, "target": 40,
        "events": [{"k": "s", "t": 2.0}, {"k": "s", "t": 1.0}]}))
    expect(bool(Progress.load_result()["recovered"]), "an unusable version 1 save is reported as recovered")
    _cleanup()
