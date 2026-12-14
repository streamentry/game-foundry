extends SceneTree
## Hint audit (checklist G8/D4). Plays seeded games 1..30 (even seeds: Medium computer on both
## sides; odd seeds: random legal steps on both sides), collects distinct mid-game positions
## where the human is to move with a roll, and checks AI.hint on each one: the shape of the
## result, that the step is legal, the reason text, no mutation, determinism, variety of
## reasons across the sample, and an empty result when no legal step exists.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const MIN_POSITIONS := 300
const MIN_WHYS := 4
const BANNED_WORDS := ["ai", "best", "optimal"]
var checks := 0
var failures := 0
var whys: Dictionary = {}
var audited := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(160.0)
	watchdog.timeout.connect(func() -> void:
		push_error("hint audit watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	var sample: Array = []
	var blocked: Array = []
	var seen_keys: Dictionary = {}
	var raw := 0
	for seed_no in range(1, 31):
		var level: int = 1 if seed_no % 2 == 0 else 0
		for st in _play_game(seed_no, level):
			raw += 1
			var k: String = R.key(st)
			if seen_keys.has(k):
				continue
			seen_keys[k] = true
			if R.legal(st).is_empty():
				blocked.append(st)
			else:
				sample.append(st)
	print("hint audit: raw human positions=%d distinct=%d playable=%d blocked=%d" % [raw, seen_keys.size(), sample.size(), blocked.size()])
	expect(sample.size() >= MIN_POSITIONS, "at least %d distinct playable mid-game positions (got %d)" % [MIN_POSITIONS, sample.size()])

	for st in sample:
		_audit(st)
	for st in blocked:
		expect(AI.hint(st).is_empty(), "no legal step gives an empty hint")

	_no_legal_step_cases(sample)

	var list: Array = whys.keys()
	list.sort()
	for w in list:
		print("WHY x%d: %s" % [int(whys[w]), w])
	expect(list.size() >= MIN_WHYS, "at least %d distinct reasons across the sample (got %d)" % [MIN_WHYS, list.size()])
	print("hint audit positions_audited=%d distinct_whys=%d blocked_checked=%d checks=%d failures=%d" % [audited, list.size(), blocked.size(), checks, failures])
	quit(1 if failures > 0 else 0)


## Human-to-move positions (turn 0, phase move, from the second turn on) of one seeded game.
func _play_game(seed_no: int, level: int) -> Array:
	var out: Array = []
	var st: Dictionary = R.new_game(seed_no)
	var turns := 0
	for _g in range(400):
		if st["phase"] == "roll":
			st = R.roll(st)
		if st["phase"] != "move":
			break
		if turns >= 2 and int(st["turn"]) == 0:
			out.append(st)
		for s in AI.choose(st, level):
			st = R.apply_step(st, s)
		if st["phase"] == "over":
			break
		st = R.end_turn(st)
		turns += 1
	return out


func _audit(st: Dictionary) -> void:
	audited += 1
	var before_key := R.key(st)
	var before_json := JSON.stringify(st)
	var before_str := var_to_str(st)
	var h: Dictionary = AI.hint(st)
	var h2: Dictionary = AI.hint(st)
	expect(R.key(st) == before_key and JSON.stringify(st) == before_json and var_to_str(st) == before_str,
		"hint must not change the state (position %d)" % audited)
	expect(var_to_str(h) == var_to_str(h2), "hint is deterministic (position %d)" % audited)
	if not (h.has("from") and h.has("to") and h.has("die") and h.has("why")):
		expect(false, "hint has from, to, die and why (position %d)" % audited)
		return
	var step_ok := false
	for s in R.legal(st):
		if s["from"] == h["from"] and s["to"] == h["to"]:
			step_ok = true
	expect(step_ok, "hint step %s>%s is legal (position %d)" % [str(h["from"]), str(h["to"]), audited])
	expect((st["left"] as Array).has(h["die"]), "hint die is one of the dice left (position %d)" % audited)
	var why: String = str(h["why"])
	_check_why(why, audited)
	whys[why] = int(whys.get(why, 0)) + 1


func _check_why(why: String, n: int) -> void:
	expect(why.strip_edges() != "", "why is non-empty (position %d)" % n)
	var words := why.split(" ", false)
	expect(words.size() <= 18, "why has at most 18 words (%d words: %s)" % [words.size(), why])
	expect(why.find("!") < 0, "why has no exclamation mark (%s)" % why)
	expect(why.ends_with("."), "why ends with a period (%s)" % why)
	for w in words:
		var t := String(w).to_lower().trim_suffix(".").trim_suffix(",").trim_suffix(";").trim_suffix(":")
		expect(not (t in BANNED_WORDS), "why avoids claim words (%s)" % why)


## Hand-built positions with no legal step: a checker on the bar against a closed board, and a
## real mid-game position marked as a roll the side has not yet thrown.
func _no_legal_step_cases(sample: Array) -> void:
	var me := _row({25: 1, 13: 2})
	var opp := _row({1: 2, 2: 2, 3: 2, 4: 2, 5: 2, 6: 2})
	var closed := {"b": [me, opp], "turn": 0, "phase": "move", "dice": [3, 5], "left": [3, 5],
		"seed": 1, "rolls": 1, "winner": -1, "result": {}, "number": 1}
	expect(R.legal(closed).is_empty(), "closed-board fixture has no legal step")
	expect(AI.hint(closed).is_empty(), "hint is empty when no legal step exists (closed board)")
	if not sample.is_empty():
		var rolling := R.copy(sample[0])
		rolling["phase"] = "roll"
		rolling["dice"] = []
		rolling["left"] = []
		expect(AI.hint(rolling).is_empty(), "hint is empty before the roll is thrown")


func _row(pts: Dictionary) -> Array:
	var row: Array = []
	row.resize(26)
	row.fill(0)
	var used := 0
	for p in pts:
		row[p] = pts[p]
		used += int(pts[p])
	row[0] = R.CHECKERS - used
	return row
