extends SceneTree
## Save/load tests: round trip, atomic write, and rejection of tampered data.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func json_of(value: Variant) -> String:
	return JSON.stringify(value)


func write_raw(text: String) -> void:
	var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	cleanup()
	var fresh: Dictionary = Progress.fresh()
	expect(int(fresh["version"]) == Progress.VERSION and int(fresh["best"]) == 0, "fresh save has version and zero best")
	expect(Rules.valid_state(fresh["game"]), "fresh game is valid")

	# Round trip: a played game and a best score survive save and load.
	var game: Dictionary = Rules.new_game(2024)
	for dir in ["left", "up", "right", "down", "left"]:
		game = Rules.apply_move(game, dir)
	game["score"] = 52
	var record: Dictionary = Progress.record(fresh, game)
	expect(int(record["best"]) == 52, "record raises best to the game score")
	expect(Progress.save(record), "save succeeds")
	expect(not FileAccess.file_exists(Progress.FILE_PATH + ".tmp"), "atomic save leaves no temp file behind")
	var loaded: Dictionary = Progress.load_saved()
	expect(int(loaded["best"]) == 52, "best score round-trips")
	expect(json_of(loaded["game"]) == json_of(game), "played game round-trips exactly")

	# Best only moves up: a lower score keeps the record.
	var lower: Dictionary = Progress.record(loaded, Rules.new_game(5))
	expect(int(lower["best"]) == 52, "lower score does not lower best")

	# Tampered files: each must fall back to a valid fresh game without crashing.
	var good: Dictionary = JSON.parse_string(json_of(record))
	var bad: Dictionary = good.duplicate(true)
	bad["version"] = 9
	expect(int(Progress.validated(bad)["best"]) == 0, "unknown save version resets")

	bad = good.duplicate(true)
	bad["game"]["cells"] = bad["game"]["cells"].slice(0, 15)
	var reset: Dictionary = Progress.validated(bad)
	expect(Rules.valid_state(reset["game"]) and int(reset["best"]) == 52, "truncated board resets game, keeps best")

	bad = good.duplicate(true)
	bad["game"]["cells"][0] = {"kind": "vehicle", "tier": 9, "axis": "H"}
	expect(Rules.valid_state(Progress.validated(bad)["game"]), "tier 9 tile resets to a valid game")
	expect(json_of(Progress.validated(bad)["game"]) != json_of(bad["game"]), "tier 9 tile is not kept")

	bad = good.duplicate(true)
	bad["game"]["roundabout"] = 0
	expect(Rules.valid_state(Progress.validated(bad)["game"]), "roundabout off centre resets")

	bad = good.duplicate(true)
	bad["game"]["score"] = 1.5
	expect(Rules.valid_state(Progress.validated(bad)["game"]), "fractional score resets")

	bad = good.duplicate(true)
	bad["game"]["rng"] = 0
	expect(Rules.valid_state(Progress.validated(bad)["game"]), "zero RNG resets")

	bad = good.duplicate(true)
	bad["best"] = -3
	expect(int(Progress.validated(bad)["best"]) == 0, "negative best resets to a fresh save")

	bad = good.duplicate(true)
	bad["best"] = "lots"
	expect(int(Progress.validated(bad)["best"]) == 0, "text best resets to a fresh save")

	expect(Progress.validated("not a dictionary")["version"] == Progress.VERSION, "non-object input resets")

	# Files on disk: garbage and empty content load as fresh, never crash.
	write_raw("{ this is not json")
	expect(int(Progress.load_saved()["best"]) == 0, "unparseable file loads as fresh")
	write_raw("")
	expect(int(Progress.load_saved()["best"]) == 0, "empty file loads as fresh")
	write_raw(json_of(good))
	expect(int(Progress.load_saved()["best"]) == 52, "valid file reloads after garbage")

	cleanup()
	print("Progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
