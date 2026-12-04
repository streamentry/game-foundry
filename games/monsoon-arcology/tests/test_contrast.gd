extends SceneTree
## WCAG contrast of every text and tile edge pair in both modes, the High contrast
## switch through the real scene (saved and reloaded), and the optional save key.
const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/rules.gd")
const TileView = preload("res://scripts/tile_view.gd")
const Main = preload("res://scripts/main.gd")
var checks: int = 0
var failures: int = 0
var lowest_text: float = INF
var lowest_edge: float = INF


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## WCAG relative luminance with sRGB linearisation.
static func luminance(c: Color) -> float:
	return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b)


static func _linear(channel: float) -> float:
	if channel <= 0.03928:
		return channel / 12.92
	return pow((channel + 0.055) / 1.055, 2.4)


## WCAG contrast ratio, always at least 1.0.
static func contrast(a: Color, b: Color) -> float:
	var l1: float = luminance(a)
	var l2: float = luminance(b)
	return (maxf(l1, l2) + 0.05) / (minf(l1, l2) + 0.05)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(30.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Contrast test watchdog: UI did not finish")
	quit(1)


func _cleanup() -> void:
	for suffix in ["", ".tmp", Progress.BAD_SUFFIX]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _well_colour(app: Node) -> Color:
	var style: StyleBoxFlat = app.board_frame.get_theme_stylebox("panel") as StyleBoxFlat
	return style.bg_color if style != null else Color.BLACK


func _text_pair(label: String, fg: Color, bg: Color, minimum: float) -> void:
	var ratio: float = contrast(fg, bg)
	lowest_text = minf(lowest_text, ratio)
	expect(ratio >= minimum, "%s is %.2f:1, needs %.1f" % [label, ratio, minimum])


func _edge_pair(label: String, fill: Color, well: Color, minimum: float) -> void:
	var ratio: float = contrast(fill, well)
	lowest_edge = minf(lowest_edge, ratio)
	expect(ratio >= minimum, "%s is %.2f:1, needs %.1f" % [label, ratio, minimum])


func _check_default_mode() -> void:
	for i in range(1, 12):
		var fill: Color = TileView.FILLS[i]
		_text_pair("INK on tile tier %d" % i, TileView.INK, fill, 4.5)
	_text_pair("INK on water", TileView.INK, TileView.WATER_FILL, 4.5)
	_text_pair("INK on empty cell", TileView.INK, TileView.EMPTY_FILL, 4.5)
	_text_pair("button ink on button", Main.BUTTON_INK, Main.BUTTON, 4.5)
	_text_pair("INK on the New run primary", Main.INK, Main.PRIMARY, 4.5)
	for season in Main.TINTS.keys():
		var tint: Color = Main.TINTS[season]
		_text_pair("INK on the %s tint" % season, Main.INK, tint, 4.5)


func _check_high_contrast_mode() -> void:
	var well: Color = Main.WELL_HIGH_CONTRAST
	_text_pair("INK on the white name plate", Main.INK, Color("#FFFFFF"), 7.0)
	for i in range(1, 12):
		var fill: Color = TileView.FILLS[i]
		_edge_pair("tile tier %d edge against the well" % i, fill, well, 3.0)
	_edge_pair("water edge against the well", TileView.WATER_FILL, well, 3.0)
	_edge_pair("empty cell edge against the well", Color("#FFFFFF"), well, 3.0)


func _check_saved_setting_round_trip() -> void:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	expect(not bool(app.progress["high_contrast"]), "a fresh run starts with high contrast off")
	app.qa_set_high_contrast(true)
	expect(bool(app.progress["high_contrast"]), "the switch stores high contrast in the run")
	expect(bool(Progress.load_saved(1)["high_contrast"]), "the switch is saved to disk")
	var all_on: bool = true
	for tile in app.tiles:
		all_on = all_on and (tile as TileView).high_contrast
	expect(all_on, "every tile shows high contrast after the switch is turned on")
	expect(_well_colour(app) == Main.WELL_HIGH_CONTRAST, "the board well turns near-black")
	app.queue_free()
	await process_frame

	var again: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(again)
	await process_frame
	await process_frame
	expect(bool(again.progress["high_contrast"]), "high contrast survives a restart")
	expect(again.contrast_check.button_pressed, "the High contrast switch shows on after a restart")
	var restored_on: bool = true
	for tile in again.tiles:
		restored_on = restored_on and (tile as TileView).high_contrast
	expect(restored_on, "tiles are high contrast after a restart")
	again.qa_set_high_contrast(false)
	var all_off: bool = true
	for tile in again.tiles:
		all_off = all_off and not (tile as TileView).high_contrast
	expect(all_off, "every tile returns to the default look when the switch is off")
	expect(_well_colour(again) == Main.WELL, "the board well returns to the default colour")
	expect(not bool(Progress.load_saved(1)["high_contrast"]), "turning the switch off is saved")
	again.queue_free()
	await process_frame


func _check_progress_key() -> void:
	var old_save: Dictionary = Progress.fresh(1)
	old_save.erase("high_contrast")
	old_save["best_score"] = 77
	var old_loaded: Dictionary = Progress.validated(old_save, 1)
	expect(int(old_loaded["best_score"]) == 77, "an old save without high_contrast keeps its best score")
	expect(not bool(old_loaded["high_contrast"]), "an old save without high_contrast loads with it off")

	var bad_save: Dictionary = Progress.fresh(1)
	bad_save["best_score"] = 77
	bad_save["high_contrast"] = "yes"
	var bad_loaded: Dictionary = Progress.validated(bad_save, 1)
	expect(int(bad_loaded["best_score"]) == 77, "a non-boolean high_contrast keeps the save and its best score")
	expect(not bool(bad_loaded["high_contrast"]), "a non-boolean high_contrast falls back to off")

	var on_save: Dictionary = Progress.fresh(1)
	on_save["high_contrast"] = true
	expect(bool(Progress.validated(on_save, 1)["high_contrast"]), "a saved high_contrast true is kept on load")
	expect(not bool(Progress.fresh(1)["high_contrast"]), "a fresh save has high contrast off")


func _run() -> void:
	_cleanup()
	_check_default_mode()
	_check_high_contrast_mode()
	_check_progress_key()
	await _check_saved_setting_round_trip()
	_cleanup()
	print("Contrast: %d checks, %d failures" % [checks, failures])
	print("Contrast: lowest text ratio %.2f:1, lowest tile edge ratio %.2f:1" % [lowest_text, lowest_edge])
	quit(0 if failures == 0 else 1)
