extends SceneTree
## "Show me" on the real scene: after a wrong first move of each of the 100 puzzles, the Hint
## button (it reads "Show me") plays the other side's answer on the board only. The puzzle and
## its save do not change, Retry returns to the starting position, and Undo, another puzzle or a
## language change each end the show at once.
const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/puzzles.gd")
const Session = preload("res://scripts/session.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(400.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: show me watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://chess_puzzles_v1.json", "user://chess_puzzles_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## The first legal move that the game counts as wrong (checked on a session of its own).
func _wrong_move(p: Dictionary) -> int:
	var probe := Session.new()
	probe.start(p)
	for m in probe.legal_moves():
		# A tap can only make the move the board maps to: a promotion is the queen.
		if R.promo_of(m) != 0 and R.promo_of(m) != R.QUEEN:
			continue
		probe.start(p)
		if probe.play(m)["result"] == "wrong":
			return m
	return -1


func _wrong(scene: Node, p: Dictionary) -> bool:
	var m := _wrong_move(p)
	if m < 0:
		return false
	scene.tap_square(R.from_of(m))
	scene.tap_square(R.to_of(m))
	return scene.sess.phase == "wrong"


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 3:
		await process_frame
	for i in P.count():
		var p := P.get_puzzle(i)
		var tag := str(p["id"])
		scene.qa_open(tag)
		var start_fen := R.to_fen(scene.sess.pos)
		expect(_wrong(scene, p), "%s: a wrong first move is made" % tag)
		if scene.sess.phase != "wrong":
			continue
		var before: Dictionary = scene.sess.to_dict()
		expect(scene.hint_btn.text == "Show me" and not scene.hint_btn.disabled, "%s: the button reads Show me" % tag)
		scene.hint_btn.pressed.emit()
		expect(scene.showing(), "%s: Show me is playing" % tag)
		expect(scene.status.text != "", "%s: the show says what happens" % tag)
		expect(scene.sess.to_dict() == before, "%s: the puzzle and its save are unchanged" % tag)
		scene.key_btn.pressed.emit()
		expect(scene.sess.phase == "play" and R.to_fen(scene.sess.pos) == start_fen and not scene.showing(), "%s: Retry returns to the starting position" % tag)
	# Each way out ends a show at once.
	scene.qa_open("m1-04")
	_wrong(scene, P.get_puzzle(P.index_of("m1-04")))
	scene.hint_btn.pressed.emit()
	expect(scene.showing(), "a show runs before the exit tests")
	scene.undo()
	expect(not scene.showing() and scene.sess.phase == "play", "Undo ends a show")
	_wrong(scene, P.get_puzzle(P.index_of("m1-04")))
	scene.hint_btn.pressed.emit()
	scene.qa_open("m2-03")
	expect(not scene.showing(), "opening another puzzle ends a show")
	_wrong(scene, P.get_puzzle(P.index_of("m2-03")))
	scene.hint_btn.pressed.emit()
	scene.set_language("")
	expect(not scene.showing(), "a language change ends a show")
	scene.queue_free()
	await process_frame
	_clean()
	print("test_show_me: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
