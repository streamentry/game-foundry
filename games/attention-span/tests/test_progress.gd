extends SceneTree
## Headless persistence checks for Attention Span. Run with:
##   godot --headless --path games/attention-span --script res://tests/test_progress.gd
const Rules = preload("res://scripts/rules.gd")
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


func _doc_with(game: Variant, best: Variant = 40, pace: Variant = "gentle") -> Dictionary:
	return {"version": 1, "best": best, "pace": pace, "reduced_motion": true, "game": game}


func _initialize() -> void:
	_cleanup()
	var fresh: Dictionary = Progress.load_saved()
	expect(int(fresh["best"]) == 0 and str(fresh["pace"]) == "gentle", "missing file gives a fresh document with Gentle pace")
	expect(fresh["game"] == null, "fresh document has no run")

	var run: Dictionary = Rules.new_game(31337, {"pace": "gentle"})
	run = Rules.apply_move(run, "left")["state"]
	expect(Progress.save(_doc_with(run, 57, "gentle")), "document saved atomically")
	expect(not FileAccess.file_exists(Progress.FILE_PATH + ".tmp"), "temp file is renamed away")
	var loaded: Dictionary = Progress.load_saved()
	expect(int(loaded["best"]) == 57, "best score survives a round trip")
	expect(str(loaded["pace"]) == "gentle", "pace setting survives a round trip")
	expect(bool(loaded["reduced_motion"]), "reduce-motion preference survives a round trip")
	expect(JSON.stringify(loaded["game"]) == JSON.stringify(run), "in-progress run restores exactly, including PRNG word")
	var resumed: Dictionary = Rules.apply_move(loaded["game"], "up")["state"]
	var direct: Dictionary = Rules.apply_move(run, "up")["state"]
	expect(JSON.stringify(resumed) == JSON.stringify(direct), "a restored run continues deterministically")

	# Tampered or malformed data must fall back to a fresh document, never crash.
	var good_game: Dictionary = run.duplicate(true)
	var cases: Dictionary = {
		"tier above cap": _with_cell(good_game, 0, {"kind": "tile", "tier": 9, "timer": 0}),
		"timer above countdown": _with_cell(good_game, 0, {"kind": "tile", "tier": 1, "timer": 40}),
		"fractional tier": _with_cell(good_game, 0, {"kind": "tile", "tier": 2.5, "timer": 0}),
		"over flag flipped": _with_key(good_game, "over", true),
		"zero rng word": _with_key(good_game, "rng", 0),
		"string score": _with_key(good_game, "score", "lots"),
		"unknown pace in run": _with_key(good_game, "pace", "hard"),
		"board truncated": _with_key(good_game, "board", [null, null]),
	}
	for label in cases.keys():
		var doc: Dictionary = _doc_with(cases[label])
		Progress.save(doc)
		var got: Dictionary = Progress.load_saved()
		expect(int(got["best"]) == 0 and got["game"] == null, "tampered run (%s) resets to fresh" % label)

	Progress.save(_doc_with(run, -5))
	expect(int(Progress.load_saved()["best"]) == 0, "negative best resets to fresh")
	Progress.save(_doc_with(run, 3, "hard"))
	expect(str(Progress.load_saved()["pace"]) == "gentle", "unknown pace setting resets to fresh")
	Progress.save(_doc_with(run, 3.5))
	expect(int(Progress.load_saved()["best"]) == 0, "fractional best resets to fresh")

	var wrong_version: Dictionary = _doc_with(run)
	wrong_version["version"] = 2
	Progress.save(wrong_version)
	expect(int(Progress.load_saved()["best"]) == 0, "unknown save version resets to fresh")

	_write_raw("{not json at all")
	expect(int(Progress.load_saved()["best"]) == 0, "corrupt JSON resets to fresh")
	_write_raw("[1,2,3]")
	expect(int(Progress.load_saved()["best"]) == 0, "non-object JSON resets to fresh")

	# JSON numbers come back as floats; whole ones must still be accepted.
	Progress.save(_doc_with(run, 12))
	var as_text: String = FileAccess.get_file_as_string(Progress.FILE_PATH)
	expect(as_text.contains("\"rng\""), "saved file contains the run")
	expect(int(Progress.load_saved()["game"]["rng"]) == int(run["rng"]), "large PRNG word survives float parsing")

	# Text size: saved as a scale, old saves without the key default to 100%.
	var raw_doc: Dictionary = _doc_with(run, 9)
	raw_doc["text_scale"] = 1.5
	Progress.save(raw_doc)
	expect(is_equal_approx(float(Progress.load_saved()["text_scale"]), 1.5), "150%% text size survives a round trip")
	var old_save: Dictionary = _doc_with(run, 9)
	Progress.save(old_save)
	expect(is_equal_approx(float(Progress.load_saved()["text_scale"]), 1.0), "a save without text size loads at 100%")
	for bad in [2.0, "big", -1, 1.1]:
		raw_doc["text_scale"] = bad
		Progress.save(raw_doc)
		var got_scale: float = float(Progress.load_saved()["text_scale"])
		expect(is_equal_approx(got_scale, 1.0), "text size %s falls back to 100%%" % str(bad))
		expect(int(Progress.load_saved()["best"]) == 9, "a bad text size keeps the rest of the save")

	_cleanup()
	# Reset notice and high-contrast preference.
	_cleanup()
	var missing: Dictionary = Progress.load_result()
	expect(not bool(missing["reset"]), "a missing save is a first launch, not a reset")
	_write_raw("{not json")
	var corrupt: Dictionary = Progress.load_result()
	expect(bool(corrupt["reset"]) and int(corrupt["doc"]["best"]) == 0, "unreadable JSON reports a reset to a fresh document")
	var future: Dictionary = _doc_with(null, 12, "gentle")
	future["version"] = 2
	_write_raw(JSON.stringify(future))
	expect(bool(Progress.load_result()["reset"]), "an unknown save version reports a reset")
	_write_raw(JSON.stringify(_doc_with(null, 12, "gentle")))
	var valid: Dictionary = Progress.load_result()
	expect(not bool(valid["reset"]) and int(valid["doc"]["best"]) == 12, "a valid save loads without a reset")
	var hc_doc: Dictionary = _doc_with(null, 12, "gentle")
	hc_doc["high_contrast"] = true
	expect(Progress.save(hc_doc), "high-contrast document saved")
	expect(bool(Progress.load_saved()["high_contrast"]), "high contrast survives a round trip")
	var lenient: Dictionary = _doc_with(null, 12, "gentle")
	lenient["high_contrast"] = "yes"
	_write_raw(JSON.stringify(lenient))
	var odd: Dictionary = Progress.load_result()
	expect(not bool(odd["reset"]) and not bool(odd["doc"]["high_contrast"]), "a bad high-contrast value loads as off without a reset")
	_write_raw(JSON.stringify(_doc_with(null, 12, "gentle")))
	expect(not bool(Progress.load_saved()["high_contrast"]), "a save without high contrast loads with it off")
	_cleanup()

	print("Progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _with_cell(game: Dictionary, index: int, cell: Dictionary) -> Dictionary:
	var g: Dictionary = game.duplicate(true)
	var board: Array = g["board"]
	board[index] = cell
	return g


func _with_key(game: Dictionary, key: String, value: Variant) -> Dictionary:
	var g: Dictionary = game.duplicate(true)
	g[key] = value
	return g
