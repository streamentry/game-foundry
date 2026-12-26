extends RefCounted
## Fast board for the computer (scripts/ai.gd): 11x11 with a border (value 3), flood-fill groups,
## eyes, settled ground and random playouts. Pure; all scratch storage is per instance, and the only
## static state is the two lookup tables, built once.
## Cell q = (row+1)*11 + col+1 for the rules point p = row*9 + col.

const DIRS := [-11, 11, -1, 1]
const DIAGS := [-12, -10, 10, 12]
const BORDER := 3
const PLAYOUT_CAP := 200
## A one-colour empty region up to this size can be settled ground (see settled_map).
const SETTLE_MAX := 10

static var QQ: PackedInt32Array = _build_q()
static var PP: PackedInt32Array = _build_p()


@warning_ignore("integer_division")
static func _build_q() -> PackedInt32Array:
	var table := PackedInt32Array()
	table.resize(81)
	for p in 81:
		var row: int = p / 9
		var col: int = p % 9
		table[p] = (row + 1) * 11 + col + 1
	return table


static func _build_p() -> PackedInt32Array:
	var table := PackedInt32Array()
	table.resize(121)
	table.fill(-1)
	for p in 81:
		table[QQ[p]] = p
	return table


class Board extends RefCounted:
	var c := PackedInt32Array()
	var mark := PackedInt32Array()
	var grp := PackedInt32Array()
	var gen := 0
	var ng := 0
	var lib_at := -1
	var ko := -1
	var komi := 6.5

	func _init() -> void:
		c.resize(121)
		c.fill(BORDER)
		for row in 9:
			for col in 9:
				c[(row + 1) * 11 + col + 1] = 0
		mark.resize(121)
		mark.fill(0)
		grp.resize(121)

	func copy() -> Board:
		var b := Board.new()
		b.c = c.duplicate()
		b.ko = ko
		b.komi = komi
		return b

	## Stones of q's group go to grp[0..ng). Returns its breaths; lib_at is one of them.
	func flood(q: int) -> int:
		gen += 1
		var colour: int = c[q]
		grp[0] = q
		ng = 1
		mark[q] = gen
		var libs := 0
		lib_at = -1
		var i := 0
		while i < ng:
			var s: int = grp[i]
			i += 1
			for k in 4:
				var n: int = s + DIRS[k]
				var v: int = c[n]
				if v == colour:
					if mark[n] != gen:
						mark[n] = gen
						grp[ng] = n
						ng += 1
				elif v == 0 and mark[n] != gen:
					mark[n] = gen
					libs += 1
					if lib_at < 0:
						lib_at = n
		return libs

	## Empty region at q (q must be empty). Points go to grp; returns touch bits (1 black, 2 white).
	func region(q: int) -> int:
		gen += 1
		grp[0] = q
		ng = 1
		mark[q] = gen
		var touch := 0
		var i := 0
		while i < ng:
			var s: int = grp[i]
			i += 1
			for k in 4:
				var n: int = s + DIRS[k]
				var v: int = c[n]
				if v == 0:
					if mark[n] != gen:
						mark[n] = gen
						grp[ng] = n
						ng += 1
				elif v != BORDER:
					touch = touch | v
		return touch

	## Plays colour at q if legal (empty, not ko, has a breath after captures). Returns the
	## stones taken, or -1 with the board unchanged. Simple ko only; superko is checked by rules.
	func play(q: int, colour: int) -> int:
		if c[q] != 0 or q == ko:
			return -1
		c[q] = colour
		var foe := 3 - colour
		var taken := 0
		var last_taken := -1
		for k in 4:
			var n: int = q + DIRS[k]
			if c[n] == foe and empties(n) == 0 and flood(n) == 0:
				for i in ng:
					c[grp[i]] = 0
				taken += ng
				last_taken = grp[0]
		if taken == 0 and empties(q) == 0 and flood(q) == 0:
			c[q] = 0
			return -1
		ko = -1
		if taken == 1 and flood(q) == 1 and ng == 1:
			ko = last_taken
		return taken

	## Empty neighbours of q. A group with one empty neighbour has at least one breath.
	func empties(q: int) -> int:
		return int(c[q - 11] == 0) + int(c[q + 11] == 0) + int(c[q - 1] == 0) + int(c[q + 1] == 0)

	## A point a colour may fill without losing its own group: all neighbours its own colour
	## (or the edge) and at most one foe diagonal in the middle, none on the edge.
	func is_eye(q: int, colour: int) -> bool:
		if c[q] != 0:
			return false
		var edge := false
		for k in 4:
			var v: int = c[q + DIRS[k]]
			if v == BORDER:
				edge = true
			elif v != colour:
				return false
		var foe := 3 - colour
		var foes := int(c[q - 12] == foe) + int(c[q - 10] == foe) + int(c[q + 10] == foe) + int(c[q + 12] == foe)
		return foes == 0 if edge else foes <= 1

	## Owner per cell after area counting: 0 neutral, 1 black, 2 white. Stones keep their colour.
	func owners() -> PackedInt32Array:
		var own := PackedInt32Array()
		own.resize(121)
		own.fill(0)
		var done := PackedByteArray()
		done.resize(121)
		done.fill(0)
		for q in 121:
			if c[q] == 1 or c[q] == 2:
				own[q] = c[q]
				done[q] = 1
		for q in 121:
			if done[q] != 0 or c[q] != 0:
				continue
			var touch := region(q)
			var o := 0
			if touch == 1:
				o = 1
			elif touch == 2:
				o = 2
			for i in ng:
				own[grp[i]] = o
				done[grp[i]] = 1
		return own

	## Black area minus white area, minus komi. Positive means black wins.
	func score_black() -> float:
		var own := owners()
		var black := 0
		var white := 0
		for q in 121:
			if own[q] == 1:
				black += 1
			elif own[q] == 2:
				white += 1
		return float(black) - float(white) - komi


# ---------------------------------------------------------------- groups, eyes, settled ground

## Stones (or empty points) of the group or region in grp after the last flood or region call.
static func group_of(b: Board) -> Array:
	var out := []
	for i in b.ng:
		out.append(b.grp[i])
	return out


## Stones of the group at q, as an array. Leaves the board's grp scratch changed.
static func group_cells(b: Board, q: int) -> Array:
	b.flood(q)
	return group_of(b)


## Empty regions bounded only by the group's stones, with at least one point each.
static func real_eyes(b: Board, stones: Array, colour: int) -> int:
	var members := {}
	for s in stones:
		members[s] = true
	var counted := {}
	var eyes := 0
	for s in stones:
		for k in 4:
			var e: int = int(s) + DIRS[k]
			if b.c[e] != 0 or counted.has(e):
				continue
			var touch := b.region(e)
			var region := group_of(b)
			for r in region:
				counted[r] = true
			if touch != colour:
				continue
			var closed := true
			for r in region:
				for k2 in 4:
					var n: int = int(r) + DIRS[k2]
					if b.c[n] == colour and not members.has(n):
						closed = false
			if closed:
				eyes += 1
	return eyes


## Settled ground per cell: 0 open, dame or unsettled; 1 settled black; 2 settled white.
## A one-colour empty region is settled only when it has at most SETTLE_MAX points and every group
## of that colour touching it has two real eyes. Large one-colour regions are open ground.
static func settled_map(b: Board) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(121)
	out.fill(0)
	var done := PackedByteArray()
	done.resize(121)
	done.fill(0)
	var eyes := {}
	for q in 121:
		if b.c[q] != 0 or done[q] != 0:
			continue
		var touch := b.region(q)
		var cells := group_of(b)
		for cell in cells:
			done[cell] = 1
		if (touch != 1 and touch != 2) or cells.size() > SETTLE_MAX:
			continue
		if _alive_around(b, cells, touch, eyes):
			for cell in cells:
				out[cell] = touch
	return out


static func _alive_around(b: Board, cells: Array, colour: int, eyes: Dictionary) -> bool:
	for cell in cells:
		for k in 4:
			var n: int = int(cell) + DIRS[k]
			if b.c[n] == colour and not eyes.has(n):
				var stones := group_cells(b, n)
				var count := real_eyes(b, stones, colour)
				for s in stones:
					eyes[s] = count
	for cell in cells:
		for k in 4:
			var n: int = int(cell) + DIRS[k]
			if b.c[n] == colour and int(eyes[n]) < 2:
				return false
	return true


# ---------------------------------------------------------------- playouts

## Random playout from the board until two passes (or the cap). Changes b to the final position.
static func playout(b: Board, colour: int, last: int, rng: RandomNumberGenerator) -> void:
	var passes := 0
	var moves := 0
	var side := colour
	var at := last
	while passes < 2 and moves < PLAYOUT_CAP:
		var q := playout_move(b, side, at, rng)
		if q < 0:
			passes += 1
			b.ko = -1
		else:
			passes = 0
			moves += 1
			at = q
		side = 3 - side


## One playout move: take a stone in atari next to the last move, else save one of ours in
## atari, else a random legal point that is not one of our eyes. -1 means pass.
static func playout_move(b: Board, colour: int, last: int, rng: RandomNumberGenerator) -> int:
	if last >= 0:
		var urgent_q := urgent(b, colour, last)
		if urgent_q >= 0:
			return urgent_q
	for tries in 12:
		var q: int = QQ[rng.randi() % 81]
		if b.c[q] == 0 and not b.is_eye(q, colour) and b.play(q, colour) >= 0:
			return q
	var off := rng.randi() % 81
	for k in 81:
		var q: int = QQ[(off + k) % 81]
		if b.c[q] == 0 and not b.is_eye(q, colour) and b.play(q, colour) >= 0:
			return q
	return -1


static func urgent(b: Board, colour: int, last: int) -> int:
	var seen := []
	for k in 4:
		var n: int = last + DIRS[k]
		if b.c[n] == 3 - colour and b.empties(n) <= 1 and not seen.has(n):
			var libs := b.flood(n)
			seen.append_array(group_of(b))
			if libs == 1:
				var lib: int = b.lib_at
				if b.play(lib, colour) >= 0:
					return lib
	for k in 4:
		var n: int = last + DIRS[k]
		if b.c[n] == colour and b.empties(n) <= 1 and not seen.has(n):
			var libs := b.flood(n)
			seen.append_array(group_of(b))
			if libs == 1:
				var at: int = b.lib_at
				if b.play(at, colour) >= 0:
					return at
	return -1
