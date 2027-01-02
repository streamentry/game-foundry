## When the store may be asked to show its rating prompt: after finished notes on three days,
## once a release, and only over a finished note with nothing but its own card on top.
extends SceneTree

const Display = preload("res://scripts/kit/display.gd")
const Bridge = preload("res://scripts/foundry/review_bridge.gd")
const R = preload("res://scripts/rules.gd")

const SAVE := "user://playtest_v1.json"
const GATE := "user://foundry_review_gate.json"
const OWN_GATE := "user://review_test.json"
const MAIN := "res://scenes/main.tscn"

var failures := 0
var checks := 0
var asked := 0


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("review test watchdog")
		quit(1))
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


func rest(seconds: float) -> void:
	await create_timer(seconds).timeout


func clear() -> void:
	for p in [SAVE, GATE, OWN_GATE]:
		for path in [p, p + ".tmp"]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func open_scene() -> Node:
	var scene: Node = load(MAIN).instantiate()
	root.add_child(scene)
	await settle()
	if not ("review" in scene):
		print("FAIL: the game has no review bridge")
		quit(1)
		return null
	scene.review = Bridge.new(OWN_GATE, func() -> bool:
		asked += 1
		return true)
	scene.review.load_state()
	return scene


func close_scene(scene: Node) -> void:
	scene.queue_free()
	await settle(2)


## Types every missing letter through the game's own keys, a clue at a time like a player (the
## screen settles in between, as it rebuilds the answer slots for each clue).
func solve(scene: Node) -> void:
	var items: Array = scene.puzzle()["items"]
	for i in items.size():
		await settle(2)
		scene.pick(i)
		await settle(2)
		for k in items[i]["answer"].length():
			if scene.a[i][k] == " ":
				scene.set_cursor(k)
				scene.type_letter(items[i]["answer"][k])


func tap(scene: Node) -> void:
	var event := InputEventMouseButton.new()
	event.pressed = true
	scene._input(event)


func run() -> void:
	clear()
	Display.clear_saved()
	var scene: Node = await open_scene()
	if scene == null:
		return
	scene.level(0)
	var today: int = Bridge.local_day_ordinal()
	scene.review.record_completion(1, today - 2)
	scene.review.record_completion(2, today - 1)

	await solve(scene)
	check(R.complete(scene.puzzle(), scene.a), "the note is finished")
	check(scene.review.completions() == 3, "one finished note is one more completion (%d)" % scene.review.completions())
	check(not scene._review_rest.is_stopped(), "a finished note starts the pause")
	tap(scene)
	check(scene._review_rest.is_stopped(), "a tap puts the request off")
	await rest(1.2)   # the "revealed" card arrives after its short ceremony

	# From here the gate is ready to ask; only the screen holds it back.
	scene._open_menu()
	await settle(2)
	scene._ask_for_review()
	check(asked == 0, "no request over the Menu")
	scene._open_notebook()
	await settle(2)
	scene._ask_for_review()
	check(asked == 0, "no request over the Notebook")
	scene._close_sheets()

	scene.undo()
	scene._ask_for_review()
	check(asked == 0, "no request over a note that is still open")
	await solve(scene)
	check(scene.review.completions() == 3, "undo and redo of the last letter count nothing (%d)" % scene.review.completions())
	check(scene._review_rest.is_stopped(), "undo and redo do not start a new pause")

	# The same after a restart of the app.
	scene.undo()
	await close_scene(scene)
	scene = await open_scene()
	check(not R.complete(scene.puzzle(), scene.a), "the undone note is still open after a restart")
	await solve(scene)
	check(scene.review.completions() == 3, "a restart does not make the last letter count twice (%d)" % scene.review.completions())
	await close_scene(scene)
	scene = await open_scene()
	check(R.complete(scene.puzzle(), scene.a), "the finished note reopens finished")
	check(scene.review.completions() == 3 and scene._review_rest.is_stopped(), "opening a finished note counts nothing")

	# The real pause, over the note's own card.
	scene.level(1)
	await solve(scene)
	check(scene.review.completions() == 4, "the next note counts (%d)" % scene.review.completions())
	await rest(2.9)
	check(scene.sheet_layer.find_child("RevealedCard", true, false) != null, "the revealed card is up")
	check(asked == 0, "the pause is counted from the card")
	await rest(1.3)
	check(asked == 1, "one request after the card has rested (%d)" % asked)

	# Restart and solve again is a new round; the release has had its one request.
	scene.restart_note()
	await solve(scene)
	check(scene.review.completions() == 5, "a note solved again from empty counts (%d)" % scene.review.completions())
	scene._ask_for_review()
	check(asked == 1, "never a second request in this version (%d)" % asked)

	await close_scene(scene)
	clear()
	Display.clear_saved()
	print("acrostic review checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
