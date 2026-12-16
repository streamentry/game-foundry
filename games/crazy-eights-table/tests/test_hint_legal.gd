extends SceneTree
## Hint legality over whole hands: for 2, 3 and 4 players, 100 seeded hands each. The
## human (seat 0) asks AI.hint at every turn and follows it; the computers play with
## AI.choose_play. Every hint must be a legal move, and every why must be short, calm
## and free of developer text.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const MAX_WORDS := 16
const DEV_TEXT := ["%", "{", "}", "[", "]", "_", "<", "@", "null", "Nil", "Array", "Dictionary", "res://", "push_"]
var checks := 0
var failures := 0
var hints_checked := 0
var kinds := {"card": 0, "stock": 0, "pass": 0, "none": 0}
var eights_followed := 0
var unfinished: Array = []
var longest_why := 0
var longest_text := ""


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	for n in [2, 3, 4]:
		for num in range(1, 101):
			_play_hand(num, n, num % 5 == 0)
	expect(hints_checked > 0, "the human was asked for hints")
	print("test_hint_legal: hands=%d hints=%d (card %d, stock %d, pass %d, none %d) eights=%d longest_why=%d words" % [
		300, hints_checked, kinds["card"], kinds["stock"], kinds["pass"], kinds["none"], eights_followed, longest_why])
	if longest_text != "":
		print("test_hint_legal: longest why: \"%s\"" % longest_text)
	print("test_hint_legal: hands not finished in 4000 steps (players/hand): %s" % str(unfinished))
	print("test_hint_legal: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _play_hand(num: int, players: int, draw_one: bool) -> void:
	var st := R.deal(num, players, draw_one)
	var steps := 0
	while st["phase"] != "over" and steps < 4000:
		steps += 1
		var who: int = st["turn"]
		if who == 0:
			st = _human_turn(st, num, players)
		else:
			st = _computer_turn(st, who)
		if not R.valid(st):
			expect(false, "invalid table after step %d (n=%d, hand %d)" % [steps, players, num])
			return
	# Informational: a hand that hits the step cap is a stall, not a hint failure (see report).
	if st["phase"] != "over":
		unfinished.append("%d/%d" % [players, num])


func _human_turn(st: Dictionary, num: int, players: int) -> Dictionary:
	var label := "hand %d, %d players" % [num, players]
	var h := AI.hint(st, 0)
	var kind: String = h["kind"]
	var why: String = h["why"]
	hints_checked += 1
	if kinds.has(kind):
		kinds[kind] += 1
	expect(kind != "none", "%s: no hint on the human's turn" % label)
	_check_why(why, label)
	match kind:
		"card":
			var card: int = h["card"]
			expect(R.can_play(st, 0, card), "%s: hinted card %d is legal" % [label, card])
			if not R.can_play(st, 0, card):
				return st
			var n := R.play(st, 0, card)
			if n["phase"] == "suit":
				eights_followed += 1
				n = R.choose_suit(n, 0, AI.choose_suit(n, 0))
				expect(n["phase"] == "play" or n["phase"] == "over", "%s: a suit pick follows the hinted 8" % label)
			return n
		"stock":
			expect(R.can_draw(st, 0), "%s: the stock hint is a legal draw" % label)
			expect(R.legal_plays(st, 0).is_empty(), "%s: the stock hint only when nothing matches" % label)
			if not R.can_draw(st, 0):
				return st
			return R.draw(st, 0)
		"pass":
			expect(R.can_pass(st, 0), "%s: the pass hint is a legal pass" % label)
			if not R.can_pass(st, 0):
				return st
			return R.pass_turn(st, 0)
	return st


func _computer_turn(st: Dictionary, who: int) -> Dictionary:
	while R.can_draw(st, who):
		st = R.draw(st, who)
	var card := AI.choose_play(st, who)
	if card >= 0:
		st = R.play(st, who, card)
		if st["phase"] == "suit":
			st = R.choose_suit(st, who, AI.choose_suit(st, who))
		return st
	return R.pass_turn(st, who)


func _check_why(why: String, label: String) -> void:
	if why.strip_edges() == "":
		return
	var words := why.strip_edges().split(" ", false).size()
	if words > longest_why:
		longest_why = words
		longest_text = why
	expect(words <= MAX_WORDS, "%s: why is at most %d words (%d): %s" % [label, MAX_WORDS, words, why])
	expect(not why.contains("!"), "%s: why has no exclamation mark: %s" % [label, why])
	var dev := ""
	for token in DEV_TEXT:
		if why.contains(token):
			dev = token
			break
	expect(dev == "", "%s: why has no developer text (%s): %s" % [label, dev, why])
