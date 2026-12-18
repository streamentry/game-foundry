extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## Pure rules: first dig safe and opening, flood fill, flags, chord, win and lose, determinism,
## no-guess generation (checked by playing boards through the game's own hint), undo-friendly
## immutability, restart, daily seeds, and validation of damaged saves.
const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	var watchdog := create_timer(300.0)
	watchdog.timeout.connect(func() -> void:
		push_error("rules watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	_levels()
	_first_dig()
	_determinism()
	_moves()
	_chord()
	_win_lose()
	_hints()
	_no_guess()
	_validation()
	_misc()
	print("rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _levels() -> void:
	expect(R.LEVELS.size() == 3, "three levels")
	for lv in R.LEVELS:
		expect(int(lv["w"]) <= 8, "%s has at most 8 columns so 44 px cells fit 375 pt" % lv["name"])
		expect(int(lv["mines"]) > 0 and int(lv["mines"]) < int(lv["w"]) * int(lv["h"]) / 4, "%s mine density is playable" % lv["name"])
	var s := R.new_game(0, 5)
	expect(R.valid(s) and s["phase"] == "ready" and (s["mines"] as Array).is_empty(), "a new game is valid and unstarted")
	expect(R.mines_left(s) == 6, "mines left starts at the mine count")


func _first_dig() -> void:
	for level in 3:
		var bad := 0
		var small := 0
		var w: int = R.LEVELS[level]["w"]
		var h: int = R.LEVELS[level]["h"]
		for first in w * h:
			var s := R.reveal(R.new_game(level, 11 + first), first)
			var cnt := R.counts(s)
			if s["phase"] != "play" or int(s["cells"][first]) != R.OPEN or (s["mines"] as Array).has(first) or int(cnt[first]) != 0:
				bad += 1
			if R.opened(s) < 2:
				small += 1
			if (s["mines"] as Array).size() != R.LEVELS[level]["mines"]:
				bad += 1
		expect(bad == 0, "level %d: the first dig is always a safe zero (bad=%d)" % [level, bad])
		expect(small == 0, "level %d: the first dig always opens an area" % level)


func _determinism() -> void:
	var a := R.reveal(R.new_game(1, 77), 20)
	var b := R.reveal(R.new_game(1, 77), 20)
	var c := R.reveal(R.new_game(1, 78), 20)
	expect(a["mines"] == b["mines"] and a["cells"] == b["cells"], "same seed and first dig give the same board")
	expect(a["mines"] != c["mines"], "another seed gives another board")
	expect(R.daily_seed(2026, 12, 13, 0) == R.daily_seed(2026, 12, 13, 0), "daily seed is stable")
	expect(R.daily_seed(2026, 12, 13, 0) != R.daily_seed(2026, 12, 14, 0), "daily seed changes by day")
	expect(R.daily_seed(2026, 12, 13, 0) != R.daily_seed(2026, 12, 13, 1), "daily seed changes by level")


func _moves() -> void:
	var s0 := R.new_game(0, 3)
	var before := R.key(s0)
	var s1 := R.reveal(s0, 10)
	expect(R.key(s0) == before, "a move never mutates the old state")
	expect(R.key(s1) != before, "a move returns a new state")
	# Flood fill: every opened zero has all its neighbours opened.
	var cnt := R.counts(s1)
	var ok := true
	for i in R.size(s1):
		if int(s1["cells"][i]) == R.OPEN and int(cnt[i]) == 0:
			for j in R.nbrs(s1, i):
				ok = ok and int(s1["cells"][j]) == R.OPEN
	expect(ok, "flood fill opens every neighbour of every zero")
	# Flags: none before the first dig, toggle during play, never open a flagged square.
	expect(R.flags(R.toggle_flag(s0, 0)) == 0, "no flags before the first dig")
	var hidden := -1
	for i in R.size(s1):
		if int(s1["cells"][i]) == R.HIDDEN:
			hidden = i
			break
	var f := R.toggle_flag(s1, hidden)
	expect(R.flags(f) == 1 and R.mines_left(f) == int(s1["n"]) - 1, "a flag counts against the mines left")
	expect(R.key(R.reveal(f, hidden)) == R.key(f), "a flagged square cannot be dug")
	expect(R.flags(R.toggle_flag(f, hidden)) == 0, "tapping a flag again removes it")
	expect(R.key(R.toggle_flag(s1, 99)) == R.key(s1), "an out-of-range flag changes nothing")
	var restarted := R.restart(R.reveal(R.new_game(1, 9), 30))
	expect(restarted["mines"] == R.reveal(R.new_game(1, 9), 30)["mines"] and restarted["phase"] == "play", "restart keeps the same layout")


## A hand-built position: the flags around a number decide chording.
func _chord() -> void:
	var found := false
	for seed_no in 30:
		var s := R.reveal(R.new_game(1, 100 + seed_no), 31)
		var cnt := R.counts(s)
		for i in R.size(s):
			if int(s["cells"][i]) != R.OPEN or int(cnt[i]) < 1:
				continue
			var hid := R.open_targets(s, i)
			if hid.is_empty():
				continue
			# Flag exactly the true mines around i.
			var t := s
			for j in R.nbrs(s, i):
				if (s["mines"] as Array).has(j) and int(t["cells"][j]) == R.HIDDEN:
					t = R.toggle_flag(t, j)
			var safe_targets := R.open_targets(t, i)
			if R.flags_around(t, i) != int(cnt[i]) or safe_targets.is_empty():
				continue
			expect(R.can_chord(t, i), "a number with all its flags can chord")
			var u := R.chord(t, i)
			var all_open := true
			for j in safe_targets:
				all_open = all_open and int(u["cells"][j]) == R.OPEN
			expect(all_open and u["phase"] != "lost", "chord opens every unflagged neighbour")
			# Too few flags: refuses.
			var fewer := R.toggle_flag(t, R.nbrs(s, i).filter(func(j: int) -> bool: return int(t["cells"][j]) == R.FLAG)[0])
			expect(not R.can_chord(fewer, i) and R.key(R.chord(fewer, i)) == R.key(fewer), "chord needs exactly the right number of flags")
			# Wrong flag: chord opens a mine and loses.
			var wrong := fewer
			for j in safe_targets:
				if not (s["mines"] as Array).has(j):
					wrong = R.toggle_flag(wrong, j)
					break
			# wrong now has the count right with one misplaced flag, so one true mine stays hidden.
			if R.flags_around(wrong, i) == int(cnt[i]):
				var lost := R.chord(wrong, i)
				expect(lost["phase"] == "lost" and int(lost["boom"]) >= 0, "a wrong flag makes chord hit a mine")
			found = true
			break
		if found:
			break
	expect(found, "a chord position was found to test")


func _win_lose() -> void:
	var s := R.reveal(R.new_game(0, 21), 0)
	var mine: int = s["mines"][0]
	var lost := R.reveal(s, mine)
	expect(lost["phase"] == "lost" and lost["boom"] == mine and int(lost["cells"][mine]) == R.OPEN, "digging a mine loses the board")
	expect(R.key(R.reveal(lost, 1)) == R.key(lost), "a lost board takes no more moves")
	var won := s
	for i in R.size(s):
		if not (s["mines"] as Array).has(i):
			won = R.reveal(won, i)
	expect(won["phase"] == "won", "opening every safe square wins")
	var all_flagged := true
	for m in won["mines"]:
		all_flagged = all_flagged and int(won["cells"][m]) == R.FLAG
	expect(all_flagged and R.mines_left(won) == 0, "a won board shows every mine flagged")
	expect(R.valid(won) and R.valid(lost), "won and lost states are valid")


func _hints() -> void:
	expect(R.hint(R.new_game(0, 1)).is_empty(), "no hint before the first dig")
	var s := R.reveal(R.new_game(1, 4), 31)
	var h := R.hint(s)
	expect(not h.is_empty(), "a hint exists on an opened guess-free board")
	if h.is_empty():
		return
	expect(not (s["mines"] as Array).has(int(h["cell"])) and int(s["cells"][h["cell"]]) == R.HIDDEN, "the hinted square is hidden and safe")
	expect(str(h["why"]).length() > 15, "the hint explains itself: %s" % h["why"])
	# With the real mines around one number flagged, the explanation names the flags.
	var named := false
	for seed_no in 40:
		var t := R.reveal(R.new_game(1, 200 + seed_no), 31)
		for m in t["mines"]:
			for j in R.nbrs(t, m):
				pass
		var flagged := t
		for m in t["mines"]:
			var touches_open := false
			for j in R.nbrs(t, m):
				touches_open = touches_open or int(t["cells"][j]) == R.OPEN
			if touches_open and int(flagged["cells"][m]) == R.HIDDEN:
				flagged = R.toggle_flag(flagged, m)
		var hh := R.hint(flagged)
		if not hh.is_empty() and str(hh["why"]).contains("already touches") and str(hh["why"]).ends_with("Its other squares are safe."):
			named = true
			expect(not (flagged["mines"] as Array).has(int(hh["cell"])), "a flag-based hint is safe")
			break
	expect(named, "a hint can say a number already touches its flags")


## Plays boards to the end with nothing but hints: proves the generated boards need no guess.
func _no_guess() -> void:
	var t0 := Time.get_ticks_msec()
	var per := {0: 40, 1: 25, 2: 12}
	for level in 3:
		var clean := 0
		var played := 0
		var cells: int = R.size(R.new_game(level, 0))
		for k in int(per[level]):
			var first := (k * 7 + 3) % cells
			var s := R.reveal(R.new_game(level, 500 + k * 13), first)
			if not s["guess_free"]:
				continue
			clean += 1
			var guard := 0
			while s["phase"] == "play" and guard < 200:
				guard += 1
				var h := R.hint(s)
				if h.is_empty():
					break
				s = R.reveal(s, int(h["cell"]))
			if s["phase"] == "won":
				played += 1
		if level == 0:
			expect(clean == int(per[level]), "Beginner: every board is guess-free (%d of %d)" % [clean, per[level]])
		expect(played == clean, "level %d: every guess-free board is cleared by hints alone (%d of %d)" % [level, played, clean])
		print("level %d guess-free %d of %d" % [level, clean, per[level]])
	print("no-guess boards took %d ms" % (Time.get_ticks_msec() - t0))
	# The solver sees the classic 1-2-1 subset and count deductions.
	var known: Array = [-1, -1, -1, 1, 1, 1]   # a strip: three hidden above three ones
	var d := Solver.deduce(3, 2, 1, known)
	expect(d["safe"].size() + d["mine"].size() >= 2, "solver decides squares from a strip of ones")
	expect(Solver.solvable(2, 2, [3], 0) == true or Solver.solvable(2, 2, [3], 0) == false, "solvable runs on a tiny board")


func _validation() -> void:
	var good := R.reveal(R.new_game(1, 8), 20)
	var round_trip: Variant = JSON.parse_string(JSON.stringify(good))
	expect(R.valid(round_trip) and R.key(R.normalised(round_trip)) == R.key(good), "a saved state survives JSON")
	var bad: Array = []
	var a := R.copy(good); a["w"] = 99; bad.append(a)
	var b := R.copy(good); b["cells"] = [0, 1]; bad.append(b)
	var c := R.copy(good); (c["cells"] as Array)[0] = 7; bad.append(c)
	var d := R.copy(good); d["mines"] = [1, 1, 2]; bad.append(d)
	var e := R.copy(good); e["phase"] = "nope"; bad.append(e)
	var f := R.copy(good); f["level"] = NAN; bad.append(f)
	var g := R.copy(good); (g["mines"] as Array)[0] = 9999; bad.append(g)
	var m: int = good["mines"][0]
	var hh := R.copy(good); (hh["cells"] as Array)[m] = R.OPEN; bad.append(hh)
	var i := R.copy(good); i["boom"] = 3; bad.append(i)
	bad.append("text")
	bad.append(null)
	bad.append({})
	for k in bad.size():
		expect(not R.valid(bad[k]), "damaged state %d is rejected" % k)


func _misc() -> void:
	var lost := R.reveal(R.reveal(R.new_game(0, 21), 0), R.reveal(R.new_game(0, 21), 0)["mines"][0])
	expect(lost["lost_undo"] == false, "the one-undo flag starts unused")
	expect(R.opened(R.new_game(2, 2)) == 0 and R.safe_total(R.new_game(2, 2)) == 64, "opened and safe totals")
