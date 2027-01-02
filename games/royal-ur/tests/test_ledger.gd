extends SceneTree
## The saved data: a game kept and resumed, app and hand throws counted, results recorded once,
## and broken or hostile files, none of which may crash the game or slip a changed throw in.
## It writes only its own files under user://test_ledger/.
const Ledger = preload("res://scripts/ledger.gd")
const Rules = preload("res://scripts/rules.gd")
const Dice = preload("res://scripts/dice.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const DIR := "user://test_ledger"
const FILE := "user://test_ledger/ur.json"

var checks := 0
var failed := 0
var catch: Catch


class Catch extends Logger:
	var errors := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type != 1:
			errors += 1


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		if failed <= 20:
			print("FAIL: " + message)


func _initialize() -> void:
	catch = Catch.new()
	OS.add_logger(catch)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_clear()
	var sections := 0
	sections += _blank()
	sections += _start_and_resume()
	sections += _dice_and_counts()
	sections += _results()
	sections += _hostile_files()
	sections += _tampered_games()
	sections += _fuzz()
	_clear()
	expect(sections == 7, "every section ran to its end (%d of 7)" % sections)
	expect(catch.errors == 0, "the engine reported no error (%d)" % catch.errors)
	print("test_ledger: %d checks, %d failed" % [checks, failed])
	quit(1 if failed > 0 else 0)


# --- helpers ------------------------------------------------------------------------------

func _clear() -> void:
	for name in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + "/" + name))


func _write(text: String, path: String = FILE) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _write_bytes(bytes: PackedByteArray) -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


## A new game with a known seed, so that a test plays the same game every run.
func _start(data: Dictionary, level: int, hand: Array, options: Dictionary = {}, first_side: int = 0, seed_value: int = 8675309) -> Dictionary:
	var game := Ledger.start_game(data, level, hand, options, first_side)
	game["seed"] = seed_value
	game["code"] = Dice.code(seed_value)
	return game


## Plays the saved game on for `turns` throws (all of it with -1), choosing moves by `rng`.
func _play(data: Dictionary, rng: RandomNumberGenerator, turns: int, day: int = 100) -> void:
	var n := 0
	while not data["game"].is_empty() and data["game"]["state"]["winner"] < 0 and n != turns:
		n += 1
		var side: int = data["game"]["state"]["turn"]
		var by_hand: bool = data["game"]["hand"][side]
		var got := Ledger.throw_dice(data, rng.randi_range(0, 4) if by_hand else -1)
		if got["error"] != "":
			expect(false, "throw_dice: %s" % got["error"])
			return
		var moves := Rules.legal_moves(data["game"]["state"])
		if not moves.is_empty():
			var done := Ledger.play(data, moves[rng.randi_range(0, moves.size() - 1)]["from"], day)
			if done["error"] != "":
				expect(false, "play: %s" % done["error"])
				return


func _sum(list: Array) -> int:
	var n := 0
	for v: int in list:
		n += v
	return n


## Is what came out of a file something the game can stand on?
func _sound(data: Dictionary) -> bool:
	var keys := data.keys()
	keys.sort()
	var blank := Ledger.blank().keys()
	blank.sort()
	if keys != blank or data["settings"].keys().size() != Ledger.blank()["settings"].keys().size():
		return false
	for key: String in data["settings"]:
		if typeof(data["settings"][key]) != typeof(Ledger.blank()["settings"][key]):
			return false
	for kind in ["app", "hand"]:
		for side in 2:
			if data["counts"][kind][side].size() != 5:
				return false
			for v: Variant in data["counts"][kind][side]:
				if typeof(v) != TYPE_INT or v < 0:
					return false
	for key in ["won", "lost"]:
		if data["record"][key].size() != 3:
			return false
	var game: Dictionary = data["game"]
	if game.is_empty():
		return true
	if not Rules.is_valid(game["state"]) or typeof(game["seed"]) != TYPE_INT or game["code"] != Dice.code(game["seed"]):
		return false
	var history: Array = game["state"]["history"]
	for i in history.size():
		if not game["hand"][history[i]["side"]] and history[i]["throw"] != Dice.throw_at(game["seed"], i):
			return false
	return true


# --- tests --------------------------------------------------------------------------------

func _blank() -> int:
	var b := Ledger.blank()
	expect(Ledger.PATH == "user://ur.json", "the file is user://ur.json")
	expect(b["version"] == 1 and b["game"] == {} and b["completed"] == 0 and b["days"] == [], "blank")
	expect(b["settings"] == {"sound": true, "haptics": true, "larger_text": false, "high_contrast": false,
		"reduce_motion": false, "language": "", "hit_chance": true, "coach": 0}, "default settings")
	expect(b["setup"] == {"level": 1, "hand": [false, false], "pieces": 7, "safe_middle": true}, "default setup")
	expect(b["record"] == {"won": [0, 0, 0], "lost": [0, 0, 0]}, "empty record")
	expect(b["counts"]["app"] == [[0, 0, 0, 0, 0], [0, 0, 0, 0, 0]] and b["counts"]["hand"] == b["counts"]["app"], "empty counts")
	b["counts"]["app"][0][0] = 9
	expect(Ledger.blank()["counts"]["app"][0][0] == 0, "every blank is its own")
	expect(Ledger.load_data(FILE) == Ledger.blank(), "no file: blank")
	expect(Ledger.local_day() == ReviewBridge.local_day_ordinal() and Ledger.local_day() > 700000, "the review bridge's day number")
	expect(Ledger.throw_dice(Ledger.blank())["error"] == "no_game", "no game to throw in")
	expect(Ledger.play(Ledger.blank(), 0)["error"] == "no_game", "no game to move in")
	return 1


func _start_and_resume() -> int:
	var data := Ledger.blank()
	data["settings"]["larger_text"] = true
	data["settings"]["language"] = "zh_Hant"
	data["settings"]["coach"] = 2
	data["setup"] = {"level": 2, "hand": [false, true], "pieces": 5, "safe_middle": false}
	var game := Ledger.start_game(data, 2, [false, false], {"pieces": 5, "safe_middle": false}, 1)
	var seed_value: int = game["seed"]
	expect(data["game"] == game, "start_game keeps the game in the data")
	expect(seed_value >= 0 and seed_value < (1 << 53), "the seed is below 2^53")
	expect(game["code"] == Dice.code(seed_value), "the code of that seed")
	expect(game["level"] == 2 and game["hand"] == [false, false], "level and who throws how")
	expect(game["state"]["turn"] == 1 and game["state"]["throw_index"] == 0 and game["state"]["options"] == {"pieces": 5, "safe_middle": false}, "a new state with the options")
	expect(Ledger.start_game(Ledger.blank(), 0, [false, false])["seed"] != seed_value, "every game draws its own seed")
	# Saved before the first throw.
	expect(Ledger.save_data(data, FILE), "saved")
	var back := Ledger.load_data(FILE)
	expect(back == data, "what was saved is what loads: %s" % str(back))
	expect(back["game"]["seed"] == seed_value and typeof(back["game"]["seed"]) == TYPE_INT, "the seed comes back exactly")
	expect(not FileAccess.file_exists(FILE + ".tmp"), "no side file is left")
	# Seeds at the top of the range keep every digit.
	for big in [(1 << 53) - 1, (1 << 52) + 1, 0]:
		var d := Ledger.blank()
		Ledger.start_game(d, 1, [false, false])
		d["game"]["seed"] = big
		d["game"]["code"] = Dice.code(big)
		expect(Ledger.save_data(d, FILE) and Ledger.load_data(FILE)["game"]["seed"] == big, "seed %d survives" % big)
	# Resume in the middle, over and over: the same game as one played straight through.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var straight := Ledger.blank()
	_start(straight, 0, [false, false])
	var resumed := straight.duplicate(true)
	_play(straight, rng, -1)
	rng.seed = 7
	var guard := 0
	while resumed["game"]["state"]["winner"] < 0 and guard < 3000:
		guard += 1
		_play(resumed, rng, 1)
		Ledger.save_data(resumed, FILE)
		resumed = Ledger.load_data(FILE)
		if resumed["game"].is_empty():
			break
	expect(resumed == straight, "saving and loading after every turn changes nothing (%d turns)" % guard)
	expect(guard > 50, "a whole game was resumed turn by turn")
	# The side file stands in when the swap was cut short.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	_write(JSON.stringify({"version": 1, "completed": 4}), FILE + ".tmp")
	expect(Ledger.load_data(FILE)["completed"] == 4, "a finished side file is read when the file is gone")
	_clear()
	return 1


func _dice_and_counts() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var data := Ledger.blank()
	_start(data, 1, [false, true])
	var seed_value: int = data["game"]["seed"]
	var app := [0, 0, 0, 0, 0]
	var hand := [0, 0, 0, 0, 0]
	var turns := 0
	while data["game"]["state"]["winner"] < 0 and turns < 3000:
		turns += 1
		var state: Dictionary = data["game"]["state"]
		var side: int = state["turn"]
		var before := data.duplicate(true)
		if side == 0:
			# The app's dice are not chosen by anyone.
			var forced := Ledger.throw_dice(data, 4)
			expect(forced == {"value": -1, "events": [], "error": "bad_value"} and data == before, "no value can be given for the app's dice")
			var got := Ledger.throw_dice(data)
			expect(got["error"] == "" and got["value"] == Dice.throw_at(seed_value, state["throw_index"]), "app throw number %d" % state["throw_index"])
			app[got["value"]] += 1
		else:
			for bad in [-1, 5]:
				expect(Ledger.throw_dice(data, bad)["error"] == "bad_value" and data == before, "own coins need 0..4")
			var value := rng.randi_range(0, 4)
			var got := Ledger.throw_dice(data, value)
			expect(got["error"] == "" and got["value"] == value, "the number tapped is the throw")
			hand[value] += 1
		if data["game"]["state"]["throw"] >= 0:
			var kept := data.duplicate(true)
			expect(Ledger.throw_dice(data, -1 if data["game"]["state"]["turn"] == 0 else 2)["error"] == "throw_pending" and data == kept, "one throw at a time")
			expect(Ledger.play(data, 99)["error"] == "illegal" and data == kept, "an illegal move changes nothing")
			var moves := Rules.legal_moves(data["game"]["state"])
			Ledger.play(data, moves[rng.randi_range(0, moves.size() - 1)]["from"], 500)
		else:
			expect(Ledger.play(data, 0)["error"] in ["no_throw", "game_over"], "nothing to move")
	expect(data["counts"]["app"] == [app, [0, 0, 0, 0, 0]], "app throws are counted for their side")
	expect(data["counts"]["hand"] == [[0, 0, 0, 0, 0], hand], "hand throws are counted and marked")
	var history: Array = data["game"]["state"]["history"]
	expect(history.size() == turns and _sum(app) + _sum(hand) == turns, "every throw is in the history")
	expect(Ledger.game_counts(data["game"]["state"]) == [app, hand], "game_counts reads the history")
	Ledger.save_data(data, FILE)
	expect(Ledger.load_data(FILE) == data, "a finished mixed game loads")
	# The record is for ever; the next game adds to it.
	_start(data, 1, [false, false])
	_play(data, rng, 10)
	var total := 0
	for kind in ["app", "hand"]:
		for side in 2:
			total += _sum(data["counts"][kind][side])
	expect(total == turns + 10, "counts run on from game to game")
	return 1


func _results() -> int:
	var rng := RandomNumberGenerator.new()
	var data := Ledger.blank()
	var won := [0, 0, 0]
	var lost := [0, 0, 0]
	var games := 0
	for level in [0, 1, 2, 0, 1, 2, -1, -1]:
		rng.seed = 300 + games
		_start(data, level, [false, false], {"pieces": 5}, games % 2, 1000 + games)
		_play(data, rng, -1, 900 if games < 3 else 901 + games / 6)
		games += 1
		var winner: int = data["game"]["state"]["winner"]
		expect(winner >= 0, "the game ended")
		if level >= 0:
			if winner == 0:
				won[level] += 1
			else:
				lost[level] += 1
		expect(data["completed"] == games, "one finished game, counted once")
		var before := data.duplicate(true)
		expect(Ledger.throw_dice(data)["error"] == "game_over" and Ledger.play(data, 0)["error"] == "game_over" and data == before, "a finished game takes nothing more")
		Ledger.save_data(data, FILE)
		data = Ledger.load_data(FILE)
		expect(data == before, "and is not counted again after loading")
	expect(data["record"] == {"won": won, "lost": lost}, "won and lost per level, not for two people")
	expect(data["days"] == [900, 901, 902], "each day once: %s" % str(data["days"]))
	_start(data, 1, [false, false], {"pieces": 5})
	rng.seed = 1
	_play(data, rng, -1, -1)
	expect(data["days"][-1] == Ledger.local_day(), "without a day given, today")
	Ledger.drop_game(data)
	expect(data["game"] == {} and data["completed"] == games + 1, "drop_game leaves the record")
	return 1


func _hostile_files() -> int:
	var data := Ledger.blank()
	_start(data, 1, [false, false])
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	_play(data, rng, 20)
	data["completed"] = 3
	Ledger.save_data(data, FILE)
	var good := FileAccess.get_file_as_string(FILE)
	var blank := Ledger.blank()
	var texts := ["", " ", "{", "null", "[]", "3", "\"ur\"", "true", "{}", "{\"version\": 2}", "{\"version\": \"1\"}",
		"not json at all", good.left(good.length() / 2), good + "}}}}", "[".repeat(200000), "{\"a\":".repeat(100000),
		"{\"version\": 1, \"days\": " + "[".repeat(40) + "]".repeat(40) + "}"]
	for text: String in texts:
		_write(text)
		expect(Ledger.load_data(FILE) == blank, "blank from '%s...'" % text.left(30))
	for bytes: PackedByteArray in [PackedByteArray([0, 1, 2, 3]), PackedByteArray([255, 254, 123, 125]), PackedByteArray([123, 0, 125]),
			PackedByteArray([123, 34, 195, 40, 34, 125])]:
		_write_bytes(bytes)
		expect(Ledger.load_data(FILE) == blank, "blank from bytes %s" % str(bytes))
	var huge := PackedByteArray()
	huge.resize(3000000)
	huge.fill(32)
	_write_bytes(huge)
	expect(Ledger.load_data(FILE) == blank, "a file too large to be ours is not read")
	# A folder where the file should be.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(FILE))
	expect(Ledger.load_data(FILE) == blank, "a folder in its place")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	# Wrong types everywhere: each part falls back by itself.
	var wrong := {"version": 1,
		"settings": {"sound": "no", "haptics": 0, "larger_text": true, "language": "x\"; drop", "coach": 99, "hit_chance": null, "extra": 1},
		"setup": {"level": 7, "hand": [1, 0], "pieces": 6, "safe_middle": "yes"},
		"game": {"state": {"pieces": 3}, "seed": "abc", "code": 5, "hand": 1, "level": "a"},
		"counts": {"app": [[1, 2, -3, 4, 5], [1, 2, 3, 4, 5]], "hand": "none"},
		"record": {"won": [1, 2], "lost": [1, 2.5, 3]},
		"completed": -4, "days": [5, "x", -1, 5, 3, 1e300, 2.5], "unknown": {}}
	_write(JSON.stringify(wrong))
	var got := Ledger.load_data(FILE)
	expect(_sound(got), "wrong types give a sound result: %s" % str(got))
	expect(got["settings"]["sound"] == true and got["settings"]["haptics"] == true and got["settings"]["larger_text"] == true, "good settings kept, bad ones default")
	expect(got["settings"]["language"] == "" and got["settings"]["coach"] == 0 and got["settings"]["hit_chance"] == true, "bad values default")
	expect(got["setup"] == Ledger.blank()["setup"] and got["game"] == {}, "bad setup and game dropped")
	expect(got["counts"]["app"] == [[0, 0, 0, 0, 0], [1, 2, 3, 4, 5]] and got["counts"]["hand"] == Ledger.blank()["counts"]["hand"], "counts side by side")
	expect(got["record"] == Ledger.blank()["record"] and got["completed"] == 0, "bad record and count")
	expect(got["days"] == [3, 5], "good days kept, once each: %s" % str(got["days"]))
	_write("{\"version\": 1, \"completed\": 1e999, \"days\": [1e999, nan], \"counts\": 4}")
	expect(_sound(Ledger.load_data(FILE)), "infinities do not get in")
	return 1


## A good save with one thing changed in it: the game is dropped, the rest stays.
func _tampered_games() -> int:
	var data := Ledger.blank()
	_start(data, 2, [false, true])
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	_play(data, rng, 24)
	data["completed"] = 2
	data["record"]["won"][2] = 1
	# Stop with a throw waiting, if one can be had.
	var tries := 0
	while data["game"]["state"]["throw"] < 0 and tries < 50:
		tries += 1
		var side: int = data["game"]["state"]["turn"]
		Ledger.throw_dice(data, 2 if data["game"]["hand"][side] else -1)
	Ledger.save_data(data, FILE)
	var text := FileAccess.get_file_as_string(FILE)
	# An app throw and a hand throw that moved nothing, neither of them the last one: changing
	# their value leaves the board and the history in order, so only the dice check can tell.
	var app_entry := -1
	var hand_entry := -1
	var history: Array = data["game"]["state"]["history"]
	for i in history.size() - 1:
		if history[i]["side"] == 0:
			app_entry = i
		elif history[i]["from"] == -1:
			hand_entry = i
	expect(app_entry >= 0 and hand_entry >= 0, "the game has both kinds of throw to change")
	expect(Ledger.load_data(FILE) == data, "the untouched save loads")
	var edits := {
		"an app throw changed": func(g: Dictionary) -> void:
			var e: Dictionary = g["state"]["history"][app_entry]
			e["throw"] = (int(e["throw"]) + 1) % 5
			e["from"] = -1
			e["to"] = -1
			e["capture"] = false,
		"the seed changed": func(g: Dictionary) -> void: g["seed"] = str(int(g["seed"]) + 1),
		"another seed with its own code": func(g: Dictionary) -> void:
			g["seed"] = "31337"
			g["code"] = Dice.code(31337),
		"the code changed": func(g: Dictionary) -> void: g["code"] = "00000000",
		"the seed as a number": func(g: Dictionary) -> void: g["seed"] = int(g["seed"]),
		"the seed too large": func(g: Dictionary) -> void:
			g["seed"] = "9007199254740992"
			g["code"] = Dice.code(9007199254740992),
		"a seed with a sign": func(g: Dictionary) -> void: g["seed"] = "+" + g["seed"],
		"app side marked as by hand by a number": func(g: Dictionary) -> void: g["hand"] = [1, 1],
		"an impossible board": func(g: Dictionary) -> void:
			g["state"]["pieces"][0][0] = 6
			g["state"]["pieces"][1][0] = 6,
		"a throw skipped": func(g: Dictionary) -> void: g["state"]["throw_index"] = int(g["state"]["throw_index"]) + 1,
		"level 3": func(g: Dictionary) -> void: g["level"] = 3,
		"no state": func(g: Dictionary) -> void: g.erase("state"),
	}
	for name: String in edits:
		var raw: Dictionary = JSON.parse_string(text)
		edits[name].call(raw["game"])
		_write(JSON.stringify(raw))
		var got := Ledger.load_data(FILE)
		expect(got["game"] == {}, "game dropped: %s" % name)
		expect(got["completed"] == 2 and got["record"]["won"][2] == 1 and got["counts"] == data["counts"], "the rest stays: %s" % name)
	# A number tapped by hand is the player's word: any of 0..4 stands.
	if hand_entry >= 0:
		var raw: Dictionary = JSON.parse_string(text)
		var e: Dictionary = raw["game"]["state"]["history"][hand_entry]
		e["throw"] = (int(e["throw"]) + 1) % 5
		_write(JSON.stringify(raw))
		expect(not Ledger.load_data(FILE)["game"].is_empty(), "a hand throw is not checked against the seed")
	return 1


func _fuzz() -> int:
	var data := Ledger.blank()
	_start(data, 1, [false, false])
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	_play(data, rng, 30)
	Ledger.save_data(data, FILE)
	var text := FileAccess.get_file_as_string(FILE)
	var bytes := text.to_ascii_buffer()
	var unsound := 0
	# Damaged bytes; every 20th goes through a real file.
	for i in 3000:
		var copy := bytes.duplicate()
		for k in rng.randi_range(1, 4):
			var at := rng.randi_range(0, copy.size() - 1)
			match rng.randi_range(0, 2):
				0:
					copy[at] = rng.randi_range(0, 255)
				1:
					copy.remove_at(at)
				2:
					copy.insert(at, "{}[]\",:0123456789-e."[rng.randi_range(0, 19)].unicode_at(0))
		var got := Ledger.from_bytes(copy)
		if i % 20 == 0:
			_write_bytes(copy)
			if Ledger.load_data(FILE) != got:
				unsound += 1
		if not _sound(got):
			unsound += 1
	expect(unsound == 0, "3000 damaged saves each give a sound result (%d did not)" % unsound)
	# Damaged values.
	var odd: Array = [null, true, false, -1, 0, 1, 5, 15, 16, 1.5, 1e30, "", "7", [], [[]], {}, {"a": 1}]
	unsound = 0
	var kept := 0
	for i in 5000:
		var raw: Variant = JSON.parse_string(text)
		var at: Variant = raw
		for depth in rng.randi_range(0, 5):
			var keys: Array = at.keys() if typeof(at) == TYPE_DICTIONARY else range(at.size())
			if keys.is_empty():
				break
			var key: Variant = keys[rng.randi_range(0, keys.size() - 1)]
			if typeof(at[key]) in [TYPE_DICTIONARY, TYPE_ARRAY] and rng.randf() < 0.8:
				at = at[key]
			else:
				at[key] = odd[rng.randi_range(0, odd.size() - 1)]
				break
		var got := Ledger.from_bytes(JSON.stringify(raw).to_utf8_buffer())
		if not _sound(got):
			unsound += 1
		elif not got["game"].is_empty():
			kept += 1
			# A game that is kept can be played on.
			_play(got, rng, 3)
	expect(unsound == 0, "5000 altered saves each give a sound result (%d did not)" % unsound)
	expect(kept > 0, "some alterations leave the game usable (%d)" % kept)
	return 1
