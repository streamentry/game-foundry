extends SceneTree
## Every character the game can show must exist in Godot's built-in fallback font.
## Symbols outside it only render through system fallback, which the game does not
## allow, so the axis and override glyphs are drawn with lines and polygons instead.
const Main = preload("res://scripts/main.gd")
const Rules = preload("res://scripts/rules.gd")
const Settings = preload("res://scripts/settings.gd")

var checks: int = 0
var failures: int = 0
var seen: Dictionary = {}
var sources: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# Constant strings and templates the game can show.
	for name in Rules.NAMES:
		_add("tier name", str(name))
	_add("how to play", Main.HOW_TO)
	for text in [Main.TITLE, Main.MSG_START, Main.MSG_NEW_GAME, Main.MSG_UNDO, Main.MSG_OVER,
			Main.MSG_GAME_OVER, Main.CONFIRM_TEXT, Main.CONFIRM_OK, Main.SIZE_LABEL, Main.REDUCE_LABEL,
			"NIGHT STREET MAP", "How to play", "Game over", "Close", "Undo", "Undo last move", "Restart",
			"New game", "Left", "Up", "Down", "Right", "Override", "Wall", "BLOCKED", "Stuck", "Tier 1", "Start new game",
			"Hint", "Rules", Main.MSG_HINT_NONE, Main.MSG_HINT_TEMPLATE_SLIDE % "Left", Main.MSG_PAIR, Main.MSG_PAIRS,
			"Text size 100 percent, selected", "100%", "125%", "150%",
			Main.MSG_SAVE_RESET_KEPT, Main.MSG_SAVE_RESET_LOST, Main.GARAGE_TITLE, ", new vehicle"]:
		_add("ui text", text)
	_add("new vehicle template", Main.MSG_NEW_VEHICLE_TEMPLATE % ["Delivery Van", 5])
	_add("garage reached template", Main.GARAGE_REACHED_TEMPLATE % [1, "Scooter"])
	_add("garage locked template", Main.GARAGE_LOCKED_TEMPLATE % 6)
	for top in range(0, Rules.TIER_MAX + 1):
		_add("garage list", Main.garage_text(top))
	_add("refused template", Main.MSG_REFUSED_TEMPLATE % "left")
	_add("moved template", Main.MSG_MOVED_TEMPLATE % ["left", 12])
	_add("score template", Main.SCORE_TEMPLATE % 1234)
	_add("stats template", Main.STATS_TEMPLATE % [5678, 42])
	_add("game over template", Main.OVER_TEMPLATE % 42)
	_add("hint merge template", Main.MSG_HINT_TEMPLATE_MERGE % ["Left", 12, Main.MSG_PAIRS, 1234])
	_add("hint slide template", Main.MSG_HINT_TEMPLATE_SLIDE % "Right")

	# Every Label and Button text in a built scene: a board with every tier, an
	# override, a refused tile and the roundabout, with both overlays shown.
	var packed: PackedScene = load("res://scenes/main.tscn")
	var scene: Control = packed.instantiate()
	root.add_child(scene)
	scene.set("persist", false)
	await process_frame
	var sample: Dictionary = Rules.state_from(Rules.parse_board([
		"H1", "V2", "F3", "H4", "V5", "F6", "H7", "V8",
		"X", ".", "H1", "V2", "F3", ".", "X", "H8",
	]), 5, 77)
	scene.set("game", sample)
	scene.call("_refresh")
	for cell in scene.get("cells"):
		cell.flash_blocked(10.0, true)
	(scene.get("help_holder") as Control).visible = true
	(scene.get("over_holder") as Control).visible = true
	scene.call("_refresh")
	await process_frame
	_collect(scene, "scene")
	var dialog: ConfirmationDialog = scene.get("confirm_dialog")
	_add("confirm text", dialog.dialog_text)
	_add("confirm ok", dialog.ok_button_text)
	scene.queue_free()
	await process_frame

	# The fallback font must cover every character in every source string.
	var font: Font = ThemeDB.fallback_font
	expect(font != null, "the engine fallback font is available")
	var missing: Array = []
	for cp in seen.keys():
		if cp < 32:
			continue
		if font != null and not font.has_char(cp):
			missing.append("U+%04X '%s' in %s" % [cp, char(cp), sources[cp]])
	for item in missing:
		push_error("FAIL: not in fallback font: " + item)
	expect(missing.is_empty(), "every displayable character is in the fallback font")

	# Scripts must not depend on system fonts.
	for folder in ["res://scripts", "res://scenes"]:
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd") or file.ends_with(".tscn"):
				var text: String = FileAccess.get_file_as_string(folder.path_join(file))
				expect(not text.contains("SystemFont"), "%s does not use SystemFont" % file)

	var keys: Array = seen.keys()
	keys.sort()
	var glyphs: String = ""
	for cp in keys:
		if cp >= 32:
			glyphs += char(cp)
	print("Glyph set checked (%d distinct): %s" % [keys.size(), glyphs])
	print("Glyphs: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _collect(node: Node, where: String) -> void:
	if node is Label:
		_add("%s label" % where, (node as Label).text)
	elif node is BaseButton:
		_add("%s button" % where, (node as BaseButton).text)
	for child in node.get_children():
		_collect(child, where)


func _add(source: String, text: String) -> void:
	for i in range(text.length()):
		var cp: int = text.unicode_at(i)
		if not seen.has(cp):
			seen[cp] = source
			sources[cp] = source
