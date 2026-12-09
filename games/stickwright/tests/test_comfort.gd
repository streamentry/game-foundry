extends SceneTree
## Workshop comfort kit: an old save still loads, the shared switches appear beside
## Reduce motion, the setting persists across scenes, and a wrong move with reduced
## motion starts no animation.
const Rules = preload("res://scripts/rules.gd")
const Motion = preload("res://scripts/motion.gd")
const Display = preload("res://scripts/display.gd")
const SAVE = "user://stickwright_v1.cfg"
const SCENE = "res://scenes/main.tscn"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func wipe() -> void:
	for file_name in ["stickwright_v1.cfg", "stickwright_v1.cfg.tmp", "display.json", "feedback.json"]:
		var path: String = "user://" + str(file_name)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	create_timer(20.0).timeout.connect(func() -> void:
		push_error("comfort test watchdog")
		quit(1))
	call_deferred("run")


func run() -> void:
	wipe()
	# An OLD-format save: no reduced_motion key, plus the retired large key.
	var old := ConfigFile.new()
	old.set_value("state", "version", 1)
	old.set_value("state", "completed", {"practice:3": true})
	old.set_value("state", "practice", 2)
	old.set_value("state", "large", true)
	expect(old.save(SAVE) == OK, "wrote the old-format save")

	var game = load(SCENE).instantiate()
	root.add_child(game)
	for i in 2:
		await process_frame
	expect(game.practice == 2, "old save keeps practice 2, got %d" % game.practice)
	expect(game.completed.has("practice:3"), "old save keeps completed puzzles")
	expect(game.motion.reduced_motion == false, "old save defaults reduced motion to off")
	expect(Display.large_text == true, "old save's Larger text carries over to the display kit")
	expect(FileAccess.file_exists("user://display.json"), "carried-over Larger text is saved by the display kit")
	expect(game.find_child("ReduceMotionToggle", true, false) != null, "Reduce motion switch exists")
	var texts: Array = []
	for b in game.find_children("*", "BaseButton", true, false):
		texts.append(str(b.get("text")))
	for caption in ["Sound", "Vibration", "Larger text", "High contrast"]:
		expect(texts.has(caption), "shared switch '%s' is present" % caption)

	game.set_reduced_motion(true)
	game.queue_free()
	await process_frame

	var second = load(SCENE).instantiate()
	root.add_child(second)
	for i in 2:
		await process_frame
	expect(second.motion.reduced_motion == true, "reduced motion persists into a new scene")

	# Puzzle 0: find one legal stick move that does NOT reach the target.
	second.load_round(0)
	var p: Dictionary = second.puzzles[0]
	var target := int(p["target"])
	var mask := int(p["mask"])
	var pair := Vector2i(-1, -1)
	for a in range(24):
		if pair.x >= 0:
			break
		if (mask & (1 << a)) == 0:
			continue
		for b in range(24):
			if (mask & (1 << b)) != 0:
				continue
			var moved := Rules.move(mask, a, b)
			if moved >= 0 and Rules.count_squares(moved) != target:
				pair = Vector2i(a, b)
				break
	expect(pair.x >= 0, "puzzle 0 has a wrong move to test")

	second.tap_edge(pair.x)
	second.tap_edge(pair.y)
	expect(not second.solved, "the wrong move does not solve the puzzle")
	expect(Motion.running(second.board) == 0, "reduced motion starts no board tween, got %d" % Motion.running(second.board))
	expect(second.board.scale == Vector2.ONE, "board scale stays at rest")

	second.queue_free()
	await process_frame
	wipe()
	print("comfort checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
