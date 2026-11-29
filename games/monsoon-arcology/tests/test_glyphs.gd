extends SceneTree
## Every character the game can show exists in the built-in font (Open Sans, the
## engine fallback). No symbol relies on system font fallback.
const Progress = preload("res://scripts/progress.gd")
const Climate = preload("res://scripts/climate.gd")
const TileView = preload("res://scripts/tile_view.gd")
var checks: int = 0
var failures: int = 0
var seen: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(20.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Glyph test watchdog: UI did not finish")
	quit(1)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _add(text: String) -> void:
	for i in range(text.length()):
		seen[text.unicode_at(i)] = true


## Walks every node so labels and buttons in hidden overlays are included.
func _collect(node: Node) -> void:
	if node is Label or node is BaseButton or node is RichTextLabel:
		_add(str(node.get("text")))
		var font: Font = node.get_theme_font("font") if node is Label or node is BaseButton else node.get_theme_font("normal_font")
		expect(font == ThemeDB.fallback_font, "%s uses the built-in font, not a system font" % node.name)
	for child in node.get_children():
		_collect(child)


func _run() -> void:
	_cleanup()
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	# Every overlay is shown once so its text is built and checked.
	for key in app.overlays.keys():
		app._show(key)
		await process_frame
	app._hide_overlays()
	_collect(app)
	# Tile text, accessibility names and the tier badge.
	for name in TileView.NAMES:
		_add(str(name))
	for t in range(0, 12):
		_add(str(t))
	_add("Water")
	_add("empty")
	_add("Row 1, column 1: ")
	_add(", tier ")
	_add(", at risk of wilting")
	# Season names, rules and forecasts.
	for season in Climate.SEASONS:
		_add(Climate.season_name(season))
		_add(Climate.rule_line(season))
	for moves in [0, 1, 14, 15, 29, 30, 44, 45, 59]:
		var next: Dictionary = Climate.forecast(moves)
		_add("Next: %s in %d moves" % [next["name"], next["moves_until"]])
	# Status and event messages produced by the real code paths.
	app._try_move("left")
	app._undo()
	_add(app.message_label.text)
	app._announce({"season_changed": true, "season": "heatwave", "wilted": 2, "crushed": 1, "won_now": true, "gained": 8})
	_add(app.message_label.text)
	app._announce({"season_changed": false, "season": "temperate", "wilted": 0, "crushed": 0, "won_now": false, "gained": 0})
	_add(app.message_label.text)
	app._refresh_over_text()
	_add(app.over_body.text)
	app._message("Undone. The climate has rewound too.")
	_add(app.message_label.text)
	app._message("Nothing moves down. Try another direction.")
	_add(app.message_label.text)
	app._cycle_text_size()
	_add(app.message_label.text)
	app._cycle_text_size()
	app._cycle_text_size()
	app._cycle_text_size()
	app._hide_overlays()
	await process_frame
	_collect(app)
	var glyphs: Array = seen.keys()
	glyphs.sort()
	var missing: Array = []
	var shown: Array = []
	for code in glyphs:
		var ch: String = char(code)
		shown.append(ch if code > 32 else "[%d]" % code)
		# Line breaks and spaces are layout, not glyphs.
		if code <= 32:
			continue
		if not ThemeDB.fallback_font.has_char(code):
			missing.append("U+%04X" % code)
	expect(missing.is_empty(), "every displayable character is in the built-in font (missing: %s)" % ", ".join(PackedStringArray(missing)))
	print("Glyphs checked: %d distinct characters: %s" % [glyphs.size(), "".join(PackedStringArray(shown))])
	app.queue_free()
	await process_frame
	_cleanup()
	print("Glyphs: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
