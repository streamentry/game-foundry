extends SceneTree
## Hints are legal and short: over whole computer-vs-computer hands (player 0 follows
## its own hints), every draw and discard hint names a legal move with a non-empty
## "why" of at most 15 words and no "!", and every hand reaches its end.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const HANDS := 300
const MAX_ACTIONS := 400
const WHY_WORDS := 15

var checks := 0
var failures := 0
var hints := 0
var longest := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var started := Time.get_ticks_msec()
	for n in range(1, HANDS + 1):
		_play_hand(n)
	print("test_hint_legal: %d checks, %d failures, %d hints, longest why %d words" % [checks, failures, hints, longest])
	print("test_hint_legal: %.1f s" % ((Time.get_ticks_msec() - started) / 1000.0))
	quit(1 if failures > 0 else 0)


func _play_hand(n: int) -> void:
	var st := R.deal(n)
	var actions := 0
	while st["phase"] != "over" and actions < MAX_ACTIONS:
		actions += 1
		if st["turn"] == 0:
			st = _hint_step(st, n)
		else:
			st = _computer_step(st)
	expect(st["phase"] == "over", "hand %d ends within %d actions" % [n, MAX_ACTIONS])
	expect(R.valid(st), "hand %d ends in a valid state" % n)


## Player 0 takes the hint's move: the hinted pile, or the hinted discard (knocking
## when the hint says the hand is low enough to knock).
func _hint_step(st: Dictionary, n: int) -> Dictionary:
	if st["phase"] == "draw":
		var d := AI.draw_hint(st, 0)
		_check_why(d["why"], "draw hint, hand %d" % n)
		expect(d["from"] in ["stock", "discard"], "draw hint names a pile, hand %d" % n)
		expect(R.can_draw(st, 0, d["from"]), "draw hint is legal, hand %d (%s)" % [n, d["from"]])
		return R.draw(st, 0, d["from"])
	var h := AI.discard_hint(st, 0)
	_check_why(h["why"], "discard hint, hand %d" % n)
	expect(R.can_discard(st, 0, h["card"]), "discard hint is legal, hand %d" % n)
	var knock: bool = h["dw"] <= R.KNOCK_MAX and R.can_knock(st, 0, h["card"])
	if knock:
		return R.knock(st, 0, h["card"])
	return R.discard(st, 0, h["card"])


## Player 1 is the computer: AI.draw_choice and AI.discard_choice, as in test_rules.
func _computer_step(st: Dictionary) -> Dictionary:
	if st["phase"] == "draw":
		return R.draw(st, 1, AI.draw_choice(st))
	var pick := AI.discard_choice(st)
	if pick["knock"]:
		return R.knock(st, 1, pick["card"])
	return R.discard(st, 1, pick["card"])


func _check_why(why: String, label: String) -> void:
	hints += 1
	var trimmed := why.strip_edges()
	var words := trimmed.split(" ", false)
	longest = maxi(longest, words.size())
	expect(not trimmed.is_empty(), "%s: why is empty" % label)
	expect(words.size() <= WHY_WORDS, "%s: why has %d words: %s" % [label, words.size(), why])
	expect(not why.contains("!"), "%s: why has an exclamation mark: %s" % [label, why])
