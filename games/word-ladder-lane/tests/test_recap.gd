extends SceneTree
const Recap = preload("res://scripts/recap.gd")
var failures := 0


func expect(got: String, want: String) -> void:
	if got != want:
		failures += 1
		push_error("FAIL: got \"%s\", want \"%s\"" % [got, want])


func _initialize() -> void:
	var level := {"start": "COLD", "goal": "WARM", "par": 4, "limit": 6}
	var best := ["CORD", "WORD", "WARD", "WARM"]
	expect(Recap.route_text(level, best), "COLD → CORD → WORD → WARD → WARM")
	expect(Recap.climb_text(level, best), "4 steps. No climb is shorter.")
	expect(Recap.climb_text(level, ["CORD", "LORD", "WORD", "WARD", "WARM"]), "5 steps. It can be done in 4.")
	expect(Recap.climb_text(level, ["CORD", "LORD"]), "")
	expect(Recap.route_text(level, []), "COLD")
	print("recap failures=%d" % failures)
	quit(1 if failures else 0)
