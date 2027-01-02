extends SceneTree
## When the store may be asked to show its rating prompt: after finished games on three days,
## once a release, and only over a finished game with no Menu or Help on top. Games against a
## neighbour and two-player games both count.
const R = preload("res://scripts/rules.gd")
const Display = preload("res://scripts/kit/display.gd")
const Bridge = preload("res://scripts/foundry/review_bridge.gd")
const SAVE := "user://playtest_v1.json"
const GATE := "user://foundry_review_gate.json"
var checks: int = 0
var failures: int = 0
var asked: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("review watchdog")
		quit(1))
	call_deferred("_run")


func _clear() -> void:
	for p in [SAVE, GATE]:
		for path in [p, p + ".tmp"]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _open() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	return scene


## The game's own review state, with the store's call replaced by a count.
func _count_requests(scene: Node) -> void:
	scene.review = Bridge.new(GATE, func() -> bool:
		asked += 1
		return true)
	scene.review.load_state()


## Plays the game on screen to its end through the pit taps.
func _play_out(scene: Node) -> void:
	scene.set_landing_preview(false)
	var guard := 0
	while not scene.finished and guard < 2000:
		scene._on_pit(int(R.legal(scene.board, scene.turn)[0]))
		guard += 1
	expect(scene.finished, "the game is finished")


func _run() -> void:
	_clear()
	Display.clear_saved()
	var scene: Node = await _open()
	_count_requests(scene)
	var today: int = Bridge.local_day_ordinal()
	scene.review.record_completion(1, today - 2)
	scene.review.record_completion(2, today - 1)

	scene.qa_reset(5)
	scene.set_landing_preview(false)
	scene._on_pit(int(R.legal(scene.board, 0)[0]))
	scene._ask_for_review()
	expect(not scene.finished and asked == 0, "no request while the game is unfinished")
	expect(scene._review_rest.is_stopped(), "no pause runs over an open game")

	_play_out(scene)
	expect(scene.review.completions() == 3, "one finished game is one more completion (%d)" % scene.review.completions())
	expect(not scene._review_rest.is_stopped(), "a finished game starts the pause")

	var key := InputEventKey.new()
	key.keycode = KEY_SHIFT
	key.pressed = true
	root.push_input(key)
	expect(scene._review_rest.is_stopped(), "a key or tap puts the request off")

	scene._open_menu(false)
	scene._ask_for_review()
	expect(asked == 0, "no request over the Menu")
	scene.open_help()
	scene._ask_for_review()
	expect(asked == 0, "no request over Help")
	scene._close_sheets()

	# The second game is for two players on one phone.
	scene.choose_opponent(3)
	scene._close_sheets()
	scene._start_game()
	scene._ask_for_review()
	expect(asked == 0, "no request over the next, open game")
	_play_out(scene)
	expect(scene.two_players() and scene.review.completions() == 4, "a two-player game counts too (%d)" % scene.review.completions())
	expect(scene.sheet_layer.get_child_count() > 0, "the result card is up")
	scene._review_rest.timeout.emit()
	expect(asked == 1, "one request when the pause ends over the result card (%d)" % asked)

	scene._start_game()
	_play_out(scene)
	scene._close_sheets()
	scene._review_rest.timeout.emit()
	expect(asked == 1, "never a second request in this version (%d)" % asked)
	var played: int = scene.review.completions()
	expect(played == 5, "each finished game counts once (%d)" % played)

	# Close the app on the finished board and open it again.
	scene.queue_free()
	await process_frame
	var again: Node = await _open()
	expect(again.finished, "the finished board reopens")
	expect(again.review.completions() == played, "the game loads the count at start and reopening adds none (%d)" % again.review.completions())
	again.queue_free()
	await process_frame

	# A saved game whose next move, the computer's, ends it: counted although it runs during start.
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"board":[4,4,4,4,4,4,0,0,0,0,0,0,1,23],"turn":1,"stones":4,"opponent":0,"moves":30,"coach":3}}')
	f.close()
	var resumed: Node = await _open()
	expect(resumed.finished, "the computer's move finishes the resumed game")
	expect(resumed.review.completions() == played + 1, "a game finished during start counts (%d)" % resumed.review.completions())
	resumed.queue_free()
	await process_frame

	_clear()
	Display.clear_saved()
	print("mancala review checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
