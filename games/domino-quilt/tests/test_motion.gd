extends SceneTree
## Feel: Reduce motion creates no tweens, motion always ends at rest, the
## preference persists, and game state updates before any animation.
const Motion = preload("res://scripts/motion.gd")
const Display = preload("res://scripts/display.gd")
const SAVE = "user://domino_quilt_v1.cfg"
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	clean_files()
	await scene_motion_test()
	await persistence_test()
	clean_files()
	print("motion checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func clean_files() -> void:
	for path in [SAVE, SAVE + ".tmp", Display.PATH, "user://feedback.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Display.clear_saved()


func at_rest(c: Control) -> bool:
	return c.offset_transform_scale.is_equal_approx(Vector2.ONE) \
		and c.offset_transform_position.is_zero_approx() \
		and is_equal_approx(c.modulate.a, 1.0)


func all_at_rest(game) -> bool:
	for c in game.cells:
		if not at_rest(c) or Motion.running(c) != 0:
			return false
	return true


func load_game() -> Node:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	return game


func scene_motion_test() -> void:
	var game := load_game()
	await process_frame
	await process_frame
	game.open_board(0)
	game.reset_board()
	var pair: Array = game.p.solution[0]
	var a := int(pair[0])
	var b := int(pair[1])
	await create_timer(0.8).timeout   # let the board intro finish before measuring

	# Reduced motion on: placing a pair changes state at once and nothing animates.
	game.set_reduced_motion(true)
	game.tap(a)
	game.tap(b)
	check(game.pairs.size() == 1, "reduced motion: pair stored immediately")
	check(game.motion.reduced_motion, "reduced motion reaches motion.gd")
	check(Motion.running(game.cells[a]) == 0 and Motion.running(game.cells[b]) == 0,
		"reduced motion: no running tweens on the placed pair")
	check(at_rest(game.cells[a]) and at_rest(game.cells[b]), "reduced motion: placed cells at rest")
	game.undo()
	check(game.pairs.is_empty(), "undo restores empty board with reduced motion")
	await create_timer(1.2).timeout
	check(all_at_rest(game), "reduced motion: every cell at rest after waiting")

	# Reduced motion off: the same placement animates, then every cell returns to rest.
	game.set_reduced_motion(false)
	await create_timer(0.1).timeout
	game.tap(a)
	game.tap(b)
	check(game.pairs.size() == 1, "motion on: pair stored immediately")
	check(Motion.running(game.cells[a]) > 0 or Motion.running(game.cells[b]) > 0,
		"motion on: pop is animating right after placement")
	await create_timer(1.2).timeout
	check(all_at_rest(game), "motion on: every cell back at rest within 1.2 s")
	game.queue_free()
	await process_frame


func persistence_test() -> void:
	var first := load_game()
	await process_frame
	first.set_reduced_motion(true)
	first.queue_free()
	await process_frame

	var second := load_game()
	await process_frame
	await process_frame
	check(second.reduced_motion, "reduced motion preference persists across a fresh scene")
	check(second.motion.reduced_motion, "persisted preference reaches motion.gd")
	second.set_reduced_motion(false)
	second.queue_free()
	await process_frame


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", note)
