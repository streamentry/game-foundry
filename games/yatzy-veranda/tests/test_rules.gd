extends SceneTree
## Rules checks (DESIGN.md §Rules) with hand-checked scores, plus a simulation:
## 300 seeded full games per style, Maren playing alone. Every game must fill each
## box exactly once and end with total == sum of boxes + bonuses.
const R = preload("res://scripts/rules.gd")
const Ai = preload("res://scripts/ai.gd")
const GAMES := 300

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_box_lists()
	_check_classic_scores()
	_check_nordic_scores()
	_check_bonus()
	_check_extra_yatzy()
	_check_commit_and_validity()
	_check_describe()
	var avg_classic := _simulate(R.CLASSIC, 20261203)
	var avg_nordic := _simulate(R.NORDIC, 20261204)
	print("maren_average classic=%.1f nordic=%.1f games=%d" % [avg_classic, avg_nordic, GAMES])
	print("rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_box_lists() -> void:
	expect(R.boxes(R.CLASSIC).size() == 13, "classic has 13 boxes")
	expect(R.boxes(R.NORDIC).size() == 15, "nordic has 15 boxes")
	expect(R.boxes(R.NORDIC).has("two_pairs") and not R.boxes(R.CLASSIC).has("two_pairs"), "pairs are Nordic only")
	expect(R.boxes(R.NORDIC).has("full_house"), "Nordic keeps full house")


func _s(style: int, box: String, dice: Array, card: Dictionary = {}) -> int:
	return R.score(style, box, dice, card)


func _check_classic_scores() -> void:
	var c := R.CLASSIC
	expect(_s(c, "ones", [1, 1, 2, 3, 4]) == 2, "classic ones 2")
	expect(_s(c, "twos", [2, 2, 2, 5, 6]) == 6, "classic twos 6")
	expect(_s(c, "sixes", [6, 6, 1, 1, 2]) == 12, "classic sixes 12")
	expect(_s(c, "three_kind", [4, 4, 4, 2, 6]) == 20, "classic three of a kind sums all dice")
	expect(_s(c, "three_kind", [4, 4, 4, 4, 6]) == 22, "classic three of a kind with four alike")
	expect(_s(c, "three_kind", [4, 4, 2, 2, 6]) == 0, "classic no triple is 0")
	expect(_s(c, "four_kind", [3, 3, 3, 3, 6]) == 18, "classic four of a kind 18")
	expect(_s(c, "four_kind", [3, 3, 3, 2, 6]) == 0, "classic three is not four")
	expect(_s(c, "four_kind", [3, 3, 3, 3, 3]) == 15, "classic five alike counts as four")
	expect(_s(c, "full_house", [2, 2, 3, 3, 3]) == 25, "classic full house 25")
	expect(_s(c, "full_house", [5, 5, 5, 5, 5]) == 25, "classic five alike is a full house")
	expect(_s(c, "full_house", [2, 2, 3, 3, 4]) == 0, "classic two pairs is not full house")
	expect(_s(c, "full_house", [1, 1, 1, 1, 2]) == 0, "classic four and one is not full house")
	expect(_s(c, "small_straight", [1, 2, 3, 4, 6]) == 30, "classic small straight 1-4")
	expect(_s(c, "small_straight", [2, 2, 3, 4, 5]) == 30, "classic small straight with a duplicate die")
	expect(_s(c, "small_straight", [3, 4, 5, 6, 6]) == 30, "classic small straight 3-6")
	expect(_s(c, "small_straight", [1, 2, 3, 5, 6]) == 0, "classic gap is not a small straight")
	expect(_s(c, "large_straight", [1, 2, 3, 4, 5]) == 40, "classic large straight 1-5")
	expect(_s(c, "large_straight", [2, 3, 4, 5, 6]) == 40, "classic large straight 2-6")
	expect(_s(c, "large_straight", [1, 2, 3, 4, 4]) == 0, "classic duplicate is not a large straight")
	expect(_s(c, "yatzy", [6, 6, 6, 6, 6]) == 50, "classic yatzy 50")
	expect(_s(c, "yatzy", [6, 6, 6, 6, 5]) == 0, "classic four is not yatzy")
	expect(_s(c, "chance", [1, 2, 3, 4, 6]) == 16, "classic chance sums")


func _check_nordic_scores() -> void:
	var n := R.NORDIC
	expect(_s(n, "one_pair", [3, 3, 6, 6, 1]) == 12, "nordic one pair takes the highest pair")
	expect(_s(n, "one_pair", [2, 2, 2, 5, 6]) == 4, "nordic one pair from a triple")
	expect(_s(n, "one_pair", [1, 2, 3, 4, 5]) == 0, "nordic no pair is 0")
	expect(_s(n, "two_pairs", [3, 3, 5, 5, 1]) == 16, "nordic two pairs 3s and 5s")
	expect(_s(n, "two_pairs", [2, 2, 4, 4, 4]) == 12, "nordic two pairs from a full house")
	expect(_s(n, "two_pairs", [4, 4, 4, 4, 2]) == 0, "nordic four and one has one pair face")
	expect(_s(n, "two_pairs", [6, 6, 6, 6, 6]) == 0, "nordic five alike is not two different pairs")
	expect(_s(n, "two_pairs", [1, 1, 2, 2, 6]) == 6, "nordic low pairs 1s and 2s")
	expect(_s(n, "three_kind", [4, 4, 4, 2, 6]) == 12, "nordic three of a kind is the three")
	expect(_s(n, "three_kind", [6, 6, 6, 6, 1]) == 18, "nordic three of a kind ignores the fourth")
	expect(_s(n, "three_kind", [5, 5, 1, 2, 3]) == 0, "nordic no triple is 0")
	expect(_s(n, "four_kind", [3, 3, 3, 3, 6]) == 12, "nordic four of a kind is the four")
	expect(_s(n, "four_kind", [6, 6, 6, 6, 6]) == 24, "nordic five alike contains four")
	expect(_s(n, "small_straight", [1, 2, 3, 4, 5]) == 15, "nordic small straight 15")
	expect(_s(n, "small_straight", [2, 3, 4, 5, 6]) == 0, "nordic small straight is exactly 1-5")
	expect(_s(n, "small_straight", [1, 2, 3, 4, 4]) == 0, "nordic duplicate breaks the small straight")
	expect(_s(n, "large_straight", [2, 3, 4, 5, 6]) == 20, "nordic large straight 20")
	expect(_s(n, "large_straight", [1, 2, 3, 4, 5]) == 0, "nordic large straight is exactly 2-6")
	expect(_s(n, "full_house", [2, 2, 3, 3, 3]) == 13, "nordic full house sums all five")
	expect(_s(n, "full_house", [5, 5, 5, 5, 5]) == 0, "nordic five alike is not a full house")
	expect(_s(n, "full_house", [4, 4, 4, 6, 6]) == 24, "nordic full house 4s and 6s")
	expect(_s(n, "chance", [1, 2, 3, 4, 6]) == 16, "nordic chance sums")
	expect(_s(n, "yatzy", [2, 2, 2, 2, 2]) == 50, "nordic yatzy 50")
	expect(_s(n, "yatzy", [2, 2, 2, 2, 3]) == 0, "nordic yatzy needs five")
	expect(_s(n, "fours", [4, 4, 4, 1, 2]) == 12 and _s(n, "ones", [1, 1, 2, 3, 4]) == 2, "upper faces count their own dice")


func _check_bonus() -> void:
	var sixty_two := {"ones": 3, "twos": 6, "threes": 9, "fours": 12, "fives": 14, "sixes": 18}
	var sixty_three := {"ones": 3, "twos": 6, "threes": 9, "fours": 12, "fives": 15, "sixes": 18}
	expect(R.upper_bonus(R.CLASSIC, sixty_two) == 0, "62 earns no classic bonus")
	expect(R.upper_bonus(R.CLASSIC, sixty_three) == 35, "63 earns the classic 35 bonus")
	expect(R.upper_bonus(R.NORDIC, sixty_two) == 0, "62 earns no nordic bonus")
	expect(R.upper_bonus(R.NORDIC, sixty_three) == 50, "63 earns the nordic 50 bonus")
	expect(R.total(R.CLASSIC, sixty_three) == 63 + 35, "total adds the upper bonus")
	expect(R.total(R.CLASSIC, sixty_two) == 62, "total without bonus")


func _check_extra_yatzy() -> void:
	var c := R.CLASSIC
	var sixes5 := [6, 6, 6, 6, 6]
	var yatzy_card := {"yatzy": 50}
	expect(R.extra_yatzy(c, sixes5, yatzy_card), "five alike with yatzy 50 is an extra yatzy")
	expect(not R.extra_yatzy(c, sixes5, {"yatzy": 0}), "a zero Yatzy box gives no extra yatzy")
	expect(not R.extra_yatzy(c, sixes5, {}), "empty Yatzy box gives no extra yatzy")
	expect(not R.extra_yatzy(R.NORDIC, sixes5, {"yatzy": 50}), "nordic has no extra yatzy bonus")
	expect(R.legal_boxes(c, sixes5, yatzy_card) == ["sixes"], "extra yatzy must go in the matching empty upper box")
	expect(R.gain(c, "sixes", sixes5, yatzy_card) == 130, "extra yatzy in sixes gains 30 plus 100")
	var sixes_done := {"yatzy": 50, "sixes": 18}
	expect(not R.legal(c, "ones", sixes5, sixes_done), "upper boxes are closed once the matching box is filled")
	expect(R.legal(c, "small_straight", sixes5, sixes_done), "joker: small straight is open")
	expect(R.score(c, "small_straight", sixes5, sixes_done) == 30, "joker small straight is full 30")
	expect(R.score(c, "large_straight", sixes5, sixes_done) == 40, "joker large straight is full 40")
	expect(R.score(c, "full_house", sixes5, sixes_done) == 25, "joker full house 25")
	expect(R.score(c, "chance", sixes5, sixes_done) == 30, "joker chance sums")
	expect(R.gain(c, "full_house", sixes5, sixes_done) == 125, "joker full house gains 100 extra")
	expect(not R.legal(c, "sixes", sixes5, sixes_done), "a filled box cannot be chosen again")
	var open_lower := {"yatzy": 50, "sixes": 18, "three_kind": 1, "four_kind": 1, "full_house": 25, "large_straight": 0, "chance": 2}
	expect(not R.legal(c, "ones", sixes5, open_lower), "upper box closed while a lower box is open")
	var last := open_lower.duplicate()
	last["small_straight"] = 30
	expect(R.legal(c, "ones", sixes5, last), "with no lower box left, any empty upper box is legal")
	expect(R.legal_boxes(c, sixes5, last) == ["ones", "twos", "threes", "fours", "fives"], "last-resort boxes are the empty upper boxes")
	var c2 := R.commit(c, "small_straight", sixes5, sixes_done)
	expect(c2.get("extra_yatzy", 0) == 1 and c2["small_straight"] == 30, "commit records one extra yatzy and the joker score")
	expect(R.total(c, c2) == 50 + 18 + 30 + 100, "total counts the extra yatzy bonus")
	expect(not sixes_done.has("extra_yatzy"), "commit does not mutate the old card")


func _check_commit_and_validity() -> void:
	var card := R.commit(R.CLASSIC, "yatzy", [6, 6, 6, 6, 6], {})
	expect(card["yatzy"] == 50, "yatzy commit stores 50")
	expect(not card.has("extra_yatzy"), "first yatzy is not an extra")
	var zero := R.commit(R.NORDIC, "ones", [2, 3, 4, 5, 6], {})
	expect(zero["ones"] == 0, "a zero is a legal score")
	expect(R.valid_card(R.CLASSIC, card) and R.valid_card(R.CLASSIC, {"extra_yatzy": 2}), "valid cards pass")
	expect(not R.valid_card(R.CLASSIC, {"two_pairs": 4}), "nordic-only box is invalid for classic")
	expect(not R.valid_card(R.NORDIC, {"ones": 99}), "out-of-range value is invalid")
	expect(R.valid_dice([1, 2, 3, 4, 5]) and R.valid_dice([]), "valid dice pass")
	expect(not R.valid_dice([1, 2, 3, 4, 7]) and not R.valid_dice([1, 2]), "bad dice rejected")
	expect(R.game_over(R.NORDIC, _full_card(R.NORDIC)), "full nordic card is over")
	expect(not R.game_over(R.CLASSIC, {}), "empty card is not over")


func _full_card(style: int) -> Dictionary:
	var card := {}
	for b in R.boxes(style):
		card[b] = 0
	return card


func _check_describe() -> void:
	expect(R.describe_kept([5, 5, 6, 3, 4], 3) == "two fives", "describe a pair")
	expect(R.describe_kept([5, 5, 6, 3, 4], 7) == "two fives and a six", "describe pair and single")
	expect(R.describe_kept([1, 2, 3, 4, 5], 0) == "nothing", "describe nothing")


func _simulate(style: int, seed_value: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var total_sum := 0
	var boxes: Array = R.boxes(style)
	for g in range(GAMES):
		var card := {}
		var turns := 0
		while not R.game_over(style, card) and turns < 40:
			var r: Dictionary = Ai.simulate_turn(style, card, rng, seed_value + g * 97 + turns * 13)
			card = r["card"]
			turns += 1
		var ok_all := true
		for b in boxes:
			ok_all = ok_all and card.has(b)
		expect(ok_all and turns == boxes.size(), "game %d fills every box once in %d turns" % [g, boxes.size()])
		var sum := 0
		for b in boxes:
			sum += int(card[b])
		var bonus := R.upper_bonus(style, card) + R.EXTRA_BONUS * int(card.get(R.EXTRA, 0))
		var total := R.total(style, card)
		expect(total == sum + bonus, "game %d total equals boxes plus bonuses" % g)
		total_sum += total
	return float(total_sum) / GAMES
