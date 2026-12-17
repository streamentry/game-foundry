extends SceneTree
## Hints follow a sure way out. On real deals the hinted moves, played by taps, win most
## deals; the solver line is reused while the player follows it; undo, restart and a new deal
## drop it; a hint with no sure way out says so; and hints stay fast.
const R = preload("res://scripts/rules.gd")
const FALLBACK := "No sure way out found from here; Undo may help."
const NO_MOVES := "No moves left. Undo, or start the deal again."
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(200.0)
	watchdog.timeout.connect(func() -> void:
		push_error("hint watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://freecell_v1.json", "user://freecell_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


## Plays a move the way a player's taps do: the first tap clears the lit hint, then the
## selection is made and the move is tried.
func _follow(scene: Node, m: Dictionary) -> void:
	scene.hint_move = {}
	scene.sel = {"from": m["from"], "i": m["i"], "n": m["n"]}
	scene._try(m, -1)


func _same(a: Dictionary, b: Dictionary) -> bool:
	return a["from"] == b["from"] and a["i"] == b["i"] and a["to"] == b["to"] and a["j"] == b["j"] and a["n"] == b["n"]


## With the cap on, a hint where no sure line is found returns within the cap (plus slack),
## and asking again from the same position does not search again.
func _check_cap(scene: Node) -> void:
	scene.hint_ms = 400
	scene.new_deal(1)
	var t0 := Time.get_ticks_msec()
	scene.hint()
	var spent := Time.get_ticks_msec() - t0
	expect(spent < 900, "a capped hint answers in under 0.9 s (%d ms)" % spent)
	var solves: int = scene.hint_solves
	if not scene.hint_sure:
		scene.hint()
		expect(scene.hint_solves == solves, "an unsure position is not searched twice")
	scene.hint_ms = 0


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(5)
	# The time cap (hint_ms) is checked on its own below; the play-through counts solver
	# steps only, so its results do not depend on how fast this machine is.
	var cap: int = scene.hint_ms
	expect(cap > 0 and cap <= 500, "a hint's search is capped at half a second or less (%d ms)" % cap)
	scene.hint_ms = 0

	# Eight deals, played only by hints. Every hint is legal, the fallback text matches the
	# hint_sure flag, and a deal won by hints alone used sure hints only.
	var won_by_hint := 0
	var times: Array = []
	for n in range(1, 9):
		scene.new_deal(n)
		var all_sure := true
		for k in 250:
			var t0 := Time.get_ticks_usec()
			scene.hint()
			times.append((Time.get_ticks_usec() - t0) / 1000.0)
			var m: Dictionary = scene.hint_move
			if R.legal_moves(scene.st).is_empty():
				# A dead end: no hint can help, and the hint says so.
				expect(m.is_empty() and scene.why_text == NO_MOVES, "deal %d dead end says no moves left" % n)
				break
			var legal := not m.is_empty() and R.can_move(scene.st, m)
			expect(legal, "deal %d hint %d is a legal move" % [n, k])
			if not legal:
				break
			all_sure = all_sure and scene.hint_sure
			expect(scene.why_text.contains(FALLBACK) == (not scene.hint_sure), "deal %d hint %d says the fallback only when unsure" % [n, k])
			_follow(scene, m)
			if scene.done:
				break
		var won: bool = scene.done and R.won(scene.st)
		if won:
			won_by_hint += 1
			expect(all_sure, "deal %d was won with sure hints only" % n)
	expect(won_by_hint >= 6, "hints alone win at least 6 of 8 deals (%d)" % won_by_hint)
	times.sort()
	var median: float = times[times.size() / 2]
	var worst: float = times[times.size() - 1]
	print("hint timing over %d hints: median %.2f ms, max %.2f ms; deals won by hint only: %d of 8" % [times.size(), median, worst, won_by_hint])
	expect(median < 150.0, "a hint takes a median under 150 ms (%.2f ms)" % median)

	# The cache: following the hinted line reuses it, so the solver does not run again.
	scene.new_deal(2)
	scene.hint()
	expect(scene.hint_sure, "deal 2 has a sure hint")
	var solves := int(scene.hint_solves)
	var first: Dictionary = scene.hint_move
	_follow(scene, first)
	scene.hint()
	expect(scene.hint_solves == solves, "a hint that follows the line reuses the cache")
	expect(scene.hint_sure and R.can_move(scene.st, scene.hint_move), "the cached hint is a legal sure move")

	# A different move from the hinted one drops the line, so the next hint solves again.
	scene.new_deal(2)
	scene.hint()
	solves = int(scene.hint_solves)
	var hinted: Dictionary = scene.hint_move
	var other := {}
	for m in R.legal_moves(scene.st):
		if not _same(m, hinted):
			other = m
			break
	expect(not other.is_empty(), "deal 2 has another legal move to play")
	_follow(scene, other)
	scene.hint()
	expect(scene.hint_solves == solves + 1, "a different move makes the hint solve again")

	# Undo and restart clear the cached line.
	scene.new_deal(2)
	scene.hint()
	_follow(scene, scene.hint_move)
	expect(not scene.hint_line.is_empty(), "the line is kept after a hinted move")
	scene.undo()
	expect(scene.hint_line.is_empty(), "undo clears the cached line")
	scene.hint()
	scene.restart_deal()
	expect(scene.hint_line.is_empty(), "restart clears the cached line")

	# A new deal clears it too.
	scene.hint()
	scene.new_deal(2)
	expect(scene.hint_line.is_empty(), "a new deal clears the cached line")

	# With no legal move, the hint says so.
	scene.new_deal(11982)
	if scene.stuck():
		scene.hint()
		expect(scene.hint_move.is_empty() and scene.why_text == NO_MOVES, "a stuck deal says there are no moves left")

	_check_cap(scene)

	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_hint_path: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
