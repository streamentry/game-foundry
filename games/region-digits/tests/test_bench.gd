extends SceneTree
## Play on one panel: digits, notes, undo, marks, polish and hints. Prints checks=N failures=M.

const Shelf = preload("res://scripts/shelf.gd")
const Bench = preload("res://scripts/bench.gd")
const Reasons = preload("res://scripts/reasons.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)



func _initialize() -> void:
	var p := Shelf.panel("3-4")
	var b := Bench.new(p)
	var given: int = range(p["givens"].size()).filter(func(i: int) -> bool: return p["givens"][i] > 0)[0]
	var free: Array = range(p["givens"].size()).filter(func(i: int) -> bool: return p["givens"][i] == 0 and p["sizes"][i] == 5)
	var a: int = free[0]
	expect(b.put(given, 1) == "inlaid" and b.erase(given) == "inlaid" and b.note(given, 1) == "inlaid", "an inlaid digit stays")
	expect(b.put(-1, 1) == "no_square" and b.put(a, 6) == "too_big" and b.put(a, 0) == "too_big", "nonsense is refused")
	expect(not b.can_undo() and not b.begun(), "a refusal leaves nothing to undo")
	expect(b.put(a, 2) == "" and b.values[a] == 2, "a digit is set")
	expect(b.note(a, 1) == "filled", "no notes under a digit")
	expect(b.put(a, 2) == "" and b.values[a] == 0, "the same digit again lifts it")
	expect(b.undo() and b.values[a] == 2 and b.undo() and b.values[a] == 0 and not b.undo(), "undo goes back step by step")
	# Notes tidy themselves, and undo brings them back.
	var peer: int = p["peers"][a].filter(func(i: int) -> bool: return p["givens"][i] == 0 and p["sizes"][i] >= 3)[0]
	b.note(peer, 2)
	b.note(peer, 3)
	b.put(a, 2)
	expect(b.notes[peer] == 4, "the note of a digit set beside it goes")
	b.undo()
	expect(b.notes[peer] == 6, "undo brings the note back")
	b.erase(peer)
	expect(b.notes[peer] == 0 and b.erase(peer) == "empty", "erase clears notes, once")
	# Marks.
	b.put(a, 2)
	b.put(peer, 2)
	expect(b.wrong().has(a) and b.wrong().has(peer), "both of two equal digits are marked")
	expect(not b.is_done(), "a panel with a fault is not finished")
	var h := b.hint()
	expect(h["kind"] == "mistake" and (h["cell"] == a or h["cell"] == peer), "a hint points at the fault first")
	expect(Reasons.of(h) != "", "and says why")
	expect(b.start_over() and not b.begun() and b.undo() and b.values[a] == 2, "starting over can be undone")

	# 1,000 random changes: undo restores the exact state.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var broken := 0
	for k in 1000:
		var was := hash([b.values, b.notes])
		var i := rng.randi_range(-1, b.values.size())
		var d := rng.randi_range(0, 6)
		var no: String = [b.put.bind(i, d), b.note.bind(i, d), b.erase.bind(i)][rng.randi_range(0, 2)].call()
		if no == "":
			b.undo()
		if hash([b.values, b.notes]) != was:
			broken += 1
		if no == "" and rng.randf() < 0.5:
			b.put(i, d)
	expect(broken == 0, "undo is exact (%d of 1,000 were not)" % broken)

	# Every drawer can be finished by its hints, from any muddle.
	for drawer in 6:
		b = Bench.new(Shelf.panel(Shelf.key_of(drawer, 21)))
		for k in 30:
			b.put(rng.randi_range(0, b.values.size() - 1), rng.randi_range(1, 5))
		var steps := 0
		while not b.is_done() and steps < 400:
			steps += 1
			h = b.hint()
			if h.is_empty():
				break
			expect(Reasons.of(h) != "" and not Reasons.of(h).contains("%"), "a reason in words")
			if h["kind"] == "mistake":
				b.erase(h["cell"])
			else:
				b.put(h["cell"], h["digit"])
		expect(b.is_done() and b.polished().all(func(x: bool) -> bool: return x), "drawer %d ends polished by hints" % drawer)
		expect(b.hint().is_empty(), "no hint on a finished panel")
	_proofs()
	# What is saved comes back; what makes no sense does not.
	var again := Bench.new(b.panel, b.saved())
	expect(again.values == b.values and again.is_done(), "a saved panel comes back")
	again = Bench.new(b.panel, {"values": "9".repeat(b.values.size()), "notes": [], "hints": -4})
	expect(not again.begun() and again.hints == 0, "digits that cannot be are left out")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)



## Every reason is a whole proof: strike only what its squares and sentences say, starting from the
## filled squares it points at, and the framed square must follow. Walks all panels of five drawers.
func _proofs() -> void:
	var told := 0
	var gaps := 0
	var longest := 0
	for drawer in range(1, 6):
		for n in 30:
			var b := Bench.new(Shelf.panel(Shelf.key_of(drawer, n)))
			while not b.is_done():
				var h := b.hint()
				var groups := Bench.proof(h)
				longest = maxi(longest, groups.size())
				told += 1
				if not _holds(b, h, groups):
					gaps += 1
				b.put(h["cell"], h["digit"])
	expect(gaps == 0, "every reason is a whole proof (%d of %d have a gap)" % [gaps, told])
	expect(longest <= 8, "the longest proof has %d steps" % longest)
	print("proofs told: %d, longest: %d steps" % [told, longest])


func _holds(b, h: Dictionary, groups: Array) -> bool:
	var p: Dictionary = b.panel
	var can: Array = []
	for i in b.values.size():
		var mask := 0
		if b.values[i] == 0:
			for d in range(1, p["sizes"][i] + 1):
				if not p["peers"][i].any(func(j: int) -> bool: return b.values[j] == d):
					mask |= 1 << d
		can.append(mask)
	for g in groups:
		var digits: Array = Bench.Logic.digits_of(g["mask"])
		if g["kind"] == "pair":
			for i in g["squares"]:
				for d in range(1, 6):
					if can[i] & (1 << d) and not digits.has(d):
						return false
			for i in can.size():
				if not g["squares"].has(i) and p["peers"][g["squares"][0]].has(i) and p["peers"][g["squares"][1]].has(i):
					for d in digits:
						can[i] &= ~(1 << d)
			continue
		for d in digits:
			# The claim: one piece has room for d only in these squares.
			if not p["pieces"].any(func(piece: Array) -> bool: return g["squares"].all(func(i: int) -> bool: return piece.has(i)) and not piece.any(func(i: int) -> bool: return b.values[i] == d) and piece.all(func(i: int) -> bool: return g["squares"].has(i) or not (can[i] & (1 << d)))):
				return false
			for i in can.size():
				if g["squares"].all(func(j: int) -> bool: return p["touch"][i].has(j)):
					can[i] &= ~(1 << d)
	if h["kind"] == "only_digit":
		return can[h["cell"]] == 1 << h["digit"]
	for piece in p["pieces"]:
		if piece.has(h["cell"]):
			return piece.all(func(i: int) -> bool: return i == h["cell"] or not (can[i] & (1 << h["digit"])))
	return false
