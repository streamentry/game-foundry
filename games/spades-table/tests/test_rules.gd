extends SceneTree
## Rules of partnership Spades: legal plays, trick winners, scoring, bags, Nil, game end.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func card(text: String) -> int:
	# "AS", "10H", "2C"
	var s: int = R.SUITS.find(text.right(1))
	var r: int = R.RANKS.find(text.left(text.length() - 1))
	return s * 13 + r


func cards(list: Array) -> Array:
	return list.map(func(t: String) -> int: return card(t))


func _initialize() -> void:
	expect(R.deck().size() == 52, "52 cards")
	expect(R.name_card(card("AS")) == "A♠" and R.name_card(card("10H")) == "10♥", "card names")
	expect(R.words(card("QD")) == "queen of diamonds", "card words")
	# Legal leads: spades unbroken.
	var hand := cards(["AS", "2S", "KH", "3C"])
	expect(R.legal(hand, [], false) == cards(["KH", "3C"]), "cannot lead spades before broken")
	expect(R.legal(hand, [], true).size() == 4, "any lead once broken")
	expect(R.legal(cards(["AS", "2S"]), [], false).size() == 2, "all-spade hand may lead spades")
	expect(R.illegal_reason(hand, [], false, card("AS")).contains("Spades"), "reason for an early spade lead")
	# Following.
	expect(R.legal(hand, cards(["5H"]), false) == cards(["KH"]), "must follow suit")
	expect(R.legal(hand, cards(["5D"]), false).size() == 4, "void may play anything")
	expect(R.illegal_reason(hand, cards(["5H"]), false, card("3C")).contains("hearts"), "reason to follow")
	# Trick winners.
	expect(R.winning_index(cards(["5H", "KH", "AD", "2H"])) == 1, "highest of led suit wins")
	expect(R.winning_index(cards(["5H", "KH", "2S", "AH"])) == 2, "a spade beats the led suit")
	expect(R.winning_index(cards(["5S", "3S", "AS", "KS"])) == 2, "highest spade")
	expect(R.seat_of(3, 2) == 1, "seat order wraps")
	# Scoring: made, set, bags, Nil.
	var s: Dictionary = R.score_hand([4, 3, 2, 4], [5, 2, 1, 5], [0, 0])
	expect(s["delta"] == [60, 70], "both teams make exactly: %s" % [s["delta"]])
	s = R.score_hand([3, 3, 3, 4], [4, 1, 3, 5], [0, 0])
	expect(s["delta"][0] == 61 and s["bags"][0] == 1, "made 6 with 7 tricks: 60 + 1 bag")
	expect(s["delta"][1] == -70 and not s["made"][1], "Them bid 7, took 6: set for -70")
	s = R.score_hand([0, 4, 5, 4], [0, 4, 5, 4], [0, 0])
	expect(s["delta"][0] == 150, "Nil made plus partner's 5: 150 (%d)" % s["delta"][0])
	s = R.score_hand([0, 4, 5, 4], [1, 4, 4, 4], [0, 0])
	expect(s["delta"][0] == -100 - 50 + 1, "broken Nil and set partner: -149 (%d)" % s["delta"][0])
	s = R.score_hand([5, 3, 4, 3], [6, 2, 4, 1], [8, 0])
	expect(s["delta"][0] == 90 + 1 and s["bags"][0] == 9, "bag count rises to 9")
	s = R.score_hand([5, 3, 4, 3], [7, 1, 4, 1], [8, 0])
	expect(s["delta"][0] == 90 + 2 - 100 and s["bags"][0] == 0, "tenth bag costs 100 (%d)" % s["delta"][0])
	# Every hand's tricks add up to 13 in the tests above except where noted; contract helpers.
	expect(R.contract([0, 2, 5, 3], 0) == 5 and R.counted_tricks([0, 2, 5, 3], [1, 2, 5, 5], 0) == 5, "Nil tricks don't count")
	# Game end.
	expect(R.winner([500, 300], 500) == 0, "first to 500")
	expect(R.winner([510, 520], 500) == 1, "higher score wins when both pass")
	expect(R.winner([500, 500], 500) == -1, "a tie plays on")
	expect(R.winner([490, 120], 500) == -1, "not yet")
	# Display order alternates colours.
	var sorted := R.sorted_hand(cards(["2C", "AS", "KH", "3D", "4S"]))
	expect(sorted == cards(["AS", "4S", "KH", "2C", "3D"]), "sorted hand %s" % [sorted])
	print("rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
