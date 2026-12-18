extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## Loss reason: after a lost board the numbers that proved the mine are marked (dashed outline), the
## same sentence sits in "Why?" and on the end sheet, a lit square is named when the numbers only
## decided a safe one, and undo clears it all. Pure checks on hand-built boards, a seeded fuzz over
## three levels, and one scene run through the real tap path.
const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")

## Level 0 is 6 wide by 8 high (48 squares). Mines in this set are the only hidden squares a board needs.
const MINES_A := [0, 17, 22, 29, 35, 46]
const MINES_B := [0, 2, 22, 29, 35, 46]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("loss reason watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


## A level-0 play state: `open` squares are dug, every other square is hidden.
func _play_state(mines: Array, open: Array) -> Dictionary:
	var st := R.new_game(0, 1)
	st["phase"] = "play"
	st["mines"] = mines.duplicate()
	st["first"] = int(open[0])
	for i in R.size(st):
		if open.has(i):
			st["cells"][i] = R.OPEN
	return st


## Every square that is not a mine, so each number is fully known.
func _all_but(mines: Array) -> Array:
	var out: Array = []
	for i in 48:
		if not mines.has(i):
			out.append(i)
	return out


## Lowest-index hidden mine the numbers prove; with `need_anchor` only one a number (not the count rule) proves.
func _proven_mine(st: Dictionary, need_anchor: bool) -> int:
	var d := Solver.deduce(int(st["w"]), int(st["h"]), int(st["n"]), R.known_from(st))
	var keys: Array = (d["mine"] as Dictionary).keys()
	keys.sort()
	for k in keys:
		var f: Dictionary = d["mine"][k]
		if int(st["cells"][k]) == R.HIDDEN and (not need_anchor or int(f["anchor"]) >= 0):
			return int(k)
	return -1


func _labels(node: Node) -> String:
	var words := ""
	for n in node.find_children("*", "Label", true, false):
		words += (n as Label).text + " "
	return words


func _run() -> void:
	for p in ["user://mine_sweep_v1.json", "user://mine_sweep_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_pure()
	_fuzz()
	await _scene()
	print("loss reason checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _pure() -> void:
	# A number with one hidden square left: that square is its only mine.
	var a := _play_state(MINES_A, _all_but(MINES_A))
	expect(R.valid(a), "hand-built board A is a valid play state")
	var ra: Dictionary = R.loss_reason(a, 0)
	expect(ra.get("kind") == "proved" and ra["anchor"] == 1 and ra["anchor2"] == -1 and ra["safe"] == -1,
		"a number whose one hidden square is the mine proves it, anchored on that number")
	expect(ra["why"] == "This 1 had only one hidden square left. It was a mine.", "one hidden square uses the whole singular sentence")

	# A two with exactly two hidden squares, both mines.
	var b := _play_state(MINES_B, _all_but(MINES_B))
	expect(R.valid(b), "hand-built board B is a valid play state")
	var rb: Dictionary = R.loss_reason(b, 2)
	expect(rb.get("kind") == "proved" and rb["anchor"] == 1, "the two that counts both mines proves a mine, anchored on it")
	expect(rb["why"] == "This 2 had only 2 hidden squares left. All were mines.", "the sat sentence carries the right numbers")
	expect(int(rb["why"].split(" ", false).size()) <= 14, "the sat sentence is at most 14 words")

	# Mine 0 is proved by the 1 at square 6, which lets the 1 at square 1 decide squares 2 and 8 as safe.
	# Mine 22 is far from every number, so the numbers do not decide it.
	var e := _play_state(MINES_A, [1, 6, 7, 12, 13])
	expect(R.valid(e), "hand-built board E is a valid play state")
	var re: Dictionary = R.loss_reason(e, 22)
	expect(re.get("kind") == "undecided" and re["anchor"] == -1 and re["safe"] == 2,
		"an undecided mine names the lowest hidden square the numbers did decide as safe")
	expect(re["why"] == "The numbers had not decided this square. The lit one was safe.", "the undecided-with-safe sentence")

	# Only one number open: nothing is decided at all.
	var d := _play_state(MINES_A, [1])
	var rd: Dictionary = R.loss_reason(d, 22)
	expect(rd.get("kind") == "undecided" and rd["safe"] == -1, "no decided square means no lit square")
	expect(rd["why"] == "The numbers could not decide any square here. It was a fair guess.", "the no-safe-square sentence")

	# Not in play: no reason.
	var won := a.duplicate(true)
	won["phase"] = "won"
	expect(R.loss_reason(won, 0).is_empty(), "a finished board has no loss reason")
	var ready := R.new_game(0, 1)
	expect(R.loss_reason(ready, 0).is_empty(), "a board not yet dug has no loss reason")


func _fuzz() -> void:
	var ran := 0
	var anchored := 0
	for level in R.LEVELS.size():
		for seed_no in range(1, 101):
			var st: Dictionary = R.new_game(level, seed_no)
			st = R.reveal(st, int(st["w"]) * int(st["h"]) / 2)
			var m := -1
			var guard := 0
			while m < 0 and st["phase"] == "play" and guard < 400:
				guard += 1
				m = _proven_mine(st, false)
				if m < 0:
					var h: Dictionary = R.hint(st)
					if h.is_empty():
						break
					st = R.reveal(st, int(h["cell"]))
			if m < 0:
				continue
			ran += 1
			var before: Dictionary = st
			var r: Dictionary = R.loss_reason(before, m)
			expect(r.get("kind") == "proved", "fuzz L%d seed %d: a proved mine gives a proved reason" % [level, seed_no])
			expect(R.reveal(before, m)["phase"] == "lost", "fuzz L%d seed %d: digging the proved mine loses" % [level, seed_no])
			var why := String(r["why"])
			expect(why.split(" ", false).size() <= 14 and not why.contains("!"), "fuzz L%d seed %d: short, no exclamation" % [level, seed_no])
			var anchor: int = r["anchor"]
			if anchor >= 0:
				anchored += 1
				var counts := R.counts(before)
				expect(int(before["cells"][anchor]) == R.OPEN and int(counts[anchor]) > 0,
					"fuzz L%d seed %d: the anchor is an open number" % [level, seed_no])
				var adj: bool = R.nbrs(before, anchor).has(m)
				if int(r["anchor2"]) >= 0:
					adj = adj or R.nbrs(before, int(r["anchor2"])).has(m)
				expect(adj, "fuzz L%d seed %d: the proving number touches the dug mine" % [level, seed_no])
	print("fuzz: %d boards with a proved mine, %d with a numbered anchor" % [ran, anchored])
	expect(ran >= 150, "the fuzz reaches a proved mine on most seeds (%d of 300)" % ran)


func _scene() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.size = Vector2i(375, 667)
	root.add_child(scene)
	await _settle(5)
	scene.qa_reset(4242, 0)
	await _settle()
	scene.tap_cell(scene.qa_first_cell())
	await _settle(2)

	var m := -1
	var steps := 0
	while m < 0 and steps < 300 and scene.st["phase"] == "play":
		steps += 1
		m = _proven_mine(scene.st, true)
		if m < 0:
			scene.hint()
	expect(m >= 0 and scene.st["mines"].has(m), "the scene board reaches a mine the numbers prove")
	if m < 0:
		scene.queue_free()
		return

	scene.tap_cell(m)
	await _settle()
	expect(scene.st["phase"] == "lost", "tapping the proved mine loses the board")
	expect(scene.why_text != "", "a lost board carries a reason")
	expect(scene.hint_anchors.size() > 0, "the numbers that proved the mine are marked")
	expect(scene.board.cell(int(scene.hint_anchors[0])).clue, "the proving number shows the dashed outline")
	expect(scene.status_text() == "You dug a mine.", "the status line still says the mine was dug")
	expect(scene.sheets.is_open(), "the end sheet opens after the loss")
	expect(_labels(scene.sheet_layer).contains(scene.why_text), "the end sheet carries the reason sentence")

	scene.sheets.open_help()
	await _settle()
	var why_label: Label = scene.sheets.help_root.find_child("WhyLabel", true, false)
	expect(why_label != null and why_label.text == scene.why_text, "Why? in the help sheet holds the same sentence")

	scene.undo()
	await _settle()
	expect(scene.st["phase"] == "play", "undo takes the lost board back to play")
	expect(scene.hint_anchors.is_empty() and scene.hint_cell == -1, "undo clears the marks")
	expect(scene.why_text == "", "undo clears the reason")
	expect(not scene.sheets.is_open(), "undo closes the end sheet")
	scene.queue_free()
