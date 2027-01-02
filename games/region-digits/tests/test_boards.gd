extends SceneTree
## Every shipped panel: well made, settled by named deductions alone, and each reason true. Uses the
## rules in suguru/grid.gd as a second opinion. tools/build_boards.py counted the answers again with a
## separate search. Prints checks=N failures=M.

const Shelf = preload("res://scripts/shelf.gd")
const Logic = preload("res://scripts/logic.gd")
const Grid = preload("res://scripts/suguru/grid.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)



func _keys() -> Array:
	var out: Array = []
	for d in Shelf.DRAWERS:
		for n in Shelf.PER_DRAWER:
			out.append(Shelf.key_of(d, n))
	var lengths := [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	for m in 12:
		for d in lengths[m]:
			out.append("day-2028-%02d-%02d" % [m + 1, d + 1])
	return out


func _initialize() -> void:
	var keys := _keys()
	expect(keys.size() == 546, "546 panels (%d)" % keys.size())
	var seen := {}
	var hardest := {}
	for key in keys:
		var p := Shelf.panel(key)
		expect(not p.is_empty(), "%s loads" % key)
		var mark := str(p["regions"]) + str(p["solution"])
		expect(not seen.has(mark), "%s is like no other" % key)
		seen[mark] = true
		expect(Grid.is_complete(p, p["solution"]), "%s: the answer keeps the rules" % key)
		for piece in p["pieces"]:
			expect(piece.size() >= 1 and piece.size() <= 5 and _joined(piece, p["w"]), "%s: pieces of 1 to 5 joined squares" % key)
		for i in p["regions"].size():
			for j in [i + 1, i + int(p["w"])]:
				if j < p["regions"].size() and (j == i + int(p["w"]) or j % int(p["w"]) != 0) and p["regions"][i] != p["regions"][j]:
					expect(p["woods"][p["regions"][i]] != p["woods"][p["regions"][j]], "%s: neighbours differ in wood" % key)
		hardest[key] = _solve(key, p)
	expect(keys.slice(0, 60).all(func(k: String) -> bool: return hardest[k] == 0), "the first two drawers need singles only")
	expect(keys.slice(120, 180).filter(func(k: String) -> bool: return hardest[k] == 2).size() > 30, "the last two drawers ask for pairs")
	expect(Shelf.panel("6-0").is_empty() and Shelf.panel("0-30").is_empty() and Shelf.panel("day-2027-02-30").is_empty() and Shelf.panel("x").is_empty(), "no panel for a wrong key")
	expect(Shelf.after("0-29") == "1-0" and Shelf.after("5-29") == "", "the shelf runs on and ends")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _joined(piece: Array, w: int) -> bool:
	var found := [piece[0]]
	var k := 0
	while k < found.size():
		for j in piece:
			if not found.has(j) and (absi(j - found[k]) == w or (absi(j - found[k]) == 1 and j / w == int(found[k]) / w)):
				found.append(j)
		k += 1
	return found.size() == piece.size()


## Follows the hints from the inlaid digits to the end. Returns the hardest kind met: 0, 1 or 2.
func _solve(key: String, p: Dictionary) -> int:
	var values: Array = p["givens"].duplicate()
	var worst := 0
	while values.has(0):
		var step := Logic.next_step(p, values)
		if step.is_empty():
			expect(false, "%s needs a guess" % key)
			return 9
		if step["digit"] != p["solution"][step["cell"]]:
			expect(false, "%s: a hint is wrong" % key)
			return 9
		for c in step["before"]:
			worst = maxi(worst, 2 if c["kind"] == "pair" else 1)
			# What a reason rules out is never part of the answer.
			for i in c["hit"]:
				if c["mask"] & Logic.bit(p["solution"][i]):
					expect(false, "%s: a reason is false" % key)
		values[step["cell"]] = step["digit"]
	expect(values == p["solution"], "%s ends at its answer" % key)
	return worst
