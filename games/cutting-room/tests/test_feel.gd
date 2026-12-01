extends SceneTree
## Feel checks for Cutting Room: the pop scale per tier and which tiers get the
## named big-moment sentence. Pure functions only, no scene.
const Feel = preload("res://scripts/feel.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_check_pop_scale()
	_check_big_moment()
	print("Feel: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_pop_scale() -> void:
	var previous: float = 1.0
	for tier in range(1, 6):
		var scale: float = Feel.pop_scale(tier)
		expect(scale > previous, "pop scale rises with tier at tier %d, got %.3f" % [tier, scale])
		expect(scale > 1.0, "pop scale is above one at tier %d" % tier)
		expect(scale <= 1.12, "pop scale is at most 1.12 at tier %d" % tier)
		previous = scale
	expect(is_equal_approx(Feel.pop_scale(1), 1.04), "Montage tier pops to 1.04")
	expect(is_equal_approx(Feel.pop_scale(2), 1.05), "tier 2 pops to 1.05")
	expect(is_equal_approx(Feel.pop_scale(3), 1.07), "tier 3 pops to 1.07")
	expect(is_equal_approx(Feel.pop_scale(4), 1.10), "tier 4 pops to 1.10")
	expect(is_equal_approx(Feel.pop_scale(5), 1.12), "tier 5 pops to 1.12")
	expect(Feel.pop_scale(0) == Feel.pop_scale(1), "tiers below one clamp to tier one")
	expect(Feel.pop_scale(9) == Feel.pop_scale(5), "tiers above five clamp to tier five")


func _check_big_moment() -> void:
	for tier in range(1, 6):
		var expected: bool = tier == 4 or tier == 5
		expect(Feel.big_moment(tier) == expected, "big moment only for tiers 4 and 5, tier %d" % tier)
