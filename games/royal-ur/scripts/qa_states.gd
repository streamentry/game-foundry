extends RefCounted
## Named states for captures (tools/qa_shot.gd) and the screen tests. Every position is reached
## by playing the real engine from a fixed seed, so it is a position a player could meet.
## Nothing here is saved, and the game itself always takes its seed from the system.

const Ledger = preload("res://scripts/ledger.gd")
const Rules = preload("res://scripts/rules.gd")
const Dice = preload("res://scripts/dice.gd")
const Odds = preload("res://scripts/odds.gd")
const Hint = preload("res://scripts/hint.gd")
const AI = preload("res://scripts/ai.gd")

## Every state, in the order captures and tests visit them.
const MODES := ["coach", "coach2", "mid", "capture", "moment", "home", "settings", "language", "help", "record", "about", "own", "trail", "end", "over"]


static func enter(main: Control, mode: String) -> void:
	main.flow.saving = false
	main.flow.held = false
	if main.sheet != null:
		main.close_sheet()
	main._end_wait = -1.0
	main._review_wait = -1.0
	var data: Dictionary = main.data
	var flow = main.flow
	data["settings"]["coach"] = 3
	flow.chosen = -1
	flow.news = {}
	flow.last_hint = {}
	flow.held = true
	match mode:
		"coach":
			data["settings"]["coach"] = 0
			_start(data, 0, [false, false], 5)
		"coach2":
			data["settings"]["coach"] = 0
			_find(data, 0, [false, false], func(d: Dictionary) -> bool: return _my_move(d) and (d["game"]["state"]["history"] as Array).size() == 1)
		"mid", "home", "settings", "language", "about":
			_mid(main)
			if mode == "mid":
				var best := _riskiest(data)
				if best >= 0:
					flow.chosen = best
		"capture":
			_find(data, 1, [false, false], func(d: Dictionary) -> bool: return _my_move(d) and _capture_from(d) >= 0)
			flow.chosen = _capture_from(data)
		"moment":
			_find(data, 1, [false, false], func(d: Dictionary) -> bool: return _my_move(d) and _rosette_from(d) >= 0 and _on_board(d) >= 3)
			var from := _rosette_from(data)
			var to := from + int(data["game"]["state"]["throw"])
			flow.news = {"events": Ledger.play(data, from)["events"]}
			main.screen.board.settle()
			main.screen.board.open_rosette(0, to, false)
		"help":
			_mid(main)
			flow.last_hint = Hint.for_state(data["game"]["state"])
		"record":
			for n in 3:
				_start(data, n, [false, false], 40 + n)
				_run(data, 600, Callable())
			_mid(main)
		"trail":
			_find(data, 1, [false, false], func(d: Dictionary) -> bool:
				var history: Array = d["game"]["state"]["history"]
				return int(d["game"]["state"]["turn"]) == 0 and int(d["game"]["state"]["throw"]) < 0 and history.size() > 8 \
					and int(history[-1]["side"]) == 1 and int(history[-1]["from"]) >= 0 and _on_board(d) >= 4)
		"own":
			_find(data, 1, [true, true], func(d: Dictionary) -> bool:
				return int(d["game"]["state"]["turn"]) == 0 and int(d["game"]["state"]["throw"]) < 0 and _on_board(d) >= 2)
		"end", "over":
			# A seed with which the person (side 0) wins.
			_start(data, 1, [false, false], WON)
			_run(data, 2000, Callable())
	flow.changed.emit()
	main.screen.dice.clear()
	main.screen.render()
	match mode:
		"home", "settings", "language", "help", "record", "about", "end":
			main.open_sheet(mode)
	# The computer stays still so that the picture holds.
	flow.held = true


## Seeds of captures: as long as a real one, so that the layout is judged with its length.
const SEEDS := 4862093175520000
## The seed, after SEEDS, of the finished game shown: the person wins it.
const WON := 5


static func _start(data: Dictionary, level: int, coins: Array, number: int, options: Dictionary = {}) -> void:
	var seed_value := SEEDS + number
	Ledger.start_game(data, level, coins, options, 0)
	data["game"]["seed"] = seed_value
	data["game"]["code"] = Dice.code(seed_value)


## Plays on with the computer's head for both sides until `until` says stop or the game ends.
static func _run(data: Dictionary, limit: int, until: Callable) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(data["game"]["seed"]) + 977
	for i in limit:
		var state: Dictionary = data["game"]["state"]
		if int(state["winner"]) >= 0:
			return false
		if until.is_valid() and until.call(data):
			return true
		if int(state["throw"]) < 0:
			var coins: bool = data["game"]["hand"][int(state["turn"])]
			var tapped := -1
			if coins:
				tapped = rng.randi() % 2 + rng.randi() % 2 + rng.randi() % 2 + rng.randi() % 2
			Ledger.throw_dice(data, tapped)
		else:
			var from: int = AI.choose(Rules.view(state), 1)
			Ledger.play(data, from)
	return false


## Tries seed after seed until a game reaches a position `until` accepts.
static func _find(data: Dictionary, level: int, coins: Array, until: Callable) -> void:
	for seed_value in range(3, 400):
		_start(data, level, coins, seed_value)
		if _run(data, 160, until):
			return


static func _my_move(d: Dictionary) -> bool:
	var state: Dictionary = d["game"]["state"]
	return int(state["turn"]) == 0 and int(state["throw"]) > 0


static func _on_board(d: Dictionary) -> int:
	var n := 0
	for row: Array in d["game"]["state"]["pieces"]:
		for p in row:
			if int(p) >= 1 and int(p) <= 14:
				n += 1
	return n


static func _capture_from(d: Dictionary) -> int:
	var state: Dictionary = d["game"]["state"]
	for m: Dictionary in Rules.legal_moves(state):
		var to := int(m["to"])
		if Rules.is_shared(to) and Rules.count_at(state, 1, to) > 0:
			return int(m["from"])
	return -1


static func _rosette_from(d: Dictionary) -> int:
	var state: Dictionary = d["game"]["state"]
	for m: Dictionary in Rules.legal_moves(state):
		if Rules.is_rosette(int(m["to"])):
			return int(m["from"])
	return -1


## The legal move whose destination is most likely to be hit, or -1.
static func _riskiest(d: Dictionary) -> int:
	var state: Dictionary = d["game"]["state"]
	var best := -1
	var worst := 0
	for m: Dictionary in Rules.legal_moves(state):
		var risk := Odds.after(state, int(m["from"]))
		if risk > worst and int(m["to"]) <= 14 and int(m["from"]) > 0:
			worst = risk
			best = int(m["from"])
	return best


## A game in the middle: the person to move, pieces of both sides out, and a move that can be
## hit afterwards.
static func _mid(main: Control) -> void:
	_find(main.data, 1, [false, false], func(d: Dictionary) -> bool:
		if not _my_move(d) or _on_board(d) < 5 or _riskiest(d) < 0:
			return false
		var state: Dictionary = d["game"]["state"]
		var off := 0
		for row: Array in state["pieces"]:
			off += row.count(Rules.OFF) + row.count(float(Rules.OFF))
		return off >= 2 and Rules.legal_moves(state).size() >= 2)
