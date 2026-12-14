extends SceneTree
## The computer's last move trail on the real scene: after the computer hands the table back,
## each point it left carries a ringed dot and each point it landed on a gold diamond, and
## the accessibility names say so. A bar entry marks the computer's bar. The first tap of a
## checker, a die or a point, a Hint and a new game clear it. The trail is never saved.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("last move watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://backgammon_v1.json", "user://backgammon_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


## Finds a table where you have the turn, the computer has just moved and you have a legal move.
func _after_computer(scene: Node, from_seed: int) -> bool:
	for n in range(from_seed, from_seed + 60):
		scene.auto_move = false
		scene.qa_reset(n)
		scene.qa_play_turns(1)
		if scene.my_turn() and not scene.last_cpu_steps.is_empty() and not scene.legal_cache.is_empty():
			return true
	return false


## A 26-slot count row from [pip, count] pairs.
func _rows(pairs: Array) -> Array:
	var row: Array = []
	row.resize(26)
	row.fill(0)
	for pr in pairs:
		row[pr[0]] = pr[1]
	return row


func _any_cpu_mark(board) -> bool:
	if board.bar_cpu.cpu_from:
		return true
	for p in range(1, 25):
		if board.cells[p].cpu_from or board.cells[p].cpu_to:
			return true
	return false


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(5)
	# After a computer turn: the trail is recorded, shown, and named on the board.
	expect(_after_computer(scene, 1), "found a table just after a computer turn")
	await _settle(2)
	var trail: Array = scene.last_cpu_steps.duplicate(true)
	var board = scene.board
	expect(not trail.is_empty(), "the computer's turn is recorded (%d steps)" % trail.size())
	expect(scene.cpu_trail_shown() and scene.my_turn(), "the trail shows once the table is back with you")
	var came_from := {}
	var went_to := {}
	for e in trail:
		came_from[e["from"]] = true
		went_to[e["to"]] = true
	for e in trail:
		var f: int = e["from"]
		var t: int = e["to"]
		if f == -1:
			expect(board.bar_cpu.cpu_from and board.bar_cpu.accessibility_name.contains("computer moved from here"),
				"the computer's bar is marked and named when it entered from the bar")
		elif f > 0:
			var c = board.cells[f]
			expect(c.cpu_from and c.accessibility_name.contains("computer moved from here"),
				"point %d is marked and named as the computer's origin: %s" % [f, c.accessibility_name])
		if t > 0:
			var d = board.cells[t]
			expect(d.cpu_to and d.accessibility_name.contains("computer moved here"),
				"point %d is marked and named as the computer's landing: %s" % [t, d.accessibility_name])
	var marked := 0
	for p in range(1, 25):
		var c = board.cells[p]
		var expect_from: bool = came_from.has(p)
		var expect_to: bool = went_to.has(p)
		expect(c.cpu_from == expect_from and c.cpu_to == expect_to, "point %d carries only its own trail marks" % p)
		if c.cpu_from or c.cpu_to:
			marked += 1
			expect(c.accessibility_name.contains("computer"), "a marked point mentions the computer: %s" % c.accessibility_name)
	expect(marked > 0 or came_from.has(-1), "the trail marks at least one point or the bar")

	# The trail is not saved: what persist() writes (the snapshot) never mentions it.
	var saved := JSON.stringify(scene.snapshot()) + JSON.stringify({"game_no": scene.game_no, "scores": scene.scores})
	expect(saved.find("last_cpu") < 0 and saved.find("cpu_from") < 0 and saved.find("cpu_to") < 0, "the trail is not saved")

	# The first tap of a checker clears it.
	var legal: Array = scene.legal_cache
	scene.tap_point(legal[0]["from"])
	expect(scene.last_cpu_steps.is_empty() and not _any_cpu_mark(board), "the first tap of a checker clears the trail")
	expect(scene.sel_from == legal[0]["from"], "the tap still picks the checker up")
	scene.tap_point(legal[0]["from"])

	# A tap of a die clears it.
	expect(_after_computer(scene, 40), "found a second table after a computer turn")
	await _settle(2)
	expect(not scene.last_cpu_steps.is_empty() and _any_cpu_mark(board), "the trail is back for the die test")
	scene.tap_die(0)
	expect(scene.last_cpu_steps.is_empty() and not _any_cpu_mark(board), "tapping a die clears the trail")

	# Hint clears it.
	expect(_after_computer(scene, 80), "found a third table after a computer turn")
	await _settle(2)
	expect(not scene.last_cpu_steps.is_empty(), "the trail is back for the hint test")
	scene.hint()
	expect(scene.hint_from >= 0 and scene.last_cpu_steps.is_empty() and not _any_cpu_mark(board), "Hint clears the trail")

	# A new game clears it. Pick a seed where you move first so no computer turn follows.
	expect(_after_computer(scene, 120), "found a fourth table after a computer turn")
	await _settle(2)
	expect(not scene.last_cpu_steps.is_empty(), "the trail is back for the new game test")
	var k := 1
	var guard := 0
	while R.new_game(k)["turn"] != 0 and guard < 300:
		k += 1
		guard += 1
	scene.start_game(k)
	await _settle(2)
	expect(scene.last_cpu_steps.is_empty() and not _any_cpu_mark(board), "a new game clears the trail")

	# A computer entry from the bar marks the computer's bar and the point it lands on.
	scene.auto_move = false
	# You hold the start position; the computer has one checker on its bar and one on point 1 of its own
	# count (your point 24), so its entry on die 3 (your point 22) is open and must be played first.
	var b0: Array = _rows([[24, 2], [13, 5], [8, 3], [6, 5]])
	var b1: Array = _rows([[25, 1], [24, 1], [13, 5], [8, 3], [6, 5]])
	scene.st = {"b": [b0, b1], "turn": 1, "phase": "move", "dice": [3, 6], "left": [3, 6], "seed": 9,
		"rolls": 9, "winner": -1, "result": {}, "number": 9}
	expect(R.valid(scene.st), "the bar-entry table is valid")
	scene.undo_stack.clear()
	scene._legal_key = ""
	scene.busy = false
	scene._ai_turn()
	await _settle(2)
	expect(scene.st["turn"] == 0 and scene.last_cpu_steps.size() > 0, "the computer plays its turn and hands back")
	expect(scene.last_cpu_steps[0]["from"] == -1, "its first step enters from the bar")
	expect(board.bar_cpu.cpu_from and board.bar_cpu.accessibility_name.contains("computer moved from here"),
		"the computer's bar is marked after a bar entry: %s" % board.bar_cpu.accessibility_name)
	var entered: int = scene.last_cpu_steps[0]["to"]
	expect(entered > 0 and board.cells[entered].cpu_to, "the point it entered on is marked as its landing")

	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_last_move: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
