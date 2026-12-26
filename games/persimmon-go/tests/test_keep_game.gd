extends SceneTree
## Nothing is lost by a stray tap, Android's Back closes the sheet first and then leaves, and a
## backup round-trips the whole saved state. Prints checks=N failures=M.

const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
const QaStage = preload("res://scripts/qa_stage.gd")

var checks := 0
var failures := 0
var left := false


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Save.write(Save.defaults())
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 6:
		await process_frame
	scene.instant = true
	scene.quit_app = func() -> void: left = true
	QaStage.reset(scene, 5)
	QaStage.play(scene, 5)
	var log_before: Array = scene.st["log"].duplicate()
	var stray := -1
	for p in R.legal_moves(scene.st):
		stray = p
		break
	scene.tap_point(stray)
	expect(scene.st["log"] == log_before, "one stray tap places nothing")
	expect(Save.read()["log"] == log_before, "a stray tap is not saved as a move")
	scene.sheets.open_menu()
	for i in 3:
		await process_frame
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(scene.sheet_layer.get_child_count() == 0 and not left, "Back closes the open sheet and does not leave")
	scene._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(left, "Back with no sheet open saves and leaves")
	var text := Save.backup(scene.data)
	var back := Save.restore(text)
	expect(back["log"] == scene.data["log"] and back["mode"] == scene.data["mode"], "a backup carries the game")
	expect(back["pos_log"] == scene.data["pos_log"] and back["solved"] == scene.data["solved"], "a backup carries positions and solved ones")
	expect(back["records"] == scene.data["records"] and back["level"] == scene.data["level"], "a backup carries records and the opponent")
	expect(Save.restore("{\"game\": \"Someone else\", \"version\": 1, \"state\": {}}").is_empty(), "another game's backup is refused")
	expect(Save.restore("not a backup").is_empty(), "text that is no backup is refused")
	scene.queue_free()
	Save.write(Save.defaults())
	print("keep checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
