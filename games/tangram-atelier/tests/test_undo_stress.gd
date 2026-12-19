## Undo: seeded random play over ten figures on the real scene, checked against a mirror of the undo stack.
## Every action is predicted (does it record an undo entry? does it change pieces?) and the stack is
## compared with the mirror after each one. Undo must restore the exact prior pieces.
extends SceneTree

const Display = preload("res://scripts/kit/display.gd")
const P = preload("res://scripts/palette.gd")

const SAVE := "user://playtest_v1.json"
const MAIN := "res://scenes/main.tscn"
const SEED := 1234
const FIGURES := 10
const BLOCK := 125
const CAP := 40

var failures := 0
var checks := 0
var actions := 0
var max_size := 0
var undos_applied := 0
var finished_seen := 0
var mirror: Array = []
var rng := RandomNumberGenerator.new()
var scene
var board


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)
		print("FAIL: " + what)


func settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func clear_save() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Deep comparison that treats JSON integers and floats as equal.
func same(a: Variant, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in range(a.size()):
			if not same(a[i], b[i]):
				return false
		return true
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for k in a:
			if not b.has(k) or not same(a[k], b[k]):
				return false
		return true
	return a == b


func pieces_now() -> Array:
	return scene.entry()["pieces"].duplicate(true)


func turnable() -> bool:
	var s: int = scene.selected
	return s >= 0 and s <= 6 and not scene.is_done() and not scene.is_placed(scene.entry()["pieces"][s])


func flippable() -> bool:
	return turnable() and P.TRAY[scene.selected] == "PG"


func has_fitted() -> bool:
	for st in scene.entry()["pieces"]:
		if st.get("fit") is Array:
			return true
	return false


## Performs one action and checks it against the model.
func act(kind: String, arg: Variant = null) -> void:
	var before: Array = pieces_now()
	var done: bool = scene.is_done()
	var expect_push := false
	var expect_restore := false
	match kind:
		"drop":
			expect_push = not done
			scene.drop_piece(int(arg[0]), arg[1])
		"tap":
			expect_push = not done and not scene.is_placed(scene.entry()["pieces"][int(arg)])
			scene.tap_piece(int(arg))
		"turn":
			expect_push = turnable()
			scene.turn_back_selected()
		"flip":
			expect_push = flippable()
			scene.flip_selected()
		"reset":
			expect_push = not scene._untouched()
			scene.reset_pieces()
		"hint":
			expect_push = not done and scene.hint_slot < 0 and scene._find_hint() < 0 and has_fitted()
			scene.show_hint()
		"undo":
			expect_restore = scene.can_undo()
			scene.undo()
	actions += 1
	var after: Array = pieces_now()
	var changed := not same(before, after)
	if kind == "undo":
		if expect_restore:
			undos_applied += 1
			var expected: Array = mirror.pop_back()
			check(same(after, expected), "undo restores the exact pieces from before the last change")
		else:
			check(not changed, "undo with nothing to undo changes nothing")
	else:
		if expect_push:
			mirror.append(before)
			if mirror.size() > CAP:
				mirror.pop_front()
		else:
			check(not changed, "%s changed pieces without recording an undo entry" % kind)
	check(same(scene.undo_stack, mirror), "undo stack matches the mirror after %s" % kind)
	check(scene.undo_stack.size() <= CAP, "undo stack never exceeds %d" % CAP)
	max_size = maxi(max_size, scene.undo_stack.size())
	check(scene.undo_btn.disabled == (not scene.can_undo()), "Undo key is disabled exactly when undo is unavailable")
	if scene.is_done():
		finished_seen += 1
		check(not scene.can_undo() and scene.undo_btn.disabled, "a finished figure offers no undo")


func solution_for(i: int) -> Dictionary:
	var options: Array = []
	for sp in scene.current_figure()["pieces"]:
		if sp["type"] == P.TRAY[i]:
			options.append(sp)
	if options.is_empty():
		return {}
	return options[rng.randi_range(0, options.size() - 1)]


## One step toward the hidden place of tray piece `i`: turn, flip, then drop on its exact centre so it settles.
func exact_action(i: int) -> void:
	var sp := solution_for(i)
	var st: Dictionary = scene.entry()["pieces"][i]
	if sp.is_empty() or int(st["rot"]) != int(sp["rot"]):
		act("tap", i)
	elif bool(st["flip"]) != bool(sp["flip"]):
		if scene.selected == i:
			act("flip")
		else:
			act("tap", i)
	else:
		act("drop", [i, board.to_px(Vector2(float(sp["x"]), float(sp["y"])))])


## Works through the unplaced pieces toward the solution, so some figures really get finished.
func solve_phase() -> void:
	var guard := 0
	while not scene.is_done() and guard < 80:
		guard += 1
		var todo := -1
		for i in range(7):
			if not scene.is_placed(scene.entry()["pieces"][i]):
				todo = i
				break
		if todo < 0:
			break
		exact_action(todo)


func random_action() -> void:
	var roll := rng.randi_range(0, 99)
	var i := rng.randi_range(0, 6)
	if roll < 25:
		act("drop", [i, Vector2(rng.randf() * board.extent.x, rng.randf() * board.extent.y)])
	elif roll < 45:
		exact_action(i)
	elif roll < 54:
		act("tap", i)
	elif roll < 62:
		act("turn")
	elif roll < 69:
		act("flip")
	elif roll < 74:
		act("reset")
	elif roll < 84:
		act("hint")
	else:
		act("undo")


## Persist, reload from disk and compare the current figure's pieces with the live ones.
func check_saved() -> void:
	scene.persist()
	var saved: Dictionary = scene.read_data()
	var id := str(scene.current_figure()["id"])
	check(saved.get("progress", {}).has(id), "save holds the current figure's progress")
	if saved.get("progress", {}).has(id):
		check(same(saved["progress"][id]["pieces"], pieces_now()), "saved pieces equal the live pieces")


func run() -> void:
	clear_save()
	Display.clear_saved()
	rng.seed = SEED
	var main_scene = load(MAIN).instantiate()
	root.add_child(main_scene)
	scene = main_scene
	board = scene.board
	await settle(4)
	scene.set_reduced_motion(true)
	await settle(2)

	# An empty stack is a no-op, and Undo is disabled.
	check(scene.undo_stack.is_empty(), "a fresh game has an empty undo stack")
	check(scene.undo_btn.disabled, "Undo is disabled with nothing to undo")
	act("undo")

	var since_persist := 0
	for block in range(FIGURES):
		scene.goto_figure(block)
		mirror.clear()
		check(scene.undo_stack.is_empty(), "changing figure clears the undo stack")
		act("undo")
		for k in range(BLOCK):
			random_action()
			since_persist += 1
			if since_persist >= 50:
				since_persist = 0
				check_saved()
		# Even blocks are solved through, then five more actions run on the finished figure.
		if block % 2 == 0:
			solve_phase()
			for k in range(5):
				random_action()
				since_persist += 1
	check_saved()

	check(max_size == CAP, "the undo stack reached its cap of %d (reached %d)" % [CAP, max_size])
	check(undos_applied > 0, "undo was applied at least once")
	check(actions >= 1200, "at least 1200 actions ran (ran %d)" % actions)
	print("UNDO_INFO actions=%d undos=%d max_stack=%d finished_seen=%d" % [actions, undos_applied, max_size, finished_seen])

	scene.queue_free()
	await settle(2)
	clear_save()
	Display.clear_saved()
	print("UNDO_STRESS checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
