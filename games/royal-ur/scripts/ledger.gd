extends RefCounted
## What the game remembers between launches, in one file, user://ur.json: settings, the game in
## progress with its seed and code, how often each throw has come up, results per computer level,
## and the days played (for the review gate). API and the shape of the data: see rules.gd.
##
## Whatever is in the file, loading gives a complete, sound dictionary. Each part that does not
## hold up falls back to its blank value; a file that is not ours at all gives blank(). A saved
## game is kept only if the rules accept its board, the code is that of its seed, and every app
## throw recorded is the one the seed gives for that place.

const Rules = preload("res://scripts/rules.gd")
const Dice = preload("res://scripts/dice.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const PATH := "user://ur.json"
const VERSION := 1
## Larger than any save of ours can be.
const MAX_BYTES := 1 << 20
## Nothing of ours nests deeper than this.
const MAX_DEPTH := 16
const MAX_COUNT := 1000000000
const DAYS_KEPT := 30


static func blank() -> Dictionary:
	return {
		"version": VERSION,
		"settings": {"sound": true, "haptics": true, "larger_text": false, "high_contrast": false,
			"reduce_motion": false, "language": "", "hit_chance": true, "coach": 0},
		"setup": {"level": 1, "hand": [false, false], "pieces": 7, "safe_middle": true},
		"game": {},
		# The game before this one, finished or abandoned: {seed, code}, so that its number can
		# still be shown ("About the dice"). {} when there was none or it used coins only.
		"previous": {},
		"counts": {"app": [_zeros(5), _zeros(5)], "hand": [_zeros(5), _zeros(5)]},
		"record": {"won": _zeros(3), "lost": _zeros(3)},
		"completed": 0,
		"days": [],
	}


# --- playing -------------------------------------------------------------------------------

## A new game with its own seed, kept in data["game"]. Save before showing the first throw.
static func start_game(data: Dictionary, level: int, hand: Array, options: Dictionary = {}, first_side: int = 0) -> Dictionary:
	var seed_value := Dice.new_seed()
	_remember(data)
	data["game"] = {
		"state": Rules.new_game(options, first_side),
		"seed": seed_value,
		"code": Dice.code(seed_value),
		"hand": [hand.size() > 0 and bool(hand[0]), hand.size() > 1 and bool(hand[1])],
		"level": clampi(level, -1, 2),
	}
	return data["game"]


static func throw_dice(data: Dictionary, hand_value: int = -1) -> Dictionary:
	var game: Dictionary = data.get("game", {})
	if game.is_empty():
		return _no_throw("no_game")
	var state: Dictionary = game["state"]
	if int(state["winner"]) >= 0:
		return _no_throw("game_over")
	if int(state["throw"]) >= 0:
		return _no_throw("throw_pending")
	var side := int(state["turn"])
	var by_hand: bool = game["hand"][side]
	var value := hand_value
	if by_hand:
		if value < 0 or value > 4:
			return _no_throw("bad_value")
	else:
		# Nobody chooses an app throw.
		if hand_value != -1:
			return _no_throw("bad_value")
		value = Dice.throw_at(int(game["seed"]), int(state["throw_index"]))
	var result := Rules.set_throw(state, value)
	if result["error"] != "":
		return _no_throw(result["error"])
	game["state"] = result["state"]
	data["counts"]["hand" if by_hand else "app"][side][value] += 1
	return {"value": value, "events": result["events"], "error": ""}


static func play(data: Dictionary, from: int, day: int = -1) -> Dictionary:
	var game: Dictionary = data.get("game", {})
	if game.is_empty():
		return {"events": [], "error": "no_game"}
	var result := Rules.move(game["state"], from)
	if result["error"] != "":
		return {"events": [], "error": result["error"]}
	game["state"] = result["state"]
	# A finished game refuses further moves, so this happens once.
	var winner := int(game["state"]["winner"])
	if winner >= 0:
		data["completed"] = int(data["completed"]) + 1
		var days: Array = data["days"]
		var today := day if day > 0 else local_day()
		if not today in days:
			days.append(today)
			days.sort()
			while days.size() > DAYS_KEPT:
				days.pop_front()
		var level := int(game["level"])
		if level >= 0:
			# The person sits on side 0.
			data["record"]["won" if winner == 0 else "lost"][level] += 1
	return {"events": result["events"], "error": ""}


static func drop_game(data: Dictionary) -> void:
	_remember(data)
	data["game"] = {}


## Keeps the number of the game that is about to be replaced. A game in which nothing was
## thrown does not push the one before it out.
static func _remember(data: Dictionary) -> void:
	var game: Dictionary = data.get("game", {})
	if game.is_empty() or (game["state"]["history"] as Array).is_empty():
		return
	var coins: Array = game["hand"]
	data["previous"] = {} if coins[0] and coins[1] else {"seed": int(game["seed"]), "code": str(game["code"])}


static func game_counts(state: Dictionary) -> Array:
	var out: Array = [_zeros(5), _zeros(5)]
	for entry: Dictionary in state["history"]:
		out[int(entry["side"])][int(entry["throw"])] += 1
	return out


static func local_day() -> int:
	return ReviewBridge.local_day_ordinal()


# --- the file ------------------------------------------------------------------------------

static func load_data(path: String = PATH) -> Dictionary:
	# The side file counts only when the swap in save_data() was cut off before its rename.
	var source := path if FileAccess.file_exists(path) else path + ".tmp"
	var file := FileAccess.open(source, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return blank()
	var bytes := file.get_buffer(file.get_length())
	file.close()
	return from_bytes(bytes)


## What a file holding these bytes loads as.
static func from_bytes(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() > MAX_BYTES or not _plain(bytes):
		return blank()
	var json := JSON.new()
	if json.parse(bytes.get_string_from_ascii()) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return blank()
	var raw: Dictionary = json.data
	if typeof(raw.get("version")) != TYPE_FLOAT or raw["version"] != VERSION:
		return blank()
	return _sound(raw)


static func save_data(data: Dictionary, path: String = PATH) -> bool:
	# The game is written as it stands: it came from the engine, and every load checks it again
	# (checking it here too would cost a hash per throw after every move).
	var rest := data.duplicate()
	rest["game"] = {}
	rest["previous"] = {}
	var out := _sound(rest)
	var last: Dictionary = data.get("previous", {})
	if last.has_all(["seed", "code"]):
		out["previous"] = {"seed": str(last["seed"]), "code": last["code"]}
	var game: Dictionary = data.get("game", {})
	if game.has_all(["state", "seed", "code", "hand", "level"]):
		# The seed as text, so that no reader of JSON can round it.
		out["game"] = {"state": game["state"], "seed": str(game["seed"]), "code": game["code"],
			"hand": game["hand"], "level": game["level"]}
	var text := JSON.stringify(out)
	var side := path + ".tmp"
	var file := FileAccess.open(side, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	# A full phone can cut a write short: keep the old file then.
	if FileAccess.get_file_as_string(side) != text:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(side))
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(side), ProjectSettings.globalize_path(path)) == OK


## Only the characters our own files use, and no deeper nesting than ours: this keeps damaged
## bytes away from the text decoder and a wall of brackets away from the parser.
static func _plain(bytes: PackedByteArray) -> bool:
	var depth := 0
	var quoted := false
	var escaped := false
	for b in bytes:
		if b >= 127 or (b < 32 and b != 9 and b != 10 and b != 13):
			return false
		if quoted:
			if escaped:
				escaped = false
			elif b == 92:       # backslash
				escaped = true
			elif b == 34:       # quote
				quoted = false
		elif b == 34:
			quoted = true
		elif b == 91 or b == 123:   # [ {
			depth += 1
			if depth > MAX_DEPTH:
				return false
		elif b == 93 or b == 125:   # ] }
			depth -= 1
	return true


## A complete data dictionary made from whatever `raw` holds that is usable.
static func _sound(raw: Dictionary) -> Dictionary:
	var out := blank()
	var settings: Dictionary = _dict(raw.get("settings"))
	for key: String in out["settings"]:
		var v: Variant = settings.get(key)
		match typeof(out["settings"][key]):
			TYPE_BOOL:
				if typeof(v) == TYPE_BOOL:
					out["settings"][key] = v
			TYPE_INT:
				if _whole(v, 0, 3):
					out["settings"][key] = int(v)
			TYPE_STRING:
				if typeof(v) == TYPE_STRING and _language(v):
					out["settings"][key] = v
	var setup: Dictionary = _dict(raw.get("setup"))
	if _whole(setup.get("level"), -1, 2):
		out["setup"]["level"] = int(setup["level"])
	if _two_bools(setup.get("hand")):
		out["setup"]["hand"] = (setup["hand"] as Array).duplicate()
	if _whole(setup.get("pieces"), 5, 7) and int(setup["pieces"]) != 6:
		out["setup"]["pieces"] = int(setup["pieces"])
	if typeof(setup.get("safe_middle")) == TYPE_BOOL:
		out["setup"]["safe_middle"] = setup["safe_middle"]
	out["game"] = _game(raw.get("game"))
	out["previous"] = _previous(raw.get("previous"))
	var counts: Dictionary = _dict(raw.get("counts"))
	for kind in ["app", "hand"]:
		var sides: Variant = counts.get(kind)
		if typeof(sides) == TYPE_ARRAY and (sides as Array).size() == 2:
			for side in 2:
				out["counts"][kind][side] = _numbers(sides[side], 5)
	var record: Dictionary = _dict(raw.get("record"))
	for key in ["won", "lost"]:
		out["record"][key] = _numbers(record.get(key), 3)
	if _whole(raw.get("completed"), 0, MAX_COUNT):
		out["completed"] = int(raw["completed"])
	var days: Variant = raw.get("days")
	if typeof(days) == TYPE_ARRAY:
		var kept: Array = []
		for day: Variant in days:
			if _whole(day, 1, MAX_COUNT) and not int(day) in kept:
				kept.append(int(day))
		kept.sort()
		out["days"] = kept.slice(maxi(0, kept.size() - DAYS_KEPT))
	return out


## The number of the game before if its code is the number's own, else {}.
static func _previous(raw: Variant) -> Dictionary:
	var last: Dictionary = _dict(raw)
	var seed_value := _seed(last.get("seed"))
	if seed_value < 0 or typeof(last.get("code")) != TYPE_STRING or last["code"] != Dice.code(seed_value):
		return {}
	return {"seed": seed_value, "code": last["code"]}


## A saved number: a number in memory, its digits in the file. -1 for anything else.
static func _seed(given: Variant) -> int:
	var seed_value := -1
	if typeof(given) == TYPE_INT:
		seed_value = given
	elif typeof(given) == TYPE_STRING and (given as String).length() <= 16 and str((given as String).to_int()) == given:
		seed_value = (given as String).to_int()
	return seed_value if seed_value >= 0 and seed_value < Dice.SEED_LIMIT else -1


## The saved game if it holds up, else {}.
static func _game(raw: Variant) -> Dictionary:
	var game: Dictionary = _dict(raw)
	if game.is_empty() or not Rules.is_valid(game.get("state")):
		return {}
	if not _two_bools(game.get("hand")) or not _whole(game.get("level"), -1, 2):
		return {}
	var seed_value := _seed(game.get("seed"))
	if seed_value < 0:
		return {}
	if typeof(game.get("code")) != TYPE_STRING or game["code"] != Dice.code(seed_value):
		return {}
	var state := Rules.clean(game["state"])
	var hand: Array = (game["hand"] as Array).duplicate()
	var history: Array = state["history"]
	for i in history.size():
		if not hand[history[i]["side"]] and history[i]["throw"] != Dice.throw_at(seed_value, i):
			return {}
	return {"state": state, "seed": seed_value, "code": game["code"], "hand": hand, "level": int(game["level"])}


# --- small things --------------------------------------------------------------------------

static func _no_throw(error: String) -> Dictionary:
	return {"value": -1, "events": [], "error": error}


static func _zeros(size: int) -> Array:
	var out: Array = []
	out.resize(size)
	out.fill(0)
	return out


static func _dict(v: Variant) -> Dictionary:
	return v if typeof(v) == TYPE_DICTIONARY else {}


static func _whole(v: Variant, low: int, high: int) -> bool:
	if typeof(v) == TYPE_INT:
		return v >= low and v <= high
	if typeof(v) == TYPE_FLOAT:
		return v >= low and v <= high and v == floorf(v)
	return false


static func _two_bools(v: Variant) -> bool:
	return typeof(v) == TYPE_ARRAY and (v as Array).size() == 2 and typeof(v[0]) == TYPE_BOOL and typeof(v[1]) == TYPE_BOOL


## `size` counts, all or nothing.
static func _numbers(v: Variant, size: int) -> Array:
	if typeof(v) != TYPE_ARRAY or (v as Array).size() != size:
		return _zeros(size)
	var out: Array = []
	for n: Variant in v:
		if not _whole(n, 0, MAX_COUNT):
			return _zeros(size)
		out.append(int(n))
	return out


## "" or a locale name such as "de", "es_MX" or "zh_Hant".
static func _language(s: String) -> bool:
	if s.length() > 12:
		return false
	for i in s.length():
		var c := s.unicode_at(i)
		if not ((c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95):
			return false
	return true
