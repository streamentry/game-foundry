extends SceneTree
## Pure checks for rules.gd at_risk(): which of a side's pieces the other side could jump.
## Prints checks=N failures=M and quits 1 on any failure.
const R = preload("res://scripts/rules.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


## An empty board with the given {index: value} pieces.
func _board(pieces: Dictionary) -> Array:
	var b: Array = []
	b.resize(32)
	b.fill(0)
	for k in pieces:
		b[k] = pieces[k]
	return b


func _run() -> void:
	# The opening position has no contact, so nothing is at risk.
	expect(R.at_risk(R.start(), R.DARK) == [], "no dark piece is at risk at the start")
	expect(R.at_risk(R.start(), R.LIGHT) == [], "no light piece is at risk at the start")

	# A light man on 17 jumps the dark man on 21 and lands on 24.
	var one := _board({17: -1, 21: 1})
	expect(R.at_risk(one, R.DARK) == [21], "a dark man a light man can jump is at risk")
	# Men capture both ways in contact: the dark man on 21 can also jump up over 17 onto 14.
	expect(R.at_risk(one, R.LIGHT) == [17], "the light man is threatened too when the dark man can jump it")

	# A double jump: light 9 takes 13 (landing 16), then 21 (landing 25). Both are at risk.
	var double := _board({9: -1, 13: 1, 21: 1})
	expect(R.at_risk(double, R.DARK) == [13, 21], "both pieces of a double-jump threat are at risk, sorted")

	# A dark king on 13 is threatened by a light king on 17 from behind (kings capture in all directions).
	var king_behind := _board({13: 2, 17: -2})
	expect(R.at_risk(king_behind, R.DARK) == [13], "a light king can jump a dark king from behind")

	# A light man on 17 is behind the dark king on 13 and cannot capture backward.
	var man_behind := _board({13: 2, 17: -1})
	expect(R.at_risk(man_behind, R.DARK) == [], "a light man cannot capture backward, so the king is safe")

	# at_risk never mutates the board it is given.
	var snapshot := double.duplicate()
	R.at_risk(double, R.DARK)
	expect(double == snapshot, "at_risk never mutates the board")

	print("at_risk checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
