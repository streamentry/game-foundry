extends SceneTree
## Save and load checks for Stillness Detective (version 2): round trip, corrupt
## files, wrong types, version 1 migration, unlock rules and resume mid-case.

const Content = preload("res://scripts/case_content.gd")
const Rules = preload("res://scripts/case_rules.gd")
const Library = preload("res://scripts/case_library.gd")
const Progress = preload("res://scripts/progress.gd")

const TEAHOUSE_CLUES: Array = ["floor_ring", "ticking", "draft", "latch_thread", "ledger"]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.LEGACY_PATH]:
		for suffix in ["", ".tmp"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _run() -> void:
	_cleanup()
	_check_fresh_and_validation()
	_check_corruption()
	_check_wrong_types()
	_check_round_trip_and_resume()
	_check_version_one_migration()
	_check_unlocks()
	_check_high_contrast()
	_check_sound_and_haptics()
	_cleanup()
	await process_frame
	print("Stillness Detective progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_fresh_and_validation() -> void:
	var fresh: Dictionary = Progress.fresh()
	expect(Progress.validated(fresh) == fresh, "fresh data validates as itself")
	expect(Progress.validated(null) == fresh, "null falls back to fresh")
	expect(Progress.validated([]) == fresh, "an array falls back to fresh")
	expect(Progress.load_saved() == fresh, "no save file loads as fresh")
	expect((fresh["cases"] as Dictionary).size() == Library.all().size(), "fresh holds every case")
	expect(fresh["unlocked"] == ["teahouse"] and fresh["current"] == "teahouse", "only the first case is open")
	expect(fresh["seen_how_to"] == false, "the first-run overlay is unseen in a fresh save")


func _check_corruption() -> void:
	_write(Progress.FILE_PATH, "{not json")
	expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON loads as fresh")
	_write(Progress.FILE_PATH, "[1, 2, 3]")
	expect(Progress.load_saved() == Progress.fresh(), "a JSON array loads as fresh")
	_write(Progress.FILE_PATH, "")
	expect(Progress.load_saved() == Progress.fresh(), "an empty file loads as fresh")


func _check_wrong_types() -> void:
	var fresh: Dictionary = Progress.fresh()
	var doc: Dictionary = fresh.duplicate(true)
	doc["version"] = "2"
	expect(Progress.validated(doc) == fresh, "a string version falls back to fresh")
	doc = fresh.duplicate(true)
	doc["version"] = 3
	expect(Progress.validated(doc) == fresh, "an unknown version falls back to fresh")
	doc = fresh.duplicate(true)
	doc["pace"] = 12
	doc["text_scale"] = "big"
	doc["reduce_motion"] = "yes"
	doc["seen_how_to"] = 1
	var cleaned: Dictionary = Progress.validated(doc)
	expect(cleaned["pace"] == "standard" and cleaned["text_scale"] == 1.0, "wrong-typed pace and text size fall back")
	expect(cleaned["reduce_motion"] == false and cleaned["seen_how_to"] == false, "wrong-typed flags fall back")
	doc = fresh.duplicate(true)
	doc["text_scale"] = 2.0
	expect(Progress.validated(doc)["text_scale"] == 1.0, "a text size outside 100/125/150% falls back")
	doc = fresh.duplicate(true)
	doc["current"] = "no_such_case"
	expect(Progress.validated(doc)["current"] == "teahouse", "an unknown current case falls back to the first")
	doc = fresh.duplicate(true)
	doc["cases"]["teahouse"]["revealed"] = ["floor_ring", "floor_ring"]
	expect(Progress.validated(doc)["cases"]["teahouse"]["revealed"] == [], "duplicate clue ids reset that case")
	doc = fresh.duplicate(true)
	doc["cases"]["teahouse"]["revealed"] = ["wool"]
	expect(Progress.validated(doc)["cases"]["teahouse"]["revealed"] == [], "a clue from another case is rejected")
	doc = fresh.duplicate(true)
	doc["cases"]["teahouse"]["seed"] = -4
	expect(Progress.validated(doc)["cases"]["teahouse"]["seed"] == 1000, "a negative seed resets that case")
	doc = fresh.duplicate(true)
	doc["cases"]["teahouse"]["solved"] = true
	expect(Progress.validated(doc)["cases"]["teahouse"]["solved"] == false, "solved without all clues is not kept")
	doc = fresh.duplicate(true)
	doc["cases"] = "all of them"
	expect(Progress.validated(doc)["cases"]["teahouse"]["revealed"] == [], "wrong-typed cases fall back to defaults")
	doc = fresh.duplicate(true)
	doc["unlocked"] = "everything"
	expect(Progress.validated(doc)["unlocked"] == ["teahouse"], "wrong-typed unlocks fall back to the first case")


func _check_round_trip_and_resume() -> void:
	var fresh: Dictionary = Progress.fresh()
	var doc: Dictionary = fresh.duplicate(true)
	doc["pace"] = "gentle"
	doc["text_scale"] = 1.25
	doc["reduce_motion"] = true
	doc["seen_how_to"] = true
	doc["current"] = "sleeper"
	doc["unlocked"] = ["teahouse", "sleeper"]
	doc["cases"]["teahouse"] = {"seed": 42, "revealed": ["floor_ring", "ticking"], "solved": false}
	expect(Progress.save(doc), "a document saves")
	var reloaded: Dictionary = Progress.load_saved()
	expect(reloaded == Progress.validated(doc), "the saved document round-trips")
	expect(reloaded["pace"] == "gentle" and reloaded["text_scale"] == 1.25 and reloaded["reduce_motion"] == true,
		"settings survive a restart")
	expect(reloaded["current"] == "sleeper", "the open case survives a restart")

	var resumed: Dictionary = Progress.restore_state(reloaded, "teahouse")
	expect(Rules.revealed_clues(resumed) == ["floor_ring", "ticking"], "resume keeps the found clues")
	expect(resumed["seed"] == 42 and resumed["pace"] == "gentle", "resume keeps the seed and pace")
	expect(Rules.progress_ratio(resumed, "draft") == 0.0, "holds are not restored")
	var entry: Dictionary = Progress.case_entry(resumed)
	expect(entry["revealed"] == ["floor_ring", "ticking"] and entry["seed"] == 42, "a resumed case saves the same facts")

	var finished: Dictionary = Rules.restore_case(42, "standard", "teahouse", TEAHOUSE_CLUES, true)
	expect(finished["solved"] and Rules.is_complete(finished), "a fully found teahouse restores as solved")
	var other: Dictionary = Progress.restore_state(Progress.fresh(), "bookbinder")
	expect(String(other["case_id"]) == "bookbinder" and Rules.revealed_clues(other).is_empty(),
		"a case with no saved clues opens empty")
	_cleanup()


func _check_version_one_migration() -> void:
	var legacy: Dictionary = {"version": 1, "seed": 77, "pace": "slow", "revealed": ["draft"], "solved": false}
	_write(Progress.LEGACY_PATH, JSON.stringify(legacy))
	var loaded: Dictionary = Progress.load_saved()
	expect(loaded["pace"] == "gentle", "a version 1 slow pace loads as gentle")
	expect(loaded["cases"]["teahouse"]["seed"] == 77 and loaded["cases"]["teahouse"]["revealed"] == ["draft"],
		"a version 1 save keeps its teahouse seed and clues")
	expect(loaded["seen_how_to"] == true, "a version 1 player is not shown the first-run overlay again")
	expect(loaded["version"] == Progress.VERSION, "a migrated save reads as the current version")

	var normal: Dictionary = {"version": 1, "seed": 5, "pace": "normal", "revealed": [], "solved": false}
	expect(Progress.migrate_v1(normal)["pace"] == "normal" and Progress.validated(Progress.migrate_v1(normal))["pace"] == "standard",
		"a version 1 normal pace loads as standard")

	var solved_v1: Dictionary = {"version": 1, "seed": 9, "pace": "standard", "revealed": TEAHOUSE_CLUES, "solved": true}
	var solved_loaded: Dictionary = Progress.validated(Progress.migrate_v1(solved_v1))
	expect(solved_loaded["cases"]["teahouse"]["solved"] == true, "a solved version 1 case stays solved")
	expect((solved_loaded["unlocked"] as Array).has("sleeper"), "solving the old case opens the next one")

	_write(Progress.LEGACY_PATH, "{broken")
	expect(Progress.load_saved() == Progress.fresh(), "a corrupt version 1 file loads as fresh")
	_cleanup()


func _check_high_contrast() -> void:
	expect(Progress.fresh()["high_contrast"] == false, "fresh data has high contrast off")
	var doc: Dictionary = Progress.fresh()
	doc["high_contrast"] = true
	expect(Progress.save(doc), "a document with high contrast on saves")
	expect(Progress.load_saved()["high_contrast"] == true, "a saved high contrast on round-trips")
	doc["high_contrast"] = "yes"
	expect(Progress.validated(doc)["high_contrast"] == false, "a non-bool high contrast falls back to off")
	doc = Progress.fresh()
	doc.erase("high_contrast")
	expect(Progress.save(doc), "a save without the high contrast key saves")
	expect(Progress.load_saved()["high_contrast"] == false, "a save without the key loads as off")
	_cleanup()


func _check_sound_and_haptics() -> void:
	var fresh: Dictionary = Progress.fresh()
	expect(fresh["sound"] == true and fresh["haptics"] == true, "fresh data has sound and vibration on")
	var doc: Dictionary = Progress.fresh()
	doc["sound"] = false
	doc["haptics"] = false
	expect(Progress.save(doc), "a document with sound and vibration off saves")
	var reloaded: Dictionary = Progress.load_saved()
	expect(reloaded["sound"] == false and reloaded["haptics"] == false, "sound and vibration off round-trip")
	doc["sound"] = "no"
	doc["haptics"] = 0
	var cleaned: Dictionary = Progress.validated(doc)
	expect(cleaned["sound"] == true and cleaned["haptics"] == true, "non-bool sound and vibration fall back to on")
	doc = Progress.fresh()
	doc.erase("sound")
	doc.erase("haptics")
	expect(Progress.save(doc), "a save without the sound and vibration keys saves")
	reloaded = Progress.load_saved()
	expect(reloaded["sound"] == true and reloaded["haptics"] == true, "a save without the keys loads as on")
	_cleanup()


func _check_unlocks() -> void:
	var doc: Dictionary = Progress.fresh()
	doc["cases"]["teahouse"] = {"seed": 1, "revealed": TEAHOUSE_CLUES, "solved": true}
	var cleaned: Dictionary = Progress.validated(doc)
	expect((cleaned["unlocked"] as Array).has("sleeper"), "a solved case unlocks the one after it")
	expect(not (cleaned["unlocked"] as Array).has("attic"), "a later case stays locked")
	var forged: Dictionary = Progress.fresh()
	forged["unlocked"] = ["teahouse", "attic", "not_a_case"]
	expect(not (Progress.validated(forged)["unlocked"] as Array).has("not_a_case"), "unknown unlock ids are dropped")
	expect(Library.next_id("boathouse") == "" and Library.next_id("teahouse") == "sleeper", "the case order is fixed")
	_cleanup()
