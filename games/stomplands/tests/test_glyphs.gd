extends SceneTree
## Every displayed character must exist in the bundled fallback font (no system
## font fallback). Collects text from the tile tables, the How to play text and the
## live scene under several states. Prints "Glyphs: N checks, M failures" and the set.
const Codes = preload("res://scripts/codes.gd")
const Rules = preload("res://scripts/rules.gd")
const Main = preload("res://scripts/main.gd")
const CellText = preload("res://scripts/cell_text.gd")
var checks: int = 0
var failures: int = 0
var seen: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func add_text(text: String) -> void:
	for i in range(text.length()):
		var cp: int = text.unicode_at(i)
		if cp >= 32:
			seen[cp] = true


func add_tree_text(node: Node) -> void:
	if node is Label:
		add_text((node as Label).text)
	elif node is OptionButton:
		var option := node as OptionButton
		for i in range(option.item_count):
			add_text(option.get_item_text(i))
	elif node is BaseButton:
		add_text((node as Button).text)
	elif node is ConfirmationDialog:
		add_text((node as ConfirmationDialog).dialog_text)
		add_text((node as ConfirmationDialog).ok_button_text)
	for child in node.get_children():
		add_tree_text(child)


func board_of(cells: Array, giants: Array = []) -> Dictionary:
	return Rules.custom(cells, giants)


func _run() -> void:
	var font: Font = ThemeDB.fallback_font
	add_text("Stomplands")
	add_text(Main.HOW_TO)
	for label in Main.ARROW_LABELS.values():
		add_text(String(label))
	for label in Main.ARROW_NAMES.values():
		add_text(String(label))
	for line in CellText.candidate_lines():
		add_text(line)
	for code in range(Codes.RUBBLE + 1):
		add_text(String(Codes.NAMES[code]))
		add_text(String(Codes.GLYPHS[code]))

	for code in range(Codes.HUT, Codes.MAX_TIER + 1):
		add_text(String(Codes.GLYPHS[code]) + " " + str(code))
	for word in ["Your Giant", "Wild Giant", "power", "How to play", "Game over", "New game",
			"Close", "Undo", "Restart", "Reduce motion", "Text size", "Score 0", "Best 0", "100%", "125%", "150%"]:
		add_text(word)
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	add_tree_text(app)
	var hut: Array = []
	hut.resize(Codes.CELLS)
	hut.fill(Codes.EMPTY)
	hut[0] = Codes.HUT
	var ladder: Array = []
	for i in range(Codes.CELLS):
		ladder.append(Codes.HUT + i % Codes.MAX_TIER)
	var states: Array = [
		board_of(hut),
		board_of(ladder),
		board_of(hut, [{"r": 1, "c": 0, "power": 4, "wild": false}]),
		board_of(hut, [{"r": 0, "c": 3, "power": 3, "wild": true}]),
	]
	var over_cells: Array = []
	for i in range(Codes.CELLS):
		over_cells.append(Codes.HUT if (i / Codes.SIZE + i % Codes.SIZE) % 2 == 0 else Codes.SUBURB)
	states.append(board_of(over_cells))
	var waiting: Dictionary = board_of(hut)
	waiting["hatch_move"] = 3
	waiting["moves"] = 4
	states.append(waiting)
	for st in states:
		app.state = st
		app._refresh()
		add_tree_text(app)
	app.qa_reset(20261129)
	app.qa_play_moves(12)
	add_tree_text(app)
	app.qa_set_text_scale(1.5)
	add_tree_text(app)
	app.qa_set_text_scale(1.0)
	app.help_panel.visible = true
	add_tree_text(app)
	var checked: PackedStringArray = PackedStringArray()
	var codes: Array = seen.keys()
	codes.sort()
	for cp: int in codes:
		var ok: bool = font.has_char(cp)
		expect(ok, "character U+%04X '%s' is in the fallback font" % [cp, char(cp)])
		checked.append("%s(U+%04X)" % [char(cp), cp])
	expect(codes.size() > 40, "the glyph set covers the displayed text (%d characters)" % codes.size())
	print("Glyph set checked (%d): %s" % [codes.size(), " ".join(checked)])
	app.queue_free()
	await process_frame
	print("Glyphs: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
