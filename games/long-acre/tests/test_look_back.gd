extends SceneTree
## Look back: the costly hedge is recomputed by brute force over simulated games, then the walk
## row, stepping, Play from here (practice), saving, restarting and language changes are checked
## on the real scene.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Save = preload("res://scripts/save.gd")
const LookBack = preload("res://scripts/look_back.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Arrow = preload("res://scripts/arrow.gd")
const I18n = preload("res://scripts/i18n.gd")
var checks := 0
var failures := 0


## Counts how often the game reaches the pause where a review may be asked for.
class ReviewCounter:
	extends "res://scripts/foundry/review_bridge.gd"
	var asked := 0

	func maybe_request_review(_release_id: int, _safe_idle: bool, _day_ordinal: int = -1, _child_directed: bool = false) -> bool:
		asked += 1
		return false


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		push_error("look back watchdog")
		quit(1))
	call_deferred("_run")


func _wipe() -> void:
	for p in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _open() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 4:
		await process_frame
	return scene


func _close(scene: Node) -> void:
	scene.queue_free()
	await process_frame


func _btn(s: Node, node_name: String) -> Button:
	return s.find_child(node_name, true, false) as Button


func _sheet_labels(s: Node) -> Array:
	return s.sheet_layer.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)


func _run() -> void:
	_wipe()
	_brute_force()
	_arrows()
	root.size = Vector2i(414, 896)
	var s: Node = await _open()
	await _walk_lost_game(s)
	s = await _restart_while_walking(s)
	await _language_while_walking(s)
	await _practice(s)
	await _result_sheet(s)
	await _saves(s)
	_wipe()
	print("look back checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ── independent brute force ─────────────────────────────────────────────────
## Own board code: the sides of each field and the fields beside each edge.
func _bf_board(n: int) -> Array:
	var h := n * (n + 1)
	var sides: Array = []
	var beside: Array = []
	for e in R.edge_count(n):
		beside.append([])
	for r in n:
		for c in n:
			var s := [r * n + c, (r + 1) * n + c, h + r * (n + 1) + c, h + r * (n + 1) + c + 1]
			sides.append(s)
			for e in s:
				beside[e].append(r * n + c)
	return [sides, beside]


func _bf_open(sides: Array, drawn: PackedByteArray, b: int) -> int:
	var left := 0
	for s in sides[b]:
		left += 1 if drawn[s] == 0 else 0
	return left


## Draws the last open side of any field with exactly one open side, until none is left.
func _bf_sweep(n: int, drawn: PackedByteArray) -> PackedByteArray:
	var board := _bf_board(n)
	var d := drawn.duplicate()
	var moved := true
	while moved:
		moved = false
		for b in n * n:
			if _bf_open(board[0], d, b) == 1:
				for s in board[0][b]:
					if d[s] == 0:
						d[s] = 1
				moved = true
	return d


## Fields that are not closed now but would be closed by sweeping.
func _bf_left(n: int, drawn: PackedByteArray) -> Array:
	var board := _bf_board(n)
	var swept := _bf_sweep(n, drawn)
	var out: Array = []
	for b in n * n:
		if _bf_open(board[0], drawn, b) > 0 and _bf_open(board[0], swept, b) == 0:
			out.append(b)
	return out


## Brute force: the costly hedge of a finished move list, by the rules written out here.
func _bf_costly(n: int, moves: Array, by: Array, two: bool) -> Dictionary:
	var board := _bf_board(n)
	var sides: Array = board[0]
	var beside: Array = board[1]
	var drawn := PackedByteArray()
	drawn.resize(R.edge_count(n))
	var best := {}
	for i in moves.size():
		var e: int = moves[i]
		var closes_now := 0
		for b in beside[e]:
			closes_now += 1 if _bf_open(sides, drawn, b) == 1 else 0
		var safe_open := false
		for f in 2 * n * (n + 1):
			if drawn[f] != 0:
				continue
			var all_roomy := true
			for b in beside[f]:
				all_roomy = all_roomy and _bf_open(sides, drawn, b) >= 3
			safe_open = safe_open or all_roomy
		if (two or by[i] == 0) and closes_now == 0 and _bf_left(n, drawn).is_empty() and safe_open:
			var after := drawn.duplicate()
			after[e] = 1
			var gave := 0
			var finished_board := _bf_sweep(n, after)
			for b in n * n:
				if _bf_open(sides, after, b) > 0 and _bf_open(sides, finished_board, b) == 0:
					gave += 1
			if gave > 0 and (best.is_empty() or gave > int(best["gave"])):
				best = {"at": i, "gave": gave}
		drawn[e] = 1
	return best


func _brute_force() -> void:
	var found := 0
	var found_two := 0
	var games := 0
	for g in 60:
		var n := 4 if g % 2 == 0 else 5
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + g
		var st := R.new_game(n, g % 2)
		while not R.is_over(st):
			var level := "gentle" if st["turn"] == 0 else "steady"
			st = R.play(st, AI.choose(n, st["drawn"], level, rng)["edge"])
		games += 1
		var want := _bf_costly(n, st["log"], st["by"], false)
		var got := LookBack.costly(st, false)
		expect(got.is_empty() == want.is_empty() and (want.is_empty() or (got["at"] == want["at"] and got["gave"] == want["gave"])),
			"game %d (%dx%d): look back says %s, brute force says %s" % [g, n, n, got, want])
		if not want.is_empty():
			found += 1
		var want_two := _bf_costly(n, st["log"], st["by"], true)
		var got_two := LookBack.costly(st, true)
		expect(got_two.is_empty() == want_two.is_empty() and (want_two.is_empty() or (got_two["at"] == want_two["at"] and got_two["gave"] == want_two["gave"])),
			"game %d two players: look back says %s, brute force says %s" % [g, got_two, want_two])
		if not want_two.is_empty():
			found_two += 1
	expect(found >= 5, "some simulated games have a costly hedge (%d of %d)" % [found, games])
	print("look back brute force: %d games, costly one-player %d, two-player %d" % [games, found, found_two])


func _arrows() -> void:
	expect(Arrow.points_left(true, false) and not Arrow.points_left(false, false), "back points left in a left-to-right layout")
	expect(not Arrow.points_left(true, true) and Arrow.points_left(false, true), "back points right in a right-to-left layout")
	var left := Arrow.texture(Color.BLACK, true).get_image()
	var right := Arrow.texture(Color.BLACK, false).get_image()
	# The head of the left arrow sits up and left of centre; the right arrow mirrors it.
	expect(left.get_pixel(20, 10).a > 0.5 and right.get_pixel(20, 10).a < 0.5, "the left arrow points left and the right arrow points right")
	expect(left.get_pixel(28, 10).a < 0.5 and right.get_pixel(28, 10).a > 0.5, "the mirrored head is drawn on the other side")


# ── the real scene ──────────────────────────────────────────────────────────
## A lost game against the sharp level, walked one hedge at a time, forwards and back.
func _walk_lost_game(s: Node) -> void:
	s.qa_mode("lose")
	await process_frame
	s.sheets.close_sheets()
	var full: Array = s.st["log"].duplicate()
	var total := full.size()
	var n: int = s.st["n"]
	var first: int = s.st["first"]
	var finished: int = s.data["finished"]
	var recs: Dictionary = s.data["records"].duplicate(true)
	expect(R.is_over(s.st) and s.data["counted"] and s.data["finished"] >= 1, "a lost game is finished and counted")
	expect(_btn(s, "WalkBack").visible and _btn(s, "WalkOn").visible and _btn(s, "WalkPlay").visible, "the walk row shows at the end")
	expect(not s.undo_btn.visible and not s.hint_btn.visible and not s.lanes_btn.visible, "Undo, Hint and Lanes are hidden at the end")
	expect(_btn(s, "WalkBack").accessibility_name == I18n.t("One hedge back") and _btn(s, "WalkOn").accessibility_name == I18n.t("One hedge on"), "the arrows are named")
	expect(_btn(s, "WalkPlay").text == I18n.t("Play again") and not _btn(s, "WalkBack").disabled and _btn(s, "WalkOn").disabled, "at the end: Play again, back enabled, on disabled")
	expect(not s.can_undo() and not s.my_turn(), "a finished game cannot be played or undone")
	var costly: Dictionary = s.costly_hedge()
	expect(not costly.is_empty(), "the staged game has a costly hedge")
	for k in range(total - 1, -1, -1):
		_btn(s, "WalkBack").pressed.emit()
		expect(s.walk_at == k and s.st == R.replay(n, first, full.slice(0, k)), "one hedge back shows position %d" % k)
		expect(Save.read()["log"] == full, "the saved game stays whole at position %d" % k)
		expect(_btn(s, "WalkPlay").text == I18n.t("Play from here") and s.status.text != "", "walking offers Play from here")
		var shown := 0
		for f in s.field.fences:
			shown += 1 if f.visible else 0
		expect(shown == 0, "no hedge is a button while looking back (%d)" % shown)
		if not costly.is_empty() and k == int(costly["at"]) + 1:
			expect(s.status.text == I18n.t("Hedge %d gave away %d. A safe hedge was open.") % [k, costly["gave"]], "the costly hedge is named: %s" % s.status.text)
		else:
			expect(s.status.text == I18n.t("Hedge %d of %d") % [k, total], "position %d is counted: %s" % [k, s.status.text])
	expect(_btn(s, "WalkBack").disabled and not _btn(s, "WalkOn").disabled, "at the start only forward is possible")
	var before: int = s.st["log"].size()
	s.tap_edge(R.open_edges(s.st)[0])
	s.undo()
	s.hint()
	expect(s.st["log"].size() == before and s.hint_edge == -1 and not s.can_undo(), "tapping, undo and hint do nothing while looking back")
	for k in range(1, total + 1):
		_btn(s, "WalkOn").pressed.emit()
		expect(s.walk_at == k and s.st == R.replay(n, first, full.slice(0, k)), "one hedge on shows position %d" % k)
	expect(s.walk_at == total and s.status.text == s.result_text() and _btn(s, "WalkPlay").text == I18n.t("Play again"), "the last position is the result")
	expect(s.data["finished"] == finished and s.data["records"] == recs, "looking back counts nothing")
	# Closing the result sheet from the end leaves the field at the end, with the walk row.
	s.sheets.close_sheets()
	await process_frame
	expect(s.is_done() and _btn(s, "WalkBack").visible, "a closed result sheet leaves the walk row")


func _restart_while_walking(s: Node) -> Node:
	var full: Array = s.st["log"].duplicate()
	var finished: int = s.data["finished"]
	var recs: Dictionary = s.data["records"].duplicate(true)
	s.walk_ui.go_to(int(full.size() / 2))
	await _close(s)
	var again: Node = await _open()
	await process_frame
	expect(again.walk_at == -1 and again.st["log"] == full and R.is_over(again.st), "killed while looking back, the game reopens at its end")
	expect(again.sheet_layer.find_child("ResultSheet", true, false) != null, "and shows its result")
	expect(again.data["finished"] == finished and again.data["records"] == recs, "counted once")
	again.sheets.close_sheets()
	await _close(again)
	s = await _open()
	expect(s.data["finished"] == finished, "a restart again does not count it again")
	s.sheets.close_sheets()
	return s


func _language_while_walking(s: Node) -> void:
	var full: Array = s.st["log"].duplicate()
	var k := int(full.size() / 3)
	s.walk_ui.go_to(k)
	s.sheets._set_language("de")
	await process_frame
	expect(s.walk_at == k and s.st == R.replay(s.st["n"], s.st["first"], full.slice(0, k)), "a new language keeps the position")
	expect(_btn(s, "WalkBack").visible and not _btn(s, "WalkBack").disabled, "and the walk row")
	s.sheets._set_language("")
	s.sheets.close_sheets()
	await process_frame
	expect(s.walk_at == k, "and switching back keeps it too")
	s.walk_ui.go_to(full.size())
	s.sheets.close_sheets()


## Play from here at three positions: a practice game, not counted and no record changes.
func _practice(s: Node) -> void:
	for k in [0, 3, 9]:
		s.qa_mode("lose")
		await process_frame
		s.sheets.close_sheets()
		var full: Array = s.st["log"].duplicate()
		var recs: Dictionary = s.data["records"].duplicate(true)
		var finished: int = s.data["finished"]
		s.walk_ui.go_to(mini(k, full.size() - 1))
		var at: int = s.walk_at
		_btn(s, "WalkPlay").pressed.emit()
		expect(s.data["practice"] and not s.data["counted"] and s.walk_at == -1, "play from position %d starts a practice game" % at)
		expect(s.st["log"].slice(0, at) == full.slice(0, at) and Save.read()["log"] == s.st["log"], "the practice game starts there, and the save follows it")
		expect(s.title_sub.text.ends_with(" · " + I18n.t("Practice")), "the title says Practice")
		var guard := 0
		while not R.is_over(s.st) and guard < 200:
			s.qa_play_moves(1)
			guard += 1
		expect(R.is_over(s.st), "the practice game can be finished")
		await process_frame
		await process_frame
		expect(s.data["records"] == recs, "a practice game changes no record")
		expect(s.data["counted"] and s.data["finished"] == finished + 1, "a practice game counts once for the review request")
		expect(s.sheet_layer.find_child("ResultSheet", true, false) != null and _sheet_labels(s).has(I18n.t("Practice games are not counted.")), "the result says practice games are not counted")
		expect(not _sheet_labels(s).any(func(t: String) -> bool: return t.begins_with("Against ")), "and gives no record line")
		s._resume()  # a counted game shows its result again, deferred
		await process_frame
		await process_frame
		expect(s.data["finished"] == finished + 1, "finishing again does not count again")
		s.sheets.close_sheets()
	s.new_game()
	expect(not s.data["practice"], "a new game is not a practice game")
	s.sheets.close_sheets()


func _result_sheet(s: Node) -> void:
	s.qa_mode("lose")
	await process_frame
	var sheet: Node = s.sheet_layer.find_child("ResultSheet", true, false)
	expect(sheet != null and sheet.find_child("LookBack", true, false) != null, "the result sheet offers Look back")
	expect(not s.sheet_layer.find_children("*", "Button", true, false).any(func(b: Node) -> bool: return (b as Button).text == I18n.t("See the field")), "and no See the field button")
	var costly: Dictionary = s.costly_hedge()
	var counter := ReviewCounter.new()
	s.review = counter
	s.sheet_layer.find_child("LookBack", true, false).pressed.emit()
	await process_frame
	expect(s.sheet_layer.get_child_count() == 0, "Look back closes the sheet")
	expect(not costly.is_empty(), "the staged game has a costly hedge")
	expect(counter.asked == 0, "Look back asks for no review: the player is still busy")
	expect(s.walk_at == int(costly["at"]) + 1, "Look back goes to the costly hedge")
	# Back returns to the end of the game before it leaves the app.
	var left := [0]
	s.quit_app = func() -> void: left[0] += 1
	s.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(left[0] == 0 and s.walk_at == s.walk.size(), "Back while looking back shows the end first")
	s.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(left[0] == 1, "and leaves from there")
	# A clean win has no costly hedge: Look back still opens something to step through.
	s.qa_mode("win")
	await process_frame
	expect(s.costly_hedge().is_empty(), "the staged win is clean")
	s.sheet_layer.find_child("LookBack", true, false).pressed.emit()
	await process_frame
	expect(s.walk_at == s.walk.size() - 1, "Look back opens at the last step when no hedge qualifies")
	# Until the result is on screen the action row keeps Undo, Hint and Lanes: a late tap on
	# Lanes must not start a new game.
	s.qa_reset(11)
	QaStage.until(s, func() -> bool: return s.st["drawn"].count(0) <= 1)
	s.instant = false
	while not R.is_over(s.st):
		if s.my_turn():
			s.tap_edge(R.open_edges(s.st)[0])
		else:
			await create_timer(0.1).timeout
	expect(s.lanes_btn.visible and not _btn(s, "WalkPlay").visible, "the row does not change under a late tap")
	await create_timer(1.3).timeout
	expect(s.sheet_layer.find_child("ResultSheet", true, false) != null and _btn(s, "WalkPlay").visible, "the walk row comes with the result")
	s.instant = true
	s.sheets.close_sheets()


func _saves(s: Node) -> void:
	s.qa_mode("lose")
	s.sheets.close_sheets()
	s.walk_ui.go_to(4)
	s.persist()
	var text := Save.backup(s.data)
	expect(Save.restore(text)["log"] == s.full_log(), "a backup taken while looking back holds the whole game")
	s.qa_mode("lose")
	s.sheets.close_sheets()
	_btn(s, "WalkPlay").pressed.emit()  # at the end, so this is Play again
	expect(s.data["practice"] == false and s.walk_at == -1, "Play again starts a game that is not practice")
	s.qa_mode("lose")
	s.sheets.close_sheets()
	s.walk_ui.go_to(3)
	_btn(s, "WalkPlay").pressed.emit()
	expect(Save.restore(Save.backup(s.data))["practice"] == true, "the practice flag is in a backup")
	expect(Save.clean({"n": 5, "log": []})["practice"] == false and Save.clean({"practice": "yes"})["practice"] == false, "old saves and bad values load as not practice")
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": {"n": 5, "first": 0, "log": [], "two": false}}))
	f.close()
	await _close(s)
	var old: Node = await _open()
	expect(old.data["practice"] == false and old.st["log"].is_empty(), "a save from before the flag loads")
	await _close(old)
