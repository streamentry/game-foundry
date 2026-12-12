extends RefCounted
## Undo history kept across restarts. Saved entries are {"board", "moves"}; only
## well-formed entries that fit the loaded game are kept. Anything else is dropped.
## Optional "best_capture" and "extra_turns" are kept when they are whole numbers, and
## "turn" (the side that made the move, 0 or 1) is kept when it is 0 or 1.

const R = preload("res://scripts/rules.gd")


## Keeps the entries that pass R.valid_board and a whole-number move count in
## 0..moves, as plain ints, and at most the last `cap` of them.
static func load_entries(raw: Variant, stones: int, moves: int, cap: int) -> Array:
	var out: Array = []
	if not raw is Array:
		return out
	for e in raw:
		if not e is Dictionary:
			continue
		var b: Variant = e.get("board")
		var m: Variant = e.get("moves")
		if not R.valid_board(b, stones):
			continue
		if not ((m is int or m is float) and m == int(m) and int(m) >= 0 and int(m) <= moves):
			continue
		var board: Array = []
		for x in b:
			board.append(int(x))
		var entry := {"board": board, "moves": int(m)}
		for k in ["best_capture", "extra_turns"]:
			var v: Variant = e.get(k)
			if (v is int or v is float) and v == int(v) and int(v) >= 0 and int(v) <= 100000:
				entry[k] = int(v)
		var t: Variant = e.get("turn")
		if (t is int or t is float) and t == int(t) and (int(t) == 0 or int(t) == 1):
			entry["turn"] = int(t)
		out.append(entry)
	while out.size() > cap:
		out.pop_front()
	return out
