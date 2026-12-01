extends RefCounted
## Pure Cutting Room rules: recipes, slides, spawns, game over and undo.
## Board is a flat Array of 16 strings (row-major, "" = empty). Every public
## function returns new data and never changes its inputs. Only ints, strings,
## bools and arrays are stored, so a state survives a JSON round trip.

const SIZE: int = 4
const CELLS: int = 16
const START_TILES: int = 2
const MASK: int = 0xFFFFFFFF
const SEED_FALLBACK: int = 0x9E3779B9
const DIRECTIONS: Array = ["left", "right", "up", "down"]
const BASE_IDS: Array = ["setup", "payoff", "hero", "flaw", "chase", "explosion", "romance", "rival", "mystery", "clue"]
## Score for a merge, indexed by the tier of the new tile.
const MERGE_SCORE: Array = [0, 0, 10, 40, 160, 640]
## Two identical base beats make a Montage; two Montages cut to black. Both score this.
const MONTAGE: String = "montage"
const MONTAGE_SCORE: int = 5

const NAMES: Dictionary = {
	"setup": "Setup", "payoff": "Payoff", "hero": "Hero", "flaw": "Flaw",
	"chase": "Chase", "explosion": "Explosion", "romance": "Romance",
	"rival": "Rival", "mystery": "Mystery", "clue": "Clue",
	"montage": "Montage",
	"plot_twist": "Plot Twist", "character_arc": "Character Arc",
	"set_piece": "Set Piece", "love_triangle": "Love Triangle", "reveal": "Reveal",
	"mind_bender": "Mind-Bender", "heartbreaker": "Heartbreaker",
	"showdown": "Showdown", "cliffhanger": "Cliffhanger",
	"cult_classic": "Cult Classic", "blockbuster": "Blockbuster",
	"masterpiece": "Masterpiece",
}

const TIERS: Dictionary = {
	"setup": 1, "payoff": 1, "hero": 1, "flaw": 1, "chase": 1,
	"explosion": 1, "romance": 1, "rival": 1, "mystery": 1, "clue": 1,
	"montage": 1,
	"plot_twist": 2, "character_arc": 2, "set_piece": 2, "love_triangle": 2, "reveal": 2,
	"mind_bender": 3, "heartbreaker": 3, "showdown": 3, "cliffhanger": 3,
	"cult_classic": 4, "blockbuster": 4,
	"masterpiece": 5,
}

## Genre tags per tile; the poster counts these across the final board.
const TAGS: Dictionary = {
	"setup": ["Drama"], "payoff": ["Drama"], "hero": ["Drama"], "flaw": ["Drama"],
	"chase": ["Action"], "explosion": ["Action"], "romance": ["Romance"],
	"rival": ["Thriller"], "mystery": ["Mystery"], "clue": ["Mystery"],
	"plot_twist": ["Mystery", "Thriller"], "character_arc": ["Drama"],
	"set_piece": ["Action"], "love_triangle": ["Romance", "Drama"], "reveal": ["Mystery"],
	"mind_bender": ["Mystery", "Thriller"], "heartbreaker": ["Romance", "Drama"],
	"showdown": ["Action", "Thriller"], "cliffhanger": ["Thriller", "Action"],
	"cult_classic": ["Drama", "Mystery"], "blockbuster": ["Action"],
	"masterpiece": ["Drama", "Romance"],
}

## Each base beat has exactly one partner, used for spawn bias and loose threads.
const PARTNER: Dictionary = {
	"setup": "payoff", "payoff": "setup", "hero": "flaw", "flaw": "hero",
	"chase": "explosion", "explosion": "chase", "romance": "rival",
	"rival": "romance", "mystery": "clue", "clue": "mystery",
}

## Recipes keyed by the alphabetically sorted pair, "a|b".
const RECIPES: Dictionary = {
	"payoff|setup": "plot_twist",
	"flaw|hero": "character_arc",
	"chase|explosion": "set_piece",
	"rival|romance": "love_triangle",
	"clue|mystery": "reveal",
	"plot_twist|reveal": "mind_bender",
	"character_arc|love_triangle": "heartbreaker",
	"character_arc|set_piece": "showdown",
	"plot_twist|set_piece": "cliffhanger",
	"heartbreaker|mind_bender": "cult_classic",
	"cliffhanger|showdown": "blockbuster",
	"blockbuster|cult_classic": "masterpiece",
}


static func is_tile(id: String) -> bool:
	return TIERS.has(id)


static func tier_of(id: String) -> int:
	return int(TIERS.get(id, 0))


static func tags_of(id: String) -> Array:
	return (TAGS.get(id, []) as Array).duplicate()


static func pair_key(a: String, b: String) -> String:
	return a + "|" + b if a <= b else b + "|" + a


## Result tile for two tiles meeting in a slide, or "" when they bump.
static func recipe(a: String, b: String) -> String:
	return str(RECIPES.get(pair_key(a, b), ""))


## What two tiles become when they meet: a recipe result, MONTAGE for two
## identical base beats, or "" when they bump. Two Montages are handled by the
## line merge itself, because they leave the board instead of making a tile.
static func combine(a: String, b: String) -> String:
	var made: String = recipe(a, b)
	if made != "":
		return made
	if a == b and BASE_IDS.has(a):
		return MONTAGE
	return ""


## Every recipe as {a, b, result}, ordered by result tier then name.
static func recipe_rows() -> Array:
	var rows: Array = []
	for key in RECIPES.keys():
		var parts: PackedStringArray = str(key).split("|")
		rows.append({"a": parts[0], "b": parts[1], "result": RECIPES[key]})
	rows.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		var tx: int = tier_of(str(x["result"]))
		var ty: int = tier_of(str(y["result"]))
		return tx < ty or (tx == ty and str(x["result"]) < str(y["result"])))
	return rows


# ---------------------------------------------------------------- randomness

static func seed_rng(seed_value: int) -> int:
	var s: int = seed_value & MASK
	return s if s != 0 else SEED_FALLBACK


## xorshift32 step. Never returns 0 for a non-zero input.
static func rng_next(rng_state: int) -> int:
	var x: int = rng_state & MASK
	x = x ^ ((x << 13) & MASK)
	x = x ^ (x >> 17)
	x = x ^ ((x << 5) & MASK)
	return x


## Uniform index in [0, n) plus the new RNG state: [index, rng].
static func draw(rng_state: int, n: int) -> Array:
	var nxt: int = rng_next(rng_state)
	return [nxt % maxi(n, 1), nxt]


# ---------------------------------------------------------------- board queries

static func empty_cells(board: Array) -> Array:
	var out: Array = []
	for i in range(CELLS):
		if str(board[i]) == "":
			out.append(i)
	return out


## Base beats on the board whose recipe partner is not on the board.
static func unpaired_bases(board: Array) -> Array:
	var out: Array = []
	for i in range(CELLS):
		var id: String = str(board[i])
		if BASE_IDS.has(id) and not board.has(PARTNER[id]):
			out.append(i)
	return out


static func loose_threads(board: Array) -> int:
	return unpaired_bases(board).size()


static func has_move(board: Array) -> bool:
	for direction in DIRECTIONS:
		if slide_board(board, str(direction))["board"] != board:
			return true
	return false


# ---------------------------------------------------------------- slides

## Leading edge first: the cells of line k for a direction.
static func _line(direction: String, k: int) -> Array:
	match direction:
		"left":
			return [k * SIZE, k * SIZE + 1, k * SIZE + 2, k * SIZE + 3]
		"right":
			return [k * SIZE + 3, k * SIZE + 2, k * SIZE + 1, k * SIZE]
		"up":
			return [k, k + SIZE, k + SIZE * 2, k + SIZE * 3]
		"down":
			return [k + SIZE * 3, k + SIZE * 2, k + SIZE, k]
	return []


## Tiles in leading-edge order. Each result tile may merge at most once.
## A cut to black removes both Montages, so the line compacts past them and the
## next tile may meet the one before them in the same move.
## made_pos lists, in order, the index in out of every entry a merge produced
## (a recipe tile or a Montage). A cut to black adds nothing to it. A cut only
## pops an unmerged lead, and recorded positions are always merged entries, so
## a recorded position never moves or goes out of range.
static func _merge_line(tiles: Array) -> Dictionary:
	var out: Array = []
	var merged: Array = []
	var made_pos: Array = []
	var gained: int = 0
	var merges: int = 0
	var montages: int = 0
	var blackouts: int = 0
	var events: Array = []
	for tile in tiles:
		var last: int = out.size() - 1
		var free: bool = last >= 0 and not bool(merged[last])
		var lead: String = str(out[last]) if free else ""
		if free and lead == MONTAGE and str(tile) == MONTAGE:
			out.pop_back()
			merged.pop_back()
			gained += MONTAGE_SCORE
			merges += 1
			blackouts += 1
			events.append({"a": lead, "b": str(tile), "result": ""})
			continue
		var made: String = combine(lead, str(tile)) if free else ""
		if made != "":
			out[last] = made
			merged[last] = true
			made_pos.append(last)
			gained += MONTAGE_SCORE if made == MONTAGE else MERGE_SCORE[tier_of(made)]
			merges += 1
			if made == MONTAGE:
				montages += 1
			events.append({"a": lead, "b": str(tile), "result": made})
		else:
			out.append(tile)
			merged.append(false)
	return {"out": out, "gained": gained, "merges": merges, "montages": montages, "blackouts": blackouts,
		"events": events, "made_pos": made_pos}


## Slide the whole board one step. Returns {board, gained, merges, montages, blackouts, made}.
## merges counts every scoring event: recipe merges, Montages made and cuts to black.
## made lists the board cell indices (ascending) that a recipe or Montage filled
## this slide. It has merges - blackouts entries; a cut to black makes no tile.
static func slide_board(board: Array, direction: String) -> Dictionary:
	var out: Array = board.duplicate()
	var gained: int = 0
	var merges: int = 0
	var montages: int = 0
	var blackouts: int = 0
	var made: Array = []
	if not DIRECTIONS.has(direction):
		return {"board": out, "gained": 0, "merges": 0, "montages": 0, "blackouts": 0, "made": []}
	for k in range(SIZE):
		var seq: Array = _line(direction, k)
		var tiles: Array = []
		for idx in seq:
			if str(board[idx]) != "":
				tiles.append(board[idx])
		var res: Dictionary = _merge_line(tiles)
		gained += int(res["gained"])
		merges += int(res["merges"])
		montages += int(res["montages"])
		blackouts += int(res["blackouts"])
		var packed: Array = res["out"]
		for j in range(SIZE):
			out[seq[j]] = packed[j] if j < packed.size() else ""
		for pos in res["made_pos"]:
			made.append(seq[int(pos)])
	made.sort()
	return {"board": out, "gained": gained, "merges": merges, "montages": montages, "blackouts": blackouts, "made": made}


## Every merge event one slide would make, in line order: [{a, b, result}].
static func _slide_events(board: Array, direction: String) -> Array:
	var events: Array = []
	for k in range(SIZE):
		var tiles: Array = []
		for idx in _line(direction, k):
			if str(board[idx]) != "":
				tiles.append(board[idx])
		events.append_array(_merge_line(tiles)["events"])
	return events


## Ranking for hint(): tier first, then a recipe over a Montage; a cut to black ranks lowest.
static func _hint_rank(result: String) -> int:
	if result == "":
		return 0
	var recipe_bonus: int = 0 if result == MONTAGE else 1
	return tier_of(result) * 2 + recipe_bonus


## The best merge a single swipe can make, as {direction, a, b, result}, or {}
## when no swipe merges anything. Pure: the board is not changed. Directions are
## tried in DIRECTIONS order and a later event only wins when strictly better.
static func hint(board: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_rank: int = -1
	for direction in DIRECTIONS:
		for event in _slide_events(board, str(direction)):
			var rank: int = _hint_rank(str(event["result"]))
			if best.is_empty() or rank > best_rank:
				best_rank = rank
				best = {"direction": str(direction), "a": str(event["a"]), "b": str(event["b"]), "result": str(event["result"])}
	return best


# ---------------------------------------------------------------- spawns

## Spawn one base beat. Half the time (when an unpaired base exists) it is the
## partner of a random unpaired base; otherwise a uniform random base beat.
static func spawn(board: Array, rng_state: int) -> Dictionary:
	var empties: Array = empty_cells(board)
	var out: Array = board.duplicate()
	if empties.is_empty():
		return {"board": out, "rng": rng_state, "tile": ""}
	var rng: int = rng_state
	var unpaired: Array = unpaired_bases(board)
	var coin: Array = draw(rng, 100)
	rng = int(coin[1])
	var tile: String = ""
	if not unpaired.is_empty() and int(coin[0]) < 50:
		var pick: Array = draw(rng, unpaired.size())
		rng = int(pick[1])
		tile = str(PARTNER[str(board[unpaired[int(pick[0])]])])
	else:
		var base: Array = draw(rng, BASE_IDS.size())
		rng = int(base[1])
		tile = str(BASE_IDS[int(base[0])])
	var slot: Array = draw(rng, empties.size())
	rng = int(slot[1])
	out[empties[int(slot[0])]] = tile
	return {"board": out, "rng": rng, "tile": tile}


# ---------------------------------------------------------------- game states

static func _snapshot(state: Dictionary) -> Dictionary:
	return {
		"board": (state["board"] as Array).duplicate(),
		"score": int(state["score"]),
		"moves": int(state["moves"]),
		"rng": int(state["rng"]),
		"over": bool(state["over"]),
	}


static func new_game(seed_value: int, options: Dictionary = {}) -> Dictionary:
	var start: int = clampi(int(options.get("start", START_TILES)), 1, 6)
	var rng: int = seed_rng(seed_value)
	var board: Array = []
	for i in range(CELLS):
		board.append("")
	for i in range(start):
		var placed: Dictionary = spawn(board, rng)
		board = placed["board"]
		rng = int(placed["rng"])
	return {
		"board": board, "score": 0, "moves": 0, "rng": rng,
		"over": not has_move(board), "history": [], "changed": false,
	}


## Apply one slide. A move that changes nothing returns an identical state
## with changed=false and spawns nothing. Otherwise the state gains one spawn,
## one history snapshot (for Undo), and game over when no move remains.
static func apply_move(state: Dictionary, direction: String) -> Dictionary:
	var unchanged: Dictionary = state.duplicate(true)
	unchanged["changed"] = false
	if bool(state["over"]) or not DIRECTIONS.has(direction):
		return unchanged
	var slid: Dictionary = slide_board(state["board"], direction)
	if slid["board"] == state["board"]:
		return unchanged
	var history: Array = (state["history"] as Array).duplicate(true)
	history.append(_snapshot(state))
	var placed: Dictionary = spawn(slid["board"], int(state["rng"]))
	var next_board: Array = placed["board"]
	return {
		"board": next_board,
		"score": int(state["score"]) + int(slid["gained"]),
		"moves": int(state["moves"]) + 1,
		"rng": int(placed["rng"]),
		"over": not has_move(next_board),
		"history": history,
		"changed": true,
	}


## Restore the snapshot before the last changing move, including the RNG.
static func undo(state: Dictionary) -> Dictionary:
	var history: Array = state["history"]
	if history.is_empty():
		var same: Dictionary = state.duplicate(true)
		same["changed"] = false
		return same
	var prev: Dictionary = (history[history.size() - 1] as Dictionary).duplicate(true)
	var older: Array = (history.slice(0, history.size() - 1) as Array).duplicate(true)
	prev["history"] = older
	prev["changed"] = true
	return prev
