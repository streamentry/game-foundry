extends SceneTree
## Glyph check (control characters such as line breaks are layout, not glyphs): every character the game can display must exist in Godot's built-in
## font (ThemeDB.fallback_font), so no system-font fallback is ever needed. Covers
## tile names and glyphs, badges, every built control's text, the How to play text
## and every status or dialog template.
const Rules = preload("res://scripts/rules.gd")
const Style = preload("res://scripts/tile_style.gd")
const Main = preload("res://scripts/main.gd")

var checks: int = 0
var failures: int = 0
var seen: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# Sanity: the built-in font really lacks an arrow, so the check below can fail.
	expect(not ThemeDB.fallback_font.has_char(0x2191), "sanity: built-in font lacks the up arrow U+2191")
	call_deferred("_run")


## Records every character of one displayed string and checks the font has it.
func _check_text(text: String, where: String) -> void:
	var font: Font = ThemeDB.fallback_font
	for i in range(text.length()):
		var code: int = text.unicode_at(i)
		if code < 32:
			continue
		seen[char(code)] = true
		expect(font.has_char(code), "%s: U+%04X (%s) missing from the built-in font in \"%s\"" % [where, code, char(code), text])


func _walk(node: Node) -> void:
	for child in node.get_children():
		if child is Label:
			_check_text((child as Label).text, "Label")
		elif child is OptionButton:
			var choice: OptionButton = child
			for i in range(choice.item_count):
				_check_text(choice.get_item_text(i), "OptionButton item")
		elif child is Button:
			_check_text((child as Button).text, "Button")
		_walk(child)


func _run() -> void:
	# Tile names, glyphs and badges for every kind and tier, at every tell.
	for tell in Style.TELLS:
		for tier in range(1, Rules.MAX_REAL_TIER + 1):
			var look: Dictionary = Style.describe(Rules.make_tile("real", tier), tell)
			_check_text(str(look["name"]), "real tile name")
			_check_text(str(look["glyph"]), "real tile glyph")
			_check_text("T%d" % tier, "tier label")
		for tier in range(1, Rules.MAX_SLOP_TIER + 1):
			var slop: Dictionary = Style.describe(Rules.make_tile("slop", tier), tell)
			_check_text(str(slop["name"]), "slop tile name")
			_check_text(str(slop["glyph"]), "slop tile glyph")
			_check_text(str(slop["badge"]), "badge")
			_check_text(str(Style.describe(Rules.make_tile("bait", tier), tell)["name"]), "bait name")
			_check_text(str(Style.describe(Rules.make_tile("bloat", tier), tell)["name"]), "bloat name")
	for glyph in Style.GLYPHS:
		_check_text(str(glyph), "glyph table")
	for name in Rules.REAL_NAMES:
		_check_text(str(name), "real name table")

	# Every fixed copy string, with placeholders replaced by sample text.
	for key in Main.COPY:
		var sample: String = str(Main.COPY[key]).replace("%d", "10").replace("%s", "s")
		_check_text(sample, "copy " + key)
	_check_text(Main.HOW_TO, "How to play")
	for choice in Main.TELL_CHOICES + Main.TEXT_CHOICES + Main.ARROW_LABELS.values():
		_check_text(str(choice), "choice")

	# Every control that is actually built, at 100% and at 150% text.
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	_walk(app)
	_check_text(app.confirm.dialog_text, "confirm dialog")
	_check_text(app.confirm.ok_button_text, "confirm button")
	_check_text(app.confirm.get_label().text, "confirm label")
	app.help_panel.visible = true
	_walk(app.help_panel)
	app.qa_set_text_scale(1.5)
	await process_frame
	_walk(app)
	_check_text(app.confirm.get_label().text, "confirm label at 150%")

	var chars: Array = seen.keys()
	chars.sort()
	var listing: String = ""
	for c in chars:
		listing += c
	print("Glyph set checked (%d distinct): %s" % [chars.size(), listing])
	print("Glyphs: %d checks, %d failures" % [checks, failures])
	app.queue_free()
	quit(0 if failures == 0 else 1)
