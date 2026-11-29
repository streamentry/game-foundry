extends SceneTree
## Accessibility and motion: every visible button and every board cell has a
## spoken name that carries its axis and roundabout, a cell's name follows its
## state (including the blocked cue), reduce motion stops the tile pop, and the
## pop always returns to rest.
const Rules = preload("res://scripts/rules.gd")
const CellView = preload("res://scripts/cell_view.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(30.0)
	watchdog.timeout.connect(func() -> void:
		push_error("Access test watchdog: the run did not finish")
		quit(1))
	call_deferred("_run")


func _settle() -> void:
	await process_frame
	await process_frame


func _tokens(spec: Dictionary) -> Array:
	var out: Array = []
	for _i in 16:
		out.append(".")
	for k in spec.keys():
		out[int(k)] = spec[k]
	return out


func _state(spec: Dictionary) -> Dictionary:
	return Rules.state_from(Rules.parse_board(_tokens(spec)), 5, 3)


## Every visible BaseButton under `node`, skipping hidden branches.
func _visible_buttons(node: Node, out: Array) -> Array:
	for child in node.get_children():
		if child is Control and not (child as Control).is_visible_in_tree():
			continue
		if child is BaseButton:
			out.append(child)
		_visible_buttons(child, out)
	return out


func _names(cells: Array) -> Array:
	var out: Array = []
	for cell in cells:
		out.append(str((cell as Control).accessibility_name))
	return out


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var scene: Control = packed.instantiate()
	root.add_child(scene)
	scene.set("persist", false)
	await _settle()
	var cells: Array = scene.get("cells")

	# Every visible button has a spoken name on the main screen.
	var buttons: Array = _visible_buttons(scene, [])
	expect(buttons.size() >= 10, "the main screen shows its controls (%d buttons)" % buttons.size())
	for button in buttons:
		expect((button as Button).accessibility_name != "", "button has an accessible name: '%s'" % (button as Button).text)
	var arrows: Array = []
	for button in buttons:
		if (button as Button).text in ["Left", "Up", "Down", "Right"]:
			arrows.append((button as Button).accessibility_name)
	expect(arrows.has("Swipe left") and arrows.has("Swipe right") and arrows.has("Swipe up") and arrows.has("Swipe down"),
		"the four arrow buttons are named as swipes: %s" % str(arrows))

	# The help and game-over layers add named controls too.
	(scene.get("help_holder") as Control).visible = true
	scene.call("_refresh")
	await _settle()
	for button in _visible_buttons(scene, []):
		expect((button as Button).accessibility_name != "", "How to play button has an accessible name: '%s'" % (button as Button).text)
	(scene.get("help_holder") as Control).visible = false
	scene.set("game", _state({0: "H1"}))
	(scene.get("game") as Dictionary)["over"] = true
	scene.call("_refresh")
	await _settle()
	for button in _visible_buttons(scene, []):
		expect((button as Button).accessibility_name != "", "game-over button has an accessible name: '%s'" % (button as Button).text)
	scene.set("game", _state({0: "H1"}))
	scene.call("_refresh")
	await _settle()

	# Every board cell is named, with its place, tile, tier, axis and roundabout.
	var before: Array = _names(cells)
	expect(cells.size() == Rules.CELLS, "sixteen board cells")
	for name in before:
		expect(str(name) != "", "every board cell has a name")
	expect(str(before[0]).begins_with("Row 1, column 1: Scooter, tier 1, moves left-right"), "a horizontal tile is named with its axis (%s)" % before[0])
	expect(str(before[1]).begins_with("Row 1, column 2: empty"), "an empty cell is named empty (%s)" % before[1])
	expect(str(before[5]).contains("roundabout"), "the roundabout cell is named (%s)" % before[5])

	# Axis words for every kind of tile.
	scene.set("game", Rules.state_from(Rules.parse_board(_tokens({0: "V2", 1: "F3", 2: "X"})), 5, 3))
	scene.call("_refresh")
	await _settle()
	expect(str(cells[0].accessibility_name).contains("moves up-down"), "a vertical tile says moves up-down (%s)" % cells[0].accessibility_name)
	expect(str(cells[1].accessibility_name).contains("moves any way"), "a free tile says moves any way (%s)" % cells[1].accessibility_name)
	expect(str(cells[2].accessibility_name).contains("override wall"), "an override is named (%s)" % cells[2].accessibility_name)

	# Glyphs sit inside the tile with at least 4 px to spare, at every size shown.
	for glyph in ["H", "V", "F", "override"]:
		expect(CellView.glyph_fits(glyph, 84.0, true), "the %s glyph sits 4 px inside an 84 px tile with names" % glyph)
		expect(CellView.glyph_fits(glyph, 84.0, false), "the %s glyph sits 4 px inside an 84 px tile above 100%% text" % glyph)

	# A blocked tile keeps its tier in the corner while the band says BLOCKED.
	scene.set("game", _state({0: "V2"}))
	scene.call("_refresh")
	await _settle()
	scene.call("_move", "right")
	await _settle()
	var corner: Label = cells[0].get("_corner")
	expect(corner.text == "2", "a blocked tile shows its tier in the corner (%s)" % corner.text)
	expect((cells[0].get("_tier") as Label).text == "BLOCKED", "the band still says BLOCKED")
	var cue_end: SceneTreeTimer = create_timer(1.1)
	await cue_end.timeout
	expect(corner.text == "", "the corner tier clears when the cue ends")

	# A cell's name follows a move that changes it, and the cue adds the word blocked.
	scene.set("game", _state({0: "H1"}))
	scene.call("_refresh")
	await _settle()
	var start_names: Array = _names(cells)
	scene.call("_move", "right")
	await _settle()
	var after_names: Array = _names(cells)
	expect(start_names != after_names, "cell names change after a move")
	expect(str(after_names[3]).contains("Scooter") and str(after_names[3]).contains("row 1") == false, "the tile's new cell is named (%s)" % after_names[3])
	expect(str(after_names[0]).contains("empty"), "the cell the tile left is named empty (%s)" % after_names[0])

	scene.set("game", _state({0: "V1"}))
	scene.call("_refresh")
	scene.call("_move", "right")
	await _settle()
	expect(str(cells[0].accessibility_name).ends_with(", blocked"), "a refused tile is named blocked (%s)" % cells[0].accessibility_name)
	var cue_wait: SceneTreeTimer = create_timer(1.1)
	await cue_wait.timeout
	expect(not str(cells[0].accessibility_name).ends_with(", blocked"), "the blocked word leaves the name when the cue ends (%s)" % cells[0].accessibility_name)

	# Text size buttons are named with their size and state.
	var sizes: Array = scene.get("text_size_buttons")
	expect(sizes.size() == 3, "three text size buttons")
	expect(str((sizes[0] as Button).accessibility_name).begins_with("Text size 100 percent"), "the 100 percent button is named (%s)" % (sizes[0] as Button).accessibility_name)
	expect(str((sizes[0] as Button).accessibility_name).ends_with(", selected"), "the current size is named as selected")

	# Reduce motion: no tile pop at all.
	scene.set("reduce_motion", true)
	scene.set("game", _state({0: "H1"}))
	scene.call("_refresh")
	scene.call("_move", "right")
	var still: bool = true
	for cell in cells:
		if not (cell as CellView).offset_transform_scale.is_equal_approx(Vector2.ONE):
			still = false
	expect(still, "with reduce motion on, no tile pops after a move")

	# Motion on: the arriving tile pops, then every cell returns to rest.
	scene.set("reduce_motion", false)
	scene.set("game", _state({0: "H1"}))
	scene.call("_refresh")
	scene.call("_move", "right")
	var popped: bool = false
	for cell in cells:
		if (cell as CellView).offset_transform_scale.x > 1.0:
			popped = true
	expect(popped, "with motion on, the arriving tile pops")
	var rest_wait: SceneTreeTimer = create_timer(0.6)
	await rest_wait.timeout
	var settled: bool = true
	for cell in cells:
		if not (cell as CellView).offset_transform_scale.is_equal_approx(Vector2.ONE):
			settled = false
	expect(settled, "every cell returns to its exact rest scale after the pop")

	print("Access: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
