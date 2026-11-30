extends SceneTree
## Glyph checks: every character the game can display must exist in Godot's
## built-in fallback font. Gathers the tile and recipe names, glyph tables,
## poster and share text, every status message, every cell state and every
## Label, Button and CheckButton text in the built scene (hidden panels too).
const Rules = preload("res://scripts/rules.gd")
const Poster = preload("res://scripts/poster.gd")
const Progress = preload("res://scripts/progress.gd")
const TileLabels = preload("res://scripts/tile_labels.gd")
var checks: int = 0
var failures: int = 0
var texts: Array = []
var fonts_ok: bool = true


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	_add_constants(app)
	_add_statuses(app)
	_add_cells(app)
	app.game = _stuck_state()
	app._refresh()
	_collect(app)
	app.game = Rules.new_game(5)
	app._refresh()
	_collect(app)
	app.queue_free()
	await process_frame

	var font: Font = ThemeDB.fallback_font
	var seen: Dictionary = {}
	var missing: Array = []
	for text in texts:
		var line: String = str(text)
		for i in range(line.length()):
			var code: int = line.unicode_at(i)
			if code <= 32:
				continue
			seen[code] = true
			if not font.has_char(code) and not missing.has(code):
				missing.append(code)
	var listed: Array = seen.keys()
	listed.sort()
	var shown: String = ""
	for code in listed:
		shown += String.chr(code) + " "
	print("Glyphs checked: %d distinct, %d strings: %s" % [listed.size(), texts.size(), shown])
	expect(missing.is_empty(), "every displayed codepoint exists in the fallback font; missing %s" % str(missing))
	expect(fonts_ok, "every label uses the built-in font (no SystemFont)")
	expect(texts.size() > 100, "the walk covered the whole scene")
	_cleanup()
	print("Glyphs: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _add_constants(app) -> void:
	for id in Rules.NAMES.keys():
		texts.append(str(Rules.NAMES[id]))
	for row in Rules.recipe_rows():
		texts.append(str(row["a"]) + str(row["b"]) + str(row["result"]))
	for glyph in app.GLYPHS:
		texts.append(str(glyph))
	texts.append(app.MONTAGE_GLYPH)
	for roman in app.ROMAN:
		texts.append(str(roman))
	for genre in Poster.GENRES:
		texts.append(str(genre))
	for word in Poster.TITLE_FIRST:
		texts.append(str(word))
	for word in Poster.TITLE_LAST:
		texts.append(str(word))
	texts.append(Poster.FALLBACK_GENRE)
	for n in range(1, 6):
		texts.append(Poster.star_text(n))
	for loose in [0, 1, 4]:
		texts.append(Poster.tagline_for(loose))
	var poster: Dictionary = Poster.make({"board": _stuck_state()["board"], "score": 1240})
	texts.append(Poster.share_text(poster))
	texts.append(str(poster["title"]) + " " + str(poster["genre"]))


func _add_statuses(app) -> void:
	texts.append(app.MSG_NOTHING % "left")
	texts.append(app.MSG_WRAPPED_REFUSE)
	texts.append(app.MSG_WRAPPED)
	texts.append(app.MSG_BLACKOUT % 5)
	texts.append(app.MSG_MONTAGE % 5)
	texts.append(app.MSG_MERGE % 40)
	texts.append(app.MSG_BUMP % "up")
	texts.append(app.MSG_SAVE_FAILED)
	texts.append(app.MSG_UNDO)
	texts.append(app.MSG_NEW_FILM)
	texts.append(app.MSG_COPIED)
	texts.append(app.MSG_TEXT_SIZE % 125)
	texts.append(app.MSG_DIALOG_TITLE)
	texts.append(app.MSG_DIALOG_TEXT)
	texts.append(app.MSG_SAVE_RESET)
	texts.append(app.SHELF_TITLE)
	texts.append(app.SHELF_EMPTY)


## Paints every tile state into cell 0 and records the cell's labels.
func _add_cells(app) -> void:
	var ids: Array = Rules.BASE_IDS + [Rules.MONTAGE, ""]
	for id in Rules.NAMES.keys():
		ids.append(id)
	for id in ids:
		app._paint_cell(0, str(id))
		for row in app.name_rows[0] + app.mark_rows[0]:
			texts.append((row as Label).text)
	# Both line-break tables, every line, plus the tier marks at each size.
	for id in TileLabels.LINES.keys():
		for large in [false, true]:
			for line in TileLabels.lines_for(str(id), large):
				texts.append(str(line))
	for tier in range(1, 6):
		for large in [false, true]:
			for line in TileLabels.mark_lines(app.GLYPHS[tier], tier, large):
				texts.append(str(line))


func _collect(node: Node) -> void:
	for child in node.get_children():
		if child is Label:
			texts.append((child as Label).text)
			if (child as Label).get_theme_font("font") != ThemeDB.fallback_font:
				fonts_ok = false
		elif child is BaseButton:
			texts.append((child as BaseButton).text)
		_collect(child)


## A full board with no legal move, so the wrap panel fills in.
func _stuck_state() -> Dictionary:
	var cycle: Array = ["setup", "hero", "chase", "romance"]
	var board: Array = []
	for r in range(Rules.SIZE):
		for c in range(Rules.SIZE):
			board.append(cycle[(c + r) % 4])
	return {"board": board, "score": 120, "moves": 9, "rng": 555, "over": true,
		"history": [], "changed": false}
