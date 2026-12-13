extends SceneTree
## Hearts rules: legal plays (two of clubs lead, no points on the first trick,
## hearts broken), trick winners without trumps, passing targets, scoring with
## shooting the moon, and the lowest-score winner.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func c(rank: String, s: String) -> int:
	return R.SUITS.find(s) * 13 + R.RANKS.find(rank)


func _initialize() -> void:
	expect(c("2", "C") == R.TWO_CLUBS and c("Q", "S") == R.QUEEN_SPADES, "card ids")
	expect(R.points_of(c("Q", "S")) == 13 and R.points_of(c("2", "H")) == 1 and R.points_of(c("A", "S")) == 0, "points")
	var hand := [c("2", "C"), c("9", "C"), c("A", "H"), c("Q", "S"), c("4", "D")]
	expect(R.legal(hand, [], false, true) == [R.TWO_CLUBS], "the two of clubs must lead the first trick")
	# First trick, void in clubs: no points allowed unless nothing else.
	var void_hand := [c("A", "H"), c("Q", "S"), c("4", "D")]
	expect(R.legal(void_hand, [c("2", "C")], false, true) == [c("4", "D")], "no points on the first trick")
	expect(R.legal([c("A", "H"), c("Q", "S")], [c("2", "C")], false, true).size() == 2, "points allowed when nothing else")
	expect(R.illegal_reason(void_hand, [c("2", "C")], false, true, c("A", "H")) == "No points on the first trick.", "first-trick reason")
	# Hearts can't lead until broken.
	var lead := [c("A", "H"), c("3", "D")]
	expect(R.legal(lead, [], false, false) == [c("3", "D")], "hearts not led before broken")
	expect(R.legal(lead, [], true, false).size() == 2, "hearts led once broken")
	expect(R.legal([c("A", "H"), c("2", "H")], [], false, false).size() == 2, "only hearts may lead hearts")
	expect(R.illegal_reason(lead, [], false, false, c("A", "H")).contains("Hearts"), "hearts reason")
	# Follow suit.
	expect(R.legal([c("K", "D"), c("2", "S")], [c("5", "D")], false, false) == [c("K", "D")], "must follow")
	expect(R.illegal_reason([c("K", "D"), c("2", "S")], [c("5", "D")], false, false, c("2", "S")).contains("diamonds"), "follow reason")
	# No trumps: an off-suit card never wins.
	var trick := [c("5", "D"), c("A", "S"), c("9", "D"), c("2", "D")]
	expect(R.winning_index(trick) == 2, "highest of the led suit wins")
	expect(R.seat_of(3, 2) == 1, "seat order wraps")
	# Passing.
	expect(R.pass_target(0, R.LEFT) == 1 and R.pass_target(0, R.RIGHT) == 3 and R.pass_target(0, R.ACROSS) == 2, "pass targets")
	expect(R.pass_dir(0) == R.LEFT and R.pass_dir(3) == R.HOLD and R.pass_dir(5) == R.RIGHT, "pass rotation")
	expect(R.first_leader([[5], [R.TWO_CLUBS], [7], [8]]) == 1, "two of clubs holder leads")
	# Scoring.
	var s := R.score_hand([4, 13, 9, 0])
	expect(s["delta"] == [4, 13, 9, 0] and s["moon"] == -1, "points as taken")
	var m := R.score_hand([0, 26, 0, 0])
	expect(m["delta"] == [26, 0, 26, 26] and m["moon"] == 1, "shooting the moon gives everyone else 26")
	expect(str(m["lines"][0][0]["text"]).contains("West shot the moon"), "moon line names the shooter")
	expect(R.trick_points([c("Q", "S"), c("2", "H"), c("3", "H"), c("4", "C")]) == 15, "trick points")
	# Winner: lowest once someone reaches the target; ties play on.
	expect(R.winner([40, 101, 60, 70], 100) == 0, "lowest wins at the target")
	expect(R.winner([40, 99, 60, 70], 100) == -1, "no winner below the target")
	expect(R.winner([40, 101, 40, 70], 100) == -1, "a tie for lowest plays on")
	expect(R.places([40, 101, 40, 70]) == [1, 4, 1, 3], "places share ties")
	# Display order alternates colours.
	expect(R.sorted_hand([c("2", "C"), c("A", "S"), c("3", "H"), c("K", "D")]) == [c("A", "S"), c("3", "H"), c("2", "C"), c("K", "D")], "display order")
	print("rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
