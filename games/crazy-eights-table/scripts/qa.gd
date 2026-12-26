extends RefCounted
## QA hooks for tests, tools/qa_shot.gd and store captures. Every function drives the
## game through its own methods (taps, hints, choices) or builds a known table.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")


## A fresh deterministic hand, coach done, you to lead.
static func reset(h, seed_no: int) -> void:
	h.instant = true
	h.scores = h._zero_scores()
	h.coach_step = h.COACH.size()
	var num := seed_no
	while (num - 1) % h.players() != 0:
		num += 1
	h.start_hand(num)


## Plays n of your turns through the game's own methods (hint, then the move it names).
static func play_moves(h, n: int) -> void:
	for _i in n:
		if h.st["phase"] == "over":
			break
		var guard := 0
		while h.my_turn() and guard < 40:
			guard += 1
			var hint: Dictionary = AI.hint(h.st, 0)
			if hint["kind"] == "card":
				h.tap_card(hint["card"])
				if h.st["phase"] == "suit":
					h.choose_suit(AI.choose_suit(h.st, 0))
				break
			elif hint["kind"] == "stock":
				h.tap_stock()
			elif hint["kind"] == "pass":
				h.pass_turn()
				break
			else:
				break


static func codes(text: String) -> Array:
	var out: Array = []
	for code in text.split(" ", false):
		out.append(R.SUITS.find(code.right(1)) * 13 + R.RANKS.find(code.left(code.length() - 1)))
	return out


## A table for screenshots and tests: `mine` and each entry of `theirs` are card codes
## ("8S 4H"); `top` is the pile's top card. Everything else is the stock.
static func table(h, mine: String, theirs: Array, top: String, suit_code: String = "") -> void:
	var hands: Array = [codes(mine)]
	for t in theirs:
		hands.append(codes(t))
	var used := {}
	for hand in hands:
		for c in hand:
			used[c] = true
	var tc: int = codes(top)[0]
	used[tc] = true
	var rest: Array = []
	for c in 52:
		if not used.has(c):
			rest.append(c)
	var s: int = R.SUITS.find(suit_code) if suit_code != "" else R.suit(tc)
	h.st = {"players": hands.size(), "hands": hands, "stock": rest, "discard": [tc], "turn": 0, "phase": "play",
		"suit": s, "drew": 0, "passes": 0, "draw_one": h.draw_one, "reshuffles": 0, "result": {}, "number": h.hand_no,
		"actions": h.actions, "dir": 1, "draw_any": h.draw_any}
	h.undo_stack.clear()
	h._clear_marks()
	h.note = ""
	h.busy = false


static func mode(h, name: String) -> void:
	h.instant = true
	h.coach_step = h.COACH.size()
	match name:
		"launch":
			h.start_hand(1)
		"mid", "help", "mid3":
			if name == "mid3" and h.opponents != 3:
				h.set_opponents(3)
			reset(h, 7)
			play_moves(h, 2)
			if h.st["phase"] == "play" and h.my_turn():
				h.hint()
			if name == "help":
				h.sheets.open_help()
		"suit":
			reset(h, 5)
			var theirs := ["3H 5D 9S 7C 2D", "AD 4C JD", "6D QD 3C"]
			table(h, "8S 4H 9H KD 2C 6S QC", theirs.slice(0, h.opponents), "5S")
			h.tap_card(codes("8S")[0])
		"saveeight":
			# Only the 8 fits: play it, or draw to keep it.
			if h.opponents != 1:
				h.set_opponents(1)
			reset(h, 5)
			table(h, "8D 4S KC 9C 2S", ["3H 5D 9S 7C"], "6H")
		"menu":
			reset(h, 5)
			h.sheets.open_menu()
		"actions", "actionsmenu":
			if h.opponents != 3:
				h.set_opponents(3)
			h.set_actions(true)
			reset(h, 5)
			table(h, "2H 9H QC 4D KS 6C", ["3H 5D 9S 7C", "AD 4C JD 10S 3S", "6D QD"], "7H")
			h.st["dir"] = -1
			if name == "actions":
				h.hint()
			else:
				h.sheets.open_menu()
		"actionplay":
			# One opponent, so play comes straight back and the effect line stays on screen.
			if h.opponents != 1:
				h.set_opponents(1)
			h.set_actions(true)
			reset(h, 5)
			table(h, "2H 9H QC 4D KS 6C", ["3H 5D 9S 7C AD"], "7H")
			h.tap_card(codes("2H")[0])
		"many":
			reset(h, 5)
			var big := "AS 2S 3S 4S 5S 6S 7S 9S 10S JS QS KS AH 2H 3H 4H 5H 6H 7H 9H AC 2C 3C 4C 5C 6C"
			var rest_codes := ["KH QH JH 10H 9D 8D", "AD 2D 3D 4D", "5D 6D 7D"]
			table(h, big, rest_codes.slice(0, h.opponents), "KD")
		"win":
			if h.opponents != 1:
				h.set_opponents(1)
			h.scores = [10, 80]
			table(h, "7H", ["KS 9C 2D 3D 5C"], "9H")
			h.tap_card(codes("7H")[0])
	h.instant = DisplayServer.get_name() == "headless"
	h.render()
