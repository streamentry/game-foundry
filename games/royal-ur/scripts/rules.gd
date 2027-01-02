extends RefCounted
## The Royal Game of Ur, pure engine: no scene, no autoload, no file access (ledger.gd excepted).
## Preload by path; no class_name. All functions are static.
##
## ## API
##
## Sides are 0 and 1. In a game against the computer the person is side 0, the computer side 1.
## Path positions per side: 0 waiting, 1..14 on the board, 15 borne off. 1..4 and 13..14 are the
## side's own squares, 5..12 the shared middle row. Rosettes: 4, 8, 14.
##
## State (plain Dictionary, survives JSON; read numbers back with int()):
##   {"pieces": [[p, ...], [p, ...]],   # per side, 5 or 7 positions 0..15; index = piece id
##    "turn": 0|1,                      # who throws or moves now (the winner after a win)
##    "throw": -1..4,                   # -1 = a throw is due; else a move is due
##    "winner": -1|0|1,
##    "throw_index": int,               # throws set so far = index of the next throw
##    "options": {"pieces": 5|7, "safe_middle": bool},
##    "history": [{"side": 0|1, "throw": 0..4, "from": -1..14, "to": -1..15, "capture": bool}]}
##                                      # one entry per throw; entry i is throw number i;
##                                      # from/to are -1 when nothing moved (or not yet)
##
## rules.gd  (const Rules = preload("res://scripts/rules.gd"))
##   const WAITING = 0, OFF = 15, MIDDLE = 8, ROSETTES = [4, 8, 14], WEIGHTS = [1, 4, 6, 4, 1]
##   new_game(options: Dictionary = {}, first_side: int = 0) -> Dictionary        # the state
##   set_throw(state: Dictionary, value: int) -> Dictionary                       # {state, events, error}
##       error "" | "game_over" | "throw_pending" | "bad_value"
##   legal_moves(state: Dictionary) -> Array                                      # [{from, to}], by from
##       Empty unless a throw is pending. Also accepts a view(). Waiting pieces are one move, from 0.
##   move(state: Dictionary, from: int) -> Dictionary                             # {state, events, error}
##       error "" | "game_over" | "no_throw" | "illegal"
##   view(state: Dictionary) -> Dictionary                   # {pieces, turn, throw, options}, a copy
##   is_valid(state: Variant) -> bool                        # use before loading a save
##   clean(state: Dictionary) -> Dictionary                  # deep copy with ints (after JSON)
##   is_rosette(pos: int) -> bool
##   is_shared(pos: int) -> bool                             # 5..12
##   count_at(state: Dictionary, side: int, pos: int) -> int
##
##   Bit helpers shared with odds.gd and ai.gd (bit p of a mask = a piece on path position p):
##     scan(list: Array) -> Vector2i                         # (mask of 1..14, number waiting)
##     destinations(mine: int, waiting: int, theirs: int, value: int, safe_middle: bool) -> int
##                                                            # bits 1..15 a throw allows
##
##   set_throw and move never change the state passed in; on success they return a new one. On an
##   error they return the same state, events [].
##
##   Events (Array of Dictionary, in order), each has "type" and "side" (who acted):
##     {"type": "enter",   "side", "piece", "from": 0, "to"}     # a waiting piece comes on
##     {"type": "move",    "side", "piece", "from", "to"}
##     {"type": "off",     "side", "piece", "from", "to": 15}    # borne off
##     {"type": "capture", "side", "victim", "piece", "at"}      # piece = victim's piece id
##     {"type": "rosette", "side", "at"}                         # same side throws again
##     {"type": "win",     "side"}
##     {"type": "pass",    "side", "next", "reason": "zero"|"blocked"|"moved"}
##       "zero"/"blocked" come from set_throw (nothing could move: show it), "moved" from move
##       (the ordinary hand-over after a move).
##   set_throw returns [] when a move is now due, or [pass].
##
## dice.gd
##   throw_at(seed_value: int, index: int) -> int            # 0..4, pure
##   faces(seed_value: int, index: int) -> Array             # 4 bools (which die shows a mark)
##   code(seed_value: int) -> String                         # 8 hex chars
##   new_seed() -> int                                       # from Crypto, 0 <= seed < 2^53
##   throw_text(seed_value: int, index: int) -> String       # "ur:<seed>:<index>"
##   code_text(seed_value: int) -> String                    # "ur-seed:<seed>"
##
## odds.gd   (sixteenths, 0..15, that the other side's next single throw captures the piece)
##   hit_chance(state: Dictionary, side: int, pos: int) -> int     # a piece of `side` at pos
##   after(state: Dictionary, from: int) -> int              # for the move from `from`; -1 if illegal
##       After a rosette landing the mover throws again first; the number is still the other side's
##       next throw on the board as it stands right after this move.
##
## ai.gd
##   const EASY = 0, STEADY = 1, SHARP = 2
##   choose(view: Dictionary, level: int) -> int             # the `from` to move; -1 if none
##
## hint.gd
##   for_state(state: Dictionary) -> Dictionary              # {from, reason_key, reason_args}
##   reason_for(state: Dictionary, from: int) -> Dictionary  # same shape, for a given move
##       reason_key: "off" | "capture" | "rosette" | "escape" | "safe" | "forward"; "" with
##       from -1 when nothing can move. reason_args is {} except escape: {"before": int, "after": int}.
##       "safe" means hit chance 0 on the next throw: word the string that way.
##
## ledger.gd  (saved data, a plain Dictionary; the only file access: user://ur.json)
##   const PATH = "user://ur.json"
##   blank() -> Dictionary
##   load_data(path: String = PATH) -> Dictionary            # never fails; blank() on a bad file
##   save_data(data: Dictionary, path: String = PATH) -> bool
##       Only the keys shown below are kept: a key added elsewhere is lost.
##   from_bytes(bytes: PackedByteArray) -> Dictionary        # what a file holding them loads as
##   start_game(data, level: int, hand: Array, options: Dictionary = {}, first_side: int = 0)
##       -> Dictionary                                       # sets and returns data["game"]
##       level 0..2 against the computer, -1 two people; hand [bool, bool] = own coins per side.
##       Draws the seed. Call save_data(data) BEFORE showing the first throw.
##   throw_dice(data: Dictionary, hand_value: int = -1) -> Dictionary   # {value, events, error}
##       App-dice side: call with no value (the app's throw number state.throw_index).
##       Own-coins side: pass the number tapped (0..4). Updates data.game.state and the counts.
##       error "" | "no_game" | "game_over" | "throw_pending" | "bad_value" (value -1 on error)
##   play(data: Dictionary, from: int, day: int = -1) -> Dictionary     # {events, error}
##       Moves in data.game.state; on a win records the result once (won/lost, completed, days).
##       error "" | "no_game" | "game_over" | "no_throw" | "illegal"
##   drop_game(data: Dictionary) -> void
##   game_counts(state: Dictionary) -> Array                 # [[n0..n4], [n0..n4]] of this game
##   local_day() -> int                                      # same ordinal as review_bridge.gd
##
##   data = {"version": 1,
##     "settings": {"sound": true, "haptics": true, "larger_text": false, "high_contrast": false,
##                  "reduce_motion": false, "language": "", "hit_chance": true, "coach": 0},
##                  # usage-statistics consent is kept by the telemetry kit, not here
##     "setup": {"level": 1, "hand": [false, false], "pieces": 7, "safe_middle": true},
##                  # the last choices of the Home sheet; yours to write
##     "game": {} or {"state": State, "seed": int, "code": String, "hand": [bool, bool],
##                    "level": -1..2},
##     "counts": {"app": [[5 ints], [5 ints]], "hand": [[5 ints], [5 ints]]},   # per side, ever
##     "record": {"won": [0, 0, 0], "lost": [0, 0, 0]},      # the person (side 0), per level
##     "completed": 0,                                       # finished games
##     "days": []}                                           # distinct local day ordinals

const WAITING := 0
const OFF := 15
const MIDDLE := 8
const ROSETTES := [4, 8, 14]
const WEIGHTS := [1, 4, 6, 4, 1]
## Bits 5..12: the shared middle row.
const SHARED_BITS := 0x1FE0
## More throws than any game on a phone will have; a save claiming more is not one of ours.
const MAX_THROWS := 100000


static func new_game(options: Dictionary = {}, first_side: int = 0) -> Dictionary:
	var count := 5 if int(options.get("pieces", 7)) == 5 else 7
	var row: Array = []
	row.resize(count)
	row.fill(WAITING)
	return {
		"pieces": [row, row.duplicate()],
		"turn": 1 if first_side == 1 else 0,
		"throw": -1,
		"winner": -1,
		"throw_index": 0,
		"options": {"pieces": count, "safe_middle": bool(options.get("safe_middle", true))},
		"history": [],
	}


static func set_throw(state: Dictionary, value: int) -> Dictionary:
	if int(state["winner"]) >= 0:
		return _refuse(state, "game_over")
	if int(state["throw"]) >= 0:
		return _refuse(state, "throw_pending")
	if value < 0 or value > 4:
		return _refuse(state, "bad_value")
	var side := int(state["turn"])
	var next := _copy(state)
	(next["history"] as Array).append({"side": side, "throw": value, "from": -1, "to": -1, "capture": false})
	next["throw_index"] = int(state["throw_index"]) + 1
	next["throw"] = value
	var events: Array = []
	if _open(next) == 0:
		next["throw"] = -1
		next["turn"] = 1 - side
		events.append({"type": "pass", "side": side, "next": 1 - side, "reason": "zero" if value == 0 else "blocked"})
	return {"state": next, "events": events, "error": ""}


static func legal_moves(state: Dictionary) -> Array:
	var out: Array = []
	var value := int(state.get("throw", -1))
	if value <= 0 or int(state.get("winner", -1)) >= 0:
		return out
	var open := _open(state)
	for to in range(value, OFF + 1):
		if open & (1 << to):
			out.append({"from": to - value, "to": to})
	return out


static func move(state: Dictionary, from: int) -> Dictionary:
	if int(state["winner"]) >= 0:
		return _refuse(state, "game_over")
	var value := int(state["throw"])
	if value < 0:
		return _refuse(state, "no_throw")
	var to := from + value
	# Bit `to` is set exactly when a piece (or a waiting one, for from 0) stands `value` behind it.
	if from < 0 or from >= OFF or to > OFF or (_open(state) & (1 << to)) == 0:
		return _refuse(state, "illegal")
	var side := int(state["turn"])
	var other := 1 - side
	var next := _copy(state)
	var mine: Array = next["pieces"][side]
	var piece := _index_of(mine, from)
	mine[piece] = to
	var kind := "enter" if from == WAITING else ("off" if to == OFF else "move")
	var events: Array = [{"type": kind, "side": side, "piece": piece, "from": from, "to": to}]
	var captured := false
	if is_shared(to):
		var theirs: Array = next["pieces"][other]
		var victim := _index_of(theirs, to)
		if victim >= 0:
			theirs[victim] = WAITING
			captured = true
			events.append({"type": "capture", "side": side, "victim": other, "piece": victim, "at": to})
	# The entry of this throw is replaced, never edited: older states keep theirs.
	var history: Array = next["history"]
	var entry := {"side": side, "throw": value, "from": from, "to": to, "capture": captured}
	if history.is_empty():
		history.append(entry)
	else:
		history[-1] = entry
	next["throw"] = -1
	if to == OFF and _all_off(mine):
		next["winner"] = side
		events.append({"type": "win", "side": side})
	elif is_rosette(to):
		events.append({"type": "rosette", "side": side, "at": to})
	else:
		next["turn"] = other
		events.append({"type": "pass", "side": side, "next": other, "reason": "moved"})
	return {"state": next, "events": events, "error": ""}


static func view(state: Dictionary) -> Dictionary:
	var pieces: Array = state["pieces"]
	var options: Dictionary = state["options"]
	return {
		"pieces": [_ints(pieces[0]), _ints(pieces[1])],
		"turn": int(state["turn"]),
		"throw": int(state["throw"]),
		"options": {"pieces": int(options["pieces"]), "safe_middle": bool(options["safe_middle"])},
	}


static func clean(state: Dictionary) -> Dictionary:
	var out := view(state)
	out["winner"] = int(state["winner"])
	out["throw_index"] = int(state["throw_index"])
	var history: Array = []
	for e: Dictionary in state["history"]:
		history.append({"side": int(e["side"]), "throw": int(e["throw"]), "from": int(e["from"]), "to": int(e["to"]), "capture": bool(e["capture"])})
	out["history"] = history
	return out


static func is_valid(state: Variant) -> bool:
	if typeof(state) != TYPE_DICTIONARY:
		return false
	var s: Dictionary = state
	var options: Variant = s.get("options")
	if typeof(options) != TYPE_DICTIONARY or typeof((options as Dictionary).get("safe_middle")) != TYPE_BOOL:
		return false
	var wanted: Variant = (options as Dictionary).get("pieces")
	if not _whole(wanted, 5, 7) or int(wanted) == 6:
		return false
	if not (_whole(s.get("turn"), 0, 1) and _whole(s.get("throw"), -1, 4) and _whole(s.get("winner"), -1, 1)
			and _whole(s.get("throw_index"), 0, MAX_THROWS)):
		return false
	var count := int(wanted)
	var pieces: Variant = s.get("pieces")
	if typeof(pieces) != TYPE_ARRAY or (pieces as Array).size() != 2:
		return false
	var masks := [0, 0]
	var waiting := [0, 0]
	var off := [0, 0]
	for side in 2:
		var list: Variant = (pieces as Array)[side]
		if typeof(list) != TYPE_ARRAY or (list as Array).size() != count:
			return false
		for p: Variant in list:
			if not _whole(p, 0, OFF):
				return false
			var pos := int(p)
			if pos == WAITING:
				waiting[side] += 1
			elif pos == OFF:
				off[side] += 1
			elif masks[side] & (1 << pos):
				return false
			else:
				masks[side] |= 1 << pos
	if masks[0] & masks[1] & SHARED_BITS:
		return false
	var winner := int(s["winner"])
	var turn := int(s["turn"])
	var pending := int(s["throw"])
	for side in 2:
		if (off[side] == count) != (winner == side):
			return false
	if winner >= 0 and (turn != winner or pending != -1):
		return false
	var history: Variant = s.get("history")
	if typeof(history) != TYPE_ARRAY or (history as Array).size() != int(s["throw_index"]):
		return false
	for e: Variant in history:
		if not _entry_ok(e):
			return false
	if pending == -1:
		return true
	# A pending throw is the last one recorded, not yet used, and something can use it.
	if pending == 0 or (history as Array).is_empty():
		return false
	var last: Dictionary = (history as Array)[-1]
	if int(last["side"]) != turn or int(last["throw"]) != pending or int(last["from"]) != -1:
		return false
	return destinations(masks[turn], waiting[turn], masks[1 - turn], pending, options["safe_middle"]) != 0


static func is_rosette(pos: int) -> bool:
	return pos == 4 or pos == 8 or pos == 14


static func is_shared(pos: int) -> bool:
	return pos >= 5 and pos <= 12


static func count_at(state: Dictionary, side: int, pos: int) -> int:
	var n := 0
	for p: Variant in state["pieces"][side]:
		if int(p) == pos:
			n += 1
	return n


static func scan(list: Array) -> Vector2i:
	var mask := 0
	var waiting := 0
	for p: Variant in list:
		var pos := int(p)
		if pos == WAITING:
			waiting += 1
		elif pos < OFF:
			mask |= 1 << pos
	return Vector2i(mask, waiting)


static func destinations(mine: int, waiting: int, theirs: int, value: int, safe_middle: bool) -> int:
	if value <= 0:
		return 0
	# Shift every piece (bit 0 stands for "one is waiting") by the throw; drop own squares.
	var open := (((mine | (1 if waiting > 0 else 0)) << value) & ~mine) & 0xFFFE
	if safe_middle and (theirs & (1 << MIDDLE)) != 0:
		open &= ~(1 << MIDDLE)
	return open


# --- inside --------------------------------------------------------------------------------

## The destinations open to the side to move with the pending throw.
static func _open(state: Dictionary) -> int:
	var side := int(state["turn"])
	var pieces: Array = state["pieces"]
	var mine := 0
	var waiting := 0
	for p: Variant in pieces[side]:
		var pos := int(p)
		if pos == WAITING:
			waiting = 1
		elif pos < OFF:
			mine |= 1 << pos
	var theirs := 0
	for p: Variant in pieces[1 - side]:
		if int(p) == MIDDLE:
			theirs = 1 << MIDDLE
	return destinations(mine, waiting, theirs, int(state["throw"]), state["options"]["safe_middle"])


static func _refuse(state: Dictionary, error: String) -> Dictionary:
	return {"state": state, "events": [], "error": error}


static func _copy(state: Dictionary) -> Dictionary:
	var pieces: Array = state["pieces"]
	return {
		"pieces": [(pieces[0] as Array).duplicate(), (pieces[1] as Array).duplicate()],
		"turn": int(state["turn"]),
		"throw": int(state["throw"]),
		"winner": int(state["winner"]),
		"throw_index": int(state["throw_index"]),
		"options": state["options"],   # never written to after new_game
		"history": (state["history"] as Array).duplicate(),
	}


static func _index_of(list: Array, pos: int) -> int:
	for i in list.size():
		if int(list[i]) == pos:
			return i
	return -1


static func _all_off(list: Array) -> bool:
	for p: Variant in list:
		if int(p) != OFF:
			return false
	return true


static func _ints(list: Array) -> Array:
	var out: Array = []
	for p: Variant in list:
		out.append(int(p))
	return out


static func _whole(v: Variant, low: int, high: int) -> bool:
	if typeof(v) == TYPE_INT:
		return v >= low and v <= high
	if typeof(v) == TYPE_FLOAT:
		return v >= low and v <= high and v == floorf(v)
	return false


static func _entry_ok(e: Variant) -> bool:
	if typeof(e) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = e
	if not (_whole(d.get("side"), 0, 1) and _whole(d.get("throw"), 0, 4) and _whole(d.get("from"), -1, 14)
			and _whole(d.get("to"), -1, OFF)) or typeof(d.get("capture")) != TYPE_BOOL:
		return false
	var from := int(d["from"])
	var to := int(d["to"])
	if from == -1 or to == -1:
		return from == -1 and to == -1 and not d["capture"]
	return to == from + int(d["throw"]) and to > from and (not d["capture"] or is_shared(to))
