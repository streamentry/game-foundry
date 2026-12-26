extends RefCounted
## One puzzle being played: the position, the moves made, wrong tries, undo, hints and the
## computer's reply. Pure logic (no nodes), so tests drive it directly.
##
## In an ending (kinds "promote" and "hold") any move that keeps the result is right, and the
## computer answers from the exact table in endings.gd until the ending is over.
##
## phase: "play" (your move), "reply" (the computer's reply is waiting), "wrong" (your move
## was not the answer; undo or try again), "solved".

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/puzzles.gd")
const Endings = preload("res://scripts/endings.gd")

var puzzle: Dictionary = {}
var pos: Dictionary = {}
var step := 0
var phase := "play"
var note := ""
var last_from := -1
var last_to := -1
var hint_level := 0
var played: Array = []
var wrong_move := -1
var pending_reply := -1
var captured_sq := -1
var _undo: Array = []


func start(p: Dictionary) -> void:
	puzzle = p
	pos = P.position(p)
	step = 0
	phase = "play"
	note = ""
	last_from = -1
	last_to = -1
	hint_level = 0
	played = []
	wrong_move = -1
	pending_reply = -1
	captured_sq = -1
	_undo = []


func turn() -> int:
	return int(pos["turn"])


## The side you play: the side to move in the puzzle's first position.
func player() -> int:
	return int(P.position(puzzle)["turn"])


func total_steps() -> int:
	return P.steps(puzzle)


func is_ending() -> bool:
	return P.is_ending(puzzle)


## Diamonds already filled: moves made, or ranks the pawn has gone.
func done_steps() -> int:
	if phase == "solved":
		return total_steps()
	if puzzle.get("kind") == "promote":
		return total_steps() - Endings.ranks_left(pos if phase != "wrong" else _undo.back()["pos"])
	return step


func can_undo() -> bool:
	return not _undo.is_empty() and phase != "reply"


func legal_moves() -> PackedInt32Array:
	return R.legal_moves(pos) if phase == "play" else PackedInt32Array()


## Squares the piece on `sq` may move to (a promotion counts once).
func destinations(sq: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for m in legal_moves():
		if R.from_of(m) == sq and not R.to_of(m) in out:
			out.append(R.to_of(m))
	return out


## The legal move from `from` to `to`; a pawn that promotes becomes a queen. -1 if none.
func move_for(from: int, to: int) -> int:
	var found := -1
	if puzzle.get("kind") == "promote":
		# The queen, unless only a rook wins (a queen would leave no move: a draw).
		var rook := R.mv(from, to, R.ROOK)
		if R.is_legal(pos, rook) and Endings.value_after(pos, R.mv(from, to, R.QUEEN)) == 0 and Endings.value_after(pos, rook) == 1:
			return rook
	for m in legal_moves():
		if R.from_of(m) == from and R.to_of(m) == to:
			if R.promo_of(m) == R.QUEEN or found < 0:
				found = m
	return found


## The move the puzzle is waiting for (used by hints).
func expected_move() -> int:
	var key := P.key_move(puzzle)
	if step == 0:
		return key
	if is_ending():
		return Endings.best(pos)
	for m in R.legal_moves(pos):
		if puzzle["kind"] == "mate2" and R.is_checkmate(R.apply(pos, m)):
			return m
	if puzzle["kind"] == "fork":
		var fin := P.finish_move(puzzle)
		if fin >= 0 and R.is_legal(pos, fin):
			return fin
		return int(R.root_scores(pos, 2)[0][0])
	return key


## Plays one move of yours. Returns {"result": "illegal" | "correct" | "wrong" | "solved"}.
func play(m: int) -> Dictionary:
	if phase != "play" or not R.is_legal(pos, m):
		return {"result": "illegal"}
	_undo.append({"pos": pos, "step": step, "played": played.size(), "from": last_from, "to": last_to})
	var before := pos
	pos = R.apply(pos, m)
	last_from = R.from_of(m)
	last_to = R.to_of(m)
	captured_sq = R.to_of(m) if R.is_capture(before, m) else -1
	hint_level = 0
	note = ""
	var good := _is_answer(before, m)
	if not good:
		phase = "wrong"
		wrong_move = m
		note = _wrong_note(before, m)
		return {"result": "wrong"}
	played.append(m)
	wrong_move = -1
	step += 1
	if is_ending():
		return _after_ending_move(before, m)
	if step >= total_steps():
		phase = "solved"
		note = "Checkmate." if puzzle["kind"] != "fork" else "You won material."
		return {"result": "solved"}
	pending_reply = P.reply_move(puzzle)
	phase = "reply"
	return {"result": "correct", "reply": pending_reply}


## An ending goes on until the pawn is home, the pawn is taken, nobody can move, or the draw
## has been held long enough.
func _after_ending_move(before: Dictionary, m: int) -> Dictionary:
	if R.promo_of(m) > 0:
		return _finish("The pawn is home. You win." if R.promo_of(m) == R.QUEEN else "A rook wins; a queen would only draw.")
	if R.is_capture(before, m):
		return _finish("The pawn is gone. A draw, held.")
	if puzzle["kind"] == "hold":
		if not R.has_legal(pos):
			return _finish("Stalemate. A draw, held.")
		if step >= total_steps():
			return _finish("Held. The pawn cannot get past you.")
	pending_reply = Endings.reply(pos, _seen())
	phase = "reply"
	return {"result": "correct", "reply": pending_reply}


func _finish(text: String) -> Dictionary:
	phase = "solved"
	note = text
	return {"result": "solved"}


## Boards already reached in this try, so the computer does not go round in circles.
func _seen() -> Dictionary:
	var out := {}
	for snap in _undo:
		out[Endings.board_key(snap["pos"])] = true
	return out


## The computer's reply, applied after the player's correct move.
func apply_reply() -> void:
	if phase != "reply" or pending_reply < 0:
		return
	var m := pending_reply
	pending_reply = -1
	captured_sq = R.to_of(m) if R.is_capture(pos, m) else -1
	last_from = R.from_of(m)
	last_to = R.to_of(m)
	pos = R.apply(pos, m)
	phase = "play"
	note = ""
	if puzzle["kind"] == "hold" and not R.has_legal(pos):
		_finish("Stalemate. A draw, held.")


func _is_answer(before: Dictionary, m: int) -> bool:
	match puzzle["kind"]:
		"promote", "hold":
			return Endings.keeps(before, m)
		"mate1":
			return R.is_checkmate(R.apply(before, m))
		"mate2":
			if step == 0:
				return m == P.key_move(puzzle)
			return R.is_checkmate(R.apply(before, m))
		_:
			if step == 0:
				return m == P.key_move(puzzle)
			var scores := R.root_scores(before, 2)
			var best: int = scores[0][1]
			for s in scores:
				if s[0] == m:
					return int(s[1]) >= best
			return false


func _wrong_note(before: Dictionary, m: int) -> String:
	var after := R.apply(before, m)
	var check := R.in_check(after)
	match puzzle["kind"]:
		"promote", "hold":
			return Endings.slip(before, m)
		"mate1":
			return "Check, but the king escapes." if check else "That is not checkmate."
		"mate2":
			if step == 0:
				return "Check, but it does not force mate." if check else "That does not force mate."
			return "Check, but the king escapes." if check else "Not mate. Look again."
		_:
			if step == 0:
				return "That does not win material."
			return "That misses the win. Take the piece."


## Takes back your last move (and the reply to it), or the wrong try.
func undo() -> bool:
	if not can_undo():
		return false
	var snap: Dictionary = _undo.pop_back()
	pos = snap["pos"]
	step = snap["step"]
	while played.size() > int(snap["played"]):
		played.pop_back()
	last_from = snap["from"]
	last_to = snap["to"]
	phase = "play"
	wrong_move = -1
	pending_reply = -1
	captured_sq = -1
	note = ""
	hint_level = 0
	return true


## Shows the piece to move; a second ask shows where it goes.
func hint() -> int:
	if phase != "play":
		return 0
	hint_level = mini(hint_level + 1, 2)
	return hint_level


func hint_from() -> int:
	return R.from_of(expected_move()) if phase == "play" and hint_level >= 1 else -1


func hint_to() -> int:
	return R.to_of(expected_move()) if phase == "play" and hint_level >= 2 else -1


func why() -> String:
	if step == 0:
		return P.why(puzzle)
	if is_ending():
		return Endings.why(pos, expected_move()) if phase == "play" else ""
	if puzzle["kind"] == "fork":
		return "Take the piece the fork left hanging."
	return "Now deliver checkmate: the king has no escape."


## What the other side now does after a wrong move: {moves, text}. Nothing here changes the
## session; the board shows it and then goes back.
func refutation() -> Dictionary:
	if phase != "wrong":
		return {"moves": PackedInt32Array(), "text": ""}
	if is_ending():
		return Endings.refute(pos)
	var moves := PackedInt32Array()
	var replies := R.legal_moves(pos)
	if replies.is_empty():
		return {"moves": moves, "text": "No move left: a draw."}
	var pick := R.best_reply(pos, 2)
	if puzzle["kind"] == "mate2" and step == 0:
		for m in replies:
			if R.mating_moves(R.apply(pos, m), 1).is_empty():
				pick = m
				break
	moves.append(pick)
	return {"moves": moves, "text": "The win slips away." if puzzle["kind"] == "fork" else "The king is still safe."}


# ── saving ──────────────────────────────────────────────────────────────────
func to_dict() -> Dictionary:
	return {"id": puzzle.get("id", ""), "moves": played.duplicate(), "wrong": wrong_move}


## Rebuilds a session from a saved dictionary. Returns false for anything that does not replay.
func restore(d: Variant) -> bool:
	if not (d is Dictionary):
		return false
	var idx := P.index_of(str(d.get("id", "")))
	if idx < 0 or not (d.get("moves") is Array):
		return false
	start(P.get_puzzle(idx))
	for v in d["moves"]:
		if not (v is int or v is float):
			start(P.get_puzzle(idx))
			return false
		var res := play(int(v))
		if res["result"] == "correct":
			apply_reply()
		elif res["result"] != "solved":
			start(P.get_puzzle(idx))
			return false
	var w: Variant = d.get("wrong", -1)
	if (w is int or w is float) and int(w) >= 0 and phase == "play":
		play(int(w))
		if phase == "reply":  # a changed save: the "wrong" move was right
			apply_reply()
	return true
