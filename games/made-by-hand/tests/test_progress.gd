extends SceneTree
## Save and load checks: round trip, atomic write, tamper handling.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write_text(text: String) -> void:
	var file: FileAccess = FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _initialize() -> void:
	_cleanup()
	var fresh: Dictionary = Progress.validated(null, 5)
	expect(Rules.valid_state(fresh["game"]) and int(fresh["best"]) == 0, "missing data gives a fresh game and zero best")
	expect(fresh["tell"] == "subtle" and fresh["reduce_motion"] == false, "defaults are subtle tells and motion on")

	var data: Dictionary = Progress.fresh_data(7)
	var state: Dictionary = data["game"]
	for dir in ["left", "right", "up", "down"]:
		var result: Dictionary = Rules.apply_move(state, dir)
		if bool(result["changed"]):
			state = result["state"]
			break
	data["game"] = state
	data["best"] = 55
	data["tell"] = "clear"
	data["reduce_motion"] = true
	expect(Progress.save(data), "save writes the file")
	expect(FileAccess.file_exists(Progress.FILE_PATH), "save file exists")
	expect(not FileAccess.file_exists(Progress.FILE_PATH + ".tmp"), "atomic save leaves no temp file behind")
	var loaded: Dictionary = Progress.load_saved(0)
	expect(int(loaded["best"]) == 55 and loaded["tell"] == "clear" and loaded["reduce_motion"] == true, "best, tell and motion survive a reload")
	expect(JSON.stringify(loaded["game"]) == JSON.stringify(state), "the run resumes exactly after a reload")
	expect(Rules.valid_state(loaded["game"]), "a reloaded run validates")

	var tampered: Dictionary = Rules.normalize(JSON.parse_string(JSON.stringify(data)))
	tampered["game"]["board"][0] = {"kind": "real", "tier": 99}
	var from_tamper: Dictionary = Progress.validated(tampered, 7)
	expect(Rules.valid_state(from_tamper["game"]) and int(from_tamper["best"]) == 55, "a tampered game resets to a fresh game and keeps the best")
	expect(int(from_tamper["game"]["moves"]) == 0, "the reset game starts at move zero")

	var bad_tell: Dictionary = Progress.validated({"version": 1, "tell": "neon", "best": -4, "reduce_motion": "yes"}, 3)
	expect(bad_tell["tell"] == "subtle" and int(bad_tell["best"]) == 0 and bad_tell["reduce_motion"] == false, "bad tell, best and motion fall back to defaults")

	var wrong_version: Dictionary = data.duplicate(true)
	wrong_version["version"] = 2
	var from_version: Dictionary = Progress.validated(wrong_version, 3)
	expect(int(from_version["best"]) == 0 and from_version["tell"] == "subtle", "an unknown file version is discarded")

	_write_text("{ this is not json")
	var corrupt: Dictionary = Progress.load_saved(9)
	expect(Rules.valid_state(corrupt["game"]) and int(corrupt["best"]) == 0, "a corrupt file loads as a fresh game")

	_write_text(JSON.stringify([1, 2, 3]))
	expect(Rules.valid_state(Progress.load_saved(9)["game"]), "a JSON array is not a save; fresh game instead")

	# Text size: a valid choice survives a reload; a bad or missing one falls back to 100%.
	var sized: Dictionary = Progress.fresh_data(11)
	sized["text_percent"] = 125
	expect(Progress.save(sized), "a save with a text size writes")
	expect(int(Progress.load_saved(0)["text_percent"]) == 125, "the 125% text size survives a reload")
	expect(int(Progress.validated({"version": 1, "text_percent": 300}, 3)["text_percent"]) == 100, "an unknown text size falls back to 100%")
	expect(int(Progress.validated({"version": 1, "text_percent": "big"}, 3)["text_percent"]) == 100, "a text size that is not a number falls back to 100%")
	expect(int(Progress.validated({"version": 1, "best": 5}, 3)["text_percent"]) == 100, "an older save with no text size keeps 100%")

	_cleanup()
	print("Progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
