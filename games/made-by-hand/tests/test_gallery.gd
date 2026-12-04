extends SceneTree
## Gallery line checks: the line text, the highest real tier kept per device, its
## save validation and fallback, the status sentence on a new entry, undo never
## lowering it, and the line's size and place in the 375 px column.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Moments = preload("res://scripts/moments.gd")
const Gallery = preload("res://scripts/gallery.gd")

const SCENE_SEED: int = 20261129
const PHONE_SIZE: Vector2i = Vector2i(375, 812)
const LINE_PX: float = 30.0

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	call_deferred("_run")


## A board with the given real tiles, as {cell: tier}.
func _real_board(tiers: Dictionary) -> Array:
	var board: Array = Rules.empty_board()
	for cell in tiers:
		board[int(cell)] = Rules.make_tile("real", int(tiers[cell]))
	return board


## Round trip through JSON, the same way a saved file is read back.
func _through_json(raw: Dictionary) -> Dictionary:
	return Rules.normalize(JSON.parse_string(JSON.stringify(raw)))


func _check_pure() -> void:
	expect(Gallery.line(1) == "Gallery: 1 of 7 made. Next to make: Zine.", "line(1) names one made and Zine next (%s)" % Gallery.line(1))
	expect(Gallery.line(3).contains("Short Film"), "line(3) names Short Film as next (%s)" % Gallery.line(3))
	expect(Gallery.line(3) == "Gallery: 3 of 7 made. Next to make: Short Film.", "line(3) is the exact three-tier sentence")
	expect(Gallery.line(7) == "Gallery: all 7 made, Masterpiece included.", "line(7) says all seven are made")
	expect(Gallery.line(0) == Gallery.line(1), "line(0) clamps up to tier 1")
	expect(Gallery.line(99) == Gallery.line(7), "line(99) clamps down to tier 7")
	expect(Gallery.new_entry_line(3) == "New in your gallery: Mixtape.", "a new entry names the tier")

	var noisy: Array = Rules.empty_board()
	noisy[0] = Rules.make_tile("slop", 3)
	noisy[1] = Rules.make_tile("bait", 3)
	noisy[2] = Rules.make_tile("bloat", 3)
	noisy[3] = Rules.make_tile("real", 1)
	expect(Gallery.raised(1, noisy) == 1, "raised ignores slop, bait and bloat tiers")
	expect(Gallery.raised(2, noisy) == 2, "raised never lowers a best of 2 on a noisy board")
	expect(Gallery.raised(2, _real_board({0: 1})) == 2, "a tier 1 board never lowers the gallery")
	expect(Gallery.raised(2, _real_board({0: 5})) == 5, "raised takes a higher real tile on the board")
	expect(Gallery.raised(9, Rules.empty_board()) == 7, "raised clamps a high best down to 7")
	expect(Gallery.raised(-3, Rules.empty_board()) == 1, "raised clamps a low best up to 1")


func _check_progress() -> void:
	expect(int(Progress.fresh_data(5)["gallery_tier"]) == 1, "a fresh save starts the gallery at tier 1")

	var kept: Dictionary = _through_json(Progress.fresh_data(5))
	kept["gallery_tier"] = 4
	expect(int(Progress.validated(_through_json(kept), 5)["gallery_tier"]) == 4, "a valid gallery tier 4 survives validation")

	# Bad values fall back to the highest real tier on the loaded board: here 3.
	var base: Dictionary = Progress.fresh_data(5)
	var game: Dictionary = base["game"]
	var board: Array = game["board"]
	board[0] = Rules.make_tile("real", 3)
	base["game"] = game
	var bad_values: Dictionary = {"string": "4", "zero": 0, "too_high": 8, "missing": null}
	for label in bad_values:
		var raw: Dictionary = _through_json(base)
		if label == "missing":
			raw.erase("gallery_tier")
		else:
			raw["gallery_tier"] = bad_values[label]
		var loaded: Dictionary = Progress.validated(raw, 5)
		expect(Rules.valid_state(loaded["game"]), "a %s gallery tier keeps a valid game" % label)
		expect(int(loaded["gallery_tier"]) == 3, "a %s gallery tier falls back to the board max 3 (got %s)" % [label, str(loaded["gallery_tier"])])


## Puts two tier 2 tiles in row 0 of a fresh game, with nothing else on the board.
func _set_merge_board(app: Node) -> void:
	var state: Dictionary = Rules.new_game(SCENE_SEED)
	state["board"] = _real_board({0: 2, 1: 2})
	state["history"] = []
	state["over"] = false
	app.state = state
	app.refresh()


## Measures the column's minimum height with the gallery line shown and hidden.
func _measure_column(app: Node) -> Dictionary:
	app.gallery_label.visible = true
	await process_frame
	await process_frame
	var shown: float = app.column.get_combined_minimum_size().y
	var line_px: float = app.gallery_label.size.y
	app.gallery_label.visible = false
	await process_frame
	await process_frame
	var hidden: float = app.column.get_combined_minimum_size().y
	app.gallery_label.visible = true
	await process_frame
	await process_frame
	return {"shown": shown, "hidden": hidden, "line": line_px, "forecast": app.forecast_label.size.y}


func _run() -> void:
	_cleanup()
	_check_pure()
	_check_progress()

	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	# The headless window stays 414x896, so the scene is pinned to the 375x812 phone size.
	app.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	app.size = Vector2(PHONE_SIZE)
	await process_frame
	await process_frame
	app.qa_reset(SCENE_SEED)
	app.data["reduce_motion"] = true

	var gallery_size: int = app.gallery_label.get_theme_font_size("font_size")
	expect(gallery_size >= 16, "the gallery line is at least 16 px (%d)" % gallery_size)
	expect(app.gallery_label.is_visible_in_tree(), "the gallery line is visible")

	app.data["gallery_tier"] = 2
	_set_merge_board(app)
	app.refresh()
	expect(app.move("left"), "the merge board moves left")
	expect(int(app.data["gallery_tier"]) == 3, "a Mixtape merge raises the gallery to 3 (%d)" % int(app.data["gallery_tier"]))
	expect(app.status_label.text.begins_with("New in your gallery: Mixtape."),
		"the status opens with the gallery entry (%s)" % app.status_label.text)
	expect(not app.status_label.text.contains("First Mixtape"), "the gallery entry replaces the first-on-board line")
	expect(app.gallery_label.text == Gallery.line(3), "the gallery line shows tier 3 (%s)" % app.gallery_label.text)

	app.undo_move()
	expect(int(app.data["gallery_tier"]) == 3, "undo never lowers the gallery (%d)" % int(app.data["gallery_tier"]))
	expect(app.gallery_label.text == Gallery.line(3), "the gallery line still shows tier 3 after undo")

	# Layout at 375 px wide: the line adds at most one 16 px line to the column.
	var measured: Dictionary = await _measure_column(app)
	var page: float = app.column.get_parent().get_combined_minimum_size().y
	print("Gallery layout at %dx%d (scene %s, column width %.1f): column %.1f px with line, %.1f px without, line %.1f px, forecast %.1f px, page with gutters %.1f px" % [
		PHONE_SIZE.x, PHONE_SIZE.y, str(app.size), app.column.size.x, measured["shown"], measured["hidden"], measured["line"], measured["forecast"], page])
	expect(float(measured["shown"]) - float(measured["hidden"]) <= LINE_PX,
		"the gallery line grows the column by at most %d px (%.1f)" % [int(LINE_PX), float(measured["shown"]) - float(measured["hidden"])])

	app.queue_free()
	await process_frame
	_cleanup()
	print("Gallery: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
