extends SceneTree
## QA hooks: qa_reset is deterministic and keeps the saved best and settings,
## a QA session never writes the save file, qa_play_moves makes exactly n changing
## moves, the Text size path persists and rebuilds, and the debug autoplay is
## inert unless QA_AUTOPLAY is a positive integer in a debug build.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Main = preload("res://scripts/main.gd")
const Ui = preload("res://scripts/ui_kit.gd")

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


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_cleanup()
	# A saved player state that the QA hooks must not replace on disk.
	var saved: Dictionary = Progress.fresh_data(4242)
	saved["best"] = 77
	saved["tell"] = "clear"
	saved["reduce_motion"] = true
	saved["text_percent"] = 125
	expect(Progress.save(saved), "a player save exists before QA runs")
	var file_before: String = FileAccess.get_file_as_string(Progress.FILE_PATH)

	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	if OS.get_environment("QA_AUTOPLAY") == "":
		expect(app.autoplay_started == false, "autoplay stays off when QA_AUTOPLAY is not set")
		expect(Main.autoplay_moves("", OS.is_debug_build()) == 0, "an absent QA_AUTOPLAY means zero autoplay moves")

	# Deterministic reset: the same seed gives the same board, and the best stays.
	app.qa_reset(20261129)
	var first: String = JSON.stringify(app.state)
	app.qa_reset(7)
	app.qa_reset(20261129)
	expect(JSON.stringify(app.state) == first, "qa_reset with the same seed gives the same run")
	expect(Rules.valid_state(app.state), "a QA run is a valid state")
	expect(int(app.data["best"]) == 77 and app.data["tell"] == "clear" and app.data["reduce_motion"] == true, "qa_reset keeps best and settings")
	expect(int(app.data["text_percent"]) == 125, "qa_reset keeps the text size")

	# Moves: exactly n changing moves unless the game ends first.
	app.qa_reset(20261129)
	app.qa_play_moves(12)
	expect(int(app.state["moves"]) == 12 or bool(app.state["over"]), "qa_play_moves(12) makes twelve changing moves")
	expect(Rules.valid_state(app.state), "the board is valid after QA moves")
	expect(JSON.stringify(app.state["board"]) != JSON.stringify(Rules.new_game(20261129)["board"]), "QA moves change the board")

	# A QA session never writes the save file, so the player's save is untouched.
	app.qa_set_text_scale(1.5)
	app.qa_play_moves(3)
	app.set_tell(2)
	expect(FileAccess.get_file_as_string(Progress.FILE_PATH) == file_before, "a QA session leaves the player's save file byte-identical")

	# Text size: same path as the control, validated, and it rebuilds the layout.
	app.set_text_size(1)
	expect(int(app.data["text_percent"]) == 125 and is_equal_approx(Ui.text_scale, 1.25), "Text size 125% sets the scale")
	expect(app.text_select.selected == 1, "the Text size control shows 125%")
	app.qa_set_text_scale(1.0)
	expect(int(app.data["text_percent"]) == 100 and is_equal_approx(Ui.text_scale, 1.0), "qa_set_text_scale(1.0) returns to 100%")

	# Autoplay gate: only a positive integer in a debug build turns it on.
	expect(Main.autoplay_moves("", true) == 0, "empty QA_AUTOPLAY is inert")
	expect(Main.autoplay_moves("0", true) == 0, "QA_AUTOPLAY=0 is inert")
	expect(Main.autoplay_moves("-3", true) == 0, "a negative QA_AUTOPLAY is inert")
	expect(Main.autoplay_moves("abc", true) == 0, "a non-integer QA_AUTOPLAY is inert")
	expect(Main.autoplay_moves("5", false) == 0, "QA_AUTOPLAY is inert in a release build")
	expect(Main.autoplay_moves("5", true) == 5, "QA_AUTOPLAY=5 in a debug build asks for five moves")

	app.queue_free()
	await process_frame
	_cleanup()
	print("QA hooks: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
