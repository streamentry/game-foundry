extends SceneTree
## Saved progress and settings: round trip, resume, corrupt and wrong-typed data,
## version 1 migration, pass and fail bookkeeping, hint counting.

const Rules = preload("res://scripts/dust_rules.gd")
const GardenRun = preload("res://scripts/garden_run.gd")
const Gardens = preload("res://scripts/gardens.gd")
const Progress = preload("res://scripts/progress.gd")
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


func _write_raw(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _snap(data: Variant) -> String:
	return JSON.stringify(data)


func _initialize() -> void:
	_cleanup()
	var defaults: Dictionary = Progress.fresh()
	expect(GardenRun.valid_run(defaults["run"]), "fresh progress holds a valid attempt")
	expect(defaults["settings"]["pace"] == 1 and defaults["settings"]["text_percent"] == 100, "default settings are Normal pace and 100% text")
	expect(not bool(defaults["settings"]["reduce_motion"]), "motion is on by default")
	expect(_snap(Progress.load_saved()) == _snap(defaults), "a missing file loads fresh()")

	# Round trip and resume
	var data: Dictionary = Progress.fresh()
	var run: Dictionary = GardenRun.place(data["run"], 0, Rules.REED)["run"]
	data["run"] = run
	data["total_banked"] = 45
	data["sweeps"] = 2
	data["palette"] = 1
	data["passed"] = 3
	data["settings"] = {"pace": 0, "text_percent": 150, "reduce_motion": true}
	expect(Progress.save(data), "progress saves")
	expect(not FileAccess.file_exists(Progress.FILE_PATH + ".tmp"), "the temporary save file is renamed away")
	var loaded: Dictionary = Progress.load_saved()
	expect(int(loaded["total_banked"]) == 45 and int(loaded["sweeps"]) == 2, "totals round trip")
	expect(int(loaded["palette"]) == 1 and int(loaded["passed"]) == 3, "palette and passed gardens round trip")
	expect(int(loaded["settings"]["pace"]) == 0 and int(loaded["settings"]["text_percent"]) == 150 and bool(loaded["settings"]["reduce_motion"]), "settings round trip")
	expect(int(loaded["run"]["garden"]) == 0 and int(loaded["run"]["placed"]) == 1, "the attempt in progress resumes where it stopped")
	expect(_snap(loaded["run"]["board"]) == _snap(run["board"]), "the resumed garden matches the saved one exactly")

	# Corrupt and wrong-typed data
	_write_raw(Progress.FILE_PATH, "{not json")
	expect(_snap(Progress.load_saved()) == _snap(defaults), "corrupt JSON falls back to fresh()")
	_write_raw(Progress.FILE_PATH, "[1, 2, 3]")
	expect(_snap(Progress.load_saved()) == _snap(defaults), "a JSON array falls back to fresh()")
	var wrong: Dictionary = data.duplicate(true)
	wrong["total_banked"] = "lots"
	expect(_snap(Progress.validated(wrong)) == _snap(defaults), "a string banked total falls back to fresh()")
	wrong = data.duplicate(true)
	wrong["total_banked"] = -5
	expect(_snap(Progress.validated(wrong)) == _snap(defaults), "a negative banked total falls back")
	wrong = data.duplicate(true)
	wrong["palette"] = 3
	expect(_snap(Progress.validated(wrong)) == _snap(defaults), "a palette that is not unlocked falls back")
	wrong = data.duplicate(true)
	wrong["palette"] = 1.5
	expect(_snap(Progress.validated(wrong)) == _snap(defaults), "a fractional palette falls back")
	wrong = data.duplicate(true)
	wrong["passed"] = Gardens.count() + 1
	expect(_snap(Progress.validated(wrong)) == _snap(defaults), "more passed gardens than exist falls back")
	wrong = data.duplicate(true)
	wrong["version"] = 3
	expect(_snap(Progress.validated(wrong)) == _snap(defaults), "an unknown version falls back")
	wrong = data.duplicate(true)
	wrong["run"]["board"]["cells"] = "not a list"
	expect(_snap(Progress.validated(wrong)["run"]) == _snap(GardenRun.start(3)), "an attempt with a damaged garden restarts the newest open garden")
	expect(int(Progress.validated(wrong)["total_banked"]) == 45, "a damaged attempt keeps the rest of the progress")
	wrong = data.duplicate(true)
	wrong["run"]["status"] = "won"
	expect(_snap(Progress.validated(wrong)["run"]) == _snap(GardenRun.start(3)), "an attempt with an unknown status restarts its garden")
	expect(_snap(Progress.validated("oops")) == _snap(defaults), "non-dictionary input falls back")

	# Settings: wrong types fall back one field at a time
	wrong = data.duplicate(true)
	wrong["settings"] = {"pace": "fast", "text_percent": 130, "reduce_motion": "yes"}
	var fixed: Dictionary = Progress.validated(wrong)["settings"]
	expect(int(fixed["pace"]) == 1 and int(fixed["text_percent"]) == 100 and not bool(fixed["reduce_motion"]), "bad settings fall back to defaults")
	wrong["settings"] = {"pace": 0, "text_percent": 125, "reduce_motion": true}
	expect(int(Progress.validated(wrong)["settings"]["text_percent"]) == 125, "a valid text size is kept")
	wrong["settings"] = "loud"
	expect(_snap(Progress.validated(wrong)["settings"]) == _snap(Progress.default_settings()), "settings that are not a dictionary fall back")

	# Version 1 saves: banked points and palette survive; the garden starts again
	var old: Dictionary = {"version": 1, "total_banked": 45, "sweeps": 2, "palette": 1, "board": Rules.new_board(9)}
	var migrated: Dictionary = Progress.validated(old)
	expect(int(migrated["version"]) == 2 and int(migrated["total_banked"]) == 45, "a version 1 save keeps its banked points")
	expect(int(migrated["sweeps"]) == 2 and int(migrated["palette"]) == 1 and int(migrated["passed"]) == 0, "a version 1 save keeps its sweeps and palette, with no gardens passed")
	expect(int(migrated["run"]["garden"]) == 0 and GardenRun.valid_run(migrated["run"]), "a version 1 save starts the first garden")
	var old_bad_palette: Dictionary = old.duplicate(true)
	old_bad_palette["palette"] = 3
	expect(int(Progress.validated(old_bad_palette)["palette"]) == 0, "a version 1 palette that is not unlocked resets to the first")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
	_write_raw(Progress.LEGACY_PATH, JSON.stringify(old))
	expect(int(Progress.load_saved()["total_banked"]) == 45, "a version 1 file is read when no current save exists")

	# Pass and fail bookkeeping
	_cleanup()
	var book: Dictionary = Progress.fresh()
	var easy: Dictionary = GardenRun.start(0)
	easy["target"] = 1
	var stepped: Dictionary = easy
	for turn in range(3):
		stepped = GardenRun.place(stepped, _first_open(stepped["board"]), Rules.STONE + turn % 3)["run"]
	var passing: Dictionary = GardenRun.sweep(stepped)
	Progress.after_run(book, passing["run"], int(passing["banked"]))
	expect(int(book["passed"]) == 1 and int(book["run"]["garden"]) == 1, "passing a garden opens and starts the next one")
	expect(Progress.unlocked_count(book) == 2, "passing one garden unlocks two")
	expect(int(book["total_banked"]) == int(passing["banked"]), "points from a pass are banked")
	var failed: Dictionary = GardenRun.start(1)
	failed["budget"] = 1
	var lost: Dictionary = GardenRun.place(failed, _first_open(failed["board"]), Rules.STONE)["run"]
	Progress.after_run(book, lost, 0)
	expect(int(book["failures"]) == 1 and int(book["failed_garden"]) == 1, "a lost attempt counts one failure on that garden")
	expect(Progress.failures_here(book) == 1, "the failure count applies to the garden being played")
	Progress.after_run(book, GardenRun.start(1), 0)
	Progress.after_run(book, GardenRun.place(GardenRun.start(1), 0, Rules.STONE)["run"], 0)
	var second: Dictionary = GardenRun.start(1)
	second["budget"] = 1
	Progress.after_run(book, GardenRun.place(second, _first_open(second["board"]), Rules.STONE)["run"], 0)
	expect(int(book["failures"]) == 2 and Rules.hint_level(Progress.failures_here(book)) == 1, "two losses on the same garden raise the hint")
	# Undo step: survives a save and load, and a damaged one is dropped without losing the attempt
	var undo_data: Dictionary = Progress.fresh()
	var undo_first: int = _first_open(undo_data["run"]["board"])
	var undo_run: Dictionary = GardenRun.place(undo_data["run"], undo_first, Rules.REED)["run"]
	undo_data["run"] = undo_run
	var reloaded: Dictionary = Progress.validated(JSON.parse_string(JSON.stringify(undo_data)))
	expect(GardenRun.can_undo(reloaded["run"]), "a saved undo step can still be taken back after a reload")
	expect(int(reloaded["run"]["last"]["placed"]) == 0 and Rules.valid_board(reloaded["run"]["last"]["board"]), "the saved undo step keeps its placement count and a valid garden")
	expect(int(reloaded["run"]["placed"]) == 1 and String(reloaded["run"]["status"]) == GardenRun.PLAYING, "the attempt itself is unchanged by the undo step")
	var undone: Dictionary = GardenRun.undo(reloaded["run"])
	expect(bool(undone["ok"]) and int(undone["run"]["placed"]) == 0 and not undone["run"].has("last"), "a reloaded undo step takes back the placement")
	var corrupt_data: Dictionary = Progress.fresh()
	var corrupt_run: Dictionary = undo_run.duplicate(true)
	corrupt_run["last"] = {"board": 5, "placed": "x"}
	corrupt_data["run"] = corrupt_run
	var corrupt_loaded: Dictionary = Progress.validated(JSON.parse_string(JSON.stringify(corrupt_data)))
	expect(GardenRun.valid_run(corrupt_loaded["run"]), "a save with a corrupt undo step still loads a valid attempt")
	expect(int(corrupt_loaded["run"]["placed"]) == 1 and String(corrupt_loaded["run"]["status"]) == GardenRun.PLAYING, "a corrupt undo step keeps the attempt intact")
	expect(not corrupt_loaded["run"].has("last") and not GardenRun.can_undo(corrupt_loaded["run"]), "a corrupt undo step is dropped and cannot be taken back")
	var old_save: Dictionary = Progress.fresh()
	old_save["run"] = GardenRun.start(0)
	var old_loaded: Dictionary = Progress.validated(JSON.parse_string(JSON.stringify(old_save)))
	expect(int(old_loaded["version"]) == Progress.VERSION and not old_loaded["run"].has("last") and not GardenRun.can_undo(old_loaded["run"]), "an old save without an undo step loads unchanged")

	# Strong contrast: off by default, round trips, a non-bool falls back, an old settings dict loads off
	expect(not bool(Progress.default_settings()["strong_contrast"]), "strong contrast is off by default")
	_cleanup()
	var strong_data: Dictionary = Progress.fresh()
	strong_data["settings"]["strong_contrast"] = true
	expect(Progress.save(strong_data), "a save with strong contrast on is written")
	expect(bool(Progress.load_saved()["settings"]["strong_contrast"]), "strong contrast on round trips through JSON")
	var yes_data: Dictionary = strong_data.duplicate(true)
	yes_data["settings"]["strong_contrast"] = "yes"
	expect(not bool(Progress.validated(yes_data)["settings"]["strong_contrast"]), "a non-bool strong contrast falls back to off")
	var old_settings: Dictionary = strong_data.duplicate(true)
	old_settings["settings"] = {"pace": 0, "text_percent": 125, "reduce_motion": true, "help_seen": true}
	var old_fixed: Dictionary = Progress.validated(old_settings)["settings"]
	expect(not bool(old_fixed["strong_contrast"]), "an old settings dict without the key loads with strong contrast off")
	expect(int(old_fixed["text_percent"]) == 125 and bool(old_fixed["reduce_motion"]), "an old settings dict keeps its other settings")
	_cleanup()
	print("Dust & Gold progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _first_open(state: Dictionary) -> int:
	for index in range(state["cells"].size()):
		var cell: Dictionary = state["cells"][index]
		if int(cell["kind"]) == Rules.EMPTY and not bool(cell["dust"]):
			return index
	return -1
