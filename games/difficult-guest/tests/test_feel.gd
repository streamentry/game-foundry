extends SceneTree
## Checks for the stall's motion helpers, the pointer glide on the board, and the scene choice per outcome.

const Feel = preload("res://scripts/feel.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	expect(Feel.ease_out(0.0) == 0.0, "ease_out(0) is exactly 0")
	expect(Feel.ease_out(1.0) == 1.0, "ease_out(1) is exactly 1")
	expect(Feel.ease_out(-1.0) == 0.0, "ease_out(-1) clamps to 0")
	expect(Feel.ease_out(2.0) == 1.0, "ease_out(2) clamps to 1")
	expect(Feel.ease_out(NAN) == 1.0, "ease_out(NAN) is 1")
	var prev: float = -1.0
	var monotone: bool = true
	for i in range(101):
		var v: float = Feel.ease_out(float(i) / 100.0)
		if v < prev:
			monotone = false
		prev = v
	expect(monotone, "ease_out is monotone non-decreasing over 101 samples")
	var half: float = Feel.ease_out(0.5)
	expect(half > 0.0 and half < 1.0, "ease_out(0.5) lies strictly between 0 and 1")
	expect(half > 0.5, "ease_out(0.5) > 0.5 (ease-out, not ease-in)")

	expect(Feel.glide(-2.0, 3.0, 1.0) == 3.0, "glide(-2, 3, 1) is exactly 3")
	expect(Feel.glide(-2.0, 3.0, 0.0) == -2.0, "glide(-2, 3, 0) is exactly -2")

	var Board = load("res://scripts/stall_board.gd")
	expect(Board.scene_for("revealed") == "two_cups", "revealed shows two cups")
	expect(Board.scene_for("stormed") == "empty_stool", "stormed shows the empty stool")
	expect(Board.scene_for("left") == "turned_away", "left shows the turned-away guest")
	expect(Board.scene_for("") == "guest", "no outcome shows the guest")
	expect(Board.scene_for("unknown") == "guest", "unknown outcome falls back to the guest")

	var b = Board.new()
	root.add_child(b)
	b.set_motion(true)
	b.set_view({"openness": 0, "threshold": 4, "calm": 0, "over": false, "outcome": ""})
	expect(b.pointer_value() == 0.0, "first view snaps the pointer to openness 0")
	b.set_view({"openness": 2, "threshold": 4, "calm": 0, "over": false, "outcome": ""})
	expect(b.pointer_value() == 0.0, "a change starts a glide from the previous value")
	b.advance(0.1)
	var mid: float = b.pointer_value()
	expect(mid > 0.0 and mid < 2.0, "pointer is strictly between 0 and 2 mid-glide (got %f)" % mid)
	b.advance(1.0)
	expect(b.pointer_value() == 2.0, "glide finishes exactly at openness 2")

	b.set_motion(false)
	b.set_view({"openness": -1, "threshold": 4, "calm": 0, "over": false, "outcome": ""})
	expect(b.pointer_value() == -1.0, "reduce motion snaps the pointer immediately")
	b.set_view({"openness": 99, "threshold": 4, "calm": 0, "over": false, "outcome": ""})
	expect(b.pointer_value() == 6.0, "openness 99 clamps to TRACK_TOP 6")

	b.set_motion(true)
	b.set_view({"openness": 0, "threshold": 4, "calm": 0, "over": false, "outcome": ""})
	var before: float = b.pointer_value()
	b.advance(-5.0)
	expect(b.pointer_value() == before, "negative advance does not move the pointer backwards")

	expect(Board.cup_kind("revealed") == "full", "a revealed visit is a full cup")
	expect(Board.cup_kind("stormed") == "upturned", "a stormed visit is an upturned cup")
	expect(Board.cup_kind("left") == "empty", "a visit that left is an empty outline")
	expect(Board.cup_kind("bogus") == "empty" and Board.cup_kind("") == "empty", "an unknown outcome draws an empty cup")

	b.queue_free()
	print("Difficult Guest feel: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
