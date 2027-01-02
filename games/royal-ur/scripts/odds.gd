extends RefCounted
## The danger to a piece, exactly: sixteenths of the other side's next throw that give it a move
## onto that piece. One throw only; what an extra throw after a rosette might add is not in it.
## API: see rules.gd.

const Rules = preload("res://scripts/rules.gd")


## For a piece of `side` standing on path position `pos`, 0..15.
static func hit_chance(state: Dictionary, side: int, pos: int) -> int:
	# Only the shared row can be landed on, and not the middle rosette while it is safe.
	if not Rules.is_shared(pos) or (pos == Rules.MIDDLE and bool(state["options"]["safe_middle"])):
		return 0
	var theirs := Rules.scan(state["pieces"][1 - side]).x
	var chance := 0
	for value in range(1, 5):
		if theirs & (1 << (pos - value)):
			chance += Rules.WEIGHTS[value]
	return chance


## For the piece that the move from `from` would put down, on the board right after that move
## (a captured piece is gone). 0 when it bears off, -1 when the move is not open now.
static func after(state: Dictionary, from: int) -> int:
	var done := Rules.move(state, from)
	if done["error"] != "":
		return -1
	var to := from + int(state["throw"])
	return hit_chance(done["state"], int(state["turn"]), to)
