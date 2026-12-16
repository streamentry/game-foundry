extends SceneTree
## Hint legality: over seeded rounds in both modes, every hint the computer gives seat 0
## is a legal play, a legal draw or a legal pass, and its "why" is short plain text.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const ROUNDS := 150
const MAX_STEPS := 200
const MIN_POSITIONS := 600
const MAX_WHY_WORDS := 15
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var positions := 0
	var kinds := {"play": 0, "draw": 0, "pass": 0}
	var longest := 0
	var longest_text := ""
	for mode in R.MODES:
		for n in range(1, ROUNDS + 1):
			var st: Dictionary = R.deal(n, mode)
			var steps := 0
			while st["phase"] == "play" and steps < MAX_STEPS:
				steps += 1
				var who: int = st["turn"]
				if who == 0:
					positions += 1
					var where := "%s round %d step %d" % [mode, n, steps]
					var h: Dictionary = AI.hint(st, 0)
					var kind := str(h.get("kind", ""))
					if kind in kinds:
						kinds[kind] += 1
					var words := _check_hint(st, h, where)
					if words > longest:
						longest = words
						longest_text = str(h.get("why", ""))
				var p: Dictionary = AI.choose(st, who)
				if not p.is_empty():
					st = R.play(st, who, p["tile"], p["end"])
				elif R.can_draw(st, who):
					st = R.draw(st, who)
				elif R.can_pass(st, who):
					st = R.pass_turn(st, who)
				else:
					expect(false, "%s round %d step %d: nobody can move" % [mode, n, steps])
					break
	expect(positions >= MIN_POSITIONS, "at least %d seat-0 positions checked (got %d)" % [MIN_POSITIONS, positions])
	print("test_hint_legal: positions %d, plays %d, draws %d, passes %d, longest why %d words" % [positions, kinds["play"], kinds["draw"], kinds["pass"], longest])
	print("longest why: \"%s\"" % longest_text)
	print("test_hint_legal: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Checks one hint against the position it was given for. Returns its word count.
func _check_hint(st: Dictionary, h: Dictionary, where: String) -> int:
	var kind := str(h.get("kind", ""))
	if kind == "play":
		var legal := false
		for p in R.legal_plays(st, 0):
			if p["tile"] == h.get("tile", -1) and p["end"] == h.get("end", ""):
				legal = true
				break
		expect(legal, "%s: hinted play tile %s on end '%s' is not legal" % [where, str(h.get("tile", -1)), str(h.get("end", ""))])
	elif kind == "draw":
		expect(R.can_draw(st, 0) and R.playable_tiles(st, 0).is_empty(), "%s: hinted a draw when a draw is not the only move" % where)
	elif kind == "pass":
		expect(R.can_pass(st, 0), "%s: hinted a pass when passing is not legal" % where)
	else:
		expect(false, "%s: unknown hint kind '%s'" % [where, kind])
	var why := str(h.get("why", ""))
	expect(not why.strip_edges().is_empty(), "%s: hint why is empty" % where)
	var words := why.split(" ", false).size()
	expect(words <= MAX_WHY_WORDS, "%s: hint why has %d words (max %d): %s" % [where, words, MAX_WHY_WORDS, why])
	expect(not "!" in why, "%s: hint why has an exclamation mark: %s" % [where, why])
	expect(not ("%" in why or "{" in why), "%s: hint why has an unfilled format: %s" % [where, why])
	return words
