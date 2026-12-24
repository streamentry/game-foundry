extends SceneTree
## The painted fleet: every solution is drawn as one ship of each length, wrong shapes are never
## drawn as ships, and the tray ticks a ship only while one of that length is on the chart.
const Factory = preload("res://scripts/level_factory.gd")
const FleetView = preload("res://scripts/fleet_view.gd")
const Rules = preload("res://scripts/rules.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _entries(ships: Array) -> Array:
	var out: Array = []
	out.resize(25)
	out.fill(0)
	for index in ships:
		out[int(index)] = 1
	return out


func _lengths(entries: Array) -> Array:
	var out: Array = []
	for run in FleetView.runs(entries):
		if run["ship"]:
			out.append(run["cells"].size())
	out.sort()
	return out


## The first Hint press never rings or focuses a ship square, and the painted table is dark
## enough behind the text everywhere (4.5:1 for the muted ink).
func _check_hint_and_table(app: Node) -> void:
	var saved: Dictionary = app.state.duplicate(true)
	for index in range(0, Factory.COUNT, 7):
		app.Progress.set_level(app.state, index)
		app._load_level()
		var solution: Array = Factory.FIXTURES[index]["solution"]
		for cell in range(25):
			if not solution.has(cell) and int(app.state["entries"][cell]) == 0 and cell % 3 != 0:
				app._set_entry(cell, 2)
		root.gui_release_focus()
		app._hint()
		expect(not solution.has(app.hint_index), "puzzle %d: the first Hint press does not ring a ship square" % (index + 1))
		for cell in solution:
			expect(not app.cells[cell].has_focus(), "puzzle %d: the first Hint press does not focus a ship square" % (index + 1))
	app.state = saved
	app._load_level()
	for i in 4:
		await process_frame
	var painting: Image = (load("res://assets/art/table.png") as Texture2D).get_image()
	painting.resize(207, 310, Image.INTERPOLATE_BILINEAR)
	var worst := 99.0
	for y in range(painting.get_height()):
		for x in range(painting.get_width()):
			worst = minf(worst, (app.INK_MUTED.srgb_to_linear().get_luminance() + 0.05) / (painting.get_pixel(x, y).srgb_to_linear().get_luminance() + 0.05))
	expect(worst >= 4.5, "text is readable on every part of the table painting (worst %.2f:1)" % worst)


func _run() -> void:
	for index in range(Factory.COUNT):
		expect(_lengths(_entries(Factory.FIXTURES[index]["solution"])) == [1, 2, 3], "puzzle %d is drawn as ships of 1, 2 and 3" % (index + 1))
	for index in range(Factory.COUNT):
		var fixture: Dictionary = Factory.FIXTURES[index]
		var solution: Array = fixture["solution"]
		var blank: Array = Rules.blank(Factory.make(index))
		for run in FleetView.runs(blank, Rules.ship_cells(blank)):
			if run["ship"]:
				var whole := true
				for cell in run["cells"]:
					for next in Rules.neighbors(cell):
						whole = whole and (run["cells"].has(next) or not solution.has(next))
				expect(whole, "puzzle %d: a given square is not shown as a smaller ship than it is" % (index + 1))
	expect(FleetView.runs(_entries([7]), [7])[0]["ship"] == false, "a lone given square is a tile")
	var closed := _entries([7])
	for index in [2, 6, 8, 12]:
		closed[index] = 2
	expect(FleetView.runs(closed, [7])[0]["ship"], "water on every side makes it a ship")
	expect(FleetView.runs(_entries([7, 8]), [7])[0]["ship"] == false, "two squares with an open end stay tiles")
	expect(FleetView.runs(_entries([7, 8, 9]), [7])[0]["ship"], "three squares cannot grow")
	expect(FleetView.runs(_entries([7]), [7], true)[0]["ship"], "a solved chart shows every ship")
	expect(_lengths(_entries([0, 1, 5])).is_empty(), "a bent run is not a ship")
	expect(_lengths(_entries([0, 1, 2, 3])).is_empty(), "a run of four is not a ship")
	expect(_lengths(_entries([4, 5])) == [1, 1], "the end of a row does not join the next row")
	expect(FleetView.runs(_entries([])).is_empty(), "an empty chart has no ships")

	var tray = FleetView.new()
	tray.tray = true
	root.add_child(tray)
	tray.show_tray(_entries([0, 1]))
	expect(tray.placed.has(2) and not tray.placed.has(3) and not tray.placed.has(1), "only the two-square ship is ticked")
	expect(tray.accessibility_description.contains("2-square ship: placed") and tray.accessibility_description.contains("3-square ship: not placed"), "the tray is described in words")
	tray.show_tray(_entries([0]))
	expect(not tray.placed.has(2), "taking a square away takes the tick away")
	tray.queue_free()

	for size in [Vector2i(414, 896), Vector2i(504, 896), Vector2i(672, 896)]:
		root.size = size
		root.content_scale_size = size
		var app = load("res://scenes/main.tscn").instantiate()
		root.add_child(app)
		app.motion.reduced_motion = true
		for i in 6:
			await process_frame
		expect(app.hint_button.get_global_rect().end.y <= size.y, "%s: the chart and its tools fit the first screen" % str(size))
		app._load_level()
		for index in Factory.FIXTURES[int(app.state["level"])]["solution"]:
			if int(app.state["entries"][index]) != 1:
				app._set_entry(index, 1)
		for i in 6:
			await process_frame
		expect(app.onward_button.visible and app.onward_button.get_global_rect().end.y <= size.y, "%s: Next puzzle is on the first screen" % str(size))
		var chart: Rect2 = app.cells[0].get_global_rect()
		if size.x == 414:
			await _check_hint_and_table(app)
		expect((app.fleet.get_global_rect().position + app.fleet.origin).distance_to(chart.position) < 1.0 and is_equal_approx(app.fleet.cell, chart.size.x), "%s: ships sit on their squares" % str(size))
		app.queue_free()
		await process_frame
		for file in DirAccess.get_files_at("user://"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	print("fleet view checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
