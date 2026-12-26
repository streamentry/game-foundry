extends SceneTree
## Look back: the turns, the missed hop and the widest turn, for 40 finished games with 2, 3, 4
## and 6 sides. A separate brute force replays each position and scans every hole itself.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const LookBack = preload("res://scripts/look_back.gd")
const Save = preload("res://scripts/save.gd")
const QaStage = preload("res://scripts/qa_stage.gd")

const GAMES := 40
const SIZES := [2, 3, 4, 6]
const MAX_PLIES := 600
const BUDGET_MS := 120000  # stops early rather than hang; the whole run takes well under a minute

var checks := 0
var failures := 0
var played := 0
var finished := 0
var missed_total := 0
var widest_found := 0
var longer_hops := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(280.0).timeout.connect(func() -> void:
		push_error("look back watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	for g in GAMES:
		if Time.get_ticks_msec() - t0 > BUDGET_MS:
			expect(false, "stopped after %d games: time budget" % g)
			break
		var game := _game(g)
		_check_game(game["st"], game["lead"], g)
		played += 1
	await _scene()
	var seconds := (Time.get_ticks_msec() - t0) / 1000.0
	expect(played >= 24, "at least 24 games (%d)" % played)
	print("look back: games=%d finished=%d missed hops=%d games with a widest turn=%d games with a 2+ hop=%d" % [played, finished, missed_total, widest_found, longer_hops])
	print("look back checks=%d failures=%d seconds=%.1f" % [checks, failures, seconds])
	quit(1 if failures > 0 else 0)


## A finished game (or one cut off at MAX_PLIES). Even games open with the dealt moves.
func _game(g: int) -> Dictionary:
	var n: int = SIZES[g % SIZES.size()]
	var first := g % n
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["look back", g])
	var st: Dictionary = R.new_game(n, first)
	var lead := 0
	if g % 2 == 0:
		st = AI.opening(n, first, g)
		lead = st["log"].size()
	var steady := g % 3 == 0
	var plies := 0
	while not R.is_over(st) and R.can_move(st) and plies < MAX_PLIES:
		var m := _pick(st, rng, steady)
		st = R.play(st, m[0], m[1])
		plies += 1
	return {"st": st, "lead": lead}


## Side 0 is gentle and sometimes plays a random move, so hops get missed. Others are steady.
func _pick(st: Dictionary, rng: RandomNumberGenerator, steady: bool) -> Array:
	var side: int = st["turn"]
	if side == 0 and not steady and rng.randf() < 0.3:
		var moves: Array = R.all_moves(st)
		var pick: Array = moves[rng.randi() % moves.size()]
		return [pick[0], pick[1]]
	var level := "gentle" if side == 0 and not steady else "steady"
	var m := AI.choose(st, level, rng)
	return [m["from"], m["to"]]


func _check_game(full: Dictionary, lead: int, g: int) -> void:
	if R.is_over(full):
		finished += 1
	var before := var_to_str(full)
	var list := LookBack.turns(full, lead)
	expect(var_to_str(full) == before, "game %d: the finished state is not changed" % g)
	expect(var_to_str(LookBack.turns(full, lead)) == var_to_str(list), "game %d: same turns twice" % g)
	var want := _brute(full, lead, g)
	expect(var_to_str(list) == var_to_str(want), "game %d: turns match the brute force" % g)
	_check_entries(full, lead, list, g)
	var w := LookBack.widest(list)
	expect(w == _widest_brute(want), "game %d: widest turn %d" % [g, w])
	if w >= 0:
		widest_found += 1
	var hop := LookBack.longest_hop(full, lead)
	expect(hop == _longest_brute(full, lead), "game %d: longest hop %d" % [g, hop])
	if hop >= 2:
		longer_hops += 1


## Checks each entry against the game itself: only your moves after the dealt ones, the played
## path, a legal missed hop that is clearly better, and never a single step.
func _check_entries(full: Dictionary, lead: int, list: Array, g: int) -> void:
	var mine := 0
	for i in full["log"].size():
		if i >= lead and int(full["by"][i]) == 0:
			mine += 1
	expect(list.size() == mine, "game %d: every turn of yours is listed" % g)
	for t in list:
		var at: int = t["at"]
		expect(at >= lead and int(full["by"][at]) == 0, "game %d: dealt move %d left out" % [g, at])
		expect(var_to_str(t["path"]) == var_to_str(full["paths"][at]), "game %d: the played path" % g)
		if t["open"].is_empty():
			expect(int(t["open_rows"]) == 0, "game %d: no open rows without a hop" % g)
			continue
		missed_total += 1
		var open: Array = t["open"]
		expect(R.distance(open[0], open[1]) == 2, "game %d: a single step is never a missed hop" % g)
		var st := R.replay(full["n"], full["first"], full["log"].slice(0, at))
		expect(R.moves_from(st, open[0]).get(open[-1], []) == open, "game %d: the missed hop is legal" % g)
		expect(int(t["open_rows"]) - int(t["rows"]) >= LookBack.LEAST, "game %d: at least %d rows closer" % [g, LookBack.LEAST])
		expect(at != full["log"].size() - 1 or int(full["winner"]) == -1, "game %d: no missed hop after the winning move" % g)


## Every turn of yours from `lead` on, worked out from the replayed position by scanning holes.
func _brute(full: Dictionary, lead: int, g: int) -> Array:
	var out: Array = []
	var goal := R.goal_of(full, 0)
	var last: int = full["log"].size() - 1
	for i in full["log"].size():
		if i < lead or int(full["by"][i]) != 0:
			continue
		var st := R.replay(full["n"], full["first"], full["log"].slice(0, i))
		expect(not st.is_empty() and int(st["turn"]) == 0, "game %d: position before move %d is yours" % [g, i])
		var path: Array = full["paths"][i]
		var rows := R.rows_left(goal, path[0]) - R.rows_left(goal, path[-1])
		var best := -1000
		var open: Array = []
		for h in R.count():
			if int(st["board"][h]) != 0:
				continue
			var moves := R.moves_from(st, h)
			for to in moves:
				var p: Array = moves[to]
				if p.size() >= 2 and R.distance(p[0], p[1]) == 2 and R.rows_left(goal, h) - R.rows_left(goal, to) > best:
					best = R.rows_left(goal, h) - R.rows_left(goal, to)
					open = p
		var cleared: bool = open.is_empty() or best - rows < LookBack.LEAST or (i == last and int(full["winner"]) != -1)
		out.append({"at": i, "path": path, "rows": rows, "open": [] if cleared else open, "open_rows": 0 if cleared else best})
	return out


func _widest_brute(want: Array) -> int:
	var out := -1
	var best := -100000
	for k in want.size():
		if want[k]["open"].is_empty():
			continue
		var gap: int = int(want[k]["open_rows"]) - int(want[k]["rows"])
		if gap > best:
			best = gap
			out = k
	return out


func _longest_brute(full: Dictionary, lead: int) -> int:
	var out := 0
	for i in full["log"].size():
		if i < lead or int(full["by"][i]) != 0:
			continue
		var p: Array = full["paths"][i]
		var hops := 0
		if R.distance(p[0], p[1]) == 2:
			hops = p.size() - 1
		out = maxi(out, hops)
	return out


## The real scene: looking back changes no saved game, practice changes no record.
func _scene() -> void:
	_wipe()
	root.size = Vector2i(414, 896)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await _settle()
	QaStage.lose_carelessly(s)
	await _settle()
	var saved := FileAccess.get_file_as_string(Save.PATH)
	var records: Dictionary = s.data["records"].duplicate(true)
	var done: Dictionary = s.st.duplicate(true)
	var button := s.sheet_layer.find_child("LookBack", true, false) as Button
	expect(s.sheets.open_name == "ResultSheet" and button != null, "the result offers Look back")
	button.pressed.emit()
	await _settle()
	var w: Object = s.walk_ui
	expect(w.active() and s.sheet_layer.get_child_count() == 0, "Look back opens on the star")
	expect(w.at == LookBack.widest(w.list) and not w.missed().is_empty(), "it opens on the widest miss")
	expect(s.status.text.contains(str(w.list[w.at]["open_rows"])), "the status says how many rows the missed hop came")
	expect(w.play.visible and not s.undo_btn.visible and not s.hint_btn.visible and not s.move_btn.visible, "the walk row replaces the game row")
	expect(not s.my_turn() and not s.star.holes.any(func(b: Control) -> bool: return b.visible), "no hole on the star is a button")
	for k in [0, w.list.size() - 1, w.list.size(), w.at]:
		w.go_to(k)
		s.persist()
		expect(FileAccess.get_file_as_string(Save.PATH) == saved, "turn %d: the saved game is the finished one" % k)
	w.go_to(0)
	expect(w.back.disabled and not w.on.disabled, "the first turn has nothing before it")
	s.rebuild()
	await _settle()
	expect(w.active() and w.play.visible and s.status.text == w.status(), "a new look or language keeps the turn")
	expect(w.back_to_end() and s.st["log"] == done["log"] and not w.back_to_end(), "Back returns to the end once")
	expect(w.on.disabled and w.play.text == "Play again", "the end offers Play again")
	await _keys(s, saved)
	await _back_key(s, done)
	await _practice(s, records)
	s.queue_free()
	await _settle()
	await _restart()
	_wipe()


## Enter held on an arrow stops at the end of the walk; it never reaches Play.
func _keys(s: Node, saved: String) -> void:
	var w: Object = s.walk_ui
	s.using_keys = true
	for arrow in [w.back, w.on]:
		w.go_to(1 if arrow == w.back else w.list.size() - 1)
		arrow.grab_focus()
		for i in 4:
			var b := root.gui_get_focus_owner() as Button
			expect(b == w.back or b == w.on, "focus stays on an arrow (%s)" % [b.name if b != null else "none"])
			if b != arrow:
				break
			b.pressed.emit()
			await _settle()
	expect(w.active() and FileAccess.get_file_as_string(Save.PATH) == saved, "the finished game is still there")
	w.go_to(LookBack.widest(w.list))
	expect(s.star.description().ends_with(" > ".join(w.missed()[0].map(s.star.where))), "a screen reader hears the missed hop")
	s.using_keys = false


## Android's Back: first out of the walk, then out of the game.
func _back_key(s: Node, done: Dictionary) -> void:
	var quits := [0]
	s.quit_app = func() -> void: quits[0] += 1
	s.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(quits[0] == 0 and s.st["log"] == done["log"], "Back returns to the end of the game first")
	s.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(quits[0] == 1, "Back at the end leaves the game")


## On a phone the result waits a second: until then nothing may take its place.
func _result_delay(s: Node) -> void:
	s.instant = false
	s.sheets.close_sheets()
	s._finish()
	await _settle()
	expect(s.result_pending and not s.walk_ui.play.visible and s.undo_btn.visible, "until the result shows, the game row keeps its place")
	await create_timer(1.3).timeout
	expect(s.sheets.open_name == "ResultSheet" and not s.result_pending and s.walk_ui.play.visible, "then the result shows")
	s.instant = true


func _practice(s: Node, records: Dictionary) -> void:
	var w: Object = s.walk_ui
	w.go_to(2)
	var before: int = s.st["log"].size()
	w.play.pressed.emit()
	await _settle()
	expect(not w.active() and s.my_turn() and s.data["practice"] and s.st["log"].size() == before, "Play from here goes on from that turn, and it is your turn")
	expect(not s.can_undo() and s.my_moves() == 0, "Undo does not go back into the finished game")
	expect(s.title_sub.text.ends_with("Practice") and s.undo_btn.visible and not w.play.visible, "practice is named and the game row is back")
	QaStage.moves(s, 300)
	await _settle()
	expect(R.is_over(s.st) and s.data["counted"] and s.data["records"] == records, "a finished practice game changes no record")
	expect(s.sheet_layer.find_children("*", "Label", true, false).any(func(l: Node) -> bool: return (l as Label).text == "Practice games are not counted."), "and the result says so")
	await _result_delay(s)
	s.new_game()
	expect(not s.data["practice"] and not w.active(), "the next game counts again")


## A restart while looking back shows the finished game, and an old save without "practice" loads.
func _restart() -> void:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await _settle()
	QaStage.lose_carelessly(s)
	await _settle()
	var size: int = s.st["log"].size()
	s.walk_ui.begin()
	s.persist()
	s.queue_free()
	await _settle()
	var again: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(again)
	await _settle()
	expect(R.is_over(again.st) and again.st["log"].size() == size and again.sheets.open_name == "ResultSheet", "a restart shows the finished game and its result")
	var old: Dictionary = again.data.duplicate(true)
	old.erase("practice")
	var read := Save.clean(old)
	expect(read["practice"] == false and read["log"].size() == size, "a save from before practice games loads whole")
	again.queue_free()
	await _settle()


func _settle() -> void:
	for i in 4:
		await process_frame


## CI runs the test files one after another in one user folder: leave no game for the next one.
func _wipe() -> void:
	for path in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
