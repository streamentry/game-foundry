## When the store may be asked to show its rating prompt: after finished figures on three days,
## once a release, and only over a finished figure with nothing on top.
extends SceneTree

const Display = preload("res://scripts/kit/display.gd")
const Bridge = preload("res://scripts/foundry/review_bridge.gd")

const SAVE := "user://playtest_v1.json"
const GATE := "user://foundry_review_gate.json"
const OWN_GATE := "user://review_test.json"
const MAIN := "res://scenes/main.tscn"

var failures := 0
var checks := 0
var asked := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)
		print("FAIL: " + what)


func settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func clear() -> void:
	for p in [SAVE, GATE, OWN_GATE]:
		for path in [p, p + ".tmp"]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func run() -> void:
	clear()
	Display.clear_saved()
	var scene = load(MAIN).instantiate()
	root.add_child(scene)
	await settle()
	scene.review = Bridge.new(OWN_GATE, func() -> bool:
		asked += 1
		return true)
	scene.review.load_state()
	var today: int = Bridge.local_day_ordinal()
	scene.review.record_completion(1, today - 2)
	scene.review.record_completion(2, today - 1)
	scene._ask_for_review()
	check(asked == 0, "no request over a figure that is still open")

	scene.qa_mode("win")
	await settle()
	check(scene.is_done(), "the figure is finished")
	check(scene.review.completions() == 3, "one finished figure is one more completion (%d)" % scene.review.completions())
	check(not scene._review_rest.is_stopped(), "a finished figure starts the pause")

	var tap := InputEventMouseButton.new()
	tap.pressed = true
	scene._input(tap)
	check(scene._review_rest.is_stopped(), "a tap puts the request off")

	scene.sheets.open_menu()
	await settle(2)
	scene._ask_for_review()
	check(asked == 0, "no request over the Menu")
	scene.sheets.close()
	await settle(2)

	scene.set_language("de")
	scene.relocalize()
	await settle(2)
	check(scene._review_rest.is_inside_tree(), "the pause survives a change of language")

	scene._ask_for_review()
	scene._ask_for_review()
	check(asked == 1, "one request over a finished figure, never a second in this version (%d)" % asked)

	scene.queue_free()
	await settle(2)
	clear()
	Display.clear_saved()
	print("tangram review checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
