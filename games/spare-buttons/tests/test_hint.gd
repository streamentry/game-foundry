extends SceneTree
## The hint (scripts/hint.gd): a legal move, a line when one is there, and a reason that is true.
## Prints checks=N failures=M.

const Tray = preload("res://scripts/tray.gd")
const Hint = preload("res://scripts/hint.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func bare(size: int, kinds: int) -> Dictionary:
	var s := Tray.fresh(size, kinds, 3)
	s["board"].fill(Tray.EMPTY)
	s["next"] = []
	return s


func put(s: Dictionary, kind: int, cells: Array) -> void:
	for c in cells:
		s["board"][c[1] * int(s["size"]) + c[0]] = kind


func _initialize() -> void:
	# A line is there to be had: the hint takes it.
	var s := bare(7, 5)
	put(s, 1, [[0, 0], [1, 0], [2, 0], [3, 0], [4, 3]])
	put(s, 2, [[6, 6], [5, 5]])
	var h := Hint.find(s)
	expect(h.get("from") == 3 * 7 + 4 and h.get("to") == 4, "moves the fifth into the gap: %s" % str(h))
	expect(h.get("reason") == "line" and h.get("count") == 5, "and says it makes a line of five: %s" % str(h))
	expect(Tray.move(s, h["from"], h["to"])["sewn"].size() == 5, "the promise is kept")

	# No line yet: it gathers buttons where there is still room.
	var b := bare(7, 5)
	put(b, 3, [[1, 3], [2, 3], [5, 6]])
	put(b, 0, [[6, 0]])
	var g := Hint.find(b)
	expect(g.get("reason") == "build" and g.get("count") == 3, "three of a kind with room: %s" % str(g))
	var after := b.duplicate(true)
	Tray.move(after, g["from"], g["to"])

	# Nothing alike on the tray: still a legal move.
	var c := bare(7, 5)
	put(c, 0, [[0, 0]])
	put(c, 1, [[3, 3]])
	var i := Hint.find(c)
	expect(i.get("reason") == "space", "says no line is near: %s" % str(i))
	expect(Tray.reachable(c, i["from"]).has(i["to"]), "a legal move")

	# Nothing can move: no hint.
	var full := bare(7, 5)
	for k in full["board"].size():
		full["board"][k] = (k % 7 + 2 * (k / 7)) % 5
	expect(Hint.find(full).is_empty(), "a full tray has no hint")

	# The hint never asks for an illegal move, over many trays, and is the same twice.
	var bad := 0
	var lines := 0
	for n in 6:
		var t := Tray.fresh([7, 8, 9][n % 3], Tray.TRAYS[[7, 8, 9][n % 3]], n + 100)
		for turn in 90:
			if t["over"]:
				break
			var m := Hint.find(t)
			if m.is_empty():
				break
			if turn % 20 == 0 and Hint.find(t) != m:
				bad += 1
			var r := Tray.move(t, m["from"], m["to"])
			if not r["ok"]:
				bad += 1
				break
			if m["reason"] == "line":
				lines += 1
				if r["sewn"].is_empty():
					bad += 1
	expect(bad == 0, "every hint is legal, steady and truthful (%d)" % bad)
	expect(lines > 40, "following hints sews many lines (%d)" % lines)
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
