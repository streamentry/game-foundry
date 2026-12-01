extends SceneTree
## Safe-area and touch-size check for the fixed 720x1280 portrait layout under
## canvas_items stretch with "keep" aspect. Device sizes and insets are in
## points (portrait). Letterboxing must keep every control inside the safe
## area and every button at least 44 pt tall and wide. Godot hides the iOS
## status bar (asserted below), so non-notch devices have no top inset; the
## home indicator still reserves the bottom strip.
const MIN_TOUCH_PT := 44.0
const DEVICES := [
	{"name": "iPhone SE 3", "size": Vector2(375, 667), "top": 0.0, "bottom": 0.0},
	{"name": "iPhone 15", "size": Vector2(393, 852), "top": 59.0, "bottom": 34.0},
	{"name": "iPhone 15 Pro Max", "size": Vector2(430, 932), "top": 59.0, "bottom": 34.0},
	{"name": "iPhone (fake inset 47/34)", "size": Vector2(390, 844), "top": 47.0, "bottom": 34.0},
	{"name": "iPad 10th gen", "size": Vector2(820, 1180), "top": 0.0, "bottom": 20.0},
	{"name": "Android 412x915", "size": Vector2(412, 915), "top": 48.0, "bottom": 24.0},
]
var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _initialize() -> void:
	TranslationServer.set_locale("en")  # tests assert English text
	call_deferred("run_checks")

func run_checks() -> void:
	check(str(ProjectSettings.get_setting("display/window/stretch/mode")) == "canvas_items", "canvas_items stretch")
	check(str(ProjectSettings.get_setting("display/window/stretch/aspect", "keep")) == "keep", "keep aspect letterboxes")
	check(ProjectSettings.get_setting("display/window/ios/hide_status_bar", false) == true, "iOS status bar hidden")
	var logical := Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))
	var game = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	var controls: Array[Control] = [game.pause_button, game.release_button, game.pace_button, game.motion_button, game.sound_button, game.restart_button, game.finish_button]
	for device in DEVICES:
		var screen: Vector2 = device.size
		var scale := minf(screen.x / logical.x, screen.y / logical.y)
		var content := Rect2((screen - logical * scale) * 0.5, logical * scale)
		var safe := Rect2(Vector2(0, device.top), Vector2(screen.x, screen.y - device.top - device.bottom))
		for control in controls:
			var r := Rect2(content.position + control.position * scale, control.size * scale)
			check(safe.encloses(r), "%s: %s inside safe area" % [device.name, control.text])
			check(r.size.y >= MIN_TOUCH_PT and r.size.x >= MIN_TOUCH_PT, "%s: %s is %.1f pt tall (min 44)" % [device.name, control.text, r.size.y])
		print("%s: scale %.3f, content %s, bars top %.1f pt" % [device.name, scale, content, content.position.y])
	game.queue_free()
	await process_frame
	print("UNFOLLOW layout failures: ", failures)
	quit(1 if failures else 0)
