extends SceneTree
const R = preload("res://scripts/rules.gd")
func _initialize() -> void:
	var cases := [
		[R.START_FEN, 3, 8902],
		["r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 2, 2039],
		["8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 4, 43238],
		["r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 3, 9467],
		["r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 3, 97862],
	]
	for c in cases:
		var t := Time.get_ticks_msec()
		var n := R.perft(R.from_fen(c[0]), c[1])
		print("%s depth %d: %d (want %d) %s %d ms" % [c[0].left(20), c[1], n, c[2], "OK" if n == c[2] else "BAD", Time.get_ticks_msec() - t])
	quit()
