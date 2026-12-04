extends SceneTree
## Every character the game can display must exist in Godot's built-in font, so no platform
## falls back to a system font. Gathers the How to play text, every message template, the
## status lines for every cell content, the labels and buttons of the built scene, and the
## size and score labels.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Main = preload("res://scripts/main.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _walk(node: Node, out: Array) -> void:
	out.append(node)
	for child in node.get_children():
		_walk(child, out)


func _run() -> void:
	Progress.remove_files()
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var texts: PackedStringArray = PackedStringArray()
	for line in Main.HOW_LINES:
		texts.append(line)
	for msg in [Main.MSG_NEW, Main.MSG_REFUSED, Main.MSG_UNDO, Main.MSG_NO_SAVE, Main.MSG_OVER, Main.MSG_RESTART,
			Main.MSG_SUGGEST_NOTHING, Main.MSG_RECOVERED]:
		texts.append(msg)
	# Suggest lines for every move name, with a sample gain.
	for move in ["Orbit left", "Orbit right", "Thrust out", "Thrust in"]:
		texts.append(Main.MSG_SUGGEST_MERGE % [move, 12])
		texts.append(Main.MSG_SUGGEST_NONE % move)
	for name in Rules.TIER_NAMES:
		texts.append(name)
	# First-of-tier status line for every tier that can be announced (3 to 8).
	for tier in range(3, Rules.MAX_TIER + 1):
		texts.append(" First %s this orbit." % Rules.tier_name(tier))
	texts.append_array(PackedStringArray(["Debris", "Laser Broom", "Empty"]))
	# Status line for every cell content, at every row and sector.
	for code in [0, 1, 2, 3, 4, 5, 6, 7, 8, Rules.DEBRIS, Rules.BROOM]:
		var layout: Array = []
		for i in Rules.CELLS:
			layout.append(code)
		app.state = Rules.state_from_cells(layout, 3)
		for index in [0, 7, 8, 23]:
			app._inspect(index)
			texts.append(app.status_label.text)
	# Every direction's status line, with and without the event clauses.
	app.state["last_kessler"] = 1
	app.state["last_broom"] = 1
	for dir in Rules.DIRS:
		texts.append(app._describe(dir))
	app.state = Rules.state_from_cells(_empty_cells(), 3)
	app._move("left")
	texts.append(app.status_label.text)
	app._refresh()
	texts.append(app.score_label.text)
	texts.append(app.debris_label.text)
	app._show_over()
	texts.append(app.over_score.text)
	for scale in Progress.TEXT_SCALES:
		app._set_text_scale(float(scale))
		texts.append(app.size_button.text)
		texts.append(app.size_button.accessibility_name)
	app._set_text_scale(1.0)
	var nodes: Array = []
	_walk(app, nodes)
	for n in nodes:
		if n is Label or n is BaseButton:
			texts.append(String(n.text))
	texts.append(app.confirm.title)
	texts.append(app.confirm.dialog_text)
	texts.append(app.confirm.get_ok_button().text)
	texts.append(app.confirm.get_cancel_button().text)
	var font: Font = ThemeDB.fallback_font
	var missing: Array = []
	var seen: Dictionary = {}
	for s in texts:
		for i in s.length():
			var cp: int = s.unicode_at(i)
			seen[cp] = true
			if not font.has_char(cp):
				missing.append("%s (U+%04X in \"%s\")" % [char(cp), cp, s.left(24)])
	var listed: Array = seen.keys()
	listed.sort()
	var glyphs: String = ""
	for cp in listed:
		glyphs += char(int(cp))
	print("Glyphs checked: %d strings, %d distinct characters: %s" % [texts.size(), listed.size(), glyphs])
	expect(missing.is_empty(), "every displayable character is in the built-in font (missing: %s)" % str(missing))
	expect(not app.theme.default_font is SystemFont, "the theme does not use a system font")
	app.queue_free()
	await process_frame
	Progress.remove_files()
	print("Glyphs: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _empty_cells() -> Array:
	var out: Array = []
	for i in Rules.CELLS:
		out.append(0)
	return out
