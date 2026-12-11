extends SceneTree
const P = preload("res://progress.gd")

var failures := 0

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", reason)

func _initialize() -> void:
	var completed := {
		"p:1:0": true,
		"p:1:1": true,
		"p:2:0": true,
		"p:3:1": true,
		"p:4:0": false,
		"p:5:0": true,
		"p:5:1": false,
		"p:x:0": true,
		"p:3:2": true,
		"p:-:1": true,
		"d:100:3:0": true,
		"d:100:3:1": true,
	}
	check(P.practice_targets(completed) == 5, "practice_targets expected 5, got %d" % P.practice_targets(completed))
	check(P.practice_targets({}) == 0, "practice_targets empty should be 0")
	check(P.complete_hands(completed) == 1, "complete_hands expected 1, got %d" % P.complete_hands(completed))
	check(P.complete_hands({"p:7:0": true}) == 0, "complete_hands half a hand should be 0")
	check(P.complete_hands({"p:7:0": true, "p:7:1": 1}) == 0, "complete_hands non-bool value should not count")

	check(P.milestone_line(0, 1) == "First hand complete. Both answers found.", "milestone 1")
	check(P.milestone_line(5, 6) == "Six hands complete. A quarter of the deck.", "milestone 6")
	check(P.milestone_line(11, 12) == "Twelve hands complete. Halfway round the deck.", "milestone 12")
	check(P.milestone_line(23, 24) == "Every hand complete. The whole deck, both ways.", "milestone 24")
	check(P.milestone_line(1, 1) == "", "milestone (1,1) should be empty")
	check(P.milestone_line(2, 5) == "", "milestone (2,5) should be empty")
	check(P.milestone_line(0, 24) == "Every hand complete. The whole deck, both ways.", "milestone (0,24) should use highest crossed")

	# Live saves store JSON float ids ("p:9.0:0"); they must count. Fractions must not.
	var live := {"p:9.0:0": true, "p:9.0:1": true, "p:2.5:0": true, "p:3.50:1": true}
	check(P.practice_targets(live) == 2, "float-id keys expected 2, got %d" % P.practice_targets(live))
	check(P.complete_hands(live) == 1, "float-id hand expected 1 complete")
	check(P.journey_text(completed, 24) == "5 of 48 targets", "journey_text got '%s'" % P.journey_text(completed, 24))

	print("Twin Target progress failures: ", failures)
	quit(1 if failures else 0)
