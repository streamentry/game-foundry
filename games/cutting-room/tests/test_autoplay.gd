extends SceneTree
## Autoplay hook: inert without QA_AUTOPLAY, and with QA_AUTOPLAY=4 it makes
## exactly four changing moves by real touch swipes on a debug build.
const Progress = preload("res://scripts/progress.gd")
const QaAutoplay = preload("res://scripts/qa_autoplay.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	OS.unset_environment("QA_AUTOPLAY")
	expect(QaAutoplay.autoplay_count() == 0, "no QA_AUTOPLAY means no autoplay")
	var idle = packed.instantiate()
	root.add_child(idle)
	await create_timer(1.5).timeout
	expect(int(idle.game["moves"]) == 0, "without QA_AUTOPLAY the game does not move by itself")
	idle.queue_free()
	await process_frame

	for raw in ["0", "-3", "abc", ""]:
		OS.set_environment("QA_AUTOPLAY", raw)
		expect(QaAutoplay.autoplay_count() == 0, "QA_AUTOPLAY=%s is inert" % raw)

	OS.set_environment("QA_AUTOPLAY", "4")
	expect(QaAutoplay.autoplay_count() == 4, "QA_AUTOPLAY=4 is read as four moves")
	var app = packed.instantiate()
	root.add_child(app)
	var waited: float = 0.0
	while int(app.game["moves"]) < 4 and waited < 20.0:
		await create_timer(0.1).timeout
		waited += 0.1
	await create_timer(0.5).timeout
	expect(int(app.game["moves"]) == 4, "autoplay makes exactly four moves, got %d" % int(app.game["moves"]))
	expect(int(app.game["history"].size()) == 4, "each autoplay move is an undoable history step")
	OS.unset_environment("QA_AUTOPLAY")
	app.queue_free()
	await process_frame
	_cleanup()
	print("Autoplay: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
