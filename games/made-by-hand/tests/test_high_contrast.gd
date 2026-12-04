extends SceneTree
## High contrast checks: the setting saves and validates, every text and background pair
## used in the game reaches 7:1 with the setting on, outlines turn solid ink, and the
## switch works in the real scene at a 48 px target.
const Progress = preload("res://scripts/progress.gd")
const Style = preload("res://scripts/tile_style.gd")
const Ui = preload("res://scripts/ui_kit.gd")
const Rules = preload("res://scripts/rules.gd")

const TARGET_RATIO: float = 7.0

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	call_deferred("_run")


## Every text and background pair the game draws with the setting on.
func _pairs() -> Array:
	var ink: Color = Color(Style.INK)
	var pairs: Array = [
		["ink on paper", ink, Ui.PAPER],
		["ink on tray", ink, Ui.TRAY],
		["ink on card", ink, Ui.CARD],
		["ink on accent", ink, Ui.ACCENT],
	]
	for hex in Style.REAL_FILLS:
		pairs.append(["ink on real fill " + str(hex), ink, Color(str(hex))])
	pairs.append(["ink on slop subtle", ink, Color(Style.SLOP_FILL_SUBTLE)])
	pairs.append(["ink on slop clear", ink, Color(Style.SLOP_FILL_CLEAR)])
	pairs.append(["ink on bait", ink, Color(Style.BAIT_FILL)])
	pairs.append(["ink on bloat", ink, Color(Style.BLOAT_FILL)])
	pairs.append(["badge #FFFDF7 on ink", Color("#FFFDF7"), ink])
	return pairs


func _check_contrast_pairs() -> void:
	for pair in _pairs():
		var ratio: float = Ui.contrast_ratio(pair[1], pair[2])
		print("Contrast %s: %.2f : 1" % [pair[0], ratio])
		expect(ratio >= TARGET_RATIO, "%s is %.2f : 1, below 7.0" % [pair[0], ratio])


func _check_progress() -> void:
	expect(Progress.fresh_data(3)["high_contrast"] == false, "a fresh game has high contrast off")
	expect(Progress.validated({"version": 1, "high_contrast": true}, 3)["high_contrast"] == true,
		"a saved true high contrast survives validation")
	expect(Progress.validated({"version": 1, "high_contrast": "yes"}, 3)["high_contrast"] == false,
		"a string high contrast falls back to false")
	expect(Progress.validated({"version": 1, "high_contrast": 1}, 3)["high_contrast"] == false,
		"a number high contrast falls back to false")
	expect(Progress.validated({"version": 1, "best": 4}, 3)["high_contrast"] == false,
		"an older save with no high contrast key loads with false")


func _check_outlines() -> void:
	var samples: Array = [
		Rules.make_tile("real", 2),
		Rules.make_tile("slop", 2),
		Rules.make_tile("bait", 2),
		Rules.make_tile("bloat", 1),
	]
	var names: Array = ["real", "slop", "bait", "bloat"]
	for i in range(samples.size()):
		var on: Dictionary = Style.describe(samples[i], "clear", true)
		var off: Dictionary = Style.describe(samples[i], "clear", false)
		expect(on["outline"] == Color(Style.INK) and int(on["outline_width"]) == 3,
			"%s with high contrast has solid ink and a 3 px outline" % names[i])
		expect(off["outline"] == Color(Style.OUTLINE) and int(off["outline_width"]) == 2,
			"%s with high contrast off keeps the old outline" % names[i])
		expect(Style.describe(samples[i], "clear")["outline_width"] == 2,
			"%s with the default argument keeps a 2 px outline" % names[i])
	expect(float(Style.describe(samples[1], "clear", true)["stroke_width"]) == 3.0,
		"slop tell strokes are 3 px with high contrast")
	expect(float(Style.describe(samples[1], "clear", false)["stroke_width"]) == 2.0,
		"slop tell strokes are 2 px with high contrast off")


func _find_named(node: Node, title: String) -> Control:
	for child in node.get_children():
		if child is Control and str(child.accessibility_name) == title:
			return child
		var found: Control = _find_named(child, title)
		if found != null:
			return found
	return null


## With high contrast on, every cell has the 3 px outline. Off, the old widths hold:
## 2 px for tiles and 1 px for empty cells.
func _all_cells_outlined(app: Node, high: bool) -> bool:
	for cell in app.cells:
		var expected: int = 3 if high else (1 if str(cell.look["kind"]) == "empty" else 2)
		if int(cell.look["outline_width"]) != expected:
			return false
	return true


func _run() -> void:
	_cleanup()
	_check_contrast_pairs()
	_check_progress()
	_check_outlines()

	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	# qa_reset keeps this run from writing the player's save file.
	app.qa_reset(7)
	await process_frame

	var toggle: CheckButton = _find_named(app, "High contrast") as CheckButton
	expect(toggle != null, "the High contrast toggle exists")
	if toggle != null:
		expect(toggle.is_visible_in_tree(), "the High contrast toggle is visible")
		expect(toggle.size.y >= 48.0, "the High contrast toggle is at least 48 px tall (%.0f)" % toggle.size.y)
	expect(_all_cells_outlined(app, false), "cells start with the old outline widths")

	app.set_high_contrast(true)
	await process_frame
	expect(Ui.high_contrast == true, "turning the setting on sets Ui.high_contrast")
	expect(_all_cells_outlined(app, true), "with high contrast on, every cell shows a 3 px outline")
	expect(app.cells[0].look["outline"] == Color(Style.INK), "with high contrast on, cell outlines are ink")
	toggle = _find_named(app, "High contrast") as CheckButton
	expect(toggle != null and toggle.button_pressed, "the High contrast toggle shows on after the rebuild")
	var note: Label = Ui.label("note", 16, Ui.INK_MUTED)
	expect(note.get_theme_color("font_color") == Color(Style.INK), "muted label text becomes ink with high contrast on")
	note.free()

	app.set_high_contrast(false)
	await process_frame
	expect(Ui.high_contrast == false, "turning the setting off clears Ui.high_contrast")
	expect(_all_cells_outlined(app, false), "with high contrast off, cells return to the old outline widths")
	expect(app.data["high_contrast"] == false, "the off setting is stored")

	Ui.high_contrast = false
	app.queue_free()
	await process_frame
	_cleanup()
	print("HighContrast: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
