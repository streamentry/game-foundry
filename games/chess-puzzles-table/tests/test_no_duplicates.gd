extends SceneTree
## Puzzle uniqueness: no two puzzles share a board and side to move, nor the same position
## after a left-right mirror (files a<->h), nor after a colour swap (colours exchanged, ranks
## flipped, side to move toggled). Also: ids are unique and there are ten groups of ten.
## A combined mirror-and-colour-swap check is reported separately so it is visible.
const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/puzzles.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("duplicates watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	_ids_and_groups()
	_positions()
	print("test_no_duplicates: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _ids_and_groups() -> void:
	var ids := {}
	var per_group := {}
	for i in P.count():
		var p: Dictionary = P.get_puzzle(i)
		var tag := str(p["id"])
		expect(not ids.has(tag), "%s: id is unique" % tag)
		ids[tag] = true
		per_group[int(p["group"])] = int(per_group.get(int(p["group"]), 0)) + 1
	expect(P.GROUPS.size() == 10, "there are ten groups (%d)" % P.GROUPS.size())
	for g in P.GROUPS.size():
		expect(per_group.get(g, 0) == 10, "group %d has exactly ten puzzles (%d)" % [g, per_group.get(g, 0)])
		expect(P.group_indices(g).size() == 10, "group %d indexes ten puzzles" % g)
	expect(P.count() == 100, "there are 100 puzzles (%d)" % P.count())


## Board plus side to move, as one comparable string.
func _key(b: PackedInt32Array, turn: int) -> String:
	var s := ""
	for v in b:
		s += str(v) + ","
	return s + "|" + str(turn)


func _mirror_files(b: PackedInt32Array) -> PackedInt32Array:
	var n := PackedInt32Array()
	n.resize(64)
	for sq in 64:
		var r := sq >> 3
		var f := sq & 7
		n[r * 8 + f] = b[r * 8 + (7 - f)]
	return n


func _swap_colours(b: PackedInt32Array) -> PackedInt32Array:
	var n := PackedInt32Array()
	n.resize(64)
	for sq in 64:
		var r := sq >> 3
		var f := sq & 7
		n[(7 - r) * 8 + f] = -b[sq]
	return n


func _positions() -> void:
	var n := P.count()
	var ident: Array[String] = []
	var lr: Array[String] = []
	var swap: Array[String] = []
	var both: Array[String] = []
	var tags: Array[String] = []
	for i in n:
		var p: Dictionary = P.get_puzzle(i)
		var pos := P.position(p)
		var b: PackedInt32Array = pos["b"]
		var turn: int = pos["turn"]
		tags.append(str(p["id"]))
		ident.append(_key(b, turn))
		lr.append(_key(_mirror_files(b), turn))
		swap.append(_key(_swap_colours(b), -turn))
		both.append(_key(_swap_colours(_mirror_files(b)), -turn))
	for i in n:
		for j in range(i + 1, n):
			var a := tags[i] + " and " + tags[j]
			expect(ident[i] != ident[j], "%s: the same board and side to move" % a)
			expect(ident[i] != lr[j], "%s: the same position after a left-right mirror" % a)
			expect(ident[i] != swap[j], "%s: the same position after a colour swap" % a)
	# Reported separately: a position seen from the other side in both ways at once.
	var combined_dups := 0
	for i in n:
		for j in range(i + 1, n):
			if ident[i] == both[j]:
				combined_dups += 1
				push_error("NOTE: %s and %s match after mirror plus colour swap" % [tags[i], tags[j]])
	expect(combined_dups == 0, "no pair matches after mirror plus colour swap (%d pairs)" % combined_dups)
