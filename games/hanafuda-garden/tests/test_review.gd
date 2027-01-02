## When the store may be asked to show its rating prompt: after finished rounds on three days,
## once a release, and only over a finished round with nothing on top.
extends SceneTree

const Display = preload("res://scripts/kit/display.gd")
const Bridge = preload("res://scripts/foundry/review_bridge.gd")

const SAVE := "user://playtest_v1.json"
const GATE := "user://foundry_review_gate.json"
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
	for p in [SAVE, GATE]:
		for path in [p, p + ".tmp"]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func open_game() -> Node:
	var scene = load(MAIN).instantiate()
	root.add_child(scene)
	await settle()
	return scene


## The game's own review state, with the store's call replaced by a count.
func count_requests(scene: Node) -> void:
	scene.review = Bridge.new(GATE, func() -> bool:
		asked += 1
		return true)
	scene.review.load_state()


func finish_round(scene: Node) -> void:
	for _i in range(200):
		if scene.phase == "round_end":
			break
		scene.qa_play_moves(1)
	check(scene.phase == "round_end", "the round is finished")


func run() -> void:
	clear()
	Display.clear_saved()
	var scene = await open_game()
	count_requests(scene)
	var today: int = Bridge.local_day_ordinal()
	scene.review.record_completion(1, today - 2)
	scene.review.record_completion(2, today - 1)

	scene.qa_reset(7)
	scene.qa_play_moves(1)
	check(scene.phase != "round_end", "the round is still open after one move")
	scene._ask_for_review()
	check(asked == 0, "no request while the round is unfinished")
	check(scene._review_rest.is_stopped(), "no pause runs over an open round")

	finish_round(scene)
	check(scene.review.completions() == 3, "one finished round is one more completion (%d)" % scene.review.completions())
	check(not scene._review_rest.is_stopped(), "a finished round starts the pause")

	var key := InputEventKey.new()
	key.keycode = KEY_SHIFT
	key.pressed = true
	root.push_input(key)
	check(scene._review_rest.is_stopped(), "a key or tap puts the request off")

	scene._open_menu()
	await settle(2)
	scene._ask_for_review()
	check(asked == 0, "no request over the Menu")
	scene._close_sheets()
	await settle(2)
	scene._ask_for_review()
	check(asked == 0, "no request once the round-end card is gone")

	scene.deal()
	scene._ask_for_review()
	check(asked == 0, "no request over the next, unfinished round")
	finish_round(scene)
	check(scene.review.completions() == 4, "the next round counts too (%d)" % scene.review.completions())
	scene._review_rest.timeout.emit()
	check(asked == 1, "one request when the pause ends over a finished round (%d)" % asked)

	scene.deal()
	finish_round(scene)
	scene._review_rest.timeout.emit()
	check(asked == 1, "never a second request in this version (%d)" % asked)

	# The rest of the match, then reopening: the last round is not counted again.
	while scene.round_index < scene.ROUNDS:
		scene.deal()
		finish_round(scene)
	var played: int = scene.review.completions()
	check(played == 8, "every round of the match counts once (%d)" % played)
	scene.deal()
	check(scene.phase == "finished", "the match is over")
	check(scene.review.completions() == played, "the match summary is not another completion")
	scene.queue_free()
	await settle(2)
	var again = await open_game()
	check(again.phase == "finished", "the finished match reopens")
	check(again.review.completions() == played, "the game loads the count at start and reopening adds none (%d)" % again.review.completions())
	again.queue_free()
	await settle(2)

	clear()
	Display.clear_saved()
	print("hanafuda review checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
