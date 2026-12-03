extends SceneTree

const MIN_FONT := 16
const MIN_BUTTON_HEIGHT := 52.0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://box_forecast_v1.cfg"))
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for large_state in [false, true]:
		if game.large != large_state:
			game.toggle_text()
		game.refresh()
		await process_frame
		var error := check_node(game)
		if not error.is_empty():
			push_error("%s (large text %s)" % [error, str(large_state)])
			game.toggle_text()
			quit(1)
			return
	game.toggle_text()
	game.refresh()
	game.queue_free()
	await process_frame
	print("PASS text size")
	quit(0)

func check_node(node: Node) -> String:
	if node is Label or node is Button:
		var control := node as Control
		var size := control.get_theme_font_size("font_size")
		if size < MIN_FONT:
			return "%s font size %d is below %d" % [node.name, size, MIN_FONT]
	if node is Button:
		var height := (node as Button).custom_minimum_size.y
		if height < MIN_BUTTON_HEIGHT:
			return "%s height %.0f is below %.0f" % [node.name, height, MIN_BUTTON_HEIGHT]
	for child in node.get_children():
		var error := check_node(child)
		if not error.is_empty():
			return error
	return ""
