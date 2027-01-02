extends RefCounted
## Sets the real screen up in a known state for captures (tools/qa_shot.gd calls main.qa_mode).
## Digits are set by the same calls the keys make. The mode is a list joined by "+": bigtext,
## contrast, d0 to d5 for the drawer, and one of first, play, notes, hint, named, wrong, done, help,
## why, settings, shelf, today.

const Save = preload("res://scripts/save.gd")
const Shelf = preload("res://scripts/shelf.gd")
const Display = preload("res://scripts/kit/display.gd")
const Logic = preload("res://scripts/logic.gd")


static func run(app, mode: String) -> void:
	var parts := mode.split("+")
	app.instant = true
	app.save_path = "user://qa_panels.json"
	app.data = Save.fresh()
	app.data["lang"] = OS.get_environment("QLANG")
	app.data["finished"] = 0 if parts.has("first") else 9
	Display.set_large_text(parts.has("bigtext"))
	Display.set_high_contrast(parts.has("contrast"))
	var drawer := 3
	for k in 6:
		if parts.has("d%d" % k):
			drawer = k
	app.data["at"] = Shelf.key_of(0, 0) if parts.has("first") else Shelf.key_of(drawer, 11)
	if parts.has("shelf"):
		_fill_shelf(app.data)
	app.rebuild()
	if parts.has("first"):
		return
	if parts.has("shelf"):
		app.sheets.shelf(1)
		return
	if parts.has("done"):
		_solve(app, 99)
		app.refresh()
		return
	var asks := parts.has("hint") or parts.has("named") or parts.has("why")
	if asks:
		var found := _a_reason(drawer)
		app._lay(found[0])
		_solve(app, found[1])
	else:
		_solve(app, int(app.bench.values.count(0) * 0.55))
	app.chosen = -1
	if parts.has("notes"):
		_pencil(app)
	elif parts.has("wrong"):
		_spoil(app)
	elif asks:
		app.on_hint()
		if not parts.has("hint"):
			app.on_hint()
		if parts.has("why"):
			app.on_help()
	elif parts.has("help"):
		app.on_help()
	elif parts.has("settings"):
		app.sheets.settings()
	app.refresh()


static func _solve(app, count: int) -> void:
	for k in count:
		var step := Logic.next_step(app.bench.panel, app.bench.values)
		if step.is_empty():
			return
		app.chosen = step["cell"]
		app.on_digit(step["digit"])


## A panel of the drawer, and how many digits to set, so that the next hint is proved by squares.
static func _a_reason(drawer: int) -> Array:
	for n in range(8, 30):
		var panel := Shelf.panel(Shelf.key_of(drawer, n))
		var values: Array = panel["givens"].duplicate()
		for k in 40:
			var step := Logic.next_step(panel, values)
			if step.is_empty():
				break
			if k > 8 and step["before"].size() == 1 and step["before"][0]["cause"].size() > 1:
				return [panel["id"], k]
			values[step["cell"]] = step["digit"]
	return [Shelf.key_of(drawer, 11), 5]


static func _pencil(app) -> void:
	var marks := Logic.candidates(app.bench.panel, app.bench.values)
	app.on_notes()
	for i in marks.size():
		for d in Logic.digits_of(marks[i]):
			app.chosen = i
			app.on_digit(d)


static func _spoil(app) -> void:
	for i in app.bench.values.size():
		if app.bench.values[i] != 0:
			continue
		for j in app.bench.panel["touch"][i]:
			var d := int(app.bench.values[j])
			if d > 0 and d <= int(app.bench.panel["sizes"][i]):
				app.chosen = i
				app.on_digit(d)
				return


static func _fill_shelf(data: Dictionary) -> void:
	for drawer in 6:
		for n in [30, 19, 7, 3, 0, 0][drawer]:
			var p := Shelf.panel(Shelf.key_of(drawer, n))
			data["panels"][p["id"]] = {"values": "".join(PackedStringArray(p["solution"].map(func(d: int) -> String: return str(d)))),
				"notes": [], "hints": 0, "done": n % 9 != 7, "ever": n % 9 != 7}
