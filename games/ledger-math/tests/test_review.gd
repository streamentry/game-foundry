## When the store may be asked to show its rating prompt: after balanced pages on three days,
## once a release, and only over a balanced page with nothing but its own card on top.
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


## Fills every empty square through the game's own taps.
func solve(scene: Node) -> void:
	scene.qa_play_moves(scene.assign.size())


func tap(scene: Node) -> void:
	var event := InputEventMouseButton.new()
	event.pressed = true
	scene._input(event)


func count(scene: Node) -> int:
	return scene.review.completions()


func run() -> void:
	clear()
	Display.clear_saved()
	var scene: Node = await open_scene()
	if scene == null:
		return
	var today: int = Bridge.local_day_ordinal()
	scene.review.record_completion(1, today - 2)
	scene.review.record_completion(2, today - 1)

	solve(scene)
	check(scene.is_done(), "today's page balances")
	check(count(scene) == 3, "one balanced page is one more completion (%d)" % count(scene))
	check(not scene._review_rest.is_stopped(), "a balanced page starts the pause")
	check(scene.sheet_layer.find_child("SummaryCard", true, false) != null, "the balanced card is up")
	tap(scene)
	check(scene._review_rest.is_stopped(), "a tap puts the request off")

	# From here the gate is ready to ask; only the screen holds it back.
	for sheet in ["_open_menu", "_open_help", "_open_pages"]:
		scene.call(sheet)
		await settle(2)
		scene._ask_for_review()
		check(asked == 0, "no request over a sheet (%s)" % sheet)
		scene.sheets.close_all()

	scene.undo()
	solve(scene)
	check(count(scene) == 3 and scene._review_rest.is_stopped(), "a balanced page cannot be undone into a second count")

	scene.new_practice(0)
	scene._ask_for_review()
	check(asked == 0, "no request over a page that is still open")

	# Undo and redo inside one page still end in one count, and the real pause asks once.
	scene.qa_play_moves(scene.assign.size() - 1)
	scene.undo()
	solve(scene)
	check(scene.is_done() and count(scene) == 4, "the next page counts once (%d)" % count(scene))
	await rest(3.0)
	check(asked == 1, "one request after the balanced card has rested (%d)" % asked)

	scene.next_page()
	solve(scene)
	check(count(scene) == 5, "every page counts (%d)" % count(scene))
	scene._ask_for_review()
	check(asked == 1, "never a second request in this version (%d)" % asked)

	# Reopening a balanced page, now or after a restart of the app, counts nothing.
	scene.open_today()
	check(scene.is_done() and count(scene) == 5, "today's page reopens balanced and is not counted again (%d)" % count(scene))
	await close_scene(scene)
	scene = await open_scene()
	check(scene.is_done() and count(scene) == 5, "after a restart nothing is counted again (%d)" % count(scene))
	check(scene._review_rest.is_stopped(), "opening the app starts no pause")

	await close_scene(scene)
	clear()
	Display.clear_saved()
	print("ledger review checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
