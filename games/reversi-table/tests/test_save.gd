extends SceneTree
## Save file checks (DESIGN §Save): round trip, old saves, damaged saves, records, backups.
## Prints checks=N failures=M and quits 1 on any failure.
const Save = preload("res://scripts/save.gd")
const R = preload("res://scripts/rules.gd")
const CORRUPTIONS := 400
const FUZZ_SEED := 20261226

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _run() -> void:
	_clear_file()
	_round_trip()
	_old_format()
	_damaged_board()
	_counted_rules()
	_records_clamp()
	_empty_and_junk()
	_write_read()
	_backup_restore()
	_fuzz()
	_clear_file()
	print("save checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _clear_file() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH + ".tmp"))


## A valid mid-game state in the file's own shape: Ink has moved once, Bone is to move.
func _valid_state() -> Dictionary:
	var start: Array = R.start()
	var after: Array = R.apply(start, R.INK, 19)
	return {
		"board": after,
		"side_to_move": R.BONE,
		"mode": "two",
		"level": 2,
		"next_mode": "neighbour",
		"next_level": 1,
		"history": [{"board": start, "side": R.INK, "last": -1}, {"board": after, "side": R.BONE, "last": 19}],
		"coach_step": 3,
		"settings": {"legal_dots": false, "flip_arrows": true, "reduced_motion": true},
		"lang": "de",
		"records": {"0": {"played": 3, "won": 2, "drawn": 0}, "2": {"played": 4, "won": 1, "drawn": 1}},
		"finished": 7,
		"two_played": 2,
		"counted": false,
	}


## A full board of `bone` Bone discs and the rest Ink: over, no legal move for either side.
func _full(bone: int) -> Array:
	var b: Array = []
	for i in 64:
		b.append(R.BONE if i < bone else R.INK)
	return b


func _round_trip() -> void:
	var st := _valid_state()
	var p := Save.parse(st)
	expect(not p.is_empty(), "valid state parses")
	expect(p["board"] == st["board"], "round trip keeps the board")
	expect(p["side"] == R.BONE, "round trip keeps the side to move")
	expect(p["mode"] == "two" and p["level"] == 2 and p["next_level"] == 1, "round trip keeps mode and levels")
	expect(p["coach_step"] == 3, "round trip keeps the coach step")
	expect(p["legal_dots"] == false and p["reduced_motion"] == true, "round trip keeps settings")
	expect(p["lang"] == "de", "round trip keeps a known language")
	expect(p["records"]["2"] == {"played": 4, "won": 1, "drawn": 1}, "round trip keeps records")
	expect(p["finished"] == 7 and p["two_played"] == 2, "round trip keeps counts")
	expect(p["counted"] == false, "an unfinished game is not counted")
	expect(p["history"].size() == 2, "round trip keeps the history")


func _old_format() -> void:
	var start: Array = R.start()
	var after: Array = R.apply(start, R.INK, 19)
	var old := {
		"board": after, "side_to_move": R.BONE, "mode": "two", "level": 2,
		"next_mode": "neighbour", "next_level": 0,
		"history": [{"board": start, "side": R.INK, "last": -1}, {"board": after, "side": R.BONE, "last": 19}],
		"coach_step": 1, "settings": {"legal_dots": false, "flip_arrows": false, "reduced_motion": true},
	}
	var p := Save.parse(old)
	expect(not p.is_empty(), "old-format save loads")
	expect(p["board"] == after and p["mode"] == "two" and p["level"] == 2, "old save keeps game and mode")
	expect(p["legal_dots"] == false and p["flip_arrows"] == false and p["reduced_motion"] == true, "old save keeps settings")
	expect(p["lang"] == "" and p["records"] == {} and p["finished"] == 0 and p["two_played"] == 0, "old save gets defaults for new keys")
	expect(p["counted"] == false, "old save is not counted")


func _damaged_board() -> void:
	var st := _valid_state()
	st["board"] = [1, 2, 3]
	var p := Save.parse(st)
	expect(not p.is_empty(), "damaged board still gives a result")
	expect(p["board"] == R.start() and p["side"] == R.INK, "damaged board starts a fresh position")
	expect(p["history"].size() == 1 and p["history"][0]["last"] == -1, "fresh position has one history entry")
	expect(p["reduced_motion"] == true and p["legal_dots"] == false, "damaged board keeps settings")
	expect(p["mode"] == "two" and p["level"] == 2, "damaged board keeps mode and level")
	expect(p["records"]["2"]["played"] == 4 and p["lang"] == "de", "damaged board keeps records and language")
	expect(p["finished"] == 7 and p["two_played"] == 2, "damaged board keeps counts")
	var h := _valid_state()
	h["history"] = "junk"
	h["counted"] = true
	var q := Save.parse(h)
	expect(q["board"] == R.start() and q["counted"] == false, "damaged history starts fresh and is not counted")
	expect(q["records"]["0"]["won"] == 2, "damaged history keeps records")


func _counted_rules() -> void:
	var full := _full(35)
	var over := {"board": full, "side_to_move": 0, "history": [{"board": full, "side": 0, "last": 5}], "counted": true}
	var p := Save.parse(over)
	expect(R.is_over(full), "test board is over")
	expect(p["counted"] == true and p["side"] == 0, "a finished game on the board can be counted")
	var live := _valid_state()
	live["counted"] = true
	expect(Save.parse(live)["counted"] == false, "counted is false while the board is still in play")


func _records_clamp() -> void:
	var st := _valid_state()
	st["records"] = {
		"0": {"played": 5, "won": 9, "drawn": 4},
		"1": {"played": -3, "won": 2},
		"2": "junk",
		"7": {"played": 4, "won": 4, "drawn": 0},
	}
	var rec: Dictionary = Save.parse(st)["records"]
	expect(rec.get("0") == {"played": 5, "won": 5, "drawn": 0}, "records clamp won to played and drawn to the rest")
	expect(rec.get("1") == {"played": 0, "won": 0, "drawn": 0}, "negative and missing counts become 0")
	expect(not rec.has("2"), "a record that is not a dictionary is omitted")
	expect(not rec.has("7") and not rec.has("3"), "levels outside 0 to 2 are ignored")
	st["records"] = {"0": {"played": "4", "won": 1.5, "drawn": 1e300}}
	expect(Save.parse(st)["records"]["0"] == {"played": 0, "won": 0, "drawn": 0}, "strings, fractions and huge numbers never leak through")
	st["finished"] = -4
	st["two_played"] = 1e300
	var p := Save.parse(st)
	expect(p["finished"] == 0 and p["two_played"] == Save.MAX_COUNT, "counts are clamped into range")
	expect(p["lang"] == "de", "a known language is kept")
	st["lang"] = "xx-not-a-language"
	expect(Save.parse(st)["lang"] == "", "an unknown language is dropped")


func _empty_and_junk() -> void:
	expect(Save.parse({}).is_empty(), "an empty state gives {}")
	var junk := Save.parse({"x": 1})
	expect(not junk.is_empty() and junk["board"] == R.start(), "a non-empty junk state gives a fresh game")


func _write_read() -> void:
	var st := _valid_state()
	expect(Save.write(st), "write succeeds")
	var back := Save.read()
	expect(not back.is_empty(), "read returns the written state")
	expect(Save.parse(back) == Save.parse(st), "write then read gives the same parsed state")


func _backup_restore() -> void:
	var st := _valid_state()
	var text := Save.backup(st)
	expect(Save.restore(text) == Save.parse(st), "backup then restore gives the same parsed state")
	var foreign := JSON.stringify({"game": "Other App", "version": 1, "state": st})
	expect(Save.restore(foreign).is_empty(), "a backup from another game is refused")
	var newer := JSON.stringify({"game": Save.GAME, "version": 2, "state": st})
	expect(Save.restore(newer).is_empty(), "a backup of another version is refused")
	var stringy := JSON.stringify({"game": Save.GAME, "version": "1", "state": st})
	expect(Save.restore(stringy).is_empty(), "a version written as text is refused")
	expect(Save.restore("not json {").is_empty(), "damaged text is refused")
	expect(Save.restore("").is_empty() and Save.restore("[]").is_empty(), "empty text and arrays are refused")
	expect(Save.restore(JSON.stringify({"game": Save.GAME, "version": 1, "state": "junk"})).is_empty(), "a non-dictionary state is refused")
	expect(Save.restore(Save.backup({})).is_empty(), "a backup of an empty state restores to {}")
	var huge := '{"game":"%s","version":1,"state":{},"pad":"%s"}' % [Save.GAME, "x".repeat(Save.MAX_BYTES)]
	expect(Save.restore(huge).is_empty(), "a backup over the size limit is refused")


## 400 seeded random corruptions of a valid state: never a crash, always a usable result.
func _fuzz() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = FUZZ_SEED
	var bad := 0
	for i in CORRUPTIONS:
		var st: Dictionary = JSON.parse_string(JSON.stringify(_valid_state()))
		_corrupt(st, rng, 1 + rng.randi() % 3)
		var p := Save.parse(st)
		var ok := p.is_empty() if st.is_empty() else _usable(p)
		if not ok:
			bad += 1
			push_error("FAIL: corruption %d gave an unusable result" % i)
	expect(bad == 0, "all %d corrupted saves give a usable result (bad %d)" % [CORRUPTIONS, bad])


func _usable(p: Dictionary) -> bool:
	if p.is_empty():
		return false
	var board: Variant = p.get("board")
	if not (board is Array and board.size() == 64):
		return false
	for v in board:
		if not (v is int and v >= -1 and v <= 1):
			return false
	var hist: Variant = p.get("history")
	if not (hist is Array and not hist.is_empty()):
		return false
	for e in hist:
		if not (e is Dictionary and e.get("board") is Array and e["board"].size() == 64):
			return false
		if not (e["side"] is int and e["side"] >= -1 and e["side"] <= 1 and e["last"] >= -1 and e["last"] <= 63):
			return false
	if p.get("side") != hist[hist.size() - 1]["side"]:
		return false
	for key in ["level", "next_level"]:
		if not (p.get(key) is int and p[key] >= 0 and p[key] <= 2):
			return false
	if not (p.get("coach_step") is int and p["coach_step"] >= 0 and p["coach_step"] <= 3):
		return false
	if not (p.get("mode") in Save.MODES and p.get("next_mode") in Save.MODES):
		return false
	return p.get("finished") is int and p["finished"] >= 0 and p.get("two_played") is int and p["two_played"] >= 0


func _junk(rng: RandomNumberGenerator) -> Variant:
	match rng.randi() % 10:
		0:
			return NAN
		1:
			return INF
		2:
			return -INF
		3:
			return "1"
		4:
			return [1, "a", null]
		5:
			return {"a": 1}
		6:
			return null
		7:
			return true
		8:
			return 1e18
	return rng.randi_range(-5, 70)


func _corrupt(st: Dictionary, rng: RandomNumberGenerator, times: int) -> void:
	for _i in times:
		var keys := st.keys()
		var key: String = keys[rng.randi() % keys.size()]
		match rng.randi() % 9:
			0:
				st[key] = _junk(rng)
			1:
				st.erase(key)
			2:
				var b: Variant = st.get("board")
				if b is Array and not b.is_empty():
					b[rng.randi() % b.size()] = _junk(rng)
			3:
				var h: Variant = st.get("history")
				if h is Array and not h.is_empty():
					h[rng.randi() % h.size()] = _junk(rng)
			4:
				var h2: Variant = st.get("history")
				if h2 is Array and not h2.is_empty() and h2[h2.size() - 1] is Dictionary:
					var cell: Variant = h2[h2.size() - 1].get("board")
					if cell is Array and not cell.is_empty():
						cell[rng.randi() % cell.size()] = _junk(rng)
			5:
				var r: Variant = st.get("records")
				if r is Dictionary:
					r[str(rng.randi() % 4)] = _junk(rng)
			6:
				var r2: Variant = st.get("records")
				if r2 is Dictionary and r2.get("0") is Dictionary:
					r2["0"][["played", "won", "drawn"][rng.randi() % 3]] = _junk(rng)
			7:
				var s: Variant = st.get("settings")
				if s is Dictionary:
					s[["legal_dots", "flip_arrows", "reduced_motion"][rng.randi() % 3]] = _junk(rng)
				else:
					st["settings"] = _junk(rng)
			_:
				var seen: Variant = st.get("history")
				if seen is Array and not seen.is_empty():
					var long: Array = []
					for _n in Save.SAVE_HISTORY + 20:
						long.append(seen[0])
					st["history"] = long
