extends SceneTree
## Every character the game can display must exist in the built-in font
## (ThemeDB.fallback_font). Gathers text from the real scene (labels, buttons,
## dialogs, the How to play card, the game over card), every tile name and tier
## text, and the status lines produced by 200 seeded runs.
const Rules = preload("res://scripts/rules.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0
var texts: Array = []


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	Progress.delete_saved()
	call_deferred("_run")


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app: Control = packed.instantiate()
	root.add_child(app)
	await process_frame
	_walk(app)
	for code in range(0, Catalog.PLANNER + 1):
		texts.append(Catalog.name_of(code))
		texts.append(Catalog.tier_text(code))
	for code in [Catalog.CREW, Catalog.PATROL, Catalog.GETAWAY, Catalog.DRIVER, Catalog.PLANNER]:
		texts.append(Catalog.name_of(code))
	for scale in Catalog.TEXT_SCALES:
		texts.append("Text size %d%%" % roundi(float(scale) * 100.0))
	texts.append("Score 0123456789 Best 0123456789 Heat 0 of 5 Heat 5 of 5")
	texts.append("Nothing can slide up. Try another way.")
	texts.append("No slide can move a tile.\nScore 1. Best 2.")
	texts.append_array(_status_lines())
	var font: Font = ThemeDB.fallback_font
	expect(font != null, "the built-in fallback font is available")
	var unique: Dictionary = {}
	for text in texts:
		unique[str(text)] = true
	var seen: Dictionary = {}
	for s in unique.keys():
		for i in range(s.length()):
			var cp: int = s.unicode_at(i)
			if cp < 32:
				continue
			seen[cp] = true
			expect(font.has_char(cp), "glyph U+%04X in \"%s\" is missing from the built-in font" % [cp, s.left(40)])
	var listed: Array = []
	for cp in seen.keys():
		listed.append(char(int(cp)))
	listed.sort()
	print("Glyphs checked: %d distinct characters in %d distinct strings: %s" % [seen.size(), unique.size(), "".join(PackedStringArray(listed))])
	app.queue_free()
	await process_frame
	Progress.delete_saved()
	finish()


## Every status line a player can see, from 200 seeded random-policy runs.
func _status_lines() -> Array:
	var out: Array = []
	var dirs: Array = ["up", "down", "left", "right"]
	for g in range(200):
		var state: Dictionary = Rules.new_game(1000 + g * 7919, {})
		var policy: RandomNumberGenerator = RandomNumberGenerator.new()
		policy.seed = g + 1
		var steps: int = 0
		while not bool(state["over"]) and steps < 400:
			out.append(str(state["note"]))
			state = Rules.apply_move(state, {"dir": dirs[policy.randi() % 4]})
			steps += 1
	return out


## Collects text from every Label, Button, Window title and dialog in the tree.
func _walk(node: Node) -> void:
	if node is Label:
		texts.append((node as Label).text)
	if node is BaseButton:
		texts.append((node as BaseButton).text)
	if node is ConfirmationDialog:
		texts.append((node as ConfirmationDialog).dialog_text)
		texts.append((node as ConfirmationDialog).ok_button_text)
		texts.append((node as ConfirmationDialog).cancel_button_text)
	if node is Window:
		texts.append((node as Window).title)
	for child in node.get_children():
		_walk(child)


func finish() -> void:
	print("Glyphs: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
