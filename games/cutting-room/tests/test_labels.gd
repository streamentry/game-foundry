extends SceneTree
## Display line checks for tile names and tier marks (scripts/tile_labels.gd).
## Table: every tile id and "empty" has both line sets, and the lines spell the
## name exactly (hyphen splits aside). Layout: at 100%, 125% and 150% text on a
## 414 x 896 canvas (the narrowest phone case), every visible line fits its
## cell's text width, measured with the real theme font, so no engine wrapping
## or clipping can happen, and no line forces its cell wider.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const TileLabels = preload("res://scripts/tile_labels.gd")
const SCALES: Array = [1.0, 1.25, 1.5]
var checks: int = 0
var failures: int = 0
var widest: Dictionary = {}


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


func _letters(lines: Array) -> String:
	var text: String = ""
	for line in lines:
		text += str(line)
	return text.replace("-", "").replace(" ", "")


func _ids() -> Array:
	var out: Array = [""]
	for id in Rules.NAMES.keys():
		out.append(str(id))
	return out


func _check_table() -> void:
	for id in _ids():
		var key: String = id if id != "" else "empty"
		var name: String = "Empty" if id == "" else str(Rules.NAMES[id])
		expect(TileLabels.LINES.has(key), "%s has a display entry" % key)
		for large in [false, true]:
			var lines: Array = TileLabels.lines_for(id, large)
			var size: String = "large" if large else "normal"
			expect(not lines.is_empty() and lines.size() <= TileLabels.MAX_LINES, "%s %s has 1 to %d lines" % [key, size, TileLabels.MAX_LINES])
			expect(_letters(lines) == name.replace("-", "").replace(" ", ""), "%s %s spells its name, got %s" % [key, size, str(lines)])
			for line in lines:
				expect(str(line) != "" and not str(line).begins_with(" ") and not str(line).ends_with(" "), "%s %s has no empty or padded line" % [key, size])
	for tier in range(1, 6):
		for large in [false, true]:
			var mark: Array = TileLabels.mark_lines("*", tier, large)
			expect(_letters(mark) == "*Tier%d" % tier, "tier %d mark %s spells its tier" % [tier, large])


func _run() -> void:
	_cleanup()
	_check_table()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var sv := SubViewport.new()
	sv.size = Vector2i(414, 896)
	sv.size_2d_override = Vector2i(414, 896)
	sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var app = packed.instantiate()
	sv.add_child(app)
	await process_frame
	app.qa_reset(2026)
	for scale in SCALES:
		app.qa_set_text_scale(scale)
		await _settle()
		var label_text: String = "%d%%" % roundi(float(scale) * 100.0)
		var worst: float = 0.0
		for id in _ids():
			app._paint_cell(0, id)
			await _settle()
			var panel: PanelContainer = app.cell_panels[0]
			var inner: float = panel.size.x - 4.0
			expect(panel.size.x >= 48.0, "cell is at least 48 px wide at %s" % label_text)
			for row in app.name_rows[0] + app.mark_rows[0]:
				var line: Label = row
				if not line.visible:
					continue
				expect(line.autowrap_mode == TextServer.AUTOWRAP_OFF, "line '%s' has autowrap off" % line.text)
				expect(line.get_theme_font_size("font_size") >= 16, "line '%s' is at least 16 px at %s" % [line.text, label_text])
				var font: Font = line.get_theme_font("font")
				var need: float = font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.get_theme_font_size("font_size")).x
				worst = maxf(worst, need)
				expect(need <= line.size.x + 0.5, "%s at %s: '%s' needs %.1f px, line has %.1f" % [str(id), label_text, line.text, need, line.size.x])
			var stacked: float = 0.0
			for row in app.name_rows[0] + app.mark_rows[0]:
				if (row as Label).visible:
					stacked += (row as Label).size.y
			expect(stacked <= panel.size.y + 0.5, "%s at %s: lines fit the cell height (%.1f of %.1f)" % [str(id), label_text, stacked, panel.size.y])
			var column_min: float = app.name_rows[0][0].get_parent().get_combined_minimum_size().x
			expect(column_min <= inner + 0.5, "%s at %s: lines do not force the cell wider (min %.1f, inner %.1f)" % [str(id), label_text, column_min, inner])
		widest[label_text] = worst
	print("Label widest line per text size: " + str(widest))
	app.qa_set_text_scale(1.0)
	sv.queue_free()
	await process_frame
	_cleanup()
	print("Labels: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _settle() -> void:
	for i in 3:
		await process_frame
