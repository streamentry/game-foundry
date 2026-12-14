extends SceneTree
## Whole-hand simulation: computer-vs-computer hands for 2, 3 and 4 players, driven the
## way scripts/main.gd _ai_play drives them. Checks that every step keeps the 52 cards
## intact, the starter is never an 8, every hand ends within 400 turns, the scoring adds
## up, and no seat wins more than 70% of hands (starter fairness).
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const HANDS := 300
const MAX_TURNS := 400
const MAX_SHARE := 0.70

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	for n in [2, 3, 4]:
		_simulate(n)
	print("test_hand_sim: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## True when every card id 0..51 appears exactly once across hands, stock and pile.
func _cards_ok(st: Dictionary) -> bool:
	var seen := {}
	var total := 0
	var groups: Array = []
	for h in st["hands"]:
		groups.append(h)
	groups.append(st["stock"])
	groups.append(st["discard"])
	for g in groups:
		for c in g:
			var ci := int(c)
			if ci < 0 or ci > 51 or seen.has(ci):
				return false
			seen[ci] = true
			total += 1
	return total == 52 and seen.size() == 52


func _simulate(n: int) -> void:
	var wins: Array = []
	for p in n:
		wins.append(0)
	var turns: Array = []
	var outs := 0
	var blocked := 0
	var finished := 0
	for number in range(1, HANDS + 1):
		var r := _play_hand(number, n)
		var st: Dictionary = r["state"]
		if st["phase"] != "over":
			expect(false, "%d players, hand %d did not finish within %d turns" % [n, number, MAX_TURNS])
			continue
		finished += 1
		turns.append(int(r["turns"]))
		var res: Dictionary = st["result"]
		var winner := int(res["winner"])
		wins[winner] = int(wins[winner]) + 1
		if res["kind"] == "out":
			outs += 1
		else:
			blocked += 1
		_check_scoring(st, res, n, number)
	var shares: Array = []
	var worst := 0.0
	for p in n:
		var share := float(wins[p]) / float(HANDS)
		worst = maxf(worst, share)
		shares.append("%d:%.1f%%" % [p, share * 100.0])
	expect(worst <= MAX_SHARE, "%d players: a seat won %.1f%% of hands (limit %.0f%%)" % [n, worst * 100.0, MAX_SHARE * 100.0])
	turns.sort()
	print("players=%d hands=%d finished=%d unfinished=%d out=%d blocked=%d" % [n, HANDS, finished, HANDS - finished, outs, blocked])
	print("  win shares: %s" % ", ".join(shares))
	if turns.is_empty():
		print("  turns per hand (finished hands): none finished")
		return
	var mid := turns.size() / 2
	var median := float(turns[mid]) if turns.size() % 2 == 1 else (float(turns[mid - 1]) + float(turns[mid])) / 2.0
	print("  turns per hand (finished hands): median %.1f, max %d" % [median, int(turns.back())])


## One computer-vs-computer hand, following scripts/main.gd _ai_play: draw while you must,
## play the AI's card (naming a suit after an 8), or pass. Returns the final state and the
## number of turns taken.
func _play_hand(number: int, n: int) -> Dictionary:
	var st: Dictionary = R.deal(number, n)
	expect(not R.is_eight(R.top(st)), "%d players, hand %d: the starter is not an 8" % [n, number])
	expect(_cards_ok(st) and R.valid(st), "%d players, hand %d: the deal is a valid 52-card table" % [n, number])
	var cards_ok := true
	var valid_ok := true
	var turns := 0
	while st["phase"] != "over" and turns < MAX_TURNS:
		turns += 1
		var who: int = st["turn"]
		while R.can_draw(st, who):
			st = R.draw(st, who)
		var card: int = AI.choose_play(st, who)
		if card >= 0:
			st = R.play(st, who, card)
			if st["phase"] == "suit":
				st = R.choose_suit(st, who, AI.choose_suit(st, who))
		else:
			st = R.pass_turn(st, who)
		cards_ok = cards_ok and _cards_ok(st)
		valid_ok = valid_ok and R.valid(st)
	expect(cards_ok, "%d players, hand %d: 52 unique cards after every step" % [n, number])
	expect(valid_ok, "%d players, hand %d: the table stays valid after every step" % [n, number])
	return {"state": st, "turns": turns}


## The points for each loser equal their leftover hand; the winner adds nothing; the
## match-level add_score agrees with the hand's own `added` list.
func _check_scoring(st: Dictionary, res: Dictionary, n: int, number: int) -> void:
	var winner := int(res["winner"])
	var pts: Array = res["points"]
	var added: Array = res["added"]
	var zeros: Array = []
	for p in n:
		zeros.append(0)
	var summed: Array = R.add_score(zeros, res)
	var points_ok := pts.size() == n and added.size() == n
	var added_ok := true
	for p in n:
		var leftover: int = R.hand_points(st["hands"][p])
		points_ok = points_ok and int(pts[p]) == leftover
		if p == winner:
			added_ok = added_ok and int(added[p]) == 0
		else:
			added_ok = added_ok and int(added[p]) == leftover
		added_ok = added_ok and int(summed[p]) == int(added[p])
	expect(points_ok, "%d players, hand %d: each player's points equal their leftover hand" % [n, number])
	expect(added_ok, "%d players, hand %d: losers add their hand, the winner adds 0, add_score agrees" % [n, number])
	if res["kind"] == "out":
		expect((st["hands"][winner] as Array).is_empty(), "%d players, hand %d: the winner went out with an empty hand" % [n, number])
