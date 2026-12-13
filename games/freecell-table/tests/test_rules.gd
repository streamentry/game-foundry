extends SceneTree
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var st := R.deal(1)
	var total := 0
	for col in st["cols"]:
		total += col.size()
	expect(total == 52, "a deal has 52 cards")
	expect(st["cols"][0].size() == 7 and st["cols"][4].size() == 6, "columns hold 7,7,7,7,6,6,6,6")
	var seen := {}
	for col in st["cols"]:
		for c in col:
			seen[c] = true
	expect(seen.size() == 52, "every card appears once")
	expect(R.deal(5)["cols"] == R.deal(5)["cols"], "a deal number is repeatable")
	expect(R.deal(5)["cols"] != R.deal(6)["cols"], "different numbers differ")
	# Stacking: 5 of hearts (rank 4, suit 2) on 6 of spades (rank 5, suit 3).
	expect(R.can_stack(2 * 13 + 4, 3 * 13 + 5), "red 5 on black 6")
	expect(not R.can_stack(2 * 13 + 4, 1 * 13 + 5), "red 5 not on red 6")
	expect(not R.can_stack(3 * 13 + 4, 3 * 13 + 6), "5 not on 7")
	# Move limits: 4 free cells, 0 empty columns -> 5; with 1 empty col to a non-empty -> 10.
	var s := R.deal(1)
	for k in 4:
		s["cells"][k] = -1
	for i in 8:
		if s["cols"][i].is_empty():
			s["cols"][i] = [13 * 3]
	expect(R.max_run(s, false) == 5, "five cards with four free cells")
	s["cols"][7] = []
	expect(R.max_run(s, false) == 10, "ten with an empty column")
	expect(R.max_run(s, true) == 5, "an empty target does not count itself")
	s["cells"][0] = 1
	expect(R.max_run(s, false) == 8, "three free cells and an empty column")
	# Free cells and foundations.
	var t := {"cols": [[12], [], [], [], [], [], [], []], "cells": [-1, -1, -1, -1], "found": [0, 0, 0, 0]}
	var m := {"from": "col", "i": 0, "to": "cell", "j": 0, "n": 1}
	expect(not R.can_move(t, {"from": "col", "i": 0, "to": "found", "j": 0, "n": 1}), "a king cannot go home first")
	expect(R.can_move(t, m), "a card can go to a free cell")
	t = R.apply(t, m)
	expect(t["cells"][0] == 12 and t["cols"][0].is_empty(), "the move happened")
	expect(not R.can_move(t, {"from": "cell", "i": 0, "to": "cell", "j": 1, "n": 1}), "cell to cell is pointless")
	var a := {"cols": [[0], [], [], [], [], [], [], []], "cells": [-1, -1, -1, -1], "found": [0, 0, 0, 0]}
	expect(R.can_move(a, {"from": "col", "i": 0, "to": "found", "j": 0, "n": 1}), "an ace goes home")
	expect(R.auto_move(a).get("to", "") == "found", "an ace is automatic")
	# Run moves.
	var r := {"cols": [[13 * 3 + 6, 2 * 13 + 5, 13 * 3 + 4], [13 * 2 + 7], [], [], [], [], [], []], "cells": [-1, -1, -1, -1], "found": [0, 0, 0, 0]}
	expect(R.run_len(r["cols"][0]) == 3, "a three-card run")
	expect(R.can_move(r, {"from": "col", "i": 0, "to": "col", "j": 1, "n": 1}) == false, "black 5 on red 8 is not a stack")
	r["cols"][1] = [13 * 2 + 6 + 1]  # 8 of hearts, red: 7 of spades does not fit but 7 black on red 8 does
	r["cols"][0] = [13 * 3 + 6, 13 * 2 + 5, 13 * 3 + 4]  # 7S, 6H, 5S
	expect(R.can_move(r, {"from": "col", "i": 0, "to": "col", "j": 1, "n": 3}), "a run of three moves onto the 8")
	var moved := R.apply(r, {"from": "col", "i": 0, "to": "col", "j": 1, "n": 3})
	expect(moved["cols"][1].size() == 4 and moved["cols"][0].is_empty(), "the whole run moved")
	expect(r["cols"][0].size() == 3, "apply does not change the old state")
	# Legal move list and key.
	expect(R.legal_moves(R.deal(1)).size() > 0, "a deal has moves")
	expect(R.key(R.deal(1)) == R.key(R.deal(1)), "state key is stable")
	# Solver: a handful of deals are solved, and replaying the moves wins.
	var solved := 0
	for number in [1, 2, 3, 4, 5, 6]:
		var st2 := R.deal(number)
		var path := R.solve(st2, 40000)
		if path.is_empty():
			continue
		var cur := st2
		var ok := true
		for mv in path:
			if not R.can_move(cur, mv):
				ok = false
				break
			cur = R.apply(cur, mv)
		expect(ok and R.won(cur), "deal %d: the found line is legal and wins" % number)
		solved += 1
	print("solved ", solved, " of 6")
	expect(solved >= 4, "the solver wins at least 4 of 6 sample deals")
	print("test_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
