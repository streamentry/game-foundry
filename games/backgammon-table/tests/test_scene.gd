extends SceneTree
## The real scene plays through its own methods: refused taps, picking a checker and its lit
## landing spots, choosing a die, moving, undo inside the turn, hints, auto-move and its
## switch, passing when nothing can move, saving and resuming mid-turn, a damaged save, the
## computer moving first, gammon scoring, and whole games at every level.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(220.0)
	watchdog.timeout.connect(func() -> void:
		push_error("scene watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://backgammon_v1.json", "user://backgammon_v1.json.tmp", "user://display.json", "user://feedback.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene


## A table where it is your turn with a free choice of at least two steps.
func _free_choice(scene: Node, from_seed: int) -> void:
	scene.auto_move = false
	for n in range(from_seed, from_seed + 40):
		scene.qa_reset(n)
		if scene.my_turn() and scene.legal_cache.size() >= 3 and (scene.st["left"] as Array).size() == 2:
			return
	expect(false, "found a table with a free choice")


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(5)
	expect(R.valid(scene.st), "a game is on the table")
	_free_choice(scene, 1)
	await _settle(2)
	var key0 := R.key(scene.st)
	expect(scene.my_turn() and scene.status.text != "", "it is your turn with a status line")
	# Tapping an opposing point or an empty point with nothing picked does nothing.
	scene.tap_point(12)
	expect(R.key(scene.st) == key0 and scene.sel_from < 0, "tapping the computer's point changes nothing")
	# Pick a checker: its destinations light up.
	var legal: Array = scene.legal_cache
	var src: int = legal[0]["from"]
	scene.tap_point(src)
	expect(scene.sel_from == src, "tapping your checker picks it up")
	expect(not scene.dest.is_empty() and scene.board.cell_for(legal[0]["to"]).lit, "its legal landing points are lit")
	for s in legal:
		if s["from"] == src:
			expect(scene.dest.has(s["to"]), "destination %d is lit" % s["to"])
	expect(scene.status.text == "Tap a lit point.", "the status says what to do: %s" % scene.status.text)
	# Tapping a point that is not lit is refused with a reason.
	var unlit := -1
	for p in range(1, 25):
		if not scene.dest.has(p) and scene.st["b"][1][25 - p] == 0 and scene.st["b"][0][p] == 0:
			unlit = p
			break
	scene.tap_point(unlit)
	expect(scene.note == "Not a legal move." and R.key(scene.st) == key0, "an unlit point is refused: %s" % scene.note)
	scene.tap_point(src)
	expect(scene.sel_from < 0, "tapping again puts it down")
	# Choosing a die limits the moves.
	var left: Array = scene.st["left"]
	var d0: int = left[0]
	scene.tap_die(0)
	expect(scene.die_sel == d0, "tapping a die chooses it")
	for s in legal:
		if s["die"] != d0:
			expect(not scene.movable.has(s["from"]) or _has_die(legal, s["from"], d0), "only movers of the chosen die are marked")
	scene.tap_die(0)
	expect(scene.die_sel == 0, "tapping the die again lets go")
	# Move, then undo restores exactly.
	var s0: Dictionary = legal[0]
	scene.tap_point(s0["from"])
	scene.tap_point(s0["to"])
	expect(R.key(scene.st) != key0 and (scene.st["left"] as Array).size() < 2 or scene.st["turn"] != 0, "the move was played")
	expect(scene.coach_step >= 2 or scene.coach_step == 3, "the first move advances the coach")
	if scene.my_turn():
		expect(scene.can_undo(), "undo is available inside the turn")
		scene.undo()
		expect(R.key(scene.st) == key0 and not scene.can_undo(), "undo takes the move back exactly")
		expect(scene.auto_block, "after an undo nothing is auto-played")
	# Doubles give four moves: play two, then undo both.
	scene.auto_move = false
	var found := false
	for n in range(1, 400):
		scene.qa_reset(n)
		if scene.my_turn() and (scene.st["left"] as Array).size() == 4 and scene.legal_cache.size() >= 2:
			found = true
			break
	expect(found, "found a doubles roll for you")
	if found:
		var key_d := R.key(scene.st)
		for i in 2:
			var step: Dictionary = scene.legal_cache[0]
			scene.tap_point(step["from"])
			scene.tap_point(step["to"])
		expect(scene.undo_stack.size() == 2 and (scene.st["left"] as Array).size() == 2, "two of four moves are played")
		var undone := 0
		while scene.can_undo():
			scene.undo()
			undone += 1
		expect(undone == 2 and R.key(scene.st) == key_d, "unlimited undo returns to the roll (%d undos)" % undone)
	_free_choice(scene, 1)
	key0 = R.key(scene.st)
	legal = scene.legal_cache
	# Hint lights a checker and a destination, and explains.
	scene.hint()
	expect(scene.hint_from >= 0 and scene.hint_dest >= 0 and scene.why_text != "", "the hint names a checker, a point and a reason")
	expect(R.is_legal(scene.st, {"from": scene.hint_from, "to": scene.hint_dest, "die": _die_for(scene)}), "the hinted move is legal")
	expect(scene.board.cell_for(scene.hint_from) != null and scene.status.text == "Try the starred checker.", "the status points at the star")
	scene.tap_point(scene.hint_from)
	expect(scene.hint_from < 0 and scene.sel_from >= 0, "picking a checker clears the hint")
	scene.tap_point(scene.sel_from)
	await _settle(2)
	await _auto_move()
	await _pass_turn()
	await _save_resume()
	await _damaged_save()
	await _gammon()
	await _whole_games()
	_clean()
	print("test_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _has_die(legal: Array, from: int, die: int) -> bool:
	for s in legal:
		if s["from"] == from and s["die"] == die:
			return true
	return false


func _die_for(scene: Node) -> int:
	for s in scene.legal_cache:
		if s["from"] == scene.hint_from and s["to"] == scene.hint_dest:
			return s["die"]
	return -1


func _blank(opp_closed: bool) -> Array:
	var rows: Array = []
	for i in 2:
		var row: Array = []
		row.resize(26)
		row.fill(0)
		rows.append(row)
	return rows


func _auto_move() -> void:
	var scene := _fresh_clean()
	await _settle(3)
	scene.auto_move = true
	# One checker on the bar, one open entry (die 3 -> point 22); the other entry is held.
	var b := _blank(false)
	b[0][25] = 1
	b[0][13] = 14
	b[1][5] = 2     # my point 20 held: die 5 cannot enter
	b[1][11] = 13
	scene.st = {"b": b, "turn": 0, "phase": "move", "dice": [3, 5], "left": [3, 5], "seed": 4, "rolls": 7,
		"winner": -1, "result": {}, "number": 4}
	expect(R.valid(scene.st), "the forced table is valid")
	scene._legal_key = ""
	scene.auto_block = false
	scene._human_check()
	await _settle(2)
	expect(scene.st["b"][0][25] == 0 and scene.st["b"][0][22] == 1 or scene.st["turn"] == 1 or scene.st["rolls"] > 7, "with one legal move the game plays it (%s)" % R.key(scene.st))
	# With the switch off, it waits for you.
	scene.auto_move = false
	scene.st = {"b": _forced_rows(), "turn": 0, "phase": "move", "dice": [3, 5], "left": [3, 5], "seed": 4, "rolls": 7,
		"winner": -1, "result": {}, "number": 4}
	scene._legal_key = ""
	scene.auto_block = false
	scene.busy = false
	scene._human_check()
	await _settle(2)
	expect(scene.st["b"][0][25] == 1 and scene.legal_cache.size() == 1, "with Auto-move off the single move waits for a tap")
	expect(scene.sel_from == R.BAR, "a checker on the bar is picked up for you")
	scene.tap_point(22)
	expect(scene.st["b"][0][22] == 1 and scene.st["b"][0][25] == 0, "tapping the lit point enters from the bar")
	scene.queue_free()
	await _settle(2)


func _forced_rows() -> Array:
	var b := _blank(false)
	b[0][25] = 1
	b[0][13] = 14
	b[1][5] = 2
	b[1][11] = 13
	return b


func _fresh_clean() -> Node:
	_clean()
	return _fresh()


func _pass_turn() -> void:
	var scene := _fresh_clean()
	await _settle(3)
	scene.auto_move = true
	# You are on the bar and the computer holds all six entry points: you pass.
	var b := _blank(true)
	b[0][25] = 1
	b[0][13] = 14
	for p in range(1, 7):
		b[1][p] = 2
	b[1][13] = 3
	scene.st = {"b": b, "turn": 0, "phase": "move", "dice": [2, 4], "left": [2, 4], "seed": 6, "rolls": 9,
		"winner": -1, "result": {}, "number": 6}
	expect(R.valid(scene.st), "the closed-board table is valid")
	scene._legal_key = ""
	scene._human_check()
	await _settle(2)
	expect(scene.st["rolls"] > 9, "with no legal move your turn passes and play moves on (%d)" % scene.st["rolls"])
	scene.queue_free()
	await _settle(2)


func _save_resume() -> void:
	var scene := _fresh_clean()
	await _settle(3)
	_free_choice(scene, 20)
	var first: Dictionary = scene.legal_cache[0]
	scene.tap_point(first["from"])
	scene.tap_point(first["to"])
	if scene.my_turn():
		scene.persist()
		var key_now := R.key(scene.st)
		var undo_n: int = scene.undo_stack.size()
		scene.queue_free()
		await _settle(2)
		var again := _fresh()
		await _settle(4)
		expect(R.key(again.st) == key_now, "the game resumes where it was left")
		expect(again.undo_stack.size() == undo_n and again.can_undo(), "undo survives a restart")
		again.level = 2
		again.gammon_double = true
		again.auto_move = false
		again.persist()
		again.queue_free()
		await _settle(2)
		var third := _fresh()
		await _settle(4)
		expect(third.level == 2 and third.gammon_double and not third.auto_move, "difficulty and options are saved")
		third.queue_free()
		await _settle(2)
	else:
		scene.queue_free()
		await _settle(2)


func _damaged_save() -> void:
	_clean()
	var f := FileAccess.open("user://backgammon_v1.json", FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"game_no":3,"game":{"state":{"b":[[1],[2]],"turn":0,"phase":"move","dice":[1,2],"left":[1,2],"seed":3,"rolls":1,"winner":-1,"number":3}}}}')
	f.close()
	var scene := _fresh()
	await _settle(4)
	expect(R.valid(scene.st) and scene.game_no == 3, "a damaged save falls back to a fresh game")
	scene.queue_free()
	await _settle(2)


func _gammon() -> void:
	for dbl in [false, true]:
		var scene := _fresh_clean()
		await _settle(3)
		scene.auto_move = false
		scene.gammon_double = dbl
		scene.scores = [0, 0]
		var b := _blank(false)
		b[0][0] = 13
		b[0][2] = 1
		b[0][1] = 1
		b[1][14] = 15
		scene.st = {"b": b, "turn": 0, "phase": "move", "dice": [2, 1], "left": [2, 1], "seed": 3, "rolls": 9,
			"winner": -1, "result": {}, "number": 3}
		expect(R.valid(scene.st), "the bear-off table is valid")
		scene._legal_key = ""
		scene.render()
		scene.tap_point(2)
		expect(scene.dest.has(0) and scene.board.off_me.lit, "the tray lights when you can bear off")
		scene.tap_point(0)
		scene.tap_point(1)
		scene.tap_point(0)
		await _settle(2)
		expect(scene.st["phase"] == "over" and scene.st["winner"] == 0 and scene.st["result"]["kind"] == "gammon", "bearing off the last checker with none borne by the computer is a gammon")
		expect(scene.scores[0] == (2 if dbl else 1), "a gammon scores %d with the option %s" % [2 if dbl else 1, "on" if dbl else "off"])
		expect(scene.games_played == 1 and scene.games_won == 1, "the game is counted")
		expect(scene.sheet_layer.get_child_count() > 0, "the end-of-game sheet opens")
		scene.queue_free()
		await _settle(2)


func _whole_games() -> void:
	for level in [0, 1, 2]:
		var scene := _fresh_clean()
		await _settle(3)
		scene.auto_move = true
		scene.level = level
		scene.qa_reset(31 + level)
		var turns: int = scene.qa_play_game(700)
		expect(scene.st["phase"] == "over" and R.valid(scene.st), "level %d: a whole game reaches a winner (%d turns, off %d-%d)" % [level, turns, scene.st["b"][0][0], scene.st["b"][1][0]])
		expect(scene.games_played == 1 and scene.scores[0] + scene.scores[1] == 1, "level %d: one game, one point" % level)
		await _settle(2)
		scene.new_game()
		await _settle(2)
		expect(scene.st["phase"] != "over" and scene.game_no == 32 + level, "level %d: New game starts the next number" % level)
		scene.queue_free()
		await _settle(2)
