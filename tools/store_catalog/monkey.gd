# Monkey test (QA checklist T3): random taps on the real main scene for a fixed time.
# Mixes taps on random visible enabled buttons with taps at random screen points, and
# reloads the scene every 2,000 actions (an app restart, reading the save it wrote).
# Run headless from the game directory:
#   Godot --headless --path games/<slug> --script <abs>/monkey.gd -- <seconds> <seed>
# Prints "MONKEY actions=N reloads=R seconds=S"; the caller fails the run on a non-zero
# exit, a missing MONKEY line, or any SCRIPT ERROR / Parse Error in the log.
extends SceneTree

var app: Node
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	call_deferred("_run")


func _buttons(node: Node, acc: Array) -> void:
	if node is BaseButton and node.is_visible_in_tree() and not node.disabled:
		acc.append(node)
	for child in node.get_children():
		_buttons(child, acc)


func _load() -> void:
	if app:
		app.queue_free()
		await process_frame
	app = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(app)
	for i in 3:
		await process_frame


func _tap(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		root.push_input(ev)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var seconds := float(args[0]) if args.size() > 0 else 60.0
	rng.seed = int(args[1]) if args.size() > 1 else 1
	root.size = Vector2i(414, 896)
	await _load()
	var start := Time.get_ticks_msec()
	var actions := 0
	var reloads := 0
	while (Time.get_ticks_msec() - start) / 1000.0 < seconds:
		if rng.randf() < 0.6:
			var acc: Array = []
			_buttons(app, acc)
			if not acc.is_empty():
				var b: BaseButton = acc[rng.randi_range(0, acc.size() - 1)]
				if b.toggle_mode:
					b.button_pressed = not b.button_pressed
				else:
					b.emit_signal("pressed")
		else:
			_tap(Vector2(rng.randf_range(0, 414), rng.randf_range(0, 896)))
		actions += 1
		await process_frame
		if actions % 2000 == 0:
			reloads += 1
			await _load()
	print("MONKEY actions=%d reloads=%d seconds=%d" % [actions, reloads, int((Time.get_ticks_msec() - start) / 1000.0)])
	quit(0)
