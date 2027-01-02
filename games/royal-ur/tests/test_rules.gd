extends SceneTree
## The rules: every rule on a set board, then 100,000 random games to the end (25,000 of seven
## pieces, 75,000 of five; safe middle on and off; either side first), each step checked
## for invariants and against a referee written here from the rules text, on named squares
## instead of the engine's bit masks. The games are shared out over copies of this script run as
## worker processes (one per processor), because GDScript threads hardly speed them up. A worker
## claims the next chunk of games by making a folder for it (only one can), so the fast
## processors take more of them.
const Rules = preload("res://scripts/rules.gd")

const GAMES := 100000
const CHUNKS := 400
## A game that has not ended after this many throws counts as one that never ends.
const THROW_LIMIT := 3000
## Seconds after which workers that have not finished are given up.
const WORKER_LIMIT_S := 600
## Referee squares: 0..5 side 0's own (path 1,2,3,4,13,14), 6..11 side 1's, 12..19 shared (path 5..12).

var checks := 0
var failed := 0
var catch: Catch
var totals := {}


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
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0] == "worker":
		_work(int(args[1]), args[2])
		return
	var sections := 0
	sections += _new_game()
	sections += _throwing()
	sections += _moving()
	sections += _capturing()
	sections += _rosettes()
	sections += _bearing_off()
	sections += _view_and_json()
	sections += _validity()
	sections += _random_games()
	expect(sections == 9, "every section ran to its end (%d of 9)" % sections)
	expect(catch.errors == 0, "the engine reported no error (%d)" % catch.errors)
	print("test_rules: %d checks, %d failed" % [checks, failed])
	quit(1 if failed > 0 else 0)


# --- helpers ------------------------------------------------------------------------------

## A state with the given positions; pieces not listed are waiting.
func board(a: Array, b: Array, turn: int = 0, options: Dictionary = {}) -> Dictionary:
	var s := Rules.new_game(options, turn)
	var n := int(s["options"]["pieces"])
	for side in 2:
		var given: Array = a if side == 0 else b
		var list: Array = []
		for i in n:
			list.append(given[i] if i < given.size() else 0)
		s["pieces"][side] = list
	return s


func thrown(s: Dictionary, value: int) -> Dictionary:
	return Rules.set_throw(s, value)["state"]


func froms(s: Dictionary) -> Array:
	return Rules.legal_moves(s).map(func(m: Dictionary) -> int: return int(m["from"]))


func kinds(events: Array) -> Array:
	return events.map(func(e: Dictionary) -> String: return str(e["type"]))


func same(a: Variant, b: Variant) -> bool:
	return JSON.stringify(a, "", true) == JSON.stringify(b, "", true)


# --- one rule at a time -------------------------------------------------------------------

func _new_game() -> int:
	var s := Rules.new_game()
	expect(same(s["pieces"], [[0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0]]), "seven waiting pieces a side")
	expect(s["turn"] == 0 and s["throw"] == -1 and s["winner"] == -1 and s["throw_index"] == 0, "side 0 to throw, no winner")
	expect(same(s["options"], {"pieces": 7, "safe_middle": true}), "seven pieces and a safe middle by default")
	expect(s["history"] == [], "no history")
	expect(Rules.is_valid(s), "a new game is valid")
	var t := Rules.new_game({"pieces": 5, "safe_middle": false}, 1)
	expect(t["pieces"][0].size() == 5 and t["pieces"][1].size() == 5 and t["turn"] == 1, "five pieces, side 1 first")
	expect(t["options"]["safe_middle"] == false and Rules.is_valid(t), "the switch is kept")
	expect(Rules.legal_moves(s) == [], "no move before a throw")
	expect(Rules.WEIGHTS == [1, 4, 6, 4, 1], "the weights of the four dice")
	expect(Rules.is_rosette(4) and Rules.is_rosette(8) and Rules.is_rosette(14), "rosettes at 4, 8, 14")
	for p in [0, 1, 2, 3, 5, 6, 7, 9, 10, 11, 12, 13, 15]:
		expect(not Rules.is_rosette(p), "%d is no rosette" % p)
	for p in 16:
		expect(Rules.is_shared(p) == (p >= 5 and p <= 12), "shared squares are 5..12 (%d)" % p)
	return 1


func _throwing() -> int:
	var s := Rules.new_game()
	var before := s.duplicate(true)
	var r := Rules.set_throw(s, 2)
	expect(r["error"] == "" and r["events"] == [], "a throw with a move gives no event")
	expect(same(s, before), "the state passed in is not changed")
	var t: Dictionary = r["state"]
	expect(t["throw"] == 2 and t["turn"] == 0 and t["throw_index"] == 1, "the throw is pending")
	expect(same(t["history"], [{"side": 0, "throw": 2, "from": -1, "to": -1, "capture": false}]), "the throw is recorded")
	var twice := Rules.set_throw(t, 3)
	expect(twice["error"] == "throw_pending" and twice["events"] == [] and same(twice["state"], t), "no second throw while one is pending")
	for bad in [-1, 5, 100]:
		var b := Rules.set_throw(s, bad)
		expect(b["error"] == "bad_value" and same(b["state"], before) and b["events"] == [], "a throw of %d is refused" % bad)
	# A throw of zero passes.
	var z := Rules.set_throw(s, 0)
	expect(z["error"] == "" and kinds(z["events"]) == ["pass"], "zero passes")
	expect(z["events"][0] == {"type": "pass", "side": 0, "next": 1, "reason": "zero"}, "the pass says why")
	expect(z["state"]["turn"] == 1 and z["state"]["throw"] == -1 and z["state"]["throw_index"] == 1, "the other side throws next")
	expect(same(z["state"]["history"], [{"side": 0, "throw": 0, "from": -1, "to": -1, "capture": false}]), "a passed throw is recorded")
	# No legal move passes: both pieces would overshoot.
	var blocked := board([15, 15, 15, 13, 14], [], 0, {"pieces": 5})
	var p := Rules.set_throw(blocked, 3)
	expect(p["error"] == "" and p["events"] == [{"type": "pass", "side": 0, "next": 1, "reason": "blocked"}], "nothing can move: passed")
	expect(p["state"]["turn"] == 1 and p["state"]["throw"] == -1, "after a blocked throw the other side throws")
	# The only way on is a safe middle rosette held by the other side.
	var held := board([15, 15, 15, 15, 7], [8], 0, {"pieces": 5})
	expect(kinds(Rules.set_throw(held, 1)["events"]) == ["pass"], "a safe middle rosette blocks")
	var open := board([15, 15, 15, 15, 7], [8], 0, {"pieces": 5, "safe_middle": false})
	expect(Rules.set_throw(open, 1)["events"] == [] and froms(thrown(open, 1)) == [7], "without the switch it can be taken")
	return 1


func _moving() -> int:
	# Entering: one move for all waiting pieces, to the square equal to the throw.
	for value in [1, 2, 3, 4]:
		var s := thrown(Rules.new_game(), value)
		expect(same(Rules.legal_moves(s), [{"from": 0, "to": value}]), "entering with %d" % value)
	var s := thrown(Rules.new_game(), 3)
	var before := s.duplicate(true)
	var r := Rules.move(s, 0)
	expect(r["error"] == "" and same(s, before), "a move does not change the state passed in")
	var t: Dictionary = r["state"]
	expect(same(t["pieces"][0], [3, 0, 0, 0, 0, 0, 0]) and t["turn"] == 1 and t["throw"] == -1, "entered to 3, turn passed")
	expect(r["events"] == [{"type": "enter", "side": 0, "piece": 0, "from": 0, "to": 3},
		{"type": "pass", "side": 0, "next": 1, "reason": "moved"}], "enter, then the turn passes")
	expect(same(t["history"], [{"side": 0, "throw": 3, "from": 0, "to": 3, "capture": false}]), "the move is recorded")
	# Moving forward by exactly the throw, and the order of the moves.
	var m := thrown(board([2, 6], []), 3)
	expect(same(Rules.legal_moves(m), [{"from": 0, "to": 3}, {"from": 2, "to": 5}, {"from": 6, "to": 9}]), "every piece by the throw, sorted by from")
	var moved := Rules.move(m, 2)
	expect(moved["events"][0] == {"type": "move", "side": 0, "piece": 0, "from": 2, "to": 5}, "a move event")
	expect(same(moved["state"]["pieces"][0], [5, 6, 0, 0, 0, 0, 0]), "the piece moved, the others stayed")
	# No landing on an own piece, also not when entering.
	expect(froms(thrown(board([3, 5], []), 2)) == [0, 5], "3 cannot land on the own piece on 5")
	expect(froms(thrown(board([2], []), 2)) == [2], "cannot enter onto an own piece")
	# Refusals change nothing.
	var pending := thrown(board([3, 5], []), 2)
	var copy := pending.duplicate(true)
	for bad in [3, 1, 15, -1, 16, 99]:
		var x := Rules.move(pending, bad)
		expect(x["error"] == "illegal" and x["events"] == [] and same(x["state"], copy), "from %d is refused" % bad)
	var none_waiting := thrown(board([6, 15, 15, 15, 15], [], 0, {"pieces": 5}), 2)
	expect(Rules.move(none_waiting, 0)["error"] == "illegal", "no piece waits, none can enter")
	var early := Rules.move(Rules.new_game(), 0)
	expect(early["error"] == "no_throw" and early["events"] == [], "no move without a throw")
	expect(Rules.count_at(board([3, 5], []), 0, 0) == 5 and Rules.count_at(board([3, 5], []), 0, 5) == 1, "count_at")
	return 1


func _capturing() -> int:
	var s := thrown(board([5], [9, 7]), 2)
	var r := Rules.move(s, 5)
	var t: Dictionary = r["state"]
	expect(same(t["pieces"][1], [9, 0, 0, 0, 0, 0, 0]) and same(t["pieces"][0], [7, 0, 0, 0, 0, 0, 0]), "the piece on 7 goes back to waiting")
	expect(r["events"][1] == {"type": "capture", "side": 0, "victim": 1, "piece": 1, "at": 7}, "the capture event names the piece")
	expect(kinds(r["events"]) == ["move", "capture", "pass"] and t["turn"] == 1, "then the turn passes")
	expect(t["history"][-1]["capture"] == true, "the capture is recorded")
	# Every shared square except the safe middle.
	for pos in range(5, 13):
		var from := pos - 4
		var hit := thrown(board([from], [pos], 0, {"safe_middle": false}), 4)
		var done := Rules.move(hit, from)
		expect(done["error"] == "" and done["state"]["pieces"][1][0] == 0, "capture on %d" % pos)
	# Own squares are two different squares: the same path number does not meet.
	for pos in [1, 2, 3, 4, 13, 14]:
		var from: int = pos - 1
		var a := board([from] if from > 0 else [], [pos])
		var moved := Rules.move(thrown(a, 1), from)
		expect(moved["error"] == "" and moved["state"]["pieces"][1][0] == pos and not ("capture" in kinds(moved["events"])), "no capture on own square %d" % pos)
	# The safe middle rosette.
	var safe := thrown(board([6], [8]), 2)
	expect(not (6 in froms(safe)), "the piece on the middle rosette cannot be landed on")
	expect(Rules.move(safe, 6)["error"] == "illegal", "and the move is refused")
	var open := thrown(board([6], [8], 0, {"safe_middle": false}), 2)
	var taken := Rules.move(open, 6)
	expect(kinds(taken["events"]) == ["move", "capture", "rosette"] and taken["state"]["turn"] == 0, "with the switch off it is captured, and the rosette gives another throw")
	# Side 1 captures the same way.
	var one := thrown(board([10], [9], 1), 1)
	var back := Rules.move(one, 9)
	expect(back["state"]["pieces"][0][0] == 0 and back["events"][1]["victim"] == 0, "side 1 captures")
	return 1


func _rosettes() -> int:
	for pair in [[0, 4, 4], [5, 3, 8], [12, 2, 14], [2, 2, 4]]:
		var from: int = pair[0]
		var s := thrown(board([from] if from > 0 else [], []), pair[1])
		var r := Rules.move(s, from)
		var t: Dictionary = r["state"]
		expect(r["error"] == "" and t["turn"] == 0 and t["throw"] == -1, "rosette %d: the same side throws again" % pair[2])
		expect(r["events"][-1] == {"type": "rosette", "side": 0, "at": pair[2]}, "the rosette event at %d" % pair[2])
		expect(not ("pass" in kinds(r["events"])), "no pass on a rosette")
		var again := Rules.set_throw(t, 1)
		expect(again["error"] == "" and again["state"]["throw"] == 1 and again["state"]["turn"] == 0, "the extra throw is accepted")
		expect(again["state"]["throw_index"] == 2, "and counted")
	return 1


func _bearing_off() -> int:
	for pair in [[14, 1], [13, 2], [12, 3], [11, 4]]:
		var s := thrown(board([pair[0]], []), pair[1])
		expect(pair[0] in froms(s), "%d bears off with %d" % [pair[0], pair[1]])
		var r := Rules.move(s, pair[0])
		expect(r["state"]["pieces"][0][0] == 15, "borne off")
		expect(r["events"][0] == {"type": "off", "side": 0, "piece": 0, "from": pair[0], "to": 15}, "the off event")
		expect(kinds(r["events"]) == ["off", "pass"] and r["state"]["winner"] == -1, "not yet a win")
	for pair in [[14, 2], [14, 4], [13, 3], [12, 4]]:
		expect(not (pair[0] in froms(thrown(board([pair[0]], []), pair[1]))), "%d cannot bear off with %d" % [pair[0], pair[1]])
	# Several pieces may be off together.
	var two := thrown(board([15, 14], []), 1)
	expect(Rules.move(two, 14)["error"] == "", "a second piece goes off")
	# The last piece off wins.
	var last := thrown(board([15, 15, 15, 15, 13], [12], 0, {"pieces": 5}), 2)
	var r := Rules.move(last, 13)
	var t: Dictionary = r["state"]
	expect(kinds(r["events"]) == ["off", "win"] and r["events"][1] == {"type": "win", "side": 0}, "off, then win")
	expect(t["winner"] == 0 and t["turn"] == 0 and t["throw"] == -1, "the game is over")
	expect(Rules.is_valid(t), "the finished board is valid")
	var x := Rules.set_throw(t, 1)
	expect(x["error"] == "game_over" and same(x["state"], t), "no throw after the end")
	var y := Rules.move(t, 0)
	expect(y["error"] == "game_over" and same(y["state"], t), "no move after the end")
	expect(Rules.legal_moves(t) == [], "no legal move after the end")
	return 1


func _view_and_json() -> int:
	var s := thrown(board([2, 9], [7]), 3)
	s["seed"] = 123
	var v := Rules.view(s)
	var keys := v.keys()
	keys.sort()
	expect(keys == ["options", "pieces", "throw", "turn"], "a view holds the board, turn, throw and options only: %s" % str(keys))
	expect(same(v["pieces"], s["pieces"]) and v["turn"] == 0 and v["throw"] == 3 and same(v["options"], s["options"]), "the view matches")
	v["pieces"][0][0] = 12
	v["options"]["safe_middle"] = false
	expect(s["pieces"][0][0] == 2 and s["options"]["safe_middle"] == true, "the view is a copy")
	expect(same(Rules.legal_moves(Rules.view(s)), Rules.legal_moves(s)), "legal_moves reads a view too")
	# Through JSON and back: numbers come as floats.
	s.erase("seed")
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(s))
	expect(Rules.is_valid(parsed), "a saved state is valid")
	var clean := Rules.clean(parsed)
	expect(clean == s, "clean() gives the same state with ints")
	expect(typeof(clean["pieces"][0][0]) == TYPE_INT and typeof(clean["history"][0]["throw"]) == TYPE_INT, "ints again")
	expect(same(Rules.legal_moves(parsed), Rules.legal_moves(s)), "legal moves from a parsed state")
	var a := Rules.move(parsed, 2)
	var b := Rules.move(s, 2)
	expect(a["error"] == "" and Rules.clean(a["state"]) == b["state"] and a["events"] == b["events"], "a move from a parsed state")
	var w := Rules.set_throw(JSON.parse_string(JSON.stringify(b["state"])), 2)
	expect(w["error"] == "" and w["state"]["throw_index"] == 2, "a throw on a parsed state")
	return 1


func _validity() -> int:
	var good := thrown(board([2, 9], [7, 3]), 3)
	expect(Rules.is_valid(good), "a good state")
	var bad: Array = []
	var change := func(name: String, edit: Callable) -> void:
		var s := good.duplicate(true)
		edit.call(s)
		bad.append([name, s])
	change.call("two own pieces on one square", func(s: Dictionary) -> void: s["pieces"][0][1] = 2)
	change.call("both sides on a shared square", func(s: Dictionary) -> void: s["pieces"][1][0] = 9)
	change.call("too few pieces", func(s: Dictionary) -> void: s["pieces"][0].pop_back())
	change.call("too many pieces", func(s: Dictionary) -> void: s["pieces"][1].append(0))
	change.call("pieces not matching the option", func(s: Dictionary) -> void: s["options"]["pieces"] = 5)
	change.call("six pieces", func(s: Dictionary) -> void:
		s["options"]["pieces"] = 6
		s["pieces"] = [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]])
	change.call("position 16", func(s: Dictionary) -> void: s["pieces"][0][2] = 16)
	change.call("position -1", func(s: Dictionary) -> void: s["pieces"][0][2] = -1)
	change.call("half a position", func(s: Dictionary) -> void: s["pieces"][0][2] = 1.5)
	change.call("a word for a position", func(s: Dictionary) -> void: s["pieces"][0][2] = "3")
	change.call("one side only", func(s: Dictionary) -> void: s["pieces"] = [s["pieces"][0]])
	change.call("pieces not a list", func(s: Dictionary) -> void: s["pieces"] = 7)
	change.call("a side not a list", func(s: Dictionary) -> void: s["pieces"][1] = {})
	change.call("turn 2", func(s: Dictionary) -> void: s["turn"] = 2)
	change.call("turn missing", func(s: Dictionary) -> void: s.erase("turn"))
	change.call("throw 5", func(s: Dictionary) -> void: s["throw"] = 5)
	change.call("throw 0 pending", func(s: Dictionary) -> void:
		s["throw"] = 0
		s["history"][-1]["throw"] = 0)
	change.call("pending throw not in the history", func(s: Dictionary) -> void: s["throw"] = 2)
	change.call("winner 2", func(s: Dictionary) -> void: s["winner"] = 2)
	change.call("a winner with pieces left", func(s: Dictionary) -> void:
		s["winner"] = 0
		s["throw"] = -1)
	change.call("all off but no winner", func(s: Dictionary) -> void:
		s["pieces"][0] = [15, 15, 15, 15, 15, 15, 15]
		s["throw"] = -1)
	change.call("a winner who is still to throw or move", func(s: Dictionary) -> void:
		s["pieces"][1] = [15, 15, 15, 15, 15, 15, 15]
		s["winner"] = 1
		s["turn"] = 1)
	change.call("a pending throw nothing can use", func(s: Dictionary) -> void:
		s["pieces"][0] = [15, 15, 15, 15, 15, 14, 13])
	change.call("throw_index below zero", func(s: Dictionary) -> void: s["throw_index"] = -1)
	change.call("throw_index not the history", func(s: Dictionary) -> void: s["throw_index"] = 9)
	change.call("options missing", func(s: Dictionary) -> void: s.erase("options"))
	change.call("safe_middle a number", func(s: Dictionary) -> void: s["options"]["safe_middle"] = 1)
	change.call("history not a list", func(s: Dictionary) -> void: s["history"] = "no")
	change.call("history entry not a dictionary", func(s: Dictionary) -> void: s["history"] = [3])
	change.call("history side 2", func(s: Dictionary) -> void: s["history"][0]["side"] = 2)
	change.call("history throw 7", func(s: Dictionary) -> void: s["history"][0]["throw"] = 7)
	change.call("history to 16", func(s: Dictionary) -> void:
		s["history"][0]["from"] = 13
		s["history"][0]["to"] = 16)
	change.call("history entry without from", func(s: Dictionary) -> void: s["history"][0].erase("from"))
	change.call("history capture a number", func(s: Dictionary) -> void: s["history"][0]["capture"] = 1)
	for pair: Array in bad:
		expect(not Rules.is_valid(pair[1]), "rejected: %s" % pair[0])
	for junk: Variant in [null, 3, "state", [], {}, {"pieces": []}, true, 2.5]:
		expect(not Rules.is_valid(junk), "rejected: %s" % str(junk))
	expect(Rules.is_valid(board([15, 15, 7], [7.0 - 1.0])), "borne off pieces may share 15")
	expect(Rules.is_valid(board([2, 13], [2, 13])), "the same own-square number on both sides is two squares")
	return 1


# --- 100,000 random games against a referee -----------------------------------------------

class Referee:
	## Square of side * 15 + path position, worked out once from the shape of the board.
	var table := PackedInt32Array()
	var squares := PackedInt32Array()
	var waiting := [0, 0]
	var off := [0, 0]
	var turn := 0
	var winner := -1
	var count := 7
	var safe := true

	func _init(n: int, safe_middle: bool, first: int) -> void:
		table.resize(30)
		for side in 2:
			for pos in range(1, 15):
				table[side * 15 + pos] = 12 + (pos - 5) if pos >= 5 and pos <= 12 else side * 6 + (pos - 1 if pos <= 4 else pos - 9)
		squares.resize(20)
		squares.fill(-1)
		waiting = [n, n]
		count = n
		safe = safe_middle
		turn = first

	## The path positions (0 = from waiting) that may move `value` squares.
	func origins(value: int) -> Array:
		var out: Array = []
		if value == 0 or winner >= 0:
			return out
		var mine := turn * 15
		for from in 16 - value:
			if from == 0:
				if waiting[turn] == 0:
					continue
			elif squares[table[mine + from]] != turn:
				continue
			var to := from + value
			if to < 15:
				var there := squares[table[mine + to]]
				if there == turn:
					continue
				# The safe middle rosette is the fourth shared square, number 15.
				if there == 1 - turn and safe and table[mine + to] == 15:
					continue
			out.append(from)
		return out

	## Carries a move out; returns [captured, off, rosette].
	func play(from: int, value: int) -> Array:
		var captured := false
		var went_off := false
		var rosette := false
		var to := from + value
		if from == 0:
			waiting[turn] -= 1
		else:
			squares[table[turn * 15 + from]] = -1
		if to == 15:
			off[turn] += 1
			went_off = true
		else:
			var s := table[turn * 15 + to]
			if squares[s] == 1 - turn:
				waiting[1 - turn] += 1
				captured = true
			squares[s] = turn
			# The board's rosettes: each side's 4th and 14th square and the middle one.
			rosette = to == 4 or to == 8 or to == 14
		if off[turn] == count:
			winner = turn
		elif not rosette:
			turn = 1 - turn
		return [captured, went_off, rosette]

	## Is the engine's state this same game? "" or what differs.
	func differs(state: Dictionary, work: PackedInt32Array) -> String:
		work.fill(-1)
		var pieces: Array = state["pieces"]
		for side in 2:
			var list: Array = pieces[side]
			if list.size() != count:
				return "side %d has %d pieces" % [side, list.size()]
			var w := 0
			var o := 0
			var base := side * 15
			for p: int in list:
				if p == 0:
					w += 1
				elif p == 15:
					o += 1
				elif p < 0 or p > 15:
					return "a piece on %d" % p
				else:
					var s := table[base + p]
					if work[s] != -1:
						return "two pieces on square %d" % s
					work[s] = side
			if w != waiting[side] or o != off[side]:
				return "waiting or off counts of side %d" % side
		if work != squares:
			return "the board"
		if state["turn"] != turn:
			return "the turn"
		if state["winner"] != winner:
			return "the winner"
		return ""


func _random_chunk(chunk: int) -> void:
	var per := GAMES / CHUNKS
	var tally := {"games": 0, "throws": 0, "moves": 0, "captures": 0, "rosettes": 0, "passes": 0, "off": 0,
		"wins0": 0, "longest": 0, "checks": 0}
	var problems: Array = []
	var work := PackedInt32Array()
	work.resize(20)
	var rng := RandomNumberGenerator.new()
	for game in range(chunk * per, (chunk + 1) * per):
		rng.seed = 0x5552 + game * 7919
		# One game in four with seven pieces (the five-piece games are shorter); the safe middle
		# and who starts take turns. In half of the games the leading piece is favoured, which
		# reaches more bear-off positions.
		var n := 7 if (game & 3) == 0 else 5
		var safe := (game & 4) == 0
		var first := (game >> 3) & 1
		var lead := (game & 16) != 0
		var state := Rules.new_game({"pieces": n, "safe_middle": safe}, first)
		var ref := Referee.new(n, safe, first)
		var roundtrip := game % 2000 == 0
		var throws := 0
		while state["winner"] < 0 and throws < THROW_LIMIT:
			# Four two-sided dice.
			var bits := rng.randi()
			var value := (bits & 1) + ((bits >> 1) & 1) + ((bits >> 2) & 1) + ((bits >> 3) & 1)
			var side: int = state["turn"]
			var r := Rules.set_throw(state, value)
			throws += 1
			state = r["state"]
			var legal := ref.origins(value)
			var events: Array = r["events"]
			tally["checks"] += 4
			if r["error"] != "":
				problems.append("game %d: throw refused: %s" % [game, r["error"]])
				break
			if state["throw_index"] != throws or state["history"].size() != throws:
				problems.append("game %d: throw_index" % game)
			if legal.is_empty():
				tally["passes"] += 1
				ref.turn = 1 - ref.turn
				if events.size() != 1 or events[0]["type"] != "pass" or events[0]["reason"] != ("zero" if value == 0 else "blocked") \
						or state["throw"] != -1 or state["turn"] == side:
					problems.append("game %d throw %d: nothing can move, so the turn passes" % [game, throws])
					break
			else:
				var moves := Rules.legal_moves(state)
				var got: Array = []
				for m: Dictionary in moves:
					got.append(m["from"])
					if m["to"] != m["from"] + value:
						problems.append("game %d: a move of the wrong length" % game)
				if not events.is_empty() or state["throw"] != value or got != legal:
					problems.append("game %d throw %d: legal moves %s, referee %s" % [game, throws, str(got), str(legal)])
					break
				if roundtrip and not _survives(state):
					problems.append("game %d throw %d: the state does not survive saving" % [game, throws])
				var from: int = legal[-1] if lead and (bits & 128) != 0 else legal[(bits >> 8) % legal.size()]
				var done := Rules.move(state, from)
				tally["moves"] += 1
				if done["error"] != "":
					problems.append("game %d: move refused: %s" % [game, done["error"]])
					break
				state = done["state"]
				var what := ref.play(from, value)
				var captured := false
				var went_off := false
				var rosette := false
				for e: Dictionary in done["events"]:
					var type: String = e["type"]
					if type == "capture":
						captured = true
					elif type == "off":
						went_off = true
					elif type == "rosette":
						rosette = true
				# A winning move is not a rosette landing, so the three flags are enough.
				if captured != what[0] or went_off != what[1] or rosette != what[2]:
					problems.append("game %d throw %d: events %s, referee %s" % [game, throws, str(done["events"]), str(what)])
				tally["captures"] += int(what[0])
				tally["off"] += int(what[1])
				tally["rosettes"] += int(what[2])
			tally["checks"] += 2
			var wrong := ref.differs(state, work)
			if wrong != "":
				problems.append("game %d throw %d: %s differs from the referee" % [game, throws, wrong])
				break
			if state["throw"] != -1:
				problems.append("game %d throw %d: a throw left pending" % [game, throws])
				break
		tally["games"] += 1
		tally["throws"] += throws
		tally["longest"] = maxi(tally["longest"], throws)
		tally["checks"] += 2
		if state["winner"] < 0:
			problems.append("game %d did not end" % game)
		else:
			tally["wins0"] += 1 if state["winner"] == 0 else 0
			if ref.off[state["winner"]] != n or ref.off[1 - state["winner"]] >= n:
				problems.append("game %d: the winner has not all pieces off" % game)
			if game % 100 == 0 and not Rules.is_valid(state):
				problems.append("game %d: the final state is not valid" % game)
		if problems.size() > 5:
			break
	_add(tally, problems)


func _add(tally: Dictionary, problems: Array) -> void:
	for key: String in tally:
		if key == "longest":
			totals[key] = maxi(int(totals.get(key, 0)), int(tally[key]))
		else:
			totals[key] = int(totals.get(key, 0)) + int(tally[key])
	if not problems.is_empty():
		totals["problems"] = totals.get("problems", []) + problems


# --- the workers ---------------------------------------------------------------------------

static func _report(run: String, worker: int) -> String:
	return "user://rules_%s_%d.json" % [run, worker]


static func _claim(run: String, chunk: int) -> String:
	return ProjectSettings.globalize_path("user://rules_%s_c%d" % [run, chunk])


## A worker plays every chunk it can claim and leaves its totals in a file.
func _work(worker: int, run: String) -> void:
	var started := Time.get_ticks_msec()
	for chunk in CHUNKS:
		if DirAccess.make_dir_absolute(_claim(run, chunk)) == OK:
			_random_chunk(chunk)
		if Time.get_ticks_msec() - started > WORKER_LIMIT_S * 1000:
			break
	var problems: Array = totals.get("problems", [])
	totals.erase("problems")
	if catch.errors > 0:
		problems.append("worker %d: the engine reported %d errors" % [worker, catch.errors])
	var file := FileAccess.open(_report(run, worker), FileAccess.WRITE)
	file.store_string(JSON.stringify({"tally": totals, "problems": problems.slice(0, 20)}))
	file.close()
	quit(0)


func _run_workers() -> void:
	var count := clampi(OS.get_processor_count(), 1, 16)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://"))
	var run := "%d_%d" % [OS.get_process_id(), int(Time.get_unix_time_from_system())]
	var pids: Array = []
	for w in count:
		pids.append(OS.create_process(OS.get_executable_path(), ["--headless", "--no-header",
			"--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/test_rules.gd",
			"--", "worker", str(w), run]))
	var started := Time.get_ticks_msec()
	var running := true
	while running:
		OS.delay_msec(200)
		running = false
		for pid: int in pids:
			if pid > 0 and OS.is_process_running(pid):
				running = true
		if running and Time.get_ticks_msec() - started > (WORKER_LIMIT_S + 30) * 1000:
			for pid: int in pids:
				if pid > 0 and OS.is_process_running(pid):
					OS.kill(pid)
			expect(false, "the workers took more than %d s" % WORKER_LIMIT_S)
			break
	for w in count:
		var path := _report(run, w)
		var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		expect(typeof(got) == TYPE_DICTIONARY, "worker %d reported (process %d)" % [w, pids[w]])
		if typeof(got) == TYPE_DICTIONARY:
			_add(got["tally"], got["problems"])
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for chunk in CHUNKS:
		DirAccess.remove_absolute(_claim(run, chunk))


func _survives(state: Dictionary) -> bool:
	if not Rules.is_valid(state):
		return false
	var parsed: Variant = JSON.parse_string(JSON.stringify(state))
	return Rules.is_valid(parsed) and Rules.clean(parsed) == state


func _random_games() -> int:
	var started := Time.get_ticks_msec()
	_run_workers()
	var problems: Array = totals.get("problems", [])
	for p: String in problems.slice(0, 8):
		expect(false, p)
	checks += totals.get("checks", 0)
	expect(totals.get("games", 0) == GAMES, "%d games played" % GAMES)
	expect(problems.is_empty(), "no game broke an invariant or disagreed with the referee (%d problems)" % problems.size())
	expect(totals.get("captures", 0) > GAMES and totals.get("rosettes", 0) > GAMES and totals.get("passes", 0) > GAMES, "the games exercise the rules")
	expect(totals.get("wins0", 0) > GAMES * 0.45 and totals.get("wins0", 0) < GAMES * 0.55, "both sides win at random")
	print("  %d random games: %d throws (longest %d), %d moves, %d captures, %d rosettes, %d passes, %d borne off; %.1f s" % [
		totals.get("games", 0), totals.get("throws", 0), totals.get("longest", 0), totals.get("moves", 0),
		totals.get("captures", 0), totals.get("rosettes", 0), totals.get("passes", 0), totals.get("off", 0),
		(Time.get_ticks_msec() - started) / 1000.0])
	return 1
