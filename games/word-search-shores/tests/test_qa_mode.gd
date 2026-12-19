extends SceneTree
## Store capture modes (tools/qa_shot.gd): each mode leaves the scene in the resting state
## the screenshot promises, with motion reduced.
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("qa mode watchdog")
		quit(1))
	call_deferred("_run")


func _reset() -> void:
	for path in ["user://word_search_shores_v1.json", "user://settings.json", "user://hints.json", "user://daily.json",
			"user://daily_board.json", "user://milestones.json", "user://display.json", "user://feedback.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _scene(mode: String) -> Node:
	_reset()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await scene.qa_mode(mode)
	await process_frame
	return scene


func _found(scene: Node) -> int:
	var n := 0
	for e in scene.state["entries"]:
		n += int(e)
	return n


func _run() -> void:
	root.size = Vector2i(430, 932)
	var scene: Node = await _scene("mid")
	expect(scene.motion.reduced_motion, "mid: motion reduced")
	expect(_found(scene) == 1, "mid: one word found")
	expect(scene.selected == int(scene.word_ends[1][0]), "mid: second word's first letter chosen")
	scene.queue_free()
	await process_frame
	scene = await _scene("large")
	var display: GDScript = preload("res://scripts/display.gd")
	expect(display.large_text and display.high_contrast, "large: Larger text and High contrast on")
	expect(_found(scene) == 1, "large: one word found")
	display.set_large_text(false)
	display.set_high_contrast(false)
	scene.queue_free()
	await process_frame
	scene = await _scene("hint")
	expect(int(scene.state["level"]) == 7, "hint: board 8")
	expect(scene.note.visible and scene.note.text != "", "hint: the hint line shows")
	expect(scene.last_why != "", "hint: Why? is ready")
	scene.queue_free()
	await process_frame
	scene = await _scene("help")
	expect(scene.help_sheet().visible, "help: sheet open")
	scene.queue_free()
	await process_frame
	scene = await _scene("solved")
	expect(scene.Rules.complete(scene.level, scene.state["entries"]), "solved: board complete")
	expect(scene.stamp.visible, "solved: stamp shows")
	scene.queue_free()
	await process_frame
	scene = await _scene("daily")
	expect(not scene.journey_state.is_empty(), "daily: today's board open")
	expect(_found(scene) == 1, "daily: one word found")
	scene.queue_free()
	await process_frame
	_reset()
	print("qa mode checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
