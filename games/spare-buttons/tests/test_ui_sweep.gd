extends SceneTree
## Robustness on the real scene: at six screen sizes, Larger text off and on, nothing passes the
## right edge; 3,000 random taps on squares and buttons, double taps included, never wedge the game
## or break the tray's rules. Prints checks=N failures=M.

const Tray = preload("res://scripts/tray.gd")
const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932),
	Vector2i(1024, 1366), Vector2i(1366, 1024), Vector2i(844, 390)]
const TAPS := 3000
## Buttons that leave the game or touch the clipboard are left alone.
const SKIP := ["Copy a backup", "Restore from the clipboard", "Privacy policy"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		push_error("ui sweep watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func _buttons(scene: Node) -> Array:
	var from: Node = scene.sheets if scene.sheets.is_open() else scene
	var out: Array = []
	for node in from.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		if b.is_visible_in_tree() and not b.disabled and not SKIP.has(str(b.get("text"))) \
				and not b.is_in_group(&"foundry_links") and not b is OptionButton:
			out.append(b)
	return out


func _sound(data: Dictionary) -> bool:
	var tray: Dictionary = data["tray"]
	return not Tray.restore(tray).is_empty() and Tray.find_lines(tray["board"], int(tray["size"])).is_empty()


func _run() -> void:
	Display.clear_saved()
	for f in ["user://tray.json"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.size = Vector2i(375, 667)
	root.add_child(scene)
	await _settle(6)
	for large in [false, true]:
		Display.set_large_text(large)
		Display.apply(scene)
		for size in SIZES:
			root.size = size
			await _settle(4)
			var width: float = scene.get_viewport().get_visible_rect().size.x
			var label := "%dx%d%s" % [size.x, size.y, " large" if large else ""]
			for state in ["table", "help", "new"]:
				if state == "help":
					scene.on_help()
				elif state == "new":
					scene.on_new()
				await _settle(4)
				var out: Array[String] = []
				for node in scene.find_children("*", "Control", true, false):
					var c := node as Control
					if not c.is_visible_in_tree() or c.size.x <= 0.0 or c is ScrollBar:
						continue
					if c.get_global_rect().end.x > width + 1.0:
						out.append("%s %s ends at %d" % [c.get_class(), str(c.get("text")).left(20), int(c.get_global_rect().end.x)])
				expect(out.is_empty(), "%s %s: nothing past the right edge; %s" % [label, state, ", ".join(out.slice(0, 4))])
				var bar := false
				for sc in scene.find_children("*", "ScrollContainer", true, false):
					bar = bar or (sc as ScrollContainer).get_h_scroll_bar().visible
				expect(not bar, "%s %s: no sideways scrolling" % [label, state])
				scene.sheets.close()
				await _settle(2)
	Display.set_large_text(false)
	Display.apply(scene)
	root.size = Vector2i(375, 667)
	await _settle(4)

	var rng := RandomNumberGenerator.new()
	rng.seed = 20270102
	var taps := 0
	var moves := 0
	var broken := 0
	while taps < TAPS:
		var buttons := _buttons(scene)
		if buttons.is_empty():
			break
		if scene.sheets.is_open() and rng.randf() < 0.2:
			scene.sheets.close()
			taps += 1
			continue
		var b: BaseButton = buttons[rng.randi_range(0, buttons.size() - 1)]
		# In real play most taps are on the tray: pick up a button, then one of its squares.
		if not scene.sheets.is_open() and rng.randf() < 0.75:
			if scene.picked >= 0 and not scene.reach.is_empty() and rng.randf() < 0.85:
				b = scene.board.squares[scene.reach[rng.randi_range(0, scene.reach.size() - 1)]]
				moves += 1
			else:
				var filled: Array = []
				for i in scene.data["tray"]["board"].size():
					if int(scene.data["tray"]["board"][i]) != Tray.EMPTY:
						filled.append(i)
				if not filled.is_empty():
					b = scene.board.squares[filled[rng.randi_range(0, filled.size() - 1)]]
		for r in (2 if rng.randf() < 0.1 else 1):
			if is_instance_valid(b) and b.is_inside_tree() and not b.disabled and b.is_visible_in_tree():
				if b.toggle_mode:
					b.button_pressed = not b.button_pressed
				else:
					b.pressed.emit()
				taps += 1
		if not _sound(scene.data):
			broken += 1
		if taps % 60 == 0:
			await process_frame
	expect(taps >= TAPS, "random taps ran (%d)" % taps)
	expect(moves > 300, "buttons were moved (%d)" % moves)
	expect(broken == 0, "the tray kept its rules (%d breaks)" % broken)
	expect(is_instance_valid(scene) and scene.is_inside_tree(), "the scene survives")
	await _settle(2)
	expect(not Save.parse(FileAccess.get_file_as_string("user://tray.json")).is_empty(), "what was saved reads back")
	scene.queue_free()
	await _settle(2)
	Display.clear_saved()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tray.json"))
	print("ui sweep checks=%d failures=%d taps=%d" % [checks, failures, taps])
	quit(1 if failures > 0 else 0)
