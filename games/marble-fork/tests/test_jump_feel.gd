extends SceneTree
## Jump feel ("A jump you can follow"):
##   - legal landing and selected marble have non-colour glyphs (◌ / ◉);
##   - the selected cell keeps its brass look under hover and pressed states;
##   - a jump updates state synchronously, then every cell ends exactly at rest;
##   - reduced motion creates no jump tweens and leaves cells at rest at once;
##   - a solved finish gets a static brass ring on its target cell;
##   - two jumps in the same frame still end at rest.

const BRASS := Color("#d8b16a")
const REST := Color(1, 1, 1, 1)
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func _initialize() -> void:
	call_deferred("run")


func _cells_not_at_rest(scene) -> int:
	var count := 0
	for c in scene.cells:
		var b: Button = c
		if b.offset_transform_position != Vector2.ZERO or b.modulate != REST:
			count += 1
	return count


func _solve_to_finish(scene, target: int) -> void:
	var guard := 0
	while scene.board != (1 << scene.R.TARGETS[target]) and guard < 40:
		guard += 1
		var h: Vector2i = scene.R.hint(scene.board, scene.R.TARGETS[target], {})
		if h.x < 0:
			break
		scene.tap(h.x)
		scene.tap(h.y)


## Finds a board with a jump that is followed by another jump, so two jumps can run in one frame.
func _find_double_jump(scene) -> Array:
	for k in scene.R.BOARDS.size():
		var mask: int = scene.R.BOARDS[k]
		if scene.R.count(mask) < 10:
			continue
		for first in scene.R.moves(mask):
			var after: int = scene.R.jump(mask, first.x, first.y)
			var later: Array = scene.R.moves(after)
			if not later.is_empty():
				return [k, first, later[0]]
	return []


func run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var original_reduced: bool = scene.motion.reduced_motion
	scene.motion.reduced_motion = false

	# Non-colour cues and stylebox states on selection.
	scene.open_board(0)
	await process_frame
	var m: Vector2i = scene.R.hint(scene.board, scene.R.TARGETS[0], {})
	expect(m.x >= 0, "board 0 has a route to finish A")
	scene.tap(m.x)
	var sel: Button = scene.cells[m.x]
	var land: Button = scene.cells[m.y]
	expect(land.text.contains("◌"), "legal landing cell shows ◌ (text: %s)" % land.text)
	expect(sel.text.contains("◉"), "selected marble shows ◉ (text: %s)" % sel.text)
	expect(land.accessibility_name.contains("you can land here"), "landing cell has an accessible name saying so")
	expect(sel.accessibility_name.contains("selected"), "selected cell has an accessible name saying so")
	var hover := sel.get_theme_stylebox("hover") as StyleBoxFlat
	expect(hover != null and hover.bg_color == BRASS, "selected cell hover stylebox keeps brass background")
	var pressed := sel.get_theme_stylebox("pressed") as StyleBoxFlat
	expect(pressed != null and pressed.bg_color == BRASS, "selected cell pressed stylebox keeps brass background")

	# Jump: state is synchronous; visuals animate and end at rest.
	var before: int = scene.board
	var expected: int = scene.R.jump(before, m.x, m.y)
	scene.tap(m.y)
	expect(scene.board == expected and scene.board != before, "jump updates board synchronously")
	expect(land.offset_transform_position != Vector2.ZERO, "landing cell starts offset from its origin hole")
	await create_timer(0.5).timeout
	expect(_cells_not_at_rest(scene) == 0, "after 0.5 s every cell is at rest (not at rest: %d)" % _cells_not_at_rest(scene))
	expect(not scene.jump_tweens_running(), "no jump tweens running after 0.5 s")

	# Reduced motion: no tweens, cells at rest immediately.
	scene.motion.reduced_motion = true
	scene.open_board(0)
	await process_frame
	m = scene.R.hint(scene.board, scene.R.TARGETS[0], {})
	scene.tap(m.x)
	scene.tap(m.y)
	expect(not scene.jump_tweens_running(), "reduced motion creates no jump tweens")
	expect(_cells_not_at_rest(scene) == 0, "reduced motion leaves every cell at rest immediately")
	scene.motion.reduced_motion = false

	# Finish bloom: static brass ring on the solved target cell.
	scene.open_board(0)
	await process_frame
	_solve_to_finish(scene, 0)
	var finish_cell: Button = scene.cells[scene.R.TARGETS[0]]
	var ring := finish_cell.get_theme_stylebox("normal") as StyleBoxFlat
	expect(scene.board == (1 << scene.R.TARGETS[0]), "board 0 can be solved for finish A")
	expect(ring != null and ring.border_color == BRASS, "finish A cell has a brass normal border")
	expect(ring != null and ring.border_width_left == 5 and ring.border_width_top == 5, "finish A ring is 5 px")
	await create_timer(0.5).timeout
	expect(_cells_not_at_rest(scene) == 0, "cells at rest after finish celebration")

	# Rapid input: two jumps in the same frame, then wait and check rest.
	var pair: Array = _find_double_jump(scene)
	expect(not pair.is_empty(), "found a board with two consecutive jumps")
	if not pair.is_empty():
		scene.open_board(pair[0])
		await process_frame
		var first: Vector2i = pair[1]
		var second: Vector2i = pair[2]
		scene.tap(first.x)
		scene.tap(first.y)
		scene.tap(second.x)
		scene.tap(second.y)
		expect(scene.board == scene.R.jump(scene.R.jump(scene.R.BOARDS[pair[0]], first.x, first.y), second.x, second.y), "two rapid jumps update the board in order")
		await create_timer(0.5).timeout
		expect(_cells_not_at_rest(scene) == 0, "after rapid jumps every cell is at rest")
		expect(not scene.jump_tweens_running(), "no jump tweens after rapid jumps")

	scene.motion.reduced_motion = original_reduced
	scene.queue_free()
	await process_frame
	print("test_jump_feel: checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
