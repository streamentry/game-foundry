extends SceneTree
## Cage sums: rules.cage_combos is checked against a brute-force enumeration for every cage size
## 1..9 and total 1..45, the "placed" filter and the text format are checked, and the real scene
## shows the sets for a selected 2+ square cage, hides them with the switch off, falls back to the
## count when the placed digit fits no set, and remembers the switch (an old save defaults to on).
const R = preload("res://scripts/rules.gd")
const SAVE := "user://killer_sudoku_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("combos watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


## Digit strings such as "159" for each set. Same-size sets compare the same as lists do.
func _keys(list: Array) -> Array:
	var out: Array = []
	for c in list:
		var s := ""
		for d in c:
			s += str(d)
		out.append(s)
	return out


## Every set of `size` distinct digits 1..9 summing to `total`, by walking all 511 digit masks.
func _brute(total: int, size: int) -> Array:
	var out: Array = []
	for m in range(1, 512):
		var ds := ""
		var sum := 0
		var count := 0
		for d in range(1, 10):
			if ((m >> (d - 1)) & 1) == 1:
				ds += str(d)
				sum += d
				count += 1
		if count == size and sum == total:
			out.append(ds)
	out.sort()
	return out


func _words(t: String) -> int:
	var n := 0
	for w in t.split(" ", false):
		if w.strip_edges() != "":
			n += 1
	return n


## [a, b, total] for the first cage of exactly two squares on the scene's board.
func _pair(scene: Node) -> Array:
	for cells in R.cage_cells(scene.p):
		if (cells as Array).size() == 2:
			return [cells[0], cells[1], int(scene.p["sums"][int(scene.p["cage"][cells[0]])])]
	return []


func _run() -> void:
	_clean()
	# Pure helpers.
	var mismatched: Array = []
	for size in range(1, 10):
		for total in range(1, 46):
			if _keys(R.cage_combos(total, size, [])) != _brute(total, size):
				mismatched.append("%d in %d" % [total, size])
	expect(mismatched.is_empty(), "cage_combos matches brute force for sizes 1..9 and totals 1..45 %s" % str(mismatched.slice(0, 5)))
	expect(R.cage_combos(15, 3, []).size() == 8, "15 in 3 has 8 sets")
	expect(str(R.cage_combos(10, 3, [7])) == "[[1, 2, 7]]", "10 in 3 holding 7 leaves only 1+2+7")
	expect(str(R.cage_combos(17, 2, [8])) == "[[8, 9]]", "17 in 2 holding 8 leaves only 8+9")
	expect(R.cage_combos(3, 2, [9]).is_empty(), "a placed 9 fits no set of 3 in 2")
	expect(R.cage_combos(10, 3, [1, 2, 3, 4]).is_empty(), "more placed digits than squares fits no set")
	expect(R.cage_combos(10, 3, [0, 0]).size() == 4, "zeros are ignored: 10 in 3 has 4 sets")
	expect(R.combos_text(17, 2, R.cage_combos(17, 2, [])) == "17 = 8+9", "text for 17 in 2 is '17 = 8+9'")
	expect(R.combos_text(15, 3, R.cage_combos(15, 3, [])) == "15 = 1+5+9, 1+6+8, 2+4+9 +5 more", "text shows three sets then '+5 more'")
	expect(R.combos_text(15, 3, R.cage_combos(15, 3, []), 8) == "15 = 1+5+9, 1+6+8, 2+4+9, 2+5+8, 2+6+7, 3+4+8, 3+5+7, 4+5+6", "max_shown 8 lists all eight sets with no tail")
	expect(R.combos_text(3, 2, R.cage_combos(3, 2, [9])) == "", "no combinations gives empty text")
	var worst := 0
	for size in range(2, 10):
		for total in range(1, 46):
			worst = maxi(worst, _words(R.combos_text(total, size, R.cage_combos(total, size, []))))
	expect(worst <= 10, "every cage-sum line is within the 10-word copy rule (worst %d words)" % worst)

	# The real scene.
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(5)
	var pair := _pair(scene)
	expect(pair.size() == 3, "board 1 has a two-square cage to test with")
	if pair.size() != 3:
		_finish()
		return
	var a: int = pair[0]
	var b: int = pair[1]
	var total: int = pair[2]
	scene.coach_step = 3
	scene.select(a)
	var want := R.combos_text(total, 2, R.cage_combos(total, 2, []))
	expect(scene.status.text == want and scene.status.text.begins_with("%d = " % total), "selecting a 2-square cage shows its sets: '%s'" % scene.status.text)
	scene.cage_help = false
	scene.render()
	expect(scene.status.text == "%d of 81 filled." % scene.filled(), "with Cage sums off the status shows the count: '%s'" % scene.status.text)
	scene.cage_help = true
	var digit := -1
	for d in range(1, 10):
		if R.cage_combos(total, 2, [d]).is_empty():
			digit = d
			break
	expect(digit > 0, "some digit fits no set of %d in 2" % total)
	scene.vals[a] = digit
	scene.select(b)
	expect(scene.status.text == "%d of 81 filled." % scene.filled(), "a placed digit that fits no set falls back to the count: '%s'" % scene.status.text)
	# The switch persists; an old save without the key defaults to on.
	scene.cage_help = false
	scene.persist()
	scene.queue_free()
	await _settle(2)
	var again := _fresh()
	await _settle(5)
	expect(again.cage_help == false, "Cage sums off survives a restart")
	again.queue_free()
	await _settle(2)
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"board_no":1}}')
	f.close()
	var old := _fresh()
	await _settle(5)
	expect(old.cage_help == true, "a save from before Cage sums defaults to on")
	old.queue_free()
	await _settle(2)
	_finish()


func _finish() -> void:
	_clean()
	print("test_combos: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
