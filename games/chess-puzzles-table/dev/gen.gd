extends SceneTree
## Dev tool (not shipped logic): searches for original puzzle positions and proves them with
## rules.gd. Usage: Godot --headless --script res://dev/gen.gd -- <mate1|mate2|fork> <seed> <seconds> <outfile>
const R = preload("res://scripts/rules.gd")
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var kind: String = a[0]
	rng.seed = int(a[1])
	var secs := float(a[2])
	var out_path: String = a[3]
	var out := FileAccess.open(out_path, FileAccess.WRITE)
	var t0 := Time.get_ticks_msec()
	var tried := 0
	var found := 0
	while (Time.get_ticks_msec() - t0) < secs * 1000.0:
		tried += 1
		var line := ""
		match kind:
			"mate1": line = _try_mate1()
			"mate2": line = _try_mate2()
			"fork": line = _try_fork()
		if line != "":
			found += 1
			out.store_line(line)
			out.flush()
	out.store_line("# tried %d found %d" % [tried, found])
	out.close()
	quit()


func _empty() -> PackedInt32Array:
	var b := PackedInt32Array()
	b.resize(64)
	return b


func _pos(b: PackedInt32Array) -> Dictionary:
	var ks := PackedInt32Array([-1, -1])
	for sq in 64:
		if b[sq] == R.KING:
			ks[0] = sq
		elif b[sq] == -R.KING:
			ks[1] = sq
	return {"b": b, "turn": R.WHITE, "castle": 0, "ep": -1, "ks": ks, "half": 0, "full": 1}


func _free(b: PackedInt32Array, lo_rank: int = 0, hi_rank: int = 7) -> int:
	for _i in 200:
		var sq := rng.randi_range(lo_rank * 8, hi_rank * 8 + 7)
		if b[sq] == 0:
			return sq
	return -1


func _dist(a: int, b: int) -> int:
	return maxi(absi((a & 7) - (b & 7)), absi((a >> 3) - (b >> 3)))


func _near(b: PackedInt32Array, centre: int, radius: int, lo: int, hi: int) -> int:
	for _i in 100:
		var sq := rng.randi_range(lo * 8, hi * 8 + 7)
		if b[sq] == 0 and _dist(sq, centre) <= radius and _dist(sq, centre) >= 1:
			return sq
	return -1


func _base() -> Dictionary:
	# Black king on the edge, a few black men around it, white king far away.
	var b := _empty()
	var bk: int
	if rng.randf() < 0.6:
		bk = 56 + rng.randi_range(0, 7)
	else:
		bk = rng.randi_range(4, 7) * 8 + (0 if rng.randf() < 0.5 else 7)
	b[bk] = -R.KING
	var n_pawns := rng.randi_range(1, 4)
	for _i in n_pawns:
		var sq := _near(b, bk, 2, 4, 6)
		if sq >= 0:
			b[sq] = -R.PAWN
	for _i in rng.randi_range(0, 2):
		var sq := _near(b, bk, 3, 4, 7)
		if sq >= 0:
			b[sq] = -[R.KNIGHT, R.BISHOP, R.ROOK, R.KNIGHT, R.BISHOP][rng.randi_range(0, 4)]
	var wk := _free(b, 0, 4)
	if wk < 0 or _dist(wk, bk) < 3:
		return {}
	b[wk] = R.KING
	return {"b": b, "bk": bk, "wk": wk}


const KITS := [[5, 4], [5, 2], [4, 4], [5, 3], [4, 3, 2], [5, 4, 2], [4, 2, 2], [5, 1], [4, 1, 3], [3, 3], [4, 3], [5, 3, 1], [4, 4, 1]]


func _attackers(b: PackedInt32Array) -> bool:
	var kit: Array = KITS[rng.randi_range(0, KITS.size() - 1)]
	for t in kit:
		var sq := _free(b, 0 if t != R.PAWN else 2, 7 if t != R.PAWN else 6)
		if sq < 0:
			return false
		b[sq] = t
	return true


func _try_mate1() -> String:
	var base := _base()
	if base.is_empty():
		return ""
	var b: PackedInt32Array = base["b"]
	if not _attackers(b):
		return ""
	var pos := _pos(b)
	if not R.is_sane(pos):
		return ""
	var mates := R.mating_moves(pos, 1)
	if mates.size() != 1:
		return ""
	return _emit("mate1", pos, mates[0], -1, -1)


func _try_mate2() -> String:
	var base := _base()
	if base.is_empty():
		return ""
	var b: PackedInt32Array = base["b"]
	if not _attackers(b):
		return ""
	var pos := _pos(b)
	if not R.is_sane(pos):
		return ""
	var legal := R.legal_moves(pos)
	if legal.size() < 8:
		return ""
	for m in legal:
		if R.is_checkmate(R.apply(pos, m)):
			return ""
	var keys := R.mating_moves(pos, 2)
	if keys.size() != 1:
		return ""
	var after := R.apply(pos, keys[0])
	var replies := R.legal_moves(after)
	if replies.is_empty():
		return ""
	# Defence shown to the player: the reply that leaves White the fewest mates.
	var reply := -1
	var fewest := 1000
	for r in replies:
		var n := R.mating_moves(R.apply(after, r), 1).size()
		if n < fewest:
			fewest = n
			reply = r
	return _emit("mate2", pos, keys[0], reply, replies.size())


func _try_fork() -> String:
	var b := _empty()
	var kinds := [R.KNIGHT, R.KNIGHT, R.KNIGHT, R.BISHOP, R.ROOK, R.QUEEN, R.PAWN]
	var kind: int = kinds[rng.randi_range(0, kinds.size() - 1)]
	var f := rng.randi_range(8, 55) if kind == R.PAWN else rng.randi_range(0, 63)
	if b[f] != 0:
		return ""
	b[f] = 0
	# The forking piece starts one move away from f.
	var start := -1
	if kind == R.PAWN:
		start = f - 8
		if (start >> 3) < 1:
			return ""
	elif kind == R.KNIGHT:
		var targets := R.attacks_from(_with(b, f, R.KNIGHT), f)
		start = targets[rng.randi_range(0, targets.size() - 1)]
	else:
		var tmp := _with(b, f, kind)
		var reach := R.attacks_from(tmp, f)
		start = reach[rng.randi_range(0, reach.size() - 1)]
	b[start] = kind
	# Two targets that the piece would attack from f.
	var probe := _with(_empty(), f, kind)
	var hits := Array(R.attacks_from(probe, f))
	hits = hits.filter(func(s: int) -> bool: return s != start and b[s] == 0 and s != f)
	if hits.size() < 2:
		return ""
	hits.shuffle()
	var combos := [[R.KING, R.QUEEN], [R.KING, R.ROOK], [R.QUEEN, R.ROOK], [R.ROOK, R.ROOK], [R.KING, R.ROOK], [R.QUEEN, R.BISHOP],
		[R.KING, R.QUEEN], [R.ROOK, R.BISHOP], [R.QUEEN, R.KNIGHT], [R.KING, R.BISHOP], [R.ROOK, R.KNIGHT]]
	var combo: Array = combos[rng.randi_range(0, combos.size() - 1)]
	if kind == R.QUEEN:
		combo = [[R.KING, R.ROOK], [R.ROOK, R.ROOK], [R.KING, R.QUEEN]][rng.randi_range(0, 2)]
	if kind == R.PAWN:
		combo = [[R.ROOK, R.KNIGHT], [R.ROOK, R.BISHOP], [R.QUEEN, R.ROOK], [R.KING, R.ROOK], [R.KING, R.QUEEN], [R.BISHOP, R.KNIGHT], [R.QUEEN, R.BISHOP]][rng.randi_range(0, 6)]
	var have_king := false
	for i in 2:
		b[hits[i]] = -combo[i]
		have_king = have_king or combo[i] == R.KING
	if not have_king:
		var bk := _free(b)
		if bk < 0:
			return ""
		b[bk] = -R.KING
	var wk := _free(b)
	if wk < 0:
		return ""
	b[wk] = R.KING
	for _i in rng.randi_range(2, 4):
		var sq := _free(b, 1, 6)
		if sq >= 0:
			b[sq] = R.PAWN if rng.randf() < 0.5 else -R.PAWN
	for _i in rng.randi_range(0, 2):
		var sq := _free(b)
		if sq >= 0:
			b[sq] = -[R.KNIGHT, R.BISHOP, R.ROOK][rng.randi_range(0, 2)] if rng.randf() < 0.6 else [R.BISHOP, R.ROOK][rng.randi_range(0, 1)]
	var pos := _pos(b)
	if not R.is_sane(pos):
		return ""
	var legal := R.legal_moves(pos)
	if legal.size() < 10:
		return ""
	var base := R.material(b)
	var scores := R.root_scores(pos, 3)
	var best: Array = scores[0]
	var second: Array = scores[1]
	if best[1] < base + 3 or best[1] - second[1] < 2:
		return ""
	var key: int = best[0]
	if R.is_capture(pos, key) or absi(b[R.from_of(key)]) != kind or R.to_of(key) != f:
		return ""
	var after := R.apply(pos, key)
	var reply := R.best_reply(after, 2)
	if reply < 0:
		return ""
	var after2 := R.apply(after, reply)
	var fin := R.root_scores(after2, 2)
	if fin.is_empty() or fin[0][1] < base + 2:
		return ""
	return _emit("fork", pos, key, reply, fin[0][0])


func _with(b: PackedInt32Array, sq: int, p: int) -> PackedInt32Array:
	var c := b.duplicate()
	c[sq] = p
	return c


func _emit(kind: String, pos: Dictionary, key: int, reply: int, extra: int) -> String:
	var rep := R.move_str(reply) if reply >= 0 else "-"
	var ex := (R.move_str(extra) if kind == "fork" else str(extra)) if extra >= 0 else "-"
	return "%s|%s|%s|%s|%s" % [kind, R.to_fen(pos), R.move_str(key), rep, ex]
