extends RefCounted
## Test helper: boards written as text. Tokens: "." empty, "w" water,
## and a number for a plant tier. Four rows, space separated.
const Rules = preload("res://scripts/rules.gd")


static func grid(rows: Array) -> Array:
	var out: Array = []
	for row in rows:
		for token in String(row).split(" ", false):
			out.append(_cell(token))
	return out


static func text(board: Array) -> String:
	var rows: Array = []
	for r in range(Rules.SIZE):
		var tokens: Array = []
		for c in range(Rules.SIZE):
			tokens.append(_token(board[r * Rules.SIZE + c]))
		rows.append(" ".join(PackedStringArray(tokens)))
	return " | ".join(PackedStringArray(rows))


static func state_with(board: Array, moves: int = 0, rng: int = 12345) -> Dictionary:
	var state: Dictionary = Rules.new_game(1)
	state["grid"] = board.duplicate(true)
	state["moves"] = moves
	state["rng"] = rng
	state["max_tier"] = Rules.max_plant_tier(board)
	state["won"] = Rules.max_plant_tier(board) >= Rules.WIN_TIER
	state["over"] = not Rules.has_legal_move(state)
	return state


static func _cell(token: String) -> Variant:
	if token == ".":
		return null
	if token == "w":
		return {"kind": "water", "tier": 1}
	return {"kind": "plant", "tier": int(token)}


static func _token(cell: Variant) -> String:
	if cell == null:
		return "."
	var d: Dictionary = cell
	if d["kind"] == "water":
		return "w"
	return str(int(d["tier"]))
