extends RefCounted
## Sets the real screen up in a known state for captures (tools/qa_shot.gd calls main.qa_mode).
## Every state is reached by playing hints, the same calls the keys make. The mode is a list joined
## by "+": bigtext, contrast, and one of first, line, play, picked, hint, help, settings, new, over,
## classic, small.

const Tray = preload("res://scripts/tray.gd")
const Play = preload("res://scripts/play.gd")
const Save = preload("res://scripts/save.gd")
const Hint = preload("res://scripts/hint.gd")
const Display = preload("res://scripts/kit/display.gd")
const LINE_SEED := 5


static func run(app, mode: String) -> void:
	var parts := mode.split("+")
	app.instant = true
	app.save_path = "user://qa_tray.json"
	app.data = Save.fresh(20270102)
	app.data["lang"] = OS.get_environment("QLANG")
	Display.set_large_text(parts.has("bigtext"))
	Display.set_high_contrast(parts.has("contrast"))
	var n := 8
	if parts.has("classic"):
		n = 9
	elif parts.has("small"):
		n = 7
	Play.new_tray(app.data, Tray.fresh(n, Tray.TRAYS[n], 20270102))
	app.rebuild()
	if parts.has("first"):
		return
	if parts.has("over"):
		_play_until_full(app)
		app.refresh()
		app.sheets.over()
		return
	if parts.has("line"):
		# A deal in which following the hints reaches a line early, on an open tray.
		Play.new_tray(app.data, Tray.fresh(8, Tray.TRAYS[8], LINE_SEED))
		_play_to_line(app)
		app.refresh()
		app.on_hint()
		return
	_play(app, 16)
	app.refresh()
	if parts.has("picked"):
		_pick(app)
	elif parts.has("hint"):
		app.on_hint()
	elif parts.has("help"):
		app.on_hint()
		app.on_help()
	elif parts.has("settings"):
		app.sheets.settings()
	elif parts.has("new"):
		app.on_new()


static func _play(app, turns: int) -> void:
	for i in turns:
		var h := Hint.find(app.data["tray"])
		if h.is_empty():
			break
		var trial: Dictionary = app.data.duplicate(true)
		Play.move(trial, h["from"], h["to"])
		if trial["tray"]["over"]:
			break
		Play.move(app.data, h["from"], h["to"])
		app.data["moves_ever"] = int(app.data["moves_ever"]) + 1


## Plays on until the hint has a line to finish, on a tray with something to look at.
static func _play_to_line(app) -> void:
	for i in 60:
		var h := Hint.find(app.data["tray"])
		if h.is_empty() or (i >= 9 and h["reason"] == "line" and int(app.data["tray"]["sewn"]) >= 5):
			return
		_play(app, 1)


## Fills the tray with the first move that does not sew, until no square is free.
static func _play_until_full(app) -> void:
	_play(app, 14)
	for i in 600:
		var tray: Dictionary = app.data["tray"]
		if tray["over"]:
			return
		var moved := false
		for from in tray["board"].size():
			if int(tray["board"][from]) == Tray.EMPTY:
				continue
			var reach := Tray.reachable(tray, from)
			if not reach.is_empty():
				Play.move(app.data, from, reach[(i * 7) % reach.size()])
				moved = true
				break
		if not moved:
			return


static func _pick(app) -> void:
	var tray: Dictionary = app.data["tray"]
	var best := -1
	var most := 0
	for i in tray["board"].size():
		var reach := Tray.reachable(tray, i)
		if reach.size() > most:
			most = reach.size()
			best = i
	if best >= 0:
		app.on_square(best)
