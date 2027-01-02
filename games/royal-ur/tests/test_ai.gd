extends SceneTree
## The computer players: legal moves only, nothing but the view, obvious gains taken, the sharp
## player's two-ply search done again the long way, think time, and 2,400 seeded games per
## pairing in which the stronger level must win by a stated margin.
## The games are shared out over copies of this script run as worker processes; a worker claims
## the next chunk of games by making a folder for it.
const Rules = preload("res://scripts/rules.gd")
const Dice = preload("res://scripts/dice.gd")
const AI = preload("res://scripts/ai.gd")

## [stronger, weaker, share of games the stronger must at least win]
const PAIRINGS := [
	[AI.STEADY, AI.EASY, 0.75],
	[AI.SHARP, AI.STEADY, 0.62],
	[AI.SHARP, AI.EASY, 0.88],
]
const GAMES := 2400
const CHUNK := 25
const NAMES := ["easy", "steady", "sharp"]
const WORKER_LIMIT_S := 300
## Think time on this PC that a move of the sharp player must stay under, in milliseconds.
const THINK_LIMIT_MS := 100.0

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
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0] == "worker":
		_work(int(args[1]), args[2])
		return
	var sections := 0
	sections += _legal_and_blind()
	sections += _obvious()
	sections += _looks_ahead()
	sections += _think_time()
	sections += _strength()
	expect(sections == 5, "every section ran to its end (%d of 5)" % sections)
	expect(catch.errors == 0, "the engine reported no error (%d)" % catch.errors)
	print("test_ai: %d checks, %d failed" % [checks, failed])
	quit(1 if failed > 0 else 0)


# --- helpers ------------------------------------------------------------------------------

func board(a: Array, b: Array, value: int, options: Dictionary = {}) -> Dictionary:
	var s := Rules.new_game(options, 0)
	var n := int(s["options"]["pieces"])
	for side in 2:
		var given: Array = a if side == 0 else b
		var list: Array = []
		for i in n:
			list.append(given[i] if i < given.size() else 0)
		s["pieces"][side] = list
	return Rules.set_throw(s, value)["state"]


## States with a move due, from games played at random.
func positions(want: int, seed_value: int) -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var game := 0
	while out.size() < want:
		var s := Rules.new_game({"pieces": 5 if game % 3 == 2 else 7, "safe_middle": game % 4 != 3}, game % 2)
		game += 1
		while s["winner"] < 0 and out.size() < want:
			s = Rules.set_throw(s, Dice.throw_at(seed_value + game, s["throw_index"]))["state"]
			if s["throw"] < 0:
				continue
			out.append(s)
			var moves := Rules.legal_moves(s)
			s = Rules.move(s, moves[rng.randi_range(0, moves.size() - 1)]["from"])["state"]
	return out


# --- behaviour ----------------------------------------------------------------------------

func _legal_and_blind() -> int:
	var seen := 0
	for s: Dictionary in positions(1200, 91):
		var view := Rules.view(s)
		var keys := view.keys()
		keys.sort()
		expect(keys == ["options", "pieces", "throw", "turn"], "the computer is handed the board, the turn, the throw and the options")
		var legal: Array = Rules.legal_moves(s).map(func(m: Dictionary) -> int: return m["from"])
		var before := view.duplicate(true)
		for level in 3:
			var from := AI.choose(view, level)
			expect(from in legal, "%s chose %d, legal %s" % [NAMES[level], from, str(legal)])
			expect(view == before, "choosing does not change the view")
			# Nothing else that a save knows about changes the choice.
			var loaded := view.duplicate(true)
			loaded["seed"] = 123456 + seen
			loaded["throw_index"] = seen
			loaded["history"] = [{"side": 0, "throw": 4, "from": -1, "to": -1, "capture": false}]
			expect(AI.choose(loaded, level) == from, "%s reads the view only" % NAMES[level])
			# A view from a save, numbers as floats.
			expect(AI.choose(JSON.parse_string(JSON.stringify(view)), level) == from, "%s reads a saved view" % NAMES[level])
		seen += 1
	var nothing := Rules.view(Rules.new_game())
	for level in 3:
		expect(AI.choose(nothing, level) == -1, "nothing to choose before a throw")
	# The source: no dice, no ledger, no seed.
	var code := ""
	for line: String in FileAccess.get_file_as_string("res://scripts/ai.gd").split("\n"):
		code += line.get_slice("#", 0) + "\n"
	for word in ["dice.gd", "ledger.gd", "seed", "history", "throw_index", "Crypto", "user://"]:
		expect(code.length() > 500 and not code.contains(word), "ai.gd never mentions %s" % word)
	return 1


func _obvious() -> int:
	for level in 3:
		# The winning move (in this game it is always the only one left).
		var win := board([15, 15, 15, 15, 12], [3, 9], 3, {"pieces": 5})
		expect(AI.choose(Rules.view(win), level) == 12, "%s takes the win" % NAMES[level])
	# The easy player never walks past a piece it could bear off (the better ones may have a
	# better move, such as the middle rosette).
	for setup: Array in [[[13, 2, 6], 2], [[14, 9, 3], 1], [[12, 7, 1], 3]]:
		var s := board(setup[0], [5, 10], setup[1])
		expect(AI.choose(Rules.view(s), AI.EASY) == setup[0][0], "easy bears off from %d" % setup[0][0])
	# The better players take a piece that is nearly home instead of walking on.
	for level in [AI.STEADY, AI.SHARP]:
		var s := board([10, 1], [12, 1], 2)
		expect(AI.choose(Rules.view(s), level) == 10, "%s captures the piece on 12" % NAMES[level])
	return 1


# The sharp player's search, done again through the public rules: its own judgement of a board
# at the leaves, but every throw, move, pass and extra turn taken from rules.gd.

func _judged(s: Dictionary) -> float:
	var side: int = s["turn"]
	var count: int = s["options"]["pieces"]
	var me := Rules.scan(s["pieces"][side])
	var them := Rules.scan(s["pieces"][1 - side])
	return AI._judge(me.x, me.y, count - me.y - _bits(me.x), them.x, them.y, count - them.y - _bits(them.x), s["options"]["safe_middle"])


func _bits(mask: int) -> int:
	return String.num_int64(mask, 2).count("1")


## The chance that the side about to throw wins, `depth` throws ahead.
func _win_chance(s: Dictionary, depth: int) -> float:
	if depth == 0:
		return _judged(s)
	var total := 0.0
	for value in 5:
		var t: Dictionary = Rules.set_throw(s, value)["state"]
		var chance := 0.0
		if t["throw"] < 0:
			chance = 1.0 - _win_chance(t, depth - 1)
		else:
			for m: Dictionary in Rules.legal_moves(t):
				chance = maxf(chance, _move_chance(t, m["from"], depth - 1))
		total += Rules.WEIGHTS[value] * chance
	return total / 16.0


func _move_chance(s: Dictionary, from: int, depth: int) -> float:
	var done: Dictionary = Rules.move(s, from)["state"]
	if done["winner"] >= 0:
		return 1.0
	if done["turn"] == s["turn"]:
		return _win_chance(done, depth)
	return 1.0 - _win_chance(done, depth)


func _looks_ahead() -> int:
	AI._build()
	var compared := 0
	var matters := 0
	for s: Dictionary in positions(500, 2718):
		var moves := Rules.legal_moves(s)
		if moves.size() < 2:
			continue
		var bare := s.duplicate()
		bare["history"] = []
		bare["throw_index"] = 0
		var chosen := AI.choose(Rules.view(s), AI.SHARP)
		var best := -1.0
		var picked := -1.0
		var near := -1.0
		var near_from := -1
		for m: Dictionary in moves:
			var two := _move_chance(bare, m["from"], 1)
			best = maxf(best, two)
			if m["from"] == chosen:
				picked = two
			var one := _move_chance(bare, m["from"], 0)
			if one > near:
				near = one
				near_from = m["from"]
		compared += 1
		matters += int(near_from != chosen)
		expect(picked > best - 1e-9, "sharp's move is the best over two plies (%.6f of %.6f, %s throw %d)" % [picked, best, str(s["pieces"]), s["throw"]])
	expect(compared > 150 and matters > 5, "in %d of %d positions looking one ply would have chosen otherwise" % [matters, compared])
	return 1


func _think_time() -> int:
	var views: Array = []
	for s: Dictionary in positions(1500, 4177):
		views.append(Rules.view(s))
	# The widest boards: all seven pieces able to move, and many throws after.
	for value in [1, 2, 3, 4]:
		views.append(Rules.view(board([1, 3, 5, 7, 9, 11, 13], [2, 4, 6, 8, 10, 12, 14], value)))
		views.append(Rules.view(board([1, 6, 11], [2, 9, 13], value)))
	var worst := [0.0, 0.0, 0.0]
	var total := [0.0, 0.0, 0.0]
	for view: Dictionary in views:
		for level in 3:
			var started := Time.get_ticks_usec()
			AI.choose(view, level)
			var ms := (Time.get_ticks_usec() - started) / 1000.0
			# A slow position is slow every time; a stall of a busy machine is not.
			for again in 2:
				if ms < THINK_LIMIT_MS:
					break
				started = Time.get_ticks_usec()
				AI.choose(view, level)
				ms = minf(ms, (Time.get_ticks_usec() - started) / 1000.0)
			worst[level] = maxf(worst[level], ms)
			total[level] += ms
	for level in 3:
		print("  think time %s over %d positions: mean %.3f ms, worst %.2f ms" % [NAMES[level], views.size(), total[level] / views.size(), worst[level]])
		expect(worst[level] < THINK_LIMIT_MS, "%s stays under %d ms (%.2f)" % [NAMES[level], int(THINK_LIMIT_MS), worst[level]])
	return 1


# --- strength -----------------------------------------------------------------------------

## One game with seeded app dice. Returns the level that won, and the sharp player's
## longest think in microseconds.
func _play(pairing: int, game: int) -> Array:
	var levels := [PAIRINGS[pairing][0], PAIRINGS[pairing][1]]
	# Sides and first throw take turns, so that neither helps either level.
	if game % 2 == 1:
		levels.reverse()
	var state := Rules.new_game({}, (game >> 1) % 2)
	var seed_value := 20270102 + pairing * 1000000 + game
	var worst := 0
	var guard := 0
	while state["winner"] < 0 and guard < 3000:
		guard += 1
		state = Rules.set_throw(state, Dice.throw_at(seed_value, state["throw_index"]))["state"]
		if state["throw"] < 0:
			continue
		var level: int = levels[state["turn"]]
		var started := Time.get_ticks_usec()
		var from := AI.choose(Rules.view(state), level)
		if level == AI.SHARP:
			worst = maxi(worst, Time.get_ticks_usec() - started)
		var done := Rules.move(state, from)
		if done["error"] != "":
			return [-1, worst]
		state = done["state"]
	if state["winner"] < 0:
		return [-1, worst]
	return [levels[state["winner"]], worst]


static func _report(run: String, worker: int) -> String:
	return "user://ai_%s_%d.json" % [run, worker]


static func _claim(run: String, chunk: int) -> String:
	return ProjectSettings.globalize_path("user://ai_%s_c%d" % [run, chunk])


static func _chunks() -> int:
	return PAIRINGS.size() * (GAMES / CHUNK)


func _work(worker: int, run: String) -> void:
	var started := Time.get_ticks_msec()
	var result := {"wins": [0, 0, 0], "games": [0, 0, 0], "broken": 0, "worst_us": 0, "errors": 0}
	for chunk in _chunks():
		if Time.get_ticks_msec() - started > WORKER_LIMIT_S * 1000:
			break
		if DirAccess.make_dir_absolute(_claim(run, chunk)) != OK:
			continue
		var pairing := chunk % PAIRINGS.size()
		var first := (chunk / PAIRINGS.size()) * CHUNK
		for game in range(first, first + CHUNK):
			var got := _play(pairing, game)
			result["games"][pairing] += 1
			result["worst_us"] = maxi(result["worst_us"], got[1])
			if got[0] == -1:
				result["broken"] += 1
			elif got[0] == PAIRINGS[pairing][0]:
				result["wins"][pairing] += 1
	result["errors"] = catch.errors
	var file := FileAccess.open(_report(run, worker), FileAccess.WRITE)
	file.store_string(JSON.stringify(result))
	file.close()
	quit(0)


func _strength() -> int:
	var started := Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://"))
	var run := "%d_%d" % [OS.get_process_id(), int(Time.get_unix_time_from_system())]
	var count := clampi(OS.get_processor_count(), 1, 16)
	var pids: Array = []
	for w in count:
		pids.append(OS.create_process(OS.get_executable_path(), ["--headless", "--no-header",
			"--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/test_ai.gd",
			"--", "worker", str(w), run]))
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
	var wins := [0, 0, 0]
	var games := [0, 0, 0]
	var broken := 0
	var worst := 0
	for w in count:
		var path := _report(run, w)
		var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		expect(typeof(got) == TYPE_DICTIONARY, "worker %d reported (process %d)" % [w, pids[w]])
		if typeof(got) != TYPE_DICTIONARY:
			continue
		for p in 3:
			wins[p] += int(got["wins"][p])
			games[p] += int(got["games"][p])
		broken += int(got["broken"])
		worst = maxi(worst, int(got["worst_us"]))
		expect(int(got["errors"]) == 0, "worker %d saw no engine error" % w)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for chunk in _chunks():
		DirAccess.remove_absolute(_claim(run, chunk))
	expect(broken == 0, "every game ran to a winner with legal moves (%d broken)" % broken)
	for p in PAIRINGS.size():
		var pairing: Array = PAIRINGS[p]
		expect(games[p] == GAMES and GAMES >= 2000, "%d games played for pairing %d (%d)" % [GAMES, p, games[p]])
		var share := float(wins[p]) / maxi(1, games[p])
		print("  %s beats %s: %d of %d games (%.1f%%, needed %d%%)" % [NAMES[pairing[0]], NAMES[pairing[1]], wins[p], games[p], share * 100.0, int(pairing[2] * 100)])
		expect(share > pairing[2], "%s beats %s in more than %d%% (%.1f%%)" % [NAMES[pairing[0]], NAMES[pairing[1]], int(pairing[2] * 100), share * 100.0])
	print("  longest sharp think in the games, %d processes at once: %.1f ms" % [count, worst / 1000.0])
	print("  %d games in %.1f s" % [GAMES * PAIRINGS.size(), (Time.get_ticks_msec() - started) / 1000.0])
	return 1
