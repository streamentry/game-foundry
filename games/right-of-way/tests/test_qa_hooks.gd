extends SceneTree
## QA hooks used by tools/qa_capture.gd and the iOS simulator autoplay:
##  - the autoplay is inert without QA_AUTOPLAY, and with it set to 3 it makes 3
##    changing touch swipes and writes the done marker;
##  - qa_reset is deterministic, keeps the saved best and never writes the save;
##  - qa_play_moves uses the normal move path;
##  - the Text size control scales every font with a 16 px floor at 100%.
const Main = preload("res://scripts/main.gd")
const Progress = preload("res://scripts/progress.gd")
const Settings = preload("res://scripts/settings.gd")
const Rules = preload("res://scripts/rules.gd")

const AUTOPLAY_ENV: String = "QA_AUTOPLAY"
const DONE_PATH: String = "user://qa_autoplay_done.txt"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("QA hook test watchdog: the run did not finish")
		quit(1))
	call_deferred("_run")


func _base_fonts(node: Node, out: Array) -> Array:
	for child in node.get_children():
		if child.has_meta("base_font"):
			out.append(child)
		_base_fonts(child, out)
	return out


func _tokens_of(spec: Dictionary) -> Array:
	var out: Array = []
	for _i in 16:
		out.append(".")
	for k in spec.keys():
		out[int(k)] = spec[k]
	return out


func _cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Settings.FILE_PATH, DONE_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _instance() -> Control:
	var scene: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene


func _run() -> void:
	_cleanup()
	# Autoplay decision: only debug builds, only a positive integer.
	expect(Main.autoplay_moves(false, "5") == 0, "a release build never autoplays")
	expect(Main.autoplay_moves(true, "") == 0, "an empty QA_AUTOPLAY is inert")
	expect(Main.autoplay_moves(true, "abc") == 0, "a non-numeric QA_AUTOPLAY is inert")
	expect(Main.autoplay_moves(true, "0") == 0 and Main.autoplay_moves(true, "-3") == 0, "zero or negative QA_AUTOPLAY is inert")
	expect(Main.autoplay_moves(true, "7") == 7, "a positive QA_AUTOPLAY sets the move count")

	# Inert without the variable: the scene starts, makes no moves, writes no marker.
	OS.set_environment(AUTOPLAY_ENV, "")
	var scene: Control = _instance()
	await process_frame
	await create_timer(0.8).timeout
	expect(not bool(scene.get("autoplay_started")), "without QA_AUTOPLAY the scene does not autoplay")
	expect(int(scene.get("game")["moves"]) == 0, "without QA_AUTOPLAY no move is made")
	expect(not FileAccess.file_exists(DONE_PATH), "without QA_AUTOPLAY no done marker is written")
	scene.queue_free()
	await process_frame

	# With QA_AUTOPLAY=3 in a debug build: three changing swipes, then the marker.
	OS.set_environment(AUTOPLAY_ENV, "3")
	scene = _instance()
	await process_frame
	expect(bool(scene.get("autoplay_started")), "QA_AUTOPLAY=3 starts the autoplay in a debug build")
	var waited: float = 0.0
	while not FileAccess.file_exists(DONE_PATH) and waited < 20.0:
		await create_timer(0.25).timeout
		waited += 0.25
	expect(FileAccess.file_exists(DONE_PATH), "the autoplay writes its done marker")
	var marker: String = FileAccess.get_file_as_string(DONE_PATH) if FileAccess.file_exists(DONE_PATH) else ""
	expect(marker.strip_edges() == "moves=3", "the autoplay made three moves (%s)" % marker.strip_edges())
	expect(int(scene.get("game")["moves"]) == 3, "the board shows the three autoplay moves")
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "the autoplay never writes the save")
	scene.queue_free()
	await process_frame
	OS.set_environment(AUTOPLAY_ENV, "")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DONE_PATH))

	# A run that ends early restarts from the next seed, so the target is still met.
	scene = _instance()
	await process_frame
	scene.set("game", Rules.state_from(Rules.parse_board(_tokens_of({
		0: "H1", 1: "H2", 2: "H1", 3: "H2", 4: "H2", 5: "H1", 6: "H2", 7: "H1",
		8: "H1", 9: "H2", 10: "H1", 11: "H2", 12: "H2", 13: "H1", 14: "H2", 15: "H1",
	})), 5, 1))
	expect(bool((scene.get("game") as Dictionary)["over"]), "the autoplay restart test starts on a stuck board")
	await scene._run_autoplay(2)
	var restart_marker: String = FileAccess.get_file_as_string(DONE_PATH) if FileAccess.file_exists(DONE_PATH) else ""
	expect(restart_marker.strip_edges() == "moves=2", "a run that ends early restarts and still makes the target moves (%s)" % restart_marker.strip_edges())
	scene.queue_free()
	await process_frame
	if FileAccess.file_exists(DONE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DONE_PATH))

	# Deterministic reset that keeps the saved best.
	scene = _instance()
	await process_frame
	scene.set("data", {"version": 1, "best": 77, "game": Rules.new_game(1)})
	scene.qa_reset(20261129)
	var first: Array = (scene.get("game")["cells"] as Array).duplicate(true)
	expect(int(scene.get("game")["moves"]) == 0 and int(scene.get("game")["score"]) == 0, "qa_reset starts a fresh run")
	expect((scene.get("history") as Array).is_empty(), "qa_reset clears undo history")
	expect(int((scene.get("data") as Dictionary)["best"]) == 77, "qa_reset keeps the saved best score")
	scene.qa_play_moves(9)
	scene.qa_reset(20261129)
	expect((scene.get("game")["cells"] as Array) == first, "qa_reset with the same seed gives the same board")

	# QA runs never write the save or the settings, even after moves and text size changes.
	scene.qa_set_text_scale(1.25)
	scene.qa_play_moves(5)
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "QA runs never write the save file")
	expect(not FileAccess.file_exists(Settings.FILE_PATH), "QA runs never write the settings file")

	# qa_play_moves makes the requested number of changing moves through the normal path.
	scene.qa_reset(20261129)
	scene.qa_play_moves(12)
	expect(int(scene.get("game")["moves"]) == 12 or bool(scene.get("game")["over"]), "qa_play_moves makes 12 changing moves")
	expect((scene.get("history") as Array).size() == 12 or bool(scene.get("game")["over"]), "each QA move goes through undo history")

	# Text size: 100%, 125%, 150% scale every font; an unsupported value is 100%.
	var status: Label = scene.get("status_label")
	scene.qa_set_text_scale(1.5)
	expect(is_equal_approx(float(scene.get("text_scale")), 1.5), "the 150% text size applies")
	expect(status.get_theme_font_size("font_size") == 24, "a 16 px label is 24 px at 150%")
	scene.qa_set_text_scale(1.25)
	expect(status.get_theme_font_size("font_size") == 20, "a 16 px label is 20 px at 125%")
	scene.qa_set_text_scale(2.0)
	expect(is_equal_approx(float(scene.get("text_scale")), 1.0), "an unsupported text size falls back to 100%")
	expect(status.get_theme_font_size("font_size") == 16, "at 100% the status text is 16 px")

	var floor_ok: bool = true
	var scaled_ok: bool = true
	scene.qa_set_text_scale(1.5)
	var nodes: Array = _base_fonts(scene, [])
	expect(nodes.size() > 30, "the text size walk covers the whole UI (%d controls)" % nodes.size())
	for node in nodes:
		var base: int = int(node.get_meta("base_font"))
		if base < 16:
			floor_ok = false
		if int(node.call("get_theme_font_size", "font_size")) != roundi(float(base) * 1.5):
			scaled_ok = false
	expect(scaled_ok, "every base-sized control follows the 150% text size")
	scene.qa_set_text_scale(1.0)
	for node in _base_fonts(scene, []):
		if int(node.get_meta("base_font")) < 16:
			floor_ok = false
	expect(floor_ok, "every base font is at least 16 px")

	# The three size buttons: one selected, each at least 48 px tall.
	var sizes: Array = scene.get("text_size_buttons")
	expect(sizes.size() == 3, "the Text size control offers three sizes")
	for button in sizes:
		expect((button as Button).custom_minimum_size.y >= 48, "text size buttons are at least 48 px tall")
	scene.qa_set_text_scale(1.25)
	expect(is_equal_approx(float(scene.get("text_scale")), 1.25), "the 125% size is selected")

	scene.queue_free()
	await process_frame
	_cleanup()
	print("QA hooks: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
