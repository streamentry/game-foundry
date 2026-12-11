extends SceneTree

const SAVE := "user://twin_target_v1.cfg"
const OPS := ["+", "-", "×", "÷"]

var failures := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", reason)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	# Stack of pre-move snapshots; must mirror game.history exactly.
	var stack: Array = []
	for step in range(1000):
		var roll := rng.randi() % 100
		if roll < 6:
			game.reset_hand()
			stack.clear()
		elif roll < 12:
			var t := rng.randi() % 2
			if t != game.target:
				game.select_target(t)
				stack.clear()
		elif roll < 30:
			if game.history.is_empty():
				check(stack.is_empty(), "step %d: empty history but stack not empty" % step)
				game.undo()
			else:
				var snap: Dictionary = stack.pop_back()
				game.undo()
				check(game.values == snap["v"], "step %d: values after undo differ from snapshot" % step)
				check(game.expressions == snap["e"], "step %d: expressions after undo differ from snapshot" % step)
		else:
			var before_v: Array = game.values.duplicate()
			var before_e: Array = game.expressions.duplicate()
			var before_h: int = game.history.size()
			if roll < 55:
				game.tap_card(rng.randi() % 4)
			else:
				game.tap_op(OPS[rng.randi() % OPS.size()])
			if game.history.size() > before_h:
				stack.append({"v": before_v, "e": before_e})
		check(game.history.size() == stack.size(), "step %d: history size %d != snapshot count %d" % [step, game.history.size(), stack.size()])
		check(game.values.size() >= 1 and game.values.size() <= 4, "step %d: value count out of range" % step)
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("Twin Target undo stress failures: ", failures)
	quit(1 if failures else 0)
