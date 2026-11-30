extends SceneTree
## Film shelf and unreadable-save scene checks: the shelf starts hidden, its
## button opens and closes it, it lists saved posters newest first and follows a
## wrap, every label is at least 16 px, and a save that cannot be read says so.
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(30.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Shelf test watchdog: the UI check did not finish")
	quit(1)


func _cleanup() -> void:
	for suffix in ["", ".tmp", ".bad"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _labels_at_least(node: Node, px: int) -> bool:
	for child in node.get_children():
		if child is Label and child.get_theme_font_size("font_size") < px:
			return false
		if not _labels_at_least(child, px):
			return false
	return true


func _poster(title: String, genre: String, stars: int, score: int) -> Dictionary:
	return {"title": title, "genre": genre, "tagline": "A test tagline.", "stars": stars, "score": score}


## Texts of the 18 px labels in the shelf, which are the film titles, in order.
func _title_texts(app) -> Array:
	var titles: Array = []
	for child in app.shelf_list.get_children():
		if child is Label and int(child.get_meta("base_px", 0)) == 18:
			titles.append((child as Label).text)
	return titles


func _has_text(node: Node, text: String) -> bool:
	for child in node.get_children():
		if child is Label and (child as Label).text == text:
			return true
	return false


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "main scene loads")
	if packed == null:
		quit(1)
		return

	# An unreadable save: the scene says so, and the bad bytes are kept as .bad.
	var file: FileAccess = FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	var broken = packed.instantiate()
	root.add_child(broken)
	await process_frame
	expect(broken.status_label.text == broken.MSG_SAVE_RESET,
		"an unreadable save shows the reset message, got '%s'" % broken.status_label.text)
	expect(FileAccess.get_file_as_string(Progress.FILE_PATH + ".bad") == "{not json",
		"the unreadable save is kept as a .bad copy")
	broken.queue_free()
	await process_frame
	expect(not bool(Progress.load_result(3)["reset"]), "the fresh film is saved at once, so the notice shows on one launch only")
	_cleanup()

	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	expect(not app.shelf_panel.visible, "the film shelf starts hidden")
	app.shelf_button.pressed.emit()
	expect(app.shelf_panel.visible, "the shelf button shows the film shelf")
	expect(_has_text(app.shelf_list, app.SHELF_EMPTY), "an empty shelf says no films are wrapped yet")
	app.shelf_button.pressed.emit()
	expect(not app.shelf_panel.visible, "the shelf button hides the film shelf again")

	app.data["posters"] = [
		_poster("Alpha Reel", "Action", 2, 10),
		_poster("Beta Reel", "Drama", 3, 20),
		_poster("Gamma Reel", "Mystery", 5, 300),
	]
	app._fill_shelf()
	var titles: Array = _title_texts(app)
	expect(titles == ["Gamma Reel", "Beta Reel", "Alpha Reel"], "films list newest first, got %s" % str(titles))
	expect(not _has_text(app.shelf_list, app.SHELF_EMPTY), "the empty message goes once films are listed")
	expect(_has_text(app.shelf_list, "Mystery, 5/5 stars, score 300"), "a film line gives genre, stars and score as text")

	app.shelf_button.pressed.emit()
	app.data["posters"].append(_poster("Delta Reel", "Romance", 1, 0))
	app._refresh()
	expect(_title_texts(app) == ["Delta Reel", "Gamma Reel", "Beta Reel", "Alpha Reel"],
		"an open shelf follows a new wrap on refresh")
	app.shelf_button.pressed.emit()

	expect(_labels_at_least(app.shelf_panel, 16), "every film shelf label is at least 16 px")
	expect(app.shelf_button.custom_minimum_size.y >= 48, "the film shelf button is at least 48 px tall")
	expect(app.shelf_button.accessibility_name == "Show or hide your wrapped films",
		"the film shelf button has its screen-reader name")

	app.queue_free()
	await process_frame
	_cleanup()
	print("Shelf: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
