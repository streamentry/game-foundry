extends SceneTree
## Hints that know the way: the real scene is played by hints alone on deals the solver wins,
## every hint is legal, the first hint of a won deal is sure, a stuck table gets no hint, the
## hint line is dropped by undo, restart and a new deal, and a failed search, or one the time cap
## ends, falls back to a guess that says so.
##
## Play caps each hint search at HINT_TIME_MS of wall-clock time, so on a slow or busy machine the
## same deal can get a sure hint or a guess. The checks of what the search finds (a)-(e) lift that
## cap so only the node budget, which does not depend on machine speed, ends a search; (f) and (g)
## run with the play cap and with no time at all.
const R = preload("res://scripts/rules.gd")
const WON_DEALS := [2, 3, 4, 5, 6, 8, 9]
## Ten minutes: the node budget always ends a search long before this does.
const NO_TIME_CAP_MS := 600000
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(280.0)
	watchdog.timeout.connect(func() -> void:
		push_error("hint path watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://pyramid_v1.json", "user://pyramid_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _mk(pyr: Dictionary, stock: Array = [], waste: Array = [], passes: int = 3) -> Dictionary:
	var slots: Array = []
	for i in R.PYR:
		slots.append(pyr.get(i, -1))
	return {"pyr": slots, "stock": stock, "waste": waste, "passes": passes}


## Plays hints only until the deal is won, the hints run out or 200 steps pass.
## Returns [won, illegal_count, first_hint_sure, steps].
func _play_by_hints(scene: Node, n: int, times: Array) -> Array:
	scene.new_deal(n)
	var illegal := 0
	var steps := 0
	var first_sure := true
	while not scene.done and steps < 200:
		var t0 := Time.get_ticks_usec()
		scene.hint()
		times.append(Time.get_ticks_usec() - t0)
		if steps == 0:
			first_sure = scene.hint_sure
		var m: Dictionary = scene.hint_move
		if m.is_empty():
			break
		if not R.can_move(scene.st, m):
			illegal += 1
			break
		scene._try(m, -1)
		steps += 1
	return [R.won(scene.st), illegal, first_sure, steps]


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(5)

	# (a)-(c) Hint-only play on deals the solver wins, with the search bounded by its node budget.
	expect(scene.hint_time_ms == scene.HINT_TIME_MS, "play caps a hint search at %d ms" % scene.HINT_TIME_MS)
	scene.hint_time_ms = NO_TIME_CAP_MS
	var times: Array = []
	var won_count := 0
	var attempted := 0
	var illegal_total := 0
	var unsure: Array = []
	for n in WON_DEALS:
		if R.solve(R.deal(n), 30000).is_empty():
			print("test_hint_path: skipped deal %d, the solver does not win it within 30000 steps" % n)
			continue
		attempted += 1
		var r: Array = _play_by_hints(scene, n, times)
		if r[0]:
			won_count += 1
		illegal_total += r[1]
		if not r[2]:
			unsure.append(n)
	expect(won_count >= 6, "hints alone win at least 6 of the solvable deals (won %d of %d)" % [won_count, attempted])
	expect(illegal_total == 0, "every hint move is legal before it is played")
	expect(unsure.is_empty(), "the first hint is sure on every solvable deal (a guess on deals %s of the %d)" % [str(unsure), attempted])

	# (c) Explicit check on deal 9: sure at the start, and no fallback phrase.
	scene.new_deal(9)
	scene.hint()
	expect(scene.hint_sure and not scene.why_text.contains("No sure way out"), "a hint on a solvable deal is sure and has no fallback note")
	expect(scene.why_text != "" and not scene.hint_line.is_empty(), "the solver line is kept after a sure hint")
	var replay: Dictionary = scene.st
	var replay_ok := true
	for m in scene.hint_line:
		replay_ok = replay_ok and R.can_move(replay, m)
		replay = R.apply(replay, m)
	expect(replay_ok and R.won(replay), "the kept line replays to a win from the current position")

	# (d) A stuck table gets no hint and says so.
	var sn := R.stuck_deal(1)
	expect(sn != -1, "a stuck deal exists for the check")
	scene.new_deal(sn)
	scene.st = R.exhaust(R.deal(sn))
	scene.undo_stack.clear()
	scene.done = false
	scene.sel = -1
	scene.hint()
	expect(scene.hint_move.is_empty(), "a stuck table gets no hint move")
	expect(scene.why_text == "No moves left. Undo, or start a new deal.", "a stuck table shows the no-moves text")
	expect(scene.status.text.contains("No moves"), "the status line says there are no moves")

	# (e) Undo, restart and a new deal clear the hint line.
	scene.new_deal(9)
	scene.hint()
	scene._try(scene.hint_move, -1)
	expect(not scene.hint_line.is_empty() and scene.hint_line_key == R.key(scene.st), "playing the hinted move moves the line along")
	scene.undo()
	expect(scene.hint_line.is_empty(), "undo clears the hint line")
	scene.hint()
	scene._try(scene.hint_move, -1)
	scene.restart_deal()
	expect(scene.hint_line.is_empty(), "restart clears the hint line")
	scene.new_deal(9)
	scene.hint()
	expect(not scene.hint_line.is_empty(), "a hint on deal 9 caches a line")
	scene.new_deal(9)
	expect(scene.hint_line.is_empty(), "a new deal clears the hint line")

	# (f) Failed search: a guess that says there is no sure way out. Play's time cap from here on.
	scene.hint_time_ms = scene.HINT_TIME_MS
	scene.new_deal(9)
	scene.st = _mk({21: 5, 22: 6, 23: 12}, [30, 31, 32], [])
	scene.undo_stack.clear()
	scene.done = false
	scene._clear_hint_line()
	scene.hint_failed_key = R.key(scene.st)
	scene.hint()
	expect(not scene.hint_sure, "a guess after a failed search is not sure")
	expect(scene.why_text.contains("No sure way out found from here; Undo may help."), "the guess says no sure way out was found")
	expect(not scene.hint_move.is_empty() and R.can_move(scene.st, scene.hint_move), "the guess is a legal move")

	# (g) The time cap ends the search: with no time at all, deal 9, which the search wins in a few
	# milliseconds, gets a guess that says so.
	scene.hint_time_ms = 0
	scene.new_deal(9)
	scene.hint()
	expect(not scene.hint_sure and scene.hint_line.is_empty(), "a search the time cap ends gives no sure hint")
	expect(scene.why_text.contains("No sure way out found from here; Undo may help."), "the capped search's guess says no sure way out was found")
	expect(not scene.hint_move.is_empty() and R.can_move(scene.st, scene.hint_move), "the capped search's guess is a legal move")
	scene.hint_time_ms = scene.HINT_TIME_MS

	# (h) Time per hint, from the hint-only play in (a).
	times.sort()
	var median_ms := 0.0
	if not times.is_empty():
		median_ms = float(times[times.size() / 2]) / 1000.0
	print("test_hint_path: median time per hint %.2f ms over %d hints" % [median_ms, times.size()])

	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_hint_path: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
