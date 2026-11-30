extends SceneTree
## The QA_AUTOPLAY hook: parsing, inert without the variable, and a real autoplay
## run that writes the done file (debug builds only).
const Progress = preload("res://scripts/progress.gd")
const MainScript = preload("res://scripts/main.gd")
const B = preload("res://tests/board_text.gd")
const DONE_PATH: String = "user://qa_autoplay_done.txt"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(30.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Autoplay test watchdog: run did not finish")
	quit(1)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if FileAccess.file_exists(DONE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DONE_PATH))


func _build() -> Node:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	return app


func _run() -> void:
	_cleanup()
	expect(MainScript.autoplay_moves("") == 0, "an empty QA_AUTOPLAY is off")
	expect(MainScript.autoplay_moves("abc") == 0, "a non-number QA_AUTOPLAY is off")
	expect(MainScript.autoplay_moves("0") == 0 and MainScript.autoplay_moves("-3") == 0, "zero or negative QA_AUTOPLAY is off")
	expect(MainScript.autoplay_moves("7") == 7, "a positive QA_AUTOPLAY is the move count")
	expect(MainScript.autoplay_moves("99999") == MainScript.AUTOPLAY_CAP, "QA_AUTOPLAY is capped")

	# Inert without the variable: nothing moves and no done file appears.
	OS.set_environment(MainScript.AUTOPLAY_ENV, "")
	var idle: Node = _build()
	await create_timer(1.5).timeout
	expect(int(idle.game["moves"]) == 0, "without QA_AUTOPLAY the game does not move by itself")
	expect(not FileAccess.file_exists(DONE_PATH), "without QA_AUTOPLAY no done file is written")
	idle.queue_free()
	await process_frame

	# Active run: four real touch swipes, then the done file reports them.
	if OS.is_debug_build():
		OS.set_environment(MainScript.AUTOPLAY_ENV, "4")
		var app: Node = _build()
		await create_timer(6.0).timeout
		expect(int(app.game["moves"]) == 4, "QA_AUTOPLAY=4 makes four changing moves (got %d)" % int(app.game["moves"]))
		expect(FileAccess.file_exists(DONE_PATH), "the done file is written")
		if FileAccess.file_exists(DONE_PATH):
			var text: String = FileAccess.get_file_as_string(DONE_PATH).strip_edges()
			expect(text == "moves=4", "the done file says moves=4 (got '%s')" % text)
		app.queue_free()
		await process_frame
		OS.set_environment(MainScript.AUTOPLAY_ENV, "")
	else:
		print("Autoplay active run skipped: not a debug build")
	# A run that ends early starts the next seeded run, so exactly N moves are made.
	if OS.is_debug_build():
		var dead: Node = _build()
		await process_frame
		await process_frame
		dead.game["grid"] = B.grid(["1 2 1 2", "2 1 2 1", "1 2 1 2", "2 1 2 1"])
		dead.game["over"] = true
		dead.game["moves"] = 0
		await dead._autoplay(3)
		expect(int(dead.game["moves"]) == 3, "a game-over board restarts the seeded run and makes 3 moves (got %d)" % int(dead.game["moves"]))
		var done_text: String = FileAccess.get_file_as_string(DONE_PATH).strip_edges() if FileAccess.file_exists(DONE_PATH) else ""
		expect(done_text == "moves=3", "the done file counts moves across the restart (got '%s')" % done_text)
		dead.queue_free()
		await process_frame
	_cleanup()
	print("Autoplay: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
