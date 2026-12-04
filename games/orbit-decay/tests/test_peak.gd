extends SceneTree
## First-of-tier moment. Rules.new_peak is pure: it reports a new highest tier (>= 3) and the lowest
## index holding it. Scene checks run a real move: the status line names the tier, the board marks the
## cell, undo clears the mark, and reduce motion holds the mark instead of fading it.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func blank() -> Array:
	var a: Array = []
	for i in Rules.CELLS:
		a.append(0)
	return a


## A copy of cells with the given index: value pairs set.
func place(cells: Array, values: Dictionary) -> Array:
	var out: Array = cells.duplicate()
	for k in values:
		out[int(k)] = int(values[k])
	return out


func _pure_checks() -> void:
	var same_peak: Array = place(blank(), {5: 3})
	expect(Rules.new_peak(same_peak, place(same_peak, {9: 3, 1: 1})).is_empty(),
		"an equal highest tier is not a new peak")
	expect(Rules.new_peak(place(blank(), {5: 4}), place(blank(), {5: 3})).is_empty(),
		"a lower highest tier is not a new peak")
	expect(Rules.new_peak(blank(), place(blank(), {3: 2})).is_empty(),
		"a first tier 2 is not announced")
	expect(Rules.new_peak(place(blank(), {0: 1}), place(blank(), {0: 2})).is_empty(),
		"a rise from tier 1 to tier 2 is not announced")
	expect(Rules.new_peak(blank(), blank()).is_empty(), "two empty boards give no peak")

	var first: Dictionary = Rules.new_peak(place(blank(), {0: 2}), place(blank(), {4: 3, 20: 3}))
	expect(int(first.get("tier", -1)) == 3 and int(first.get("index", -1)) == 4,
		"a new tier 3 reports tier 3 at the lowest index holding it")
	var jump: Dictionary = Rules.new_peak(place(blank(), {0: 4}), place(blank(), {20: 5, 12: 5, 3: 2}))
	expect(int(jump.get("tier", -1)) == 5 and int(jump.get("index", -1)) == 12,
		"a jump to tier 5 reports tier 5 at the lowest index holding it")

	var debris_before: Array = place(blank(), {0: -1, 1: -2, 2: 2})
	var debris_after: Array = place(debris_before, {3: 3})
	var debris_peak: Dictionary = Rules.new_peak(debris_before, debris_after)
	expect(int(debris_peak.get("tier", -1)) == 3 and int(debris_peak.get("index", -1)) == 3,
		"debris and brooms beside a tier 2 do not hide a new tier 3")
	expect(Rules.new_peak(place(blank(), {0: -1, 1: -2}), place(blank(), {0: -1, 1: -2, 2: 2})).is_empty(),
		"debris and brooms are not tiers: a first tier 2 is not announced")
	var only_debris: Dictionary = Rules.new_peak(place(blank(), {0: -1, 1: -2}), place(blank(), {0: -1, 1: -2, 7: 3}))
	expect(int(only_debris.get("index", -1)) == 7, "a first tier 3 on a debris board reports its own index")
	expect(Rules.new_peak(place(blank(), {0: -1, 1: -2}), place(blank(), {0: -1, 1: -2})).is_empty(),
		"a board of debris and brooms alone gives no peak")

	var before: Array = place(blank(), {0: 2, 8: -1})
	var after: Array = place(blank(), {16: 3, 2: 1})
	var before_copy: Array = before.duplicate(true)
	var after_copy: Array = after.duplicate(true)
	Rules.new_peak(before, after)
	expect(before == before_copy and after == after_copy, "new_peak does not mutate its inputs")


func _run() -> void:
	Progress.remove_files()
	_pure_checks()

	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	# Tier 2 at ring 0 and ring 1 of sector 0: thrusting merges them into tier 3 (the first Relay).
	var cells: Array = place(blank(), {0: 2, 8: 2})
	var dir: String = ""
	var peak: Dictionary = {}
	for d in Rules.DIRS:
		var moved: Array = Rules.preview(cells, String(d))["cells"]
		var found: Dictionary = Rules.new_peak(cells, moved)
		if not found.is_empty():
			dir = String(d)
			peak = found
			break
	expect(not peak.is_empty(), "some direction merges the two tier 2 cells into a first Relay")

	app.state = Rules.state_from_cells(cells, 12345)
	app.undo_stack.clear()
	app._refresh()
	app._move(dir)
	expect(app.status_label.text.contains("First Relay this orbit."),
		"the status line names the first Relay (\"%s\")" % app.status_label.text)
	expect(app.board.mark_index == int(peak.get("index", -2)) and app.board.mark_index >= 0,
		"the board marks the cell holding the new peak (mark %d)" % app.board.mark_index)
	expect(app.board.mark_strength > 0.0, "the mark starts with a visible strength")
	app._undo()
	expect(app.board.mark_index == -1, "undo clears the first-of-tier mark")

	app.reduce_motion = true
	app.undo_stack.clear()
	app.state = Rules.state_from_cells(cells, 12345)
	app._refresh()
	app._move(dir)
	expect(app.status_label.text.contains("First Relay this orbit."),
		"reduce motion still names the first Relay in the status line")
	expect(app.board.mark_index >= 0 and is_equal_approx(app.board.mark_strength, 1.0),
		"reduce motion holds the mark at full strength")
	expect(app.mark_tween == null or not app.mark_tween.is_valid(), "reduce motion starts no fade")

	app.queue_free()
	await process_frame
	Progress.remove_files()
	print("Peak: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
