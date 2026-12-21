extends SceneTree
## Save/load tests: round trip, atomic write, and rejection of tampered data.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Settings = preload("res://scripts/settings.gd")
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

	# Display settings: defaults, text size validation, and old files without text_scale.
	expect(Settings.validated(null)["text_scale"] == 1.0 and not bool(Settings.validated(null)["reduce_motion"]),
		"no settings file means motion on and 100% text")
	expect(is_equal_approx(float(Settings.validated({"reduced_motion": true})["text_scale"]), 1.0),
		"an old settings file without text_scale defaults to 100%")
	expect(bool(Settings.validated({"reduced_motion": true})["reduce_motion"]), "the original reduced_motion key is still read")
	expect(is_equal_approx(float(Settings.validated({"reduced_motion": true, "text_scale": 1.25})["text_scale"]), 1.25),
		"a supported text size is kept")
	expect(is_equal_approx(float(Settings.validated({"text_scale": 3.0})["text_scale"]), 1.0), "an unsupported text size falls back to 100%")
	expect(is_equal_approx(float(Settings.validated({"text_scale": "big"})["text_scale"]), 1.0), "a text size that is not a number falls back to 100%")
	expect(not bool(Settings.validated({"reduced_motion": "yes"})["reduce_motion"]), "a non-boolean reduced motion setting is off")
	expect(Settings.save(true, 1.5), "settings save to disk")
	var back: Dictionary = Settings.load_saved()
	expect(bool(back["reduce_motion"]) and is_equal_approx(float(back["text_scale"]), 1.5), "settings round-trip through the file")
	expect(Settings.valid_scale(1.0) == 1.0 and Settings.valid_scale(null) == 1.0, "valid_scale never returns an unlisted size")
	if FileAccess.file_exists(Settings.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.FILE_PATH))

	# Load report: what was lost when the save could not be read.
	cleanup()
	expect(Progress.load_report()["reset"] == "", "a missing save file is a first launch, nothing lost")
	expect(int(Progress.load_report()["data"]["best"]) == 0, "a missing save file loads as fresh")
	write_raw("{ this is not json")
	expect(Progress.load_report()["reset"] == Progress.RESET_ALL, "an unparseable save reports everything lost")
	expect(int(Progress.load_report()["data"]["best"]) == 0, "an unparseable save loads as fresh")
	var wrong_version: Dictionary = good.duplicate(true)
	wrong_version["version"] = 9
	write_raw(json_of(wrong_version))
	expect(Progress.load_report()["reset"] == Progress.RESET_ALL, "a save with an unknown version reports everything lost")
	var broken_game: Dictionary = good.duplicate(true)
	broken_game["game"]["cells"] = broken_game["game"]["cells"].slice(0, 15)
	write_raw(json_of(broken_game))
	var kept: Dictionary = Progress.load_report()
	expect(kept["reset"] == Progress.RESET_GAME, "a broken game with a valid best reports only the game lost")
	expect(int(kept["data"]["best"]) == 52, "a broken game keeps the best score on disk")
	expect(Rules.valid_state(kept["data"]["game"]), "a broken game on disk loads as a valid new game")
	write_raw(json_of(good))
	expect(Progress.load_report()["reset"] == Progress.RESET_NONE, "a valid save reports nothing lost")
	var validated_bad: Dictionary = Progress.validated_report("not a dictionary")
	expect(validated_bad["reset"] == Progress.RESET_ALL and validated_bad["data"]["version"] == Progress.VERSION,
		"validated_report of a non-object reports everything lost")

	# Top tier (garage): derived for old saves, kept when valid, never lowered.
	var board_max: int = Progress.max_tier(Progress.validated(good)["game"]["cells"])
	expect(Progress.max_tier([]) == 0 and Progress.max_tier([null]) == 0, "max_tier of no vehicles is 0")
	expect(Progress.max_tier([null, Rules.tile("override", 0, "F"), Rules.tile("vehicle", 3, "H"), Rules.tile("vehicle", 5, "V")]) == 5,
		"max_tier counts vehicles only and returns the highest")
	expect(Progress.max_tier([Rules.tile("override", 0, "F")]) == 0, "max_tier ignores overrides")
	var fresh_save: Dictionary = Progress.fresh()
	expect(int(fresh_save["top_tier"]) == Progress.max_tier(fresh_save["game"]["cells"]),
		"a fresh save starts its garage at the fresh board's top tier")

	var legacy: Dictionary = good.duplicate(true)
	legacy.erase("top_tier")
	var legacy_loaded: Dictionary = Progress.validated_report(legacy)
	expect(legacy_loaded["reset"] == Progress.RESET_NONE, "a v1 save without top_tier still loads")
	expect(int(legacy_loaded["data"]["top_tier"]) == board_max, "a v1 save without top_tier derives it from its game")

	var odd_text: Dictionary = good.duplicate(true)
	odd_text["top_tier"] = "x"
	expect(int(Progress.validated(odd_text)["top_tier"]) == board_max, "a text top_tier is derived from the game")
	var out_of_range: Dictionary = good.duplicate(true)
	out_of_range["top_tier"] = 99
	expect(int(Progress.validated(out_of_range)["top_tier"]) == board_max, "a top_tier above 8 is derived from the game")
	var low_top: Dictionary = good.duplicate(true)
	low_top["top_tier"] = 0
	expect(int(Progress.validated(low_top)["top_tier"]) == board_max, "a top_tier below the board's tier is raised to the board")
	var high_top: Dictionary = good.duplicate(true)
	high_top["top_tier"] = 8
	expect(int(Progress.validated(high_top)["top_tier"]) == 8, "a valid top_tier above the board is kept")

	var small: Dictionary = Rules.state_from(Rules.parse_board(["H2", ".", ".", ".", ".", ".", ".", ".",
		".", ".", ".", ".", ".", ".", ".", "."]), 5, 3)
	var low_record: Dictionary = Progress.record({"version": 1, "best": 0, "top_tier": 1}, small)
	expect(int(low_record["top_tier"]) == 2, "record raises top_tier to a higher vehicle on the board")
	var kept_record: Dictionary = Progress.record({"version": 1, "best": 0, "top_tier": 6}, small)
	expect(int(kept_record["top_tier"]) == 6, "record never lowers top_tier")
	var older: Dictionary = Progress.record({"version": 1, "best": 0, "top_tier": -1}, small)
	expect(int(older["top_tier"]) == 2, "record derives top_tier when the record has none")

	cleanup()
	print("Progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
