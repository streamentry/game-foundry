extends SceneTree
## Every displayed character must exist in the bundled fallback font, so no text
## depends on system font fallback. Collects text from the tier names, the How to play
## text, the dialogs and the live scene under several states (every tier, Doomscroll,
## a focus tile pausing noise, game over, text sizes). Prints the glyph set checked.
## Run with:
##   godot --headless --path games/attention-span --script res://tests/test_glyphs.gd
const Rules = preload("res://scripts/rules.gd")
const Main = preload("res://scripts/main.gd")
var checks: int = 0
var failures: int = 0
var seen: Dictionary = {}


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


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
	elif node is CheckButton:
		add_text((node as CheckButton).text)
	elif node is ConfirmationDialog:
		var dialog := node as ConfirmationDialog
		add_text(dialog.title)
		add_text(dialog.dialog_text)
		add_text(dialog.ok_button_text)
	for child in node.get_children():
		add_tree_text(child)


func cell(tier: int, timer: int = -1) -> Dictionary:
	var value: int = timer
	if value < 0:
		value = 4 if tier <= Rules.NOISE_MAX else 0
	return {"kind": "tile", "tier": tier, "timer": value}


## A board holding one of every tile kind, a Doomscroll block and a focus tile
## that pauses two noise tiles.
func every_kind_board() -> Array:
	var board: Array = []
	for i in 16:
		board.append(null)
	board[0] = cell(1, 3)
	board[1] = cell(2, 1)
	board[2] = cell(3, 6)
	board[3] = cell(4)
	board[4] = {"kind": "doom", "tier": 0, "timer": 0}
	board[5] = cell(5)
	board[6] = cell(6)
	board[7] = cell(7)
	board[8] = cell(8)
	board[9] = cell(1, 2)
	return board


func state_of(board: Array, over: bool = false) -> Dictionary:
	return {"rng": 77, "pace": "gentle", "board": board, "score": 128, "moves": 9,
		"over": over}


func _run() -> void:
	var font: Font = ThemeDB.fallback_font
	for name in Rules.TIER_NAMES:
		add_text(str(name))
	add_text(Main.HOW_TO)
	for word in ["Attention Span", "Turn noise into lasting work.", "Score 128", "Best 0",
			"Moves 9", "Left", "Up", "Down", "Right", "Undo", "Restart", "How to play", "New run",
			"Reduce motion", "Pace", "Text size", "Standard: 4 moves", "Gentle: 6 moves",
			"Text 100%", "Text 125%", "Text 150%", "Run over. Score 128, best 0.",
			"Doom-scroll", "dead block", "tier 1", "no countdown", "focus: pauses nearby",
			"empty", "4 left", "1 left", ", paused", "paused",
			"Focus tiles pause the noise beside them.", "Merge equal noise. Unmerged noise rots.",
			"No swipe changes the board. Undo or restart.",
			"That swipe changes nothing. Try another direction.",
			"Start a new run at the Standard pace? This run ends now."]:
		add_text(word)
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app: Node = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	add_tree_text(app)
	app.load_state(state_of(every_kind_board()))
	add_tree_text(app)
	app.load_state(state_of(every_kind_board(), true))
	add_tree_text(app)
	app.qa_reset(20261129)
	app.qa_play_moves(12)
	add_tree_text(app)
	app.qa_set_text_scale(1.5)
	await process_frame
	add_tree_text(app)
	app.qa_set_text_scale(1.25)
	await process_frame
	add_tree_text(app)
	app.qa_set_text_scale(1.0)
	await process_frame
	app._toggle_how_to()
	add_tree_text(app)
	app._ask_restart()
	add_tree_text(app)
	app.restart_dialog.hide()
	app.queue_free()
	await process_frame

	var checked: PackedStringArray = PackedStringArray()
	var codes: Array = seen.keys()
	codes.sort()
	for cp: int in codes:
		expect(font.has_char(cp), "character U+%04X '%s' is in the fallback font" % [cp, char(cp)])
		checked.append("%s(U+%04X)" % [char(cp), cp])
	expect(codes.size() > 40, "the glyph set covers the displayed text (%d characters)" % codes.size())
	print("Glyph set checked (%d): %s" % [codes.size(), " ".join(checked)])
	print("Glyphs: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
