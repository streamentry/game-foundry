extends SceneTree
## Debug autoplay and QA hooks. The autoplay is inert unless QA_AUTOPLAY is a
## positive integer; when it runs it makes real touch swipes and reports
## QA_AUTOPLAY_DONE. The QA hooks never write the player's save file.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const ENV: String = "QA_AUTOPLAY"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	Progress.delete_saved()
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	if OS.get_environment(ENV) != "":
		print("Autoplay: %s is set in this environment; inert checks skipped." % ENV)
	else:
		for value in ["", "0", "-3", "abc", "2.5"]:
			OS.set_environment(ENV, value)
			var app: Control = packed.instantiate()
			root.add_child(app)
			await create_timer(0.6).timeout
			expect(not app.autoplay_running and app.autoplay_made == 0, "autoplay is inert with %s=\"%s\"" % [ENV, value])
			expect(int(app.game["moves"]) == 0, "no moves are made with %s=\"%s\"" % [ENV, value])
			app.queue_free()
			await process_frame
		OS.set_environment(ENV, "")
		expect(not FileAccess.file_exists(Progress.FILE_PATH), "the inert runs wrote no save")

	await _qa_hooks(packed)
	if OS.get_environment(ENV) == "":
		await _autoplay_positive(packed)
	Progress.delete_saved()
	finish()


func _qa_hooks(packed: PackedScene) -> void:
	var app: Control = packed.instantiate()
	root.add_child(app)
	await process_frame
	app.qa_reset(20261129)
	var expected: Dictionary = Rules.new_game(20261129, {})
	expect(Rules.same(app.game["cells"], expected["cells"]) and int(app.game["moves"]) == 0, "qa_reset starts the deterministic run")
	app.qa_play_moves(5)
	expect(int(app.game["moves"]) == 5, "qa_play_moves makes exactly five changing moves (%d)" % int(app.game["moves"]))
	app.qa_play_moves(0)
	expect(int(app.game["moves"]) == 5, "qa_play_moves(0) changes nothing")
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "QA hooks never write the player's save file")
	app.queue_free()
	await process_frame


func _autoplay_positive(packed: PackedScene) -> void:
	OS.set_environment(ENV, "3")
	var app: Control = packed.instantiate()
	root.add_child(app)
	var waited: int = 0
	while not (app.autoplay_running == false and app.autoplay_made > 0) and waited < 600:
		await create_timer(0.1).timeout
		waited += 1
	expect(app.autoplay_made == 3, "with %s=3 the autoplay makes three touch swipes (made %d)" % [ENV, app.autoplay_made])
	expect(int(app.game["moves"]) == 3, "the autoplay moves are on the board (%d)" % int(app.game["moves"]))
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "the autoplay never writes the save")
	OS.set_environment(ENV, "")
	app.queue_free()
	await process_frame


func finish() -> void:
	print("Autoplay: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
