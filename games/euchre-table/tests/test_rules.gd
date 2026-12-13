extends SceneTree
## Rules of partnership Euchre: bowers, following suit, trick winners, going alone, scoring.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func card(text: String) -> int:
	# "AS", "10H", "9C", "JD"
	var s: int = R.SUITS.find(text.right(1))
	var r: int = R.RANKS.find(text.left(text.length() - 1))
	return R.card(s, r)


func cards(list: Array) -> Array:
	return list.map(func(t: String) -> int: return card(t))


func _initialize() -> void:
	const C := 0
	const D := 1
	const H := 2
	const S := 3
	expect(R.deck().size() == 24, "24 cards")
	expect(R.name_card(card("AS")) == "A♠" and R.name_card(card("10H")) == "10♥", "card names")
	expect(R.words(card("QD")) == "queen of diamonds", "card words")
	expect(R.same_colour(C) == S and R.same_colour(H) == D, "same-colour suits")
	# Bowers: hearts trump, jack of diamonds is the left bower.
	expect(R.is_right(card("JH"), H) and R.is_left(card("JD"), H), "bowers for hearts")
	expect(R.eff_suit(card("JD"), H) == H and R.eff_suit(card("JD"), C) == D, "left bower follows trump only")
	expect(R.power(card("JH"), H) > R.power(card("JD"), H) and R.power(card("JD"), H) > R.power(card("AH"), H), "right > left > ace")
	expect(R.call_name(card("JD"), H).contains("left bower"), "left bower is named")
	# Following suit: the left bower is trump, not its printed suit.
	var hand := cards(["JD", "9D", "AH", "KC", "10S"])
	expect(R.legal(hand, cards(["QD"]), H) == cards(["9D"]), "left bower does not follow diamonds")
	expect(R.legal(hand, cards(["9H"]), H) == cards(["JD", "AH"]), "left bower must follow trump")
	expect(R.legal(hand, cards(["9H"]), C).size() == 1, "jack of diamonds is plain when clubs are trump")
	expect(R.illegal_reason(hand, cards(["QD"]), H, card("JD")).contains("trump"), "reason names the left bower")
	expect(R.illegal_reason(hand, cards(["9H"]), H, card("KC")).contains("trump"), "reason to follow trump")
	expect(R.legal(cards(["9S", "QS"]), cards(["KC"]), H).size() == 2, "void may play anything")
	# Trick winners.
	expect(R.winning_index(cards(["KC", "AC", "9C", "10C"]), H) == 1, "highest of led suit")
	expect(R.winning_index(cards(["KC", "AC", "9H", "10C"]), H) == 2, "low trump beats the led suit")
	expect(R.winning_index(cards(["AH", "JD", "KH", "JH"]), H) == 3, "right bower beats all")
	expect(R.winning_index(cards(["AH", "JD", "KH"]), H) == 1, "left bower beats the ace")
	expect(R.winning_index(cards(["AS", "JS", "QD"]), H) == 0, "off-suit jack is plain")
	# Going alone: partner sits out.
	expect(not R.active(2, 0) and R.active(1, 0) and R.active(0, 0), "partner of a lone caller sits out")
	expect(R.next_active(1, 0) == 3 and R.next_active(3, 0) == 0, "turns skip the sitting-out partner")
	expect(R.players_in(1) == 3 and R.players_in(-1) == 4, "three play when one goes alone")
	expect(R.first_leader(3, 2) == 1 and R.first_leader(3, -1) == 0, "first lead skips a sitting-out seat")
	# Scoring.
	var s: Dictionary = R.score_hand([2, 1, 1, 1], 0, false)
	expect(s["delta"] == [1, 0] and not s["euchred"], "makers take 3: one point (%s)" % [s["delta"]])
	s = R.score_hand([3, 0, 2, 0], 2, false)
	expect(s["delta"] == [2, 0] and s["march"], "march: two points")
	s = R.score_hand([5, 0, 0, 0], 0, true)
	expect(s["delta"] == [4, 0], "march alone: four points")
	s = R.score_hand([4, 1, 0, 0], 0, true)
	expect(s["delta"] == [1, 0], "alone with 4 tricks: one point")
	s = R.score_hand([1, 2, 1, 1], 0, false)
	expect(s["delta"] == [0, 2] and s["euchred"], "makers take 2: euchred, defenders score 2")
	s = R.score_hand([1, 3, 0, 1], 3, false)
	expect(s["delta"] == [0, 1], "them as makers with 4 tricks")
	# Game end.
	expect(R.winner([10, 6], 10) == 0, "first to 10")
	expect(R.winner([8, 11], 10) == 1, "them to 11")
	expect(R.winner([9, 9], 10) == -1, "not yet")
	# Display order: trump first, bowers on top.
	var sorted := R.sorted_hand(cards(["9C", "AH", "JD", "KS", "JH"]), H)
	expect(sorted == cards(["JH", "JD", "AH", "KS", "9C"]), "sorted with trump %s" % [sorted])
	expect(R.sorted_hand(cards(["9C", "AS", "KH", "10D"])) == cards(["AS", "KH", "9C", "10D"]), "sorted before trump")
	print("rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
