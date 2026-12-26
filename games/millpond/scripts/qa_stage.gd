extends RefCounted
## QA hooks for the play screen: stages a named moment of a real game by playing it, for
## tests, tools/qa_shot.gd and the store pictures. Every staged game is played through the
## same taps a person makes. A stage is played once and then replayed from its step list.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/kit/display.gd")

const Problems = preload("res://scripts/problems.gd")

const QA_NODES := 3000  # the sharp level's budget while staging, so it is quick
const PROBLEM_MODES := ["problem", "problem_wrong", "problem_solved", "shelf"]
const PROBLEM_QA := 12  # the problem the stages open: Moving, number 13

static var _qa_made := {}


static func reset(h, seed_no: int) -> void:
	h.instant = true
	h.data["coach"] = Palette.COACH_DONE
	h.data["game_no"] = seed_no
	h.data["first"] = 0
	h.st = R.new_game(0, h.data["fly"])
	h.new_game()


## Plays `count` of the human side's steps as `level` would (a take is a step of its own).
static func play(h, count: int, level: String = "steady") -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3 + int(h.data["game_no"])
	for _i in count:
		if not h.my_turn():
			return
		var found := AI.choose(h.st, level, rng, h.search, QA_NODES)
		if found["steps"].is_empty():
			return
		var code: int = found["steps"][0]
		if R.kind(code) == "move":
			h.tap_point(R.from(code))
		h.tap_point(R.to(code))


static func _until(h, done: Callable, level: String = "steady") -> bool:
	for _i in 400:
		if done.call():
			return true
		if R.is_over(h.st):
			return false
		play(h, 1, level)
	return false


## Tries seeds until `done` holds on the human's turn.
static func _find(h, done: Callable, level: String, first_seed: int) -> void:
	for s in 60:
		reset(h, first_seed + s)
		if _until(h, done, level):
			return


## `mode` may carry options after "+": morning, night, large, contrast, or a language code,
## as in "mill+night+large" or "help+de".
static func enter(h, mode: String) -> void:
	var options := mode.split("+")
	mode = options[0]
	var redo := false
	for i in range(1, options.size()):
		var o := options[i]
		if o in ["morning", "night"]:
			h.data["look"] = o
			redo = true
		elif o == "large":
			Display.set_large_text(true)
		elif o == "contrast":
			Display.set_high_contrast(true)
		elif I18n.is_known(o):
			h.data["lang"] = o
			redo = true
	if redo:
		h.rebuild()
	Display.apply(h)
	h.instant = true
	h.sharp_nodes = QA_NODES
	h.data["two"] = false
	h.data["fly"] = true
	h.data["level"] = "steady"
	if mode in PROBLEM_MODES:
		_stage_problem(h, mode)
	elif _qa_made.has(mode):
		# Staged once, then replayed: the same game every time, and quick.
		var made: Dictionary = _qa_made[mode]
		for k in ["two", "level", "first", "game_no"]:
			h.data[k] = made[k]
		h._new_epoch()
		h.st = R.replay(made["first"], true, made["log"])
		h._clear_marks()
		h.data["coach"] = 0 if mode == "launch" else Palette.COACH_DONE
		h.data["counted"] = false
		if R.is_over(h.st):
			h._finish()
		else:
			h.took_note = made["note"]
			h.persist()
	else:
		_stage(h, mode)
		_qa_made[mode] = {"two": h.data["two"], "level": h.data["level"], "first": h.st["first"], "game_no": h.data["game_no"],
			"log": h.st["log"].duplicate(), "note": h.took_note}
	match mode:
		"select":
			h.sel = R.sources(h.st)[0]
		"hint", "why":
			h.hint()
			if mode == "why":
				h.sheets.open_help()
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()
	h.sharp_nodes = AI.SHARP_NODES
	h.instant = DisplayServer.get_name() == "headless"
	h.render()


## Mill problems: an open problem before, during and after a wrong step, and the shelf.
static func _stage_problem(h, mode: String) -> void:
	h.problems.leave()
	match mode:
		"problem":
			h.problems.open(PROBLEM_QA)
		"problem_wrong":
			h.problems.open(PROBLEM_QA)
			h.problems.tap_step(h.problems.wrong_step())
		"problem_solved":
			h.problems.open(PROBLEM_QA)
			h.problems.tap_step(int(Problems.LIST[PROBLEM_QA]["s"]))
			for _i in 2:  # then any step the hint shows, until the mill closes
				h.problems.hint()
				if not h.hint_steps.is_empty():
					h.problems.tap_step(h.hint_steps[0])
		"shelf":
			h.data["solved"] = [0, 1, 2, 3, 4, 5, 6]
			h.sheets.open_shelf()


static func _stage(h, mode: String) -> void:
	match mode:
		"launch":
			reset(h, 1)
			h.data["coach"] = 0
		"place", "menu":
			reset(h, 4)
			play(h, 5)
		"mill":
			_find(h, func() -> bool: return h.st["taking"] and h.st["turn"] == 0 and not R.shielded(h.st).is_empty(), "sharp", 2)
		"move", "select":
			_find(h, func() -> bool: return h.my_turn() and R.phase(h.st, 0) == "move" and h.st["log"].size() >= 24, "steady", 4)
		"trail":
			h.data["level"] = "sharp"
			_find(h, func() -> bool: return h.my_turn() and not h.st["taking"] and h.trail().get("steps", []).size() == 2 and R.phase(h.st, 1) != "place", "gentle", 3)
		"fly":
			h.data["level"] = "sharp"
			_find(h, func() -> bool: return h.my_turn() and R.phase(h.st, 0) == "fly", "gentle", 3)
		"hint", "why":
			reset(h, 4)
			play(h, 7)
		"two":
			h.data["two"] = true
			reset(h, 8)
			play(h, 14)
		"win":
			h.data["level"] = "gentle"
			_find(h, func() -> bool: return R.is_over(h.st) and R.winner(h.st) == 0, "sharp", 3)
		"lose":
			h.data["level"] = "sharp"
			_find(h, func() -> bool: return R.is_over(h.st) and R.winner(h.st) == 1, "gentle", 3)
		"help":
			reset(h, 4)
