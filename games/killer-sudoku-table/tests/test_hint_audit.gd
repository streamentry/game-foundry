extends SceneTree
## Hint audit (QA G3, G8, D4, U8). Every journey board is solved by following L.step from an empty
## grid, applying each hint's digit at its cell. Each hint must name an empty square and the solution
## digit there, with a non-empty plain sentence of at most 25 words, no "!" and no banned word. The
## board must finish by logic alone. Then the real scene: the two-tap hint on boards 1 and 37, and a
## wrong digit that the hint points at first.
const R = preload("res://scripts/rules.gd")
const L = preload("res://scripts/logic.gd")
const J = preload("res://scripts/journey.gd")
const SAVE := "user://killer_sudoku_v1.json"
const BANNED := ["brain", "easy", "obviously", "simply", "just"]
const MAX_WORDS := 25
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: hint audit watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for f in dir.get_files():
		if f == "killer_sudoku_v1.json" or f == "killer_sudoku_v1.json.tmp" or f == "milestones.json" \
				or (f.begins_with("daily") and f.ends_with(".json")):
			dir.remove(f)


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


## Words of a hint, lower case, without punctuation.
func _words(text: String) -> PackedStringArray:
	var t := text.to_lower()
	for ch in [",", ".", ";", ":", "?", "!", "(", ")", "'", "\"", "-", "/"]:
		t = t.replace(ch, " ")
	return t.split(" ", false)


func _run() -> void:
	_clean()
	var kinds := {}
	for dn in R.DIFFS:
		kinds[dn] = {}
	var total_hints := 0
	var boards_ok := 0
	for n in range(1, J.COUNT + 1):
		var p: Dictionary = J.puzzle(n)
		var problems := PackedStringArray()
		if not R.valid_puzzle(p):
			problems.append("the puzzle does not validate")
		else:
			var sol: Array = p["solution"]
			var vals: Array = []
			vals.resize(R.CELLS)
			vals.fill(0)
			var dname: String = R.DIFFS[J.diff_of(n)]
			var steps := 0
			while not R.is_full(vals) and problems.size() < 10:
				var h := L.step(p, vals, 2)
				if h.is_empty():
					problems.append("logic stalls with %d squares empty" % (R.CELLS - steps))
					break
				var c := int(h.get("cell", -1))
				var d := int(h.get("digit", -1))
				var kind := str(h.get("kind", ""))
				if c < 0 or c >= R.CELLS or int(vals[c]) != 0:
					problems.append("hint %d names a missing or filled square (%d)" % [steps + 1, c])
					break
				if d < 1 or d > 9 or d != int(sol[c]):
					problems.append("hint %d gives %d at square %d, the solution is %d" % [steps + 1, d, c, int(sol[c])])
				var text := str(h.get("text", ""))
				var words := _words(text)
				if text.strip_edges() == "" or words.is_empty():
					problems.append("hint %d has no text" % (steps + 1))
				if words.size() > MAX_WORDS:
					problems.append("hint %d has %d words" % [steps + 1, words.size()])
				if "!" in text:
					problems.append("hint %d has an exclamation mark" % (steps + 1))
				for w in words:
					if w in BANNED:
						problems.append("hint %d uses banned word '%s'" % [steps + 1, w])
				var kd: Dictionary = kinds[dname]
				kd[kind] = int(kd.get(kind, 0)) + 1
				vals[c] = d
				steps += 1
				total_hints += 1
			if problems.is_empty():
				if not R.is_full(vals):
					problems.append("the board did not finish")
				elif vals != sol:
					problems.append("the final grid differs from the solution")
		expect(problems.is_empty(), "board %d: %s" % [n, "; ".join(problems)])
		if problems.is_empty():
			boards_ok += 1
	print("INFO %d of %d journey boards solved from empty by hints alone, %d hints in all" % [boards_ok, J.COUNT, total_hints])
	for dn in R.DIFFS:
		print("INFO hint kinds %s: %s" % [dn, JSON.stringify(kinds[dn], "", true)])
	await _scene_checks()
	_clean()
	print("test_hint_audit: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _first_empty(scene: Node) -> int:
	for i in R.CELLS:
		if int(scene.vals[i]) == 0:
			return i
	return -1


func _scene_checks() -> void:
	_clean()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.size = Vector2i(414, 896)
	root.add_child(scene)
	await _settle(5)
	for n in [1, 37]:
		scene.goto_board(n)
		await _settle(2)
		scene.restart_board()
		await _settle(2)
		var sol: Array = scene.p["solution"]
		# One tap lights the square and names its number.
		scene.give_hint()
		var cell := int(scene.hint.get("cell", -1))
		var digit := int(scene.hint.get("digit", -1))
		expect(cell >= 0 and int(scene.vals[cell]) == 0 and digit == int(sol[cell]),
			"board %d: the first hint tap lights an empty square with its solution number" % n)
		expect(scene.status.text == "Lit square is next. Hint again fills it.",
			"board %d: the status after the first hint tap reads the lit-square line (got '%s')" % [n, scene.status.text])
		# The second tap fills that number in.
		scene.give_hint()
		expect(int(scene.vals[cell]) == digit and digit == int(sol[cell]),
			"board %d: the second hint tap fills the solution number" % n)
		# A wrong number first: the hint points at that square.
		scene.restart_board()
		await _settle(1)
		scene.set_notes_mode(false)
		var e := _first_empty(scene)
		scene.select(e)
		var wrong := 1 + int(sol[e]) % 9
		scene.enter_digit(wrong)
		expect(int(scene.vals[e]) == wrong, "board %d: the wrong number is placed on square %d" % [n, e])
		scene.give_hint()
		expect(scene.hint.get("kind") == "wrong" and int(scene.hint.get("cell", -1)) == e,
			"board %d: with a wrong number on square %d the hint points at that square" % [n, e])
	scene.queue_free()
	await _settle(2)
	_clean()
