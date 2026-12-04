extends SceneTree
## A save that cannot be read starts a fresh orbit and says so; the fresh orbit is saved,
## so the next launch is not reported as recovered again.
const Progress = preload("res://scripts/progress.gd")
const Main = preload("res://scripts/main.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Progress.remove_files()
	var garbage := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	garbage.store_string("{not json")
	garbage.close()
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	expect(app.status_label.text == Main.MSG_RECOVERED, "unreadable save shows the recovered message")
	app.queue_free()
	await process_frame
	expect(not bool(Progress.load_saved()["recovered"]), "fresh orbit was saved, so the next load is not recovered")
	Progress.remove_files()
	print("Recovered: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
